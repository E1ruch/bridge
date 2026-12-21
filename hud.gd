extends Control
var game
var hits={}
# Keep the blueprint, its controls and the 3D span in the same design space.
const DESIGN:=Vector2(1280,720)
var screen:=Rect2(Vector2.ZERO,DESIGN)
var welds:Array[Vector2]=[]
var weld_time:=0.
var guide_time:=0.
const NAVY=Color("182d46")
const GOLD=Color("ffca60")
const GREEN=Color("82e4b7")
const LIGHT=Color("c8d9dd")
var font=FontVariation.new()
var styles={}
var xp=preload("res://experience_hud.gd").new()
var menu=preload("res://pause_menu.gd").new()
var shop=preload("res://upgrade_shop.gd").new()

func _ready():
	font.base_font=ThemeDB.fallback_font
	font.variation_embolden=.33
	mouse_filter=MOUSE_FILTER_IGNORE
	size=DESIGN
	shop.game=game
	add_child(shop)
	menu.game=game
	add_child(menu)
	get_viewport().size_changed.connect(layout)
	layout()

func layout() -> void:
	var view:=get_viewport_rect().size
	if view.x<=0. or view.y<=0.: return
	var inset:=Vector2.ZERO
	if OS.has_feature("mobile"):
		var window:=Rect2(DisplayServer.window_get_position(),DisplayServer.window_get_size())
		var safe:=window.intersection(Rect2(DisplayServer.get_display_safe_area()))
		if safe.has_area():
			# Mirror the larger inset to keep both abutments centred on the camera.
			inset=(safe.position-window.position).max(window.end-safe.end)*view/window.size
	fit_screen(view,inset)

func fit_screen(view:Vector2,inset:Vector2) -> void:
	var usable:=view-2.*inset
	var fit:=minf(usable.x/DESIGN.x,usable.y/DESIGN.y)
	if fit<=0.: return
	scale=Vector2.ONE*fit
	position=(view-DESIGN*fit)*.5
	screen=Rect2(-position/fit,view/fit)
	game.camera.size=19.125*screen.size.y/DESIGN.y
	shop.background.position=screen.position-Vector2(0,16)
	shop.background.size=screen.size+Vector2(0,32)
	menu.queue_redraw()
	queue_redraw()

func local_point(point:Vector2) -> Vector2:
	return (point-position)/scale

func project(point:Vector3) -> Vector2:
	return local_point(game.camera.unproject_position(point))

func joint(point:Vector2) -> Vector2:
	return project(Vector3(point.x,point.y,1.31))

func panel(rect,c=NAVY,r=18):
	var key=[c,r]
	if not styles.has(key):
		var s=StyleBoxFlat.new()
		s.bg_color=c
		s.set_corner_radius_all(r)
		s.set_border_width_all(1)
		s.border_color=Color("47617b") if c==NAVY else Color(1,1,1,.32)
		s.corner_detail=10
		s.shadow_size=5
		s.shadow_offset=Vector2(0,3)
		s.shadow_color=Color(.025,.055,.12,.32)
		styles[key]=s
	draw_style_box(styles[key],rect)

func label(x,y,w,msg,sz=22,c=Color.WHITE):
	draw_string(font,Vector2(x,y),msg,HORIZONTAL_ALIGNMENT_CENTER,w,sz,c)

func bar_style(c):
	if not styles.has(c):
		var style=StyleBoxFlat.new()
		style.bg_color=c
		style.set_corner_radius_all(6)
		styles[c]=style
	return styles[c]

func coin(p):
	var region:Rect2=shop.COIN
	var atlas_scale:Vector2=shop.ART.get_size()/Vector2(1536,1024)
	draw_texture_rect_region(shop.ART,Rect2(p-Vector2(19,19),Vector2(38,38)),Rect2(region.position*atlas_scale,region.size*atlas_scale))

func button_face(rect:Rect2,face:Color,radius:=18) -> void:
	panel(rect,Color("ab651f") if face==GOLD else Color("0d2036"),radius)
	var top:=rect
	top.size.y-=4
	panel(top,face,radius)
	draw_line(top.position+Vector2(radius,2),Vector2(top.end.x-radius,top.position.y+2),Color(1,1,1,.27 if face==GOLD else .09),1.5,true)

func symbol(id,p,c):
	match id:
		"edit":
			draw_line(p+Vector2(-10,12),p+Vector2(7,-5),c,7,true)
			draw_line(p+Vector2(-2,-13),p+Vector2(13,2),c,9,true)
			draw_line(p+Vector2(-8,-7),p+Vector2(-1,-12),c,5,true)
		"shop":
			for y in [-7,5]:
				var v=p+Vector2(0,y)
				draw_polyline(PackedVector2Array([v+Vector2(-12,6),v+Vector2(0,-4),v+Vector2(12,6)]),c,5,true)
		"map":
			var pts=PackedVector2Array()
			for v in [Vector2(-13,-9),Vector2(-5,-13),Vector2(5,-9),Vector2(13,-13),Vector2(13,9),Vector2(5,13),Vector2(-5,9),Vector2(-13,13),Vector2(-13,-9)]:
				pts.append(p+v)
			draw_polyline(pts,c,2.5,true)
			for x in [-5,5]: draw_line(p+Vector2(x,-11),p+Vector2(x,11),c,2,true)
		"pin":
			draw_circle(p+Vector2.UP*4,10,c,true,-1,true)
			draw_colored_polygon(PackedVector2Array([p+Vector2(-9,0),p+Vector2(9,0),p+Vector2(0,13)]),c)
			draw_circle(p+Vector2.UP*4,4,NAVY,true,-1,true)
		"service":
			draw_line(p-Vector2(12,0),p+Vector2(12,0),c,6,true)
			draw_line(p-Vector2(0,12),p+Vector2(0,12),c,6,true)
		"cancel":
			for sign_y in [-1,1]:
				var d=Vector2(10,10*sign_y)
				draw_line(p-d,p+d,c,5,true)
		"undo":
			draw_arc(p+Vector2(0,3),12,-PI*.85,PI*.45,24,c,4,true)
			draw_polyline([p+Vector2(-12,-13),p+Vector2(-12,-2),p+Vector2(-1,-2)],c,4,true)
		"heat":
			draw_arc(p+Vector2(0,6),14,PI,TAU,24,c,4,true)
			draw_line(p+Vector2(0,6),p+Vector2(9,-5),c,4,true)
		"pause":
			for x in [-6,6]:
				draw_line(p+Vector2(x,-10),p+Vector2(x,10),c,6,true)

func btn(id,x,y,w,msg,active=false,h=62,sz=21):
	var rect=Rect2(x,y,w,h)
	hits[id]=rect
	var c=NAVY if active else Color("f5f6ef")
	button_face(rect,GOLD if active else NAVY)
	rect.position.y-=2
	y-=2
	if msg=="":
		symbol(id,rect.get_center(),c)
		return
	label(x,y+h*.5+sz*.34,w,msg,sz,c)

func _draw():
	hits.clear()
	var g=game
	if menu.visible or g.mode=="shop": return
	if g.mode=="edit":
		draw_rect(screen,Color(.02,.08,.19,.32))
	panel(Rect2(24,22,318,56),NAVY,25)
	coin(Vector2(55,49))
	var balance:String=shop.amount(g.money)
	label(75,58,115,balance,19 if balance.length()>7 else 23)
	draw_line(Vector2(196,36),Vector2(196,64),Color("4a6070"),2)
	if g.mode=="edit":
		var cost:int=g.build_cost()
		label(201,57,131,"−%d"%cost if cost else "Смета  0",20,GOLD if cost<=g.money else Color("ff9982"))
	else: label(201,57,131,"+%d / мин"%g.income_per_minute(),18,GREEN)
	if g.mode in ["run","broken"]:
		xp.draw_header(self)
		xp.draw_effect(self)
	else:
		var place=g.NAMES[g.level]
		var width=font.get_string_size(place,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+88
		panel(Rect2(640-width*.5,22,width,56),NAVY,25)
		symbol("pin",Vector2(673-width*.5,51),GOLD)
		label(670-width*.5,58,width-32,place,22)
	if g.mode=="run":
		btn("pause",1196,22,60,"",false,56)
		if g.lesson.active:
			draw_controls(g.flow_info())
			g.lesson.draw(self)
			return
		panel(Rect2(956,22,225,56),NAVY,25)
		xp.vehicle_icon(self,Vector2(1005,46),g.target(),false)
		label(1047,57,127,"%d / %d"%[mini(g.traffic,g.GOALS[g.level]),g.GOALS[g.level]] if not g.completed else "Готово",20,GREEN if g.completed else GOLD)
		var flow=g.flow_info()
		draw_controls(flow)
		panel(Rect2(24,618,277,76))
		var load_color:Color=Color("ff8873") if g.stress>=.9 else (GOLD if g.stress>=.72 else GREEN)
		label(31,649,130,"На мосту  %d"%flow[0],18,LIGHT)
		var dial:=Vector2(193,640)
		draw_arc(dial+Vector2.DOWN*6,14,PI,TAU,24,load_color,4,true)
		draw_line(dial+Vector2.DOWN*6,dial+Vector2.DOWN*6+Vector2.from_angle(PI+PI*clampf(g.stress,0.,1.))*11,load_color,3,true)
		label(213,649,77,"%d%%"%int(g.stress*100),22,load_color)
		var bar=Rect2(42,661,241,12)
		draw_style_box(bar_style(Color("0b1c31")),bar)
		bar.size.x*=clampf(g.stress,0.,1.)
		if bar.size.x>1: draw_style_box(bar_style(load_color),bar)
		for entry in [["edit",313,81,"Стройка"],["shop",402,82,"Магазин"],["map",1164,92,"Карта"]]:
			var id:String=entry[0]
			var rect=Rect2(entry[1],618,entry[2],76)
			hits[id]=rect
			var active:bool=id=="edit" or (id=="map" and g.completed)
			button_face(rect,GOLD if active else NAVY)
			symbol(id,rect.get_center()+Vector2(0,-12),NAVY if active else GOLD)
			label(rect.position.x,680,rect.size.x,entry[3],16,NAVY if active else Color.WHITE)
		if g.road_event.kind!="": draw_event(g.road_event)
		if g.work.selected>=0: draw_inspector(g.work.selected)
		if g.popup>0:
			var age:float=1.25-g.popup
			var lift:=smoothstep(0.,.65,age)*16. if g.ui_motion else 0.
			var pop:=1.+.10*sin(clampf(age/.28,0.,1.)*PI) if g.ui_motion else 1.
			draw_set_transform(Vector2(1129,266-lift+ (13 if g.road_event.kind!="" else 0)),0.,Vector2.ONE*pop)
			panel(Rect2(-69,-23,139,47),NAVY,23)
			coin(Vector2(-42,-1))
			label(-25,8,84,"+%d"%g.reward,21,GOLD)
			draw_set_transform(Vector2.ZERO)
	elif g.mode=="edit":
		draw_workshop()
	elif g.mode=="broken":
		btn("pause",1196,22,60,"",false,56)
		if g.failure_time<.75 and g.failed_pair.size()==2:
			var depth=-1.31 if maxf(g.failed_pair[0].y,g.failed_pair[1].y)>0 else 1.31
			for p in g.failed_pair:
				var pos=project(Vector3(p.x,p.y,depth))
				draw_arc(pos,21,0,TAU,32,GOLD,4,true)
		if g.failure_time>.95:
			panel(Rect2(347,143,586,117))
			label(347,193,586,"Мост не выдержал",31)
			label(347,234,586,"Нагрузка %d%%  ·  Возвращаемся к чертежу"%g.failed_percent,20,GOLD)
	else:
		draw_rect(screen,Color(.01,.04,.12,.55))
		panel(Rect2(295,105,690,510),Color("243956"),28)
		label(295,169,690,"Регионы",34)
		if g.mode=="map":
			for i in 6:
				btn("m"+str(i),320+i%2*330,210+int(i/2)*93,308,g.NAMES[i] if i<=g.unlocked else "Закрыто  ·  %d"%(i+1),i==g.level)
			label(300,505,680,"Цель • %d проездов, включая • %s"%[g.GOALS[g.level],g.Progress.NAMES[g.target()]] if not g.completed else "Регион пройден",19,LIGHT)
		btn("close",490,531,300,"Продолжить",true)
	if g.duration>0:
		if g.mode=="edit":
			panel(Rect2(206,94,770,54))
			label(206,129,770,g.notice,20,GOLD)
		else:
			panel(Rect2(230,539,820,54))
			label(230,574,820,g.notice,21,GOLD)

const LIGHT_COLORS:=[Color("68e4a5"), Color("ffd365"), Color("ff7566")]
const LIGHT_IDS:=["green","yellow","red"]

func draw_controls(flow:Array) -> void:
	var g=game
	var ctrl=g.signals
	var waiting:int=ctrl.queue.size()
	var seconds:=floori(ctrl.longest())
	panel(Rect2(24,91,318,60),NAVY,20)
	if waiting:
		label(31,127,178,"Очередь  ·  %d"%waiting,19,GOLD)
		label(211,127,122,"%d с"%seconds,19,Color("ff907c") if seconds>=ctrl.GRACE and ctrl.light==ctrl.Light.RED else LIGHT)
		panel(Rect2(101,162,241,78),NAVY,16)
		for j in mini(waiting,5):
			var idx:int=ctrl.queue[j]
			var pos:=Vector2(128+46*j,184)
			xp.vehicle_icon(self,pos,g.fleet[idx],false,.51)
			if idx in g.road_event.slots: draw_circle(pos+Vector2(16,-9),4,GOLD)
		label(103,228,237,"Репутация  %d%%"%roundi(ctrl.reputation),17,GREEN if ctrl.reputation>=80. else GOLD)
	else:
		xp.vehicle_icon(self,Vector2(70,118),flow[3],false,.75)
		label(108,128,222,("Группа ×%d"%flow[1] if flow[1]>1 else "Одна машина")+"  ·  %d с"%flow[2],18,GOLD if flow[1]>=3 else LIGHT)
		if ctrl.reputation<99.5:
			panel(Rect2(101,162,241,41),NAVY,16)
			label(103,189,237,"Репутация  %d%%"%roundi(ctrl.reputation),17,GREEN if ctrl.reputation>=80. else GOLD)

	# Roadside signal doubles as a shortcut. Keep it above traffic and the left support.
	var deck=project(Vector3(-15.,.35,1.4))
	var pole=Vector2(deck.x-18.,deck.y)
	draw_line(pole,Vector2(pole.x,239),NAVY,8,true)
	draw_line(pole,Vector2(pole.x,239),Color("91aaba"),3,true)
	panel(Rect2(pole.x-22,164,44,106),Color("132334"),14)
	hits["signal_cycle"]=Rect2(pole.x-30,158,60,117)
	var lit:int=ctrl.light
	if ctrl.release_one: lit=0
	for i in 3:
		var lamp=Vector2(pole.x,249-32*i)
		if lit==i: draw_circle(lamp,16,Color(LIGHT_COLORS[i],.25),true,-1,true)
		draw_circle(lamp,11,LIGHT_COLORS[i] if lit==i else Color("405362"),true,-1,true)
		if lit==i: draw_circle(lamp+Vector2(-3,-3),3,Color.WHITE,true,-1,true)

	if g.lesson.active and g.traffic==0: return
	panel(Rect2(493,618,270,76))
	for i in 3:
		var rect=Rect2(500+86*i,625,84,62)
		var selected:bool=ctrl.light==i
		hits[LIGHT_IDS[i]]=rect
		if selected: panel(rect,LIGHT_COLORS[i],14)
		var color=NAVY if selected else LIGHT_COLORS[i]
		var at=rect.get_center()+Vector2(0,-10)
		match i:
			0: draw_colored_polygon([at+Vector2(-7,-10),at+Vector2(10,0),at+Vector2(-7,10)],color)
			1:
				for x in [-9,9]: draw_line(at+Vector2(x,-8),at+Vector2(x,8),color,4,true)
				draw_line(at-Vector2(4,0),at+Vector2(4,0),color,3,true)
			2: draw_rect(Rect2(at-Vector2(8,8),Vector2(16,16)),color)
		label(rect.position.x,678,84,["Пуск","Реже","Стоп"][i],18,color)
	if g.lesson.active: return
	btn("one",775,618,177,"Пропускаю…" if ctrl.release_one else "Пропустить 1",ctrl.release_one,76,18)
	btn("heavy",964,618,187,"Тяжёлые по 1",ctrl.isolate,76,18)

func draw_event(event) -> void:
	var hazard:bool=event.PROTECTION.has(event.kind)
	var pending:bool=not event.active and not event.accepted
	if event.kind=="incident" and pending:
		var weak:int=game.t.health.find(game.t.health.min())
		draw_outline(weak,Color("ff966e"))
	var accent:Color=GOLD if pending else GREEN
	if hazard and not event.accepted: accent=Color("ffaf85")
	var x:=882
	var width:=374
	panel(Rect2(x,90,width,144 if pending else 108),NAVY,20)
	var title:String=event.TITLES[event.kind]
	label(x+13,120,257,title,20,accent)
	var timer:="В пути" if event.in_transit() else "%d с"%ceili(event.remaining)
	label(x+275,120,85,timer,19)
	var detail:String=event.detail()
	if event.bonus>0: detail+="  ·  +%d"%event.bonus
	if hazard and event.accepted: detail="Бригада на месте"
	if event.peak>0 and not event.active:
		detail+="  ·  пик %d%%"%event.peak
	label(x+6,147,width-12,detail,17,Color("ffaf85") if event.peak>100 and not event.active else LIGHT)
	if pending:
		var ratio:float=clampf(event.remaining/event.WARNING,0.,1.)
		draw_line(Vector2(x+18,158),Vector2(x+width-18,158),Color("405b6e"),4,true)
		draw_line(Vector2(x+18,158),Vector2(x+18+(width-36)*ratio,158),accent,4,true)
		if hazard:
			btn("accept_event",x+13,169,width-26,"Вызвать бригаду  ·  %d"%event.PROTECTION[event.kind],true,53,18)
		else:
			btn("skip_event",x+13,169,135,"Пропустить",false,53,17)
			btn("accept_event",x+158,169,203,"Принять",true,53,18)
	else:
		var status:="Скоро начнётся" if not event.active else "Событие началось"
		if event.in_transit(): status="Осталось машин: %d"%event.slots.size()
		elif event.accepted and hazard: status="Повреждения предотвращены"
		elif event.accepted and not event.active: status="Принято  ·  Проверьте мост"
		label(x+6,178,width-12,status,16,accent)

# Draw only the new joints, even when a template adds dozens of beams.
func placed(points:Array) -> void:
	game.sound.cue("wood" if game.work.tool==0 else "weld")
	welds.clear()
	if not game.ui_motion: return
	weld_time=0.
	welds.assign(points)
	welds.sort_custom(func(a,b): return a.x<b.x)

func advance_workshop(dt:float) -> void:
	guide_time+=dt
	if welds.is_empty(): return
	weld_time+=dt
	if weld_time>.63: welds.clear()

func draw_welds() -> void:
	for i in welds.size():
		var delay:=.29*i/maxi(1,welds.size()-1) if welds.size()>2 else 0.
		var age:=(weld_time-delay)/.33
		if age<0. or age>=1.: continue
		var point:=joint(welds[i])
		var glow:=Color("ffe590",1.-age)
		draw_arc(point,12.+18.*ease(age,.5),0,TAU,32,glow,3.,true)
		if game.low_quality: continue
		for ray in 5:
			var dir:=Vector2.from_angle(ray*TAU/5.+i)
			draw_line(point+dir*(15.+age*22.),point+dir*(22.+age*19.),glow,2.5,true)

func draw_material(i:int) -> void:
	var rect:=Rect2(22+i*174,619,164,76)
	hits["t"+str(i)]=rect
	var active:bool=game.work.tool==i
	var ink:=NAVY if active else Color.WHITE
	button_face(rect,GOLD if active else NAVY)
	var center:=rect.get_center()
	if i==3:
		label(rect.position.x,662,164,"Ластик",21,ink)
		return
	var cost:=ceili(game.t.PRICE[i]*(1.-.08*game.upgrades[4]))
	var sample:Color=[Color("bf7840"),Color("dc593d"),Color("77adce")][i]
	draw_set_transform(center+Vector2(-47,0),-.54)
	draw_rect(Rect2(-19,-8,38,16),Color("14253a"))
	draw_rect(Rect2(-18,-6,36,12),sample.darkened(.28))
	for y in [-5,3]: draw_rect(Rect2(-18,y,36,3),sample.lightened(.18))
	for x in [-12,12]:
		draw_circle(Vector2(x,0),2,Color("ffefb5"),true,-1,true)
	draw_set_transform(Vector2.ZERO)
	label(center.x-26,650,94,game.t.LABEL[i],20,ink)
	label(center.x-26,677,94,str(cost),19,NAVY if active else GOLD)

func draw_workshop():
	var g=game
	var w=g.work
	var t=g.t
	var origin=joint(Vector2.ZERO)
	var scale=joint(t.GRID)-origin
	var faint=Color(.91,.97,1.,.76)
	var guide:=Color(.67,.9,1.,.135)
	for col in range(-8,9):
		draw_line(origin+Vector2(col,-4)*scale,origin+Vector2(col,3)*scale,guide,1.3,true)
	for row in range(-4,4):
		if row==0: continue
		draw_line(origin+Vector2(-8,row)*scale,origin+Vector2(8,row)*scale,guide,1.3,true)
		for col in range(-8,9):
			var dot=origin+Vector2(col,row)*scale
			draw_circle(dot,4.7,Color(.02,.12,.17,.68),true,-1,true)
			draw_circle(dot,2.9,faint,true,-1,true)
	for i in t.N:
		if t.bars[i][2]<0:
			draw_dashed_line(origin+Vector2((i-4)*2*scale.x,0),origin+Vector2((i-3)*2*scale.x,0),faint,4,11)
	var hint="Соедините золотые опоры или выберите «Схема»"
	if t.complete():
		hint="Соедините точки треугольниками  ·  Нажмите на балку для улучшения"
		if t.stable:
			var peak=ceili(w.forecast.max()*100)
			hint="%s  ·  Пик %d%%   ·   %s"%[g.Progress.NAMES[g.planning_tier],peak,"Усильте отмеченные секции" if peak>100 else "Запас прочности достаточен"]
			for i in w.forecast.size():
				if w.forecast[i]<=1.: continue
				var bar=t.bars[i]
				var at=joint((t.points[bar[0]]+t.points[bar[1]])*.5)
				draw_circle(at,13,Color("be3228"),true,-1,true)
				label(at.x-12,at.y+7,24,"!",20)
	if g.failed_pair.size()==2:
		var a=g.failed_pair[0]
		var b=g.failed_pair[1]
		var idx=t.find_bar(t.points.find(a),t.points.find(b))
		if idx>=0 and t.bars[idx][2]>=0:
			draw_outline(idx,Color("ff9463"))
			if not t.stable or w.forecast[idx]>1.: hint="Здесь произошёл обрыв  ·  %d%% нагрузки"%g.failed_percent
	if w.selected>=0: draw_outline(w.selected,GOLD)
	var anchor=w.anchor
	if w.down!=w.NONE and w.down.distance_to(w.cursor)>=13:
		anchor=w.grid_point(g.camera,w.down)
	if anchor!=w.NONE:
		var p=joint(anchor)
		var dest=w.grid_point(g.camera,w.cursor)
		if dest!=w.NONE and anchor!=dest:
			var q=joint(dest)
			var road=anchor.y==0 and dest.y==0
			var ok=road or (anchor.distance_to(dest)<=7 and anchor.y*dest.y>=0)
			draw_dashed_line(p,q,GREEN if ok else Color.SALMON,6,12)
			draw_circle(q,11,GREEN if ok else Color.SALMON)
			hint="Дорога  ·  %.1f м"%anchor.distance_to(dest) if road else "Балка  ·  %.1f м  /  7 м"%anchor.distance_to(dest)
		else: hint="Выберите вторую точку"
		draw_circle(p,12,GOLD)
	for i in t.points.size():
		var p=joint(t.points[i])
		var edge=i==0 or i==t.N
		if edge and not t.complete() and g.show_hints and not g.lesson.active:
			var wave:=.5+.5*sin(guide_time*3.) if g.ui_motion else 0.
			draw_circle(p,23+wave*4,Color(GOLD,.20),true,-1,true)
			draw_arc(p,20+wave*4,0,TAU,32,Color(GOLD,.91-.48*wave),2.5,true)
		if anchor==t.points[i]: draw_arc(p,19,0,TAU,32,GOLD,3,true)
		draw_circle(p,16 if edge else 12,NAVY,true,-1,true)
		draw_circle(p,11 if edge else 7,GOLD if edge or anchor==t.points[i] else Color.WHITE,true,-1,true)
	draw_welds()
	if g.lesson.active:
		btn("pause",1196,22,60,"",false,56)
		g.lesson.draw(self)
		return
	if w.tool==4: hint="Ремонт  ·  Коснитесь изношенной секции"
	var status:=""
	if g.road_event.kind!="": status=g.road_event.TITLES[g.road_event.kind]+"  ·  Пауза"
	if g.recovery_credit>0: status="Резерв на ремонт  +%d"%g.recovery_credit
	if status!="":
		panel(Rect2(990,94,266,54))
		label(990,129,266,status,16,GREEN if g.recovery_credit>0 else GOLD)
	if g.duration<=0 and (g.show_hints or not g.failed_pair.is_empty()):
		var span:=770 if status!="" else 868
		panel(Rect2(206,94,span,54))
		label(206,129,span,hint,19,GOLD if g.money<g.build_cost() else LIGHT)
	btn("pause",1196,22,60,"",false,56)
	btn("flow",24,91,170,"Плотный +22%" if w.rush else "Поток • обычный",w.rush,56,17)
	btn("heat",900,22,65,"",w.heat,56,18)
	btn("template",977,22,126,"Схема",g.first_build and not t.complete(),56,20)
	if not g.first_build and g.failed_pair.is_empty(): btn("cancel",1114,22,65,"",false,56,19)
	for i in 4: draw_material(i)
	btn("service",714,619,62,"",w.tool==4,76)
	btn("undo",783,619,60,"",false,76)
	btn("clear",848,619,141,"Очистить",false,76)
	var ready_to_run:bool=t.stable and t.complete() and g.money>=g.build_cost()
	var start:=Rect2(1000,619,258,76)
	hits.run=start
	var warning:bool=ready_to_run and w.forecast.max()>1.
	button_face(start,(GOLD if warning else GREEN) if ready_to_run else NAVY)
	var ink:=NAVY if ready_to_run else LIGHT
	if warning:
		label(1000,649,258,"Открыть мост  ·  %d"%g.build_cost(),20,ink)
		label(1000,676,258,"Риск перегрузки",17,ink)
	else: label(1000,662,258,"Открыть мост  ·  %d"%g.build_cost(),21,ink)
	if w.selected>=0: draw_inspector(w.selected)

func draw_outline(i,color):
	var b=game.t.bars[i]
	var p=joint(game.t.points[b[0]])
	var q=joint(game.t.points[b[1]])
	draw_line(p,q,color,23,true)
	draw_line(p,q,NAVY,16,true)
	draw_line(p,q,game.beams[i].material_override.albedo_color,11,true)

func draw_inspector(i):
	var g=game
	var t=g.t
	var b=t.bars[i]
	var mat=b[2]
	var p=t.points[b[0]]
	var q=t.points[b[1]]
	var center=project(Vector3((p.x+q.x)*.5,(p.y+q.y)*.5,g.beams[i].position.z))
	var y:float=center.y+68 if center.y<249 else center.y-68
	var at=Vector2(clampf(center.x,80,1200),clampf(y,207,531))
	var quick=g.mode=="run"
	var repair=mat==2 and t.repair_cost(i)>0
	var price=g.quick_cost(i)
	if not quick:
		price=g.work.charge(t,i,mini(mat+1,2),1.)-g.work.charge(t,i,mat,t.health[i])
	var rect=Rect2(at-Vector2(55,33),Vector2(110,66))
	panel(rect,NAVY,25)
	if mat==2 and not repair:
		label(rect.position.x,at.y+7,110,"MAX",21,GREEN)
		return
	hits["quick" if quick else ("fix" if repair else "upgrade")]=rect
	var tint=GREEN if price+(0 if quick else g.work.total)<=g.money+g.recovery_credit else Color("ff977c")
	var base=at-Vector2(24,0)
	draw_circle(base,24,tint,true,-1,true)
	var lift=sin(g.valley.phase*6.)*3. if g.ui_motion else 0.
	draw_set_transform(base+Vector2(0,lift))
	if repair:
		draw_line(Vector2(-11,0),Vector2(11,0),NAVY,6,true)
		draw_line(Vector2(0,-11),Vector2(0,11),NAVY,6,true)
	else:
		draw_colored_polygon([Vector2(0,-14),Vector2(14,0),Vector2(6,0),Vector2(6,12),Vector2(-6,12),Vector2(-6,0),Vector2(-14,0)],NAVY)
	draw_set_transform(Vector2.ZERO)
	label(at.x,at.y+7,49,str(price),20,GOLD)

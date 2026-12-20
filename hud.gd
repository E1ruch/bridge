extends Control
var game
var hits={}
const NAVY=Color("1c3041")
const GOLD=Color("f4bf62")
const GREEN=Color("97dcbb")
const LIGHT=Color("c8d9dd")
var font=FontVariation.new()
var styles={}
var shop=preload("res://upgrade_shop.gd").new()

func _ready():
	font.base_font=ThemeDB.fallback_font
	font.variation_embolden=.33
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(1280,720)
	shop.game=game
	add_child(shop)

func panel(rect,c=NAVY,r=18):
	var key=[c,r]
	if not styles.has(key):
		var s=StyleBoxFlat.new()
		s.bg_color=c
		s.set_corner_radius_all(r)
		s.set_border_width_all(1)
		s.border_color=Color(1,1,1,.16)
		s.shadow_size=5
		s.shadow_offset=Vector2(0,3)
		s.shadow_color=Color(.04,.09,.16,.22)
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
	draw_circle(p+Vector2.DOWN*2,16,Color("99582a"),true,-1,true)
	draw_circle(p,16,Color("ffdc86"),true,-1,true)
	draw_circle(p,13,Color("e99c40"),true,-1,true)
	var star=PackedVector2Array()
	for i in 10:
		star.append(p+Vector2.UP.rotated(i*PI/5)*(10 if i%2==0 else 5))
	draw_colored_polygon(star,Color("fff1ba"))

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
		"pause":
			for x in [-6,6]:
				draw_line(p+Vector2(x,-10),p+Vector2(x,10),c,6,true)

func btn(id,x,y,w,msg,active=false,h=62,sz=21):
	var rect=Rect2(x,y,w,h)
	hits[id]=rect
	var c=NAVY if active else Color("f5f6ef")
	panel(rect,GOLD if active else NAVY,18)
	if id=="pause":
		symbol(id,rect.get_center(),c)
		return
	if game.mode=="run" and id in ["edit","shop","map"]:
		var left=x+(w-font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x-44)*.5
		symbol(id,Vector2(left+14,y+h*.5),c)
		x+=43
		w-=43
	label(x,y+h*.5+sz*.34,w,msg,sz,c)

func _draw():
	hits.clear()
	var g=game
	if g.mode=="shop": return
	if g.mode=="edit":
		draw_rect(Rect2(0,0,1280,720),Color(.02,.08,.19,.32))
	panel(Rect2(24,22,318,56),NAVY,25)
	coin(Vector2(55,49))
	label(75,58,115,str(g.money),23)
	draw_line(Vector2(196,36),Vector2(196,64),Color("4a6070"),2)
	if g.mode=="edit":
		label(201,57,131,"−%d"%g.work.total,20,GOLD)
	else: label(201,57,131,"+%d / мин"%int(g.rate()*g.speed()*6),18,GREEN)
	var place=g.NAMES[g.level]
	var width=font.get_string_size(place,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+88
	panel(Rect2(640-width*.5,22,width,56),NAVY,25)
	symbol("pin",Vector2(673-width*.5,51),GOLD)
	label(670-width*.5,58,width-32,place,22)
	if g.mode=="run":
		btn("pause",1196,22,60,"",false,56)
		panel(Rect2(956,22,225,56),NAVY,25)
		label(956,57,225,"Проехало  %d / 12"%g.traffic if g.traffic<12 else "Город вырос",19)
		panel(Rect2(24,618,277,76))
		label(38,649,135,"Нагрузка",21)
		label(191,649,92,"%d%%"%int(g.stress*100),22,GOLD if g.stress>.72 else GREEN)
		var bar=Rect2(47,662,231,11)
		draw_style_box(bar_style(Color("42586a")),bar)
		bar.size.x*=clampf(g.stress,0.,1.)
		if bar.size.x>1:
			draw_style_box(bar_style(GREEN if g.stress<.72 else GOLD),bar)
		btn("edit",372,618,248,"Строить",true,76,25)
		btn("shop",636,618,248,"Улучшить",false,76,25)
		btn("map",1090,618,165,"Карта",false,76,23)
		if g.popup>0:
			var y=176+g.popup*25
			panel(Rect2(1060,y,139,47),NAVY,23)
			coin(Vector2(1087,y+22))
			label(1104,y+31,84,"+%d"%g.reward,21,GOLD)
	elif g.mode=="edit":
		draw_workshop()
	elif g.mode=="broken":
		if g.failure_time<.75 and g.failed_pair.size()==2:
			var depth=-1.31 if maxf(g.failed_pair[0].y,g.failed_pair[1].y)>0 else 1.31
			for p in g.failed_pair:
				var pos=g.camera.unproject_position(Vector3(p.x,p.y,depth))
				draw_arc(pos,21,0,TAU,32,GOLD,4,true)
		if g.failure_time>2.0:
			panel(Rect2(345,225,590,244))
			label(345,286,590,"Мост не выдержал",34)
			label(345,328,590,"Пиковая нагрузка  %d%%  •  Проверьте балки"%g.failed_percent,20,LIGHT)
			btn("edit",371,372,251,"Перестроить",true)
			btn("repair",640,372,269,"Базовый мост")
	else:
		draw_rect(Rect2(0,0,1280,720),Color(.01,.04,.12,.55))
		panel(Rect2(295,105,690,510),Color("243956"),28)
		label(295,169,690,{"map":"Регионы","pause":"Пауза"}[g.mode],34)
		if g.mode=="map":
			for i in 6:
				btn("m"+str(i),320+i%2*330,210+int(i/2)*93,308,g.NAMES[i] if i<=g.unlocked else "Закрыто  ·  %d"%(i+1),i==g.level)
			label(300,505,680,"Пропустите 12 машин, чтобы открыть следующий регион",19,LIGHT)
		if g.mode=="pause":
			btn("quality",405,425,470,"Графика • экономная" if g.low_quality else "Графика • высокая",false,64)
			for i in 3:
				label(300,258+i*65,680,["Каждая машина приносит монеты.","В стройке соединяйте узлы треугольниками.","Жёлтые балки близки к пределу нагрузки."][i],22)
		btn("close",490,531,300,"Продолжить",true)
	if g.duration>0:
		var y=95 if g.mode=="edit" else 539
		panel(Rect2(230,y,820,54))
		label(230,y+35,820,g.notice,21,GOLD)

func draw_workshop():
	var g=game
	var w=g.work
	var t=g.t
	var origin=w.project(g.camera,Vector2.ZERO)
	var scale=w.project(g.camera,t.GRID)-origin
	var faint=Color(.95,.98,1.,.47)
	for row in range(-4,4):
		for col in range(-8,9):
			if row==0: continue
			var dot=origin+Vector2(col,row)*scale
			draw_circle(dot,3.8,Color(.02,.12,.17,.4),true,-1,true)
			draw_circle(dot,2.4,faint,true,-1,true)
	for i in t.N:
		if t.bars[i][2]<0:
			draw_dashed_line(origin+Vector2((i-4)*2*scale.x,0),origin+Vector2((i-3)*2*scale.x,0),faint,4,11)
	var hint="Соедините золотые опоры или нажмите «Схема» для быстрого старта"
	if t.complete():
		hint="Соедините точки треугольниками  ·  Нажмите на балку для улучшения"
		if t.stable:
			hint="Прогноз нагрузки  %d%%   ·   Остаток  %d   ·   Коснитесь балки для улучшения"%[ceili(w.forecast.max()*100),g.money-w.total]
	if g.failed_pair.size()==2:
		var a=g.failed_pair[0]
		var b=g.failed_pair[1]
		var idx=t.find_bar(t.points.find(a),t.points.find(b))
		if idx>=0 and t.bars[idx][2]>=0:
			draw_outline(idx,Color("ff9463"))
			hint="Место отказа  ·  %d%% нагрузки в прошлом испытании"%g.failed_percent
	if w.selected>=0: draw_outline(w.selected,GOLD)
	var anchor=w.anchor
	if w.down!=w.NONE and w.down.distance_to(w.cursor)>=13:
		anchor=w.grid_point(g.camera,w.down)
	if anchor!=w.NONE:
		var p=w.project(g.camera,anchor)
		var dest=w.grid_point(g.camera,w.cursor)
		if dest!=w.NONE and anchor!=dest:
			var q=w.project(g.camera,dest)
			var road=anchor.y==0 and dest.y==0
			var ok=road or (anchor.distance_to(dest)<=7 and anchor.y*dest.y>=0)
			draw_dashed_line(p,q,GREEN if ok else Color.SALMON,6,12)
			draw_circle(q,11,GREEN if ok else Color.SALMON)
			hint="Дорога  ·  %.1f м"%anchor.distance_to(dest) if road else "Балка  ·  %.1f м  /  7 м"%anchor.distance_to(dest)
		else: hint="Выберите вторую точку"
		draw_circle(p,12,GOLD)
	for i in t.points.size():
		var p=w.project(g.camera,t.points[i])
		var edge=i==0 or i==t.N
		draw_circle(p,16 if edge else 12,NAVY,true,-1,true)
		draw_circle(p,11 if edge else 7,GOLD if edge or anchor==t.points[i] else Color.WHITE,true,-1,true)
	if g.duration<=0:
		panel(Rect2(206,95,868,54))
		label(206,130,868,hint,19,GOLD if g.money<w.total else LIGHT)
	btn("heat",858,22,131,"Нагрузка",w.heat,56,18)
	btn("template",1000,22,126,"Схема",false,56,19)
	if not g.first_build: btn("cancel",1137,22,119,"Отмена",false,56,19)
	for i in 4:
		btn("t"+str(i),22+i*174,625,164,["Дерево  20","Сталь  45","Сплав  80","Ластик"][i],i==w.tool,68,20)
	btn("undo",718,625,120,"Назад",false,68)
	btn("clear",848,625,141,"Очистить",false,68)
	btn("run",1000,625,258,"Испытать  ·  %d"%w.total,true,68,21)
	if w.selected>=0: draw_inspector(w.selected)

func draw_outline(i,color):
	var b=game.t.bars[i]
	var p=game.work.project(game.camera,game.t.points[b[0]])
	var q=game.work.project(game.camera,game.t.points[b[1]])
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
	var x=846 if p.x+q.x<0 else 28
	var y=177
	panel(Rect2(x,y,406,402),Color("23394c"),24)
	label(x+10,y+44,317,("Секция дороги" if i<t.N else "Балка")+"  ·  "+t.LABEL[mat],22)
	btn("dismiss",x+337,y+12,55,"×",false,52,30)
	var estimated="—"
	if t.stable: estimated="%d%%"%ceili(g.work.forecast[i]*100.)
	label(x,y+94,406,"Длина  %.2f м     •     Нагрузка  %s"%[p.distance_to(q),estimated],19,LIGHT)
	label(x,y+132,406,"Состояние   %d%%"%floori(t.health[i]*100.),20)
	var bar=Rect2(x+25,y+149,356,10)
	draw_style_box(bar_style(Color("42586a")),bar)
	bar.size.x*=t.health[i]
	draw_style_box(bar_style(GREEN if t.health[i]>.6 else GOLD),bar)
	if mat<2:
		var next=t.LABEL[mat+1]
		var price=g.work.charge(t,i,mat+1,1.)-g.work.charge(t,i,mat,t.health[i])
		btn("upgrade",x+21,y+181,364,"Улучшить  →  %s  ·  %d"%[next,price],true,64,20)
	else: label(x,y+221,406,"Максимальный уровень",20,GREEN)
	if t.repair_cost(i)>0:
		btn("fix",x+21,y+257,364,"Ремонт  ·  %d"%t.repair_cost(i),false,58,20)
	else: label(x,y+292,406,"Ремонт не требуется",19,LIGHT)
	btn("remove",x+21,y+327,364,"Демонтировать",false,56,19)

extends RefCounted

const Truss=preload("res://truss.gd")
const LEFT:=Vector2(-15,0)
const RIGHT:=LEFT+Vector2(Truss.STEP,0)
const TIP:=LEFT+Vector2(Truss.STEP*.5,-Truss.DEPTH)
const LINKS:=[[LEFT,RIGHT],[LEFT,TIP],[TIP,RIGHT]]
const STEEL_BEAM:=21
enum Step { ROAD, BRACE, TRIANGLE, PLAN, OPEN, CROSS, STOP, SELECT, UPGRADE, GO }
const TEXT:=[
	["Первый пролёт","Соедините точки 1 и 2 двумя касаниями или проведите линию."],
	["Первая балка","Соедините левую опору с точкой под дорогой."],
	["Замкните треугольник","Соедините нижнюю точку с дорогой. Треугольник держит форму."],
	["Достройте мост","Нажмите «Схема», чтобы повторить конструкцию до другого берега."],
	["Откройте движение","Смета слева вверху. Балку со знаком «!» усилим перед рейсом микроавтобуса."],
	["Первый рейс","Когда машина доедет до правого берега, вы получите монеты."],
	["Первые монеты","Нажмите «Стоп», чтобы закрыть въезд на мост."],
	["Подготовьте мост к микроавтобусу","Нажмите на слабую балку. Пока учитесь, штрафов за очередь нет."],
	["Замените сталь на сплав","Нажмите на стрелку. Рядом указана цена усиления."],
	["Мост усилен","Нажмите «Пуск». Микроавтобусы вдвое тяжелее легковушек."]
]
var active:=false
var pending:=0

# Derive the lesson from the live draft, including after a save or a pause.
func step(g) -> int:
	if g.mode=="edit":
		if g.t.complete(): return Step.OPEN
		if g.t.bars[0][2]<0: return Step.ROAD
		return mini(Step.PLAN,Step.BRACE+g.t.bars.size()-Truss.N)
	if g.traffic==0: return Step.CROSS
	if g.signals.light!=g.signals.Light.RED: return Step.STOP
	if g.t.bars[STEEL_BEAM][2]==2: return Step.GO
	return Step.UPGRADE if g.work.selected==STEEL_BEAM else Step.SELECT

func defer_xp(g,events:Array) -> void:
	# Leave the first fleet at level one until the player reinforces the bridge.
	pending=maxi(0,g.progress.xp-90)
	g.progress.xp-=pending
	if pending>0:
		events.clear()
		events.append({"index":STEEL_BEAM,"amount":g.progress.xp})

func pointer(g,pos:Vector2,pressed:bool) -> void:
	var stage:=step(g)
	var w=g.work
	if stage==Step.SELECT and pressed:
		var pair:=beam_points(g)
		var p:Vector2=g.hud.local_point(pos)
		if Geometry2D.get_closest_point_to_segment(p,pair[0],pair[1]).distance_to(p)<=30:
			w.selected=STEEL_BEAM
		return
	if stage>=LINKS.size(): return
	var link:Array=LINKS[stage]
	var local:Vector2=g.hud.local_point(pos)
	var a:Vector2=g.hud.joint(link[0])
	var b:Vector2=g.hud.joint(link[1])
	if pressed:
		if local.distance_to(a)<=44: w.anchor=link[0]
		return
	if w.anchor!=link[0] or local.distance_to(b)>44: return
	w.reset_pointer()
	if w.connect_grid(g.t,link[0],link[1])=="":
		g.hud.placed(link)
		g.rebuild()
		g.save()

func beam_points(g) -> Array:
	var bar:Array=g.t.bars[STEEL_BEAM]
	return [g.hud.joint(g.t.points[bar[0]]),g.hud.joint(g.t.points[bar[1]])]

func draw(h) -> void:
	var g=h.game
	var stage:=step(g)
	var pulse:=.5+.5*sin(g.valley.phase*4.) if g.ui_motion else 0.
	var key:=""
	h.btn("skip_lesson",973,22,203,"Пропустить",false,56,19)
	if stage<LINKS.size():
		var pair:Array=LINKS[stage]
		var a:Vector2=h.joint(pair[0])
		var b:Vector2=h.joint(pair[1])
		h.draw_dashed_line(a,b,h.GOLD,5.,10.)
		for i in 2:
			var p:=a if i==0 else b
			if i==int(g.work.anchor==pair[0]):
				h.draw_arc(p,30.+pulse*5.,0,TAU,36,h.GOLD,4.,true)
			h.draw_circle(p,22,h.GOLD if i==0 else h.GREEN,true,-1,true)
			h.label(p.x-21,p.y+8,42,str(i+1),22,h.NAVY)
	elif stage==Step.PLAN:
		h.btn("template",536,616,208,"Схема",true,76)
		key="template"
	elif stage==Step.OPEN:
		h.btn("run",479,616,322,"Открыть мост  ·  %d"%g.build_cost(),true,76)
		key="run"
	elif stage in [Step.STOP,Step.GO]:
		key="red" if stage==Step.STOP else "green"
	elif stage in [Step.SELECT,Step.UPGRADE]:
		var pair:=beam_points(g)
		h.draw_outline(STEEL_BEAM,h.GOLD)
		if stage==Step.SELECT:
			h.draw_arc((pair[0]+pair[1])*.5,26.+pulse*5.,0,TAU,40,h.GOLD,4.,true)
		else:
			h.draw_inspector(STEEL_BEAM)
			key="quick"
	if key!="":
		var rect:Rect2=h.hits[key]
		h.draw_rect(rect.grow(4.+pulse*3.),h.GOLD,false,3.,true)
	for id in h.hits.keys():
		if id not in ["pause","skip_lesson",key]: h.hits.erase(id)
	var driving:bool=g.mode=="run"
	var left:=355 if driving else 164
	var width:=837 if driving else 952
	h.panel(Rect2(left,111,width,110),h.NAVY,24)
	h.label(left+18,157,108,"%d / %d"%[stage+1,TEXT.size()],22,h.GOLD)
	for i in TEXT.size():
		h.draw_circle(Vector2(left+26+i*10,182),3.7,h.GOLD if i<=stage else Color("50647a"))
	var title:String=TEXT[stage][0]
	if stage==Step.STOP: title+="  +%d"%g.rate()
	h.label(left+130,153,width-144,title,24,h.GREEN)
	var hint:String=TEXT[stage][1]
	if g.duration>0 and g.notice.begins_with("Не удалось"): hint=g.notice
	h.label(left+130,191,width-144,hint,18,h.LIGHT)

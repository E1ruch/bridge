extends RefCounted

const Truss=preload("res://truss.gd")
const HISTORY:=2.4
const REPORT_AT:=2.8
const RED:=Color("ff907c")
var frames:Array=[]
var clock:=0.
var replay:=false
var report:=false
var failed:=-1
var vehicle_kinds:Array[int]=[]
var event_name:=""
var material:=0
var condition:=1.
var cause:=""
var advice:=""
var peak:=0.
var repaired_peak:=0.
var water_y:=-7.3
var impact_times:Dictionary={}
var fragments:Array[Node3D]=[]
var bursts:Array=[]

func reset_history() -> void:
	frames.clear()
	clock=0.

func record(g,dt:float,loads:Array,force:=false) -> void:
	# Bounded history of visual samples, independent of the simulation tick rate.
	if force or frames.is_empty() or clock-frames.back()[0]>=.049:
		frames.append([clock,g.signals.x.duplicate(),loads])
		while frames.size()>1 and clock-frames[0][0]>HISTORY: frames.pop_front()
	clock+=dt

func capture(g,loads:Array) -> void:
	record(g,0.,loads,true)
	water_y=g.valley.water.position.y
	for i in g.fleet.size():
		if g.signals.x[i]>=-15. and g.signals.x[i]<15.:
			vehicle_kinds.append(g.fleet[i])
	if g.road_event.active or g.road_event.in_transit():
		event_name=g.road_event.TITLES.get(g.road_event.kind,"")
	if loads.is_empty():
		cause="Потеря устойчивости"
		advice="Соедините узлы треугольниками и проверьте опоры."
		return
	peak=loads.max()
	failed=loads.find(peak)
	material=g.t.bars[failed][2]
	condition=g.t.health[failed]
	# At fixed geometry, the wear factor is the only health term in Truss.loads.
	var capacity:float=.40+.60*condition
	var survey=preload("res://workshop.gd").new()
	survey.rush=g.rush
	survey.update(g.t,g.fleet_load(g.flow_tier),1.,g.signals)
	repaired_peak=survey.forecast[failed]*capacity
	if maxf(peak*capacity,repaired_peak)<=1.:
		cause="Износ снизил прочность"
		advice="Отремонтируйте отмеченную секцию."
	elif material<2:
		cause="Недостаточный запас прочности"
		advice="Замените %s на %s."%["дерево" if material==0 else "сталь","сталь" if material==0 else "сплав"]
	else:
		cause="Перегрузка усиленной секции"
		advice="Добавьте связи у места разрыва."
	advice+=" Снизьте плотность потока." if g.rush else " Проверьте прогноз."

func split_beam(g) -> void:
	if failed<0: return
	var beam:MeshInstance3D=g.beams[failed]
	for side in [-1,1]:
		var half:MeshInstance3D=beam.duplicate()
		half.scale.x*=.49
		half.position+=beam.transform.basis.x*(side*.25)
		g.bridge.add_child(half)
		fragments.append(half)
		half.hide()

func clear_bursts() -> void:
	for burst in bursts:
		if is_instance_valid(burst): burst.queue_free()
	bursts.clear()

func start_replay(g) -> void:
	clear_bursts()
	report=false
	replay=true
	impact_times.clear()
	g.splashed.clear()
	g.failure_time=frames.front()[0]-frames.back()[0]
	for entry in g.falling:
		var piece:Node3D=entry[0]
		piece.position=entry[1]
		piece.rotation.z=entry[2]
		piece.visible=piece not in fragments
	seek(g)

func seek(g) -> void:
	var stamp:float=frames.back()[0]+g.failure_time
	var index:=0
	while index<frames.size()-1 and frames[index+1][0]<=stamp: index+=1
	var a:Array=frames[index]
	var b:Array=frames[mini(index+1,frames.size()-1)]
	var weight:=clampf((stamp-a[0])/maxf(.0001,b[0]-a[0]),0.,1.)
	for i in g.cars.size():
		# Never interpolate the return trip around the offscreen route.
		var x:float=a[1][i]
		g.cars[i].position.x=lerpf(x,b[1][i],weight) if b[1][i]>=x else x
	g.paint(a[2])
	if failed>=0: g.beams[failed].material_override.albedo_color=Color("ff502c")

func shake(g,time:float) -> void:
	var strength:=0.
	if g.ui_motion and time>=0.:
		strength=.105*exp(-5.*time)
		if time>.43: strength+=.16*exp(-4.6*(time-.43))
		if time>1.3: strength+=.058*exp(-5.*(time-1.3))
	if time>=2.: strength=0.
	g.camera.h_offset=strength*sin(71.*time)
	g.camera.v_offset=strength*cos(53.*time)

func warn(h) -> void:
	if frames.is_empty(): return
	var loads:Array=frames.back()[2]
	if loads.is_empty() or loads.max()<.90: return
	var beam:MeshInstance3D=h.game.beams[loads.find(loads.max())]
	var center:Vector2=h.project(beam.position)
	var pulse:float=sin(clock*12.) if h.game.ui_motion else 0.
	h.draw_arc(center,20.+pulse*3.,0,TAU,32,h.GOLD,3,true)
	h.draw_set_transform(center,-beam.rotation.z)
	h.draw_polyline([Vector2(-4,-8),Vector2(3,-2),Vector2(-2,1),Vector2(5,8)],h.NAVY,4,true)
	h.draw_set_transform(Vector2.ZERO)

func draw(h) -> void:
	var g=h.game
	var time:float=g.failure_time
	if report:
		draw_report(h)
		return
	if failed>=0 and time<.55:
		var pair:Array=g.failed_pair
		var z:float=g.beams[failed].position.z
		var drop:float=.72*smoothstep(0.,.43,time)
		var a:Vector2=h.project(Vector3(pair[0].x,pair[0].y-drop,z))
		var b:Vector2=h.project(Vector3(pair[1].x,pair[1].y-drop,z))
		h.draw_line(a,b,Color(1,.34,.12,.43),22,true)
		for p in [a,b]: h.draw_arc(p,18,0,TAU,32,h.GOLD,4,true)
		if time>=0. and g.ui_motion:
			var center:Vector2=(a+b)*.5
			for i in (10 if g.low_quality else 24):
				var age:=time-float(i%4)*.03
				if age<0.: continue
				var velocity:=Vector2.from_angle(2.4*i)*float(90+i*37%230)
				var pos:=center+velocity*age+Vector2.DOWN*360*age*age
				var tint:Color=Color("d89b62") if material==0 else (h.GOLD if i%2 else Color("fff7d9"))
				h.draw_line(pos,pos+velocity*.045,Color(tint,1.-age/.56),5 if material==0 else 3,true)
	if g.ui_motion:
		for bin_id in impact_times:
			var age:float=time-impact_times[bin_id]
			if age<0. or age>.78: continue
			var p:Vector2=h.project(Vector3(g.splashed[bin_id],water_y,1.3))
			h.draw_set_transform(p,0.,Vector2(1,.21))
			h.draw_arc(Vector2.ZERO,14+age*102,0,TAU,40,Color(.85,1.,1.,.8-age),4,true)
			h.draw_set_transform(Vector2.ZERO)
	h.panel(Rect2(399,102,482,55))
	var text:="Обрыв  ·  Нагрузка %d%%"%g.failed_percent if failed>=0 else "Потеря устойчивости"
	if replay: text="Повтор  ×0,5    ·    "+("%.1f с до обрыва"%-time if time<0 else "Обрушение")
	h.label(399,138,482,text,21,h.GOLD)
	h.btn("review",1019,618,236,"К разбору",false,72)

func draw_report(h) -> void:
	var g=h.game
	h.draw_rect(h.screen,Color(.02,.055,.10,.55))
	h.panel(Rect2(215,92,850,550),h.NAVY,30)
	h.label(235,145,810,"Мост не выдержал",33)
	h.label(235,183,810,cause,22,RED)
	if failed>=0:
		var location:="слева" if g.failed_x< -5. else ("справа" if g.failed_x>5. else "в центре")
		var part:="Дорога" if failed<Truss.N else "Балка"
		h.label(235,220,810,"%s %s   ·   %s   ·   Состояние %d%%"%[part,location,Truss.LABEL[material],roundi(condition*100.)],20,h.LIGHT)
		h.panel(Rect2(250,242,780,66),Color("102438"),16)
		h.label(265,284,250,"Нагрузка  %d%%"%g.failed_percent,23,RED)
		h.draw_rect(Rect2(531,269,455,12),Color("354f63"))
		h.draw_rect(Rect2(531,269,455*minf(peak/1.3,1.),12),RED)
		h.draw_line(Vector2(881,260),Vector2(881,290),Color.WHITE,3)
	h.label(235,349,810,"На мосту  ·  %d"%vehicle_kinds.size()+("     /     "+event_name if event_name!="" else ""),20,h.LIGHT)
	for i in vehicle_kinds.size():
		h.xp.vehicle_icon(h,Vector2(640+(i-(vehicle_kinds.size()-1)*.5)*75,385),vehicle_kinds[i],false,.82)
	h.draw_line(Vector2(255,419),Vector2(1025,419),Color("48647a"),2)
	var forecast:="Что изменить"
	if failed>=0: forecast="Пик на этой секции после ремонта  ·  %d%%"%ceili(repaired_peak*100)
	h.label(235,458,810,forecast,20,h.GREEN if repaired_peak<=1. else h.GOLD)
	h.label(230,496,820,advice,18)
	h.btn("replay",256,538,324,"Повтор аварии",false,75)
	h.btn("rebuild_bridge",596,538,428,"К чертежу",true,75)

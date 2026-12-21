extends Node3D
const Valley=preload("res://valley.gd")
const Truss=preload("res://truss.gd")
const SAVE="user://bridge_v1.json"
const Progress=preload("res://progression.gd")
var progress=Progress.new()
var sound=preload("res://soundscape.gd").new()
const Tutorial=preload("res://tutorial.gd")
var lesson=Tutorial.new()
const RoadEvents=preload("res://road_events.gd")
var road_event=RoadEvents.new()
const Contracts=preload("res://contracts.gd")
var contracts=Contracts.new()
var admitted:=0
var rush:=false
const TrafficControl=preload("res://traffic_control.gd")
var signals=TrafficControl.new()
var road_phase:=-15.
var flow_tier:=0
var desired_fleet:Array=[]
var recovery_credit:=0
var planning_tier:=0
var fleet:Array=[]
var masses:Array=[]
var save_blocked:=false
var save_path:=SAVE
const NAMES=["Сосновая долина","Высокий перевал","Красные пески","Северный порт","Мегаполис","Вулкан"]
var camera=Camera3D.new()
var valley
var hud
var t=Truss.new()
var bridge=Node3D.new()
var beams=[]
var cars=[]
var mode="run"
var money=1500
var level=0
var unlocked=0
# Keep the original save indices, including the retired strength bonus in slot 2.
const UPGRADE_PRICES={0:135,1:110,3:150,4:90,5:75,6:120}
const GOALS=[12,15,18,21,24,28]
var completed=false
const UPGRADE_LIMIT=5
var upgrades=[0,0,0,0,0,0,0]
var records={}
var traffic=0
var stress=0.0
var work=preload("res://workshop.gd").new()
var first_build=false
var draft={}
const CrashReview=preload("res://crash_review.gd")
var crash=CrashReview.new()
var failure_time:=0.
var failed_pair=[]
var failed_x=0.0
var failed_percent=0
var falling=[]
var splashed={}

var notice=""
var duration=0.0
var autosave=0.0
var saved_design={}
var approved=true
var missing=false
var popup=0.0
var reward=0
var last_income=0
var testing=false
var low_quality=false
var show_hints:=true
var ui_motion:=true
var has_session:=false
const TitleScene=preload("res://title_scene.gd")
var title_scene:TitleScene

func apply_quality():
	get_viewport().msaa_3d=Viewport.MSAA_DISABLED if low_quality else Viewport.MSAA_4X
	valley.quality(low_quality)


func _ready():
	get_tree().quit_on_go_back=false
	testing="--test-game" in OS.get_cmdline_user_args()
	add_child(sound)
	add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=19.125
	camera.near=8.0
	camera.far=145.0
	camera.position=Vector3(0,10,50)
	camera.look_at(Vector3(0,-.55,0))
	add_child(bridge)
	if not testing:
		first_build=true
		restore()
	load_level(level)
	if has_session: save()
	hud=preload("res://hud.gd").new()
	hud.game=self
	add_child(hud)
	if testing: call_deferred("smoke")
	else: hud.menu.open("main")

func base_design():
	var design=Truss.new()
	# Later contracts supply only the reinforcements needed by the previous fleet.
	if level>0:
		design.prepare()
		var survey=preload("res://workshop.gd").new()
		survey.update(design,Progress.masses(level),1.)
		for i in design.bars.size():
			if survey.forecast[i]>1.: design.bars[i][2]=2
	return design

func target() -> int:
	return mini(level+1,Progress.MASS.size()-1)

func fleet_load(tier:int) -> Array:
	var loads=Progress.masses(tier)
	if level==5:
		for i in loads.size(): loads[i]*=1.24
	return loads

func set_fleet(tier:int,phase:float=-15.,state:Dictionary={}) -> void:
	for car in cars:
		car.hide()
		car.queue_free()
	cars.clear()
	valley.wheels.clear()
	valley.shadows.clear()
	signals.reset(phase,rush)
	if not state.is_empty(): signals.restore(state)
	road_phase=signals.x[1]
	flow_tier=tier
	desired_fleet=Progress.kinds(tier)
	fleet=desired_fleet.duplicate()
	masses=fleet_load(tier)
	for i in fleet.size():
		var tag=road_event.special(i)
		if tag!="":
			fleet[i]=road_event.vehicle
			masses[i]=road_event.special_mass(level)
		var car=valley.car(fleet[i],i%4,tag)
		car.set_meta("slot",i)
		valley.add_child(car)
		car.position=Vector3(signals.x[i],.36,0)
		cars.append(car)

func update_flow() -> void:
	var tier:=Progress.unlocked(progress.xp)
	if tier!=flow_tier:
		flow_tier=tier
		desired_fleet=Progress.kinds(tier)
		say("На маршруте • "+Progress.NAMES[tier],3.)
	# Never change the model or weight of a vehicle in sight.
	for i in fleet.size():
		if cars[i].position.x> -20.: continue
		var tag=road_event.special(i)
		var wanted=road_event.vehicle if tag!="" else desired_fleet[i]
		if fleet[i]==wanted and cars[i].get_meta("event","")==tag: continue
		var old=cars[i]
		valley.wheels=valley.wheels.filter(func(w): return w.get_parent()!=old)
		valley.shadows=valley.shadows.filter(func(s): return s.get_parent()!=old)
		fleet[i]=wanted
		masses[i]=road_event.special_mass(level) if tag!="" else Progress.MASS[wanted]*(1.24 if level==5 else 1.)
		var car=valley.car(fleet[i],i%4,tag)
		car.position=old.position
		car.set_meta("slot",i)
		valley.add_child(car)
		cars[i]=car
		old.hide()
		old.queue_free()

func flow_info() -> Array:
	var count:=0
	var upcoming:=0
	var closest:=INF
	for i in cars.size():
		var x:float=cars[i].position.x
		if x>=-15. and x<15.: count+=1
		var distance:=fposmod(-15.-x,Truss.route_length(rush))
		if distance==0.: distance=Truss.route_length(rush)
		if distance<closest:
			closest=distance
			upcoming=i
	var heaviest:int=fleet[upcoming]
	var group:=1
	var gap:=closest
	for j in range(1,cars.size()):
		var next:=fposmod(-15.-cars[(upcoming+j)%cars.size()].position.x,Truss.route_length(rush))
		if next-gap>10.1: break
		heaviest=maxi(heaviest,fleet[(upcoming+j)%cars.size()])
		group+=1
		gap=next
	return [count,group,ceili(closest/speed()),heaviest]

func show_title_scene() -> void:
	camera.h_offset=0.
	camera.v_offset=0.
	crash.clear_bursts()
	bridge.hide()
	title_scene=TitleScene.new()
	valley.add_child(title_scene)
	title_scene.build(valley,cars)

func hide_title_scene() -> void:
	if not title_scene: return
	title_scene.finish()
	title_scene=null
	bridge.show()
	valley.animate(0.,mini(2,traffic/6),mode=="edit")

# Separate the shipped regions from the player's saved campaign progress.
func region_released(index:int) -> bool:
	return index==0

func load_level(index):
	if not region_released(index): return
	hide_title_scene()
	if valley:
		remove_child(valley)
		valley.queue_free()
	level=index
	if hud:
		duration=0
		hud.xp.clear_effect()
	clear_failure()
	valley=Valley.new()
	add_child(valley)
	valley.build(level)
	apply_quality()
	t=base_design()
	var data=records.get(str(level),{})
	if draft.is_empty() and data.has("parked_draft"):
		draft=data.parked_draft
	rush=data.get("rush",false)
	traffic=int(data.get("traffic",0))
	completed=data.get("completed",false)
	approved=data.get("approved",true)
	if data.has("bars"): t.restore(data)
	missing=data.get("missing",level>0)
	if first_build: t.blank()
	if missing or first_build: approved=false
	saved_design=t.snapshot()
	work.reset_pointer()
	admitted=clampi(int(data.get("admitted",0)),0,Progress.unlocked(progress.xp))
	signals=TrafficControl.new()
	road_event=RoadEvents.new()
	var event_data:Dictionary=data.get("event",{})
	road_event.restore(event_data)
	set_fleet(Progress.unlocked(progress.xp),event_data.get("phase",-15.) if road_event.kind!="" else -15.,data.get("signals",{}))
	contracts=Contracts.new()
	contracts.restore(data.get("contracts",{}),level,flow_tier)
	if data.has("failure"):
		var failure=data.failure
		failed_percent=int(failure.percent)
		for p in failure.points: failed_pair.append(Vector2(p[0],p[1]))
	mode="run"
	rebuild()
	stress=0
	popup=0
	if missing: challenge()
	elif first_build or not draft.is_empty() or not failed_pair.is_empty(): edit()
	if not draft.is_empty():
		work.rush=draft.get("rush",rush)
		t.restore(draft)
		draft={}
		rebuild()

func challenge():
	edit()
	work.tool=1
	for i in range(level):
		var idx=Truss.N+3*i
		t.bars.remove_at(idx)
		t.health.remove_at(idx)
	work.begin(t)
	work.heat=true
	rebuild()
	say("Ремонт • восстановите пропущенные балки",5)

func remember():
	if mode!="edit": saved_design=t.snapshot()
	var entry=saved_design.duplicate(true)
	entry.event=road_event.snapshot(road_phase)
	entry.signals=signals.snapshot()
	entry.contracts=contracts.snapshot()
	entry.merge({"rush":rush,"completed":completed,"admitted":admitted,"traffic":traffic,"approved":approved,"missing":missing})
	if not failed_pair.is_empty() and mode in ["edit","broken"]:
		var coords=[]
		for p in failed_pair: coords.append([p.x,p.y])
		entry.failure={"points":coords,"percent":failed_percent}
	records[str(level)]=entry

func rate():
	var income=(14+level*3)*(1.+.22*upgrades[0])+admitted*(3+2*upgrades[6])
	return roundi(income*signals.fare_factor())

func income_per_minute() -> int:
	if mode=="broken": return 0
	if signals.light==TrafficControl.Light.RED: return 0
	var layout=signals.layout(rush,fleet_load(Progress.unlocked(progress.xp)))
	return int(rate()*speed()*60.*Truss.OFFSETS.size()/layout[1])

func check_goal() -> void:
	if completed or traffic*2<GOALS[level] or not approved: return
	# A compact custom bridge or a migrated save may lack construction XP.
	var required=(Progress.LEVELS[target()]-1)*Progress.STEP
	if progress.xp<required:
		progress.xp=required
		update_flow()
	if admitted<target() or traffic<GOALS[level]: return
	completed=true
	money+=180
	if region_released(level+1):
		unlocked=maxi(unlocked,level+1)
		say("Открыт регион «%s»  +180"%NAMES[level+1],4)
	else:
		say("Цель региона выполнена!  +180 монет",4)
	save()

func speed():
	return (2.4+.28*upgrades[1])*(2. if road_event.active and road_event.kind=="peak" else 1.)

func save() -> bool:
	if testing: return true
	if save_blocked: return false
	remember()
	var data={
		"lesson":lesson.active,"pending_xp":lesson.pending,
		"version":3,"has_session":has_session,"progress":progress.snapshot(),"first_build":first_build,
		"draft":t.snapshot() if mode=="edit" else {},"low_quality":low_quality,
		"audio":sound.snapshot(),"show_hints":show_hints,"ui_motion":ui_motion,
		"money":money,"level":level,"unlocked":unlocked,"upgrades":upgrades,
		"records":records,"time":int(Time.get_unix_time_from_system()),
		"running":approved and mode!="broken" and not lesson.active
	}
	if mode=="edit": data.draft.rush=work.rush
	return write_slot(data)

func new_game() -> bool:
	# Commit the fresh slot before discarding the live game or its draft.
	var fresh=Progress.new()
	var empty_upgrades=[0,0,0,0,0,0,0]
	var data={"version":3,"lesson":true,"progress":fresh.snapshot(),"first_build":true,
		"records":{},"level":0,"unlocked":0,"money":1500,"upgrades":empty_upgrades,
		"time":int(Time.get_unix_time_from_system()),"running":false,
		"low_quality":low_quality,"audio":sound.snapshot(),"show_hints":show_hints,"ui_motion":ui_motion}
	if save_blocked or (not testing and not write_slot(data)): return false
	has_session=true
	progress=fresh
	lesson=Tutorial.new()
	lesson.active=true
	upgrades=empty_upgrades
	money=data.money
	unlocked=0
	records={}
	draft={}
	first_build=true
	autosave=0.
	last_income=0
	work=preload("res://workshop.gd").new()
	load_level(0)
	return true

func write_slot(data:Dictionary) -> bool:
	var path=ProjectSettings.globalize_path(save_path)
	var file=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not file: return false
	file.store_string(JSON.stringify(data))
	file.flush()
	var ok=file.get_error()==OK
	file.close()
	if not ok: return false
	if FileAccess.file_exists(path) and read_slot(path)!=null:
		if DirAccess.copy_absolute(path,path+".bak")!=OK: return false
	return DirAccess.rename_absolute(path+".tmp",path)==OK

func read_slot(path:String):
	if not FileAccess.file_exists(path): return null
	var data=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.has_all(["records","time","upgrades","money","level","unlocked"]): return null
	if not data.records is Dictionary or not data.upgrades is Array or data.upgrades.size() not in [4,7]: return null
	if int(data.level)<0 or int(data.level)>=NAMES.size(): return null
	if int(data.get("version",1)) in [2,3]:
		if not data.get("progress") is Dictionary or not data.progress.get("awarded") is Dictionary: return null
	return data

func restore():
	var data=read_slot(save_path)
	if data==null:
		data=read_slot(save_path+".bak")
		if data==null:
			save_blocked=FileAccess.file_exists(save_path) or FileAccess.file_exists(save_path+".bak")
			if save_blocked: say("Не удалось прочитать сохранение",6)
			return
		say("Прогресс восстановлен из резервной копии",6)
	if int(data.get("version",1))>3:
		save_blocked=true
		say("Для сохранения нужна более новая версия игры",6)
		return
	has_session=data.get("has_session",true)
	progress.restore(data.get("progress",{}))
	if not data.has("progress"):
		for region in data.records:
			var legacy=Truss.new()
			legacy.restore(data.records[region])
			progress.seed_bridge(int(region),legacy)
	first_build=data.get("first_build",false)
	lesson.active=has_session and data.get("lesson",false)
	if lesson.active: lesson.pending=int(data.get("pending_xp",0))
	draft=data.get("draft",{})
	sound.restore(data.get("audio",{}))
	show_hints=data.get("show_hints",true)
	ui_motion=data.get("ui_motion",true)
	low_quality=data.get("low_quality",false)
	records=data.records
	money=int(data.money)
	level=int(data.level)
	unlocked=int(data.unlocked)
	for i in data.upgrades.size(): upgrades[i]=clampi(int(data.upgrades[i]),0,UPGRADE_LIMIT)
	if data.upgrades.size()==4: upgrades[5]=upgrades[2]
	var seconds=clampi(int(Time.get_unix_time_from_system())-int(data.time),0,300*(1+upgrades[3]))
	if seconds>=60 and data.get("running",false):
		rush=records.get(str(level),{}).get("rush",false)
		admitted=int(records.get(str(level),{}).get("admitted",0))
		signals.reset(-15.,rush)
		signals.restore(records.get(str(level),{}).get("signals",{}))
		last_income=int(seconds*income_per_minute()*.08/60.)
		money+=last_income
		if last_income>0: say("Пока вас не было   +%d монет"%last_income,5)
	if not region_released(level):
		# Keep unfinished work attached to its own region, never the valley.
		if not draft.is_empty():
			if not records.has(str(level)): records[str(level)]={}
			records[str(level)].parked_draft=draft
			draft={}
		level=0
		first_build=not records.get("0",{}).has("bars")

func navigate_back() -> void:
	if hud.menu.visible: hud.menu.back()
	elif mode in ["shop","map","contracts"]: action("close")
	else: hud.menu.open()

func _notification(what):
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and hud: navigate_back()
	if what in [NOTIFICATION_WM_CLOSE_REQUEST,NOTIFICATION_APPLICATION_PAUSED] and valley: save()

func say(msg,seconds=2.3):
	notice=msg
	duration=seconds

func part(p,dim,color,shape="box"):
	var m=MeshInstance3D.new()
	m.mesh=valley.mesh(shape)
	m.material_override=StandardMaterial3D.new()
	m.material_override.albedo_color=Color(color)
	m.material_override.vertex_color_use_as_albedo=shape=="section"
	m.material_override.roughness=.84
	m.material_override.metallic_specular=.18
	m.position=p
	m.scale=dim
	bridge.add_child(m)
	return m

func point(i):
	var p=t.points[i]
	return Vector3(p.x,p.y,1.31)

func rebuild():
	crash.reset_history()
	for c in bridge.get_children():
		bridge.remove_child(c)
		c.queue_free()
	beams.clear()
	for i in t.bars.size():
		var b=t.bars[i]
		if b[2]<0:
			beams.append(null)
			continue
		var a=point(b[0])
		var z=point(b[1])
		var center=(a+z)*.5
		if mode!="edit" and maxf(a.y,z.y)>0: center.z=-1.31
		var m=part(center,Vector3(a.distance_to(z)-.12,.41,.38),"bc4b39","section")
		if i>=Truss.N:
			# Separate intersecting webs, including both diagonals in a custom truss.
			m.position.z-=.045 if (z.y-a.y)*(z.x-a.x)>0 else .09
		m.rotation.z=atan2(z.y-a.y,z.x-a.x)
		beams.append(m)
		if i<Truss.N:
			part(Vector3(center.x,.21,0),Vector3(Truss.STEP,.28,3),"505966")
			for j in [-1,1]:
				part(Vector3(center.x+j*.93,.36,0),Vector3(.92,.018,.065),"fff5cd")
			part(Vector3(center.x,.74,-1.43),Vector3(Truss.STEP,.11,.11),"bac6c7")
			part(Vector3(center.x,.53,-1.43),Vector3(.105,.42,.105),"778895")
			var reflector=part(Vector3(center.x,.81,-1.43),Vector3(.15,.115,.15),"ffffff")
			reflector.material_override=valley.lamps
			reflector.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part(Vector3(center.x,.34,1.435),Vector3(Truss.STEP,.115,.19),"99a4a5")
	for i in t.points.size():
		var node_pos=point(i)
		if mode!="edit" and node_pos.y>0: node_pos.z=-1.31
		if i<=Truss.N and mode=="edit" and not t.complete(): continue
		var plate=part(node_pos+Vector3.BACK*.2,Vector3(.68,.6,.145),"7e3930" if level<2 else "3b536b","trim")
		plate.material_override.metallic=.18
		var bolt=part(node_pos+Vector3.BACK*.29,Vector3(.27,.15,.27),"d8c6ae","round")
		bolt.rotation.x=PI/2
	t.prepare()
	if mode=="edit":
		work.discount=upgrades[4]
		var projected=Progress.new()
		projected.restore(progress.snapshot())
		projected.commit(level,t,work.baseline)
		planning_tier=maxi(target(),Progress.unlocked(projected.xp))
		var projected_load=fleet_load(planning_tier)
		if road_event.accepted: road_event.forecast(self,projected_load,work.rush)
		work.update(t,projected_load,1.,signals)
	elif mode=="run":
		road_event.refresh_peak(self)
	paint(work.forecast if mode=="edit" and work.heat else [])

func paint(values):
	for i in beams.size():
		if beams[i]==null: continue
		var color=Color(["ae794c","c8553d","7298ae"][t.bars[i][2]])
		if values.size()>i:
			if mode=="edit": color=Color("4fc49c")
			color=color.lerp(Color("f3ab43"),smoothstep(.58,.85,values[i])).lerp(Color("f14237"),smoothstep(.88,1,values[i]))
		beams[i].material_override.albedo_color=color

func weights():
	return Truss.position_loads(signals.x,masses)

func build_cost() -> int:
	return maxi(0,work.total-recovery_credit)

func recovery_budget() -> int:
	# Cover only the shortfall for rebuilding a viable truss, never pay out cash.
	var design=base_design()
	design.prepare()
	var survey=preload("res://workshop.gd").new()
	survey.baseline=work.baseline
	survey.discount=upgrades[4]
	for i in design.bars.size():
		survey.set_material(design,i,design.bars[i][2])
	var projected=Progress.new()
	projected.restore(progress.snapshot())
	projected.commit(level,design,work.baseline)
	var tier:=maxi(target(),Progress.unlocked(projected.xp))
	for pass_index in Progress.LEVELS.size():
		survey.update(design,fleet_load(tier),1.)
		for i in design.bars.size():
			if survey.forecast[i]>.95:
				design.bars[i][2]=2
				design.health[i]=1.
		projected.restore(progress.snapshot())
		projected.commit(level,design,work.baseline)
		var next:=Progress.unlocked(projected.xp)
		if next<=tier: break
		tier=next
	var cost:=0
	for i in design.bars.size(): cost+=survey.charge(design,i,design.bars[i][2],design.health[i])
	return maxi(0,cost-money)

func _process(dt):
	if not hud: return
	sound.advance(self,dt)
	if hud.menu.visible:
		if title_scene: title_scene.advance(dt)
		return
	if mode=="map": return
	duration-=dt
	popup-=dt
	hud.queue_redraw()
	if mode in ["shop","contracts"]: return
	hud.xp.advance(dt)
	if mode=="run" and not lesson.active: road_event.tick(self,dt)
	var flood:float=(crash.water_y+7.3)/4.4 if mode=="broken" else road_event.intensity("flood")
	valley.animate(dt,mini(2,traffic/6),mode=="edit",road_event.intensity("rain"),flood)
	if mode=="edit":
		hud.advance_workshop(dt)
		autosave+=dt
		if autosave>=5:
			save()
			autosave=0
		return
	if mode=="broken":
		advance_failure(dt)
		return
	# Limit travel per step so a slow frame cannot skip a short overload.
	var steps:=maxi(1,ceili(dt*speed()/.12))
	for step in steps:
		if lesson.active and lesson.step(self)==Tutorial.Step.STOP: break
		drive_step(dt/steps)
		if mode!="run": return
	autosave+=dt
	if autosave>=5:
		save()
		autosave=0

func drive_step(dt:float) -> void:
	update_flow()
	var values=t.loads(weights(),1.)
	stress=values.max() if t.stable else 1.5
	paint(values)
	if stress>1:
		var idx=values.find(stress)
		if idx>=Truss.N and t.bars.size()>2*t.points.size()-3:
			var before=t.snapshot()
			t.remove_bar(idx)
			t.prepare()
			if t.stable:
				work.reset_pointer()
				rebuild()
				sound.cue("snap")
				say("Балка сломалась. Нагрузка перешла на соседние балки")
				save()
				return
			t.restore(before)
			t.prepare()
		begin_failure(values)
		return
	crash.record(self,dt,values)
	if approved:
		var wear_scale=3. if road_event.active and road_event.kind=="rain" and not road_event.accepted else 1.
		t.wear(values,dt*(1.-.14*upgrades[5])*wear_scale)
	var distance:float=speed()*dt
	var single:bool=signals.release_one
	var was_ready:bool=contracts.ready()
	var before_count:int=traffic
	signals.advance(distance,dt,rush,fleet)
	if signals.reputation<95.: contracts.interrupt("rating")
	if single and not signals.release_one and contracts.active=="manual" and not contracts.ready():
		contracts.advance(self)
	if lesson.active: signals.reputation=100.
	road_phase=signals.x[1]
	for i in cars.size():
		cars[i].position.x=signals.x[i]
	for wheel in valley.wheels:
		var slot:int=wheel.get_parent().get_meta("slot")
		wheel.rotation.z-=signals.moved[slot]/wheel.position.y
	for i in cars.size():
		if signals.x[i]-signals.moved[i]< -15. and signals.x[i]>= -15.: sound.cue("joint")
		if signals.x[i]-signals.moved[i]<15. and signals.x[i]>=15.:
			signals.reputation=minf(100.,signals.reputation+2.)
			approved=true
			admitted=maxi(admitted,fleet[i])
			reward=rate()
			money+=reward
			sound.cue("coin")
			traffic+=1
			popup=1.25
			if not lesson.active: contracts.crossed(self,fleet[i])
			road_event.crossed(self,i)
			if lesson.active:
				if traffic==1: save()
			else: check_goal()
	if (not was_ready and contracts.ready()) or (before_count<Contracts.TASKS.traffic.goal and traffic>=Contracts.TASKS.traffic.goal):
		save()

func clear_failure(preserve_history:=false):
	crash.clear_bursts()
	if not preserve_history: crash=CrashReview.new()
	camera.h_offset=0.
	camera.v_offset=0.
	recovery_credit=0
	failed_pair.clear()
	falling.clear()
	splashed.clear()

func begin_failure(values):
	sound.cue("fall")
	contracts.interrupt("collapse")
	clear_failure(true)
	crash.capture(self,values)
	hud.xp.clear_effect()
	var approach_speed=speed()
	if road_event.kind!="": road_event.reset()
	mode="broken"
	approved=false
	failure_time=0
	duration=0
	failed_percent=ceili(crash.peak*100)
	failed_x=0
	if not values.is_empty():
		var idx=crash.failed
		failed_pair=[t.points[t.bars[idx][0]],t.points[t.bars[idx][1]]]
		failed_x=beams[idx].position.x
		beams[idx].material_override.albedo_color=Color("ff1524")
		crash.split_beam(self)
	for shadow in valley.shadows: shadow.hide()
	for piece in bridge.get_children()+cars:
		if piece in cars and absf(piece.position.x)>15: continue
		var distance=piece.position.x-failed_x
		var delay=.43+absf(distance)*.019
		var dx=approach_speed*.44 if piece in cars else clampf(-distance*.18,-1.7,1.7)
		var spin=signf(distance)*1.1+sin(falling.size()*2.4)*.68
		if piece in crash.fragments:
			var side:=1. if piece==crash.fragments[1] else -1.
			delay=.24
			dx=side*1.6
			spin=side*2.7
		falling.append([piece,piece.position,piece.rotation.z,delay,dx,spin])
	save()

func show_review() -> void:
	crash.report=true
	crash.clear_bursts()
	camera.h_offset=0.
	camera.v_offset=0.
	hud.hits.clear()
	hud.queue_redraw()

func advance_failure(dt:float) -> void:
	if crash.report: return
	var previous:=failure_time
	failure_time+=dt*(.5 if crash.replay else 1.)
	if crash.replay and previous<0.:
		crash.seek(self)
		if failure_time<0.: return
	crash.shake(self,failure_time)
	if previous<.24 and failure_time>=.24 and crash.failed>=0:
		beams[crash.failed].hide()
		for half in crash.fragments: half.show()
	# Deflect toward the fracture before each section loses support.
	for entry in falling:
		var piece:Node3D=entry[0]
		if not piece.visible: continue
		var elapsed:=maxf(0.,failure_time-entry[3])
		var distance:float=entry[1].x-failed_x
		var sag:=.72*exp(-absf(distance)*.21)*smoothstep(0.,entry[3],failure_time)
		piece.position=entry[1]+Vector3(entry[4]*elapsed,-sag-4.9*elapsed*elapsed,0)
		piece.rotation.z=entry[2]+signf(distance)*sag*.15+entry[5]*elapsed
		if piece.position.y<=crash.water_y:
			piece.hide()
			var bin_id=roundi(piece.position.x/3.5)
			if not splashed.has(bin_id) and absf(piece.position.x)<13:
				splashed[bin_id]=piece.position.x
				crash.impact_times[bin_id]=failure_time
				crash.bursts.append(valley.splash(piece.position.x,crash.water_y))
				if not crash.replay: sound.cue("splash")
	if failure_time>=CrashReview.REPORT_AT: show_review()

func edit():
	crash.clear_bursts()
	if hud:
		hud.xp.clear_effect()
		hud.welds.clear()
	mode="edit"
	work.rush=rush
	saved_design=t.snapshot()
	work.begin(t)
	work.heat=true
	duration=0
	for c in cars: c.visible=false
	rebuild()
	if not failed_pair.is_empty(): recovery_credit=recovery_budget()

func preserve_traffic() -> bool:
	return failed_pair.is_empty() and (road_event.kind!="" or signals.light!=TrafficControl.Light.GREEN or signals.isolate or not signals.queue.is_empty())

func reset_cars():
	var preserve:=preserve_traffic()
	var state:Dictionary=signals.snapshot() if preserve else {}
	clear_failure()
	set_fleet(Progress.unlocked(progress.xp),road_phase if preserve else -15.,state)
	stress=0
	mode="run"
	work.reset_pointer()
	rebuild()

func action(id):
	if id not in ["template","quick","upgrade","fix"]: sound.cue("tap")
	if id=="pause":
		hud.menu.open()
		return
	if mode=="contracts":
		if id=="close": mode="run"
		else: contracts.choose(self,id)
		return
	if mode=="broken":
		match id:
			"review": show_review()
			"replay":
				if crash.report: crash.start_replay(self)
			"rebuild_bridge":
				if crash.report:
					edit()
					save()
		return
	if lesson.active and id in ["skip_lesson","green"]:
		var old_light=signals.light
		var held:int=lesson.pending
		lesson.active=false
		progress.xp+=held
		lesson.pending=0
		signals.set_light(TrafficControl.Light.GREEN)
		if not save():
			signals.set_light(old_light)
			lesson.active=true
			lesson.pending=held
			progress.xp-=held
			say("Не удалось сохранить игру")
			return
		work.reset_pointer()
		hud.xp.clear_effect()
		if mode=="run": update_flow()
		say("Обучение пройдено! Следите за нагрузкой и очередью." if id=="green" else "Обучение пропущено",4.)
		return
	var idx=work.selected
	if mode=="edit": hud.welds.clear()
	work.reset_pointer()
	duration=0
	match id:
		"green","yellow","red","one","heavy","signal_cycle":
			if mode!="run": return
			if id=="signal_cycle": id=["yellow","red","green"][signals.light]
			match id:
				"green": signals.set_light(TrafficControl.Light.GREEN)
				"yellow": signals.set_light(TrafficControl.Light.YELLOW)
				"red": signals.set_light(TrafficControl.Light.RED)
				"one":
					signals.set_light(TrafficControl.Light.RED)
					signals.release_one=true
				"heavy": signals.isolate=not signals.isolate
			match id:
				"one": say("Одна машина, затем красный",1.7)
				"heavy": say("Тяжёлые машины едут по пустому мосту" if signals.isolate else "Ограничение снято",2.)
				"red": say("Въезд закрыт  ·  После 12 с ожидания падает репутация",2.5)
				"yellow": say("Дистанция на въезде от 16 м",1.8)
				"green": say("Свободный въезд",1.5)
			road_event.refresh_peak(self)
			save()
		"accept_event","skip_event":
			if mode=="run": road_event.respond(self,id=="accept_event")
		"quick":
			if mode!="run" or idx<0: return
			var mat:int=t.bars[idx][2]
			if mat==2 and t.repair_cost(idx)==0: return
			var price=quick_cost(idx)
			if money<price:
				say("Не хватает %d монет"%(price-money))
				return
			var previous=progress.snapshot()
			var before=t.snapshot()
			work.begin(t)
			work.set_material(t,idx,mini(2,mat+1))
			t.health[idx]=1.
			money-=price
			var events=progress.commit(level,t,work.baseline)
			var old_progress:int=contracts.progress
			contracts.interrupt("build")
			var held:int=lesson.pending
			if held>0:
				progress.xp+=held
				events.append({"index":idx,"amount":held})
				lesson.pending=0
			rebuild()
			if not save():
				lesson.pending=held
				contracts.progress=old_progress
				money+=price
				progress.restore(previous)
				t.restore(before)
				rebuild()
				remember()
				say("Не удалось сохранить. Монеты не списаны")
				return
			sound.cue("buy")
			hud.xp.play(self,events,previous.xp)
		"edit": edit()
		"run":
			if not t.complete():
				say("Соедините берега дорогой")
				return
			if not t.stable:
				say("Мост неустойчив. Соедините узлы треугольниками")
				return
			var price=build_cost()
			if price>money:
				say("Не хватает %d монет"%(price-money))
				return
			var previous=progress.snapshot()
			var old_flags=[first_build,missing,approved,rush]
			var old_design=saved_design
			var old_progress:int=contracts.progress
			if t.snapshot()!=saved_design: contracts.interrupt("build")
			var events=progress.commit(level,t,work.baseline)
			if lesson.active: lesson.defer_xp(self,events)
			rush=work.rush
			first_build=false
			missing=false
			money-=price
			saved_design=t.snapshot()
			approved=false
			mode="run"
			var old_traffic=signals.snapshot()
			if not preserve_traffic(): signals.reset(-15.,rush)
			if not save():
				lesson.pending=0
				signals.restore(old_traffic)
				progress.restore(previous)
				money+=price
				first_build=old_flags[0]
				missing=old_flags[1]
				approved=old_flags[2]
				rush=old_flags[3]
				saved_design=old_design
				contracts.progress=old_progress
				mode="edit"
				remember()
				say("Не удалось сохранить. Монеты не списаны")
				return
			reset_cars()
			hud.xp.play(self,events,previous.xp)
			say("Въезд закрыт • переключите светофор" if signals.light==TrafficControl.Light.RED else "Движение открыто • "+Progress.NAMES[flow_tier],2.)
		"cancel":
			if first_build or not failed_pair.is_empty(): return
			if missing:
				load_level(level-1)
			else:
				t.restore(saved_design)
				reset_cars()
			save()
		"undo":
			if work.history.size(): t.restore(work.history.pop_back())
			rebuild()
		"clear","template":
			work.remember(t)
			if id=="clear": t.blank()
			else:
				t=base_design()
				for i in t.bars.size(): work.set_material(t,i,t.bars[i][2])
				hud.placed(t.points)
			rebuild()
			if lesson.active: save()
		"flow":
			if road_event.in_transit():
				say("Дождитесь проезда спецтранспорта")
				return
			work.rush=not work.rush
			rebuild()
		"heat":
			work.heat=not work.heat
			rebuild()
		"service": work.tool=4
		"upgrade","fix","remove":
			if idx<0 or idx>=t.bars.size(): return
			var mat=t.bars[idx][2]
			if id=="upgrade" and mat>=2: return
			if id=="fix" and t.health[idx]>=1.: return
			work.remember(t)
			if id=="remove": t.remove_bar(idx)
			elif id=="fix": t.health[idx]=1.
			else: work.set_material(t,idx,mat+1)
			rebuild()
			if id!="remove" and build_cost()>money:
				var shortage=build_cost()-money
				t.restore(work.history.pop_back())
				rebuild()
				say("Не хватает %d монет"%shortage)
			elif id!="remove":
				hud.placed([t.points[t.bars[idx][0]],t.points[t.bars[idx][1]]])
			if id!="remove": work.selected=idx
		"contracts":
			if mode!="run" or lesson.active: return
			contracts.message=""
			contracts.save_failed=false
			contracts.confirming=false
			mode=id
		"map":
			mode=id
			hud.queue_redraw()
		"shop":
			mode="shop"
			hud.hits.clear()
			hud.queue_redraw()
			hud.shop.open()
		"close","resume_map":
			if mode=="shop": hud.shop.close()
			mode="run"
		_:
			idx=int(id.substr(1))
			if id[0]=="t": work.tool=idx
			if id[0]=="m":
				if mode!="map" or not region_released(idx) or idx>unlocked: return
				if idx==level:
					mode="run"
					return
				remember()
				load_level(idx)
				save()
			if id[0]=="u" and mode=="shop" and UPGRADE_PRICES.has(idx) and upgrades[idx]<UPGRADE_LIMIT:
				var p=upgrade_cost(idx)
				if money<p:
					hud.shop.feedback(idx,p-money)
					return
				money-=p
				upgrades[idx]+=1
				sound.cue("buy")
				hud.shop.feedback(idx,0)
				save()

func quick_cost(i:int) -> int:
	var mat:int=t.bars[i][2]
	var cost:int=t.repair_cost(i) if mat==2 else Truss.PRICE[mat+1]-Truss.PRICE[mat]
	return ceili(cost*(1.-.08*upgrades[4]))

func upgrade_cost(i):
	return roundi(UPGRADE_PRICES[i]*pow(1.65,upgrades[i]))

func _unhandled_input(e):
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		navigate_back()
		return
	if hud.menu.visible or mode=="shop": return
	if e is InputEventMouseMotion: work.cursor=e.position
	if not e is InputEventMouseButton or e.button_index!=MOUSE_BUTTON_LEFT: return
	if e.pressed:
		for id in hud.hits:
			if hud.hits[id].has_point(hud.local_point(e.position)):
				action(id)
				hud.hits.clear()
				return
	if lesson.active:
		lesson.pointer(self,e.position,e.pressed)
		return
	if e.pressed:
		if mode=="run":
			var index=work.hit(self,e.position)
			work.selected=-1
			if index>=0:
				work.selected=index
				hud.hits.clear()
				return
	if mode=="edit": work.pointer(self,e.position,e.pressed)

func check_redundancy():
	load_level(0)
	set_fleet(2)
	road_phase=0.
	signals.reset(road_phase,rush)
	for i in cars.size(): cars[i].position.x=signals.x[i]
	t=Truss.new()
	t.bars.append([3,13,1])
	t.health.append(1.)
	t.bars[21][2]=0
	for j in range(31):
		if j!=21: t.bars[j][2]=2
	t.bars[31][2]=2
	t.health[21]=.1
	rebuild()
	_process(.016)
	assert(t.stable and mode=="run" and t.bars.size()==31 and t.find_bar(12,13)<0)
	for i in 400: _process(.05)
	assert(mode=="run" and t.stable)
	print("REDISTRIBUTION PASS")

func check_workshop():
	first_build=true
	records.clear()
	load_level(0)
	assert(mode=="edit" and not t.complete())
	var a=work.project(camera,t.points[0])
	var b=work.project(camera,t.points[8])
	work.pointer(self,a,true)
	work.pointer(self,b,false)
	assert(t.complete() and not t.stable and work.total==360)
	action("run")
	assert(mode=="edit" and money==1500)
	# Build a top truss from empty grid points using actual two-tap controls.
	for i in 8:
		var top=Vector2(-15+(i+.5)*Truss.STEP,Truss.DEPTH)
		var anchors=[t.points[i],t.points[i+1]]
		if i>0: anchors.append(top-Vector2(Truss.STEP,0))
		for target in anchors:
			for p in [top,target]:
				var pos=work.project(camera,p)
				work.pointer(self,pos,true)
				work.pointer(self,pos,false)
	assert(t.points.size()==17 and t.stable and work.total==1395)
	var draft_state=JSON.parse_string(JSON.stringify(t.snapshot()))
	action("clear")
	assert(t.points.size()==9 and not t.complete())
	action("undo")
	assert(t.stable and t.points[9].y>0)
	t.restore(draft_state)
	rebuild()
	assert(t.stable and work.total==1395)
	var midpoint=work.project(camera,(t.points[0]+t.points[9])/2)
	work.pointer(self,midpoint,true)
	work.pointer(self,midpoint,false)
	assert(work.selected==8)
	action("remove")
	action("t0")
	work.pointer(self,a,true)
	work.pointer(self,work.project(camera,t.points[9]),false)
	assert(t.stable and work.total==1370)
	var index=t.find_bar(0,9)
	work.pointer(self,midpoint,true)
	work.pointer(self,midpoint,false)
	assert(work.selected==index)
	money=1370
	action("upgrade")
	assert(t.bars[index][2]==0 and work.total==1370)
	money=1500
	action("upgrade")
	assert(t.bars[index][2]==1 and work.total==1395)
	action("run")
	assert(mode=="run" and money==105)
	work.selected=work.forecast.find(work.forecast.max())
	action("quick")
	for i in 320: _process(.05)
	assert(approved and mode=="run")
	remember()
	records=JSON.parse_string(JSON.stringify(records))
	load_level(0)
	assert(t.points[9].y>0 and t.stable)
	t.health[8]=.7
	action("edit")
	work.selected=8
	var funds=money
	action("fix")
	assert(work.total>0 and t.health[8]==1.)
	action("cancel")
	assert(is_equal_approx(t.health[8],.7) and money==funds)
	action("edit")
	work.selected=8
	action("upgrade")
	assert(work.total==35)
	action("run")
	assert(money==funds-35)
	var legacy=Truss.new()
	legacy.restore({"bars":Truss.new().bars})
	legacy.prepare()
	assert(legacy.stable and legacy.health.size()==31)
	print("WORKSHOP PASS")

func check_shop():
	var balance=money
	var previous=upgrades.duplicate()
	money=0
	upgrades=[0,0,1,0,0,0,0]
	action("shop")
	assert(hud.shop.visible and hud.shop.buttons.keys()==[-1,0,1,3,4,5,6])
	action("u2")
	assert(upgrades[2]==1)
	action("u0")
	assert(money==0 and upgrades[0]==0 and hud.shop.shortage==135)
	for id in UPGRADE_PRICES:
		for rank in UPGRADE_LIMIT:
			money=upgrade_cost(id)
			action("u"+str(id))
			assert(money==0 and upgrades[id]==rank+1)
		assert(hud.shop.buttons[id].disabled)
	action("close")
	assert(mode=="run" and not hud.shop.visible)
	money=balance
	upgrades=previous
	print("SHOP PASS")

func smoke():
	check_shop()
	assert(t.stable)
	assert(valley.wheels.size()==20 and valley.shadows.size()==10)
	valley.drive(.25)
	assert(valley.wheels[0].rotation.z<0)
	action("pause")
	hud.menu.choose("settings")
	hud.menu.choose("quality")
	assert(valley.air.dust.multimesh.visible_instance_count==32)
	assert(not valley.sun.shadow_enabled and valley.rain.amount==175)
	hud.menu.choose("quality")
	assert(valley.air.dust.multimesh.visible_instance_count==112)
	assert(valley.sun.shadow_enabled and valley.rain.amount==650)
	hud.menu.back()
	hud.menu.back()
	assert(valley.air.dust.visible)
	var initial_sun=valley.air.horizon.get_shader_parameter("solar")
	var shadow_basis=valley.sun.basis
	# Check continuity at the former wrap point and across a full orbit.
	var origin=valley.boat.position
	valley.animate(16./1.8-.01,0)
	var previous=valley.boat.position
	valley.animate(.02,0)
	assert(previous.distance_to(valley.boat.position)<.04)
	valley.phase=TAU/.18
	valley.animate(0,0)
	assert(Vector2(origin.x,origin.z).distance_to(Vector2(valley.boat.position.x,valley.boat.position.z))<.001)
	valley.phase=0
	valley.animate(0,0,true)
	assert(not valley.air.dust.visible)
	valley.animate(49,0)
	assert(valley.air.dust.visible and valley.air.horizon.get_shader_parameter("solar")!=initial_sun)
	assert(valley.water.material_override.get_shader_parameter("glow")>.9)
	assert(valley.sun.basis.is_equal_approx(shadow_basis))
	valley.animate(26,0)
	assert(not valley.air.dust.visible and valley.rain.emitting)
	valley.animate(25,2)
	assert(not valley.air.dust.visible and valley.air.horizon.get_shader_parameter("daylight")<.01)
	assert(valley.windows.emission_energy_multiplier>1 and valley.town[2].visible)
	valley.animate(100,0)
	assert(valley.air.dust.visible)
	assert(valley.windows.emission_energy_multiplier<.01 and not valley.town[1].visible)
	valley.animate(44,0)
	assert(valley.air.horizon.get_shader_parameter("daylight")>.5)
	assert(valley.rain.emitting and not valley.air.dust.visible)
	assert(valley.water.material_override.get_shader_parameter("glow")==0)
	valley.phase=0
	valley.animate(0,0)
	action("edit")
	work.selected=8
	action("remove")
	assert(not t.stable)
	action("run")
	assert(mode=="edit")
	action("undo")
	assert(t.stable)
	action("run")
	for i in 900: _process(.016)
	assert(approved and traffic>0)
	action("shop")
	action("u0")
	assert(upgrades[0]==1)
	action("close")
	work.selected=21
	action("quick")
	for i in 3500: _process(.016)
	assert(progress.xp>=100)
	for i in 900: _process(.016)
	assert(completed and unlocked==0)
	action("map")
	action("m1")
	assert(level==0 and mode=="map")
	action("m0")
	assert(mode=="run")
	action("edit")
	work.tool=0
	for i in range(8,t.bars.size()):
		t.bars[i][2]=0
		t.health[i]=.05
	rebuild()
	action("run")
	for i in 600:
		_process(.016)
		if mode=="broken": break
	assert(mode=="broken" and failed_pair.size()==2)
	advance_failure(2.5)
	assert(not splashed.is_empty())
	advance_failure(1.)
	assert(crash.report)
	action("rebuild_bridge")
	assert(mode=="edit" and t.find_bar(t.points.find(failed_pair[0]),t.points.find(failed_pair[1]))>=0)
	action("cancel")
	assert(mode=="edit")
	progress=Progress.new()
	money=1500
	check_workshop()
	check_redundancy()
	print("GAME PASS")
	finish_game()

func finish_game() -> void:
	set_process(false)
	sound.background=true
	for player in sound.players.values(): player.stop()
	# Let the audio thread release the last mix buffers before shutdown.
	await get_tree().create_timer(.15).timeout
	get_tree().quit()

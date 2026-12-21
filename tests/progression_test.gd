extends SceneTree

const Game=preload("res://main.gd")
const Progress=preload("res://progression.gd")
# Keep exercising the archived campaign without exposing it in the game.
class CampaignGame extends "res://main.gd":
	func region_released(index:int) -> bool:
		return index>=0 and index<NAMES.size()

var passed:=0
var failed:=0
var slot:=OS.get_temp_dir().path_join("xp_test_%s.json"%Time.get_ticks_usec())
var g

func check(ok:bool,description:String) -> void:
	if ok: passed+=1
	else:
		failed+=1
		push_error(description)

func _initialize() -> void:
	call_deferred("run_all")

func run_all() -> void:
	for name in ["awards","workshop","unlock","transport","flow_recovery","placement","mobile_layout","migration","campaign","pause_menu","main_menu","road_events","signal_control","lesson_flow","crash_review","contracts","region_map"]:
		if await call(name)!=true: check(false,"Interrupted "+name)
		if is_instance_valid(g): g.free()
		for suffix in ["",".tmp",".bak"]:
			if FileAccess.file_exists(slot+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(slot+suffix))
	print("Progression: %d passed, %d failed"%[passed,failed])
	quit(1 if failed>0 else 0)

func start(enter_game:=true,with_lesson:=false,campaign_preview:=false) -> void:
	g=CampaignGame.new() if campaign_preview else Game.new()
	g.sound.playback_enabled=false # Accelerated simulation. Real playback runs in audio_test.gd.
	g.save_path=slot
	root.add_child(g)
	g.set_process(false)
	if enter_game: g.hud.menu.choose("resume" if g.has_session else "restart")
	if enter_game and g.lesson.active and not with_lesson: g.action("skip_lesson")

func prepare_wood() -> void:
	start()
	g.action("template")
	g.t.bars[8][2]=0
	g.first_build=false
	g.approved=true
	g.reset_cars()
	g.edit()
	g.work.selected=8

func awards() -> bool:
	var p=Progress.new()
	var t=Game.Truss.new()
	var w=preload("res://workshop.gd").new()
	t.bars[8][2]=0
	t.bars[9][2]=0
	w.begin(t)
	t.bars[8][2]=1
	t.bars[9][2]=1
	w.baseline.erase(t.key(10))
	var events=p.commit(0,t,w.baseline)
	check(events.size()==3 and p.xp==25,"2 upgrades + construction")
	t.bars[8]=[9,0,1]
	check(p.commit(0,t,{}).is_empty(),"reverse endpoints and reinstall")
	check(p.commit(1,t,{}).size()==23,"region-specific keys, no road XP")
	check(Progress.rank_at(395)==4,"carry through levels")
	check(Progress.unlocked(899)==4 and Progress.unlocked(900)==5,"final truck")
	w.begin(t)
	t.health[9]=.35
	check(p.commit(0,t,w.baseline).is_empty(),"wear gives no XP")
	t.health[9]=1.
	check(p.commit(0,t,w.baseline).is_empty(),"repair gives no XP")
	return true

func workshop() -> bool:
	prepare_wood()
	g.progress.xp=35
	check(g.fleet.count(0)==10 and g.masses.count(2.)==10,"only cars on level 1")
	g.action("upgrade")
	g.action("undo")
	check(g.progress.xp==35 and g.hud.xp.labels.is_empty(),"undo")
	g.action("clear")
	g.action("run")
	check(g.mode=="edit" and g.progress.xp==35,"unstable")
	g.action("undo")
	g.work.selected=8
	g.action("upgrade")
	g.money=0
	g.action("run")
	check(g.mode=="edit" and g.progress.xp==35,"insufficient funds")
	g.money=100
	g.action("cancel")
	check(g.progress.xp==35 and g.money==100,"cancel")
	g.edit()
	g.work.selected=8
	g.action("upgrade")
	g.save_blocked=true
	g.action("run")
	check(g.mode=="edit" and g.money==100 and g.progress.xp==35,"write failure rollback")
	g.save_blocked=false
	g.action("run")
	check(g.progress.xp==45 and g.money==75 and g.hud.xp.labels.size()==1,"commit XP and payment")
	check(g.hud.xp.labels[0].amount==10 and g.hud.xp.shown(45)==Vector2i(1,35),"initial display")
	for dt in [.13,.18,.36,.33,.2]:
		g._process(dt)
		await process_frame
	check(g.hud.xp.labels.is_empty() and g.hud.xp.shown(45)==Vector2i(1,45),"effect cleanup")
	for i in 70: g._process(.05)
	check(g.approved and g.money>75,"first crossing pays")
	g.edit()
	g.action("run")
	check(g.progress.xp==45 and g.hud.xp.labels.is_empty(),"unchanged reopening")
	return true

func unlock() -> bool:
	prepare_wood()
	g.progress.xp=95
	g.action("upgrade")
	g.action("run")
	g._process(.4)
	await process_frame
	check(g.progress.xp==105 and g.flow_tier==1,"unlock and carry")
	check(g.hud.xp.shown(105)==Vector2i(1,100),"level fills to 100 before change")
	g.hud.xp.advance(.27)
	check(g.hud.xp.shown(105)==Vector2i(2,5),"animated carry")
	g.free()
	start()
	check(g.progress.xp==105 and g.money==1475 and g.hud.xp.labels.is_empty(),"restart during animation")
	check(g.hud.xp.shown(105)==Vector2i(2,5) and g.flow_tier==1,"level 2 live")
	check(g.fleet.has(1) and not g.hud.hits.has("test_vehicle"),"automatic minibus")
	var original=g.t.snapshot()
	for i in 300:
		g._process(.05)
		if g.mode=="broken": break
	check(g.mode=="broken" and g.failed_percent>100,"stock bridge collapses")
	g.advance_failure(2.5)
	check(not g.splashed.is_empty(),"debris reaches water")
	g.free()
	start()
	check(g.mode=="edit" and g.t.bars==original.bars and g.failed_pair.size()==2,"recover saved plan")
	g.work.selected=21
	g.action("upgrade")
	g.action("run")
	for i in 330: g._process(.05)
	check(g.admitted==1 and g.mode=="run","reinforced bridge passes")
	g.free()
	start(true,false,true)
	check(g.admitted==1 and g.fleet[1]==1,"crossing persisted")
	g.load_level(1)
	check(g.admitted==0 and g.flow_tier==1 and g.progress.xp==115,"map transition")
	return true

func transport() -> bool:
	start()
	g.action("template")
	g.action("run")
	check(g.progress.xp==115 and g.hud.xp.labels.size()==1,"template group")
	g.hud.xp.initial=95
	g.hud.xp.final=305
	var filled: Array=[]
	for step in 66:
		var state:Vector2i=g.hud.xp.shown(305)
		if state.y==100 and not filled.has(state.x): filled.append(state.x)
		g.hud.xp.advance(.01)
	check(filled==[1,2,3] and g.hud.xp.shown(305)==Vector2i(4,5),"multiple animated thresholds")
	for bar in g.t.bars: bar[2]=2
	g.rebuild()
	for tier in range(1,6):
		g.progress.xp=(Progress.LEVELS[tier]-1)*100
		var counts=[]
		for frame in 950:
			g._process(.05)
			counts.append(g.flow_info()[0])
		check(g.mode=="run" and g.admitted==tier and g.fleet==Progress.kinds(tier),"automatic class %d"%tier)
		check(counts.min()==1 and counts.max()==5,"varied traffic")
		check(g.valley.shadows.size()==g.cars.size(),"no stale vehicle visuals")
	return true

func placement() -> bool:
	start()
	g.action("template")
	g.action("run")
	for resolution in [Vector2i(1280,720),Vector2i(1600,720)]:
		root.size=resolution
		await process_frame
		for i in [8,30]:
			g.hud.xp.play(g,[{"index":i,"amount":5}],110)
			var pos:Vector2=g.hud.xp.labels[0].at
			check(pos.x>=120 and pos.x<=1160 and pos.y>=190 and pos.y<=508,"safe bounds "+str(resolution))
		g.hud.xp.play(g,[{"index":8,"amount":10},{"index":9,"amount":10},{"index":10,"amount":5}],90)
		check(g.hud.xp.labels.size()==1 and g.hud.xp.labels[0].amount==25,"group neighbours")
		g.hud.xp.advance(.18)
		g.hud.queue_redraw()
		await process_frame
	return true

func mobile_layout() -> bool:
	start(false)
	var hud=g.hud
	var menu=hud.menu
	check(root.gui_get_focus_owner()==menu.buttons.restart,"title focus")
	menu.choose("restart")
	g.action("skip_lesson")
	for resolution in [Vector2i(1280,720),Vector2i(1600,720),Vector2i(1024,768)]:
		root.size=resolution
		await process_frame
		var view:=root.get_visible_rect().size
		var inset:=Vector2(45,28)
		hud.fit_screen(view,inset)
		var frame:=Rect2(inset,view-2.*inset)
		check(frame.grow(.01).encloses(hud.get_global_rect()),"safe controls "+str(resolution))
		for point in [g.t.points[0],g.t.points[8]]:
			var pos:Vector2=g.work.project(g.camera,point)
			check(g.work.grid_point(g.camera,pos)==point,"snap to support")
			var local:Vector2=hud.local_point(pos)
			check(absf(local.x-(640.+point.x*720./19.125))<.2,"camera alignment "+str(resolution))
		check(hud.shop.background.get_rect().encloses(hud.screen),"modal covers viewport")
	hud.layout()
	g.action("template")
	check(hud.welds.size()==g.t.points.size(),"template highlights")
	g._process(.7)
	check(hud.welds.is_empty(),"highlights expire")
	g.action("pause")
	menu.choose("settings")
	menu.choose("motion")
	menu.back()
	menu.back()
	g.action("template")
	check(hud.welds.is_empty(),"motion disabled")
	g.action("run")
	g.action("shop")
	check(root.gui_get_focus_owner()==hud.shop.buttons[-1],"shop focus")
	g.action("close")
	root.size=Vector2i(1280,720)
	return true

func migration() -> bool:
	start()
	g.action("template")
	g.action("run")
	var data=g.read_slot(slot)
	data.erase("progress")
	data.erase("version")
	data.upgrades=[1,2,3,4]
	data.records["0"].erase("admitted")
	g.free()
	var file=FileAccess.open(slot,FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	start()
	check(g.upgrades==[1,2,3,4,0,3,0],"legacy upgrades")
	check(g.progress.xp==0 and g.progress.awarded.size()==23 and g.t.stable,"migrate old bridge")
	g.edit()
	g.action("run")
	check(g.progress.xp==0 and g.admitted==0,"no retroactive rewards")
	return true

func campaign() -> bool:
	start(true,false,true)
	for region in 6:
		if region>0:
			g.action("map")
			g.action("m"+str(region))
		g.action("template")
		check(g.work.forecast.max()>1.,"stock bridge overloaded %d"%region)
		var price:int=g.work.total
		var count:=0
		for i in g.t.bars.size():
			if g.work.forecast[i]>.96:
				g.work.selected=i
				g.action("upgrade")
				count+=1
		check(count>0 and g.work.total>price,"manual upgrade required %d"%region)
		check(g.work.forecast.max()<=1. and g.work.total<=g.money,"viable reinforcement %d"%region)
		var total:int=g.work.total
		g.action("run")
		var steps:=0
		g.road_event.rng.seed=31+region
		while not g.completed and steps<3200 and g.mode=="run":
			if g.road_event.PROTECTION.has(g.road_event.kind) and not g.road_event.accepted:
				g.action("accept_event")
			g._process(.05)
			steps+=1
		print("Region ",region+1," | cost ",total," | upgrades ",count," | seconds ",steps*.05," | balance ",g.money)
		check(g.completed and g.admitted>=g.target(),"contract %d"%region)
		if not g.completed: return false
		g.action("shop")
		for id in [0,1,4,6,5]:
			if g.money-g.upgrade_cost(id)>=400: g.action("u"+str(id))
		g.action("close")
	return true


func pause_menu() -> bool:
	start()
	g.action("template")
	g.action("pause")
	var menu=g.hud.menu
	check(menu.visible and g.mode=="edit","pause over draft")
	menu.choose("settings")
	for setting in ["quality","hints","motion"]: menu.choose(setting)
	g.navigate_back()
	menu.choose("save")
	check(not menu.failed and menu.page=="home","manual save")
	g.free()
	start()
	menu=g.hud.menu
	check(g.mode=="edit" and g.t.stable and g.work.total==1395,"draft recovery")
	check(g.low_quality and not g.show_hints and not g.ui_motion,"settings persisted")
	g.action("run")
	g.navigate_back()
	var pos:Vector3=g.cars[1].position
	g._process(10.)
	check(menu.visible and g.cars[1].position==pos and g.traffic==0,"paused traffic")
	menu.choose("restart")
	menu.choose("back")
	check(g.progress.xp==115 and g.money==105,"cancel reset")
	g.save_blocked=true
	for page in ["exit","restart"]:
		menu.choose(page)
		menu.choose("confirm")
		check(menu.failed and g.money==105 and g.progress.xp==115,"blocked "+page)
		menu.back()
	g.save_blocked=false
	menu.choose("restart")
	menu.choose("confirm")
	check(not menu.visible and g.first_build and g.mode=="edit" and not g.t.complete(),"fresh game")
	g.free()
	start()
	check(g.progress.xp==0 and g.money==1500 and g.unlocked==0 and g.first_build,"new game persisted")
	check(g.low_quality and not g.show_hints and not g.ui_motion,"reset preserves preferences")
	return true

func main_menu() -> bool:
	start(false)
	var menu=g.hud.menu
	check(menu.visible and menu.page=="main" and menu.buttons.resume.disabled,"fresh title")
	var preview=g.title_scene
	check(not g.bridge.visible and preview.cars.size()==5 and not g.t.complete(),"display bridge over empty draft")
	var first_x:float=preview.cars[0].position.x
	var wheel:float=preview.wheels[0].rotation.z
	g._process(.1)
	check(preview.cars[0].position.x>first_x and preview.wheels[0].rotation.z!=wheel,"preview driving")
	g._process(6.9)
	check(g.valley.water.material_override.get_shader_parameter("glow")>.9,"title sunset")
	g._process(8.)
	check(g.valley.windows.emission_energy_multiplier>1. and g.valley.sun.light_energy<.1,"title night")
	g._process(45.)
	check(g.valley.windows.emission_energy_multiplier==0 and g.valley.phase==0,"title sunrise independent of gameplay")
	menu.choose("settings")
	menu.choose("hints")
	g.navigate_back()
	check(menu.page=="main" and not g.show_hints,"settings return to title")
	g.free()
	start(false)
	menu=g.hud.menu
	check(not g.has_session and not g.show_hints,"preferences alone do not start a game")
	menu.choose("restart")
	g.action("skip_lesson")
	check(not menu.visible and g.has_session and g.mode=="edit","first game")
	check(g.title_scene==null and g.bridge.visible and not g.cars[0].visible,"restore empty workshop")
	g.action("template")
	g.action("pause")
	g.save_blocked=true
	menu.choose("main")
	check(menu.page=="home" and menu.failed,"failed save keeps pause open")
	g.save_blocked=false
	menu.choose("main")
	check(menu.visible and menu.page=="main" and not menu.buttons.resume.disabled,"pause to title")
	menu.choose("restart")
	g.navigate_back()
	check(menu.page=="main" and g.work.total==1395,"cancel reset from title")
	g.free()
	start(false)
	menu=g.hud.menu
	check(menu.page=="main" and g.t.stable and g.work.total==1395,"title restores draft")
	g.navigate_back()
	check(menu.page=="exit","back prompts exit from title")
	menu.choose("back")
	menu.choose("resume")
	check(not menu.visible and g.mode=="edit","continue draft")
	g.action("run")
	g.action("pause")
	menu.choose("main")
	var pos:Vector3=g.cars[1].position
	var balance:int=g.money
	var design:Dictionary=g.t.snapshot()
	g._process(15.)
	check(g.money==balance and g.t.snapshot()==design and not g.cars[1].visible,"no income or wear during preview")
	check(g.cars[1].position==pos and g.traffic==0,"title freezes traffic")
	menu.choose("resume")
	check(g.bridge.visible and g.cars[1].visible and g.valley.wheels.size()==20 and g.valley.windows.emission_energy_multiplier==0,"restore fleet and daylight")
	g._process(.05)
	check(g.cars[1].position!=pos,"resume traffic")
	return true

func flow_recovery() -> bool:
	start()
	g.action("template")
	var normal:float=g.work.forecast.max()
	g.action("flow")
	check(g.work.rush and g.work.forecast.max()>normal,"rush forecast increases")
	g.save()
	g.free()
	start()
	check(g.work.rush and not g.rush,"draft spacing persisted separately")
	g.action("run")
	check(g.rush and g.mode=="run","commit rush")
	for frame in 400:
		g._process(.05)
		if g.mode=="broken": break
	check(g.mode=="broken" and g.failed_pair.size()==2,"rush collapse")
	g.money=0
	var points:int=g.progress.xp
	var count:int=g.traffic
	g._process(3.3)
	check(g.crash.report and g.mode=="broken","review waits for player")
	g.action("rebuild_bridge")
	check(g.mode=="edit" and g.work.rush and g.money==0 and g.recovery_credit>=35,"emergency construction reserve")
	g.action("flow")
	g.work.selected=21
	g.action("upgrade")
	check(g.work.forecast.max()<1. and g.build_cost()==0,"affordable recovery")
	g.action("run")
	check(g.mode=="run" and g.money==0 and g.recovery_credit==0 and g.progress.xp>=points and g.traffic==count,"no payout or reset after repair")
	# Measure ordinary traffic without random weather affecting the repaired bridge.
	g.road_event.remaining=60.
	for frame in 950: g._process(.05)
	check(g.mode=="run" and g.traffic>count,"safe following cycle")
	g.action("edit")
	g.action("flow")
	for i in g.t.bars.size():
		if g.work.forecast[i]>.96:
			g.work.selected=i
			g.action("upgrade")
	check(g.work.forecast.max()<=1.,"rush reinforcement")
	g.action("run")
	g.free()
	start()
	check(g.rush and g.mode=="run","rush restored")
	var before:int=g.traffic
	g.road_event.remaining=60.
	for frame in 750: g._process(.05)
	check(g.mode=="run" and g.traffic==before+10,"one full rush cycle")
	return true

func road_events() -> bool:
	start()
	g.action("template")
	g.money=5000
	for i in g.t.bars.size(): g.t.bars[i][2]=2
	g.rebuild()
	g.progress.xp=200
	g.action("run")
	g.completed=true
	g.admitted=2
	var e=g.road_event
	e.rng.seed=83
	for step in 601: g._process(.05)
	check(e.kind!="" and e.remaining>11.8,"first warning after 30 seconds")
	g.action("pause")
	var remaining=e.remaining
	g._process(10.)
	check(e.remaining==remaining,"pause freezes warning")
	g.hud.menu.back()
	g.action("edit")
	g._process(5.)
	check(e.remaining==remaining,"workshop freezes warning")
	g.action("cancel")
	e.warn(g,"cargo")
	check(e.peak>0 and not e.accepted,"load estimate before consent")
	g.action("skip_event")
	check(e.kind=="" and e.remaining>=30. and e.remaining<=60. and not e.available(g).has("cargo"),"cooldown excludes last event")
	e.warn(g,"convoy")
	var amount=g.money
	g._process(12.1)
	check(e.kind=="" and g.money>=amount,"ignored convoy skipped")
	for name in ["convoy","cargo","ambulance"]:
		e.warn(g,name)
		g.action("accept_event")
		g.action("edit")
		check(e.accepted and g.work.forecast.max()<1.,"forecast "+name)
		g.action("cancel")
		for i in 241: g._process(.05)
		check(e.in_transit() and e.slots.size()==(3 if name=="convoy" else 1),"dispatch "+name)
		for slot_id in e.slots:
			check(g.cars[slot_id].get_meta("event","")==name and is_equal_approx(g.masses[slot_id],e.special_mass(0)),"model and load "+name)
		if name=="convoy":
			g.save()
			var phase=g.road_phase
			g.free()
			start()
			e=g.road_event
			check(e.in_transit() and e.slots.size()==3 and is_equal_approx(g.road_phase,phase),"convoy survives reload")
		var before=g.money
		var reward=e.bonus
		var count=g.traffic
		for i in 1200:
			g._process(.05)
			if not e.in_transit(): break
		check(g.mode=="run" and e.kind=="" and g.money==before+(g.traffic-count)*g.rate()+reward,"exact reward "+name)
	check(g.contracts.deliveries==3 and g.contracts.available("dispatch",g.traffic),"completed deliveries count toward region")
	e.warn(g,"peak")
	var normal=g.speed()
	g.action("accept_event")
	g._process(12.1)
	check(g.speed()==2.*normal,"peak throughput")
	g._process(16.1)
	check(g.speed()==normal and e.kind=="","peak ends")
	e.warn(g,"rain")
	g._process(12.1)
	g._process(2.)
	check(g.valley.rain.emitting,"storm visible")
	e.reset()
	e.warn(g,"incident")
	amount=g.money
	g.save_blocked=true
	g.action("accept_event")
	check(not e.accepted and g.money==amount,"refund on save failure")
	g.save_blocked=false
	g.action("accept_event")
	g.action("accept_event")
	e.tick(g,12.1)
	check(g.money==amount-10 and e.kind=="","single protection charge")
	e.warn(g,"incident")
	var weakest=g.t.health.min()
	e.tick(g,12.1)
	check(is_equal_approx(g.t.health.min(),weakest-.12),"unattended incident")
	e.warn(g,"flood")
	var health=g.t.health.duplicate()
	g._process(12.1)
	g._process(2.)
	check(g.valley.water.position.y> -3. and g.t.health[8]<health[8],"flood damages submerged supports")
	g._process(14.1)
	check(e.kind=="" and is_equal_approx(g.valley.water.position.y,-7.3),"water recedes")
	e.warn(g,"flood")
	g.money=0
	g.action("accept_event")
	check(not e.accepted and g.money==0,"cannot overdraw for protection")
	g.money=100
	g.action("accept_event")
	health=g.t.health.duplicate()
	e.tick(g,12.1)
	e.tick(g,5.)
	check(g.t.health==health,"flood protection")
	g.begin_failure(g.t.loads(g.weights(),1.))
	check(e.kind=="" and e.slots.is_empty(),"collapse clears event")
	return true

func signal_control() -> bool:
	start()
	g.action("template")
	g.money=5000
	for b in g.t.bars: b[2]=2
	g.progress.xp=900
	g.rebuild()
	g.action("run")
	g.completed=true
	g.admitted=5
	g.road_event.remaining=999.
	g.action("red")
	var on_deck:int=g.flow_info()[0]
	var before=g.traffic
	for frame in 1000: g._process(.05)
	var c=g.signals
	check(g.traffic==before+on_deck and g.flow_info()[0]==0,"red drains only committed traffic")
	check(c.queue.size()==10 and c.reputation<80. and g.income_per_minute()==0,"red queues entire lane with waiting cost")
	g.road_event.warn(g,"peak")
	g.action("accept_event")
	var held_money=g.money
	for frame in 580: g._process(.05)
	check(g.money==held_money and g.road_event.kind=="","closed bridge cannot earn rush bonus")
	check(g.weights()==[0.,1.,1.,1.,1.,1.,1.,1.,0.],"queue has no load")
	var stopped=c.x.duplicate()
	var wheel=g.valley.wheels[0].rotation.z
	g._process(.25)
	check(c.x==stopped and g.valley.wheels[0].rotation.z==wheel,"stopped wheels and cars")
	g.action("pause")
	var delay=c.longest()
	g._process(2.)
	check(c.longest()==delay,"paused queue timer")
	g.hud.menu.back()
	g.action("edit")
	g.action("cancel")
	check(c.x==stopped and c.light==c.Light.RED,"editor preserves queue")
	g.save()
	g.free()
	start()
	c=g.signals
	check(c.queue.size()==10 and c.light==c.Light.RED and c.longest()>=delay-.01,"queue restored")
	g.road_event.remaining=999.
	g.action("one")
	before=g.traffic
	for frame in 400: g._process(.05)
	check(g.traffic==before+1 and not c.release_one and c.queue.size()==10,"one car crosses then gate shuts")
	g.action("yellow")
	var initial_reputation=c.reputation
	var widest:=0
	var min_gap:=INF
	for frame in 1600:
		g._process(.05)
		if frame<350: continue
		var xs=c.x.filter(func(x): return absf(x)<15.)
		xs.sort()
		widest=maxi(widest,xs.size())
		for j in range(1,xs.size()): min_gap=minf(min_gap,xs[j]-xs[j-1])
	check(widest==2 and min_gap>=15.99,"yellow spaces traffic")
	check(c.reputation>initial_reputation,"traffic rebuilds reputation")
	g.action("heavy")
	g.action("green")
	var isolated:=true
	var heavy_seen:=false
	for frame in 2100:
		g._process(.05)
		if frame<350: continue
		for i in c.x.size():
			if absf(c.x[i])<15. and g.fleet[i]>=2:
				heavy_seen=true
				if g.flow_info()[0]!=1: isolated=false
	check(isolated and heavy_seen,"heavy vehicles cross alone")
	g.action("heavy")
	for frame in 2000: g._process(.05)
	check(c.queue.is_empty() and g.mode=="run","green clears queue")
	g.action("red")
	for frame in 900: g._process(.05)
	g.road_event.warn(g,"convoy")
	g.action("accept_event")
	for frame in 260: g._process(.05)
	check(g.road_event.in_transit() and g.road_event.slots.size()==3,"convoy joins red queue")
	for i in g.road_event.slots:
		check(g.cars[i].get_meta("event","")=="convoy" and c.x[i]< -15.,"queued convoy matches vehicle")
	g.action("green")
	for frame in 1400:
		g._process(.05)
		if not g.road_event.in_transit(): break
	check(g.road_event.kind=="" and g.mode=="run","queued convoy completes")
	return true

func lesson_input(point:Vector2,pressed:bool) -> void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=point
	event.pressed=pressed
	g._unhandled_input(event)

func lesson_tap(point:Vector2) -> void:
	lesson_input(point,true)
	lesson_input(point,false)

func lesson_flow() -> bool:
	start(true,true)
	var steps=Game.Tutorial.Step
	check(g.lesson.active and g.lesson.step(g)==steps.ROAD,"new player lesson")
	lesson_tap(g.work.project(g.camera,g.t.points[4]))
	check(g.work.anchor==g.work.NONE and g.work.total==0,"ignore unrelated taps")
	for i in 3:
		var pair:Array=g.lesson.LINKS[i]
		var a:Vector2=g.work.project(g.camera,pair[0])
		var b:Vector2=g.work.project(g.camera,pair[1])
		if i==1:
			lesson_input(a,true)
			lesson_input(b,false)
		else:
			lesson_tap(a)
			lesson_tap(b)
		check(g.lesson.step(g)==i+1,"guided construction "+str(i))
		g.free()
		start(true,true)
		check(g.lesson.step(g)==i+1,"continue guided draft "+str(i))
	g.action("template")
	check(g.lesson.step(g)==steps.OPEN and g.work.forecast[g.lesson.STEEL_BEAM]>1.,"lesson highlights overloaded beam")
	g.action("run")
	check(g.progress.xp==90 and g.flow_tier==0 and g.lesson.pending==25,"light fleet first")
	for i in 1000: g._process(.05)
	check(g.traffic==1 and g.money==119 and g.road_event.kind=="","first fare waits for input")
	g.action("red")
	for i in 800: g._process(.05)
	check(g.signals.reputation==100 and not g.signals.queue.is_empty(),"safe lesson queue")
	g.free()
	start(true,true)
	check(g.lesson.step(g)==steps.SELECT and g.lesson.pending==25,"resume before upgrade")
	var beam:Array=g.lesson.beam_points(g)
	lesson_tap(g.hud.get_global_transform()*((beam[0]+beam[1])*.5))
	check(g.lesson.step(g)==steps.UPGRADE,"tap highlighted beam")
	var cash:int=g.money
	g.action("quick")
	check(g.progress.xp==125 and g.money==cash-35 and g.lesson.step(g)==steps.GO,"upgrade and release XP once")
	g.free()
	start(true,true)
	g.action("green")
	check(not g.lesson.active and g.signals.light==0 and g.progress.xp==125,"graduate")
	g.free()
	start(true,true)
	check(not g.lesson.active and g.flow_tier==1,"graduation persists")
	for i in 500: g._process(.05)
	check(g.mode=="run" and g.traffic>4,"safe traffic after lesson")
	g.new_game()
	check(g.lesson.active,"restart lesson")
	g.action("template")
	g.action("run")
	g.action("skip_lesson")
	check(not g.lesson.active and g.progress.xp==115 and g.lesson.pending==0,"skip restores XP")
	g.free()
	start(true,true)
	check(not g.lesson.active and g.progress.xp==115,"skip persists")
	return true

func crash_review() -> bool:
	start()
	g.action("template")
	g.action("run")
	for frame in 1000:
		g._process(.02)
		if g.mode=="broken": break
	var report=g.crash
	check(g.mode=="broken" and report.failed==21 and report.repaired_peak>1.,"forecast flags weak steel after repair")
	check(report.vehicle_kinds==[0,1,0] and report.peak==g.stress,"failure snapshot")
	check(report.frames.size()>20 and report.frames.size()<=51,"bounded replay history")
	var positions=g.signals.snapshot()
	var plan=g.t.snapshot()
	var totals=[g.traffic,g.money,g.progress.xp]
	g._process(.31)
	check(not g.beams[21].visible and report.fragments.size()==2 and report.fragments[0].visible,"fracture splits the beam")
	g.action("review")
	check(report.report and g.camera.h_offset==0. and g.camera.v_offset==0.,"skip resets shake")
	g._process(15.)
	check(report.report and g.mode=="broken" and g.income_per_minute()==0,"no report timeout")
	g.action("replay")
	check(report.replay and g.failure_time< -2. and g.beams[21].visible,"rewind before break")
	var time:float=g.failure_time
	g.action("pause")
	g._process(3.)
	check(g.failure_time==time,"pause freezes replay")
	g.hud.menu.choose("resume")
	g._process(1.)
	check(is_equal_approx(g.failure_time,time+.5),"half-speed replay")
	g.ui_motion=false
	g._process(-g.failure_time*2.+.5)
	check(g.camera.v_offset==0. and g.camera.h_offset==0.,"reduced motion")
	for i in 130: g._process(.05)
	check(report.report and not g.splashed.is_empty(),"return to review after water impact")
	check(positions==g.signals.snapshot() and plan==g.t.snapshot() and totals==[g.traffic,g.money,g.progress.xp],"replay isolated from simulation")
	g.action("replay")
	g.action("review")
	g.action("rebuild_bridge")
	check(g.mode=="edit" and g.failed_pair.size()==2 and g.t.snapshot()==plan,"repair after repeated playback")
	# A worn deck segment that survives the cycle at full strength.
	g.t.health[3]=.35
	var loads=g.t.loads(g.weights(),1.)
	loads.fill(0.)
	loads[3]=1.15
	var worn=Game.CrashReview.new()
	worn.capture(g,loads)
	check(worn.repaired_peak<=1. and worn.advice.begins_with("Отремонтируйте"),"repair when wear alone is decisive")
	return true

func contracts() -> bool:
	start()
	g.action("template")
	g.t.bars[21][2]=2
	g.action("run")
	g.action("contracts")
	var board=g.contracts
	var first=board.offers.duplicate()
	check(first==["safe","manual","rating"],"first three local offers")
	var positions=g.signals.snapshot()
	var remaining:float=g.road_event.remaining
	g._process(90.)
	check(g.mode=="contracts" and g.signals.snapshot()==positions and remaining==g.road_event.remaining,"board pauses traffic and events")
	g.navigate_back()
	check(g.mode=="run","back from board")
	g.action("contracts")
	g.action("take_freight")
	check(board.active=="" and g.mode=="contracts","reject unavailable job")
	g.action("take_safe")
	for frame in 340: g._process(.05)
	check(board.progress==g.traffic and board.progress>0,"real crossings advance job")
	var count:int=board.progress
	g.save()
	g.free()
	start()
	board=g.contracts
	check(board.active=="safe" and board.progress==count and board.offers==first,"resume in progress")
	g.road_event.remaining=60.
	for frame in 1200:
		g._process(.05)
		if board.ready(): break
	check(board.ready() and board.progress==12,"safe streak completed")
	g.action("contracts")
	var balance:int=g.money
	g.save_blocked=true
	g.action("claim_job")
	check(board.ready() and g.money==balance and board.finished==0,"reward write failure rolls back")
	g.save_blocked=false
	g.action("claim_job")
	g.action("claim_job")
	check(g.money==balance+70 and board.finished==1 and board.active=="","job reward exactly once")
	check(board.offers==["rush","budget","rain"],"replace all offers")
	g.action("take_budget")
	board.crossed(g,0)
	check(board.progress==1 and board.cost(g.t)==1430,"full design price within limit")
	g.t.bars[1][2]=2
	g.t.bars[2][2]=2
	g.t.bars[3][2]=2
	board.crossed(g,0)
	check(board.progress==1,"over-budget design excluded")
	g.action("contracts")
	g.action("drop_job")
	check(board.active=="budget","confirm cancellation first")
	g.action("cancel_job")
	g.action("drop_job")
	check(board.progress==0 and board.active=="" and board.finished==1,"cancel without losing prior wins")
	g.traffic=25
	g.action("task_traffic")
	g.action("task_traffic")
	check(g.money==balance+130,"regional bonus once")
	g.free()
	start(true,false,true)
	board=g.contracts
	check("traffic" in board.claimed and not board.available("traffic",25) and board.finished==1,"claims persist")
	g.remember()
	g.load_level(1)
	check(g.contracts.finished==0 and g.contracts.claimed.is_empty(),"separate region")
	g.load_level(0)
	check(g.contracts.finished==1 and "traffic" in g.contracts.claimed,"return to region")
	g.new_game()
	g.action("skip_lesson")
	g.action("template")
	g.t.bars[21][2]=2
	g.action("run")
	board=g.contracts
	check(board.claimed.is_empty() and board.finished==0,"fresh jobs on restart")
	g.action("contracts")
	g.action("take_manual")
	g.action("one")
	g.action("one")
	check(board.progress==0,"no reward for tapping single")
	for frame in 240: g._process(.05)
	check(board.progress==1,"one real manual entry")
	board.active="rating"
	g.signals.reputation=94.
	g._process(.05)
	check(board.progress==0,"low reputation breaks streak")
	board.active="rush"
	board.crossed(g,0)
	check(board.progress==0,"normal traffic excluded")
	g.rush=true
	board.crossed(g,0)
	check(board.progress==1,"dense flow counted")
	board.active="rain"
	g.valley.rain.emitting=false
	board.crossed(g,0)
	g.valley.rain.emitting=true
	board.crossed(g,0)
	check(board.progress==2,"rain only")
	board.active="freight"
	board.crossed(g,1)
	board.crossed(g,2)
	check(board.ready(),"heavy vehicles only")
	board.interrupt("collapse")
	check(board.ready(),"earned reward survives collapse")
	board.active="endurance"
	g.work.selected=3
	g.action("quick")
	check(board.progress==0,"bridge work restarts endurance")
	board.active="safe"
	board.progress=5
	g.begin_failure(g.t.loads(g.weights(),1.))
	check(board.progress==0 and board.active=="safe","collapse restarts safe streak")
	return true

func region_map() -> bool:
	start()
	g.action("template")
	g.t.bars[21][2]=2
	g.action("run")
	g.traffic=g.GOALS[0]
	g.approved=true
	g.admitted=1
	var before:int=g.money
	g.check_goal()
	g.check_goal()
	check(g.completed and g.money==before+180 and g.unlocked==0,"valley goal pays once without unlocking pass")
	g.action("map")
	var snapshot=g.signals.snapshot()
	g._process(10.)
	for i in range(1,6):
		g.action("m"+str(i))
		g.load_level(i)
		check(g.mode=="map" and g.level==0,"locked region "+str(i))
	g.action("m0")
	check(g.mode=="run" and g.signals.snapshot()==snapshot,"map closes without resetting traffic")
	g.action("map")
	g.navigate_back()
	check(g.mode=="run","map back")
	var data=g.read_slot(slot)
	var old_design=g.t.snapshot()
	data.level=2
	data.unlocked=4
	data.records["2"]=old_design.duplicate(true)
	data.records["2"].traffic=56
	data.draft=old_design.duplicate(true)
	data.draft.bars[0][2]=0
	data.running=false
	check(g.write_slot(data),"previous release slot")
	g.free()
	start()
	check(g.level==0 and g.traffic==12 and g.completed and g.t.snapshot()==old_design,"locked save resumes valley with its own design")
	check(g.money==before+180 and g.records["2"].traffic==56 and g.records["2"].parked_draft.bars[0][2]==0,"preserve money and other region draft")
	g.action("map")
	g.action("m2")
	check(g.level==0 and g.mode=="map","old unlock cannot bypass release gate")
	g.action("resume_map")
	g.save()
	g.free()
	start()
	check(g.mode=="run" and g.level==0 and g.records["2"].parked_draft.bars[0][2]==0,"parked draft survives relaunch")
	return true

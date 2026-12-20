extends SceneTree

const Game=preload("res://main.gd")
const Progress=preload("res://progression.gd")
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
	for name in ["awards","workshop","unlock","transport","placement","migration","campaign"]:
		if await call(name)!=true: check(false,"Interrupted "+name)
		if is_instance_valid(g): g.free()
		for suffix in ["",".tmp",".bak"]:
			if FileAccess.file_exists(slot+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(slot+suffix))
	print("Progression: %d passed, %d failed"%[passed,failed])
	quit(1 if failed>0 else 0)

func start() -> void:
	g=Game.new()
	g.save_path=slot
	root.add_child(g)
	g.set_process(false)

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
	check(g.fleet==[0,0,0,0] and g.masses==[2.,2.,2.,2.],"only cars on level 1")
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
	check(g.progress.xp==45 and g.hud.xp.labels.is_empty(),"unchanged trial")
	return true

func unlock() -> bool:
	prepare_wood()
	g.progress.xp=95
	g.action("upgrade")
	g.action("run")
	g._process(.4)
	await process_frame
	check(g.progress.xp==105 and g.offer_available(),"unlock and carry")
	check(g.hud.xp.shown(105)==Vector2i(1,100),"level fills to 100 before change")
	g.hud.xp.advance(.27)
	check(g.hud.xp.shown(105)==Vector2i(2,5),"animated carry")
	g.free()
	start()
	check(g.progress.xp==105 and g.money==1475 and g.hud.xp.labels.is_empty(),"restart during animation")
	check(g.hud.xp.shown(105)==Vector2i(2,5) and g.admitted==0,"level 2 waiting")
	for i in 300: g._process(.05)
	await process_frame
	await process_frame
	check(g.fleet==[0,0,0,0] and g.hud.hits.has("test_vehicle"),"manual consent")
	g.action("test_vehicle")
	check(g.trial==1 and g.admitted==0 and g.masses[1]==4.,"trial in progress")
	for i in 300: g._process(.05)
	check(g.admitted==0 and g.trial==-1 and g.unlocked==0,"stock bridge fails minibus")
	g.work.selected=21
	var balance=g.money
	g.action("quick")
	check(g.mode=="run" and g.money==balance-35 and g.t.bars[21][2]==2,"inline reinforcement")
	g.action("test_vehicle")
	for i in 300: g._process(.05)
	check(g.admitted==1 and g.trial==-1,"minibus approved")
	g.free()
	start()
	check(g.admitted==1 and g.fleet[1]==1,"approval persisted")
	g.load_level(1)
	check(g.admitted==0 and g.progress.xp==115 and g.hud.xp.labels.is_empty(),"map transition")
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
	g.progress.xp=900
	g.approved=true
	for i in 5:
		g.start_trial()
		check(g.trial==i+1 and g.fleet[1]==i+1,"next vehicle")
		for frame in 270:
			g._process(.05)
			if g.trial<0: break
		if g.admitted!=i+1:
			# Heavier vehicles need an upgraded bridge.
			for bar in g.t.bars: bar[2]=2
			g.rebuild()
			g.start_trial()
			for frame in 270: g._process(.05)
		check(g.admitted==i+1 and g.trial<0,"completed drive %d"%(i+1))
	check(not g.offer_available(),"no further unlock")
	g.admitted=4
	g.set_fleet(4)
	g.start_trial()
	g.cars[1].position.x=0.
	g.t.bars[21][2]=0
	g.t.health[21]=.05
	g._process(.02)
	check(g.mode=="run" and g.trial==-1 and g.admitted==4 and g.fleet[1]==4,"overloaded trial reverts")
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
	start()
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
		while not g.completed and steps<3200 and g.mode=="run":
			if g.offer_available() and g.approved and g.next_vehicle()==g.target():
				g.action("test_vehicle")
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


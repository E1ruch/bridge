extends Node3D
const Valley=preload("res://valley.gd")
const Truss=preload("res://truss.gd")
const SAVE="user://bridge_v1.json"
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
const UPGRADE_PRICES={0:350,1:250,3:200}
const UPGRADE_LIMIT=5
var upgrades=[0,0,0,0]
var records={}
var traffic=0
var stress=0.0
var work=preload("res://workshop.gd").new()
var first_build=false
var draft={}
var failure_time=0.0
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

func apply_quality():
	get_viewport().msaa_3d=Viewport.MSAA_DISABLED if low_quality else Viewport.MSAA_4X
	valley.quality(low_quality)


func _ready():
	testing="--test-game" in OS.get_cmdline_user_args()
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
	save()
	hud=preload("res://hud.gd").new()
	hud.game=self
	add_child(hud)
	if testing: call_deferred("smoke")

func base_design():
	var design=Truss.new()
	if level>=2:
		for b in design.bars: b[2]=2
	return design

func load_level(index):
	if valley:
		remove_child(valley)
		valley.queue_free()
	level=index
	clear_failure()
	valley=Valley.new()
	add_child(valley)
	valley.build(level)
	apply_quality()
	t=base_design()
	var data=records.get(str(level),{})
	traffic=int(data.get("traffic",0))
	approved=data.get("approved",true)
	if data.has("bars"): t.restore(data)
	missing=data.get("missing",level>0)
	if first_build: t.blank()
	if missing or first_build: approved=false
	saved_design=t.snapshot()
	work.reset_pointer()
	cars.clear()
	for i in 4:
		var c=valley.car(i)
		valley.add_child(c)
		c.position=Vector3([-10,0,10,-20][i],.36,0)
		cars.append(c)
	mode="run"
	rebuild()
	stress=0
	popup=0
	if missing: challenge()
	elif first_build or not draft.is_empty(): edit()
	if not draft.is_empty():
		t.restore(draft)
		draft={}
		rebuild()

func challenge():
	edit()
	work.tool=2 if level>=2 else 1
	for i in range(level):
		var idx=Truss.N+3*i
		t.bars.remove_at(idx)
		t.health.remove_at(idx)
	rebuild()
	say("Ремонт • восстановите пропущенные балки",5)

func remember():
	if mode!="edit": saved_design=t.snapshot()
	var entry=saved_design.duplicate(true)
	entry.merge({"traffic":traffic,"approved":approved,"missing":missing})
	records[str(level)]=entry

func rate():
	return (30+level*10)*(1+upgrades[0])

func speed():
	return 2.4+.55*upgrades[1]

func save():
	if testing: return
	remember()
	var data={"first_build":first_build,"draft":t.snapshot() if mode=="edit" else {},"low_quality":low_quality,"money":money,"level":level,"unlocked":unlocked,"upgrades":upgrades,"records":records,"time":int(Time.get_unix_time_from_system()),"running":approved and mode!="broken"}
	var file=FileAccess.open(SAVE+".tmp",FileAccess.WRITE)
	if not file: return
	file.store_string(JSON.stringify(data))
	file.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE+".tmp"),ProjectSettings.globalize_path(SAVE))

func restore():
	if not FileAccess.file_exists(SAVE): return
	var data=JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not data is Dictionary or not data.has_all(["records","time","upgrades","money","level","unlocked"]): return
	first_build=data.get("first_build",false)
	draft=data.get("draft",{})
	low_quality=data.get("low_quality",false)
	records=data.records
	money=int(data.money)
	level=int(data.level)
	unlocked=int(data.unlocked)
	for i in 4: upgrades[i]=int(data.upgrades[i])
	var seconds=clampi(int(Time.get_unix_time_from_system())-int(data.time),0,3600*(1+upgrades[3]))
	if seconds>=60 and data.get("running",false):
		last_income=int(seconds*speed()/10*rate()*.15)
		money+=last_income
		say("Пока вас не было   +%d монет"%last_income,5)

func _notification(what):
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
	if mode=="edit": work.update(t,12+level*3,1+.2*upgrades[2])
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
	return Truss.axle_loads(cars[1].position.x,12+level*3)

func _process(dt):
	if not hud: return
	duration-=dt
	popup-=dt
	hud.queue_redraw()
	if mode in ["pause","shop","map"]: return
	valley.animate(dt,mini(2,traffic/6),mode=="edit")
	if mode=="edit":
		autosave+=dt
		if autosave>=5:
			save()
			autosave=0
		return
	if mode=="broken":
		advance_failure(dt)
		return
	var values=t.loads(weights(),1+.2*upgrades[2])
	stress=values.max() if t.stable else 1.5
	paint(values)
	if stress>1:
		var idx=values.find(stress)
		if idx>=Truss.N and t.bars.size()>2*t.points.size()-3:
			var before=t.snapshot()
			t.remove_bar(idx)
			t.prepare()
			if t.stable:
				rebuild()
				say("Балка сломалась. Нагрузка перешла на соседние балки")
				save()
				return
			t.restore(before)
			t.prepare()
		begin_failure(values)
		return
	if approved: t.wear(values,dt)
	valley.drive(speed()*dt)
	for i in cars.size():
		var c=cars[i]
		var old=c.position.x
		c.position.x+=speed()*dt
		if old<15 and c.position.x>=15:
			if i==1: approved=true
			if approved:
				reward=rate()
				money+=reward
				traffic+=1
				popup=1.25
				if traffic>=12 and level==unlocked and unlocked<5:
					unlocked+=1
					say("Открыт регион «%s»"%NAMES[unlocked],4)
		if c.position.x>20: c.position.x-=40
	autosave+=dt
	if autosave>=5:
		save()
		autosave=0

func clear_failure():
	failed_pair.clear()
	falling.clear()
	splashed.clear()

func begin_failure(values):
	clear_failure()
	mode="broken"
	approved=false
	failure_time=0
	duration=0
	failed_percent=roundi(stress*100)
	failed_x=0
	if not values.is_empty():
		var idx=values.find(stress)
		failed_pair=[t.points[t.bars[idx][0]],t.points[t.bars[idx][1]]]
		failed_x=beams[idx].position.x
		beams[idx].material_override.albedo_color=Color("ff1524")
	for shadow in valley.shadows: shadow.hide()
	for piece in bridge.get_children()+cars:
		if piece in cars and absf(piece.position.x)>15: continue
		var distance=piece.position.x-failed_x
		var delay=.32+absf(distance)*.018
		var dx=speed()*.44 if piece in cars else clampf(-distance*.18,-1.7,1.7)
		var spin=signf(distance)*1.1+sin(falling.size()*2.4)*.68
		falling.append([piece,piece.position,piece.rotation.z,delay,dx,spin])
	save()

func advance_failure(dt):
	failure_time+=dt
	# Ballistic debris with a short delay propagating from the first failure.
	for entry in falling:
		var piece=entry[0]
		var elapsed=failure_time-entry[3]
		if elapsed<=0 or not piece.visible: continue
		piece.position=entry[1]+Vector3(entry[4]*elapsed,-6.7*elapsed*elapsed,0)
		piece.rotation.z=entry[2]+entry[5]*elapsed
		if piece.position.y<=-7.3:
			piece.hide()
			var bin_id=roundi(piece.position.x/3.5)
			if not splashed.has(bin_id) and absf(piece.position.x)<13:
				splashed[bin_id]=true
				valley.splash(piece.position.x)

func edit():
	mode="edit"
	saved_design=t.snapshot()
	work.begin(t)
	duration=0
	for c in cars: c.visible=false
	rebuild()

func reset_cars():
	clear_failure()
	for shadow in valley.shadows: shadow.show()
	for i in cars.size():
		var c=cars[i]
		c.visible=true
		c.rotation=Vector3.ZERO
		c.position=Vector3([15,-15,-5,5][i],.36,0)
	stress=0
	mode="run"
	work.reset_pointer()
	rebuild()

func action(id):
	var idx=work.selected
	work.reset_pointer()
	duration=0
	match id:
		"edit": edit()
		"run":
			if not t.complete():
				say("Соедините берега дорогой")
				return
			if not t.stable:
				say("Мост неустойчив. Соедините узлы треугольниками")
				return
			var price=work.total
			if price>money:
				say("Не хватает %d монет"%(price-money))
				return
			first_build=false
			missing=false
			money-=price
			saved_design=t.snapshot()
			approved=false
			reset_cars()
			say("Испытание • пропустите грузовик",3)
			save()
		"cancel":
			if first_build: return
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
			rebuild()
		"heat":
			work.heat=not work.heat
			rebuild()
		"dismiss": pass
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
			if id!="remove" and work.total>money:
				var shortage=work.total-money
				t.restore(work.history.pop_back())
				rebuild()
				say("Не хватает %d монет"%shortage)
			if id!="remove": work.selected=idx
		"repair":
			# Recover a viable starting design even if the player spent everything.
			t=base_design()
			saved_design=t.snapshot()
			reset_cars()
			save()
		"pause","map": mode=id
		"shop":
			mode="shop"
			hud.hits.clear()
			hud.queue_redraw()
			hud.shop.open()
		"quality":
			low_quality=not low_quality
			apply_quality()
			save()
		"close":
			if mode=="shop": hud.shop.close()
			mode="run"
		_:
			idx=int(id.substr(1))
			if id[0]=="t": work.tool=idx
			if id[0]=="m" and idx<=unlocked:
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
				hud.shop.feedback(idx,0)
				save()

func upgrade_cost(i):
	return UPGRADE_PRICES[i]*(1<<upgrades[i])

func _unhandled_input(e):
	if mode=="shop": return
	if e is InputEventMouseMotion: work.cursor=e.position
	if not e is InputEventMouseButton or e.button_index!=MOUSE_BUTTON_LEFT: return
	if e.pressed:
		for id in hud.hits:
			if hud.hits[id].has_point(e.position):
				action(id)
				hud.hits.clear()
				return
		if mode=="run":
			var index=work.hit(self,e.position)
			if index>=0:
				edit()
				work.selected=index
				hud.hits.clear()
				return
	if mode=="edit": work.pointer(self,e.position,e.pressed)

func check_redundancy():
	load_level(0)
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
	money=2480
	upgrades=[2,1,1,1]
	action("shop")
	assert(hud.shop.visible and hud.shop.buttons.keys()==[-1,0,1,3])
	action("u2")
	assert(upgrades==[2,1,1,1] and money==2480)
	action("u0")
	assert(upgrades[0]==3 and money==1080)
	action("u0")
	assert(money==1080 and upgrades[0]==3 and hud.shop.shortage==1720)
	action("u1")
	action("u3")
	assert(money==180 and upgrades==[3,2,1,2])
	money=9000
	for i in 3: action("u0")
	assert(money==600 and upgrades[0]==5 and hud.shop.buttons[0].disabled)
	action("close")
	assert(mode=="run" and not hud.shop.visible)
	money=balance
	upgrades=previous
	print("SHOP PASS")

func smoke():
	check_shop()
	assert(t.stable)
	assert(valley.wheels.size()==9 and valley.shadows.size()==4)
	valley.drive(.25)
	assert(valley.wheels[0].rotation.z<0)
	action("pause")
	action("quality")
	assert(valley.air.dust.multimesh.visible_instance_count==32)
	assert(not valley.sun.shadow_enabled and valley.rain.amount==175)
	action("quality")
	assert(valley.air.dust.multimesh.visible_instance_count==112)
	assert(valley.sun.shadow_enabled and valley.rain.amount==650)
	action("close")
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
	for i in 3500: _process(.016)
	assert(unlocked>=1)
	action("map")
	action("m1")
	assert(level==1 and mode=="edit" and not t.stable)
	work.connect_grid(t,t.points[0],t.points[9])
	rebuild()
	action("run")
	assert(mode=="run")
	action("edit")
	work.tool=0
	for i in range(8,t.bars.size()): t.bars[i][2]=0
	rebuild()
	action("run")
	for i in 450: _process(.016)
	assert(mode=="broken" and failed_pair.size()==2)
	advance_failure(2.5)
	assert(not splashed.is_empty())
	action("edit")
	assert(t.find_bar(t.points.find(failed_pair[0]),t.points.find(failed_pair[1]))>=0)
	action("cancel")
	assert(failed_pair.is_empty() and valley.shadows[0].visible)
	for i in 450: _process(.016)
	assert(mode=="broken")
	action("repair")
	assert(mode=="run")
	for region in range(2,6):
		load_level(region)
		assert(mode=="edit")
		for b in saved_design.bars:
			if t.find_bar(b[0],b[1])<0: work.connect_grid(t,t.points[b[0]],t.points[b[1]])
		rebuild()
		action("run")
		for i in 500: _process(.05)
		assert(mode=="run" and approved and traffic>0)
	money=1500
	check_workshop()
	check_redundancy()
	print("GAME PASS")
	get_tree().quit()

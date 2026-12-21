extends Node3D
const Models=preload("res://models.gd")
var wheels=[]
var shadows=[]
var contact=ShaderMaterial.new()
var air=preload("res://atmosphere.gd").new()
var ridge=StandardMaterial3D.new()
var lamps=StandardMaterial3D.new()
var windows=StandardMaterial3D.new()
var shapes={}
var batches={}
var rng=RandomNumberGenerator.new()
var water:MeshInstance3D
var boat:Node3D
var sun:DirectionalLight3D
var sky:Environment
var rain:CPUParticles3D
var town=[]
var phase=0.0
var storm_level:=0.
var day_level:=1.
const PALETTES=[
	["92ad66","b58b69","346e60","759abd"],
	["89a78a","827f83","345e60","708ba5"],
	["e0b576","b77052","878f53","c58b72"],
	["d0dee1","7a879a","476f79","8aa8c2"],
	["83a478","787985","326673","748ba8"],
	["704c51","514554","963f39","975e65"]]

func mesh(kind):
	if not shapes.has(kind):
		var m
		if kind=="section": m=Models.girder()
		elif kind in Models.PROFILES: m=Models.shape(kind)
		elif kind in ["box","lamp","window"]: m=BoxMesh.new()
		else:
			m=CylinderMesh.new()
			m.radial_segments=12 if kind=="round" else (4 if kind=="roof" else 7)
			m.rings=1
			m.height=1
			m.top_radius={"round":0.5,"rock":0.43,"cone":0.015,"roof":0.01}[kind]
		if kind!="round": m=Models.faceted(m,kind)
		var mat=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.roughness=0.92
		mat.metallic_specular=.14
		if kind=="window": mat=windows
		if kind=="lamp": mat=lamps
		if m is ArrayMesh: m.surface_set_material(0,mat)
		else: m.material=mat
		shapes[kind]=m
	return shapes[kind]

func put(kind,pos,dim,color,rot=Vector3.ZERO):
	if not batches.has(kind): batches[kind]=[]
	var tint=Color(color)
	if pos.z < -16.:
		tint=tint.lerp(Color("839cac"),.22)
	batches[kind].append([Transform3D(Basis.from_euler(rot).scaled_local(dim),pos),tint])

func flush(parent):
	for kind in batches:
		var inst=MultiMeshInstance3D.new()
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=mesh(kind)
		mm.instance_count=batches[kind].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,batches[kind][i][0])
			mm.set_instance_color(i,batches[kind][i][1])
		inst.multimesh=mm
		parent.add_child(inst)
	batches.clear()

func tree(p,s,c):
	var tone=Color(c).lerp(Color("acc571"),.13+.12*sin(p.x*7.+p.z*1.6))
	put("round",p+Vector3.UP*s*.36,Vector3(.14,.8,.14)*s,"714e39")
	for i in 3:
		var width=1.14-i*.22
		put("cone",p+Vector3.UP*s*(.76+.4*i),Vector3(width,1.14,width)*s,tone.lightened(.055*i))

func build(level):
	contact.shader=preload("res://contact.gdshader")
	for mat in [lamps,windows]:
		mat.emission_enabled=true
		mat.emission=Color("c97b38")
	lamps.emission=Color("d99f50")
	lamps.albedo_color=Color("e2dabb")
	windows.albedo_color=Color("254869")
	rng.seed=451+level
	var pal=PALETTES[level]
	sun=DirectionalLight3D.new()
	# Keep the orthographic shadow projection fixed as sky colours change.
	sun.rotation_degrees=Vector3(-47,-32,0)
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_opacity=.56
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=68
	sun.shadow_bias=.06
	add_child(sun)
	sky=Environment.new()
	sky.background_mode=Environment.BG_COLOR
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color=Color("dfedff")
	var env=WorldEnvironment.new()
	env.environment=sky
	add_child(env)
	add_child(air)
	air.build(get_viewport().get_camera_3d(),level)
	ridge.vertex_color_use_as_albedo=true
	ridge.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ridge.cull_mode=BaseMaterial3D.CULL_DISABLED
	preload("res://landscape.gd").new().build(self,get_viewport().get_camera_3d(),level,pal,ridge)
	# Tower crane on the far bank.
	var crane=Vector3(7.05,-4.53,-26)
	put("box",crane+Vector3.UP*2.7,Vector3(.19,5.4,.22),"c38b39")
	put("box",crane+Vector3(-.85,5,0),Vector3(4.6,.18,.22),"d49739")
	for segment in 10:
		put("box",crane+Vector3(-2.94+segment*.45,5.23,0),Vector3(.06,.6,.07),"d49739",Vector3(0,0,.82 if segment%2 else -.82))
	put("box",crane+Vector3(-.85,5.43,0),Vector3(4.6,.065,.09),"d49739")
	put("box",crane+Vector3(-2.8,4.14,0),Vector3(.04,1.7,.04),"48404c")
	put("box",crane+Vector3(-2.8,3.3,0),Vector3(.36,.22,.38),"f77125")
	# Permanent ground and trees are independent of city growth.
	var lots=[]
	for i in 23:
		var x=i*2.35-25
		if abs(x+4)<4.25: continue
		var p=Vector3(x,-4.17+sin(x*.35)*.39,-25-abs(sin(x*.24))*3)
		put("rock",p-Vector3.UP*4.55,Vector3(8.5,9,9),Color(pal[1]).darkened(.13))
		for j in 5:
			var edge=p+Vector3(rng.randf_range(-1.1,1.1),rng.randf_range(-2.2,-.8),rng.randf_range(3.6,5.6))
			put("rock",edge-Vector3.UP*2.7,Vector3(2.45,5.4,2.4),Color(pal[1]).lightened(rng.randf_range(.02,.3)),Vector3(.09,j,.12))
			put("rock",edge,Vector3(2.15,.21,2.12),Color(pal[0]).darkened(.12))
			tree(edge,rng.randf_range(.33,.64),pal[2])
			if j%2==0:
				var shore=edge+Vector3(.24,-.99,1.37)
				put("rock",shore-Vector3.UP*1.17,Vector3(1.65,2.38,1.52),Color(pal[1]).darkened(.14),Vector3(.13,j,.16))
				tree(shore,.62,pal[2])
		put("rock",p,Vector3(8,.42,9),pal[0])
		for j in 6: tree(p+Vector3(rng.randf_range(-1,1),0,rng.randf_range(1,2.35)),rng.randf_range(.31,.77),pal[2])
		for j in 5:
			var grove=p+Vector3(-1.+j*.49,.14,-1.8-.51*cos(j))
			tree(grove,.77+.28*sin(x*3.1+j),pal[2])
		lots.append(p)
	flush(self)
	for stage in 3:
		var block=Node3D.new()
		add_child(block)
		for i in range(stage,lots.size(),3):
			var p=lots[i]+Vector3.UP*.2
			var h=rng.randf_range(.96,1.68) * (1.8 if level==4 else 1.)
			put("box",p+Vector3.UP*h*.5,Vector3(1.52,h,1.55),["ecd7b5","dcb08a","cdd5cf"][i%3])
			put("box",p+Vector3.UP*(h-.035),Vector3(1.82,.095,1.82),"764e3b")
			put("box",p+Vector3.UP*.075,Vector3(1.61,.15,1.61),"8e8176")
			put("roof",p+Vector3.UP*(h+.38),Vector3(2.6,.89,2.6),["a75944","c17650","536580"][i%3],Vector3(0,PI/4,0))
			put("box",p+Vector3(.51,h+.53,0),Vector3(.22,.84,.22),"ac5941")
			put("box",p+Vector3(0,.27,.79),Vector3(.24,.56,.05),"774937")
			for j in [-.45,.45]:
				for floor_id in maxi(1,int(h/.77)):
					var sill=p+Vector3(j,h-.45-floor_id*.72,.79)
					put("box",sill,Vector3(.35,.47,.06),"86604f")
					put("window",sill+Vector3.BACK*.045,Vector3(.23,.36,.05),"ffffff")
					put("box",sill+Vector3(0,-.21,.06),Vector3(.41,.058,.1),"edcf9f")
		flush(block)
		town.append(block)
	# The build grid extends down to y=-6.3 even at x=±15.
	# Keep the front of the masonry behind the recessed girder web
	# (z=1.31-.09-.19), and foreground rocks outside the end plates.
	for side in [-1,1]:
		for j in 20:
			var ledge=Vector3(side*rng.randf_range(17.45,18.9),rng.randf_range(-2.7,-1.9),rng.randf_range(3.3,12))
			put("rock",ledge-Vector3.UP*3.8,Vector3(2.7,7.6,2.63),Color(pal[1]).lightened(rng.randf()*.22),Vector3(0,j,.13*side))
			put("rock",ledge,Vector3(2.4,.22,2.33),pal[0])
			if j%3==0: tree(ledge,rng.randf_range(.58,.93),pal[2])
		put("box",Vector3(22*side,-5,-5.7),Vector3(13,9.8,14),pal[1])
		put("box",Vector3(22*side,-.17,-5.7),Vector3(13.13,.45,14.18),pal[0])
		for i in 70:
			var p=Vector3(side*rng.randf_range(14.4,18),rng.randf_range(-7,-2),rng.randf_range(-12,13))
			if p.z> -2.:
				# Leave the bearings and both bottom end plates clear.
				if p.y-.211*p.z > -8.5:
					p.x=side*maxf(absf(p.x),18.6)
					p.y=minf(p.y,-3.15+.16*p.z)
			put("rock",p-Vector3.UP*3,Vector3(3.9,6,3.8),Color(pal[1]).lightened(rng.randf()*.26),Vector3(0,rng.randf(),.14*side))
			if i%3==0: tree(p,.73,pal[2])
			if i%2==0:
				put("rock",p,Vector3(3.43,.25,3.43),pal[0])
				for j in 4:
					put("cone",p+Vector3(rng.randf_range(-.95,.95),.21,rng.randf_range(-.9,.9)),Vector3(.24,.51,.28),Color(pal[0]).darkened(.13*j))
		for i in 35:
			tree(Vector3(side*rng.randf_range(15.8,21),0,rng.randf_range(-12,-2)),rng.randf_range(1,2.35),pal[2])
		# Framing pines and a shelf below the bridge bearings.
		for j in 5:
			var shelf=Vector3(side*(16.95+j*.9),-5.65+sin(j*3.7)*.4,8.+j*.56)
			put("rock",shelf-Vector3.UP*1.55,Vector3(2.5,3.15,2.65),Color(pal[1]).darkened(.16),Vector3(.12,j,.05))
			put("rock",shelf,Vector3(2.21,.17,2.34),pal[0])
			tree(shelf,[.72,1.15,.84,1.54,.99][j],pal[2])
		for j in 14:
			var foot=Vector3(side*(17.95+cos(j)*.7),-4.1+.44*cos(j*2.7),6.5+.43*j)
			put("rock",foot-Vector3.UP*2.,Vector3(2.4,4.,2.8),Color(pal[1]).lightened(.1),Vector3(.1,j,.09))
			put("rock",foot,Vector3(2.17,.16,2.52),pal[0])
			if j%3==0: tree(foot,.65+.16*sin(j),pal[2])
		for j in 17:
			var rock=Vector3(side*rng.randf_range(11.9,13.7),-7.22,rng.randf_range(-13,10))
			var span=rng.randf_range(.45,1.26)
			put("rock",rock,Vector3(span,span*.7,span*1.2),Color(pal[1]).lightened(.27),Vector3(.18,j,.32))
		for row in 6:
			put("box",Vector3(16.03*side,-.33-row*.61,-.96),Vector3(2.38,.595,3.8),["b69c85","ac927c"][row%2])
		put("box",Vector3(15.95*side,.11,-1.),Vector3(2.42,.28,3.9),"d4bda1")
		put("box",Vector3(14.45*side,-3.67,-.72),Vector3(3.98,.43,3.26),"c4ac92")
		put("box",Vector3(14.64*side,-4.74,-.69),Vector3(3.17,1.76,2.97),"927966")
		put("box",Vector3(14.5*side,-2.36,-.23),Vector3(1.01,2.09,2.2),"957d6c",Vector3(0,0,-.45*side))
		put("box",Vector3(20*side,.22,0),Vector3(10,.25,3),"505966")
		# Foreground pines hide the ends of the traffic loop on wide phones.
		for j in 9:
			var x=18.2+j*1.35
			var foot=Vector3(side*x,-.5,3.8+.6*cos(j))
			put("rock",foot-Vector3.UP*4.,Vector3(3.2,8.2,4.2),pal[1])
			put("rock",foot,Vector3(3.1,.36,4.),pal[0])
			tree(foot,2.77+.58*sin(j*4.+side),pal[2])
			var ledge=foot+Vector3(.32*side,-1.7-j*.23,2.5)
			put("rock",ledge-Vector3.UP*3.1,Vector3(3.1,6.2,3.9),Color(pal[1]).darkened(.14),Vector3(.08,j,.14))
			put("rock",ledge,Vector3(2.85,.29,3.65),pal[0])
			tree(ledge,1.14+.32*cos(j*2.7),Color(pal[2]).darkened(.17))
	# Booth and striped gate
	put("box",Vector3(15.9,1.1,-1.3),Vector3(1.15,1.6,1),"fff1ce")
	put("window",Vector3(15.9,1.36,-.77),Vector3(.85,.65,.1),"214661")
	put("roof",Vector3(15.9,2.12,-1.3),Vector3(2.2,.53,2),"ed482a",Vector3(0,PI/4,0))
	for i in 8: put("box",Vector3(15,.48+i*.22,1),Vector3(.13,.22,.13),"ff4531" if i%2 else "ffffff")
	flush(self)
	water=MeshInstance3D.new()
	var plane=PlaneMesh.new()
	plane.size=Vector2(64,84)
	plane.subdivide_depth=32
	water.mesh=plane
	water.position=Vector3(0,-7.3,9.5)
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://river.gdshader")
	mat.set_shader_parameter("flow_map",air.CLOUDS)
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.material_override=mat
	add_child(water)
	boat=Node3D.new()
	add_child(boat)
	put("rock",Vector3.ZERO,Vector3(1.14,.47,2.6),"e9dfc8")
	put("rock",Vector3(0,.15,0),Vector3(1.09,.135,2.51),"9d543b")
	put("box",Vector3(0,.34,0),Vector3(.73,.41,1.23),"176497")
	put("box",Vector3(0,.56,0),Vector3(.84,.1,1.3),"dedbcf")
	put("round",Vector3(0,.85,0),Vector3(.04,.64,.04),"fafafa")
	put("box",Vector3(0,.36,0),Vector3(.76,.33,.083),"eee0cd")
	put("box",Vector3(0,1.,-.19),Vector3(.046,.18,.38),"d15b3b")
	put("lamp",Vector3(0,1.19,0),Vector3(.1,.09,.1),"ffffff")
	flush(boat)
	rain=CPUParticles3D.new()
	rain.amount=650
	rain.lifetime=1.3
	rain.position=Vector3(0,10,5)
	rain.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents=Vector3(20,1,7)
	rain.direction=Vector3(-.2,-1,0)
	rain.spread=3
	rain.initial_velocity_min=14
	rain.initial_velocity_max=17
	rain.mesh=BoxMesh.new()
	rain.mesh.size=Vector3(.033,.32,.033)
	rain.mesh.material=StandardMaterial3D.new()
	rain.mesh.material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	rain.mesh.material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	rain.mesh.material.albedo_color=Color(.73,.84,.9,.29)
	rain.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.emitting=false
	add_child(rain)

	animate(0,0)

func quality(low):
	sun.shadow_enabled=not low
	rain.amount=175 if low else 650
	air.quality(low)
	water.material_override.set_shader_parameter("detailed",not low)

func drive(distance):
	for wheel in wheels:
		wheel.rotation.z-=distance/wheel.position.y

func animate(dt,stage,editing=false,rain_level:=0.,flood:=0.):
	phase+=dt
	render_time(phase,stage,editing,phase,rain_level,flood)

func render_time(clock:float,stage:int,editing:bool,solar_time:float,rain_level:=0.,flood:=0.) -> void:
	# Closed course, with orientation and wake following the tangent.
	var turn=clock*.18-.29
	boat.position=Vector3(7.8*sin(turn),-7.15+.032*sin(clock*2.3),-7.9+5.25*cos(turn))
	water.position.y=-7.3+4.4*flood
	water.material_override.set_shader_parameter("rise",4.4*flood)
	boat.position.y+=4.4*flood
	boat.rotation.y=atan2(7.8*cos(turn),-5.25*sin(turn))
	boat.rotation.z=.034*sin(clock*2.1)
	water.material_override.set_shader_parameter("clock",clock)
	water.material_override.set_shader_parameter("boat",Vector2(boat.position.x,boat.position.z))
	# Trail follows the previous positions of the stern, even on bends.
	water.material_override.set_shader_parameter("turn",turn)
	var daylight=smoothstep(-.59,.48,cos(solar_time*TAU/200.))
	var twilight=4*daylight*(1-daylight)
	var cycle=fmod(clock,85)
	var storm=smoothstep(66.,71.,cycle)*(1.-smoothstep(80.,85.,cycle))
	storm=maxf(storm,maxf(rain_level,flood*.8))
	day_level=daylight
	storm_level=storm
	var reflection=air.update_sky(solar_time,daylight,twilight,storm,editing)
	water.material_override.set_shader_parameter("reflection",reflection)
	water.material_override.set_shader_parameter("glow",twilight*(1.-storm))
	rain.emitting=storm>.12
	water.material_override.set_shader_parameter("daylight",daylight)
	water.material_override.set_shader_parameter("storm",storm)
	ridge.albedo_color=Color("4a608f").lerp(Color("ffffff"),daylight).lerp(Color("eda68f"),twilight*.72).lerp(Color("8595a4"),storm*.36)
	sun.light_energy=(.092+daylight*.21)*(1.-storm*.42)
	sun.light_color=Color("9fbaf3").lerp(Color("fff0da"),daylight).lerp(Color("ffb487"),twilight*.72)
	sky.ambient_light_color=Color("a1bce0").lerp(Color("e0edff"),daylight)
	sky.ambient_light_energy=.58-daylight*.054
	sky.background_color=Color("14274b").lerp(Color("84cfff"),daylight).lerp(Color("ffb079"),twilight*.76).lerp(Color("536882"),storm*.44)
	windows.emission_energy_multiplier=1.35*(1.-smoothstep(.15,.7,daylight))
	lamps.emission_energy_multiplier=.08+windows.emission_energy_multiplier
	contact.set_shader_parameter("headlights",1.-smoothstep(.15,.72,daylight))
	for i in town.size(): town[i].visible=i<=stage

func car(type,slot=0,tag:=""):
	var vehicle=Models.vehicle(self,type,slot)
	if tag!="":
		vehicle.set_meta("event",tag)
		if tag=="ambulance":
			put("box",Vector3(-.6,1.22,.74),Vector3(.56,.14,.05),"e93742")
			put("box",Vector3(-.6,1.22,.74),Vector3(.14,.56,.05),"e93742")
			put("box",Vector3(.8,1.82,0),Vector3(.36,.21,1.05),"2698fe")
		else:
			var y:float=[1.54,1.85,2.38,2.38,2.38,2.38][type]
			put("box",Vector3(0,y,0),Vector3(.75,.23,.7),"ffb22b")
			put("lamp",Vector3(0,y+.18,0),Vector3(.4,.14,.4),"ffda71")
		flush(vehicle)
	return vehicle

func splash(x,water_y:float=-7.3):
	var burst=CPUParticles3D.new()
	burst.emitting=false
	burst.one_shot=true
	burst.amount=10 if rain.amount<200 else 26
	burst.lifetime=.82
	burst.explosiveness=.94
	burst.position=Vector3(x,water_y+.1,1.3)
	burst.direction=Vector3.UP
	burst.spread=50
	burst.initial_velocity_min=3.0
	burst.initial_velocity_max=6.6
	burst.gravity=Vector3(0,-14,0)
	burst.mesh=BoxMesh.new()
	burst.mesh.size=Vector3(.1,.19,.1)
	burst.mesh.material=StandardMaterial3D.new()
	burst.mesh.material.albedo_color=Color("cbffff")
	burst.finished.connect(burst.queue_free)
	add_child(burst)
	burst.emitting=true
	return burst

extends Node3D
# A screen-aligned sky behind the mountains keeps a gradient with an orthographic lens.
var horizon=ShaderMaterial.new()
var motes=ShaderMaterial.new()
var dust=MultiMeshInstance3D.new()
var backdrop=MeshInstance3D.new()
const CLOUDS=preload("res://clouds.tres")

func build(camera:Camera3D,region:int):
	horizon.shader=preload("res://horizon.gdshader")
	horizon.set_shader_parameter("cloud_map",CLOUDS)
	backdrop.mesh=QuadMesh.new()
	backdrop.mesh.size=Vector2(68.,38.25)
	backdrop.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	backdrop.material_override=horizon
	add_child(backdrop)
	backdrop.global_transform=camera.global_transform.translated_local(Vector3(0,0,-135))
	motes.shader=preload("res://motes.gdshader")
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=QuadMesh.new()
	batch.instance_count=112
	var random=RandomNumberGenerator.new()
	random.seed=791+region
	for i in batch.instance_count:
		var near_layer=i%4==0
		var z=random.randf_range(3.,8.) if near_layer else random.randf_range(-10.,-2.)
		var y=random.randf_range(-6.,6.)+z*.211
		var size=random.randf_range(.08,.15) * (1.35 if near_layer else 1.)
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),Vector3(0,y,z)))
		batch.set_instance_custom_data(i,Color(random.randf(),random.randf(),0,1))
	batch.custom_aabb=AABB(Vector3(-20,-10,-11),Vector3(40,20,20))
	dust.multimesh=batch
	dust.material_override=motes
	dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)

func quality(low:bool):
	horizon.set_shader_parameter("detailed",not low)
	dust.multimesh.visible_instance_count=32 if low else 112

func update_sky(time:float,day:float,dusk:float,storm:float,editing:bool):
	var angle=time*TAU/200.
	var path=sin(angle)
	var sun_pos=Vector2(.89+.57*path-.38*cos(angle),.31-.155*cos(angle))
	var moon_pos=Vector2(.89-.57*path-.38*cos(angle),.31+.155*cos(angle))
	horizon.set_shader_parameter("solar",sun_pos)
	horizon.set_shader_parameter("lunar",moon_pos)
	horizon.set_shader_parameter("clock",time)
	horizon.set_shader_parameter("daylight",day)
	horizon.set_shader_parameter("dusk",dusk)
	horizon.set_shader_parameter("storm",storm)
	var amount=(.23*day+.16*dusk)*(1.-storm)
	dust.visible=not editing and amount>.025
	motes.set_shader_parameter("clock",time)
	motes.set_shader_parameter("intensity",amount)
	motes.set_shader_parameter("tint",Vector3(1,.9,.61).lerp(Vector3(1,.62,.27),dusk))
	# Sky coordinates are measured in camera heights from the design frame's left edge.
	return (Vector2(sun_pos.x,moon_pos.x)-Vector2.ONE*(8./9.))*19.125

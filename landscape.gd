extends RefCounted

# A distant, faceted backdrop. Heights are measured on the orthographic
# image plane so every layer meets the next without gaps on the horizon.
var surface=SurfaceTool.new()
var rng=RandomNumberGenerator.new()
var depth=0.0

func vertex(p:Vector2,c:Color):
	surface.set_color(c)
	surface.add_vertex(Vector3(p.x,p.y,depth))

func face(a:Vector2,b:Vector2,c:Vector2,tint:Color):
	vertex(a,tint)
	vertex(b,tint)
	vertex(c,tint)

func ridge(heights:Array,base:Color,snow:Color):
	var left=Vector2(-20,heights[0])
	for side in [-1,1]:
		var edge=Vector2(20*side,heights[0] if side<0 else heights.back())
		var summit=Vector2(26*side,edge.y+2.3)
		var base_point=Vector2(20*side,-5)
		face(edge,summit,base_point,base)
		face(base_point,summit,Vector2(33*side,-5),base.darkened(.08))
	for i in range(1,heights.size()):
		var right=Vector2(-20.+40.*i/(heights.size()-1),heights[i])
		var mid=left.lerp(right,.52)+Vector2(0,rng.randf_range(-.37,.28))
		var low=Vector2(mid.x+rng.randf_range(-1.,1.),1.8+rng.randf_range(-.5,.4))
		var foot=Vector2(left.x,-5)
		var end=Vector2(right.x,-5)
		var light=base.lightened(rng.randf_range(.04,.19))
		var shade=base.darkened(rng.randf_range(.02,.13))
		if left.y>right.y:
			var temp=light
			light=shade
			shade=temp
		face(foot,left,low,base)
		face(foot,low,end,base)
		face(low,right,end,base.darkened(.05))
		for pair in [[left,mid,light],[mid,right,shade]]:
			var a=pair[0]
			var b=pair[1]
			var tint=pair[2]
			if snow.a>0 and maxf(a.y,b.y)>5.5:
				var u=a.lerp(low,clampf((a.y-5.3+rng.randf_range(-.23,.44))/(a.y-low.y),0,.68))
				var v=b.lerp(low,clampf((b.y-5.3+rng.randf_range(-.23,.44))/(b.y-low.y),0,.68))
				var ice=snow.lerp(tint,.16 if a.y<b.y else .53)
				face(a,b,u,ice)
				face(b,v,u,ice)
				face(u,v,low,tint)
			else:
				face(a,b,low,tint)
		left=right

func build(parent,camera,level,palette,material):
	rng.seed=177+level
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone=Color(palette[3])
	var snow=Color("f2f2e7") if level!=2 else Color.TRANSPARENT
	if level==5: snow=Color("ec885c")
	ridge([4,5.5,4.7,6.6,5.3,4.6,5.6,6.8,5.2,5.9,4.3,6.4,5.,6.1,4.8,5.8,4.4],stone.lightened(.42),Color.TRANSPARENT)
	depth+=1
	ridge([4.3,5.2,4.1,5.1,4.4,6.65,5.4,4.2,4.9,3.8,5.2,6.25,4.6,5.4,4.2,5.7,4.3],stone,snow)
	depth+=1
	ridge([3.5,4.1,3.2,4.5,3.4,4.1,3.1,2.7,3.7,4.2,3.3,4.6,3.7,4.3,3.2],stone.darkened(.17),Color.TRANSPARENT)
	for layer in 2:
		depth+=1
		var woods=stone.lerp(Color(palette[2]),.27+.24*layer).darkened(.13*layer)
		var prev=Vector2(-18,3.5)
		for j in 145:
			var x=-18.+j*.25
			var y=2.7-.98*layer+.49*sin(x*.59+layer*4.)+.36*cos(x*.93+layer)+absf(x)*.052
			var p=Vector2(x,y)
			face(prev,p,Vector2(x,-5),woods)
			face(prev,Vector2(x,-5),Vector2(prev.x,-5),woods)
			var h=rng.randf_range(.16,.53)
			face(p+Vector2(-.22,-.13),p+Vector2(0,h),p+Vector2(.22,-.13),woods)
			prev=p
	var peaks=MeshInstance3D.new()
	peaks.mesh=surface.commit()
	peaks.material_override=material
	peaks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(peaks)
	peaks.global_transform=camera.global_transform.translated_local(Vector3(0,0,-116))

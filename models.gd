extends RefCounted

# Extruded, convex XY profiles with chamfered front and back edges.
const LENGTH=[2.96,3.45,4.35,5.25,4.94,7.3]
const PROFILES={
	"sedan":[[-.5,-.5],[.5,-.5],[.44,-.06],[.24,.46],[-.27,.5],[-.46,.11]],
	"cab":[[-.5,-.5],[.5,-.5],[.5,-.16],[.36,.41],[.26,.5],[-.5,.5]],
	"van":[[-.5,-.5],[.5,-.5],[.49,-.13],[.33,.4],[.23,.5],[-.45,.5],[-.5,.38]],
	"tipper":[[-.39,-.5],[.39,-.5],[.5,.5],[-.5,.5]],
	"trim":[[-.5,-.32],[-.44,-.5],[.44,-.5],[.5,-.32],[.5,.3],[.44,.5],[-.44,.5],[-.5,.3]]
}

static func triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3):
	var normal=(b-a).cross(c-a).normalized()
	st.set_normal(normal)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)

# Flat normals keep the polygons distinct. A darker base grounds each layer.
static func faceted(mesh,kind):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts=mesh.get_faces()
	for i in range(0,pts.size(),3):
		var n=(pts[i+2]-pts[i]).cross(pts[i+1]-pts[i]).normalized()
		for j in 3:
			var p=pts[i+j]
			var shade=(.68 if kind=="cone" else .8) if p.y<0 else 1.
			st.set_normal(n)
			st.set_color(Color(shade,shade,shade))
			st.add_vertex(p)
	return st.commit()

# Recess the web between two flanges. Colour is multiplied by the current
# load tint, so the highlight stays attached even when the beam breaks.
static func girder():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var path=[[-.5,-.5],[-.5,.5],[-.34,.5],[-.30,.16],[.30,.16],[.34,.5],[.5,.5],[.5,-.5]]
	var tones=[.6,.8,.58,.82,.59,1.,1.,.55]
	for i in path.size():
		var j=(i+1)%path.size()
		var a=Vector3(-.5,path[i][0],path[i][1])
		var b=Vector3(-.5,path[j][0],path[j][1])
		var t=tones[i]
		st.set_color(Color(t,t,t))
		triangle(st,a,a+Vector3.RIGHT,b)
		triangle(st,b,a+Vector3.RIGHT,b+Vector3.RIGHT)
	# A fan from the centre would cross the recesses of this concave outline.
	var outline=PackedVector2Array()
	for yz in path: outline.append(Vector2(yz[0],yz[1]))
	var indices=Geometry2D.triangulate_polygon(outline)
	for side in [-.5,.5]:
		for i in range(0,indices.size(),3):
			var a=outline[indices[i]]
			var b=outline[indices[i+1]]
			var c=outline[indices[i+2]]
			var v0=Vector3(side,a.x,a.y)
			var v1=Vector3(side,b.x,b.y)
			var v2=Vector3(side,c.x,c.y)
			if side>0: triangle(st,v0,v1,v2)
			else: triangle(st,v0,v2,v1)
	return st.commit()

static func shape(kind):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var path=PROFILES[kind]
	var rings=[]
	for pair in [[.87,-.5],[1.,-.38],[1.,.38],[.87,.5]]:
		var ring=[]
		for p in path:
			ring.append(Vector3(p[0]*pair[0],p[1]*pair[0],pair[1]))
		rings.append(ring)
	for i in path.size():
		var j=(i+1)%path.size()
		triangle(st,Vector3(0,0,.5),rings[3][i],rings[3][j])
		triangle(st,Vector3(0,0,-.5),rings[0][j],rings[0][i])
		for k in 3:
			var a=rings[k][i]
			var b=rings[k][j]
			var c=rings[k+1][j]
			var d=rings[k+1][i]
			triangle(st,a,b,c)
			triangle(st,a,c,d)
	return st.commit()

static func vehicle(world,type,slot=0,fleet=null):
	if fleet==null: fleet=world
	var car=Node3D.new()
	var truck=type==4
	var van=type==1
	var paint=["307bb0","e9d8bd","63a6b0","f5b940","ecaa3f","bc5343"][type]
	if type==0: paint=["307bb0","f1b537","bd5842","78ada6"][slot]
	var glass="253e54"
	var length=LENGTH[type]
	var radius=.445 if type>=2 else .335
	world.put("trim",Vector3(0,.43,0),Vector3(length,.32,1.31),"202538")
	if type==2 or type==5:
		var x=length*.5-.79
		world.put("cab",Vector3(x,1.15,0),Vector3(1.56,1.6,1.46),paint)
		world.put("cab",Vector3(x,1.51,0),Vector3(1.36,.62,1.5),glass)
		world.put("trim",Vector3(-.92,1.44,0),Vector3(length-1.83,1.69,1.57),"e8e5d7")
		world.put("box",Vector3(-.92,1.01,.8),Vector3(length-1.94,.18,.04),paint)
		for j in (9 if type==5 else 4):
			world.put("box",Vector3(-length*.5+.28+j*.54,1.66,.794),Vector3(.06,1.04,.04),"c0c5bf")
		world.put("box",Vector3(x+.41,1.41,.84),Vector3(.16,.29,.12),"293744")
	elif type==3:
		world.put("van",Vector3(0,1.24,0),Vector3(length,1.76,1.49),paint)
		for j in 6:
			var x=-2.11+j*.75
			world.put("trim",Vector3(x,1.55,.756),Vector3(.67,.69,.06),glass)
			world.put("box",Vector3(x,1.72,.795),Vector3(.51,.06,.02),"648ca2")
		world.put("box",Vector3(-.11,.98,.76),Vector3(4.91,.1,.036),"f9f1dc")
		world.put("box",Vector3(1.71,1.1,.77),Vector3(.075,1.27,.1),"344455")
	elif truck:
		world.put("cab",Vector3(1.63,1.2,0),Vector3(1.55,1.57,1.46),paint)
		world.put("cab",Vector3(1.65,1.55,0),Vector3(1.29,.68,1.49),glass)
		world.put("box",Vector3(1.72,1.09,.744),Vector3(.32,.065,.044),"674734")
		world.put("box",Vector3(1.85,1.63,.756),Vector3(.53,.07,.026),"688593")
		world.put("box",Vector3(2.26,1.41,.84),Vector3(.16,.29,.12),"293744")
		world.put("box",Vector3(-.91,.73,.75),Vector3(2.95,.115,.15),"71422c")
		world.put("trim",Vector3(1.5,1.99,0),Vector3(1.51,.12,1.57),paint)
		world.put("tipper",Vector3(-.84,1.24,0),Vector3(3.43,1.04,1.62),"c16c26")
		world.put("box",Vector3(-.84,1.76,0),Vector3(3.5,.12,1.7),paint)
		world.put("box",Vector3(.65,1.32,0),Vector3(.115,1.37,1.67),paint)
		for j in 7:
			world.put("rock",Vector3(-2.16+j*.438,1.83,0),Vector3(.72,.49+.23*sin(j*4.),1.12),["615951","988776","766e69"][j%3],Vector3(.1,j,.3))
			world.put("box",Vector3(-2.04+j*.4,1.27,.822),Vector3(.092,.91,.08),paint,Vector3(0,0,-.14))
		for j in 3:
			world.put("box",Vector3(2.42,.84+j*.106,0),Vector3(.05,.055,.86),"273545")
		world.put("round",Vector3(.81,1.12,.69),Vector3(.105,1.93,.105),"525968")
		world.put("box",Vector3(1.34,1.58,.75),Vector3(.065,.65,.045),paint)
	elif van:
		world.put("van",Vector3(0,1.02,0),Vector3(length,1.43,1.36),paint)
		world.put("cab",Vector3(.95,1.26,0),Vector3(.94,.58,1.39),glass)
		world.put("trim",Vector3(-.59,1.23,.69),Vector3(1.58,.65,.05),"bcaf98")
		for x in [-.98,-.21]:
			world.put("trim",Vector3(x,1.23,.73),Vector3(.69,.46,.046),glass)
			world.put("box",Vector3(x,1.36,.764),Vector3(.59,.045,.02),"628293")
		world.put("box",Vector3(-.59,.84,.69),Vector3(1.85,.13,.04),"ed7334")
	else:
		world.put("trim",Vector3(0,.61,0),Vector3(length,.56,1.36),paint)
		world.put("sedan",Vector3(-.12,1.1,0),Vector3(2.17,.76,1.23),paint)
		world.put("sedan",Vector3(-.12,1.12,0),Vector3(1.91,.54,1.25),glass)
		world.put("box",Vector3(-.17,.82,.69),Vector3(2.27,.05,.04),"a9bcc1")
		world.put("box",Vector3(-.77,.71,.695),Vector3(.23,.05,.04),"283545")
		world.put("box",Vector3(.19,1.24,.634),Vector3(.43,.055,.022),"628293")
		world.put("box",Vector3(-.18,1.13,.63),Vector3(.094,.55,.033),paint)
		world.put("box",Vector3(.76,1.01,.72),Vector3(.22,.12,.19),paint)
	for side in [-1,1]:
		world.put("lamp",Vector3(length*.5-.035,.712,.54*side),Vector3(.13,.15,.29),"fff2bd")
		world.put("box",Vector3(-length*.5+.032,.69,.52*side),Vector3(.15,.16,.28),"b01719")
		world.put("box",Vector3(length*.5*side,.44,0),Vector3(.14,.14,1.45),"a6b0bd")
	world.flush(car)
	var shadow=MeshInstance3D.new()
	shadow.mesh=PlaneMesh.new()
	# Use the second half of the same quad for the headlight pool after dark.
	shadow.mesh.size=Vector2(length*2.28,2.1)
	shadow.position.x=length*.57
	shadow.material_override=world.contact
	shadow.position.y=.019
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(shadow)
	fleet.shadows.append(shadow)
	var axles=[-1.86,-.87,1.65] if truck else [-length*.32,length*.32]
	if type==5: axles=[-2.95,-1.98,1.38,2.95]
	for x in axles:
		var wheel=Node3D.new()
		car.add_child(wheel)
		wheel.position=Vector3(x,radius,0)
		fleet.wheels.append(wheel)
		for side in [-1,1]:
			for k in 3:
				var diameter=radius*[2.,1.24,.48][k]
				world.put("round",Vector3(0,0,side*(.66+k*.056)),Vector3(diameter,.23,diameter),["171d2d","bec7ce","495060"][k],Vector3(PI/2,0,0))
		for j in 5:
			var angle=j*TAU/5
			world.put("round",Vector3(cos(angle)*radius*.43,sin(angle)*radius*.43,.845),Vector3(.083,.03,.083),"6c7880",Vector3(PI/2,0,0))
		world.flush(wheel)
	return car

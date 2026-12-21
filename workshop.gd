extends RefCounted

const Truss=preload("res://truss.gd")
const NONE=Vector2.INF
var anchor=NONE
var down=NONE
var cursor=NONE
var selected=-1
var history=[]
var baseline={}
var discount:=0
var total=0
var forecast=[]
var tool=1
var heat=false
var rush:=false

func reset_pointer():
	anchor=NONE
	down=NONE
	selected=-1

func begin(t):
	reset_pointer()
	history.clear()
	baseline.clear()
	heat=false
	tool=1
	for i in t.bars.size():
		if t.bars[i][2]>=0:
			baseline[t.key(i)]=[t.bars[i][2],t.health[i]]

func remember(t):
	if history.size()>=60: history.pop_front()
	history.append(t.snapshot())

func charge(t,i,material,condition):
	return ceili(base_charge(t,i,material,condition)*(1.-.08*discount))

func base_charge(t,i,material,condition):
	if material<0: return 0
	var original=baseline.get(t.key(i))
	if original==null: return Truss.PRICE[material]
	if original[0]!=material:
		return maxi(0,Truss.PRICE[material]-Truss.PRICE[original[0]])
	if original[1]<condition: return ceili((1.-original[1])*Truss.PRICE[material]*.6)
	return 0

func update(t,masses,boost,controller=null):
	total=0
	for i in t.bars.size(): total+=charge(t,i,t.bars[i][2],t.health[i])
	forecast=[]
	if not t.stable: return
	# Forces are piecewise linear between vehicle crossings of road joints.
	forecast.resize(t.bars.size())
	forecast.fill(0.)
	var layout=[Truss.spacing(rush),Truss.route_length(rush)] if controller==null else controller.layout(rush,masses)
	for offset in layout[0]:
		for k in Truss.N+1:
			var lead_x=-15.+k*Truss.STEP-offset
			var values=t.loads(Truss.layout_loads(lead_x,masses,layout[0],layout[1]),boost)
			for i in values.size(): forecast[i]=maxf(forecast[i],values[i])

func set_material(t,i,material):
	t.bars[i][2]=material
	var old=baseline.get(t.key(i))
	t.health[i]=old[1] if old!=null and old[0]==material else 1.

func connect_grid(t,a:Vector2,b:Vector2):
	if a==b or a==NONE or b==NONE: return "Выберите две разные точки"
	if a.y==0 and b.y==0:
		var first=t.points.find(a)
		var last=t.points.find(b)
		if first<0 or last<0: return "Дорога соединяет круглые узлы"
		remember(t)
		for i in range(mini(first,last),maxi(first,last)):
			if t.bars[i][2]<0: set_material(t,i,tool)
		return ""
	if a.distance_to(b)>7: return "Длина балки до 7 м. Добавьте промежуточный узел"
	if a.y*b.y<0: return "Соедините балки через узел дороги"
	var ia=t.points.find(a)
	var ib=t.points.find(b)
	if ia>=0 and ib>=0:
		var found=t.find_bar(ia,ib)
		if found>=0:
			selected=found
			return ""
	if t.points.size()+int(ia<0)+int(ib<0)>Truss.MAX_NODES or t.bars.size()>=Truss.MAX_BARS:
		return "Лимит конструкции — 42 узла и 88 балок"
	for p in t.points:
		if p!=a and p!=b and Geometry2D.get_closest_point_to_segment(p,a,b).distance_to(p)<.01:
			return "Соедините через промежуточный узел"
	for bar in t.bars:
		if bar[2]<0: continue
		var u=t.points[bar[0]]
		var v=t.points[bar[1]]
		for p in [a,b]:
			if p!=u and p!=v and Geometry2D.get_closest_point_to_segment(p,u,v).distance_to(p)<.01:
				return "Сначала разделите балку на две"
	remember(t)
	if ia<0:
		ia=t.points.size()
		t.points.append(a)
	if ib<0:
		ib=t.points.size()
		t.points.append(b)
	t.bars.append([ia,ib,tool])
	t.health.append(1.)
	set_material(t,t.bars.size()-1,tool)
	return ""

func project(camera,p):
	return camera.unproject_position(Vector3(p.x,p.y,1.31))

func grid_point(camera,pos):
	var origin=project(camera,Vector2.ZERO)
	var scale=project(camera,Truss.GRID)-origin
	var cell=((pos-origin)/scale).round()
	if absf(cell.x)>8 or cell.y < -4 or cell.y>3: return NONE
	if cell.y==0: cell.x=roundf(cell.x/2.)*2.
	var p=cell*Truss.GRID
	if project(camera,p).distance_to(pos)>42: return NONE
	return p

func hit(game,pos):
	var best=21.
	var index=-1
	for i in game.t.bars.size():
		if game.t.bars[i][2]<0: continue
		var bar=game.t.bars[i]
		var a=game.point(bar[0])
		var b=game.point(bar[1])
		a.z=game.beams[i].position.z
		b.z=a.z
		var p=game.camera.unproject_position(a)
		var q=game.camera.unproject_position(b)
		var d=Geometry2D.get_closest_point_to_segment(pos,p,q).distance_to(pos)
		if d<best:
			index=i
			best=d
	return index

func pointer(game,pos,pressed):
	var t=game.t
	cursor=pos
	if pressed:
		if selected>=0:
			selected=-1
			down=NONE
			return
		down=pos
		return
	if down==NONE: return
	var from=grid_point(game.camera,down)
	var dest=grid_point(game.camera,pos)
	var tap=down.distance_to(pos)<13
	down=NONE
	if tap and anchor==NONE:
		var idx=hit(game,pos)
		var joint=dest!=NONE and t.points.has(dest) and project(game.camera,dest).distance_to(pos)<20
		if idx>=0 and (not joint or tool==3):
			selected=idx
			if tool==3: game.action("remove")
			if tool==4: game.action("fix")
			return
	if tool>=3: return
	if tap and anchor==NONE:
		anchor=dest
		return
	if tap: from=anchor
	anchor=NONE
	if from==NONE or dest==NONE or from==dest: return
	var error=connect_grid(t,from,dest)
	if error.is_empty():
		game.duration=0
		if selected<0: game.hud.placed([from,dest])
		game.rebuild()
	else: game.say(error)

extends RefCounted

# Linear planar truss. Left pin and right roller eliminate three DOFs.
const N = 8
const STEP = 3.75
const DEPTH = 3.15
const GRID = Vector2(STEP/2., DEPTH/2.)
const MAX_NODES = 42
const MAX_BARS = 88
const LABEL = ["Дерево", "Сталь", "Сплав"]
const PRICE = [20, 45, 80]
const RIGIDITY = [1.0, 2.4, 3.8]
const LIMIT = [12.0, 21.6, 102.0]
var points: Array[Vector2] = []
var bars: Array = []
var response = []
var stable = false
var health=[]

func _init():
	for i in N+1:
		points.append(Vector2(-15+i*STEP,0))
	for i in N:
		points.append(Vector2(-15+(i+0.5)*STEP,-DEPTH))
		bars.append([i,i+1,1])
	for i in N:
		bars.append([i,N+1+i,1])
		bars.append([i+1,N+1+i,1])
		if i: bars.append([N+i,N+1+i,1])
	health.resize(bars.size())
	health.fill(1.)

func blank():
	points.resize(N+1)
	bars.resize(N)
	health.resize(N)
	for i in N:
		bars[i]=[i,i+1,-1]
		health[i]=1.

func snapshot():
	var coords=[]
	for p in points: coords.append([p.x,p.y])
	return {"points":coords,"bars":bars.duplicate(true),"health":health.duplicate()}

func restore(data):
	# Legacy saves used the default 17 joints and only stored the links.
	points.clear()
	bars.clear()
	_init()
	if data.has("points"):
		points.clear()
		for p in data.points: points.append(Vector2(p[0],p[1]))
	bars.clear()
	health.clear()
	for i in data.bars.size():
		var b=data.bars[i]
		bars.append([int(b[0]),int(b[1]),int(b[2])])
		health.append(clampf(data.health[i],0.,1.) if data.has("health") else 1.)

func complete():
	for i in N:
		if bars[i][2]<0: return false
	return true

func remove_bar(i):
	if i<N:
		bars[i][2]=-1
		health[i]=1.
		return
	bars.remove_at(i)
	health.remove_at(i)
	# Drop unreferenced custom joints so they don't leave zero stiffness rows.
	for j in range(points.size()-1,N,-1):
		var used=false
		for b in bars:
			if j==b[0] or j==b[1]:
				used=true
				break
		if used: continue
		points.remove_at(j)
		for b in bars:
			if b[0]>j: b[0]-=1
			if b[1]>j: b[1]-=1

# One lane, two platoons and an isolated vehicle. The gaps are in metres.
const OFFSETS=[10.,0.,-10.,-20.,-38.,-60.,-67.,-74.,-81.,-88.]
const RUSH_OFFSETS=[8.,0.,-8.,-16.,-31.,-47.,-54.,-61.5,-69.,-76.]
const ROUTE:=110.
const RUSH_ROUTE:=90.

static func route_length(rush:bool) -> float:
	return RUSH_ROUTE if rush else ROUTE

static func spacing(rush:bool) -> Array:
	return RUSH_OFFSETS if rush else OFFSETS

static func road_x(lead_x:float, slot:int,rush:=false) -> float:
	return wrapf(lead_x+spacing(rush)[slot],20.-route_length(rush),20.)

static func axle_loads(lead_x:float,masses:Array,rush:=false):
	return layout_loads(lead_x,masses,spacing(rush),route_length(rush))

static func layout_loads(lead_x:float,masses:Array,offsets:Array,length:float):
	var positions: Array[float]=[]
	for offset in offsets: positions.append(wrapf(lead_x+offset,20.-length,20.))
	return position_loads(positions,masses)

static func position_loads(positions:Array,masses:Array):
	var weights=[0.,1.,1.,1.,1.,1.,1.,1.,0.]
	for i in OFFSETS.size():
		var x=positions[i]
		var u=(x+15.)/STEP
		if u<0 or u>=N: continue
		var j=int(u)
		weights[j]+=masses[i]*(1-u+j)
		weights[j+1]+=masses[i]*(u-j)
	return weights

func find_bar(a,b):
	for i in bars.size():
		if ((bars[i][0]==a and bars[i][1]==b) or (bars[i][1]==a and bars[i][0]==b)): return i
	return -1

func key(i):
	var b=bars[i]
	var p=points[b[0]]
	var q=points[b[1]]
	return [p,q] if p<q else [q,p]

func repair_cost(i):
	return ceili((1.-health[i])*PRICE[bars[i][2]]*.6)

func wear(loads_now,dt):
	for i in bars.size():
		var stress=loads_now[i]
		if stress<.50: continue
		health[i]=maxf(.05,health[i]-dt*(.0001+.0012*smoothstep(.55,1.,stress)))

# Factor once per edit, solving all unit vertical loads together.
func prepare():
	stable=false
	response.clear()
	if not complete() or bars.size()<2*points.size()-3: return
	var size=points.size()*2
	var matrix=[]
	for i in size:
		var row=PackedFloat64Array()
		row.resize(size+N+1)
		matrix.append(row)
	for i in N+1: matrix[i*2+1][size+i]=-1.0
	for bar in bars:
		var a:int=bar[0]
		var b:int=bar[1]
		var delta=points[b]-points[a]
		var d=delta.normalized()
		var ids=[2*a,2*a+1,2*b,2*b+1]
		var v=[-d.x,-d.y,d.x,d.y]
		var k=RIGIDITY[bar[2]]/delta.length()
		response.append([ids,v,k])
		for i in 4:
			for j in 4: matrix[ids[i]][ids[j]]+=k*v[i]*v[j]
	for i in [0,1,N*2+1]:
		matrix[i].fill(0)
		matrix[i][i]=1
		for j in size:
			if j!=i: matrix[j][i]=0
	for i in size:
		var pivot:float=matrix[i][i]
		if pivot<0.0000001: return
		for j in range(i,size+N+1): matrix[i][j]/=pivot
		for r in size:
			if r==i: continue
			var factor:float=matrix[r][i]
			if factor==0: continue
			for j in range(i,size+N+1): matrix[r][j]-=matrix[i][j]*factor
	for i in bars.size():
		var item=response[i]
		var forces=PackedFloat64Array()
		for j in N+1:
			var force=0.0
			for h in 4: force+=item[1][h]*matrix[item[0][h]][size+j]*item[2]
			forces.append(force)
		response[i]=forces
	stable=true

func loads(weights,boost):
	var result=[]
	if not stable: return result
	for i in bars.size():
		var f=0.0
		for j in N+1: f+=response[i][j]*weights[j]
		result.append(abs(f)/(LIMIT[bars[i][2]]*boost*(.40+.60*health[i])))
	return result

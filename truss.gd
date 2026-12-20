extends RefCounted

# Linear planar truss. Left pin and right roller eliminate three DOFs.
const N = 8
const STEP = 3.75
const DEPTH = 3.15
const PRICE = [20, 45, 80]
const RIGIDITY = [1.0, 2.4, 3.8]
const LIMIT = [25.0, 48.0, 92.0]
var points: Array[Vector2] = []
var bars: Array = []
var response = []
var stable = false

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

func valid(a:int,b:int):
	if a == b or a<0 or b<0 or a>=points.size() or b>=points.size(): return false
	if max(a,b)<=N or points[a].distance_to(points[b])>7: return false
	return true

func find_bar(a,b):
	for i in bars.size():
		if ((bars[i][0]==a and bars[i][1]==b) or (bars[i][1]==a and bars[i][0]==b)): return i
	return -1

func cost():
	var total = 0
	for i in range(N,bars.size()): total+=PRICE[bars[i][2]]
	return total

# Factor once per edit, solving all unit vertical loads together.
func prepare():
	stable=false
	response.clear()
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
		result.append(abs(f)/(LIMIT[bars[i][2]]*boost))
	return result

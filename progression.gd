extends RefCounted

const LEVELS := [1, 2, 3, 5, 7, 10]
const NAMES := ["Легковушка", "Микроавтобус", "Грузовик", "Автобус", "Самосвал", "Фура"]
const MASS := [2., 4., 7., 10., 14., 22.]
const STEP := 100
var xp := 0
var awarded := {}

static func rank_at(points: int) -> int:
	return 1 + floori(float(points)/STEP)

static func unlocked(points: int) -> int:
	var result := 0
	for i in LEVELS.size():
		if rank_at(points)>=LEVELS[i]: result=i
	return result

# Slot order matches the road layout in Truss.OFFSETS.
static func kinds(tier: int) -> Array:
	return [0,tier,maxi(0,tier-1),maxi(0,tier-2),tier,0,0,tier if tier>=2 else 0,0,0]

static func masses(tier: int) -> Array:
	var result := []
	for kind in kinds(tier): result.append(MASS[kind])
	return result

static func key(region: int, pair: Array) -> String:
	var p: Vector2i=Vector2i((pair[0]*1000.).round())
	var q: Vector2i=Vector2i((pair[1]*1000.).round())
	return "%d/%d,%d/%d,%d" % [region,p.x,p.y,q.x,q.y]

func snapshot() -> Dictionary:
	return {"xp":xp,"awarded":awarded.duplicate()}

func restore(data: Dictionary) -> void:
	xp=maxi(0,int(data.get("xp",0)))
	awarded=data.get("awarded",{}).duplicate()

func seed_bridge(region: int, t) -> void:
	for i in range(t.N,t.bars.size()):
		var id:=key(region,t.key(i))
		awarded[id]=maxi(int(awarded.get(id,-1)),t.bars[i][2])

func commit(region: int,t,baseline: Dictionary) -> Array:
	var rewards: Array=[]
	for i in range(t.N,t.bars.size()):
		var pair: Array=t.key(i)
		var id:=key(region,pair)
		var material: int=t.bars[i][2]
		var previous: int=int(awarded.get(id,-1))
		var original=baseline.get(pair)
		if original!=null: previous=maxi(previous,original[0])
		awarded[id]=maxi(previous,material)
		var amount:=0
		if original==null and previous<0: amount=5
		elif original!=null and material>previous: amount=10
		if amount>0:
			xp+=amount
			rewards.append({"index":i,"amount":amount})
	return rewards

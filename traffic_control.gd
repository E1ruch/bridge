extends RefCounted

const Truss=preload("res://truss.gd")
const Models=preload("res://models.gd")
enum Light { GREEN, YELLOW, RED }
const INTERVAL:=16.
const HEAVY_INTERVAL:=37.5
const GRACE:=12.
var light:=Light.GREEN
var isolate:=false
var release_one:=false
var reputation:=100.
var x:Array[float]=[]
var waits:Array[float]=[]
var moved:Array[float]=[]
var queue:Array[int]=[]

func reset(phase:float,rush:bool) -> void:
	x.clear()
	waits.clear()
	moved.clear()
	queue.clear()
	release_one=false
	for i in Truss.OFFSETS.size():
		x.append(Truss.road_x(phase,i,rush))
		waits.append(0.)
		moved.append(0.)

func snapshot() -> Dictionary:
	return {"light":light,"isolate":isolate,"one":release_one,"reputation":reputation,
		"x":x.duplicate(),"waits":waits.duplicate()}

func restore(data:Dictionary) -> void:
	light=clampi(int(data.get("light",0)),Light.GREEN,Light.RED) as Light
	isolate=data.get("isolate",false)
	reputation=clampf(data.get("reputation",100.),0.,100.)
	if data.get("x",[]).size()!=x.size() or data.get("waits",[]).size()!=x.size(): return
	release_one=light==Light.RED and data.get("one",false)
	queue.clear()
	for i in x.size():
		x[i]=data.x[i]
		waits[i]=data.waits[i]
	var first:=x.find(x.max())
	for j in x.size():
		var i:=(first+j)%x.size()
		if waits[i]>0.: queue.append(i)

func set_light(value:Light) -> void:
	light=value
	release_one=false

func longest() -> float:
	return waits.max() if not queue.is_empty() else 0.

func fare_factor() -> float:
	return 1.-maxf(0.,80.-reputation)/320.

func advance(distance:float,dt:float,rush:bool,kinds:Array) -> void:
	var first:=x.find(x.max())
	var offsets:=Truss.spacing(rush)
	var length:=Truss.route_length(rush)
	queue.clear()
	# Front to back. Only the approach is gated, so the deck always drains.
	var ahead:=INF
	for j in x.size():
		var i:=(first+j)%x.size()
		var old:=x[i]
		var dest:=old+distance
		if old< -15.:
			var prev:=posmod(i-1,x.size())
			var stop:float=-15.15-Models.LENGTH[kinds[i]]*.5
			var gap:=fposmod(offsets[prev]-offsets[i],length)
			if light==Light.YELLOW: gap=maxf(gap,INTERVAL)
			if isolate and (kinds[i]>=2 or kinds[prev]>=2): gap=HEAVY_INTERVAL
			var limit:=maxf(stop,ahead-gap)
			if light==Light.RED and not release_one: limit=stop
			# Queued vehicles close up before the stop line, then recover the
			# route's headway before entering. Never reverse when a light changes.
			limit=minf(limit,ahead-minf(7.7,gap))
			dest=clampf(dest,old,maxf(old,limit))
			if dest>=-15. and release_one: release_one=false
		moved[i]=dest-old
		if dest< -15. and (waits[i]>0. or moved[i]<distance-.00001):
			waits[i]+=dt
			queue.append(i)
		else:
			waits[i]=0.
		x[i]=dest
		ahead=dest
	if x[first]>=20.:
		var tail:=posmod(first-1,x.size())
		x[first]=minf(x[first]-length,x[tail]-minf(7.7,fposmod(offsets[tail]-offsets[first],length)))
	if longest()>GRACE and light==Light.RED:
		reputation=maxf(0.,reputation-dt*minf(2.,queue.size()*.35))

func projected(seconds:float,speed:float,rush:bool,kinds:Array) -> Array:
	var copy=get_script().new()
	copy.reset(-15.,rush)
	copy.restore(snapshot())
	while seconds>0.:
		var step:=minf(.1,seconds)
		copy.advance(step*speed,step,rush,kinds)
		seconds-=step
	return copy.x

# Steady headways for the engineering forecast. Red can release cars manually,
# so keep showing the load the player will face when traffic resumes.
func layout(rush:bool,loads:Array) -> Array:
	var spacing:=Truss.spacing(rush)
	var length:=Truss.route_length(rush)
	var offsets:=[0.]
	var total:=0.
	for i in spacing.size():
		var next:=(i+1)%spacing.size()
		var gap:=fposmod(spacing[i]-spacing[next],length)
		if light==Light.YELLOW: gap=maxf(gap,INTERVAL)
		if isolate and (loads[i]>=7. or loads[next]>=7.): gap=HEAVY_INTERVAL
		total+=gap
		if next!=0: offsets.append(-total)
	return [offsets,total]

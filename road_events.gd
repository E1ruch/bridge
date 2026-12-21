extends RefCounted

const Truss=preload("res://truss.gd")
const Progress=preload("res://progression.gd")
const WARNING:=12.
const DURATION:=16.
const TITLES:={"cargo":"Ценный груз","convoy":"Колонна грузовиков","ambulance":"Скорая помощь",
	"peak":"Час пик","rain":"Ливень","flood":"Паводок","incident":"Авария на мосту"}
const PROTECTION:={"rain":12,"flood":20,"incident":10}
const DELIVERY:=["cargo","convoy","ambulance"]

var kind:=""
var remaining:=30.
var active:=false
var accepted:=false
var last:=""
var slots:Array[int]=[]
var vehicle:=0
var bonus:=0
var peak:=0
var peak_crossings:=0
const PEAK_GOAL:=4
var forecast_in:=0.
var rng:=RandomNumberGenerator.new()

func snapshot(phase:float) -> Dictionary:
	return {"kind":kind,"remaining":remaining,"active":active,"accepted":accepted,
		"peak_crossings":peak_crossings,"last":last,"slots":slots.duplicate(),"vehicle":vehicle,"bonus":bonus,"phase":phase}

func restore(data:Dictionary) -> void:
	last=data.get("last","")
	peak_crossings=int(data.get("peak_crossings",0))
	remaining=clampf(data.get("remaining",30.),0.,60.)
	kind=data.get("kind","")
	if not TITLES.has(kind):
		kind=""
		return
	active=data.get("active",false)
	accepted=data.get("accepted",false)
	vehicle=clampi(int(data.get("vehicle",0)),0,Progress.MASS.size()-1)
	bonus=maxi(0,int(data.get("bonus",0)))
	for slot in data.get("slots",[]):
		if int(slot)>=0 and int(slot)<Truss.OFFSETS.size(): slots.append(int(slot))

func available(g) -> Array:
	var choices:=["cargo","peak","rain"]
	if g.flow_tier>=1: choices.append("ambulance")
	if g.flow_tier>=2: choices.append("convoy")
	if g.level>0:
		choices.append("incident")
		if not submerged(g.t).is_empty(): choices.append("flood")
	choices.erase(last)
	return choices

func warn(g,id:String) -> void:
	g.sound.cue("alert")
	kind=id
	peak_crossings=0
	remaining=WARNING
	active=false
	accepted=false
	slots.clear()
	vehicle=g.flow_tier
	bonus=0
	match kind:
		"cargo": bonus=2*g.rate()
		"convoy":
			vehicle=2
			bonus=4*g.rate()
		"ambulance":
			vehicle=1
			bonus=3*g.rate()
		"peak": bonus=2*g.rate()
	refresh_peak(g)

func reset() -> void:
	peak=0
	last=kind
	kind=""
	active=false
	accepted=false
	slots.clear()
	remaining=rng.randf_range(30.,60.)
	bonus=0

func respond(g,yes:bool) -> void:
	if kind=="" or active or accepted: return
	if not yes:
		if not PROTECTION.has(kind):
			reset()
			g.save()
	else:
		var price:int=PROTECTION.get(kind,0)
		if g.money<price:
			g.say("Не хватает %d монет"%(price-g.money))
			return
		g.money-=price
		accepted=true
		if not g.save():
			accepted=false
			g.money+=price
			g.remember()
			g.say("Не удалось сохранить решение. Повторите попытку")

func in_transit() -> bool:
	return active and kind in DELIVERY

func special(i:int) -> String:
	return kind if in_transit() and i in slots else ""

func special_mass(region:int) -> float:
	return Progress.MASS[vehicle]*(1.24 if region==5 else 1.)*(1.25 if kind=="cargo" else 1.)

func dispatch_slots(positions:Array) -> Array[int]:
	# Replace vehicles only on the approach, fully outside the camera.
	var best:=INF
	var first:=0
	var count:=3 if kind=="convoy" else 1
	for i in Truss.OFFSETS.size():
		var x:=float(positions[i])
		if x> -21.: continue
		var cost:=-x
		var previous:=x
		for j in range(1,count):
			var behind:=float(positions[(i+j)%Truss.OFFSETS.size()])
			if behind>=previous: cost=INF
			if previous-behind>10.1: cost+=40.
			previous=behind
		if cost<best:
			best=cost
			first=i
	var result:Array[int]=[]
	for j in count: result.append((first+j)%Truss.OFFSETS.size())
	return result

func forecast(g,loads:Array,rush:bool) -> Array:
	if kind in DELIVERY:
		var pending:=slots if active else dispatch_slots(g.signals.projected(remaining,g.speed(),rush,g.fleet))
		for i in pending: loads[i]=maxf(loads[i],special_mass(g.level))
	return loads

func refresh_peak(g) -> void:
	peak=0
	if not kind in DELIVERY or active or not g.t.stable: return
	var survey=preload("res://workshop.gd").new()
	survey.rush=g.rush
	survey.update(g.t,forecast(g,g.fleet_load(g.flow_tier),g.rush),1.,g.signals)
	peak=ceili(survey.forecast.max()*100.)
	forecast_in=1.

func intensity(id:String) -> float:
	if kind!=id or not active: return 0.
	return smoothstep(0.,2.,minf(remaining,DURATION-remaining))

func submerged(t) -> Array[int]:
	var result:Array[int]=[]
	for i in range(t.N,t.bars.size()):
		var b=t.bars[i]
		if minf(t.points[b[0]].y,t.points[b[1]].y)<=-3.: result.append(i)
	return result

func tick(g,dt:float) -> void:
	if in_transit(): return
	remaining-=dt
	if active and kind=="flood" and not accepted:
		for i in submerged(g.t):
			g.t.health[i]=maxf(.05,g.t.health[i]-dt*.004*intensity("flood"))
	if remaining>0.:
		if kind in DELIVERY:
			forecast_in-=dt
			if forecast_in<=0.: refresh_peak(g)
		return
	if kind=="":
		var choices:=available(g)
		warn(g,choices[rng.randi_range(0,choices.size()-1)])
	elif active:
		finish(g)
		return
	elif not accepted and not PROTECTION.has(kind):
		reset()
	elif kind=="incident":
		if accepted:
			g.say("Аварийная бригада устранила повреждение")
		else:
			var idx:int=g.t.health.find(g.t.health.min())
			g.t.health[idx]=maxf(.05,g.t.health[idx]-.12)
			g.say("Повреждение секции • ремонт доступен в стройке",4.)
		reset()
	else:
		active=true
		remaining=DURATION
		if kind in DELIVERY:
			slots=dispatch_slots(g.signals.x)
			g.update_flow()
	g.save()

func crossed(g,slot:int) -> void:
	if active and kind=="peak": peak_crossings+=1
	if not in_transit() or slot not in slots: return
	slots.erase(slot)
	if slots.is_empty(): finish(g)

func finish(g) -> void:
	var missed:=kind=="peak" and peak_crossings<PEAK_GOAL
	if kind in DELIVERY and accepted and slots.is_empty(): g.contracts.deliveries+=1
	var payout:=bonus
	var title:String=TITLES[kind]
	reset()
	if missed: g.say("Час пик • недостаточно проездов для бонуса")
	elif payout>0:
		g.money+=payout
		g.say("%s  •  +%d монет"%[title,payout],3.)
	else: g.say(title+" • угроза миновала")
	g.save()

func detail() -> String:
	match kind:
		"rain": return "Износ ×3"
		"flood": return "Износ нижних балок"
		"incident": return "−12% состояния секции"
		"peak": return "Поток ×2  ·  %d/%d авто"%[mini(PEAK_GOAL,peak_crossings),PEAK_GOAL] if active else "4 авто за 16 с  ·  ×2"
		"convoy": return "3 грузовика"
		"ambulance": return "Доставьте бригаду"
		_: return "Вес +25%  ·  ×3"

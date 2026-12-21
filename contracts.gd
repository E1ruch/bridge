extends RefCounted

const Truss=preload("res://truss.gd")
# Limits and payouts are fixed for the duration of a regional contract.
const JOBS:={
	"safe":{"name":"Без аварий","goal":12,"pay":70,"lines":["Проведите 12 машин","без обрушения моста."]},
	"manual":{"name":"Диспетчер","goal":4,"pay":65,"lines":["Впустите 4 машины кнопкой","«Пропустить 1»."]},
	"rating":{"name":"Доброе имя","goal":10,"pay":80,"lines":["10 проездов подряд","с репутацией от 95%."]},
	"rush":{"name":"Плотный поток","goal":10,"pay":95,"lines":["Проведите 10 машин","в режиме плотного потока."]},
	"budget":{"name":"Точная смета","goal":8,"pay":85,"lines":[]},
	"rain":{"name":"В любую погоду","goal":4,"pay":100,"lines":["Проведите 4 машины","во время дождя."]},
	"freight":{"name":"Тяжёлый рейс","goal":3,"pay":115,"lines":["Проведите 3 машины","класса грузовика или выше."]},
	"endurance":{"name":"На совесть","goal":20,"pay":125,"lines":["20 проездов без ремонта,","перестройки и обрушений."]}
}
const TASKS:={
	"traffic":{"name":"Проезды","goal":25,"pay":60},
	"dispatch":{"name":"Спецрейсы","goal":2,"pay":90},
	"jobs":{"name":"Контракты","goal":3,"pay":120}
}
var region:=0
var offers:Array[String]=[]
var active:=""
var progress:=0
var finished:=0
var deliveries:=0
var claimed:Array[String]=[]
var confirming:=false
var message:=""
var save_failed:=false

func snapshot() -> Dictionary:
	return {"offers":offers.duplicate(),"active":active,"progress":progress,
		"finished":finished,"deliveries":deliveries,"claimed":claimed.duplicate()}

func restore(data:Dictionary,level:int,tier:int) -> void:
	region=level
	finished=maxi(0,int(data.get("finished",0)))
	deliveries=maxi(0,int(data.get("deliveries",0)))
	offers.clear()
	for id in data.get("offers",[]):
		if JOBS.has(id) and id not in offers: offers.append(id)
	if offers.size()!=3: refresh(tier)
	active=data.get("active","")
	if active not in offers: active=""
	progress=0 if active=="" else clampi(int(data.get("progress",0)),0,JOBS[active].goal)
	claimed.clear()
	for id in data.get("claimed",[]):
		if TASKS.has(id) and id not in claimed: claimed.append(id)

func refresh(tier:int) -> void:
	var pool:=JOBS.keys()
	if tier<2: pool.erase("freight")
	var previous:=offers.duplicate()
	offers.clear()
	for i in pool.size():
		var id:String=pool[(region+finished*3+i)%pool.size()]
		if id not in previous: offers.append(id)
		if offers.size()==3: break

func budget() -> int:
	return 1500+region*125

func cost(t) -> int:
	var total:=0
	for bar in t.bars:
		if bar[2]>=0: total+=Truss.PRICE[bar[2]]
	return total

func reward(id:String) -> int:
	var info:Dictionary=JOBS[id] if JOBS.has(id) else TASKS[id]
	return roundi(info.pay*(1.+region*.15))

func ready() -> bool:
	return active!="" and progress>=JOBS[active].goal

func task_progress(id:String,traffic:int) -> int:
	match id:
		"traffic": return traffic
		"dispatch": return deliveries
		_: return finished

func available(id:String,traffic:int) -> bool:
	return id not in claimed and task_progress(id,traffic)>=TASKS[id].goal

func has_reward(traffic:int) -> bool:
	if ready(): return true
	for id in TASKS:
		if available(id,traffic): return true
	return false

func interrupt(reason:String) -> void:
	if ready(): return
	if (active=="endurance" and reason in ["build","collapse"]) or (active=="safe" and reason=="collapse") or (active=="rating" and reason=="rating"):
		progress=0

func advance(g) -> void:
	progress+=1
	if ready():
		g.sound.cue("alert")
		g.say("Контракт выполнен! Заберите награду  +%d"%reward(active),3.)

func crossed(g,kind:int) -> void:
	if ready() or active=="": return
	match active:
		"manual": return
		"freight":
			if kind<2: return
		"rating":
			if g.signals.reputation<95.: return
		"rush":
			if not g.rush: return
		"budget":
			if cost(g.t)>budget(): return
		"rain":
			if not g.valley.rain.emitting: return
	advance(g)

# A claim and its credit must be committed to the same save slot.
func choose(g,id:String) -> void:
	message=""
	save_failed=false
	if id=="cancel_job":
		confirming=not confirming
		return
	var before:=snapshot()
	var payout:=0
	if id=="drop_job" and confirming and active!="" and not ready():
		active=""
		progress=0
		confirming=false
		message="Контракт отменён. Можно выбрать другой."
	elif id=="claim_job" and ready():
		payout=reward(active)
		finished+=1
		active=""
		progress=0
		refresh(g.flow_tier)
	elif id.begins_with("task_"):
		var key:=id.trim_prefix("task_")
		if not TASKS.has(key) or not available(key,g.traffic): return
		payout=reward(key)
		claimed.append(key)
	elif id.begins_with("take_") and active=="":
		var job:=id.trim_prefix("take_")
		if job not in offers: return
		active=job
	else: return
	g.money+=payout
	if not g.save():
		g.money-=payout
		restore(before,region,g.flow_tier)
		g.remember()
		save_failed=true
		message="Не удалось сохранить. Повторите попытку."
		return
	if payout>0:
		g.sound.cue("buy")
		message="Получено  +%d монет"%payout
	elif active!="":
		g.mode="run"
		g.say("Контракт принят  ·  "+JOBS[active].name)

extends RefCounted

const INK:=Color("102438")
const CARD:=Color("243e56")
const MUTED:=Color("a7bfce")
const CORAL:=Color("ffac8b")
const DETAILS:={"traffic":"Машины на правом берегу","dispatch":"Груз, колонна или скорая","jobs":"Выплаты за контракты"}

func emblem(h,p:Vector2,c:Color) -> void:
	h.draw_rect(Rect2(p-Vector2(11,13),Vector2(22,27)),c,false,2.4,true)
	h.draw_rect(Rect2(p-Vector2(6,16),Vector2(12,6)),c)
	h.draw_polyline([p+Vector2(-6,1),p+Vector2(-2,5),p+Vector2(6,-4)],c,3,true)

func tracker(h,b) -> void:
	var traffic:int=h.game.traffic
	var ready:bool=b.has_reward(traffic)
	var rect:=Rect2(478,112,324,58)
	h.hits.contracts=rect
	h.button_face(rect,h.GOLD if ready else h.NAVY,19)
	var ink:Color=h.NAVY if ready else h.GOLD
	emblem(h,Vector2(507,140),ink)
	var text:="Контракты  ·  3"
	if b.active!="":
		text="%s   %d/%d"%[b.JOBS[b.active].name,b.progress,b.JOBS[b.active].goal]
	if b.ready(): text="Забрать  +%d"%b.reward(b.active)
	elif ready and b.active=="": text="Забрать награду"
	h.label(530,146,238,text,18,ink if ready else Color.WHITE)
	var arrow:=Vector2(780,140)
	h.draw_polyline([arrow+Vector2(-4,-7),arrow+Vector2(3,0),arrow+Vector2(-4,7)],ink,3,true)
	if b.active!="" and not b.ready():
		progress(h,Vector2(540,153),214,b.progress,b.JOBS[b.active].goal,h.NAVY if ready else h.GREEN)

func progress(h,p:Vector2,width:float,value:int,goal:int,c:Color) -> void:
	h.draw_style_box(h.bar_style(Color("405b70")),Rect2(p,Vector2(width,6)))
	if value>0: h.draw_style_box(h.bar_style(c),Rect2(p,Vector2(width*minf(1.,float(value)/goal),6)))

func icon(h,id:String,p:Vector2,c:Color) -> void:
	h.draw_circle(p,30,INK,true,-1,true)
	match id:
		"safe","endurance":
			h.draw_polyline([p+Vector2(0,-18),p+Vector2(15,-12),p+Vector2(12,7),p+Vector2(0,18),p+Vector2(-12,7),p+Vector2(-15,-12),p+Vector2(0,-18)],c,3,true)
			h.draw_polyline([p+Vector2(-7,-1),p+Vector2(-2,5),p+Vector2(7,-6)],c,3,true)
		"manual":
			for i in 3: h.draw_circle(p+Vector2(0,13*(i-1)),5.4,[CORAL,h.GOLD,h.GREEN][i])
		"rating":
			var star:=PackedVector2Array()
			for i in 10: star.append(p+Vector2.from_angle(i*PI/5.-PI*.5)*(20 if i%2==0 else 10))
			h.draw_colored_polygon(star,c)
		"freight": h.xp.vehicle_icon(h,p,2,false,.64)
		"rush": h.symbol("heat",p,c)
		"budget": h.coin(p)
		"rain":
			for i in 3:
				h.draw_circle(p+Vector2((i-1)*10,-4-5*(i%2)),8,c)
				h.draw_line(p+Vector2((i-1)*10,7),p+Vector2((i-1)*10-4,15),c,3,true)

func draw(h,b) -> void:
	h.draw_rect(h.screen,Color(.02,.05,.11,.62))
	h.panel(Rect2(74,34,1132,652),h.NAVY,30)
	emblem(h,Vector2(127,87),h.GOLD)
	h.label(145,98,215,"Контракты",32)
	h.label(360,96,544,h.game.NAMES[b.region]+"   ·   Выполнено %d"%b.finished,20,h.LIGHT)
	h.coin(Vector2(949,84))
	h.label(971,93,113,h.shop.amount(h.game.money),22,h.GOLD)
	h.btn("close",1108,56,66,"",false,58)
	h.symbol("cancel",Vector2(1141,83),Color.WHITE)
	var hint:String=b.message
	if hint=="":
		if b.ready(): hint="Заберите награду, чтобы получить три новых предложения."
		elif b.active=="": hint="Выберите один контракт. Движение приостановлено."
		else: hint="При отказе прогресс контракта сбросится. Задания региона сохранятся."
	h.label(115,142,1050,hint,18,CORAL if b.save_failed else (h.GREEN if b.message!="" else h.LIGHT))
	for i in b.offers.size(): card(h,b,b.offers[i],106+i*362)
	h.label(115,502,1050,"Задания региона  ·  выполняются автоматически",21,h.LIGHT)
	var x:=106
	for id in b.TASKS:
		var task:Dictionary=b.TASKS[id]
		var count:int=mini(b.task_progress(id,h.game.traffic),task.goal)
		var taken:bool=id in b.claimed
		h.panel(Rect2(x,524,344,130),INK,18)
		h.label(x,555,344,"%s   %d/%d"%[task.name,count,task.goal],20,h.GREEN if taken else Color.WHITE)
		if b.available(id,h.game.traffic):
			h.btn("task_"+id,x+18,577,308,"Забрать  +%d"%b.reward(id),true,60,19)
		else:
			progress(h,Vector2(x+34,569),276,count,task.goal,h.GREEN)
			h.label(x,601,344,DETAILS[id],16,MUTED)
			h.label(x,634,344,"Награда получена" if taken else "+%d монет"%b.reward(id),18,MUTED if taken else h.GOLD)
		x+=362

func card(h,b,id:String,x:int) -> void:
	var job:Dictionary=b.JOBS[id]
	var selected:bool=b.active==id
	var accent:Color=h.GREEN if selected else h.GOLD
	if selected: h.panel(Rect2(x-3,161,350,302),accent,23)
	h.panel(Rect2(x,164,344,296),CARD,20)
	icon(h,id,Vector2(x+53,213),accent)
	h.label(x+85,220,245,job.name,23)
	var lines:Array=job.lines
	if id=="budget": lines=["8 проездов. Материалы","до %d монет (сейчас %d)." % [b.budget(),b.cost(h.game.t)]]
	for i in 2: h.label(x,275+i*27,344,lines[i],18,h.LIGHT)
	if selected:
		h.label(x,338,344,"%d / %d    ·    +%d монет"%[b.progress,job.goal,b.reward(id)],19,h.GREEN)
		progress(h,Vector2(x+32,353),280,b.progress,job.goal,h.GREEN)
		if b.ready(): h.btn("claim_job",x+20,379,304,"Забрать  +%d"%b.reward(id),true,62,20)
		elif b.confirming:
			h.btn("cancel_job",x+14,379,148,"Оставить",true,62,17)
			h.btn("drop_job",x+170,379,160,"Отказаться",false,62,17)
		else: h.btn("cancel_job",x+20,379,304,"Отменить контракт",false,62,18)
	else:
		h.coin(Vector2(x+125,342))
		h.label(x+147,350,99,"+%d"%b.reward(id),23,h.GOLD)
		if b.active=="": h.btn("take_"+id,x+20,379,304,"Принять",true,62,20)
		else: h.label(x,418,344,"Скоро обновится" if b.ready() else "Другой контракт в работе",17,MUTED)

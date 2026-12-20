extends RefCounted

const Progress=preload("res://progression.gd")
const DURATION:=1.2
const MINT:=Color("8cf0bc")
const GOLD:=Color("ffcc60")
const INK:=Color("102434")
var elapsed:=DURATION
var initial:=0
var final:=0
var links:Array=[]
var labels:Array=[]

func clear_effect() -> void:
	elapsed=DURATION
	links.clear()
	labels.clear()

func advance(dt:float) -> void:
	if elapsed>=DURATION: return
	elapsed+=dt
	if elapsed>=DURATION: clear_effect()

func play(g,events:Array,old_xp:int) -> void:
	clear_effect()
	if events.is_empty(): return
	initial=old_xp
	final=g.progress.xp
	elapsed=0.
	var segments: Array=[]
	for i in g.t.bars.size():
		var b=g.t.bars[i]
		var depth:float=g.beams[i].position.z
		var p:Vector2=g.t.points[b[0]]
		var q:Vector2=g.t.points[b[1]]
		segments.append([g.camera.unproject_position(Vector3(p.x,p.y,depth)),g.camera.unproject_position(Vector3(q.x,q.y,depth))])
	var combine:=events.size()>3
	for event in events:
		var pair:Array=segments[event.index]
		links.append(pair)
		if combine: continue
		var pos:=place([pair],segments)
		for other in labels:
			if absf(other.at.x-pos.x)<238 and absf(other.at.y-pos.y)<65: combine=true
		labels.append({"at":pos,"amount":event.amount})
	if combine: labels=[{"at":place(links,segments),"amount":final-initial}]

func place(group:Array,segments:Array) -> Vector2:
	# Leave room for the bottom message, the rising text and its sparkles.
	var bounds:=Rect2(group[0][0],Vector2.ZERO)
	for pair in group:
		for p in pair: bounds=bounds.expand(p)
	var x:=clampf(bounds.get_center().x,123.,1157.)
	var low:=bounds.end.y+40.
	var high:=bounds.position.y-40.
	for pair in segments:
		if maxf(pair[0].x,pair[1].x)<x-121 or minf(pair[0].x,pair[1].x)>x+121: continue
		low=maxf(low,maxf(pair[0].y,pair[1].y)+40.)
		high=minf(high,minf(pair[0].y,pair[1].y)-40.)
	if low<=508: return Vector2(x,low)
	if high>=194: return Vector2(x,high)
	# Tall trusses can fill both sides. Search the clear gaps nearest this joint.
	for radius in 13:
		for direction in [-1,1]:
			var test_x:=clampf(x+direction*radius*80.,123.,1157.)
			for y in [505.,465.,425.,305.,265.,225.,195.]:
				var area:=Rect2(test_x-116,y-40,232,68)
				var free:=true
				for pair in segments:
					if area.intersects(Rect2(pair[0],Vector2.ZERO).expand(pair[1]).grow(7.)):
						free=false
						break
				if free: return Vector2(test_x,y)
	return Vector2(x,505.)

func shown(points:int) -> Vector2i:
	if elapsed>=.65: return Vector2i(Progress.rank_at(points),points%100)
	# Each level crossing gets a short hold at 100 before the counter rolls.
	var rank:=Progress.rank_at(initial)
	var delta:=final-initial
	var crossings:=Progress.rank_at(final)-rank
	var hold:=minf(.065,.24/maxi(1,crossings))
	var fill_time:=.5-hold*crossings
	var clock:=maxf(0.,elapsed-.15)
	var current:=initial%Progress.STEP
	for i in crossings+1:
		var target:=Progress.STEP if i<crossings else final%Progress.STEP
		var duration:=fill_time*(target-current)/maxi(1,delta)
		if clock<duration:
			return Vector2i(rank,floori(lerpf(current,target,smoothstep(0.,duration,clock))))
		clock-=duration
		if clock<hold or i==crossings: return Vector2i(rank,target)
		clock-=hold
		current=0
		rank+=1
	return Vector2i(Progress.rank_at(final),final%Progress.STEP)

func draw_header(h) -> void:
	var g=h.game
	var state:=shown(g.progress.xp)
	var tier:=Progress.unlocked((state.x-1)*100)
	var next:=tier+1
	var more:=next<Progress.LEVELS.size()
	h.panel(Rect2(410,22,460,80),h.NAVY,22)
	h.label(425,50,218,g.NAMES[g.level],20)
	h.draw_line(Vector2(650,34),Vector2(650,53),Color("486071"),1.5)
	var admitted:bool=g.admitted>=g.target()
	var goal_color:=MINT if admitted else GOLD
	var badge:=Vector2(675,43)
	h.draw_circle(badge,10,goal_color,false,2,true)
	if admitted:
		h.draw_polyline([badge+Vector2(-5,0),badge+Vector2(-1,4),badge+Vector2(5,-4)],goal_color,2.5,true)
	else:
		h.draw_circle(badge,4,goal_color,true,-1,true)
	h.label(692,49,157,Progress.NAMES[g.target()],18,goal_color)
	h.label(421,85,87,"Ур. %d"%state.x,19,GOLD)
	var track:=Rect2(514,64,261 if more else 334,26)
	h.draw_style_box(h.bar_style(INK),track)
	var fill:=track
	fill.size.x*=state.y*.01
	if fill.size.x>1: h.draw_style_box(h.bar_style(Color("36ab88")),fill)
	var text:="%d / 100"%state.y
	h.label(track.position.x,85,track.size.x,text,17,INK)
	h.label(track.position.x,83,track.size.x,text,17)
	if more:
		vehicle_icon(h,Vector2(818,73),next,true,.74)
	if elapsed<DURATION: return
	if g.trial>=0:
		h.panel(Rect2(947,94,310,64))
		h.label(947,134,310,"Заезд • "+Progress.NAMES[g.trial],19,GOLD)
	elif g.offer_available():
		var kind:int=g.next_vehicle()
		h.panel(Rect2(947,94,310,113))
		vehicle_icon(h,Vector2(1002,124),kind,false)
		h.label(1044,133,203,Progress.NAMES[kind],18,GOLD)
		if g.approved:
			h.btn("test_vehicle",959,149,286,"Испытать",true,48,20)
		else:
			h.label(947,180,310,"После проверки моста",17,h.LIGHT)

func vehicle_icon(h,pos:Vector2,kind:int,locked:bool,scale:float=1.) -> void:
	h.draw_set_transform(pos,0.,Vector2.ONE*scale)
	var paint:Color=[Color("509cec"),Color("ffefcc"),Color("76c9ca"),Color("ffc25e"),Color("eb963f"),Color("e9614c")][kind]
	if kind in [1,3]:
		h.draw_rect(Rect2(-35,-12,65,25),paint)
		h.draw_rect(Rect2(-35,6,65,6),Color("ed8842"))
		for i in 4: h.draw_rect(Rect2(-31+15*i,-9,12,11),Color("34566b"))
	else:
		h.draw_rect(Rect2(-37,-14,44,26),Color("ebefe4") if kind!=4 else paint)
		h.draw_rect(Rect2(9,-9,21,21),paint)
		h.draw_rect(Rect2(15,-7,13,9),INK)
		h.draw_rect(Rect2(-38,9,70,4),Color("778998"))
	for x in [-22,18]:
		h.draw_circle(Vector2(x,13),8,INK,true,-1,true)
		h.draw_circle(Vector2(x,13),4,Color("d4d7da"),true,-1,true)
	if locked:
		h.draw_arc(Vector2(33,8),7,PI,TAU,16,GOLD,4,true)
		h.draw_rect(Rect2(22,8,22,17),GOLD)
		h.draw_circle(Vector2(33,16),3,INK)
	h.draw_set_transform(Vector2.ZERO)

func star(h,p:Vector2,r:float,count:int,color:Color) -> void:
	var vertices:=PackedVector2Array()
	for i in count*2:
		vertices.append(p+Vector2.UP.rotated(i*PI/count)*r*(1. if i%2==0 else .44))
	h.draw_colored_polygon(vertices,color)

func draw_effect(h) -> void:
	if elapsed>=DURATION: return
	var alpha:=smoothstep(0.,.09,elapsed)*(1.-smoothstep(.9,DURATION,elapsed))
	var flash:=alpha*(1.-smoothstep(.18,.49,elapsed))
	if flash>0.:
		for pair in links:
			var a:Vector2=pair[0]
			var b:Vector2=pair[1]
			var sweep:=clampf(elapsed/.15,0.,1.)
			h.draw_line(a,b,Color(GOLD,flash*.28),19,true)
			h.draw_line(a.lerp(b,maxf(0.,sweep-.33)),a.lerp(b,sweep),Color("fff3a7",flash*.92),6,true)
	var size:=.85+.20*smoothstep(0.,.15,elapsed)-.05*smoothstep(.15,.35,elapsed)
	for item in labels:
		var text:="+%d опыта"%item.amount
		var center:Vector2=item.at-Vector2(0,12*smoothstep(.35,.9,elapsed))
		h.draw_set_transform(center,0,Vector2.ONE*size)
		var width:float=h.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x
		var left:=-width*.5+21.
		var sp:=Vector2(left-24.,0)
		star(h,sp+Vector2.DOWN*3,17,5,Color(INK,alpha*.85))
		star(h,sp,17,5,Color(GOLD,alpha))
		star(h,sp+Vector2.UP,11,5,Color("ffed95",alpha))
		h.draw_string_outline(h.font,Vector2(left,11),text,HORIZONTAL_ALIGNMENT_LEFT,-1,26,6,Color(INK,alpha*.92))
		h.draw_string(h.font,Vector2(left,9),text,HORIZONTAL_ALIGNMENT_LEFT,-1,26,Color(MINT,alpha))
		if not h.game.low_quality and elapsed<.36:
			for i in 4:
				var p:=Vector2((width*.5+28.+elapsed*45.)*(-1 if i<2 else 1),(9.+elapsed*34.)*(-1 if i%2 else 1))
				star(h,p,6.,4,Color(GOLD,alpha*(1.-smoothstep(.15,.36,elapsed))))
		h.draw_set_transform(Vector2.ZERO)

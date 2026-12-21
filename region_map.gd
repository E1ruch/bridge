extends RefCounted

# Small landscape illustrations in the HUD's 1280 × 720 coordinate system.
const SKY:=["69c5df","719ccf","ffbc79","315582","796ba4","dc7860"]
const ROCK:=["548c95","547797","bb624b","507aa5","4b577b","693d50"]
const BANK:=["226653","2e5265","914337","28435e","243552","3d293a"]
const WATER:=["329fb0","477e9c","d4825c","5489ad","635e93","ad4f43"]
const INK:=Color("10263c")
const SNOW:=Color("e5f4fb")
const W:=328

func draw(h) -> void:
	var g=h.game
	h.draw_rect(h.screen,Color(.015,.05,.11,.68))
	h.panel(Rect2(80,30,1120,660),h.NAVY,30)
	h.symbol("map",Vector2(131,78),h.GOLD)
	h.label(159,89,287,"Карта регионов",32)
	h.btn("close",1109,49,64,"",false,58)
	h.symbol("cancel",Vector2(1141,76),Color.WHITE)
	h.label(111,129,1058,"Новые регионы станут доступны в следующих обновлениях",20,h.LIGHT)
	for i in g.NAMES.size():
		var origin:=Vector2(119+(i%3)*357,156+floori(i/3.)*211)
		var rect:=Rect2(origin,Vector2(W,188))
		var playable:bool=g.region_released(i) and i<=g.unlocked
		if playable:
			h.hits["m"+str(i)]=rect
			h.panel(rect.grow(4),h.GREEN,21)
		h.panel(rect,INK,17)
		h.draw_set_transform(origin)
		landscape(h,i)
		if playable:
			h.symbol("pin",Vector2(28,160),h.GREEN)
		else:
			lock(h)
		h.label(14,169,W-28,g.NAMES[i],22,h.GREEN if playable else Color.WHITE)
		h.draw_set_transform(Vector2.ZERO)
	h.draw_line(Vector2(119,581),Vector2(1161,581),Color("3e596f"),2)
	h.label(114,618,590,g.NAMES[g.level],22,h.GREEN)
	var status:="Цель выполнена  ·  Проездов: %d"%g.traffic if g.completed else "Проезды  %d / %d    ·    Цель — %s"%[g.traffic,g.GOALS[g.level],g.Progress.NAMES[g.target()].to_lower()]
	h.label(114,650,590,status,19,h.LIGHT)
	h.btn("resume_map",754,597,407,"Вернуться к мосту",true,69,22)

func lock(h) -> void:
	var p:=Vector2(W/2.,68)
	h.draw_circle(p,34,Color("102337da"),true,-1,true)
	h.draw_arc(p,33,0,TAU,48,Color("e4f0ff88"),1.8,true)
	h.draw_arc(p+Vector2.UP*4,11,PI,TAU,24,h.GOLD,5,true)
	for side in [-1,1]:
		h.draw_line(p+Vector2(side*11,-5),p+Vector2(side*11,2),h.GOLD,5,true)
	h.draw_style_box(h.bar_style(h.GOLD),Rect2(p+Vector2(-16,-2),Vector2(32,23)))
	h.draw_circle(p+Vector2.DOWN*7,4,INK,true,-1,true)
	h.draw_line(p+Vector2.DOWN*8,p+Vector2.DOWN*15,INK,4,true)

func triangle(h,a:Vector2,b:Vector2,c:Vector2,color:Color) -> void:
	h.draw_colored_polygon([a,b,c],color)

func peak(h,x:float,y:float,r:float,c:Color,snow:bool) -> void:
	var top:=Vector2(x,y)
	var foot:=Vector2(x-r*.16,103)
	triangle(h,Vector2(x-r,103),top,foot,c.lightened(.13))
	triangle(h,foot,top,Vector2(x+r,103),c)
	if snow:
		var left:=top.lerp(Vector2(x-r,103),.34)
		var right:=top.lerp(Vector2(x+r,103),.34)
		h.draw_colored_polygon([left,top,right,top.lerp(right,.58)+Vector2.LEFT*6,top.lerp(foot,.33),top.lerp(left,.58)+Vector2.RIGHT*6],SNOW)

func tree(h,x:float,y:float,height:float,c:Color) -> void:
	for i in 3:
		var dy:=y-height*i*.21
		var r:=height*(.26-.04*i)
		triangle(h,Vector2(x-r,dy),Vector2(x,dy-height*.56),Vector2(x+r,dy),c)

func landscape(h,i:int) -> void:
	var sky:=Color(SKY[i])
	var rock:=Color(ROCK[i])
	var bank:=Color(BANK[i])
	var water:=Color(WATER[i])
	h.panel(Rect2(0,0,W,126),sky,17)
	for j in 17:
		h.draw_rect(Rect2(0,17+5*j,W,5),sky.lerp(Color("ffdda5") if i!=3 else Color("83c7df"),j*.043))
	var sun:=Vector2(259 if i%2==0 else 66,34)
	h.draw_circle(sun,25,Color(1,.94,.73,.19),true,-1,true)
	h.draw_circle(sun,17,SNOW if i==3 else Color("ffedb4"),true,-1,true)
	if i==3 or i==4:
		for n in 20:
			h.draw_circle(Vector2(20+n*79%290,7+n*23%39),1.2,Color("f7f9ffbc"))
	for j in 7:
		var x:=float(j*48)
		triangle(h,Vector2(maxf(x-43,0),103),Vector2(x+20,42+(i*31+j*19)%35),Vector2(x+40,103),rock.lightened(.18))
	match i:
		0,1,3:
			peak(h,87,[41,19,0,49][i],80,rock,true)
			peak(h,235,32 if i==1 else 47,82,rock,i!=0)
			peak(h,55,61,55,bank.lightened(.2),false)
			for side in 2:
				for n in 8:
					var height:=float(22+(n*17+i*7)%29)
					var x:=float(14+n*14 if side==0 else W-14-n*14)
					tree(h,x,108,height,bank)
					if i==3: tree(h,x,108-height*.28,height*.71,SNOW)
		2:
			for n in 4:
				var p:=Vector2([18,78,204,258][n],[45,28,58,51][n])
				h.draw_colored_polygon([p+Vector2(-15,102-p.y),p,p+Vector2(39,0),p+Vector2(63,102-p.y)],rock)
				triangle(h,p+Vector2(39,0),p+Vector2(32,102-p.y),p+Vector2(63,102-p.y),bank)
				h.draw_rect(Rect2(p.x-3,p.y,45,6),Color("f8a65a"))
		4:
			for n in 13:
				var y:=23+(n*29)%50
				var x:=8+n*24
				h.draw_rect(Rect2(x,y,23,106-y),bank if n%2==0 else rock)
				for row in range(y+6,96,10):
					for col in 3:
						if (row+col+n)%3: h.draw_rect(Rect2(x+4+col*6,row,3,5),Color("ffda85"))
		5:
			h.draw_colored_polygon([Vector2(0,103),Vector2(79,35),Vector2(109,35),Vector2(211,103)],rock)
			triangle(h,Vector2(109,35),Vector2(211,103),Vector2(76,103),bank)
			h.draw_polyline([Vector2(43,75),Vector2(74,54),Vector2(79,35),Vector2(109,35),Vector2(123,57),Vector2(143,66)],Color("ffaf4f"),5,true)
			for n in 5: h.draw_circle(Vector2(93+n*11,27-n*4),6+n,Color("503544a8"))
			peak(h,273,54,55,bank,false)
	h.draw_rect(Rect2(0,102,W,31),water)
	for n in 16:
		h.draw_rect(Rect2(20+n*59%270,105+n*7%25,10+n%4*6,1.8),Color(1,.95,.8,.39))
	for side in 2:
		var x:=side*W
		var direction:=1-side*2
		h.draw_colored_polygon([Vector2(x,91),Vector2(x+direction*70,91),Vector2(x+direction*45,133),Vector2(x,133)],bank)
	if i==0:
		for n in 8:
			var p:=Vector2(52+28*n,94)
			h.draw_polyline([p,p+Vector2(14,18),p+Vector2(28,0)],Color("e55e37"),4,true)
		h.draw_line(Vector2(66,112),Vector2(262,112),Color("e55e37"),3,true)
		h.draw_line(Vector2(43,92),Vector2(285,92),INK,6)
		h.draw_rect(Rect2(116,75,38,14),h.GOLD)
		for n in 5: h.draw_rect(Rect2(118+7*n,77,5,6),INK)
		for x in [123,147]: h.draw_circle(Vector2(x,88),3.7,INK,true,-1,true)
	elif i==3:
		# Lighthouse and its lantern on the sheltered bank.
		h.draw_colored_polygon([Vector2(44,91),Vector2(50,52),Vector2(64,52),Vector2(70,91)],SNOW)
		h.draw_rect(Rect2(48,65,18,8),Color("e85642"))
		h.draw_rect(Rect2(47,40,20,13),INK)
		h.draw_rect(Rect2(50,42,14,9),h.GOLD)
		triangle(h,Vector2(43,40),Vector2(57,29),Vector2(71,40),Color("e85642"))

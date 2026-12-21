extends Control

const INK := Color("172c41")
const GOLD := Color("ffca68")
const MINT := Color("92e7bf")
const LIGHT := Color("c5d7e5")
const CORAL := Color("ffb29f")
const TITLES := {"audio":"Звук и вибрация","main":"Bridge Tycoon","home":"Пауза", "settings":"Настройки", "restart":"Новая игра?", "exit":"Выйти из игры?"}
const MIX_NAMES:={"Music":"Музыка","World":"Окружение","Effects":"Эффекты"}
var game
var page := "home"
var origin := "home"
var buttons := {}
var feedback := ""
var failed := false
var logo:=FontVariation.new()
var entrance:Tween

func _ready() -> void:
	size=Vector2(1280,720)
	logo.base_font=ThemeDB.fallback_font
	logo.variation_embolden=1.05
	mouse_filter=MOUSE_FILTER_STOP
	hide()

func open(screen:="home") -> void:
	origin=screen
	if origin=="main": game.show_title_scene()
	game.work.down=game.work.NONE
	game.hud.hits.clear()
	game.hud.queue_redraw()
	show()
	display(origin)

func back() -> void:
	if page=="audio": display("settings","audio")
	elif page=="main": display("exit")
	elif page=="home": resume_game()
	else: display(origin,page)

func resume_game() -> void:
	game.hide_title_scene()
	hide()
	game.hud.queue_redraw()

func style(color:Color, outline:Color=Color.TRANSPARENT) -> StyleBoxFlat:
	var box:=StyleBoxFlat.new()
	box.bg_color=color
	box.set_corner_radius_all(16)
	box.border_color=outline
	box.set_border_width_all(2 if outline.a else 0)
	return box

func row(id:String, title:String, y:int, primary:=false, danger:=false) -> void:
	var b:=Button.new()
	b.text=title
	b.position=Vector2(442,y)
	b.size=Vector2(396,56)
	if page=="main":
		b.position.x=142+252*buttons.size()
		b.size=Vector2(240,62)
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	var face:=GOLD if primary else Color("304c69")
	var ink:=INK if primary else (CORAL if danger else Color.WHITE)
	b.add_theme_font_size_override("font_size",21)
	for state in ["normal","hover","pressed","focus"]:
		var bg:=face
		if state=="hover": bg=face.lightened(.10)
		if state=="pressed": bg=face.darkened(.12)
		var box:=style(Color.TRANSPARENT,MINT) if state=="focus" else style(bg)
		if state!="focus":
			box.border_color=bg.darkened(.27)
			box.border_width_bottom=1 if state=="pressed" else 4
			box.content_margin_bottom=box.border_width_bottom
		if page=="main": box.content_margin_left=36.
		b.add_theme_stylebox_override(state,box)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(key,ink)
	if page in ["home","main"]: b.draw.connect(draw_icon.bind(b,id,ink))
	b.pressed.connect(choose.bind(id))
	buttons[id]=b
	add_child(b)

func draw_icon(b:Button,id:String,c:Color) -> void:
	b.draw_set_transform(Vector2(30,b.size.y*.5))
	if b.disabled: c=Color("869db1")
	match id:
		"resume":
			b.draw_colored_polygon([Vector2(-7,-12),Vector2(12,0),Vector2(-7,12)],c)
		"main":
			b.draw_polyline([Vector2(-13,0),Vector2(0,-11),Vector2(13,0)],c,2.5,true)
			b.draw_polyline([Vector2(-9,-2),Vector2(-9,10),Vector2(9,10),Vector2(9,-2)],c,2.5,true)
			b.draw_rect(Rect2(-3,2,6,8),c)
		"save":
			b.draw_rect(Rect2(-11,-11,22,22),c,false,2.5,true)
			b.draw_rect(Rect2(-6,2,12,9),c,false,2,true)
			b.draw_line(Vector2(-5,-6),Vector2(5,-6),c,3,true)
		"settings":
			for i in 3:
				var y:=float(i-1)*8.
				b.draw_line(Vector2(-12,y),Vector2(12,y),c,2,true)
				b.draw_circle(Vector2(5 if i==1 else -5,y),3.5,c,true,-1,true)
		"restart":
			b.draw_arc(Vector2.ZERO,11,-PI*.85,PI*.72,32,c,2.5,true)
			b.draw_polyline([Vector2(-10,-13),Vector2(-10,-4),Vector2(-1,-4)],c,2.5,true)
		"exit":
			b.draw_polyline([Vector2(1,-11),Vector2(-11,-11),Vector2(-11,11),Vector2(1,11)],c,2.5,true)
			b.draw_line(Vector2(-4,0),Vector2(13,0),c,2.5,true)
			b.draw_polyline([Vector2(6,-6),Vector2(13,0),Vector2(6,6)],c,2.5,true)
	b.draw_set_transform(Vector2.ZERO)

func display(screen:String, focus_id:="") -> void:
	var changing:=page!=screen or focus_id==""
	page=screen
	if changing or not game.ui_motion:
		if entrance: entrance.kill()
		modulate.a=1.
		if game.ui_motion:
			entrance=create_tween()
			entrance.tween_property(self,"modulate:a",1.,.16).from(.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	feedback=""
	for b in buttons.values():
		b.hide()
		b.queue_free()
	buttons.clear()
	match page:
		"main":
			row("resume","Продолжить",614,game.has_session)
			if not game.has_session:
				buttons.resume.disabled=true
				var disabled:=style(Color("22394e"))
				disabled.content_margin_left=36.
				buttons.resume.add_theme_stylebox_override("disabled",disabled)
				buttons.resume.add_theme_color_override("font_disabled_color",Color("869db1"))
				buttons.resume.mouse_default_cursor_shape=CURSOR_ARROW
				if focus_id=="": focus_id="restart"
			row("restart","Новая игра",614,not game.has_session)
			row("settings","Настройки",614)
			row("exit","Выйти из игры",614,false,true)
		"home":
			row("resume","Продолжить",193,true)
			row("save","Сохранить игру",259)
			row("settings","Настройки",325)
			row("restart","Новая игра",391)
			row("main","В главное меню",457)
			row("exit","Выйти из игры",523,false,true)
		"settings":
			row("quality","Графика  ·  "+("Экономная" if game.low_quality else "Высокая"),246)
			row("hints","Подсказки стройки  ·  "+("Вкл" if game.show_hints else "Выкл"),312)
			row("motion","Анимации интерфейса  ·  "+("Вкл" if game.ui_motion else "Выкл"),378)
			row("audio","Звук и вибрация",444)
			row("back","Назад",510,true)
		"audio":
			var y:=224
			for bus in MIX_NAMES:
				for sign in ["-","+"]:
					var id:String=bus+sign
					row(id,"−" if sign=="-" else "+",y)
					buttons[id].size=Vector2(66,56)
					if sign=="+": buttons[id].position.x=772
				y+=69
			row("vibration","Вибрация  ·  "+("Вкл" if game.sound.vibration else "Выкл"),435)
			row("back","Назад",510,true)
		"restart","exit":
			row("back","Отмена",374,true)
			row("confirm","Начать заново" if page=="restart" else ("Сохранить и выйти" if game.has_session else "Выйти"),440,false,true)
	var first:Button=buttons.get(focus_id,buttons.values()[0])
	first.grab_focus()
	queue_redraw()

func _gui_input(event:InputEvent) -> void:
	if page!="audio" or not event is InputEventMouseButton: return
	if not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT: return
	var y:=224
	for bus in MIX_NAMES:
		if Rect2(516,y,248,56).has_point(event.position):
			var fraction:=clampf((event.position.x-528.)/224.,0.,1.)
			game.sound.volume(bus,roundi(fraction*20.)*5)
			game.sound.cue("tap")
			report(game.save(),"Настройки сохранены")
			accept_event()
			return
		y+=69

func choose(id:String) -> void:
	if not visible or not buttons.has(id) or buttons[id].disabled: return
	if page=="audio" and id!="back":
		if id=="vibration":
			game.sound.vibration=not game.sound.vibration
			game.sound.pulse(42)
			display("audio",id)
		else:
			var bus:=id.left(-1)
			game.sound.volume(bus,game.sound.levels[bus]+(5 if id.ends_with("+") else -5))
		game.sound.cue("tap")
		report(game.save(),"Настройки сохранены")
		return
	game.sound.cue("tap")
	match id:
		"resume": resume_game()
		"back": back()
		"main":
			if game.save(): open("main")
			else: report(false,"")
		"restart":
			if game.has_session: display("restart")
			else:
				# The initial empty construction site is already loaded.
				game.has_session=true
				game.lesson.active=true
				if game.save(): resume_game()
				else:
					game.has_session=false
					game.lesson.active=false
					report(false,"")
		"settings","audio","exit": display(id)
		"save": report(game.save(),"Игра сохранена")
		"quality","hints","motion":
			match id:
				"quality":
					game.low_quality=not game.low_quality
					game.apply_quality()
				"hints": game.show_hints=not game.show_hints
				"motion":
					game.ui_motion=not game.ui_motion
					if not game.ui_motion:
						game.hud.xp.clear_effect()
						game.hud.welds.clear()
			display("settings",id)
			report(game.save(),"Настройки сохранены")
		"confirm":
			if page=="restart":
				if game.new_game(): resume_game()
				else: report(false,"")
			elif page=="exit":
				if not game.has_session or game.save(): game.finish_game()
				else: report(false,"")

func report(ok:bool, message:String) -> void:
	failed=not ok
	feedback=message if ok else "Не удалось сохранить игру"
	queue_redraw()

func line(y:int, message:String, px:int, tint:Color) -> void:
	draw_string(game.hud.font,Vector2(424,y),message,HORIZONTAL_ALIGNMENT_CENTER,432,px,tint)

func draw_title() -> void:
	var panel:=style(INK,Color("48637a"))
	panel.shadow_size=10
	panel.shadow_color=Color(0,.02,.08,.28)
	# A raised, two-tone wordmark remains legible over both day and night skies.
	var origin:=Vector2(300,85)
	var span:=680
	var px:=65
	draw_string_outline(logo,origin+Vector2(0,5),TITLES.main,HORIZONTAL_ALIGNMENT_CENTER,span,px,14,Color("102039"))
	draw_string_outline(logo,origin,TITLES.main,HORIZONTAL_ALIGNMENT_CENTER,span,px,12,INK)
	draw_string(logo,origin+Vector2(0,4),TITLES.main,HORIZONTAL_ALIGNMENT_CENTER,span,px,Color("b0672c"))
	draw_string(logo,origin,TITLES.main,HORIZONTAL_ALIGNMENT_CENTER,span,px,Color("ffcc55"))
	var left:=640.-logo.get_string_size(TITLES.main,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	draw_string(logo,Vector2(left,85),"Bridge",HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("fff6df"))
	var subtitle:String=game.NAMES[game.level]+"   ·   Ур. "+str(game.Progress.rank_at(game.progress.xp)) if game.has_session else "Постройте свой первый мост"
	draw_style_box(panel,Rect2(458,108,364,42))
	line(136,subtitle,19,LIGHT)
	for side in [-1,1]:
		var pin:=Vector2(477 if side<0 else 803,129)
		draw_circle(pin,4,GOLD,true,-1,true)
	draw_style_box(panel,Rect2(128,600,1024,90))
	if feedback!="" or game.save_blocked:
		draw_style_box(panel,Rect2(424,536,432,48))
		line(567,feedback if feedback!="" else "Сохранение недоступно",18,CORAL)

func _draw() -> void:
	if page=="main":
		draw_title()
		return
	draw_rect(game.hud.screen,Color(.025,.065,.13,.62))
	var confirm:=page in ["restart","exit"]
	var top:=190 if confirm else (80 if page=="home" else 112)
	var panel:=style(INK,Color("48637a"))
	panel.set_corner_radius_all(28)
	panel.shadow_size=16
	panel.shadow_color=Color(0,.02,.08,.28)
	draw_style_box(panel,Rect2(414,top,452,720-2*top))
	var location:String=game.NAMES[game.level]+"   ·   Ур. "+str(game.Progress.rank_at(game.progress.xp))
	line(top+54,TITLES[page],32,Color.WHITE)
	match page:
		"home": line(166,location,18,LIGHT)
		"audio":
			var y:=248
			for bus in MIX_NAMES:
				var level:int=game.sound.levels[bus]
				line(y,"%s   %d%%"%[MIX_NAMES[bus],level],19,Color.WHITE)
				draw_rect(Rect2(528,y+12,224,6),Color("304c69"))
				draw_rect(Rect2(528,y+12,2.24*level,6),MINT)
				y+=69
		"settings": line(201,"Изменения применяются сразу",18,LIGHT)
		"restart":
			line(291,"Текущий прогресс и черновик моста",19,LIGHT)
			line(319,"будут удалены. Настройки останутся.",19,LIGHT)
		"exit":
			line(306,"Прогресс сохранится перед выходом." if game.has_session else "Закрыть Bridge Tycoon?",19,LIGHT)
	var footer:=521 if confirm else (616 if page=="home" else 581)
	if feedback!="": line(footer,feedback,17,CORAL if failed else MINT)
	elif game.save_blocked: line(footer,"Сохранение недоступно",16,CORAL)
	elif page=="home": line(footer,"Автосохранение включено",16,LIGHT)

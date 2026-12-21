extends Control

# The keys are permanent save slots. Slot 2 belongs to legacy bridge strength.
const ITEMS = {
	0: ["Тариф за проезд", "+22% к базе", Rect2(8, 8, 752, 496)],
	1: ["Скорость машин", "+0,28 м/с", Rect2(776, 8, 752, 496)],
	3: ["Офлайн-доход", "+5 мин", Rect2(8, 520, 752, 496)],
	4: ["Материалы", "−8% к затратам"],
	5: ["Защита балок", "−14% износа"],
	6: ["Грузовой тариф", "+2 за класс"]
}
const ART = preload("res://assets/upgrades.png")
const COIN = Rect2(923, 539, 448, 454)
const OVERLAY = preload("res://shop_blur.gdshader")
const WHITE = Color("fffaf1")
const MINT = Color("99efb1")
const CLOSE = -1
const NONE = -2
const PANEL = Rect2(175, 45, 930, 630)
const FIRST_ROW = 159
const STRIDE = 164
const ROW_HEIGHT = 149

var game
var bold = FontVariation.new()
var background = ColorRect.new()
var blur = ShaderMaterial.new()
var buttons = {}
var styles = {}
var pressed_id = NONE
var feedback_id = NONE
var shortage = 0
var feedback_time = 0.
var opening: Tween
var response: Tween

func _ready():
	hide()
	size = Vector2(1280, 720)
	pivot_offset = size * .5
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = .94
	blur.shader = OVERLAY
	background.size = size
	background.mouse_filter = MOUSE_FILTER_IGNORE
	background.show_behind_parent = true
	add_child(background)
	# Native buttons handle release outside, touch emulation and cancelled taps.
	add_target(CLOSE, Rect2(997, 68, 72, 72), "Закрыть")
	var slot = 0
	for id in ITEMS:
		add_target(id, Rect2(card_origin(slot)+Vector2(262,74),Vector2(152,59)), ITEMS[id][0]+" "+ITEMS[id][1])
		slot += 1

func add_target(id, bounds, caption):
	var button = BaseButton.new()
	button.position = bounds.position
	button.size = bounds.size
	button.accessibility_name = caption
	button.focus_mode = Control.FOCUS_ALL
	button.focus_entered.connect(queue_redraw)
	button.focus_exited.connect(queue_redraw)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.button_down.connect(set_pressed_id.bind(id))
	button.button_up.connect(set_pressed_id.bind(NONE))
	button.pressed.connect(activate.bind(id))
	add_child(button)
	buttons[id] = button

func set_pressed_id(id):
	pressed_id = id
	queue_redraw()

func open():
	pressed_id = NONE
	feedback_id = NONE
	feedback_time = 0.
	blur_screen()
	for id in ITEMS:
		buttons[id].disabled = game.upgrades[id] >= game.UPGRADE_LIMIT
	show()
	buttons[CLOSE].grab_focus()
	if opening: opening.kill()
	if not game.ui_motion:
		modulate.a=1.
		position.y=0.
		queue_redraw()
		return
	modulate.a = 0.
	position.y = 14.
	opening = create_tween().set_parallel()
	opening.tween_property(self, "modulate:a", 1., .14)
	opening.tween_property(self, "position:y", 0., .2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	queue_redraw()

func blur_screen():
	background.material = null if game.low_quality else blur
	background.color = Color(.035, .075, .155, .49) if game.low_quality else Color.WHITE

func close():
	if response: response.kill()
	if opening: opening.kill()
	hide()

func activate(id):
	if game.mode != "shop": return
	if id == CLOSE:
		game.action("close")
	else:
		game.action("u"+str(id))

func feedback(id, missing):
	feedback_id = id
	shortage = missing
	buttons[id].disabled = game.upgrades[id] >= game.UPGRADE_LIMIT
	if buttons[id].disabled: buttons[CLOSE].grab_focus()
	if response: response.kill()
	response = create_tween()
	if game.ui_motion: response.tween_method(animate_feedback, 0., .4, .4)
	else: animate_feedback(.4)
	if missing > 0: response.tween_interval(1.35)
	response.tween_callback(clear_feedback)

func animate_feedback(t):
	feedback_time = t
	queue_redraw()

func clear_feedback():
	feedback_id = NONE
	queue_redraw()

func _unhandled_input(event):
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		activate(CLOSE)

func amount(n):
	var s = str(n)
	var i = s.length()-3
	while i > 0:
		s = s.insert(i, " ")
		i -= 3
	return s

func text_at(p, message, px, tint=WHITE, span=-1, align=HORIZONTAL_ALIGNMENT_LEFT):
	while span > 0 and px > 15 and bold.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > span:
		px -= 1
	draw_string(bold, p+Vector2(0, 2), message, align, span, px, Color(0, .02, .08, .35))
	draw_string(bold, p, message, align, span, px, tint)

func box(rect, color, radius, edge=Color.TRANSPARENT, shadow=0):
	var key = [color, radius, edge, shadow]
	if not styles.has(key):
		var style = StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(radius)
		style.corner_detail = 12
		style.set_border_width_all(1 if edge.a else 0)
		style.border_color = edge
		style.shadow_color = Color(.005, .018, .06, .38)
		style.shadow_size = shadow
		style.shadow_offset = Vector2(0, shadow*.55)
		styles[key] = style
	draw_style_box(styles[key], rect)

# Vertical shading inside a rounded outline, independent of the scene light.
func surface(rect, radius, top, bottom, border, shadow=0):
	# Keep neighbouring corner arcs distinct when drawing circular buttons.
	radius = minf(radius, minf(rect.size.x, rect.size.y)*.5 - .25)
	box(rect, border, radius, Color.TRANSPARENT, shadow)
	var r = rect.grow(-1.5)
	var points = PackedVector2Array()
	var colors = PackedColorArray()
	for corner in 4:
		var step_angle = corner*PI*.5
		var direction = Vector2(1 if corner in [0,3] else -1, 1 if corner<2 else -1)
		var pivot = r.get_center() + direction*(r.size*.5-Vector2.ONE*(radius-1.5))
		for j in 9:
			var p = pivot + Vector2.from_angle(step_angle + j*PI/16.)*(radius-1.5)
			points.append(p)
			colors.append(top.lerp(bottom, (p.y-r.position.y)/r.size.y))
	draw_polygon(points, colors)

func icon(rect, region):
	# Atlas coordinates refer to the unscaled source, even on smaller imports.
	var ratio = ART.get_size()/Vector2(1536, 1024)
	draw_texture_rect_region(ART, rect, Rect2(region.position*ratio, region.size*ratio))

func _draw():
	box(PANEL.grow(3), Color("102038"), 45, Color("6581a1"), 17)
	surface(PANEL, 42, Color("192c47"), Color("101e34"), Color("445e82"))
	text_at(Vector2(224, 120), "Улучшения", 51)
	surface(Rect2(723, 72, 249, 64), 32, Color("0d192e"), Color("1b2c47"), Color("394e6d"), 4)
	icon(Rect2(743, 80, 48, 48), COIN)
	text_at(Vector2(795, 116), amount(game.money), 34, WHITE, 156, HORIZONTAL_ALIGNMENT_CENTER)
	draw_target(CLOSE)
	var slot = 0
	for id in ITEMS:
		draw_row(id, card_origin(slot))
		slot += 1

func card_origin(slot:int) -> Vector2:
	return Vector2(198+slot%2*449,FIRST_ROW+floori(slot/2.)*STRIDE)

func draw_row(id, origin:Vector2):
	var item = ITEMS[id]
	var level = game.upgrades[id]
	var active = feedback_id == id
	var bounce = sin(PI * clampf(feedback_time/.36, 0., 1.)) if active and shortage==0 else 0.
	draw_set_transform(origin)
	surface(Rect2(0,0,434,ROW_HEIGHT),24,Color("364d6b"),Color("23344f"),Color("496182"),5)
	if id<4:
		icon(Rect2(8,12,123,81).grow(4*bounce),item[2])
	else:
		draw_set_transform(origin+Vector2(68,53-4*bounce))
		match id:
			4:
				for i in 3:
					var x:=-41.+i*4
					var y:=6.-i*17
					var c:Color=[Color("cc7430"),Color("dd4933"),Color("5ba4ce")][i]
					surface(Rect2(x,y,74,18),4,c.lightened(.26),c.darkened(.24),Color("142540"),2)
					draw_line(Vector2(x+3,y+3),Vector2(x+70,y+3),c.lightened(.57),2,true)
					for dx in [10,64]:
						draw_circle(Vector2(x+dx,y+10),4,Color("263b57"),true,-1,true)
						draw_circle(Vector2(x+dx,y+9),2.6,WHITE,true,-1,true)
			5:
				var outline:=PackedVector2Array([Vector2(-34,-24),Vector2(0,-35),Vector2(34,-24),Vector2(29,12),Vector2(17,26),Vector2(0,36),Vector2(-17,26),Vector2(-29,12)])
				for layer in [1.,.91,.77]:
					var points:=Transform2D.IDENTITY.scaled(Vector2.ONE*layer)*outline
					var tint:=Color("152f52") if layer==1. else (Color("ffc451") if layer>.8 else Color("239889"))
					draw_colored_polygon(points,tint)
				draw_colored_polygon([Vector2(0,-26),Vector2(0,26),Vector2(-12,18),Vector2(-21,8),Vector2(-25,-17)],Color("41bd97"))
				draw_polyline([Vector2(-15,0),Vector2(-4,11),Vector2(15,-12)],WHITE,6,true)
			6:
				surface(Rect2(-47,-26,54,43),6,Color("ffe16d"),Color("dc7b18"),Color("152643"),2)
				surface(Rect2(7,-16,32,34),6,Color("67cfeb"),Color("177bb7"),Color("152643"),2)
				box(Rect2(15,-12,20,13),Color("1a3856"),3)
				box(Rect2(-47,12,89,8),Color("c4d6db"),3)
				for x in [-30,24]:
					draw_circle(Vector2(x,18),12,Color("11233d"),true,-1,true)
					draw_circle(Vector2(x,18),6,Color("b1cce3"),true,-1,true)
					draw_circle(Vector2(x,18),3,Color("334962"),true,-1,true)
				icon(Rect2(-37,-22,35,35),COIN)
		draw_set_transform(origin)
	text_at(Vector2(134,40),item[0],26,WHITE,286)
	if active and shortage>0:
		text_at(Vector2(134,67),"Не хватает %s"%amount(shortage),19,Color("ffbf9b"),275)
	else:
		text_at(Vector2(134,67),item[1],20,MINT)
	for i in game.UPGRADE_LIMIT:
		var tick=Rect2(22+i*45,99,38,16)
		box(tick, MINT if i<level else Color("11233d"),8)
	draw_set_transform(Vector2.ZERO)
	draw_target(id)

func draw_target(id):
	var button = buttons[id]
	var r = button.get_rect()
	if button.has_focus():
		box(r.grow(4),Color.TRANSPARENT,39 if id==CLOSE else 27,MINT)
	var down = pressed_id == id
	if feedback_id == id and feedback_time < .24:
		var f = feedback_time/.24
		if shortage > 0:
			r.position.x += 5.*sin(f*TAU*2.)*(1.-f)
		else:
			r = r.grow(2.*sin(f*PI))
	if down:
		r = r.grow(-3.)
		r.position.y += 3.
	if id == CLOSE:
		surface(r, 36, Color("354f70") if down else Color("273d5c"), Color("12233f"), Color("50698c"), 5)
		for side in [-1, 1]:
			var d = Vector2(12, 12*side)
			draw_line(r.get_center()-d, r.get_center()+d, WHITE, 8, true)
			for sign_x in [-1, 1]:
				draw_circle(r.get_center()+d*sign_x, 4, WHITE, true, -1, true)
		return
	if button.disabled:
		box(r, Color("1c3246"), 23, Color("496576"))
		text_at(r.position+Vector2(0, 38), "MAX", 24, MINT, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var price = amount(game.upgrade_cost(id))
	box(r, Color("bf711b"), 24, Color("cc8825"), 6)
	var face = Rect2(r.position, r.size-Vector2(0, 2 if down else 5))
	surface(face, 23, Color("ffc038") if down else Color("ffe477"), Color("ffae1c"), Color("ffe49a"))
	var w = bold.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var center = face.get_center()
	icon(Rect2(center.x-(w+44)*.5, center.y-18, 36, 36), COIN)
	draw_string(bold, center+Vector2(22-w*.5, 9), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("152642"))

extends Node
## Exercise real gameplay without ever opening the player's save slot.
const OUT := "res://build/animation-check"
const TIMES := [0, 100, 150, 300, 400, 650, 900, 1050, 1250, 4400]

class PreviewGame extends "res://main.gd":
	func save() -> bool:
		return true

	func restore() -> void:
		pass

func _ready() -> void:
	call_deferred("capture")

func capture() -> void:
	var render := DisplayServer.get_name()!="headless"
	var folder := ProjectSettings.globalize_path(OUT)
	if render and DirAccess.make_dir_recursive_absolute(folder)!=OK:
		fail("Cannot create "+folder)
		return
	var game := PreviewGame.new()
	game.sound.playback_enabled=false
	add_child(game)
	game.set_process(false)
	game.set_process_unhandled_input(false)
	game.hud.menu.choose("restart")
	game.action("skip_lesson")
	game.action("template")
	game.t.bars[21][2]=0
	game.first_build=false
	game.approved=true
	game.reset_cars()
	game.progress.xp=95
	game.edit()
	game.work.selected=21
	game.action("upgrade")
	game.action("run")
	if game.progress.xp!=105 or game.hud.xp.labels.size()!=1:
		fail("XP setup failed")
		return
	var previous:=0
	var last:Image
	for ms:int in TIMES:
		while previous<ms:
			var step:=mini(ms-previous,16)
			game._process(step*.001)
			previous+=step
		game.hud.queue_redraw()
		await get_tree().process_frame
		if render:
			await RenderingServer.frame_post_draw
			var frame:=get_viewport().get_texture().get_image()
			if frame==null or frame.is_empty() or (last!=null and frame.get_data()==last.get_data()):
				fail("Empty or repeated frame at %d ms"%ms)
				return
			last=frame
			if frame.save_png(OUT+"/xp-%04d.png"%ms)!=OK:
				fail("Cannot save frame at %d ms"%ms)
				return
		print("XP %d ms: "%ms,game.hud.xp.shown(game.progress.xp))
	if not game.hud.xp.labels.is_empty() or not game.approved or game.flow_tier!=1:
		fail("Invalid state after the first crossing")
		return
	if render: print("CAPTURE PASS ",folder)
	else: print("XP TIMELINE PASS (headless, no images)")
	get_tree().quit()

func fail(reason:String) -> void:
	push_error(reason)
	get_tree().quit(1)

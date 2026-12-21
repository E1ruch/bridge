extends SceneTree

var failures:=0
var count:=0
var slot:=OS.get_temp_dir().path_join("sound_%s.json"%Time.get_ticks_usec())

func check(ok:bool,description:String) -> void:
	count+=1
	if not ok:
		failures+=1
		push_error(description)

func _initialize() -> void:
	call_deferred("run")

func start():
	var game=preload("res://main.gd").new()
	game.save_path=slot
	root.add_child(game)
	return game

func run() -> void:
	var game=start()
	var sound=game.sound
	var menu=game.hud.menu
	await create_timer(.25).timeout
	for id in sound.LOOPS:
		var player:AudioStreamPlayer=sound.players[id]
		check(player.playing and player.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,id+" loop")
		check(player.bus==sound.LOOPS[id] and player.get_playback_position()>0.,id+" playback")
	for id in sound.CUES:
		var player:AudioStreamPlayer=sound.players[id]
		check(player.stream!=null and player.bus!=&"Master" and player.stream.loop_mode==AudioStreamWAV.LOOP_DISABLED,id+" sample")
	menu.choose("settings")
	menu.choose("audio")
	menu.choose("Music-")
	menu.choose("World+")
	menu.choose("vibration")
	check(not sound.vibration and sound.levels.Music==60 and sound.levels.World==70,"menu controls")
	menu.back()
	check(menu.page=="settings","audio back")
	sound.volume("Effects",0)
	sound.cue("coin")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")) and not sound.players.coin.playing,"mute")
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")),"independent mix")
	check(game.new_game(),"new slot")
	game.free()
	game=start()
	sound=game.sound
	check(not sound.vibration and sound.levels=={"Music":60,"World":70,"Effects":0},"preferences after restart")
	sound.volume("Effects",100)
	sound.cue("coin")
	check(sound.players.coin.playing,"unmute")
	sound.cue("fall")
	check(sound.duck>0. and sound.players.fall.playing,"collapse ducks music")
	sound._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(sound.players.valley.stream_paused,"background pause")
	sound._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(not sound.players.valley.stream_paused,"foreground resume")
	await create_timer(.25).timeout
	game.free()
	await create_timer(.2).timeout
	for suffix in ["",".tmp",".bak"]:
		if FileAccess.file_exists(slot+suffix): DirAccess.remove_absolute(slot+suffix)
	print("Audio: %d checks, %d failures"%[count,failures])
	quit(1 if failures>0 else 0)

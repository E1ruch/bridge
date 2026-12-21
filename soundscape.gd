extends Node

const MIX:={"Music":65,"World":65,"Effects":80}
const LOOPS:={"valley":"Music","river":"World","rain":"World","engine":"World","truck":"World"}
# Gain, minimum seconds between repeats, haptic duration in milliseconds.
const CUES:={
	"tap":[.12,.06,0],"coin":[.18,.27,0],"buy":[.24,.15,36],
	"wood":[.35,.07,21],"weld":[.32,.07,24],"joint":[.24,.25,0],
	"horn":[.13,11.,0],"bird":[.045,6.,0],"alert":[.23,1.,0],
	"strain":[.18,5.,0],"snap":[.4,.4,58],"fall":[.68,2.,180],"splash":[.45,1.9,0]
}
var levels:=MIX.duplicate()
var vibration:=true
var players:Dictionary={}
var cooldown:Dictionary={}
var next_bird:=3.
var duck:=0.
var background:=false
var playback_enabled:=true
var last_pulse:=-1000
var rng:=RandomNumberGenerator.new()

func _ready() -> void:
	for bus in MIX: volume(bus,levels[bus])
	if not playback_enabled: return
	for id in LOOPS.keys()+CUES.keys():
		var player:=AudioStreamPlayer.new()
		player.name=id
		player.stream=load("res://assets/audio/"+id+".wav")
		player.bus=LOOPS.get(id,"World" if id in ["horn","bird","joint"] else "Effects")
		player.volume_db=-80.
		add_child(player)
		players[id]=player
		if id in LOOPS: player.play()

func volume(bus:String,value:int) -> void:
	var index:=AudioServer.get_bus_index(bus)
	levels[bus]=clampi(value,0,100)
	AudioServer.set_bus_mute(index,levels[bus]==0)
	AudioServer.set_bus_volume_linear(index,pow(levels[bus]/100.,2))

func snapshot() -> Dictionary:
	return {"levels":levels.duplicate(),"vibration":vibration}

func restore(data:Dictionary) -> void:
	vibration=data.get("vibration",true)
	var saved:Dictionary=data.get("levels",{})
	for bus in MIX: volume(bus,int(saved.get(bus,MIX[bus])))

func pulse(ms:int) -> void:
	if background or not vibration or ms<=0 or not OS.has_feature("mobile"): return
	var now:=Time.get_ticks_msec()
	if now-last_pulse<90 and ms<100: return
	last_pulse=now
	Input.vibrate_handheld(ms)

func cue(id:String) -> void:
	if not playback_enabled or background or cooldown.get(id,0.)>0.: return
	var config:Array=CUES[id]
	cooldown[id]=config[1]
	if id=="fall": duck=2.6
	pulse(config[2])
	var player:AudioStreamPlayer=players[id]
	if levels[player.bus]==0: return
	player.volume_linear=config[0]
	player.pitch_scale=rng.randf_range(.91,1.08) if id in ["wood","weld","bird","strain","joint","horn"] else 1.
	player.play()

func fade(id:String,target:float,weight:float) -> void:
	var player:AudioStreamPlayer=players[id]
	player.volume_linear=lerpf(player.volume_linear,target,weight)

func advance(g,dt:float) -> void:
	if not playback_enabled or background: return
	for id in cooldown: cooldown[id]=maxf(0.,cooldown[id]-dt)
	duck=maxf(0.,duck-dt)
	var title:bool=g.title_scene!=null
	var paused:bool=not title and (g.hud.menu.visible or g.mode in ["shop","map","contracts"])
	var moving:bool=title or (not paused and g.mode=="run")
	var weight:=1.-exp(-dt*4.)
	var world:=.1 if paused else 1.
	fade("valley",(.085 if duck>0. else (.39 if title else (.19 if paused else .31))),weight)
	fade("river",.16*world,weight)
	fade("rain",.26*g.valley.storm_level*world,weight)
	var light:=0.
	var heavy:=0.
	if moving:
		var cars:Array=g.title_scene.cars if title else g.cars
		var kinds:Array=g.title_scene.VEHICLES if title else g.fleet
		for i in cars.size():
			var x:float=cars[i].position.x
			var presence:=1.-smoothstep(3.,16.,absf(x))
			if kinds[i]>=2: heavy=maxf(heavy,presence)
			else: light=maxf(light,presence)
		if not title:
			if g.stress>.87: cue("strain")
			if not g.lesson.active and g.signals.longest()>9.: cue("horn")
	fade("engine",.094*light,weight)
	fade("truck",.15*heavy,weight)
	if not paused:
		next_bird-=dt
		if next_bird<=0. and g.valley.day_level>.65 and g.valley.storm_level<.1:
			cue("bird")
			next_bird=rng.randf_range(12.,28.)

func _notification(what:int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_RESUMED]:
		background=what==NOTIFICATION_APPLICATION_PAUSED
		for player in players.values(): player.stream_paused=background

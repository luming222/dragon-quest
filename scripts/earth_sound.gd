extends Node

var music := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var waves := AudioStreamPlayer.new()
var mill := AudioStreamPlayer3D.new()
var muted := false
var clips := {}
var closing := false
var restore_quit := false

func _ready() -> void:
	add_child(music)
	add_child(wind)
	add_child(waves)
	add_child(mill)
	if AudioServer.get_driver_name()=="Dummy" and not OS.has_feature("movie"):
		return
	restore_quit = get_tree().auto_accept_quit
	get_tree().auto_accept_quit = false
	music.stream = preload("res://assets/earth/sound/pass.wav")
	music.volume_db = -7.
	music.finished.connect(music.play)
	music.play()
	for cue in ["dash","swing","fire","water","earth","hurt","step","guard","clash","select","warning","deny","victory","bell","board_step","ford_step"]:
		clips[cue] = load("res://assets/earth/sound/%s.wav"%cue)
	_loop(wind,preload("res://assets/earth/sound/ridge_wind.wav"))
	_loop(waves,preload("res://assets/earth/sound/lapping.wav"))
	mill.position = preload("res://world/bamboo_creek.gd").HUB
	mill.max_distance = 32.
	mill.unit_size = 6.
	mill.stream = preload("res://assets/earth/sound/mill_turn.wav")
	mill.volume_db = -80.
	mill.finished.connect(mill.play)
	mill.play()

func _loop(node: AudioStreamPlayer, clip: AudioStreamWAV) -> void:
	node.stream = clip
	node.volume_db = -80.
	node.finished.connect(node.play)
	node.play()

func ambience(at: Vector3, shore: float, dt: float, rotation_speed := 0.) -> void:
	if closing or clips.is_empty():
		return
	var high := smoothstep(2.,14.,at.y)
	var river := absf(at.z+40.)
	var water := 1.-smoothstep(1.,18.,minf(shore,river))
	var fade := 1.-exp(-dt*3.)
	mill.volume_linear = rotation_speed*.54
	mill.pitch_scale = maxf(.28,rotation_speed)
	wind.volume_linear = lerpf(wind.volume_linear,.012+.18*high,fade)
	waves.volume_linear = lerpf(waves.volume_linear,.24*water,fade)
	music.volume_db = lerpf(music.volume_db,-7.-4.*maxf(high,water),fade)

func toggle() -> void:
	muted = not muted
	music.stream_paused = muted
	for node in get_children():
		if node==wind or node==waves or node==mill:
			node.stream_paused = muted
		elif node!=music:
			node.queue_free()

func _exit_tree() -> void:
	if restore_quit:
		get_tree().auto_accept_quit = true
	_stop_all()

func _notification(what: int) -> void:
	if what!=NOTIFICATION_WM_CLOSE_REQUEST or not restore_quit or closing:
		return
	closing = true
	_stop_all()
	# Leave time for the audio thread to release its playback references.
	await get_tree().create_timer(.16,true,false,true).timeout
	get_tree().quit()

func _stop_all() -> void:
	for node in get_children():
		node.stop()
		node.stream = null

func play(cue: String, pitch := 0.) -> void:
	if muted or closing or clips.is_empty():
		return
	var player := AudioStreamPlayer.new()
	add_child(player)
	player.volume_db = -3.
	player.stream = clips[cue]
	player.pitch_scale = pitch if pitch>0. else randf_range(.94,1.07)
	player.finished.connect(player.queue_free)
	player.play()

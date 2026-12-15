extends Node

var music := AudioStreamPlayer.new()
var muted := false
var clips := {}
var closing := false
var restore_quit := false

func _ready() -> void:
	add_child(music)
	if AudioServer.get_driver_name()=="Dummy" and not OS.has_feature("movie"):
		return
	restore_quit = get_tree().auto_accept_quit
	get_tree().auto_accept_quit = false
	music.stream = preload("res://assets/earth/sound/pass.wav")
	music.volume_db = -7.
	music.finished.connect(music.play)
	music.play()
	for cue in ["dash","swing","fire","water","earth","hurt","step","guard","clash","select","warning","deny","victory"]:
		clips[cue] = load("res://assets/earth/sound/%s.wav"%cue)

func toggle() -> void:
	muted = not muted
	music.stream_paused = muted
	for node in get_children():
		if node!=music:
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

func play(cue: String) -> void:
	if muted or closing or clips.is_empty():
		return
	var player := AudioStreamPlayer.new()
	add_child(player)
	player.volume_db = -3.
	player.stream = clips[cue]
	player.pitch_scale = randf_range(.94,1.07)
	player.finished.connect(player.queue_free)
	player.play()

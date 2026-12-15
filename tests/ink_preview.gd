extends SceneTree

# Short gameplay capture. Use the live HUD map gesture and wait for an actual windup.
var game

func _initialize() -> void:
	change_scene_to_file("res://scenes/EarthPass.tscn")
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _pointer(p: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = p
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _run() -> void:
	await _frames(105)
	game = current_scene
	game.toggle_portrait()
	for i in 144:
		game.portrait_zoom = smoothstep(19.,59.,i)
		game.orbit(-.013)
		await process_frame
	game.toggle_portrait()
	await _frames(19)
	var rect: Rect2 = game.hud.targets.map.grow(-5.)
	var start: Vector2 = game.hud._map_pos(rect,game.look)
	var end: Vector2 = game.hud._map_pos(rect,game.Terrace.CAMPS[3])
	_pointer(start,true)
	for i in 65:
		var move := InputEventMouseMotion.new()
		move.position = start.lerp(end,smoothstep(0.,64.,i))
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(move)
		Input.flush_buffered_events()
		await process_frame
	_pointer(end,false)
	await _frames(32)
	if not game.survey:
		push_error("No map gesture")
		quit(1)
		return
	game.return_to_hero()
	await _frames(12)
	Input.action_press("move_up")
	for i in 150:
		if game.fighting() and game.player.position.distance_to(game.foes[0].position)<1.95:
			break
		await physics_frame
	Input.action_release("move_up")
	for i in 170:
		if game.foes[0].state==game.foes[0].State.WINDUP and game.foes[0].timer<.115:
			break
		await physics_frame
	Input.action_press("dodge")
	await _frames(2)
	Input.action_release("dodge")
	if game.player.riposte_left<=0.:
		push_error("Missed the perfect dodge")
		quit(1)
		return
	await _frames(14)
	Input.action_press("attack_light")
	await _frames(152)
	Input.action_release("attack_light")
	await _frames(17)
	print("Survey and combat capture: ",game.kills," defeated")
	paused = true
	game.sound._stop_all()
	await _frames(14)
	quit()

extends SceneTree

class TrackingCamera extends Camera3D:
	var model: Node3D
	func _process(_dt: float) -> void:
		var center := model.global_position+Vector3.UP*.98
		position = center+Vector3(.52,.27,4.45)
		look_at(center)

func _initialize() -> void:
	change_scene_to_file("res://scenes/EarthPass.tscn")
	_run.call_deferred()

func _run() -> void:
	await scene_changed
	var game = current_scene
	game.skip_opening()
	# Track a side view first, then return to the normal shoulder camera.
	var hero = game.player
	hero.position = Vector3(-6.2,.91,4.)
	hero.get_node("Model").rotation.y = PI*.5
	var review := TrackingCamera.new()
	review.model = hero.get_node("Model")
	review.fov = 34.
	review.process_priority = 10
	game.add_child(review)
	review.make_current()
	game.hud.hide()
	Input.action_press("walk")
	Input.action_press("move_right")
	for i in 306:
		await process_frame
		if i==183:
			Input.action_release("walk")
		if i==246:
			Input.action_release("move_right")
		if i in [72,90,110,131,195,203,211,219]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/side_%d.png"%i)
	game.hud.show()
	game.cam.make_current()
	review.queue_free()
	hero.position = Vector3(-.87,.91,4.)
	hero.get_node("Model").rotation.y = PI
	game.chase.initialized = false
	var last := Vector2.ZERO
	for frame in 612:
		await process_frame
		var i := frame*.5
		if i<98:
			var pan := smoothstep(13.,44.,i)-smoothstep(47.,92.,i)
			var offset := Vector2(.55,-.1)*pan
			game.chase.turn(offset-last)
			last = offset
		match int(i) if frame%2==0 else -1:
			97: Input.action_press("move_up")
			162: game.cycle_target()
			166: Input.action_release("move_up")
			190: Input.action_press("attack_light")
			256: Input.action_release("attack_light")
		if frame in [82,248,350,402,538]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/run_%d.png"%i)
	game.queue_free()
	for i in 5:
		await process_frame
	quit()

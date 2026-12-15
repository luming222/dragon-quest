extends SceneTree

# Capture normal entry, player-controlled orbit, equipment and return to the pass.
func _initialize() -> void:
	change_scene_to_file("res://scenes/EarthPass.tscn")
	_run.call_deferred()

func _run() -> void:
	await scene_changed
	var game = current_scene
	for i in 394:
		await process_frame
		match i:
			33: game.toggle_portrait()
			116: game.select_weapon(1)
			174: game.select_weapon(2)
			225: game.select_weapon(0)
			262: game.toggle_portrait()
			281: Input.action_press("move_up")
			310: Input.action_release("move_up")
			315: Input.action_press("attack_light")
			374: Input.action_release("attack_light")
		if game.portrait:
			game.portrait_zoom = smoothstep(49.,91.,i)
			game.orbit(.005 if i<67 else (-.023 if i<110 else (.009 if i<224 else -.012)))
		if i in [21,96,132,188,259,310,343]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/style_%d.png"%i)
	game.sound._stop_all()
	game.queue_free()
	for i in 5:
		await process_frame
	quit()

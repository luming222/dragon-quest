extends SceneTree

# A repeatable turntable in the actual pass, sharing the same camera for each revision.
func _initialize() -> void:
	change_scene_to_file("res://scenes/EarthPass.tscn")
	_run.call_deferred()

func _run() -> void:
	await scene_changed
	var game = current_scene
	var hero = game.player
	game.skip_opening()
	for i in 10:
		await physics_frame
	game.toggle_portrait()
	game.hud.hide()
	var args := OS.get_cmdline_user_args()
	var tag := "walker" if args.is_empty() else args[0]
	for shot in [["front",.09,0,0],["side",1.54,0,0],["back",3.56,0,0],
			["face",.48,1,0],["profile",1.41,1,0],["blade",.41,0,0],
			["lance",.41,0,1],["maul",.41,0,2]]:
		game.select_weapon(shot[3])
		hero.pose.animate(0.,0.,1.)
		var close: bool = shot[2]==1
		var focus: Vector3 = hero.position+Vector3.UP*(.90 if close else .165)
		if shot[3]==1:
			focus.y += .12
		var axis := Vector3(sin(shot[1]),.026,-cos(shot[1])).normalized()
		game.cam.fov = 29.
		game.cam.position = focus+axis*(1.04 if close else (5.32 if shot[3]==1 else 4.72))
		game.cam.look_at(focus)
		game.road.fill.position = focus+axis*.86+Vector3.UP*.61+axis.cross(Vector3.UP)*.92
		game.lens.dof_blur_far_distance = game.cam.position.distance_to(focus)+.58
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := "res://.godot/%s_%s.png"%[tag,shot[0]]
		if root.get_texture().get_image().save_png(path)!=OK:
			push_error("Cannot save "+path)
			quit(1)
			return
	game.toggle_portrait()
	game.queue_free()
	await process_frame
	await process_frame
	quit()

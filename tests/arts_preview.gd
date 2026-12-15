extends SceneTree

func _initialize() -> void:
	change_scene_to_file("res://scenes/EarthPass.tscn")
	_run.call_deferred()

func _run() -> void:
	await scene_changed
	for i in 125:
		await process_frame
	for action in ["attack_light","attack_heavy","skill_1","skill_2","skill_3"]:
		Input.action_press(action)
		for frame in range(38):
			await process_frame
			if frame==1:
				Input.action_release(action)
			if frame==6 or frame==11:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://.godot/%s_%d.png"%[action,frame])
	print("Arts rendered")
	current_scene.sound.queue_free()
	for i in 12:
		await process_frame
	quit()

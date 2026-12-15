extends SceneTree

var game
var hero
var failed := false

func _initialize() -> void:
	change_scene_to_file("res://scenes/EarthPass.tscn")
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(label,": ",ok)
	if not ok:
		failed = true

func frames(n: int) -> void:
	for i in n:
		await process_frame

func snap(tag: String) -> void:
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://.godot/chase_%s.png"%tag)==OK,tag)

func key(code: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func mouse(delta: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.screen_relative = delta
	event.relative = delta
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _run() -> void:
	await scene_changed
	game = current_scene
	hero = game.player
	var cam: Camera3D = game.cam
	game.skip_opening()
	await frames(12)
	await snap("road")
	var feet := cam.unproject_position(hero.position-Vector3.UP*.9)
	var guard := cam.unproject_position(game.camps[0].units[0].position+Vector3.UP)
	var head := cam.unproject_position(hero.position+Vector3.UP*1.1)
	var size := root.get_visible_rect().size
	check(feet.y<size.y*.96 and head.y>size.y*.39 and feet.x<size.x*.49,"shoulder framing")
	check(guard.y<head.y and cam.is_position_in_frustum(Vector3(0,4,-23)),"see road and gate")
	key(KEY_W,true)
	await frames(6)
	key(KEY_W,false)
	check(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"mouse look")
	mouse(Vector2(PI/.006,0))
	await frames(3)
	check(-cam.global_basis.z.x>.96,"mouse orbit")
	key(KEY_ALT,true)
	mouse(Vector2(100,0))
	await frames(2)
	check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and -cam.global_basis.z.x>.96,"cursor release")
	key(KEY_ALT,false)
	var from: Vector3 = hero.position
	key(KEY_W,true)
	await frames(18)
	key(KEY_W,false)
	await frames(8)
	check(hero.position.x>from.x+1. and absf(hero.position.z-from.z)<.4,"camera relative movement")
	game.toggle_bag()
	await frames(2)
	check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"bag cursor")
	game.toggle_bag()
	await frames(2)
	check(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"return to mouse look")
	mouse(Vector2(0,-1200))
	await frames(4)
	check(cam.position.y>=.449,"lower height limit")
	await snap("sky")
	key(KEY_C,true)
	key(KEY_C,false)
	await frames(8)
	check(is_equal_approx(game.chase.pitch,game.chase.REST_PITCH),"recenter")
	var before := cam.transform
	game.toggle_portrait()
	await frames(3)
	game.toggle_portrait()
	check(before.is_equal_approx(cam.transform) and cam.fov==game.chase.PLAY_FOV,"portrait restoration")
	game.inspect_land(Vector3.ZERO)
	game.return_to_hero()
	check(before.is_equal_approx(cam.transform) and cam.fov==game.chase.PLAY_FOV,"survey restoration")
	hero.position = Vector3(-51,.91,-39)
	game.chase.recenter(Vector3.FORWARD)
	await frames(18)
	await snap("bridge")
	hero.position = Vector3(-.4,.91,-9.)
	await frames(12)
	game.chase.recenter(Vector3.BACK)
	await frames(4)
	await snap("rear")
	game.cycle_target()
	await frames(26)
	var target: Vector3 = game.locked_target.position+Vector3.UP
	check(cam.is_position_in_frustum(target) and -cam.basis.z.y<.45,"lock on")
	check(cam.unproject_position(target).x-cam.unproject_position(hero.position).x>size.x*.055,"lock framing")
	await snap("fight")
	game.cycle_target()
	check(game.locked_target==null,"release lock")
	game.hud.touch = true
	await frames(3)
	var finger := InputEventScreenTouch.new()
	finger.position = size*Vector2(.62,.4)
	finger.index = 2
	finger.pressed = true
	game.hud._input(finger)
	var drag := InputEventScreenDrag.new()
	drag.index = 2
	drag.position = finger.position
	drag.relative = Vector2(80,14)
	var yaw: float = game.chase.yaw
	game.hud._input(drag)
	finger.pressed = false
	game.hud._input(finger)
	check(absf(angle_difference(yaw,game.chase.yaw))>.2 and game.hud.view_pointer==-1,"touch look and release")
	game.queue_free()
	await frames(4)
	quit(1 if failed else 0)

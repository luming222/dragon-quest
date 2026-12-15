extends SceneTree

var failed := false
var hero
var game

func _initialize() -> void:
	change_scene_to_file("res://scenes/EarthPass.tscn")
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(label,": ",ok)
	failed = failed or not ok

func correlation(points: Array[Vector2]) -> float:
	var mean := Vector2.ZERO
	for p in points:
		mean += p
	mean /= points.size()
	var sums := Vector2.ZERO
	var product := 0.
	for p in points:
		var centered := p-mean
		sums += centered*centered
		product += centered.x*centered.y
	return product/sqrt(maxf(.000001,sums.x*sums.y))

func evaluate(speed: float, direction: Vector2) -> void:
	var pose = hero.pose
	pose.travel = direction
	var rig: Skeleton3D = pose.rig
	var pairs: Array[Vector2] = []
	var lowest := 5.
	var highest := 0.
	var toes := [Vector3(0,-.09,.195),Vector3(0,-.09,-.085)]
	var count := 0
	var previous := Vector3.ZERO
	var change := 0.
	var slip := 0.
	for tick in 480:
		pose.animate(1./120.,speed,1.)
		if tick<120:
			continue
		if pose.gait.landed:
			count += 1
		for side in ["L","R"]:
			var foot := rig.get_bone_global_pose(rig.find_bone("Boot"+side))
			var hand := rig.get_bone_global_pose(rig.find_bone("Hand"+side))
			pairs.append(Vector2(hand.origin.z,foot.origin.z))
			var floor_y := minf((foot*toes[0]).y,(foot*toes[1]).y)
			lowest = minf(lowest,floor_y)
			highest = maxf(highest,floor_y)
			if side=="L":
				if tick>120:
					var diff := foot.origin-previous
					change = maxf(change,diff.length())
					if pose.gait.phase>.052 and pose.gait.phase<.138:
						var slide := Vector2(diff.x,diff.z)+direction*speed/120.
						slip = maxf(slip,slide.length())
				previous = foot.origin
	var corr := correlation(pairs)
	print("speed %.2f dir %s: correlation %.3f, clearance %.3f..%.3f, contacts %d, max travel %.4f, slide %.4f"%[
		speed,direction,corr,lowest,highest,count,change,slip])
	check(count>4 and count<16 and lowest>-.015 and highest>.045 and change<.17,"continuous steps")
	if direction==Vector2.DOWN:
		check(corr<-.55,"contralateral wrist and ankle")
	check(slip<.012,"stance slip per sample")

func _run() -> void:
	await scene_changed
	game = current_scene
	hero = game.player
	game.skip_opening()
	hero.position = Vector3(-12,.91,4.)
	Input.action_press("move_right")
	var prev := Vector2.ZERO
	var jitter := 0.
	for i in 168:
		await process_frame
		# The HUD updates after the scene camera and before drawing.
		await game.hud.draw
		var root_pixel: Vector2 = game.cam.unproject_position(hero.get_node("Model").global_position)
		if i>100:
			jitter = maxf(jitter,prev.distance_to(root_pixel))
		prev = root_pixel
	print("peak steady tracking delta %.4f px" % jitter)
	check(jitter<.22,"steady tracking at 120 fps")
	check(not game.lens.dof_blur_far_enabled and not root.use_taa,"no temporal or focus blur")
	var walk := InputEventKey.new()
	walk.keycode = KEY_CTRL
	walk.physical_keycode = KEY_CTRL
	walk.pressed = true
	walk.ctrl_pressed = true
	Input.parse_input_event(walk)
	for i in 65:
		await process_frame
	check(absf(hero.motion_speed-1.48)<.05,"walk modifier")
	Input.action_release("move_right")
	var release := walk.duplicate()
	release.pressed = false
	release.ctrl_pressed = false
	Input.parse_input_event(release)
	for i in 95:
		await process_frame
	var phase: float = hero.pose.gait.phase
	for i in 24:
		await process_frame
	check(is_equal_approx(phase,hero.pose.gait.phase),"idle gait clock")
	for speed in [1.48,5.65,8.85]:
		evaluate(speed,Vector2.DOWN)
	for dir in [Vector2.UP,Vector2.LEFT,Vector2.RIGHT]:
		evaluate(5.65,dir)
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)

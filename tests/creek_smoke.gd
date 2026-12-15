extends SceneTree

const Creek = preload("res://world/bamboo_creek.gd")
var game
var hero
var failed := false

func _initialize() -> void:
	change_scene_to_file("res://scenes/EarthPass.tscn")
	_run.call_deferred()

func check(ok: bool,label: String) -> void:
	failed = failed or not ok
	print(label,": ",ok," ",hero.position)

func snap(label: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args():
		return
	for i in 9:
		await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://.godot/creek_%s.png"%label)==OK,label)

func face(direction: Vector3) -> void:
	game.chase.recenter(direction)
	game.chase.pitch = .11
	game.chase.initialized = false
	hero.get_node("Model").rotation.y = atan2(direction.x,direction.z)

func walk_to(point: Vector3) -> void:
	face(point-hero.position)
	Input.action_press("move_up")
	for i in 310:
		await physics_frame
		if Vector2(hero.position.x-point.x,hero.position.z-point.z).length()<.55:
			break
	Input.action_release("move_up")
	for i in 15:
		await physics_frame
	check((hero.position-point).length()<1.7 and hero.is_on_floor(),"walk "+str(point))

func _run() -> void:
	await scene_changed
	game = current_scene
	hero = game.player
	var creek: Node3D = game.road.creek
	game.skip_opening()
	await physics_frame
	game.toggle_map()
	for i in 4:
		await process_frame
	await snap("atlas")
	game.hud._pin(game.hud._map_pos(game.hud.targets.atlas,Creek.WINCH))
	check(not paused and game.waypoint==Creek.WINCH,"pin winch")
	if paused:
		game.toggle_map()
	hero.position = Vector3(-51,.91,29)
	await walk_to(Vector3(-51,.91,24))
	await snap("bridge")
	await walk_to(Vector3(-51,.91,14))
	check(absf(hero.position.y-.91)<.05,"deck not ford")
	check(creek.footfall(hero.position)=="board_step","board audio cue")
	await walk_to(Vector3(-51,.91,4))
	check(not game.fighting() and not game.near_mill(),"open north approach")
	await walk_to(Vector3(-51,.91,24))
	await walk_to(Vector3(-57,.91,23))
	face(Vector3(-.23,0,-1))
	check(game.interact_label()=="开闸" and game.target()==Creek.WINCH,"at winch")
	var before: int = game.journey.bag.dew
	game.interact()
	for i in 100:
		await process_frame
	check(creek.speed>.99 and creek.gate.position.y>1.5 and creek.spray.emitting,"sluice lifted")
	var angle: float = creek.wheel.rotation.z
	game.pause_game()
	for i in 5:
		await process_frame
	check(creek.wheel.rotation.z==angle,"paused shaft")
	game.pause_game()
	await snap("winch")
	for i in 12:
		await process_frame
	check(creek.wheel.rotation.z!=angle,"moving shaft")
	game.interact()
	for i in 92:
		await process_frame
	check(creek.speed==0. and not creek.spray.emitting and game.interact_label()=="开闸","closed sluice")
	game.interact()
	check(game.journey.bag.dew==before+1 and game.journey.shards==5,"no duplicate drops")
	await walk_to(Vector3(-51,.91,24))
	await walk_to(Vector3(-51,.91,20))
	face(Vector3(-.78,0,-.89))
	await snap("mill")
	await walk_to(Vector3(-51,.91,25))
	await walk_to(Vector3(-41,.91,25))
	await walk_to(Vector3(-41,.35,15))
	check(hero.position.y<.55,"feet in shallows")
	check(creek.footfall(hero.position)=="ford_step" and creek.last_step.z>0.,"wading cue and ripple")
	face(Vector3(-1,0,-.16))
	await snap("ford")
	await walk_to(Vector3(-41,.91,5))
	check(hero.position.y>.85,"climb north bank")
	check(creek.footfall(hero.position)=="step","dry ground cue")
	print("FAIL" if failed else "CREEK PASS")
	quit(1 if failed else 0)

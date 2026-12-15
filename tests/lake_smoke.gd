extends SceneTree

var game
var hero
var lake
var failed := false
var capture := false
const ACTIONS := ["move_right","move_left","move_down","move_up"]

func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/EarthPass.tscn")
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	failed = failed or not ok
	print(label,": ",ok)

func snap(label: String) -> void:
	if not capture:
		return
	for i in 7:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "res://.godot/lake_%s.png"%label
	check(root.get_texture().get_image().save_png(path)==OK,label)
	print(label," draw calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func _walk(point: Vector2) -> bool:
	var remaining := 740
	while remaining>0:
		var move := point-Vector2(hero.position.x,hero.position.z)
		if move.length()<.64:
			break
		move = move.normalized().rotated(game.chase.yaw)
		var values := [move.x,-move.x,move.y,-move.y]
		for i in 4:
			if values[i]>.001:
				Input.action_press(ACTIONS[i],values[i])
			else:
				Input.action_release(ACTIONS[i])
		remaining -= 1
		await physics_frame
	for key in ACTIONS:
		Input.action_release(key)
	if remaining<=0:
		print("stuck ",hero.position," to ",point)
		return false
	return true

func _run() -> void:
	await scene_changed
	game = current_scene
	hero = game.player
	lake = game.road.lake
	game.skip_opening()
	await physics_frame
	game.toggle_map()
	for j in 3:
		await process_frame
	game.hud._pin(game.hud.targets.other_shore.get_center())
	await snap("atlas")
	var rect: Rect2 = game.hud.targets.atlas
	game.hud._pin(game.hud._map_pos(rect,Vector3(0,0,140)))
	check(game.map_open and game.waypoint==Vector3.INF,"lake water rejects pin")
	game.hud._pin(game.hud._map_pos(rect,lake.sites[0]))
	check(not paused and game.waypoint==lake.sites[0],"pin south from north")
	if paused:
		game.toggle_map()
	var before: Vector3 = hero.position
	game.inspect_land(lake.sites[0])
	check(game.survey_point.distance_to(lake.sites[0])<.01 and game.cam.position.y>28.,"hill survey")
	game.return_to_hero()
	check(hero.position==before,"survey leaves player in pass")
	game.chase.recenter(Vector3.BACK)
	for z in [49,65,80]:
		check(await _walk(Vector2(0,z)),"south road "+str(z))
		if z==65:
			await snap("gate")
	if failed:
		quit(1)
		return
	var order := [0,2,1]
	for k in 33:
		var a := TAU*k/32.
		var point := Vector2(-54*sin(a),140.-62*cos(a))
		if not await _walk(point):
			check(false,"loop "+str(k))
			break
		if k in [8,16,24]:
			var index: int = order[k/8-1]
			var site: Vector3 = lake.sites[index]
			check(await _walk(Vector2(site.x,site.z)),"approach "+str(index))
			for i in 10:
				await physics_frame
			check(absf(hero.position.y-site.y-.9)<.12,"ground contact "+str(index))
			game.interact()
			var balance: int = game.journey.shards
			game.interact()
			check(game.lit(index) and game.journey.shards==balance,"persistent single reward "+str(index))
			if index==1:
				check(await _walk(Vector2(32,140)),"pier")
				game.chase.recenter(Vector3.LEFT)
				await snap("pier")
				for i in 15:
					await physics_frame
				game.interact()
				check(game.crossing and hero._input_locked,"board")
				game.pause_game()
				var clock: float = game.voyage
				for i in 3:
					await process_frame
				check(game.voyage==clock,"pause aboard")
				game.pause_game()
				for i in 520:
					await physics_frame
					if i==230:
						await snap("boat")
				check(game.on_island and not game.crossing and hero.is_on_floor(),"land on island")
				game.chase.recenter(Vector3.LEFT)
				check(await _walk(Vector2(-1.,151.)),"walk on island")
				await snap("island")
				check(await _walk(Vector2(-6.9,151.)),"enter tower")
				for note in [0,1,0,2]:
					check(await _walk(Vector2(-7.37,game.Terrace.Lake.BELLS[note].z)),"approach bell "+str(note))
					for i in 26:
						await physics_frame
					game.interact()
					if note==1:
						await snap("bells")
				check(game.journey.tower_solved and game.journey.bag.has("citadel_core"),"chime puzzle")
				check(await _walk(Vector2(-6.9,151.)),"leave chamber")
				check(await _walk(Vector2(1.,151.)),"back to mooring")
				game.interact()
				for i in 520:
					await physics_frame
				check(not game.on_island and not hero._input_locked and hero.is_on_floor(),"return ferry")
				check(await _walk(Vector2(53,140)),"return from pier")
		if k==6:
			game.chase.recenter(Vector3(1,0,.78))
			game.chase.pitch = .26
			await snap("ridge")
		if k==15:
			game.chase.recenter(Vector3(1,0,.37))
			await snap("temple")
		if k==22:
			game.chase.recenter(Vector3(.37,0,-1))
			await snap("ferry")
	check(game.light_count()==3 and game.journey.bag.has("core_prism"),"all three bells")
	if not failed:
		check(await _walk(Vector2(0,42)),"return to pass")
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)

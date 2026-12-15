extends SceneTree

# Uses gameplay inputs throughout. No teleport, HP edits or skipping waves.
var game
var hero
var pressed := {}
var snapshots := {}
var phases := {}
var capture := false
var passed := true
var movie := false

func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	movie = "--movie" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/EarthPass.tscn")
	_run.call_deferred()

func _key(code: int, down: bool) -> void:
	if pressed.get(code,false)==down:
		return
	pressed[code] = down
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _tap(code: int) -> void:
	_key(code,true)
	await physics_frame
	await physics_frame
	_key(code,false)
	await physics_frame

func _move(v: Vector3) -> void:
	# The route is in world space; steering keys follow the camera during lock-on.
	v = v.rotated(Vector3.UP,-game.cam.rotation.y).normalized()
	_key(KEY_W,v.z<-.42)
	_key(KEY_S,v.z>.42)
	_key(KEY_A,v.x<-.42)
	_key(KEY_D,v.x>.42)

func _snap(tag: String) -> void:
	if not capture or snapshots.has(tag):
		return
	snapshots[tag] = true
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://.godot/%s.png"%tag)==OK,tag)

func _check(ok: bool, label: String) -> void:
	if not ok:
		passed = false
		push_error(label)

func _run() -> void:
	for i in 23:
		await physics_frame
	_snap("walker")
	for i in (195 if movie else 172):
		await physics_frame
	game = current_scene
	hero = game.player
	_snap("arrival")
	for i in 4:
		await physics_frame
	if movie:
		await _tap(KEY_M)
		for i in 106:
			await physics_frame
		await _tap(KEY_M)
	if not movie:
		await _tap(KEY_ESCAPE)
		var time: float = game.elapsed
		for i in 8:
			await physics_frame
		_check(game.freeze and time==game.elapsed,"pause")
		await _tap(KEY_ESCAPE)
		await _tap(KEY_F)
		_check(hero.parry_left>0. and not hero.combat_manager.can_resonate(hero),"empty parry")
		await _tap(KEY_5)
		_check(hero.current_weapon_index==1,"switch")
		await _tap(KEY_4)
	var previous := ""
	var trail := [Vector3(0,0,-10), Vector3(-4,0,1), Vector3(-10,0,1),
		Vector3(-13,0,-9), Vector3(-51,0,-9), Vector3(-51,0,-28), Vector3(-51,0,-52),
		Vector3(0,0,-52), Vector3(0,0,-68), Vector3(0,0,-100)]
	var leg := 0
	var stamp := 0
	var tracking := 0.
	var chest_open := false
	var bag_seen := false
	var was_locked := false
	for i in 11000:
		await physics_frame
		var label := "%d/%d/%d/%d"%[game.stage,game.state,game.batch,leg]
		if previous!=label:
			print(i," ",label," ",hero.position," hp ",hero.hp," guard ",hero._guard," kills ",game.kills)
			previous = label
			stamp = i
		if i-stamp>1700:
			print("Stuck ",hero.position," / ",game.target()," enemies ",game.foes.size())
			break
		if i%2==1:
			for code in [KEY_1,KEY_2,KEY_3,KEY_F]:
				_key(code,false)
		if not game.fighting() or game.foes.is_empty():
			Input.action_release("attack_light")
			_move(Vector3.ZERO)
		match game.state:
			game.State.EXPLORE:
				if leg==2 and not chest_open and game.nearby_chest()==0:
					await _tap(KEY_E)
					chest_open = game.journey.bag.has("core_pulse")
					_check(chest_open and not game.road.chests.has(0),"exploration reward")
				if game.cleared.size()==2 and not bag_seen:
					await _tap(KEY_B)
					_check(game.bag_open and paused,"inventory opened")
					for j in 5:
						await physics_frame
					_snap("inventory")
					if movie:
						for j in 117:
							await physics_frame
					await _tap(KEY_1)
					await _tap(KEY_H)
					for j in 3:
						await _tap(KEY_RIGHT)
					await _tap(KEY_ENTER)
					for j in 6:
						await physics_frame
					_snap("equipped")
					_check(game.journey.traits[0]==1 and game.journey.bag.edge_proto==2 and game.journey.equipped.charm=="charm_guard","growth and gear")
					if movie:
						for j in 83:
							await physics_frame
					await _tap(KEY_B)
					_check(not game.bag_open and not paused,"inventory closed")
					bag_seen = true
				if hero.position.z< -35. and hero.position.z> -41.:
					_snap("crossing")
				if leg==4 and hero.position.x< -29.:
					_snap("bamboo")
				if leg==7 and hero.position.x< -46.:
					_snap("town")
				var direction: Vector3 = trail[leg]-hero.position
				direction.y = 0.
				if direction.length()<1.1 and leg<trail.size()-1:
					leg += 1
					stamp = i
				else:
					_move(direction)
			game.State.CHOICE:
				_snap("choice%d"%game.question)
				if movie:
					for j in 115:
						await physics_frame
					for down in [0,1,2,0][game.question]:
						await _tap(KEY_DOWN)
						for j in 16:
							await physics_frame
				await _tap([KEY_1,KEY_2,KEY_3,KEY_1][game.question])
			game.State.RESULT:
				break
			game.State.FAREWELL:
				if game.delay<1.1:
					_snap("farewell")
			game.State.ENCOUNTER:
				if game.stage==3 and game.batch==0 and game.delay<2.:
					_snap("entrance")
				if game.foes.is_empty() or game.batch==0:
					continue
				if game.stage==1 and i-stamp==20:
					_snap("river")
				if game.stage==2 and i-stamp==20:
					_snap("guardians")
				var closest := 1000.
				var dir := Vector3.ZERO
				var danger := false
				for unit in game.foes:
					var v: Vector3 = unit.position-hero.position
					v.y = 0.
					if v.length()<closest:
						closest = v.length()
						dir = v
					if unit.kind=="boss":
						phases[unit.phase] = true
					if unit.state==unit.State.WINDUP:
						if unit.timer<.41:
							_snap("wind%d_%d"%[game.stage,unit.phase])
						if unit.timer<.18 and hero.parry_cd<=0. and hero.iframe<=0.:
							danger = true
				if game.stage==1 and game.foes.size()==3 and closest<3.3:
					_snap("wave")
				if not was_locked and game.foes.size()==2:
					await _tap(KEY_TAB)
					_check(game.locked_target==game.foes[0],"target lock")
					await _tap(KEY_TAB)
					await _tap(KEY_TAB)
					was_locked = true
					continue
				if game.stage==3 and i-stamp==25:
					_snap("boss")
				_move(dir if closest>2.1 else Vector3.ZERO)
				if i%2==1:
					continue
				var window: float = hero.combat_manager.time_remaining(hero)
				if window>0.:
					Input.action_release("attack_light")
					_snap("parry%d"%game.stage)
					if window<1.:
						_key(KEY_3,true)
						tracking = game.elapsed+.25
				elif danger:
					Input.action_release("attack_light")
					_key(KEY_F,true)
				elif game.elapsed<tracking:
					if game.elapsed>tracking-.12:
						_snap("counter%d"%game.stage)
				elif game.kills>0 and closest<3.7 and hero.cooldowns[1]<=0 and hero.spirit>=26. and hero.lock_time<=0.:
					_key(KEY_2,true)
				elif game.kills>0:
					Input.action_press("attack_light")
	print("END hp ",hero.hp," clashes ",hero.clashes," counters ",hero.counters," phases ",phases," time ",game.elapsed)
	_check(game.won and game.kills==16 and game.picks==[-1,-1,-1,-1],"victory without blessings")
	_check(game.cleared==[0,1,7] and chest_open and bag_seen and was_locked,"west crossing and free choice")
	_check(hero.clashes>=1 and hero.clashes==hero.counters,"counter")
	_check(phases.size()==3,"boss phases")
	_check(game.journey.level==5 and game.journey.cleared==1 and game.journey.bag.has("citadel_core"),"progress and boss loot")
	_snap("ending")
	if movie:
		for i in 163:
			await physics_frame
		game.sound.queue_free()
		for i in 12:
			await process_frame
		quit(0 if passed else 1)
		return
	for i in 10:
		await physics_frame
	var first_id: int = game.get_instance_id()
	await _tap(KEY_ENTER)
	for i in 10:
		await physics_frame
	_check(current_scene.get_instance_id()!=first_id and current_scene.kills==0 and not paused,"restart")
	current_scene.queue_free()
	for i in 20:
		await process_frame
	print("PASS" if passed else "FAIL")
	quit(0 if passed else 1)

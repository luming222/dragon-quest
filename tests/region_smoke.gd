extends SceneTree

# Position the actor at each test fixture. Movement, attacks and aggro run in physics.
var game
var hero
var failed := false
var capture := false

func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/EarthPass.tscn")
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
	else:
		print("ok ",label)

func _place(p: Vector3) -> void:
	hero.position = p+Vector3.UP*.91
	hero.velocity = Vector3.ZERO

func _snap(tag: String) -> void:
	if not capture:
		return
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://.godot/%s.png"%tag)==OK,tag)

func _run() -> void:
	await _frames(4)
	game = current_scene
	hero = game.player
	game.skip_opening()
	game.toggle_portrait()
	await _frames(14)
	await _snap("portrait")
	var angle: Vector3 = game.cam.position
	game.orbit(.61)
	await _frames(4)
	await _snap("profile")
	_check(paused and angle.distance_to(game.cam.position)>.45,"portrait rotate")
	game.portrait_zoom = 1.
	game.orbit(-1.47)
	await _frames(4)
	await _snap("costume")
	game.orbit(PI)
	await _frames(4)
	await _snap("reverse")
	game.toggle_portrait()
	_check(not paused,"portrait return")
	game.toggle_map()
	await _frames(6)
	await _snap("atlas")
	_check(paused and game.map_open,"atlas pause")
	if capture:
		var view: Rect2 = game.hud.targets.atlas
		var site: Vector3 = game.Terrace.CAMPS[4]
		game.hud._pin(game.hud._map_pos(view,site))
		_check(game.waypoint==site and not paused,"map projection")
	else:
		game.toggle_map()
	var before: Vector3 = hero.position
	game.inspect_land(game.Terrace.CAMPS[3])
	await _frames(5)
	await _snap("survey")
	game.inspect_land(Vector3(200,0,-200))
	_check(paused and game.survey_point==Vector3(82,0,-108) and hero.position==before,"survey clamp")
	game.return_to_hero()
	for weapon in 3:
		hero._apply_weapon(weapon)
		Input.action_press("attack_light")
		var forms := []
		var last := 0
		for i in 215:
			await physics_frame
			if hero.combo_left>0 and hero.step_number!=last:
				last = hero.step_number
				forms.append(hero.pose.strike_kind)
				if last==5:
					break
		Input.action_release("attack_light")
		_check(forms==hero.FORMS[weapon],"combo %d"%weapon)
		await _frames(23)
		if weapon==0:
			await _snap("whirl")
		await _frames(55)
		_check(hero._combo_index==0 and hero.combo_left==0.,"timeout")
		_place(Vector3(-.87,0,4))
	hero._apply_weapon(0)
	Input.action_press("attack_light")
	await _frames(23)
	Input.action_release("attack_light")
	Input.action_press("attack_heavy")
	await _frames(12)
	Input.action_release("attack_heavy")
	_check(hero.heavy_swing and hero.pose.strike_kind==hero.Move.BREAK,"queued branch")
	Input.action_press("dodge")
	await _frames(3)
	Input.action_release("dodge")
	_check(hero.pending_hit<0. and not hero.echo_hit and hero.combo_left==0.,"cancel")
	await _frames(42)
	_place(Vector3(22,0,-26))
	Input.action_press("move_up")
	await _frames(80)
	_check(hero.position.z> -30.,"river barrier")
	for x in game.Terrace.BRIDGES:
		_place(Vector3(x,0,-28))
		await _frames(265)
		_check(hero.position.z< -50. and hero.is_on_floor(),"bridge %d"%x)
	Input.action_release("move_up")
	await _frames(8)
	_place(game.Terrace.VAULT)
	await _frames(3)
	_check(not game.fighting(),"vault sealed")
	for id in [4,6,5,2,3,0,1,7]:
		var center: Vector3 = game.Terrace.CAMPS[id]
		_place(center+Vector3.BACK*4.)
		await _frames(32)
		_check(game.fighting() and game.active==id and game.batch==1,"approach %d"%id)
		if id in [4,6,3]:
			await _snap("outpost%d"%id)
		var unit = game.foes[0]
		unit.receive(11.,1)
		unit._windup(Vector3.BACK,4.)
		_place(center+Vector3.RIGHT*23.)
		await _frames(3)
		_check(not game.fighting() and unit.warning==null and get_nodes_in_group("enemies").is_empty(),"leash")
		_place(center)
		await _frames(3)
		_check(game.foes[0]==unit and unit.hp<unit.maximum and game.kills==0,"same survivors")
		_place(Vector3(0,0,8.9))
		await _frames(3)
	for id in [2,1,0]:
		_place(game.Terrace.MARKS[id]+Vector3.BACK*1.6)
		await _frames(3)
		game.interact()
		_check(game.state==game.State.CHOICE,"optional prayer %d"%id)
		game.choose(0)
		if id==1:
			game.choose(2)
	_check(game.picks==[0,0,2,0] and not game.fighting(),"out of order blessings")
	_place(game.Terrace.CAMPS[0]+Vector3.BACK*2.)
	await _frames(12)
	var guard = game.foes[0]
	guard._windup(Vector3.BACK,2.)
	guard.receive(1.,1,36.)
	_check(guard.exposed<=0 and guard.strain==36.,"strain build")
	guard.receive(1.,1,18.)
	_check(guard.exposed>0 and guard.warning==null and guard.strain==0,"stance break interrupts")
	await _frames(105)
	for early in [true,false]:
		_place(guard.position+Vector3.BACK*1.6)
		guard._windup(Vector3.BACK,1.6)
		guard.timer = .55 if early else .13
		Input.action_press("dodge")
		await _frames(3)
		Input.action_release("dodge")
		if early:
			_check(hero.riposte_left<=0,"early dodge")
			await _frames(42)
			continue
		_check(hero.riposte_left>0,"perfect dodge")
		await _snap("perfect")
		var hp: float = guard.hp
		Input.action_press("attack_light")
		await _frames(3)
		Input.action_release("attack_light")
		await _frames(21)
		_check(hero.pose.strike_kind==hero.Move.RIPOSTE and guard.hp<hp,"buffered riposte")
		await _snap("riposte")
		await _frames(11)
		_check(hero.chain==2 and hero.riposte_left<=0.,"two hits consume window")
	current_scene.queue_free()
	await _frames(12)
	quit(1 if failed else 0)

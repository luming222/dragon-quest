extends SceneTree

var failed := false
var hero
var game

func _initialize() -> void:
	change_scene_to_file("res://scenes/EarthPass.tscn")
	_run.call_deferred()

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _check(ok: bool, label: String) -> void:
	print(label,": ",ok)
	if not ok:
		failed = true

func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _touch(p: Vector2, id: int, active: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = active
	event.index = id
	event.position = root.get_screen_transform()*p - root.get_screen_transform().origin
	_send(event)

func _tap(key: String) -> void:
	var pt: Vector2 = game.hud.targets[key].get_center()
	_touch(pt,1,true)
	await _frames(3)
	_touch(pt,1,false)
	await _frames(4)

func _mouse(button: int, active: bool, p := Vector2(500,255)) -> void:
	var event := InputEventMouseButton.new()
	event.pressed = active
	event.button_index = button
	event.position = root.get_screen_transform()*p - root.get_screen_transform().origin
	_send(event)

func _run() -> void:
	await _frames(20)
	game = current_scene
	hero = game.player
	if "--test-close" in OS.get_cmdline_user_args():
		game.pause_game()
		create_timer(3.,true,false,true).timeout.connect(func(): quit(1))
		root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		return
	_mouse(MOUSE_BUTTON_LEFT,true)
	await _frames(6)
	_check(hero.action_left>0. and not hero.heavy_swing,"light")
	_mouse(MOUSE_BUTTON_LEFT,false)
	await _frames(20)
	_mouse(MOUSE_BUTTON_RIGHT,true)
	await _frames(6)
	_check(hero.action_left>0. and hero.heavy_swing,"heavy")
	_mouse(MOUSE_BUTTON_RIGHT,false)
	await _frames(35)
	var p: Vector2 = game.hud.targets.skill_1.get_center()
	_mouse(MOUSE_BUTTON_LEFT,true,p)
	await _frames(6)
	_mouse(MOUSE_BUTTON_LEFT,false,p)
	_check(hero._guard==21. and hero.spirit<90 and hero.pending_hit<0.,"click skill without stray attack")
	await _tap("pause")
	_check(paused,"touch pause")
	await _tap("choose1")
	_check(game.sound.muted,"mute")
	await _tap("choose0")
	_check(not paused,"resume")
	await _tap("bag")
	_check(game.bag_open and paused,"touch inventory")
	await _tap("item:dew")
	await _tap("use")
	_check(hero.spirit==hero.spirit_max and game.journey.bag.dew==1,"touch potion")
	await _tap("item:edge_proto")
	await _tap("use")
	_check(game.journey.equipped.weapon=="","touch remove")
	await _tap("use")
	_check(game.journey.equipped.weapon=="edge_proto","touch equip")
	await _tap("bag")
	_check(not paused and not game.bag_open,"touch back")
	await _tap("portrait")
	_check(paused and game.portrait,"portrait")
	await _tap("framing")
	await _tap("weapon_2")
	_check(paused and hero.current_weapon_index==1 and hero.pose.hands[1].visible,"inspect spear")
	await _tap("weapon_3")
	_check(paused and hero.current_weapon_index==2 and hero.pose.hands[2].visible,"inspect hammer")
	await _tap("portrait")
	await _tap("cycle_weapon")
	_check(hero.current_weapon_index==0 and hero.pending_hit<0. and game.journey.equipped.weapon=="edge_proto","touch cycle without attack")
	await _tap("map")
	_check(paused and game.map_open,"open atlas")
	var target: Vector3 = game.Terrace.CAMPS[3]
	var pin: Vector2 = game.hud._map_pos(game.hud.targets.atlas,target)
	_touch(pin,1,true)
	await _frames(3)
	_touch(pin,1,false)
	await _frames(4)
	_check(not paused and game.waypoint==target and hero.pending_hit<0.,"tap to mark without striking")
	var tiny: Rect2 = game.hud.targets.map.grow(-5.)
	var start: Vector2 = game.hud._map_pos(tiny,game.look)
	var end: Vector2 = game.hud._map_pos(tiny,target)
	var at: Vector3 = hero.position
	_mouse(MOUSE_BUTTON_LEFT,true,start)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = root.get_screen_transform()*end-root.get_screen_transform().origin
	_send(motion)
	_mouse(MOUSE_BUTTON_LEFT,false,end)
	await _frames(6)
	_check(game.survey and paused and game.survey_point.distance_to(target)<1. and at==hero.position,"drag camera")
	if game.survey:
		await _tap("return")
		_check(not paused and hero.pending_hit<0.,"return without attacking")
		_touch(start,3,true)
		var drag := InputEventScreenDrag.new()
		drag.index = 3
		drag.position = motion.position
		_send(drag)
		_touch(end,3,false)
		await _frames(4)
		_check(game.survey and paused,"touch drag")
		await _tap("mark")
		_check(not paused and game.waypoint.distance_to(target)<1.,"mark survey")
		await _tap("map")
		var atlas: Rect2 = game.hud.targets.atlas
		start = game.hud._map_pos(atlas,game.look)
		end = game.hud._map_pos(atlas,game.Terrace.CAMPS[6])
		_touch(start,4,true)
		drag.index = 4
		drag.position = root.get_screen_transform()*end-root.get_screen_transform().origin
		_send(drag)
		await _frames(3)
		_touch(end,4,false)
		await _frames(4)
		_check(game.survey and game.survey_point.distance_to(game.Terrace.CAMPS[6])<1.,"atlas drag")
		await _tap("return")
	var stick := Vector2(133,game.hud.size.y-132)
	_touch(stick+Vector2(44,-63),0,true)
	await _frames(12)
	await _tap("attack_light")
	_check(hero.action_left>0. and hero.position.z<3.5,"multitouch")
	await _tap("dodge")
	_check(hero.iframe>0. and hero.action_left<=0.,"dodge cancel")
	await _frames(25)
	_touch(stick,0,false)
	await _frames(14)
	_check(not Input.is_action_pressed("move_up") and not Input.is_action_pressed("attack_light"),"touch release")
	_check(game.distance()<2.95,"reach tablet")
	if game.hud.targets.has("interact"):
		await _tap("interact")
		await _tap("choose2")
		_check(game.picks==[2,-1,-1,-1] and not game.fighting(),"optional prayer")
		await _frames(130)
		_check(hero.hp==100. and hero._guard==21.,"initial shield")
		_touch(stick+Vector2(0,-69),0,true)
		await _frames(77)
		_touch(stick,0,false)
		_check(game.fighting(),"proximity")
		for i in 2400:
			await physics_frame
			if game.state==game.State.RESULT:
				break
		_check(hero.hp==0. and not game.won and hero._guard==0.,"defeat")
		await _frames(12)
		await _tap("choose0")
		await _frames(12)
		_check(current_scene.player.hp==100. and current_scene.picks==[-1,-1,-1,-1],"retry")
	else:
		_check(false,"interaction available")
	current_scene.queue_free()
	await _frames(15)
	quit(1 if failed else 0)

extends "res://scripts/player.gd"

const Pose = preload("res://scripts/pose.gd")
const FX = preload("res://combat/earth_fx.gd")
const COSTS := [20.,26.,35.]
const COOLDOWNS := [5.,4.,6.]
const Move = Pose.Move
const FORMS := [
	[Move.SWEEP,Move.RETURN,Move.LUNGE,Move.RISE,Move.WHIRL],
	[Move.LUNGE,Move.SWEEP,Move.RISE,Move.RETURN,Move.LUNGE],
	[Move.RETURN,Move.RISE,Move.SWEEP,Move.WHIRL,Move.BREAK]
]
const NAMES := ["拂柳","回锋","挑月","断流","","","","穿云","旋风","撼山","掠影"]
var riposte_left := 0.
var evaded: CharacterBody3D
var pressed_follow := false
var combo_left := 0.
var step_number := 0
var echo_hit := false
var queued_heavy := false
var resume_delay := 0.
var cooldowns := [0.,0.,0.]
var parry_left := 0.
var parry_cd := 0.
var pose: RefCounted
var action_left := 0.
var action_duration := .3
var pending_hit := -1.
var pending_damage := 0.
var heavy_swing := false
var buffered := 0.
var iframe := 0.
var lock_time := 0.
var counters := 0
var clashes := 0
var chain := 0
var chain_time := 0.
var target_dir := Vector3.FORWARD
var weapon_reach := 2.8
var protection: MeshInstance3D
var advance := Vector3.ZERO
var dash_dir := Vector3.FORWARD
@onready var game = get_parent()
var suit: ShaderMaterial
var previous_position := Vector3.ZERO
var motion_speed := 0.

func _ready() -> void:
	super()
	position = Vector3(-.87,.91,4)
	previous_position = position
	_last_move_dir = Vector3.FORWARD
	suit = Pose.dress($Model)
	pose = Pose.new($Model)
	current_element = Element.EARTH
	spirit = spirit_max
	_apply_weapon(0)
	acceleration = 26.
	dodge_speed = 15.
	clash_window_duration = 1.12
	_floor_offset = .9
	floor_snap_length = .29
	floor_constant_speed = true
	_gravity = 21.
	apply_story_blessing("earth",{"parry_guard":9.,"counter_damage":12.})

func _apply_weapon(index: int) -> void:
	super(index)
	if pose:
		pose.equip(current_weapon_index)

func set_loadout(index: int, rank: int) -> void:
	if current_weapon_index!=index:
		_cancel()
		_apply_weapon(index)
		if is_inside_tree() and get_tree().paused:
			pose.animate(0.,velocity.slide(Vector3.UP).length(),1.)
	suit.set_shader_parameter("resonance",float(rank))

func _physics_process(delta: float) -> void:
	if _defeated or _input_locked:
		return
	if game.opening>0. and (Input.get_vector("move_left","move_right","move_up","move_down")!=Vector2.ZERO or Input.is_action_pressed("attack_light") or Input.is_action_pressed("attack_heavy") or Input.is_action_pressed("dodge")):
		game.skip_opening()
	_regen_spirit(delta)
	_handle_timers(delta)
	action_left = maxf(0.,action_left-delta)
	combo_left = maxf(0.,combo_left-delta)
	riposte_left = maxf(0.,riposte_left-delta)
	if not game.foes.has(evaded) or not game.fighting():
		riposte_left = 0.
	if riposte_left<=0.:
		evaded = null
		pressed_follow = false
	if combo_left<=0.:
		_combo_index = 0
	parry_left = maxf(0.,parry_left-delta)
	parry_cd -= delta
	chain_time -= delta
	if chain_time <= 0.:
		chain = 0
	iframe -= delta
	lock_time -= delta
	for i in range(3):
		cooldowns[i] = maxf(0.,cooldowns[i]-delta)
	move_speed = 5.65
	if Input.is_action_pressed("walk"):
		move_speed = 1.48
	elif not game.fighting() and (Input.is_key_pressed(KEY_SHIFT) or game.hud.stick.length()>.9):
		move_speed = 8.85
	_handle_movement(delta)
	if _dodge_time_left>0.:
		velocity = dash_dir*dodge_speed
		_face(dash_dir)
	advance = advance.move_toward(Vector3.ZERO,delta*28.)
	if pending_hit >= 0.:
		pending_hit -= delta
		if pending_hit < 0.:
			_strike()
	if resume_delay<=0.:
		_controls(delta)
	resume_delay = maxf(0.,resume_delay-delta)
	if action_left>0.:
		velocity.x *= .86
		velocity.z *= .86
		_face(target_dir)
	elif _dodge_time_left<=0. and is_instance_valid(game.locked_target):
		_face(_aim())
	velocity.y -= _gravity*delta
	if is_on_floor():
		_air_jumps_left = max_air_jumps
	velocity += advance
	previous_position = position
	move_and_slide()
	velocity -= advance
	game.keep_inside(self)
	var motion: Vector3 = $Model.basis.inverse()*((position-previous_position)/delta-advance)
	var planar := Vector2(motion.x,motion.z)
	motion_speed = minf(planar.length(),velocity.slide(Vector3.UP).length())
	if motion_speed>.05:
		pose.travel = planar.normalized()

func render_motion(delta: float) -> Vector3:
	# Interpolate the visual root and follow camera together, not the collider.
	var at := position
	if not _input_locked and not _defeated and previous_position.distance_squared_to(position)<1.:
		at = previous_position.lerp(position,Engine.get_physics_interpolation_fraction())
	$Model.position = at-position-Vector3.UP*.9
	if _input_locked or _defeated:
		return at
	var roll := maxf(0.,_dodge_time_left/dodge_duration)
	pose.animate(delta,motion_speed,1.-action_left/action_duration,minf(1.,parry_left*8.),roll)
	if pose.gait.landed and is_on_floor() and roll==0.:
		game.sound.play(game.road.creek.footfall(at))
	suit.set_shader_parameter("motion",pose.flow)
	if is_instance_valid(protection):
		protection.position = at-Vector3.UP*.7
		protection.visible = _guard>0.
	return at

func _controls(delta: float) -> void:
	if Input.is_action_just_pressed("dodge") and _dodge_cooldown_left <= 0.:
		_try_dodge()
		advance = Vector3.ZERO
		dash_dir = _last_move_dir
		iframe = .31
		_cancel()
		# A last-moment dodge must start inside the telegraph, not just near an attacker.
		for unit in game.foes:
			if unit.state!=unit.State.WINDUP or unit.timer>.16:
				continue
			if (position-unit.aim).slide(Vector3.UP).length()>unit.reach:
				continue
			evaded = unit
			riposte_left = 1.14
			game.fx.brush(position,dash_dir,2.1,TAU,1.28,.55,3,Color("213743"),.54,2.38)
			game.fx.burst(position,FX.AQUA)
			game.impact(.086)
			break
		game.fx.arc(position-Vector3.UP*.77,-_last_move_dir,1.6,.63,2.4,FX.AQUA)
		game.fx.brush(position-Vector3.UP*.66,-dash_dir,1.7,2.62,.83,.39,3,Color("63cac0"),.37,.47)
		game.sound.play("dash")
		return
	if riposte_left>0. and Input.is_action_just_pressed("attack_light") and game.hud.can_strike():
		pressed_follow = true
	if _dodge_time_left>0.:
		return
	if riposte_left>0. and (pressed_follow or (Input.is_action_pressed("attack_light") and game.hud.can_strike())):
		_riposte()
		return
	if Input.is_action_just_pressed("jump"):
		_try_jump()
	if Input.is_action_just_pressed("parry") and parry_cd<=0.:
		_cancel()
		parry_left = .38
		parry_cd = .67
		_face(_aim())
		game.fx.arc(position,_aim(),1.15,.29,3.14,FX.OCHRE,.39)
		game.sound.play("guard")
		return
	for i in range(3):
		if Input.is_action_just_pressed("weapon_%d"%(i+1)):
			game.select_weapon(i)
		if Input.is_action_just_pressed("skill_%d"%(i+1)):
			_skill(i)
			return
	if parry_left > 0.:
		return
	buffered -= delta
	if Input.is_action_just_pressed("attack_heavy"):
		buffered = .28
		queued_heavy = true
	elif Input.is_action_just_pressed("attack_light") and game.hud.can_strike() and buffered<=0.:
		buffered = .23
		queued_heavy = false
	if action_left <= 0. and (buffered>0. or (Input.is_action_pressed("attack_light") and game.hud.can_strike())):
		heavy_swing = buffered>0. and queued_heavy
		buffered = 0.
		_start_form()

func _riposte() -> void:
	var diff := (evaded.position-position).slide(Vector3.UP)
	_cancel()
	target_dir = diff.normalized() if diff.length()>.1 else _last_move_dir
	advance = target_dir*clampf((diff.length()-1.4)*6.,0.,21.)
	action_duration = .49
	action_left = action_duration
	combo_left = .87
	_combo_index = 2
	step_number = 2
	pose.strike_kind = Move.RIPOSTE
	heavy_swing = false
	pending_damage = 21.*_run_build.stats.damage_mult
	pending_hit = .155
	echo_hit = true
	iframe = .32
	weapon_reach = 4.22
	game.fx.brush(position,-target_dir,2.85,1.35,1.73,.82,3,Color("17232a"),.34,.54)
	game.sound.play("dash")

func _start_form() -> void:
	riposte_left = 0.
	var route: Array = FORMS[current_weapon_index]
	var branch := heavy_swing and _combo_index>=2
	step_number = _combo_index+1
	var data: Dictionary = _heavy_attack if heavy_swing else _light_combo[mini(_combo_index,2)]
	var kind: int = (Move.BREAK if branch else Move.HEAVY) if heavy_swing else route[_combo_index]
	pose.strike_kind = kind
	_combo_index = 0 if heavy_swing else step_number%route.size()
	var finish := not heavy_swing and step_number==route.size()
	var tempo := 1.32 if finish else (1.18 if kind==Move.WHIRL else 1.)
	action_duration = data.cooldown*tempo/(1.+_run_build.stats.attack_speed)
	action_left = action_duration
	combo_left = action_duration+.41
	pending_hit = action_duration*(.59 if kind==Move.BREAK else (.28 if kind==Move.WHIRL else .41))
	echo_hit = kind==Move.WHIRL or (finish and kind==Move.LUNGE)
	var power := 1.83 if finish else (1.51 if branch else 1.)
	pending_damage = data.damage*_run_build.stats.damage_mult*power*(.58 if echo_hit else 1.)
	target_dir = _aim()
	weapon_reach = [2.85,3.63,2.58][current_weapon_index]
	if kind==Move.LUNGE:
		advance = target_dir*7.7
	elif kind!=Move.BREAK:
		advance = target_dir*(3.2 if step_number%2 else 2.2)
	game.sound.play("dash" if heavy_swing or finish else "swing")

func _cancel() -> void:
	riposte_left = 0.
	pressed_follow = false
	evaded = null
	_combo_index = 0
	combo_left = 0.
	echo_hit = false
	advance = Vector3.ZERO
	buffered = 0.
	pending_hit = -1.
	action_left = 0.
	parry_left = 0.

func _face(dir: Vector3) -> void:
	$Model.rotation.y = lerp_angle($Model.rotation.y,atan2(dir.x,dir.z),.43)

func _aim() -> Vector3:
	if is_instance_valid(game.locked_target):
		var aimed: Vector3 = game.locked_target.position-position
		aimed.y = 0.
		return aimed.normalized()
	var closest := 10.
	var dir := _last_move_dir
	if Input.get_vector("move_left","move_right","move_up","move_down")==Vector2.ZERO:
		dir = -game.cam.global_basis.z.slide(Vector3.UP).normalized()
	var facing := dir
	for enemy in game.foes:
		if enemy.hp<=0.:
			continue
		var offset: Vector3 = enemy.position-position
		offset.y = 0
		var score := offset.length()-.65*offset.normalized().dot(facing)
		if score < closest:
			closest = score
			dir = offset.normalized()
	return dir

func _strike() -> void:
	var kind: int = pose.strike_kind
	var radius := weapon_reach
	var cone := -.14
	match kind:
		Move.RIPOSTE:
			cone = -.36
			advance *= .11
			game.fx.brush(position,target_dir,radius,3.42,1.03,1.21 if echo_hit else -1.21,3,Color("172b34"),.38,1.47)
			game.fx.brush(position,target_dir,radius,3.42,.32,1.21 if echo_hit else -1.21,0,Color("fee4a7"),.38,1.47)
		Move.LUNGE:
			radius += 1.21
			cone = .69
		Move.RISE:
			cone = .24
		Move.WHIRL,Move.BREAK:
			radius += .72
			cone = -1.01
		Move.HEAVY:
			radius += .32
			advance = target_dir*4.6
	if kind!=Move.RIPOSTE:
		game.fx.slash(position,target_dir,radius,kind,heavy_swing)
	var pressure: float = [10.,8.,16.][current_weapon_index]
	if kind in [Move.HEAVY,Move.BREAK]:
		pressure *= 3.6
	elif kind in [Move.RISE,Move.RIPOSTE]:
		pressure *= 1.85
	if _hit(radius,cone,pending_damage,Element.EARTH,pressure):
		_gain_spirit(heavy_swing)
		game.impact(.14 if heavy_swing or step_number==5 else .055)
	if echo_hit:
		echo_hit = false
		pending_hit = action_duration*.31
		target_dir = _aim()

func _hit(radius: float, angle: float, damage: float, element: int, pressure := 0.) -> bool:
	var connected := false
	for enemy in game.foes.duplicate():
		var offset: Vector3 = enemy.position-position
		offset.y = 0.
		if offset.length()>radius+enemy.radius or target_dir.dot(offset.normalized()) < angle:
			continue
		enemy.receive(damage,element,pressure)
		connected = true
	if connected:
		chain += 1
		chain_time = 1.45
	return connected

func _skill(i: int) -> void:
	var empowered: bool = combat_manager.can_resonate(self)
	if not empowered and (cooldowns[i] > 0. or spirit<COSTS[i] or lock_time>0.):
		game.sound.play("deny")
		game.hud.notice("灵力不足" if spirit<COSTS[i] else "调息中")
		return
	_cancel()
	target_dir = _aim()
	_face(target_dir)
	action_duration = [.57,.53,.48][i]
	action_left = action_duration
	pose.strike_kind = 4+i
	current_element = [Element.EARTH,Element.WATER,Element.FIRE][i]
	cooldowns[i] = COOLDOWNS[i]
	if empowered:
		counters += 1
		_apply_resonance(i+1)
		for enemy in game.foes:
			enemy.expose(1.9)
		combat_manager.register_resonance(self)
		game.hud.notice("共鸣  ·  石心外露",1.3)
	else:
		spirit -= COSTS[i]
		_emit_spirit()
	var power: float = (1.+.22*(skills[i+1].level-1))*_run_build.stats.damage_mult
	if empowered:
		power *= 1.9*(1.+_run_build.stats.resonance_bonus)
	if i==0:
		add_shield(21.)
	var radius: float = [4.6,7.,6.][i]
	_hit(radius,.37 if i==2 else -1.1,[19.,23.,48.][i]*power,current_element)
	game.fx.spell(position,target_dir,radius,i,empowered)
	game.impact(.22 if empowered else .115)
	game.sound.play(["earth","water","fire"][i])
	skill_cast.emit(i+1,current_element,skills[i+1].level)

func add_shield(value: float) -> void:
	_guard = minf(_get_guard_cap(),_guard+value)
	_emit_guard()
	if not is_instance_valid(protection):
		protection = game.fx.arc(position,Vector3.FORWARD,.84,.10,TAU,FX.OCHRE,0.)

func incoming(enemy, damage: float) -> void:
	if _defeated or iframe>0.:
		return
	if parry_left>0.:
		parry_left = 0.
		iframe = .39
		clashes += 1
		spirit = minf(spirit_max,spirit+18.)
		_emit_spirit()
		enemy.expose(1.33)
		add_shield(6.+_run_build.stats.parry_guard)
		combat_manager.open_clash_window(self,clash_window_duration)
		game.fx.pulse(position,2.,FX.OCHRE)
		game.sound.play("clash")
		game.impact(.19)
		return
	take_hit(damage)
	pose.stagger = 1.
	iframe = .51
	game.hud.hurt = .42
	game.sound.play("hurt")
	game.impact(.135)
	suit.set_shader_parameter("flash",.8)
	create_tween().tween_method(func(value): suit.set_shader_parameter("flash",value),.8,0.,.17)

func _on_clash_window_ended(actor: Node, success: bool) -> void:
	if actor!=self:
		return
	if success:
		hp = minf(max_hp,hp+_run_build.stats.counter_heal)
		_emit_hp()
		_emit_counter_burst(_run_build.stats.counter_damage)
	else:
		lock_time = spirit_lock_duration
		game.hud.notice("错过共鸣")

func _update_facing(dir: Vector3) -> void:
	if is_instance_valid(game.locked_target) or action_left>0.:
		return
	$Model.rotation.y = lerp_angle($Model.rotation.y,atan2(dir.x,dir.z),.26)

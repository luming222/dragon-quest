extends Node3D

const Terrace = preload("res://world/terrace.gd")
const Chapter = preload("res://world/earth_chapter.gd")
const Guardian = preload("res://scripts/stone_guard.gd")
const Pose = preload("res://scripts/pose.gd")
const HUD = preload("res://ui/pass_hud.gd")
const FX = preload("res://combat/earth_fx.gd")
const Journey = preload("res://scripts/journey.gd")
var journey: RefCounted
var bag_open := false
var locked_target: CharacterBody3D
var potion_cd := 0.
var loot_text := ""
var loot_left := 0.
var loot_since := 0
var combat_center := Vector3.ZERO
var opening := 2.85
@onready var road = $Terrace
enum State { EXPLORE, CHOICE, ENCOUNTER, RESULT, FAREWELL }
const BINDS := {"move_up":KEY_W,"move_left":KEY_A,"move_down":KEY_S,"move_right":KEY_D,
	"interact":KEY_E,"skill_1":KEY_1,"skill_2":KEY_2,"skill_3":KEY_3,"jump":KEY_J,"walk":KEY_CTRL,
	"weapon_1":KEY_4,"weapon_2":KEY_5,"weapon_3":KEY_6,"parry":KEY_F,"dodge":KEY_SPACE}
var state := State.EXPLORE
var stage := 0
var batch := 0
var question := 0
var picks := [-1,-1,-1,-1]
const SEALS := 3
var camps := {}
var cleared := []
var active := -1
var waypoint := Vector3.INF
var map_open := false
var portrait := false
var orbit_angle := .37
var portrait_zoom := 0.
var saved_view := Transform3D.IDENTITY
var survey := false
var survey_point := Vector3.ZERO
var survey_height := 16.
var lens := CameraAttributesPractical.new()
var foes := []
var elapsed := 0.
var kills := 0
var delay := 0.
var shake := 0.
var won := false
var rescued := false
var freeze := false
var chase := preload("res://scripts/chase_camera.gd").new()
var saved_fov := 46.
var fx := FX.new()
var hud := HUD.new()
var sound := preload("res://scripts/earth_sound.gd").new()
var companion: RefCounted
var look := Vector3(0,1.89,.5)
var transition := 0.
var crossing := false
var on_island := false
var voyage := 0.
var notes := 0
var note_delay := 0.
@onready var player = $Player
@onready var cam: Camera3D = $Camera3D
@onready var ming: Node3D = $Ming

func _enter_tree() -> void:
	for action in BINDS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var key := InputEventKey.new()
		key.keycode = BINDS[action]
		if not InputMap.action_has_event(action,key):
			InputMap.action_add_event(action,key)
	for action in ["attack_light","attack_heavy"]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT if action=="attack_light" else MOUSE_BUTTON_RIGHT
		if not InputMap.action_has_event(action,click):
			InputMap.action_add_event(action,click)

func _ready() -> void:
	# Script-driven test runs should never read or write a player's profile.
	journey = Journey.new(player,Journey.PATH if get_tree().get_script()==null else "")
	for i in Terrace.Lake.IDS.size():
		if lit(i):
			road.lake.illuminate(i,true)
	notes = 3 if journey.tower_solved else 0
	road.lake.chord(notes)
	road.creek.set_open(journey.mill_open,true)
	loot_since = journey.level
	Pose.dress(ming,true)
	companion = Pose.new(ming)
	add_child(fx)
	add_child(sound)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.game = self
	layer.add_child(hud)
	cam.position = Vector3(0,4.4,12.5)
	cam.attributes = lens
	lens.dof_blur_amount = .135
	lens.dof_blur_far_transition = 4.
	cam.look_at(look)
	player.died.connect(_fallen)
	$CombatManager.resonance_triggered.connect(func(_a,_e,_n): sound.play("clash"))
	for id in Terrace.CAMPS.size():
		camps[id] = {"wave":0,"units":[]}
		_garrison(id)

func _process(delta: float) -> void:
	opening = maxf(0.,opening-delta)
	road.fill.visible = opening>0.
	potion_cd = maxf(0.,potion_cd-delta)
	note_delay = maxf(0.,note_delay-delta)
	loot_left = maxf(0.,loot_left-delta)
	companion.animate(delta,0.)
	var diff: Vector3 = player.position-ming.position
	ming.rotation.y = lerp_angle(ming.rotation.y,atan2(diff.x,diff.z),minf(1.,delta*4.))
	if crossing:
		_sail(delta)
	var visual: Vector3 = player.render_motion(delta)
	var bank := Vector2(visual.x,visual.z)
	var lake_distance := maxf(0.,Terrace.Lake.radius(bank)-Terrace.Lake.shoreline(bank))
	sound.ambience(visual,minf(lake_distance,Terrace.Creek.distance_to_water(bank)),delta,road.creek.speed)
	_camera(delta,visual)
	road.follow(visual,cam.position,delta)
	transition = maxf(transition-delta,0.)
	if state==State.CHOICE or state==State.RESULT:
		return
	if state==State.FAREWELL:
		player.pose.animate(delta,0.)
		delay -= delta
		if delay<=0.:
			_finish(true)
		return
	elapsed += delta
	if crossing:
		return
	if state==State.EXPLORE:
		if waypoint!=Vector3.INF and player.position.distance_to(waypoint)<3.:
			waypoint = Vector3.INF
		_scout()
	elif fighting() and stage!=3 and player.position.distance_to(combat_center)>21. and not foes.is_empty():
		for unit in foes:
			unit.stand_down()
		foes = []
		locked_target = null
		active = -1
		state = State.EXPLORE
		hud.notice("已脱离战斗")
	if fighting() and (batch==0 or foes.is_empty()):
		delay -= delta
		if delay <= 0.:
			if batch < wave_count():
				if stage==3:
					batch = 1
					player.set_input_locked(false)
				else:
					_garrison(active)
					_engage(active)
			else:
				_complete()

func _camera(delta: float, visual: Vector3) -> void:
	lens.dof_blur_far_enabled = opening>.65 and road.rich
	var battle := fighting() or state==State.RESULT
	if state==State.FAREWELL or won:
		var weight := 1.-exp(-delta*4.5)
		cam.fov = lerpf(cam.fov,46.,weight)
		look = look.lerp(combat_center+Vector3(0,2.1,-8.5),weight)
		cam.position = cam.position.lerp(combat_center+Vector3(0,2.66,10.-(4.-delay)*.63),weight)
		cam.look_at(look)
		return
	if in_intro():
		cam.fov = 46.
		var progress := clampf((3.45-delay)/2.6,0.,1.)
		look = combat_center+Vector3(0,2.42-progress*.56,-3.2)
		cam.position = combat_center+Vector3(2.15-progress,1.2+progress*1.5,2.55+progress*1.7)
		cam.look_at(look)
		return
	if opening>0.:
		var t := 2.85-opening
		var pan := smoothstep(1.07,2.85,t)
		var focus: Vector3 = player.position+Vector3.UP*.858
		var angle := lerpf(.07,.68,smoothstep(0.,1.72,t))
		var blade := Vector3.FORWARD.rotated(Vector3.UP,-lerpf(angle,PI,pan))
		cam.fov = lerpf(46.,chase.PLAY_FOV,pan)
		look = focus.lerp(player.position+Vector3(.54,1.02,0),pan)
		cam.position = look+blade*lerpf(1.16,4.45*cos(chase.REST_PITCH),pan)+Vector3.UP*lerpf(.013,4.45*sin(chase.REST_PITCH),pan)
		lens.dof_blur_far_distance = cam.position.distance_to(focus)+.53+pan*18.
		cam.look_at(look)
		return
	if not freeze and not player._input_locked and not is_instance_valid(locked_target):
		var keys := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
		chase.turn(keys*delta*2.1)
	look = chase.follow(cam,visual,battle,locked_target,delta)
	if on_island and not crossing and visual.x< -2. and absf(visual.z-151.)<4.8:
		# Keep the orbit inside the bell chamber unless looking in through the door.
		var desired := cam.position
		desired.x = maxf(-10.41,desired.x)
		desired.z = clampf(desired.z,146.55,155.45)
		desired.y = clampf(desired.y,2.72,6.26)
		if desired!=cam.position:
			var focus := cam.position-cam.basis.z*chase.distance
			cam.position = desired
			if desired.distance_to(focus)>.1:
				cam.look_at(focus)
	if cam.position.z>Terrace.Lake.START:
		var limit: float = road.lake.ground(cam.position.x,cam.position.z).y+.55
		if cam.position.y<limit:
			var pivot := cam.position-cam.basis.z*chase.distance
			cam.position.y = limit
			cam.look_at(pivot)
	if stage==3 and fighting():
		# The hall is one mesh, so it cannot fade like a roadside prop.
		var inside := cam.position
		inside.x = clampf(inside.x,-8.35,8.35)
		inside.z = maxf(inside.z,-109.2)
		if inside!=cam.position:
			var focus := cam.position-cam.basis.z*chase.distance
			cam.position = inside
			cam.look_at(focus)
	shake = move_toward(shake,0.,delta*1.4)
	cam.h_offset = randf_range(-shake,shake)
	cam.v_offset = randf_range(-shake,shake)

func skip_opening() -> void:
	if opening<=0.:
		return
	opening = 0.
	lens.dof_blur_far_enabled = false
	look = chase.follow(cam,player.position,false,null,0.)

func impact(amount: float) -> void:
	shake = maxf(shake,amount)
	$CombatManager.request_hitstop(clampf(amount*.49,.025,.093),.12)

func keep_inside(actor: CharacterBody3D) -> void:
	var bounds := Terrace.BOUNDS
	if stage==3 and fighting():
		bounds = Rect2(-7.8,-108,15.6,16)
	actor.position.x = clampf(actor.position.x,bounds.position.x,bounds.end.x)
	actor.position.z = clampf(actor.position.z,bounds.position.y,bounds.end.y)
	if actor==player and actor.position.z>Terrace.Lake.START:
		var p := Vector2(actor.position.x,actor.position.z)
		if on_island:
			var offset := (p-Terrace.Lake.ISLAND).limit_length(8.7)
			actor.position.x = Terrace.Lake.ISLAND.x+offset.x
			actor.position.z = Terrace.Lake.ISLAND.y+offset.y
		elif not Terrace.Lake.passable(p):
			if p.x>28. and p.x<42. and absf(p.y-140.)<3.5:
				actor.position.x = maxf(p.x,29.05)
				actor.position.z = clampf(p.y,138.,142.)
				return
			var edge := (p-Terrace.Lake.CENTER)*((Terrace.Lake.shoreline(p)+.01)/maxf(.001,Terrace.Lake.radius(p)))
			if edge.is_zero_approx():
				edge = Vector2(37.51,0.)
			var shore := Terrace.Lake.CENTER+edge
			actor.position.x = shore.x
			actor.position.z = shore.y
	if actor==player and not fighting():
		var away := actor.position-ming.position
		away.y = 0.
		if away.length_squared()<.63:
			actor.position += away.normalized()*(.8-away.length())

func fighting() -> bool:
	return state==State.ENCOUNTER

func next_camp() -> int:
	if cleared.size()>=SEALS:
		return -1
	var best := INF
	var nearest := -1
	for id in camps:
		var d: float = player.position.distance_squared_to(Terrace.CAMPS[id])
		if d<best:
			best = d
			nearest = id
	return nearest

func nearby_mark() -> int:
	for i in Terrace.MARKS.size():
		if picks[[0,1,3][i]]<0 and player.position.distance_to(Terrace.MARKS[i])<2.95:
			return i
	return -1

func lit(i: int) -> bool:
	return journey.beacons.has(Terrace.Lake.IDS[i])

func light_count() -> int:
	var n := 0
	for i in Terrace.Lake.IDS.size():
		if lit(i):
			n += 1
	return n

func next_light() -> int:
	if player.position.z<Terrace.Lake.START:
		return -1
	var best := INF
	var next := -1
	for i in road.lake.sites.size():
		if lit(i):
			continue
		var d: float = player.position.distance_squared_to(road.lake.sites[i])
		if d<best:
			best = d
			next = i
	return next

func nearby_light() -> int:
	var i := next_light()
	return i if i>=0 and player.position.distance_to(road.lake.sites[i])<3. else -1

func dock() -> Vector3:
	return Terrace.Lake.LANDING if on_island else Terrace.Lake.PIER

func at_dock() -> bool:
	return not crossing and player.position.distance_to(dock())<2.95

func nearby_bell() -> int:
	if on_island:
		for i in Terrace.Lake.BELLS.size():
			var p: Vector3 = Terrace.Lake.BELLS[i]
			if absf(p.z-player.position.z)<1.42 and player.position.distance_to(p)<2.97:
				return i
	return -1

func _ring(i: int) -> void:
	if note_delay>0.:
		return
	note_delay = .35
	sound.play("bell",[.8,1.18,1.][i])
	fx.pulse(Terrace.Lake.BELLS[i],1.41,FX.AQUA)
	if journey.tower_solved:
		return
	if i==Terrace.Lake.TUNE[notes]:
		notes += 1
		hud.message_left = 0.
		if notes==3:
			loot(journey.solve_tower())
			hud.notice("三音入定   ·   澄心塔",2.6)
	else:
		notes = 1 if i==Terrace.Lake.TUNE[0] else 0
		hud.notice("余音散了，先听渡口。",1.7)
	road.lake.chord(notes)

func _sail(dt: float) -> void:
	voyage = minf(voyage+dt/8.,1.)
	var deck: Vector3 = road.lake.sail(smoothstep(.13,.87,voyage),on_island)
	var start := dock()
	var finish := Terrace.Lake.PIER if on_island else Terrace.Lake.LANDING
	var seat := start.lerp(deck,smoothstep(0.,.13,voyage)).lerp(finish,smoothstep(.87,1.,voyage))
	var board := clampf(voyage/.13,0.,1.)
	var disembark := clampf((voyage-.87)/.13,0.,1.)
	seat.y += .67*(sin(board*PI)+sin(disembark*PI))
	player.position = seat+Vector3.UP*.91
	player.pose.animate(dt,2.6*(sin(board*PI)+sin(disembark*PI)))
	if voyage>=1.:
		on_island = not on_island
		crossing = false
		player.previous_position = player.position
		player.set_input_locked(false)
		player.resume_delay = .22
		hud.notice("澄心塔" if on_island else "白芦渡",1.7)

func near_mill() -> bool:
	return player.position.distance_to(Terrace.Creek.WINCH+Vector3.UP)<2.85

func target() -> Vector3:
	if near_mill():
		return Terrace.Creek.WINCH
	var bell := nearby_bell()
	if bell>=0:
		return Terrace.Lake.BELLS[bell]
	if on_island and not journey.tower_solved and not at_dock():
		return Terrace.Lake.BELLS[1]
	if at_dock():
		return dock()
	if on_island:
		return dock()
	var chest := nearby_chest()
	if chest>=0:
		return Terrace.CHESTS[chest]
	var mark := nearby_mark()
	if mark>=0:
		return Terrace.MARKS[mark]
	var light := next_light()
	if light>=0 and nearby_light()>=0:
		return road.lake.sites[light]
	if waypoint!=Vector3.INF:
		return waypoint
	if light>=0:
		return road.lake.sites[light]
	if player.position.z>=Terrace.Lake.START and not journey.tower_solved:
		return dock()
	var id := next_camp()
	return Terrace.VAULT if id<0 else Terrace.CAMPS[id]

func toggle_map() -> void:
	if crossing or freeze or portrait or bag_open or not (state==State.EXPLORE or (fighting() and batch>0)):
		return
	skip_opening()
	map_open = not map_open
	hud.south = player.position.z>=Terrace.Lake.START
	get_tree().paused = map_open
	hud.release_controls()
	sound.play("select")

func inspect_land(p: Vector3) -> void:
	if not survey:
		saved_view = cam.transform
		saved_fov = cam.fov
		cam.fov = 46.
		survey = true
		map_open = false
		hud.release_controls()
		get_tree().paused = true
	survey_point = Vector3(clampf(p.x,Terrace.BOUNDS.position.x,Terrace.BOUNDS.end.x),
		0.,clampf(p.z,Terrace.BOUNDS.position.y,Terrace.BOUNDS.end.y))
	survey_point.y = road.lake.ground(survey_point.x,survey_point.z).y
	if not Terrace.Lake.passable(Vector2(survey_point.x,survey_point.z)):
		survey_point.y = .52
	cam.position = survey_point+Vector3(0,survey_height,survey_height*.46)
	cam.look_at(survey_point)
	road.follow(survey_point,cam.position,1.)

func return_to_hero() -> void:
	if not survey:
		return
	survey = false
	cam.transform = saved_view
	cam.fov = saved_fov
	road.follow(player.position,cam.position,1.)
	hud.release_controls()
	get_tree().paused = false

func toggle_portrait() -> void:
	if freeze or map_open or bag_open or state!=State.EXPLORE:
		return
	skip_opening()
	portrait = not portrait
	lens.dof_blur_far_enabled = portrait and road.rich
	get_tree().paused = portrait
	hud.release_controls()
	if portrait:
		saved_view = cam.transform
		saved_fov = cam.fov
		cam.fov = 46.
		orbit_angle = .37
		portrait_zoom = 0.
		road.fill.visible = true
		orbit(0.)
	else:
		road.fill.visible = false
		cam.transform = saved_view
		cam.fov = saved_fov
		road.follow(player.position,cam.position,1.)

func select_weapon(index: int) -> void:
	if journey.switch_weapon(index):
		sound.play("select")
		if portrait:
			orbit(0.)

func orbit(amount: float) -> void:
	orbit_angle = wrapf(orbit_angle+amount,-PI,PI)
	var head: Node3D = player.pose.head
	var pole: bool = player.current_weapon_index==1
	var full: Vector3 = player.position+Vector3.UP*(.285 if pole else .126)
	var center := head.to_global(Vector3(0,.147,.015)).lerp(full,portrait_zoom)
	var axis := head.global_basis.z.slide(Vector3.UP).normalized().rotated(Vector3.UP,orbit_angle)
	cam.position = center+axis*lerpf(.77,3.55 if pole else 2.98,portrait_zoom)+Vector3.UP*.017
	lens.dof_blur_far_distance = cam.position.distance_to(center)+.47
	road.fill.position = center+axis*1.36+Vector3.UP*.68+axis.cross(Vector3.UP)*.74
	cam.look_at(center)
	road.follow(player.position,cam.position,1.)

func nearby_chest() -> int:
	for i in road.chests:
		if player.position.distance_to(Terrace.CHESTS[i])<2.65:
			return i
	return -1

func interact_label() -> String:
	if near_mill():
		return "落闸" if journey.mill_open else "开闸"
	var bell := nearby_bell()
	if bell>=0:
		return "鸣钟 · "+Terrace.Lake.NOTES[bell]
	if at_dock():
		return "乘船返渡" if on_island else ("乘船登岛" if light_count()==3 else "查看渡牌")
	if nearby_light()>=0:
		return "点亮风灯"
	if nearby_chest()>=0:
		return "开箱"
	var i := nearby_mark()
	return ["读碑","垒石","举旗"][i] if i>=0 else ""

func distance() -> float:
	var v: Vector3 = target()-player.position
	v.y = 0.
	return v.length()

func interact() -> void:
	if state!=State.EXPLORE or transition>0. or crossing:
		return
	if near_mill():
		var reward: String = journey.toggle_mill()
		road.creek.set_open(journey.mill_open)
		sound.play("water" if journey.mill_open else "guard",.73)
		hud.notice("竹涧水车重转" if journey.mill_open else "溪闸已落",1.7)
		if not reward.is_empty():
			loot(reward)
		return
	var bell := nearby_bell()
	if bell>=0:
		_ring(bell)
		return
	if at_dock():
		if light_count()<3:
			hud.notice("三处风灯齐明，渡船方行。",2.)
			return
		player._cancel()
		player.velocity = Vector3.ZERO
		player.motion_speed = 0.
		player._dodge_time_left = 0.
		player.set_input_locked(true)
		crossing = true
		voyage = 0.
		var forward := Vector3.RIGHT if on_island else Vector3.LEFT
		player.get_node("Model").rotation.y = atan2(forward.x,forward.z)
		chase.recenter(forward)
		chase.pitch = .28
		chase.yaw -= .69
		hud.release_controls()
		sound.play("bell")
		return
	var light := nearby_light()
	if light>=0:
		var final_light := light_count()+1==Terrace.Lake.IDS.size()
		loot(journey.kindle(Terrace.Lake.IDS[light],final_light))
		road.lake.illuminate(light)
		fx.pulse(road.lake.sites[light],3.,FX.OCHRE)
		sound.play("bell")
		hud.notice("镜湖三灯重明" if final_light else Terrace.Lake.NAMES[light]+"   ·   风灯已燃",2.2)
		return
	if distance()>2.95:
		return
	var chest := nearby_chest()
	if chest>=0:
		loot(journey.cache(chest%3))
		sound.play("select")
		fx.pulse(Terrace.CHESTS[chest],1.8,FX.OCHRE)
		var prop: Node3D = road.chests[chest]
		road.chests.erase(chest)
		var tween := prop.create_tween()
		tween.tween_property(prop,"scale",Vector3.ONE*.01,.34)
		tween.tween_callback(prop.queue_free)
	else:
		var i := nearby_mark()
		if i>=0:
			_ask([0,1,3][i])

func loot(label: String) -> void:
	loot_text = label
	loot_left = 2.4

func wave_count() -> int:
	return 1 if stage==3 else Chapter.OUTPOSTS[active].waves.size()

func defeated(unit) -> void:
	kills += 1
	foes.erase(unit)
	if unit==locked_target:
		locked_target = null
	var last: bool = foes.is_empty() and batch==wave_count()
	loot(journey.reward(unit.kind,last,stage))
	if journey.level>loot_since:
		loot_since = journey.level
		sound.play("select")
		fx.pulse(player.position,2.35,FX.AQUA)

func toggle_bag() -> void:
	if freeze or map_open or not (state==State.EXPLORE or (fighting() and batch>0)):
		return
	bag_open = not bag_open
	get_tree().paused = bag_open
	if bag_open:
		hud.open_inventory()
	sound.play("select")

func drink(id: String) -> bool:
	if potion_cd>0. or not journey.use(id):
		return false
	potion_cd = 3.
	fx.pulse(player.position,1.6,FX.AQUA)
	sound.play("water")
	return true

func cycle_target() -> void:
	if not fighting() or foes.is_empty():
		return
	var next := foes.find(locked_target)+1
	locked_target = null if next>=foes.size() else foes[next]

func _ask(index: int) -> void:
	player.set_input_locked(true)
	player._cancel()
	state = State.CHOICE
	question = index
	hud.focus = 0
	hud.message_left = 0.
	sound.play("select")

func choose(index: int) -> void:
	if state!=State.CHOICE or index<0 or index>2:
		return
	var choice: Array = Chapter.QUESTIONS[question][2][index]
	picks[question] = index
	player.apply_story_blessing("pass_%d"%question,choice[2])
	if question==1:
		_ask(2)
		return
	if question==2:
		if index==0:
			player.add_shield(35.)
		if index==1:
			player.hp = maxf(1.,player.hp-25.)
			player._emit_hp()
	if question==3:
		if index==1:
			player.hp = player.max_hp
			player._emit_hp()
		if index==2:
			player.grant_skill_progress(3)
	sound.play("select")
	road.clear_marker([0,1,1,2][question])
	state = State.EXPLORE
	# Number keys and Space also confirm prayer choices.
	player.resume_delay = .04
	player.set_input_locked(false)
	hud.notice("获得祈愿   ·   "+choice[0])

func _garrison(id: int) -> void:
	var camp: Dictionary = camps[id]
	var group: Array = Chapter.OUTPOSTS[id].waves[camp.wave]
	for i in group.size():
		var unit := Guardian.new(group[i])
		unit.home = Terrace.CAMPS[id]+Vector3((i-(group.size()-1)*.5)*3.42,0,-1.)
		unit.position = unit.home
		unit.attack_delay = .65+.35*i
		add_child(unit)
		camp.units.append(unit)
		if id==active:
			fx.pulse(unit.position,1.4,FX.OCHRE)
	camp.wave += 1

func _scout() -> void:
	if cleared.size()>=SEALS and player.position.distance_to(Terrace.VAULT)<8.:
		_boss()
		return
	for id in camps:
		if player.position.distance_squared_to(Terrace.CAMPS[id])>225.:
			continue
		for unit in camps[id].units:
			if player.position.distance_squared_to(unit.position)<100.:
				_engage(id)
				return

func _engage(id: int) -> void:
	var camp: Dictionary = camps[id]
	state = State.ENCOUNTER
	active = id
	stage = Chapter.OUTPOSTS[id].tier
	combat_center = Terrace.CAMPS[id]
	foes = camp.units
	batch = camp.wave
	delay = .82
	hud.message_left = 0.
	for unit in foes:
		unit.add_to_group("enemies")
	if waypoint!=Vector3.INF and waypoint.distance_to(combat_center)<5.:
		waypoint = Vector3.INF
	sound.play("warning")

func _boss() -> void:
	state = State.ENCOUNTER
	stage = 3
	transition = .29
	delay = 3.45
	batch = 0
	player._cancel()
	player._dodge_time_left = 0.
	player.set_input_locked(true)
	player.velocity = Vector3.ZERO
	combat_center = Terrace.VAULT
	player._last_move_dir = Vector3.FORWARD
	chase.recenter(Vector3.FORWARD)
	chase.initialized = false
	player.get_node("Model").rotation.y = PI
	player.pose.animate(0.,0.)
	road.boss_light()
	ming.position = combat_center+Vector3(6.9,0,1.1)
	var boss := Guardian.new("boss")
	boss.position = combat_center+Vector3(0,0,-3.2)
	boss.attack_delay = .8
	add_child(boss)
	boss.add_to_group("enemies")
	foes.append(boss)
	if picks[2]==1:
		player.apply_story_blessing("debt",{"damage_mult":.55})
	var echo: String = Chapter.ECHO[picks[1]] if picks[1]>=0 else "山门已醒，守关人来了。"
	hud.notice("明    "+echo,2.65)
	fx.pulse(player.position,2.4,FX.OCHRE)
	sound.play("earth")

func _complete() -> void:
	player._cancel()
	player.chain = 0
	player.chain_time = 0.
	if stage==3:
		state = State.FAREWELL
		delay = 4.
		player.set_input_locked(true)
		player.position = combat_center+Vector3(-1.26,.91,1.)
		player.get_node("Model").rotation.y = PI
		player.pose.animate(0.,0.)
		if is_instance_valid(player.protection):
			player.protection.hide()
		ming.position = combat_center+Vector3(1.14,0,-.25)
		$Terrace.open_gate()
		fx.pulse(combat_center+Vector3(0,0,-10.),4.,FX.OCHRE)
		sound.play("earth")
		hud.notice("明    "+Chapter.FAREWELL[maxi(0,picks[2])],4.)
		return
	cleared.append(active)
	camps.erase(active)
	active = -1
	locked_target = null
	state = State.EXPLORE
	player.hp = minf(player.max_hp,player.hp+30.)
	player.spirit = player.spirit_max
	player._emit_spirit()
	player._emit_hp()
	hud.notice("三印已齐   ·   负岳殿现世" if cleared.size()==SEALS else "据点肃清   ·   %d / %d"%[cleared.size(),Terrace.CAMPS.size()],2.4)
	sound.play("select")

func _fallen() -> void:
	if stage==3 and picks[2]==2 and not rescued:
		rescued = true
		player._defeated = false
		player.hp = 48.
		player._emit_hp()
		player.add_shield(32.)
		fx.pulse(player.position,5.,FX.AQUA)
		hud.notice("明    这一次，换我替你接住。",2.)
		return
	_finish(false)

func _finish(success: bool) -> void:
	state = State.RESULT
	won = success
	player.set_input_locked(true)
	sound.play("victory" if success else "deny")
	hud.focus = 0

func in_intro() -> bool:
	return fighting() and stage==3 and batch==0 and delay>.85

func pause_game() -> void:
	if state==State.RESULT:
		return
	freeze = not freeze
	get_tree().paused = freeze
	hud.focus = 0

func restart() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.
	get_tree().reload_current_scene.call_deferred()

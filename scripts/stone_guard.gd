extends CharacterBody3D

const Pose = preload("res://scripts/pose.gd")
const FX = preload("res://combat/earth_fx.gd")
const Terrace = preload("res://world/terrace.gd")
const KINDS := {
	"melee":[.63,78.,11.,2.12,Color.WHITE],
	"ranged":[.57,62.,12.,1.75,Color("81d3ff")],
	"charger":[.82,168.,17.,3.13,Color("ff9671")],
	"boss":[1.26,1100.,26.,2.34,Color.WHITE]
}
enum State { SEEK, WINDUP, RECOVER, DOWN }
var state := State.SEEK
var kind: String
var hp: float
var maximum: float
var radius: float
var phase := 1
var exposed := 0.
var slow := 0.
var burning := 0.
var timer := 0.
var attack_delay := 0.
var duration := 0.
var aim := Vector3.ZERO
var reach := 0.
var move := 0
var pattern := 0
var damage: float
var pace: float
var model: Node3D
var armor: ShaderMaterial
var pose: RefCounted
var warning: MeshInstance3D
var fill: MeshInstance3D
var core: MeshInstance3D
var flash := 0.
var shove := Vector3.ZERO
var rock: Node3D
var home := Vector3.ZERO
var strain := 0.
var strain_wait := 0.
var strain_cap := 50.
@onready var game = get_parent()
@onready var hero = game.get_node("Player")

func _init(role: String) -> void:
	kind = role
	var info: Array = KINDS[role]
	radius = info[0]*.75
	maximum = info[1]
	hp = maximum
	damage = info[2]
	pace = info[3]
	strain_cap = {"melee":50.,"ranged":40.,"charger":87.,"boss":165.}[role]
	var scene := preload("res://assets/earth/sovereign.glb") if role=="boss" else preload("res://assets/earth/guardian.glb")
	model = scene.instantiate()
	add_child(model)
	model.scale *= info[0]
	armor = Terrace.finish_model(model,.34,info[4])
	pose = Pose.new(model)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = info[0]*2.48
	collision.name = "CollisionShape3D"
	collision.shape = capsule
	collision.position.y = capsule.height*.5
	add_child(collision)

func stand_down() -> void:
	_clear_warning()
	if is_in_group("enemies"):
		remove_from_group("enemies")
	state = State.SEEK
	shove = Vector3.ZERO
	burning = 0.
	strain = 0.
	exposed = 0.
	slow = 0.
	attack_delay = .65
	flash = 0.
	armor.set_shader_parameter("flash",0.)
	if core:
		core.hide()
	position = home

func _physics_process(delta: float) -> void:
	if state==State.DOWN:
		return
	if not is_in_group("enemies"):
		if game.state==game.State.EXPLORE and hero.position.distance_squared_to(home)<900.:
			var t: float = game.elapsed*.63+home.x
			position = home+Vector3(.81*sin(t),0,1.58*cos(t))
			model.rotation.y = atan2(.81*cos(t),-1.58*sin(t))
			pose.animate(delta,.86)
		return
	if not game.fighting():
		return
	if game.batch==0:
		pose.animate(delta,0.,0.,clampf(game.delay-.8,0.,1.)*.87)
		return
	exposed = maxf(0.,exposed-delta)
	strain_wait -= delta
	if strain_wait<=0.:
		strain = maxf(0.,strain-delta*strain_cap*.27)
	slow -= delta
	flash = maxf(0.,flash-delta*8.)
	armor.set_shader_parameter("flash",flash+(.18 if burning>0. else 0.))
	if core:
		core.visible = exposed>0.
	if burning>0.:
		burning -= delta
		hp -= 5.*delta
		if hp<=0.:
			_die()
			return
	if kind=="boss":
		var next := 3 if hp<=maximum*.33 else (2 if hp<=maximum*.66 else 1)
		if phase!=next:
			phase = next
			game.hud.notice("山甲凝结  ·  招架破势" if phase==2 else "地脉震荡  ·  连环重压",2.)
			game.fx.pulse(position,3.5,FX.VERMILION)
			game.sound.play("earth")
	var towards: Vector3 = hero.position-position
	towards.y = 0.
	var distance := towards.length()
	var dir := towards.normalized()
	timer -= delta
	attack_delay -= delta
	velocity = shove
	shove = shove.move_toward(Vector3.ZERO,28.*delta)
	var swing := 0.
	match state:
		State.SEEK:
			model.rotation.y = lerp_angle(model.rotation.y,atan2(dir.x,dir.z),.14)
			var ranged := kind=="ranged"
			var limit := 8. if ranged or kind=="charger" or kind=="boss" else 2.42
			if distance<=limit and attack_delay<=0.:
				_windup(dir,distance)
			elif distance>(5. if ranged else 1.7):
				velocity += dir*pace*(.42 if slow>0. else 1.)
				if is_on_wall():
					velocity += dir.cross(Vector3.UP)*pace*.88
		State.WINDUP:
			var progress := clampf(1.-timer/duration,0.,1.)
			fill.scale = Vector3.ONE*maxf(progress,.01)
			swing = progress*.26
			if move==2 and timer<.23:
				var dash := aim-position
				dash.y = 0.
				velocity = dash/maxf(timer+delta,delta)
			if move==1:
				rock.position.y = .23+5.*pow(1.-progress,.55)
				rock.rotation.y += delta*4.
				rock.rotation.z += delta*2.
			if timer<=0.:
				_resolve()
		State.RECOVER:
			swing = lerpf(.34,1.,1.-clampf(timer/.52,0.,1.))
	move_and_slide()
	position.y = 0.
	game.keep_inside(self)
	pose.animate(delta,velocity.length(),swing,.64 if state==State.WINDUP else 0.)
	if state==State.RECOVER and timer<=0.:
		state = State.SEEK

func _windup(dir: Vector3,distance: float) -> void:
	state = State.WINDUP
	pattern += 1
	move = 0
	if kind=="ranged":
		move = 1
	elif kind=="charger":
		move = 2
	elif kind=="boss":
		move = 2 if distance>4.3 else (pattern%3 if phase>1 else 0)
		if phase==3 and pattern%2==1:
			move = 3
	aim = position
	match move:
		0:
			reach = 4.5 if kind=="boss" else 2.66
		1:
			aim = hero.position
			reach = 2.4 if kind=="boss" else 1.75
		2:
			aim += dir*minf(distance,6.)
			reach = 2.55
		3:
			reach = 7.9
	aim.y = .06
	duration = [.92,1.29,1.03,1.44][move] * (1.-.075*(phase-1))
	timer = duration
	if move==1:
		rock = Terrace.BOULDER.instantiate()
		game.fx.add_child(rock)
		rock.position = aim+Vector3.UP*5.
		rock.scale = Vector3.ONE*reach*.64
	var color := FX.WARN if move!=1 else Color("ed5bfe")
	warning = game.fx.arc(aim,dir,reach,.16,TAU,color,0.)
	fill = game.fx.arc(aim+Vector3.UP*.019,dir,reach,reach,TAU,Color(color,.61),0.)
	fill.scale *= .01
	game.sound.play("warning")

func _resolve() -> void:
	_clear_warning()
	state = State.RECOVER
	timer = .67 if phase<3 else .42
	attack_delay = timer+.79/phase
	if move==1:
		game.fx.burst(aim,FX.VERMILION,24)
	game.fx.pulse(aim,reach,FX.WARN)
	game.sound.play("earth")
	var offset: Vector3 = hero.position-aim
	offset.y = 0
	if offset.length()<=reach:
		hero.incoming(self,damage*(1.+.08*(phase-1)))
	elif move==2:
		expose(1.25)

func expose(seconds: float) -> void:
	if state==State.DOWN:
		return
	_clear_warning()
	strain = 0.
	timer = maxf(seconds,timer)
	state = State.RECOVER
	exposed = seconds
	if not core:
		core = game.fx.arc(position+Vector3.UP*.14,Vector3.FORWARD,radius+.43,.16,TAU,FX.AQUA,0.)
		core.reparent(self)

func _clear_warning() -> void:
	for mark in [warning,fill,rock]:
		if is_instance_valid(mark):
			mark.queue_free()
	warning = null
	fill = null
	rock = null

func take_hit(amount: float,element: int,_source: Vector3) -> void:
	receive(amount,element)

func receive(amount: float, element: int, pressure := 0.) -> void:
	if state==State.DOWN:
		return
	if kind=="charger" or kind=="boss":
		amount *= 1.+hero._run_build.stats.elite_bonus
	if kind=="boss" and phase>1 and exposed<=0.:
		amount *= .30
	if exposed>0.:
		amount *= 1.48
	if element==4:
		slow = 2.7
	elif element==0:
		burning = 2.4
	elif kind!="boss" and state!=State.WINDUP:
		shove = (position-hero.position).normalized()*2.4
		shove.y = 0.
	hp -= amount
	if hp>0. and exposed<=0. and pressure>0.:
		strain_wait = 1.54
		strain += pressure
		if strain>=strain_cap:
			expose(1.62)
			game.fx.pulse(position,radius+1.25,FX.OCHRE)
			game.sound.play("clash")
			game.impact(.135)
	flash = .86
	game.fx.burst(position+Vector3.UP*(radius*1.9),FX.AQUA if exposed>0. else FX.OCHRE)
	game.hud.number(position+Vector3.UP*(radius*3.1),amount,exposed>0.)
	if hp<=0.:
		_die()

func _die() -> void:
	state = State.DOWN
	_clear_warning()
	remove_from_group("enemies")
	$CollisionShape3D.set_deferred("disabled",true)
	game.defeated(self)
	game.fx.burst(position+Vector3.UP,FX.OCHRE,25)
	var tween := create_tween().set_parallel()
	tween.tween_property(model,"position:y",-1.5,.52)
	tween.tween_property(model,"rotation:x",1.32,.52)
	tween.chain().tween_callback(queue_free)

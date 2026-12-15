extends RefCounted

# Orbit around the player's upper body. A positive pitch looks down the road.
const REST_PITCH := .185
const PLAY_FOV := 59.
var yaw := 0.
var pitch := REST_PITCH
var zoom := 0.
var distance := 4.45
var battle_weight := 0.
var anchor := Vector3.ZERO
var initialized := false

func turn(motion: Vector2) -> void:
	yaw = wrapf(yaw-motion.x,-PI,PI)
	pitch = clampf(pitch+motion.y,-.44,.88)

func recenter(facing: Vector3) -> void:
	yaw = atan2(-facing.x,-facing.z)
	pitch = REST_PITCH

func follow(cam: Camera3D, player: Vector3, battle: bool, target: Node3D, dt: float) -> Vector3:
	var snap := not initialized or anchor.distance_squared_to(player)>100.
	initialized = true
	var ease := 1. if snap else 1.-exp(-dt*6.8)
	battle_weight = lerpf(battle_weight,1. if battle else 0.,ease)
	if is_instance_valid(target):
		var to_target := (target.position-player).slide(Vector3.UP)
		if to_target.length_squared()>.09:
			# Keep a little lateral separation even when directly behind the hero.
			var side := atan2(1.22,to_target.length())
			var desired := atan2(-to_target.x,-to_target.z)+minf(side,.68)
			yaw = lerp_angle(yaw,desired,1.-exp(-dt*10.))
		pitch = lerpf(pitch,REST_PITCH,1.-exp(-dt*6.))
	var heading := Basis(Vector3.UP,yaw)
	var tilt := pitch+.115*battle_weight
	var aim := heading*Basis(Vector3.RIGHT,-tilt)
	var reach := (4.45+1.26*battle_weight)*(1.+zoom)
	distance = lerpf(distance,reach,ease)
	var height := minf(1.02-.18*battle_weight,.42*distance-.77)
	var shoulder := .54+.16*battle_weight
	# Follow horizontally with little lag; soften vertical motion over jumps.
	var altitude := lerpf(anchor.y,player.y,1. if snap else 1.-exp(-dt*10.))
	altitude = minf(altitude,player.y+.24)
	anchor = anchor.lerp(player,1. if snap else 1.-exp(-dt*19.))
	anchor.y = altitude
	var pivot := anchor+Vector3.UP*height+heading.x*shoulder
	var at := pivot+aim.z*distance
	if at.y<.45:
		at.y = .45
		aim = Basis.looking_at(pivot-at)
	cam.fov = PLAY_FOV
	cam.transform = Transform3D(aim,at)
	return pivot-heading.z*3.2

extends RefCounted

const DATA = preload("res://assets/earth/steps.tres")
enum { HIP, TILT, ARM_L, ARM_R, FOOT_L, FOOT_R, ROLL, CHANNELS }
var tracks := PackedVector3Array()
var phase := 0.
var weight := 0.
var run := 0.
var sprint := 0.
var side := 0.
var back := 0.
var length := 1.34
var landed := false
var direction := Vector2(0,1)

func _init() -> void:
	tracks.resize(CHANNELS)

func _sample(clip: PackedVector3Array, index: int, t: float) -> Vector3:
	var f := wrapf(t,0.,1.)*(clip.size()/CHANNELS)
	var i := floori(f)*CHANNELS
	return clip[i+index].lerp(clip[(i+CHANNELS)%clip.size()+index],f-floorf(f))

func update(dt: float, motion: Vector2, free: float) -> void:
	var speed := motion.length()
	var ease := 1.-exp(-dt*17.)
	weight = lerpf(weight,smoothstep(.04,.95,speed),ease)
	if speed>.05:
		direction = direction.lerp(motion/speed,1.-exp(-dt*23.))
	run = lerpf(run,smoothstep(1.8,4.3,speed),ease)
	sprint = lerpf(sprint,smoothstep(5.65,8.85,speed),ease)
	side = smoothstep(.15,.94,absf(direction.x))
	back = smoothstep(.05,.82,-direction.y)
	length = lerpf(1.34,2.91+.99*sprint,run)
	var previous := phase
	phase = wrapf(phase+dt*minf(2.35,speed/length)*free,0.,1.)
	landed = speed>.3 and free>.7 and (previous<.5)!=(phase<.5)
	if weight<.0001:
		weight = 0.
		return
	for i in CHANNELS:
		var ahead := _sample(DATA.walk,i,phase).lerp(_sample(DATA.run,i,phase),run)
		if back>0.:
			ahead = ahead.lerp(_sample(DATA.back,i,phase),back)
		if side>0.:
			var mirror := direction.x<0.
			var index := i
			if mirror and i in [ARM_L,ARM_R,FOOT_L,FOOT_R]:
				index = i+1 if i%2==0 else i-1
			var lateral := _sample(DATA.side,index,phase+(.5 if mirror else 0.))
			if mirror:
				match i:
					HIP,FOOT_L,FOOT_R: lateral.x *= -1.
					TILT: lateral *= Vector3(1,-1,-1)
					ROLL: lateral = Vector3(lateral.y,lateral.x,-lateral.z)
			ahead = ahead.lerp(lateral,side)
		tracks[i] = ahead

func apply(pose, free: float) -> void:
	var blend := weight*free
	if blend<.0001:
		return
	var hips := tracks[HIP]
	hips.x *= .84
	hips.z *= .34
	hips.y *= lerpf(1.,.64,side)
	var lean := .045+(.133*run+.087*sprint)*(1.-1.38*back)*(1.-.76*side)
	var tilt := tracks[TILT]*Vector3(.6,.85,.55)+Vector3(lean,0,-direction.x*.07)
	var body: Node3D = pose.body
	var coat: Node3D = pose.coat
	var center := Vector3(hips.x,.958-.032*run+hips.y,hips.z)
	body.position = body.position.lerp(center+Vector3.UP*.036,blend)
	body.rotation = body.rotation.lerp(tilt,blend)
	coat.position = coat.position.lerp(center+Vector3.UP*.026,blend)
	coat.rotation.y = lerpf(coat.rotation.y,-tilt.y*.55,blend)
	var roll := tracks[ROLL]
	_leg(pose.foot_l,pose.shin_l,pose.boot_l,center,-1.,tracks[FOOT_L],roll.x,blend)
	_leg(pose.foot_r,pose.shin_r,pose.boot_r,center,1.,tracks[FOOT_R],roll.y,blend)
	_arm(pose.arm_l,pose.cuff_l,tracks[ARM_L],-1.,tilt.x,blend)
	_arm(pose.arm_r,pose.cuff_r,tracks[ARM_R],1.,tilt.x,blend)

func _arm(arm: Node3D, elbow: Node3D, capture: Vector3, k: float, lean: float, blend: float) -> void:
	# Leave clearance for the sleeves; reduce swing on the occupied side.
	var gain := (1.72+.42*sprint) * (.79 if k>0. else 1.)
	var upper := capture.x*gain+.095+.29*run-lean
	var lower := clampf(-.34-.8*run+capture.y*.65,-1.6,-.12)
	if k>0.:
		lower += .23*run
	var outward := k*(.16+.085*run+.58*capture.z)
	arm.rotation = arm.rotation.lerp(Vector3(upper,-k*.095,outward),blend)
	elbow.rotation = elbow.rotation.lerp(Vector3(lower,0.,-k*.06),blend)

func _leg(thigh: Node3D, shin: Node3D, boot: Node3D, center: Vector3, k: float,
		ankle: Vector3, pitch: float, blend: float) -> void:
	var t := wrapf(phase+(.5 if k>0. else 0.),0.,1.)
	var start := center+Vector3(.096*k,0.,tracks[ROLL].z*k)
	var step := lerpf(.49,.235-.04*sprint,run)
	step = lerpf(step,lerpf(.31,.143,run),side)
	var plant := (1.-smoothstep(step,step+.13,t))+smoothstep(.90,1.,t)
	var clock := t-1. if t>.9 else t
	# Keep the supporting sole stationary as the root moves. Retain the recorded
	# toe-off, swing and heel roll instead of stretching the actor's bones.
	var target := ankle
	target.x = k*maxf(.073,k*ankle.x)
	target.z *= 1.+run*(.54+.23*sprint)
	var line := direction*(step*.5-clock)*length
	var lateral := .106+.21*side
	var ground := Vector2(k*lateral+line.x,line.y-.04*side)
	ground.x = k*maxf(.074,k*ground.x)
	target.x = lerpf(target.x,ground.x,plant)
	target.z = lerpf(target.z,ground.y,plant)
	target.y += maxf(0.,.17*run+.084*sprint)*smoothstep(.035,.16,ankle.y)
	pitch *= lerpf(.8,1.,run)
	if t<step:
		pitch *= 1.-smoothstep(0.,.08,t)*(1.-smoothstep(step-.08,step,t))
	var sole := .09*cos(pitch)+maxf(.195*sin(pitch),-.085*sin(pitch))
	target.y = maxf(sole,.09+target.y*(1.-plant))
	var delta := target-start
	var a := shin.position.length()
	var b := boot.position.length()
	var dist := clampf(delta.length(),absf(a-b)+.001,a+b-.001)
	var knee := acos(clampf((dist*dist-a*a-b*b)/(2.*a*b),-1.,1.))
	var flex := atan2(-delta.z,Vector2(delta.x,delta.y).length())-atan2(b*sin(knee),a+b*cos(knee))
	var hip := Basis(Vector3.BACK,atan2(delta.x,-delta.y))*Basis(Vector3.RIGHT,flex)
	var calf := Basis(Vector3.RIGHT,knee)
	var flat := Basis(Vector3.UP,.085*k)*Basis(Vector3.RIGHT,pitch)
	thigh.position = thigh.position.lerp(start,blend)
	thigh.basis = thigh.basis.slerp(hip,blend)
	shin.basis = shin.basis.slerp(calf,blend)
	boot.basis = boot.basis.slerp((hip*calf).inverse()*flat,blend)

extends RefCounted

enum Move { SWEEP, RETURN, RISE, HEAVY, EARTH, WATER, FIRE, LUNGE, WHIRL, BREAK, RIPOSTE }

var body: Node3D
var arm_l: Node3D
var arm_r: Node3D
var foot_l: Node3D
var foot_r: Node3D
var sash: Node3D
var hands: Array[Node3D]
var time := 0.
var stride := 0.
var gait := preload("res://scripts/gait.gd").new()
var travel := Vector2(0.,1.)
var head: Node3D
var hair: Node3D
var coat: Node3D
var cuff_l: Node3D
var cuff_r: Node3D
var shin_l: Node3D
var shin_r: Node3D
var hand_l: Node3D
var hand_r: Node3D
var boot_l: Node3D
var boot_r: Node3D
var weapon := 0
var flow := 0.
var posture := 0.
var strike_kind := 0
var attack_turn := 0.
var follow := 0.
var stagger := 0.
var rig: Skeleton3D
var joints: Array[Node3D] = []

static func dress(model: Node3D, guide := false) -> ShaderMaterial:
	var suit := ShaderMaterial.new()
	suit.shader = preload("res://shaders/brocade.gdshader")
	suit.set_shader_parameter("silk",preload("res://assets/earth/brocade.png"))
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = suit
		if mesh.name=="Coat":
			mesh.set_instance_shader_parameter("tail",1.)
		elif mesh.name=="Sash" or mesh.name=="Ponytail":
			mesh.set_instance_shader_parameter("tail",2.)
		elif mesh.name in ["Blade","Lance","Maul"]:
			mesh.set_instance_shader_parameter("relic",true)
		if mesh.name=="Head" or mesh.name=="Ponytail":
			mesh.set_instance_shader_parameter("locks",true)
	var face := ShaderMaterial.new()
	face.shader = preload("res://shaders/visage.gdshader")
	face.set_shader_parameter("face",preload("res://assets/earth/visage.png") if guide else preload("res://assets/earth/visage_scan.png"))
	model.get_node("Visage").material_override = face
	model.get_node("Visage").reparent(model.get_node("Head"))
	return suit

func _bind(model: Node3D) -> void:
	# The pose controls are also attachment points. Mirror their local transforms
	# into the skin in parent-first order; legacy actors keep rigid pieces.
	rig = model.get_node_or_null("CostumeRig/Skeleton3D")
	if not rig:
		return
	for i in rig.get_bone_count():
		var joint := Node3D.new()
		joint.name = rig.get_bone_name(i)
		model.add_child(joint)
		joint.transform = rig.get_bone_global_rest(i)
		joints.append(joint)

func _init(model: Node3D) -> void:
	_bind(model)
	body = model.get_node("Torso")
	arm_l = model.get_node("ArmL")
	arm_r = model.get_node("ArmR")
	foot_l = model.get_node("FootL")
	foot_r = model.get_node("FootR")
	sash = model.get_node_or_null("Sash")
	head = model.get_node_or_null("Head")
	if head:
		hair = model.get_node("Ponytail")
		coat = model.get_node("Coat")
		cuff_l = model.get_node("CuffL")
		cuff_r = model.get_node("CuffR")
		shin_l = model.get_node("ShinL")
		shin_r = model.get_node("ShinR")
		for joint in [head,arm_l,arm_r,sash]:
			joint.reparent(body)
		hair.reparent(head)
		head.scale = Vector3(.686,.699,.755)
		head.position.y -= .046
		cuff_l.reparent(arm_l)
		cuff_r.reparent(arm_r)
		shin_l.reparent(foot_l)
		shin_r.reparent(foot_r)
		hand_l = model.get_node("HandL")
		hand_r = model.get_node("HandR")
		boot_l = model.get_node("BootL")
		boot_r = model.get_node("BootR")
		hand_l.reparent(cuff_l)
		hand_r.reparent(cuff_r)
		boot_l.reparent(shin_l)
		boot_r.reparent(shin_r)
	for item in ["Blade","Lance","Maul"]:
		var mesh := model.get_node_or_null(item) as Node3D
		if mesh:
			mesh.reparent(hand_r if head else arm_r)
			hands.append(mesh)

func equip(index: int) -> void:
	weapon = index
	for i in range(hands.size()):
		hands[i].visible = i==index

func animate(delta: float, speed: float, swing := 0., block := 0., roll := 0.) -> void:
	time += delta
	if head:
		_walker(delta,speed,swing,block,roll)
		for i in joints.size():
			rig.set_bone_pose_position(i,joints[i].position)
			rig.set_bone_pose_rotation(i,joints[i].quaternion)
		return
	stride += delta * speed * 2.48
	var run := minf(speed*.28,1.)
	var step := sin(stride)*run
	var breath := sin(time*2.74)
	var lean := .07*run + roll*.46
	var twist := sin(swing*TAU)*.73
	var reach := sin(swing*PI)
	body.rotation = Vector3(lean+reach*.14,step*.16+twist,step*.03)
	body.position.y = (.89 if sash else 1.17)+breath*.014+absf(step)*.045-roll*.22
	foot_l.rotation.x = step*.75+.1
	foot_r.rotation.x = -step*.75-.1
	arm_l.rotation = Vector3(-step*.63-.14-block*1.3+reach*.6,twist,.06-block*.48)
	arm_r.rotation = Vector3(step*.59-.22-block*.79-reach*1.17,twist*1.64,-.18+block*.96+reach*.48)
	if not hands.is_empty():
		arm_r.rotation.z += .39
		for item in hands:
			item.rotation.y = (.82-step*.23)*(1.-reach)-block*.96
	if sash:
		sash.rotation.x = .16*breath-.49*run
		sash.rotation.y = sin(time*4.2)*.26-twist*.54-.4

func _walker(dt: float,speed: float,t: float,guard: float,evade: float) -> void:
	var ease := 1.-exp(-dt*18.)
	flow = lerpf(flow,minf(speed/5.2,1.16),ease)
	posture = lerpf(posture,guard,1.-exp(-dt*29.))
	var breath := sin(time*2.71)
	var dash := sin(PI*evade)
	var ready := smoothstep(.0,.25,t)
	var cut := smoothstep(.21,.56,t)
	var settle := smoothstep(.55,1.,t)
	var reach := (ready-settle)
	var free := (1.-reach)*(1.-posture)*(1.-dash)
	gait.update(dt,travel*speed,free)
	var step := cos(gait.phase*TAU)*flow
	var idle := (1.-clampf(flow,0.,1.))*(1.-reach)*(1.-dash)*(1.-posture)
	var slash := (ready-cut*2.+settle)*(-1. if strike_kind==1 else 1.)
	var lift := 1. if strike_kind in [2,3,6] else .25
	var cast := 1. if strike_kind in [Move.EARTH,Move.WATER,Move.FIRE] else 0.
	var spin := TAU*smoothstep(.12,.86,t) if strike_kind==Move.WHIRL else 0.
	var leap := sin(PI*smoothstep(.03,.62,t)) if strike_kind==Move.BREAK else 0.
	if strike_kind==Move.LUNGE:
		slash *= .32
	attack_turn = lerpf(attack_turn,slash,1.-exp(-dt*37.))
	follow = lerpf(follow,attack_turn,1.-exp(-dt*8.))
	stagger = move_toward(stagger,0.,dt*4.8)
	var crouch := dash*.26+posture*.105+reach*.09+.015*idle
	body.position.y = 1.02+.007*breath-crouch
	body.position.x = -.016*idle
	body.position.z = (.08+.15*lift)*sin(PI*cut)+.27*dash-.12*stagger
	body.rotation = Vector3(.04+flow*.15+dash*.75+reach*.16-.32*stagger,
		attack_turn*.82+posture*.46-.1-.16*idle,-attack_turn*.14+dash*.22+.027*idle)
	var trailing := flow*gait.direction.y
	hair.rotation = Vector3(trailing*.42+.08*breath-.27*reach,sin(time*4.2)*.28+.47*follow+.28,.12*step)
	sash.rotation = Vector3(trailing*.25+.13*sin(time*4.7),sin(time*3.3)*.32-.84*follow+.23,.13*sin(time*4.))
	coat.rotation = Vector3(-.04+.38*trailing+.18*dash,attack_turn*.32-follow*.19-.1*step,.05*step)
	coat.position.y = 1.01-crouch
	coat.position.x = body.position.x
	coat.position.z = body.position.z*.82
	body.rotation.y += spin
	coat.rotation.y += spin
	body.position.y += leap*.55
	coat.position.y += leap*.55
	for k in [-1.,1.]:
		var thigh := foot_l if k<0. else foot_r
		var shin := shin_l if k<0. else shin_r
		thigh.position.y = .984-crouch+leap*.55
		thigh.position.x = k*.096*cos(spin)
		thigh.position.z = body.position.z*.62-k*.096*sin(spin)
		thigh.rotation = Vector3(-crouch*1.7+k*(.12+reach*.35),spin,k*(.093+reach*.18+.35*dash+.01*idle))
		shin.rotation = Vector3(.095+crouch*3.2,0.,0.)
		var ankle := boot_l if k<0. else boot_r
		var leg := thigh.basis*shin.basis
		var flat := leg.inverse()*Basis(Vector3.UP,spin+k*.17)
		ankle.basis = Basis.IDENTITY.slerp(flat,idle)
		var sole := thigh.basis*shin.position+leg*ankle.position
		thigh.position.y = lerpf(thigh.position.y,.09-sole.y,idle)
	arm_l.rotation = Vector3(-.09-posture*.95+reach*.66-cast*reach*1.55,.17-.45*reach,-.135-reach*.69)
	# Rebuild both elbow poses from the current frame. Even zero-delta
	# evaluations must not carry a previous frame's twist into the skin.
	cuff_l.rotation = Vector3(-.31-flow*.43-posture*.63-.07*idle,0.,.08*idle)
	arm_r.rotation = Vector3(-.16-posture*.53-reach*(1.03+lift*.89),attack_turn*.73,.16+posture*.79+reach*.46)
	cuff_r.rotation = Vector3(-.19-flow*.32-posture*.53-.54*reach-.19*idle,attack_turn*.54,.04-.13*idle)
	arm_l.rotation.x += (.37+.032*breath)*idle
	arm_l.rotation.z -= .037*idle
	arm_r.rotation.x += (.23-.018*breath)*idle
	hand_l.rotation = Vector3(.13*idle,.34*idle,-.05*idle)
	hand_r.rotation = Vector3(.15*idle+.29*reach,-.23*idle+attack_turn*.31,-.071*idle)
	gait.apply(self,free)
	head.rotation = Vector3(-body.rotation.x*.72+.036*breath,-angle_difference(spin,body.rotation.y)*.7,-body.rotation.z*.73)
	match strike_kind:
		Move.RIPOSTE:
			var sweep := sin(t*TAU)*reach
			body.rotation.y += sweep*1.78
			body.rotation.z -= .32*sweep
			body.rotation.x += .37*reach
			arm_r.rotation.x -= .63*sweep
			arm_l.rotation.z -= .81*reach
			foot_l.rotation.x -= .47*reach
			hair.rotation.y -= .66*sweep
			sash.rotation.y += .96*sweep
		Move.RETURN:
			body.rotation.z += .31*reach
			arm_r.rotation.z -= reach*.73
		Move.RISE:
			body.rotation.x += (.43-cut*.71)*reach
			arm_r.rotation.x += (1.52-2.42*cut)*reach
			cuff_r.rotation.z -= .62*reach
		Move.HEAVY,Move.BREAK:
			arm_r.rotation.x += (-.96+2.15*cut)*reach
			body.rotation.x += (-.57+.98*cut)*reach
			arm_l.rotation.x -= reach*1.34
			shin_r.rotation.x += leap*1.11
		Move.LUNGE:
			body.rotation.x += .26*reach
			body.rotation.y -= .54*reach
			arm_r.rotation.z -= .66*reach
			cuff_r.rotation.x = lerpf(cuff_r.rotation.x,-1.5+1.43*cut,reach)
			foot_r.rotation.x -= reach*.62
		Move.WHIRL:
			arm_r.rotation.z += .98*reach
			arm_l.rotation.z -= .78*reach
			sash.rotation.y -= 1.2*reach
			hair.rotation.y -= .93*reach
		4:
			arm_l.rotation.x += (.9*cut-1.21*ready)*reach
			arm_r.rotation.z += .98*reach
			body.rotation.x += .32*reach*cut
		5:
			arm_l.rotation.z -= reach*.74
			arm_r.rotation.z += reach*.98
			body.rotation.y += sin(t*TAU)*.83
		6:
			arm_l.rotation.x += reach*.93
			arm_r.rotation.x -= (ready-cut)*.56
			body.rotation.y += attack_turn*.39
	if hands.is_empty():
		arm_r.rotation.x += .21*idle
		cuff_r.rotation.x -= .25*idle
		return
	var angle := Vector3(.35+reach*(.62-lift*.33)+.28*flow,
		(.78-.22*step)*(1.-reach)-posture*1.57+attack_turn*.9,reach*.49)
	if strike_kind==Move.LUNGE:
		angle = angle.lerp(Vector3(1.06,.48,.02),reach)
	elif strike_kind==Move.WHIRL:
		angle.y += reach*1.28
	# Pose the active hand and grip together, including on a paused inspection frame.
	match weapon:
		0:
			angle.y += .39*flow*(1.-reach)
			angle = angle.lerp(Vector3(.656,1.39,.12),idle)
		1:
			arm_r.rotation.x -= .17*idle
			arm_r.rotation.z += .28*idle
			angle = angle.lerp(Vector3(-.25,.35,.19),idle)
		2:
			body.rotation.y -= .08*idle
			arm_r.rotation.z += .16*idle
			cuff_r.rotation.x -= .12*idle
			angle = angle.lerp(Vector3(.95,1.52,.13),idle)
	hands[weapon].rotation = angle

extends SceneTree

# Measure actual skinned joints. One complete turn can be invisible in two stills.
const BONES := ["ArmL","CuffL","ArmR","CuffR"]
var failed := false
var hero
var rig: Skeleton3D

func _initialize() -> void:
	change_scene_to_file("res://scenes/EarthPass.tscn")
	_run.call_deferred()

func _sample() -> Array[Quaternion]:
	var result: Array[Quaternion] = []
	for bone in BONES:
		result.append(rig.get_bone_pose_rotation(rig.find_bone(bone)))
	return result

func _angle(a: Quaternion,b: Quaternion) -> float:
	var change := a.inverse()*b
	return 2.*atan2(Vector3(change.x,change.y,change.z).length(),absf(change.w))

func _stance() -> void:
	for index in [1,2,0]:
		current_scene.select_weapon(index)
		hero.pose.animate(0.,0.,1.)
		for i in 3:
			var item: Node3D = hero.pose.hands[i]
			if item.visible!=(index==i) or item.get_parent()!=hero.pose.hand_r:
				push_error("Mismatched socket or visibility: "+item.name)
				failed = true
		for name in ["BootL","BootR"]:
			var boot := rig.get_bone_global_pose(rig.find_bone(name))
			if absf(boot.origin.y-.09)>.001 or boot.basis.y.dot(Vector3.UP)<.9999:
				push_error("Unplanted boot: %s at %s"%[name,boot])
				failed = true

func _rest(label: String, count: int) -> void:
	var prev := _sample()
	var total := [0.,0.,0.,0.]
	for i in count:
		await physics_frame
		var current := _sample()
		for j in BONES.size():
			total[j] += _angle(prev[j],current[j])
		prev = current
	for j in BONES.size():
		print("%s %s: %.3f degrees of travel in %d ticks"%[label,BONES[j],rad_to_deg(total[j]),count])
		if total[j]>deg_to_rad(12.)*count/60.:
			push_error("Excessive idle rotation: "+BONES[j])
			failed = true

func _run() -> void:
	await scene_changed
	hero = current_scene.player
	rig = hero.pose.rig
	current_scene.skip_opening()
	await physics_frame
	await physics_frame
	await _rest("spawn",60)
	_stance()
	Input.action_press("move_right")
	for i in 22:
		await physics_frame
	Input.action_release("move_right")
	Input.action_press("attack_light")
	for i in 37:
		await physics_frame
	if hero.combo_left<=0.:
		push_error("Combo not started")
		failed = true
	Input.action_release("attack_light")
	Input.action_press("parry")
	await physics_frame
	await physics_frame
	if hero.parry_left<=0.:
		push_error("Parry not started")
		failed = true
	Input.action_release("parry")
	for i in 72:
		await physics_frame
	await _rest("recovered",120)
	# Re-evaluating the same pose must not accumulate angle, even at zero delta.
	var prev := _sample()
	for i in 17:
		hero.pose.animate(0.,0.,1.)
	var current := _sample()
	for j in BONES.size():
		if _angle(prev[j],current[j])>.0001:
			push_error("Non-idempotent pose: "+BONES[j])
			failed = true
	current_scene.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)

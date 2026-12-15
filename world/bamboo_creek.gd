extends Node3D

const GROVE := Rect2(-82,1,54,28)
const BRIDGE := Vector3(-51,0,14)
const WINCH := Vector3(-57,0,21)
const HUB := Vector3(-59,2.02,12)
const SLUICE := Vector3(-65,0,13)
const WATER := -.15

var wheel: Node3D
var crank: Node3D
var gate: Node3D
var stream := ShaderMaterial.new()
var spray := GPUParticles3D.new()
var opened := false
var lift := 0.
var speed := 0.
var phase := 0.
var clock := 0.
var last_step := Vector3(0,0,-10)

func footfall(at: Vector3) -> String:
	if absf(at.x-BRIDGE.x)<1.85 and absf(at.z-BRIDGE.z)<9.:
		return "board_step"
	if GROVE.has_point(Vector2(at.x,at.z)) and at.y-.9<WATER:
		stream.set_shader_parameter("previous_step",last_step)
		last_step = Vector3(at.x,at.z,clock)
		stream.set_shader_parameter("step_at",last_step)
		return "ford_step"
	return "step"

static func center_z(x: float) -> float:
	var dx := x-BRIDGE.x
	return 14.+1.58*sin(dx*.18)+.92*sin(dx*.35)

static func distance_to_water(p: Vector2) -> float:
	var x := clampf(p.x,-75.,-35.)
	return maxf(0.,p.distance_to(Vector2(x,center_z(x)))-5.1)

static func bed(x: float,z: float) -> float:
	if not GROVE.has_point(Vector2(x,z)):
		return 0.
	var dx := x-clampf(x,-75.,-35.)
	var r := Vector2(dx,z-center_z(x)).length()
	return (-.56+.054*sin(x*1.23+z))*(1.-smoothstep(3.2,6.25,r))

# Keep the terrace on a single metre grid so the ford has no physics seams.
static func terrain(land: MeshInstance3D, size: Vector2i) -> ArrayMesh:
	var grid := PlaneMesh.new()
	grid.size = Vector2(size)
	grid.subdivide_width = size.x-1
	grid.subdivide_depth = size.y-1
	var arrays := grid.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var heights := PackedFloat32Array()
	heights.resize(points.size())
	for i in points.size():
		var p := points[i]+land.position
		var height := bed(p.x,p.z)
		points[i].y = height
		# HeightMapShape3D stores increasing X then increasing Z, independent of mesh winding.
		var cell := Vector2i((Vector2(points[i].x,points[i].z)+grid.size*.5).round())
		heights[cell.y*(size.x+1)+cell.x] = height
		if height<0.:
			normals[i] = Vector3(bed(p.x-1.,p.z)-bed(p.x+1.,p.z),2.,
				bed(p.x,p.z-1.)-bed(p.x,p.z+1.)).normalized()
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := HeightMapShape3D.new()
	shape.map_width = size.x+1
	shape.map_depth = size.y+1
	shape.map_data = heights
	collision.shape = shape
	body.add_child(collision)
	land.add_child(body)
	return mesh

func build(road) -> void:
	var surface := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(54,20)
	plane.subdivide_width = 177
	plane.subdivide_depth = 73
	stream.shader = preload("res://shaders/creek.gdshader")
	stream.set_shader_parameter("grain",road.STONE)
	plane.material = stream
	surface.mesh = plane
	surface.position = Vector3(-55,WATER,14.)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	road._prop(preload("res://assets/earth/bamboo_walk.glb"),BRIDGE+Vector3.UP*.019)
	road._collider(BRIDGE-Vector3.UP*.12,Vector3(3.7,.24,18))
	for s in [-1,1]:
		road._collider(BRIDGE+Vector3(1.73*s,.43,0),Vector3(.17,1.15,16.25))
		for z in [-8,0,8]:
			var p := BRIDGE+Vector3(1.73*s,.019,z)
			var light: Node3D = road._prop(preload("res://assets/earth/bridge_lantern.glb"),p,1.,PI if s<0 else 0.)
			road.occluders[light] = .74
	wheel = road._prop(preload("res://assets/earth/waterwheel.glb"),HUB)
	var frame: Node3D = road._prop(preload("res://assets/earth/mill_frame.glb"),HUB)
	road.occluders[wheel] = 2.39
	road.occluders[frame] = 1.67
	road._collider(HUB,Vector3(4.65,5.22,2.63))
	var winch: Node3D = road._prop(preload("res://assets/earth/sluice.glb"),WINCH)
	crank = winch.find_child("Crank",true,false)
	road.occluders[winch] = 1.1
	road._collider(WINCH+Vector3.UP*1.3,Vector3(2.13,2.75,.69))
	var spillway: Node3D = road._prop(preload("res://assets/earth/spillway.glb"),SLUICE)
	gate = spillway.find_child("Gate",true,false)
	road.occluders[spillway] = 1.88
	road._collider(SLUICE+Vector3.UP,Vector3(.84,3.95,3.87))
	_banks(road)
	_splash()

func _banks(road) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 368
	for s in [-1,1]:
		for i in 49:
			var x := -79.+i+rng.randf_range(-.6,.6)
			if absf(x-BRIDGE.x)<2.8 or absf(x+41.)<2.6 or absf(x+57.)<2. and s>0:
				continue
			var z: float = center_z(x)+s*rng.randf_range(4.3,5.5)
			var scale_by := rng.randf_range(.43,1.51)
			road._rock(Vector3(x,bed(x,z)-.11,z),Vector3(1.2,.72,1.)*scale_by)
			for dx in [-.47,.35]:
				var bank: float = z+dx*s
				var tuft: Node3D = road._prop(preload("res://assets/earth/rush.glb"),
					Vector3(x+dx,bed(x+dx,bank),bank),.81+.29*sin(x*3.+dx),x,true)
				road._set_range(tuft,39.)
		for i in 24:
			var x := -80.+i*2.13+rng.randf_range(-.64,.64)
			var z: float = 14.+s*rng.randf_range(9.3,13.)
			if absf(x+51.)<3.85 or absf(x+41.)<2.3 or s>0 and absf(x+57.)<3.5:
				continue
			if s>0 and x>-51. and x< -41.:
				z += 4.
			if s>0 and absf(x+70.)<5.:
				continue
			road._tree(Vector3(x,0,z),rng.randf_range(.83,1.42),true)
		road._lantern(Vector3(-41.+s*2.2,0,14.+s*9.),.72)
	for i in 13:
		var offset := Vector3(rng.randf_range(-1.7,1.7),0,rng.randf_range(-.67,.67))
		var at := SLUICE+offset+Vector3(0,-.39,(-1 if i%2 else 1)*(2.68+i*.24))
		road._rock(at,Vector3(3.5,rng.randf_range(1.9,3.4),3.4))
		road._collider(at+Vector3.UP,Vector3(1.9,2.85,1.85))
	for i in 9:
		var at := Vector3(-80.+rng.randf_range(-.8,.8),-.82,4.+i*2.6)
		road._rock(at,Vector3(7.8,rng.randf_range(9.,24.),7.7))
		road._collider(at+Vector3.UP,Vector3(4.,8.,3.6))
	road._building(road.HOUSE,Vector3(-70,0,25),7.4,4.9,1.,PI)
	road._lantern(Vector3(-65.5,0,22),.95)
	road._tree(Vector3(-73,0,5),1.27,false)
	road._tree(Vector3(-35,0,24),1.07,false)

func _splash() -> void:
	var drops := ParticleProcessMaterial.new()
	drops.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drops.emission_box_extents = Vector3(.53,.04,.56)
	drops.direction = Vector3(.62,1,0)
	drops.spread = 42.
	drops.initial_velocity_min = 1.
	drops.initial_velocity_max = 3.7
	drops.gravity = Vector3.DOWN*8.
	drops.scale_min = .4
	drops.scale_max = 1.25
	var bead := SphereMesh.new()
	bead.radius = .025
	bead.height = .064
	bead.radial_segments = 6
	bead.rings = 3
	var glint := StandardMaterial3D.new()
	glint.albedo_color = Color("c7f5ea")
	glint.roughness = .21
	bead.material = glint
	spray.position = Vector3(HUB.x+.83,WATER,HUB.z)
	spray.process_material = drops
	spray.draw_pass_1 = bead
	spray.amount = 135
	spray.lifetime = .87
	spray.visibility_range_end = 45.
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.emitting = false
	add_child(spray)

func set_open(value: bool, instant := false) -> void:
	opened = value
	if instant:
		lift = 1. if value else 0.
		speed = lift
		_process(0.)

func _process(dt: float) -> void:
	lift = move_toward(lift,1. if opened else 0.,dt*.83)
	speed = move_toward(speed,lift,dt*.39)
	crank.rotation.z = lift*TAU
	gate.position.y = 1.62*lift
	wheel.rotate_z(dt*speed*TAU/8.)
	spray.emitting = speed>.17
	spray.amount_ratio = speed
	phase += dt*(.24+speed*1.24)
	clock += dt
	stream.set_shader_parameter("clock",clock)
	stream.set_shader_parameter("phase",phase)
	stream.set_shader_parameter("flow",speed)

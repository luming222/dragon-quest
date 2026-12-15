extends Node3D

const PAVING = preload("res://assets/earth/paving.png")
const GROUND = preload("res://assets/polyhaven_textures/aerial_grass_rock/aerial_grass_rock_diff_1k.jpg")
const STONE = preload("res://assets/polyhaven_nature/boulder_01/textures/boulder_01_diff_1k.jpg")
const NORMAL = preload("res://assets/polyhaven_textures/aerial_grass_rock/aerial_grass_rock_nor_gl_1k.jpg")
const BOULDER = preload("res://assets/polyhaven_nature/boulder_01/boulder_01_1k.gltf")
const MAPLE = preload("res://assets/earth/maple.glb")
const WALL = preload("res://assets/earth/wall.glb")
const LAMP = preload("res://assets/earth/lamp.glb")
const TABLET = Vector3(3.3,0,-2.6)
const CAIRN = Vector3(-42,0,-24)
const MARKS := [TABLET,CAIRN,Vector3(36,0,-54)]
const CHESTS := [Vector3(-10,0,1),Vector3(-71,0,-73),Vector3(68,0,-20),
	Vector3(-63,0,36),Vector3(66,0,-95),Vector3(8,0,40)]
const VAULT := Vector3(0,0,-100)
const Lake = preload("res://world/mirror_lake.gd")
const Creek = preload("res://world/bamboo_creek.gd")
var creek := Creek.new()
const BOUNDS := Rect2(-82,-108,164,348)
var lake := Lake.new()
const BRIDGES := [-51.,0.,51.]
const CAMPS := [Vector3(0,0,-13),Vector3(-51,0,-8),Vector3(51,0,-9),
	Vector3(-51,0,-68),Vector3(51,0,-68),Vector3(-22,0,32),Vector3(35,0,32),Vector3(0,0,-67)]
const DISTRICTS := ["落枫坪","听竹涧","断碑岭","浮灯镇","赤旌关","栖霞谷","青瓷坞","镇山道"]
const HOUSE = preload("res://assets/earth/hamlet.glb")
const BAMBOO = preload("res://assets/earth/bamboo.glb")
const ARCH = preload("res://assets/earth/gate.glb")
var occluders := {}
var fading := {}
var petals := GPUParticles3D.new()
var horizons := Node3D.new()
const TOWER = preload("res://assets/earth/pagoda.glb")
const BANNER = preload("res://assets/earth/banner.glb")
var cairn: Array[Node3D] = []
var standard: Node3D
var chests := {}
var sky := MeshInstance3D.new()
var sanctum := Node3D.new()
var rng := RandomNumberGenerator.new()
var sun := DirectionalLight3D.new()
var env := Environment.new()
var tablet: Node3D
var tablet_body: StaticBody3D
var land := MeshInstance3D.new()
var vault: Node3D
var in_vault := false
var rich := true
var fill := OmniLight3D.new()

static func finish_model(model: Node3D, weathering := 0.0, tint := Color.WHITE, breeze := 0.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/earth.gdshader")
	material.set_shader_parameter("stone", STONE)
	material.set_shader_parameter("weathering", weathering)
	material.set_shader_parameter("tint",tint)
	material.set_shader_parameter("breeze",breeze)
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = material
	return material

func _ready() -> void:
	rng.seed = 234
	_light()
	_land()
	tablet = _prop(preload("res://assets/earth/stele.glb"),TABLET,.9,-.35)
	occluders[tablet] = 1.
	tablet_body = _collider(TABLET+Vector3.UP,Vector3(1.56,2.9,1.17))
	for i in range(4):
		var rock := BOULDER.instantiate() as Node3D
		add_child(rock)
		rock.position = CAIRN+Vector3.UP*(.1+i*.29)
		rock.rotation.y = 1.7*i
		rock.scale = Vector3(1.42,.72,1.48)*(1.-i*.21)
		cairn.append(rock)
	standard = _prop(BANNER,MARKS[2])
	for i in CHESTS.size():
		chests[i] = _prop(preload("res://assets/earth/coffer.glb"),CHESTS[i])
	_villages()
	_river()
	_wilderness()
	_details()
	_leaves()
	_build_vault()
	add_child(lake)
	lake.build(self)
	lake.quality(rich)
	add_child(creek)
	creek.build(self)
	add_child(fill)
	fill.light_color = Color("ffe1c1")
	fill.omni_range = 4.
	fill.light_energy = 1.45
	fill.position = Vector3(-.1,2.35,2.)

func _building(scene: PackedScene, at: Vector3, width: float, depth: float, factor := 1., yaw := 0.) -> void:
	var prop := _prop(scene,at,factor,yaw)
	occluders[prop] = width*.62
	_collider(at+Vector3.UP*3,Vector3(width,7,depth)).rotation.y = yaw

func _arch(at: Vector3, scale_by := 1.) -> void:
	var arch := _prop(ARCH,at,scale_by)
	occluders[arch] = 5.*scale_by
	for s in [-1,1]:
		_collider(at+Vector3(s*3.1*scale_by,2.,0.),Vector3(1.15,5.,1.18)*scale_by)

func _villages() -> void:
	_arch(Vector3(0,0,-23))
	_arch(Vector3(-51,0,-54),1.04)
	_arch(Vector3(51,0,-80),1.37)
	for s in [-1,1]:
		for z in [3,-7,-19]:
			_lantern(Vector3(s*7.,0,z),.92)
			_tree(Vector3(s*9.2,0,z-1.),1.17,false)
		for x in [6,10]:
			_building(WALL,Vector3(s*x,0,-23),4.,.79)
		# Ferry inns, a small tea village and the watchtowers at the pass.
		for z in [-60,-71,-82]:
			_building(HOUSE,Vector3(-51+s*13.,0,z),7.4,4.96,1.,-s*PI*.5)
			_lantern(Vector3(-51+s*8.,0,z+2.),.9)
		_building(TOWER,Vector3(-51+s*9.,0,-92),6.4,5.4,1.03)
		_building(HOUSE,Vector3(35+s*11.,0,33),7.4,4.9,1.,-s*PI*.5)
		_building(HOUSE,Vector3(35+s*6.,0,20),7.4,4.9)
		_building(TOWER,Vector3(51+s*12.,0,-78),7.,6.,1.24)
		_building(TOWER,Vector3(s*14.,0,-81),6.,5.,1.)
		for z in [-57,-68,-77]:
			_prop(BANNER,Vector3(51+s*8.1,0,z),1.14,-s*.62)
			_lantern(Vector3(51+s*8.,0,z+1.),1.2)
		for i in 4:
			var x: float = s*(7.+4.*i)
			_building(WALL,Vector3(51+x,0,-81),4.,.75)
			_prop(WALL,Vector3(51+x,1.41,-81))
			var ruin := Vector3(51+x,0,-19.+(2. if i%2 else 0.))
			_building(preload("res://assets/earth/stele.glb"),ruin,1.8,1.3,1.+.18*i,.3*s)
			_building(WALL,ruin+Vector3.FORWARD*2.,3.8,.72,1.,.2*i*s)
		_building(preload("res://assets/earth/guardian.glb"),Vector3(s*7.,0,-75.),2.1,1.7,1.67,-s*.84)
		_building(TOWER,Vector3(-51+s*13.,0,-17),4.78,4.16,.8)
	_building(TOWER,Vector3(-22,0,18),5.,4.32,.87)
	_building(TOWER,Vector3(72,0,-3),6.,5.,1.06)

func _river() -> void:
	var water := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(202,22)
	mesh.subdivide_depth = 56
	mesh.subdivide_width = 315
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://shaders/river.gdshader")
	mesh.material = surface
	water.mesh = mesh
	water.position = Vector3(0,-.34,-40)
	add_child(water)
	# Fill only the gaps between bridge railings with river barriers.
	var left := -95.
	for x in BRIDGES:
		var wide: bool = x==0.
		var half := 7.14 if wide else 2.14
		var right: float = x-half
		_collider(Vector3((left+right)*.5,2,-40),Vector3(right-left,9,20))
		left = x+half
		for z in range(-32,-50,-4):
			_prop(preload("res://assets/earth/pier.glb") if wide else preload("res://assets/earth/bridge.glb"),Vector3(x,0,z))
			if z in [-32,-40,-48]:
				for s in [-1,1]:
					_lantern(Vector3(x+s*(half+.14),0,z),.83)
	_collider(Vector3((left+95)*.5,2,-40),Vector3(95-left,9,20))
	for x in [-74.,-33.,24.,71.]:
		var island := Vector3(x,-1.64,rng.randf_range(-43.,-37.))
		_rock(island,Vector3(13.,8.,12.))
		_prop(TOWER,island+Vector3.UP*3.1,.91,x)
		_prop(MAPLE,island+Vector3(3.,2.7,1.6),1.02,x,true)
	for i in 88:
		var x := rng.randf_range(-84.,84.)
		if absf(x)>10. and absf(absf(x)-51.)>5.:
			_rock(Vector3(x,-.69,-48.7 if i%2 else -31.3),Vector3(3.6,rng.randf_range(1.3,4.9),3.5))

func _rock(at: Vector3, dimensions: Vector3) -> Node3D:
	var rock := BOULDER.instantiate() as Node3D
	add_child(rock)
	rock.position = at
	rock.scale = dimensions
	rock.rotation.y = rng.randf_range(0,TAU)
	if dimensions.y<10.:
		_set_range(rock,113.)
	return rock

func _set_range(prop: Node3D, distance: float) -> void:
	for mesh in prop.find_children("*","GeometryInstance3D",true,false):
		mesh.visibility_range_end = distance
		mesh.visibility_range_end_margin = 7.

func _tree(at: Vector3, factor: float, bamboo: bool) -> void:
	var tree := _prop(BAMBOO if bamboo else MAPLE,at,factor,rng.randf_range(0,TAU),true)
	occluders[tree] = (2.88 if bamboo else 4.22)*factor
	_collider(at+Vector3.UP,Vector3(1.05,4.,1.05)*factor)

func _wilderness() -> void:
	# Break up the skyline without fencing off paths between districts.
	for s in [-1,1]:
		for i in 34:
			for point in [Vector3(92.*s,-3.,52.-i*5),Vector3(-87.+5.3*i,-3.,-30.+s*88.)]:
				if point.z < -110 and absf(point.x)<14:
					continue
				if point.z > 54.:
					# Preserve the seeded layout of the original groves.
					rng.randf()
					rng.randf()
					continue
				_rock(point,Vector3(12.,rng.randf_range(11.,49.),13.))
	for i in 370:
		var p := Vector3(rng.randf_range(-81.,81.),0.,rng.randf_range(-107.,47.))
		if p.z> -55. and p.z< -25. or absf(p.x)<12. or absf(absf(p.x)-51.)<6.:
			continue
		if absf(p.z+9.)<3. or absf(p.z+67.)<4. or absf(p.z-32.)<3.:
			continue
		var clear := true
		for site in CAMPS+CHESTS+MARKS:
			if p.distance_to(site)<(11. if site in CAMPS else 4.):
				clear = false
				break
		if not clear:
			continue
		for prop in occluders:
			if p.distance_to(prop.position)<occluders[prop]+1.1:
				clear = false
				break
		if not clear:
			continue
		if Creek.GROVE.has_point(Vector2(p.x,p.z)):
			rng.randf()
			rng.randf()
			continue
		if p.x>22 and p.z<12 and p.z> -29 or i%4==0:
			var height := rng.randf_range(2.,12.)
			var stone := _rock(p-Vector3.UP*.22,Vector3(4.2,height,4.))
			occluders[stone] = 1.8
			_collider(p+Vector3.UP,Vector3(2.8,4.,2.8))
		else:
			_tree(p,rng.randf_range(.76,1.32),p.x< -31. or p.x>0. and p.z>12)
	for i in 64:
		var p := Vector3(rng.randf_range(-78.,-26.),0.,rng.randf_range(-27.,17.))
		if p.z> -25. and absf(p.x+51.)>10. and absf(p.z+9.)>3.5 and p.distance_to(CAIRN)>4.:
			if Creek.GROVE.has_point(Vector2(p.x,p.z)):
				rng.randf()
				rng.randf()
				continue
			_tree(p,rng.randf_range(.83,1.42),true)

func follow(at: Vector3, eye: Vector3, dt: float) -> void:
	var z := at.z
	horizons.position = Vector3(at.x,at.y if z>48. else 0.,z)
	horizons.scale = Vector3.ONE*(1.+1.87*smoothstep(7.,53.,z))
	petals.position = at+Vector3(0,6,-3)
	sanctum.visible = z< -47.
	var boom := Vector2(eye.x-at.x,eye.z-at.z)
	var span := boom.length()
	var axis := boom.normalized()
	for prop in occluders:
		var d: Vector3 = prop.position-at
		var offset := Vector2(d.x,d.z)
		var along := offset.dot(axis)
		var width: float = occluders[prop]
		var covered := along>.22 and along<span+minf(2.,width) and absf(offset.cross(axis))<width+.28
		if not covered and not fading.has(prop):
			continue
		var amount := move_toward(float(fading.get(prop,0.)),1. if covered else 0.,dt*6.8)
		if amount==fading.get(prop,0.):
			continue
		prop.visible = amount<1.
		for mesh in prop.find_children("*","GeometryInstance3D",true,false):
			mesh.transparency = amount
		if amount==0.:
			fading.erase(prop)
		else:
			fading[prop] = amount
	if not in_vault:
		var cool := smoothstep(11.,28.,-z)*(1.-smoothstep(48.,68.,-z))
		var dusk := smoothstep(49.,69.,-z)
		sun.light_color = Color("ffe2ad").lerp(Color("c5e9ff"),cool).lerp(Color("ffbc7a"),dusk)
		sun.light_energy = 2.71-cool*.56-dusk*.81
		env.fog_density = .009+cool*.003+dusk*.002
		env.fog_light_color = Color("dddcd4").lerp(Color("b1cbd2"),cool).lerp(Color("b3acb1"),dusk)
		env.ambient_light_color = Color("a1c6d7").lerp(Color("7a98c2"),dusk)
		var shade := 1.-smoothstep(3.,17.,Creek.distance_to_water(Vector2(at.x,z)))
		sun.light_color = sun.light_color.lerp(Color("e6ffda"),shade*.79)
		env.fog_light_color = env.fog_light_color.lerp(Color("a1cbc4"),shade)
		env.fog_density += shade*.005
		if z>48.:
			var lake_mix := smoothstep(48.,92.,z)
			var sunset := smoothstep(150.,208.,z)
			sun.light_color = sun.light_color.lerp(Color("fff0d3").lerp(Color("ffc080"),sunset),lake_mix)
			sun.light_energy = lerpf(2.71,2.46-.36*sunset,lake_mix)
			env.fog_density = lerpf(.009,.0046,lake_mix)
			env.fog_light_color = env.fog_light_color.lerp(Color("b1cfd2").lerp(Color("efc398"),sunset),lake_mix)

func clear_marker(index: int) -> void:
	if index==0:
		sink_tablet()
	elif index==1:
		for stone in cairn:
			create_tween().tween_property(stone,"position:y",-2.,.68)
	elif index==2:
		create_tween().tween_property(standard,"position:y",-8.,.82)

func _prop(resource: PackedScene, pos: Vector3, factor := 1., yaw := 0., tree := false) -> Node3D:
	var inst := resource.instantiate() as Node3D
	add_child(inst)
	inst.position = pos
	inst.scale *= factor
	inst.rotation.y = yaw
	finish_model(inst,.08 if tree else .52,Color.WHITE,.012 if tree else 0.)
	if tree or resource==LAMP:
		_set_range(inst,119. if tree else 68.)
	return inst

func _lantern(p: Vector3,s: float) -> void:
	_prop(LAMP,p,s)
	var flame := OmniLight3D.new()
	flame.position = p+Vector3.UP*1.5*s
	flame.light_color = Color("ffb457")
	flame.omni_range = 3.4
	flame.light_energy = 1.8
	add_child(flame)

func _collider(pos: Vector3, dimensions: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dimensions
	collision.shape = box
	body.add_child(collision)
	body.position = pos
	add_child(body)
	return body

func sink_tablet() -> void:
	occluders.erase(tablet)
	fading.erase(tablet)
	tablet_body.collision_layer = 0
	var tween := create_tween()
	tween.tween_property(tablet,"position:y",-3.36,1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_callback(tablet.hide)

func _light() -> void:
	var atmosphere := WorldEnvironment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("b1d4df")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c6d7fb")
	env.ambient_light_energy = .63
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.13
	env.tonemap_white = 4.0
	env.glow_enabled = true
	env.glow_intensity = .52
	env.glow_bloom = .02
	env.ssao_enabled = true
	env.ssao_radius = 1.25
	env.ssao_intensity = 3.
	env.fog_enabled = true
	env.fog_density = .0038
	env.fog_light_color = Color("fde3bb")
	env.fog_light_energy = .51
	atmosphere.environment = env
	add_child(atmosphere)
	sun.rotation_degrees = Vector3(-51,-27,0)
	sun.light_color = Color("ffe2ad")
	sun.light_energy = 3.28
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.directional_shadow_max_distance = 53
	add_child(sun)
	set_quality(not OS.has_feature("mobile"))
	var wash := MeshInstance3D.new()
	var screen := QuadMesh.new()
	screen.size = Vector2(2,2)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/wash.gdshader")
	mat.render_priority = -100
	screen.material = mat
	wash.mesh = screen
	wash.extra_cull_margin = 16384.
	wash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wash)

func set_quality(high: bool) -> void:
	rich = high
	lake.quality(high)
	env.ssil_enabled = high
	env.ssil_radius = 2.6
	env.ssil_intensity = .72
	env.ssr_enabled = high
	env.ssr_max_steps = 64
	env.volumetric_fog_enabled = high
	env.volumetric_fog_density = .0036
	env.volumetric_fog_length = 62.
	env.volumetric_fog_albedo = Color("aecace")
	env.volumetric_fog_anisotropy = .38
	get_viewport().msaa_3d = Viewport.MSAA_4X if high else Viewport.MSAA_2X

func _build_vault() -> void:
	add_child(sanctum)
	var first := get_child_count()
	vault = _prop(preload("res://assets/earth/vault.glb"),Vector3.ZERO)
	for side in [-1,1]:
		for z in [-7.3,-2.6,2.1,6.8]:
			_lantern(Vector3(side*7.65,0,z),1.32)
		_prop(preload("res://assets/earth/guardian.glb"),Vector3(side*7.14,1.17,-9.6),1.46,-side*.58)
		_collider(Vector3(side*10.37,3,0),Vector3(3.78,8,20))
	for node in get_children().slice(first):
		node.reparent(sanctum,false)
	sanctum.position = VAULT
	sanctum.hide()

func boss_light() -> void:
	in_vault = true
	env.fog_density = .016
	env.background_color = Color("193246")
	sun.rotation_degrees = Vector3(-55,154,0)
	var tween := create_tween().set_parallel()
	tween.tween_property(sun,"light_color",Color("79daff"),1.1)
	tween.tween_property(sun,"light_energy",2.45,1.1)
	tween.tween_property(env,"ambient_light_color",Color("92b2e2"),1.1)
	tween.tween_property(env,"fog_light_color",Color("4473a3"),1.1)

func open_gate() -> void:
	# Reframe the panorama through the inner doorway, behind the closed panels.
	sky.mesh = sky.mesh.duplicate()
	var panel_art := StandardMaterial3D.new()
	panel_art.albedo_texture = preload("res://assets/earth/mist.png")
	panel_art.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	panel_art.disable_fog = true
	sky.mesh.material = panel_art
	sky.mesh.size = Vector2(154,68)
	sky.position.x = -8.2
	sky.position.y = -1.
	var tween := create_tween()
	tween.tween_property(vault.get_node("Sigil"),"scale",Vector3.ONE*.001,.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.set_parallel()
	for side in [-1,1]:
		var panel := vault.get_node("West" if side<0 else "East")
		tween.tween_property(panel,"position:x",side*6.82,1.98).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(sun,"light_color",Color("ffe7c0"),2.2)
	tween.tween_property(env,"fog_light_color",Color("ffcb89"),2.)
	tween.tween_property(env,"fog_density",.004,2.)
	var light := OmniLight3D.new()
	light.position = VAULT+Vector3(0,2,-9.85)
	light.light_color = Color("ffe2aa")
	light.light_energy = 0.
	light.omni_range = 14.
	add_child(light)
	tween.tween_property(light,"light_energy",5.,1.6)

func _land() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(222,96.)
	var panorama := ShaderMaterial.new()
	panorama.shader = preload("res://shaders/horizon.gdshader")
	panorama.set_shader_parameter("panorama",preload("res://assets/earth/mist.png"))
	quad.material = panorama
	sky.mesh = quad
	sky.position = Vector3(-9.6,-17.,-79)
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(horizons)
	horizons.add_child(sky)
	for i in range(1,4):
		var panel := sky.duplicate() as MeshInstance3D
		panel.rotation.y = i*PI*.5
		panel.position = Vector3(0,-7,-77).rotated(Vector3.UP,i*PI*.5)
		horizons.add_child(panel)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/terrace.gdshader")
	mat.set_shader_parameter("paving",PAVING)
	mat.set_shader_parameter("ground",GROUND)
	mat.set_shader_parameter("soil_normal",NORMAL)
	land.position.z = -37.
	land.mesh = Creek.terrain(land,Vector2i(194,170))
	land.material_override = mat
	add_child(land)

func _details() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(38600):
		var x := rng.randf_range(-84,84)
		var z := rng.randf_range(-108,49)
		if Creek.GROVE.has_point(Vector2(x,z)) and Creek.distance_to_water(Vector2(x,z))<1.35:
			continue
		if z< -30. and z> -50. or (z< -87. and absf(x)<11.):
			continue
		var edge := minf(absf(x),absf(absf(x)-51.)) + sin(z*1.4)*.6
		if edge < 4 and rng.randf() < .89:
			continue
		var grass := edge > 5 and rng.randf() < .73
		var col := Color("96a34b").lerp(Color("e8bb53"),rng.randf()) if grass else Color("b53b12").lerp(Color("ffb627"),rng.randf())
		for j in range(5 if grass else 1):
			var p := Vector3(x,.009+rng.randf()*.015,z)
			var r := Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
			var v := r.cross(Vector3.UP)
			var length := rng.randf_range(.07,.2)
			var tip := p+v*length+Vector3.UP*rng.randf_range(.12,.44) if grass else p+v*length
			st.set_color(col.srgb_to_linear())
			st.set_normal(Vector3.UP)
			var width := .017 if grass else .041
			for point in [p-r*width,p+r*width,tip]:
				st.add_vertex(point)
	var bed := MeshInstance3D.new()
	bed.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	bed.material_override = mat
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bed)

func _leaves() -> void:
	var physics := ParticleProcessMaterial.new()
	physics.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	physics.emission_box_extents = Vector3(15,2,14)
	physics.gravity = Vector3(.18,-.27,.01)
	physics.angle_max = 360
	physics.angular_velocity_max = 265
	physics.angular_velocity_min = 78
	physics.scale_min = .25
	physics.scale_max = 1.
	physics.color = Color("ff9526")
	var leaf := QuadMesh.new()
	leaf.size = Vector2(.047,.074)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf_mat.vertex_color_use_as_albedo = true
	leaf_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var silhouette := GradientTexture2D.new()
	silhouette.fill = GradientTexture2D.FILL_RADIAL
	silhouette.fill_from = Vector2(.5,.5)
	silhouette.fill_to = Vector2(1.,.5)
	silhouette.gradient = Gradient.new()
	silhouette.gradient.colors = PackedColorArray([Color.WHITE,Color(1.,.5,.1,0.)])
	leaf_mat.albedo_texture = silhouette
	leaf_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	leaf_mat.alpha_scissor_threshold = .21
	leaf.material = leaf_mat
	petals.draw_pass_1 = leaf
	petals.position = Vector3(-4,7,-4)
	petals.amount = 195
	petals.lifetime = 8.
	petals.preprocess = 7.
	petals.visibility_aabb = AABB(Vector3(-19,-14,-19),Vector3(38,20,38))
	petals.process_material = physics
	add_child(petals)

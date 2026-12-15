extends Node3D

# Local landscape and atlas use the same one-unit grid. The first row meets
# the flat pass at z=48, without a loading screen or a second player.
const START := 48.
const END := 240.
const CENTER := Vector2(0,140)
const ISLAND := Vector2(-7,151)
const PIER := Vector3(30.5,1.71,140.)
const LANDING := Vector3(1.,2.35,151.)
const BERTH := Vector3(26.2,.52,140.)
const MOORING := Vector3(5.1,.52,151.)
const BELLS := [Vector3(-8.88,2.35,154),Vector3(-8.88,2.35,151),Vector3(-8.88,2.35,148)]
const NOTES := ["岭","渡","寺"]
const TUNE := [1,0,2]
const SITES := [Vector2(-54,140),Vector2(48,140),Vector2(0,202)]
const NAMES := ["听风岭","白芦渡","栖云寺"]
const IDS := ["ridge","ferry","temple"]
const WIDTH := 193
const DEPTH := 209
const BELL = preload("res://assets/earth/belfry.glb")
const BOAT = preload("res://assets/earth/skiff.glb")
const DECK = preload("res://assets/earth/bridge.glb")
const STALL = preload("res://assets/earth/market.glb")
const SILK = preload("res://assets/earth/dyeworks.glb")
var heights := PackedFloat32Array()
var atlas: ImageTexture
var sites: Array[Vector3] = []
var lights: Array[OmniLight3D] = []
var chimes: Array[OmniLight3D] = []
var boats: Array[Node3D] = []
var field: Array[MultiMeshInstance3D] = []
var phase := 0.
var road
var rng := RandomNumberGenerator.new()

static func radius(p: Vector2) -> float:
	return ((p-CENTER)*Vector2(1.,.8)).length()

static func shoreline(p: Vector2) -> float:
	var d := (p-CENTER)*Vector2(1.,.8)
	var a := d.angle()
	var point := 2.7*sin(5.*a+.5)+1.7*sin(9.*a-1.)+1.1*cos(14.*a)
	return 37.5+point*smoothstep(.06,.56,absf(a))

static func passable(p: Vector2) -> bool:
	return radius(p)>=shoreline(p) or (p.x>=29. and absf(p.y-140.)<=2.) or p.distance_to(ISLAND)<=8.7

static func road_distance(p: Vector2) -> float:
	var ring := absf(((p-CENTER)*Vector2(1.,.87)).length()-54.-2.15*sin(.136*p.y)*sin(.16*p.x))
	var north := absf(p.x-1.6*sin((p.y-48.)*.21)) if p.y<80. else INF
	var east := absf(p.y-140.) if p.x>28. and p.x<56. else INF
	return minf(ring,minf(north,east))

static func elevation(p: Vector2) -> float:
	var d := radius(p)
	if p.distance_to(ISLAND)<14.:
		return lerpf(2.35,-.85,smoothstep(9.,13.,p.distance_to(ISLAND)))
	var shore := smoothstep(-4.5,3.5,d-shoreline(p))
	var ridge := smoothstep(37.,55.,d)*smoothstep(16.,53.,-p.x)
	var abbey := smoothstep(181.,201.,p.y)
	var entry := 4.7*(1.-smoothstep(66.,95.,p.y))
	var hill := smoothstep(59.,86.,d)
	var variation := sin(p.x*.15+p.y*.09)+cos(p.y*.21-p.x*.06)+sin(p.x*.31-p.y*.23)*.4
	var high := 1.7+entry+ridge*11.6+abbey*9.5
	high += hill*(7.2+variation*1.52)
	high += variation*.56*smoothstep(4.,14.,road_distance(p))
	# Terraces under the bell pavilions, houses and main temple court.
	high = lerpf(high,13.3,1.-smoothstep(6.,18.,p.distance_to(SITES[0])))
	var village := maxf(absf(p.x-55.)-14.,absf(p.y-140.)-17.)
	high = lerpf(high,1.7,1.-smoothstep(0.,14.,village))
	var court := maxf(absf(p.x)-16.,absf(p.y-207.)-10.)
	high = lerpf(high,11.2,1.-smoothstep(0.,20.,court))
	return smoothstep(48.,71.,p.y)*lerpf(-.85,high,shore)

func height_at(x: float,z: float) -> float:
	if z<=START:
		return 0.
	var u := clampf(x+96.,0.,WIDTH-1.001)
	var v := clampf(z-START,0.,DEPTH-1.001)
	var i := floori(u)+floori(v)*WIDTH
	var a := lerpf(heights[i],heights[i+1],fposmod(u,1.))
	var b := lerpf(heights[i+WIDTH],heights[i+WIDTH+1],fposmod(u,1.))
	return lerpf(a,b,fposmod(v,1.))

func ground(x: float,z: float) -> Vector3:
	var y := height_at(x,z)
	if x>=29. and x<41. and absf(z-140.)<=2.4:
		y = 1.71
	return Vector3(x,y,z)

func build(owner_road) -> void:
	road = owner_road
	rng.seed = 10241
	_surface()
	_water()
	_settlements()
	_meadows()
	_rim()

func _surface() -> void:
	heights.resize(WIDTH*DEPTH)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var chart := Image.create(165,193,false,Image.FORMAT_RGB8)
	for j in DEPTH:
		for i in WIDTH:
			var p := Vector2(i-96,j+START)
			var h := elevation(p)
			var n := i+j*WIDTH
			heights[n] = h
			vertices.append(Vector3(p.x,h,p.y))
			var lane := road_distance(p)
			colors.append(Color(clampf(lane/9.,0.,1.),smoothstep(33.,41.,radius(p)),0.))
			if i>0 and j>0:
				indices.append_array(PackedInt32Array([n-WIDTH-1,n-WIDTH,n,n-WIDTH-1,n,n-1]))
			if i>=14 and i<=178 and j<193:
				var paper := Color("cec397").lerp(Color("486b5e"),smoothstep(1.,22.,h))
				if not passable(p):
					paper = Color("457b83").lerp(Color("89b7ae"),radius(p)/38.)
				elif lane<1.7:
					paper = Color("f7dda5")
				elif fposmod(h,2.25)<.22:
					paper = paper.darkened(.19)
				chart.set_pixel(i-14,j,paper.darkened(rng.randf_range(0.,.09)))
	atlas = ImageTexture.create_from_image(chart)
	for n in vertices.size():
		var i := n%WIDTH
		var left := heights[n-1] if i>0 else heights[n]
		var right := heights[n+1] if i<WIDTH-1 else heights[n]
		var front := heights[maxi(0,n-WIDTH)]
		var rear := heights[mini(heights.size()-1,n+WIDTH)]
		normals.append(Vector3(left-right,2.,front-rear).normalized())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/lakeshore.gdshader")
	mat.set_shader_parameter("soil",road.GROUND)
	mat.set_shader_parameter("rock",road.STONE)
	mat.set_shader_parameter("paving",road.PAVING)
	mesh.surface_set_material(0,mat)
	var surface := MeshInstance3D.new()
	surface.mesh = mesh
	add_child(surface)
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := HeightMapShape3D.new()
	shape.map_width = WIDTH
	shape.map_depth = DEPTH
	shape.map_data = heights
	collision.shape = shape
	body.position = Vector3(0,0,START+(DEPTH-1)*.5)
	body.add_child(collision)
	add_child(body)

func _water() -> void:
	var lake := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(94,118)
	plane.subdivide_width = 145
	plane.subdivide_depth = 172
	var water := ShaderMaterial.new()
	water.shader = preload("res://shaders/mirror.gdshader")
	plane.material = water
	lake.mesh = plane
	lake.position = Vector3(0,.52,140)
	add_child(lake)
	for i in 3:
		road._prop(DECK,Vector3(31.+4*i,1.71,140),1.,PI*.5)
	road._collider(Vector3(35.,1.48,140),Vector3(12.,.46,5.))
	for spot in [BERTH,Vector3(33,.52,135.7),Vector3(27,.52,148),Vector3(-8,.52,119)]:
		boats.append(road._prop(BOAT,spot,1.,rng.randf_range(-.63,.45)))
	boats[0].rotation.y = PI
	for i in 30:
		var a := rng.randf_range(.33,TAU-.33)
		var r := rng.randf_range(10.,11.4)
		road._rock(Vector3(-7.+cos(a)*r,.62,151.+sin(a)*r),Vector3(4.,rng.randf_range(2.,5.2),3.7))
	road._prop(road.TOWER,ground(-7,151)+Vector3.UP*4.57,1.46,PI*.5)
	road._prop(preload("res://assets/earth/bell_chamber.glb"),ground(-7,151),1.,PI*.5)
	for side in [-1,1]:
		road._collider(ground(-7,151)+Vector3(0,2,side*4.81),Vector3(7.65,4.6,.28))
		for col in [2.46,4.62]:
			road._collider(ground(-3.6,151)+Vector3(0,2,side*col),Vector3(.38,4.5,.38))
	road._collider(ground(-10.8,151)+Vector3.UP*2,Vector3(.32,4.6,9.7))
	for point in BELLS:
		road._collider(point+Vector3.UP,Vector3(1.36,3.3,1.36))
		var lamp := OmniLight3D.new()
		lamp.position = point+Vector3(1.17,1.88,0.)
		lamp.omni_range = 4.2
		add_child(lamp)
		chimes.append(lamp)
	road._tree(ground(-2.5,145.),.79,false)
	for k in [-1,1]:
		road._lantern(ground(-.6,151+k*1.9),.78)
	for i in 104:
		var a := rng.randf_range(.24,TAU-.24)
		var ray := Vector2(cos(a),sin(a)*1.25)
		var p := CENTER+ray*(shoreline(CENTER+ray)-rng.randf_range(.5,3.4))
		road._rock(Vector3(p.x,.07,p.y),Vector3(2.7,rng.randf_range(.8,3.7),3.1))

func _settlements() -> void:
	var guide := road._prop(preload("res://assets/earth/stele.glb"),Vector3(-3.4,0,25.),.81,PI) as Node3D
	road._collider(guide.position+Vector3.UP,Vector3(1.48,3.,.9))
	road.occluders[guide] = 1.
	var sign := Label3D.new()
	sign.text = "鏡\n湖"
	sign.font_size = 88
	sign.pixel_size = .008
	sign.modulate = Color("ffde8c")
	sign.position = Vector3(-3.4,1.39,24.49)
	sign.rotation.y = PI
	sign.outline_size = 13
	sign.visibility_range_end = 36.
	add_child(sign)
	road._lantern(Vector3(-4.82,0,24.82),.83)
	for p in SITES:
		var base := ground(p.x,p.y)
		sites.append(base)
		road._prop(BELL,base)
		for x in [-1.32,1.32]:
			for z in [-.96,.96]:
				road._collider(base+Vector3(x,1.,z),Vector3(.32,3.,.32))
		var glow := OmniLight3D.new()
		glow.position = base+Vector3.UP*2.1
		glow.light_color = Color("ffac46")
		glow.omni_range = 7.
		glow.light_energy = 0.
		add_child(glow)
		lights.append(glow)
	road._arch(ground(0,71),1.)
	road._arch(ground(0,195),1.08)
	road._building(road.HOUSE,ground(63,140),7.4,4.9,1.,-PI*.5)
	for z in [130.,136.,150.]:
		road._building(STALL,ground(58.,z),3.,1.5,1.,-PI*.5)
	road._prop(SILK,ground(47.5,128),1.,.62)
	road._prop(SILK,ground(47.,155),1.,.93)
	for z in [117.,121.,158.,163.]:
		road._tree(ground(61.,z),1.18,false)
	for k in [-1,1]:
		road._building(road.HOUSE,ground(63,140+k*11),7.4,4.9,1.,-PI*.5)
		road._building(road.HOUSE,ground(44,140+k*13),7.4,4.9,1.,PI*.5)
		road._building(road.TOWER,ground(k*12,209),6.5,6.5,1.16)
		road._building(road.WALL,ground(k*5,195),4.,.8)
		road._tree(ground(8.7*k,200),1.14,false)
		road._tree(ground(6.*k,71),1.1,false)
		road._prop(road.BANNER,ground(k*3.2,198),1.2)
		for z in [53,63,78,190,200,211]:
			road._lantern(ground(3.7*k,z),.91)
		for z in [124,133,146,156]:
			road._lantern(ground(52.+k*4.,z),.84)
	road._building(road.HOUSE,ground(0,213),10.,6.4,1.42,PI)
	road._building(road.TOWER,ground(-62,133),5.,5.,1.)
	for i in 440:
		var p := Vector2(rng.randf_range(-80.,80.),rng.randf_range(54.,235.))
		if radius(p)<shoreline(p)+4. or road_distance(p)<6. or (p.x>35 and absf(p.y-140)<24) or (absf(p.x)<22 and p.y>182):
			continue
		if p.distance_to(SITES[0])<13. or p.distance_to(Vector2(0,71))<11.:
			continue
		var point := ground(p.x,p.y)
		if i%4==0:
			var rock: Node3D = road._rock(point-Vector3.UP*.35,Vector3(4.,rng.randf_range(2.,9.),4.))
			road.occluders[rock] = 1.7
			road._collider(point+Vector3.UP,Vector3(2.2,3.,2.2))
		else:
			road._tree(point-Vector3.UP*.16,rng.randf_range(.8,1.44),p.x< -12. or i%3==0)

func _rim() -> void:
	for i in 39:
		for k in [-1,1]:
			var p := Vector2(93.*k,54.+i*5)
			road._rock(ground(p.x,p.y)-Vector3.UP*4.,Vector3(19.,rng.randf_range(26.,85.),20.))
		var pos := ground(-94.+i*5.,251.)
		road._rock(pos-Vector3.UP*4.,Vector3(21.,rng.randf_range(24.,92.),20.))

func _meadows() -> void:
	var tuft := SurfaceTool.new()
	tuft.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 11:
		var a := TAU*i/11.
		var r := Vector3(cos(a),0,sin(a))
		var p := r*rng.randf_range(.03,.23)
		var w := Vector3(-r.z,0,r.x)*.026
		for v in [p-w,p+w,p+r*.16+Vector3.UP*rng.randf_range(.19,.57)]:
			tuft.set_normal(Vector3.UP)
			tuft.add_vertex(v)
	var blade := tuft.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/reeds.gdshader")
	blade.surface_set_material(0,mat)
	# Small batches keep offscreen valleys out of the draw list.
	for row in 8:
		for col in 7:
			var batch: Array[Transform3D] = []
			var center := Vector3(-72.+24.*col,0,60.+row*24.)
			for i in 740:
				var p := Vector2(center.x+rng.randf_range(-12,12),center.z+rng.randf_range(-12,12))
				if radius(p)<shoreline(p)-.5 or road_distance(p)<rng.randf_range(1.7,3.8):
					continue
				if p.y>196 and absf(p.x)<16 or p.x>41 and p.x<67 and absf(p.y-140)<17:
					continue
				var s := rng.randf_range(.52,1.55)*(1.67 if radius(p)<41. else 1.)
				batch.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*s),ground(p.x,p.y)-center-Vector3.UP*.06))
			if batch.is_empty():
				continue
			var patch := MultiMesh.new()
			patch.transform_format = MultiMesh.TRANSFORM_3D
			patch.mesh = blade
			patch.instance_count = batch.size()
			for i in batch.size():
				patch.set_instance_transform(i,batch[i])
			var group := MultiMeshInstance3D.new()
			group.multimesh = patch
			group.position = center
			group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.visibility_range_end = 60.
			group.visibility_range_end_margin = 4.
			add_child(group)
			field.append(group)

func quality(high: bool) -> void:
	for group in field:
		group.visibility_range_end = 60. if high else 39.
		group.multimesh.visible_instance_count = -1 if high else group.multimesh.instance_count/2

func illuminate(index: int,instant := false) -> void:
	if instant:
		lights[index].light_energy = 5.
	else:
		create_tween().tween_property(lights[index],"light_energy",5.,.55)

func chord(progress: int) -> void:
	for i in chimes.size():
		var struck := TUNE.find(i)<progress
		chimes[i].light_color = Color("60e3d7") if struck else Color("ffad58")
		chimes[i].light_energy = 3.8 if struck else 1.36

func sail(t: float, returning: bool) -> Vector3:
	var u := 1.-t if returning else t
	var boat := boats[0]
	var path := BERTH.lerp(MOORING,u)+Vector3.BACK*2.*sin(PI*u)
	boat.position.x = path.x
	boat.position.z = path.z
	var tangent := MOORING-BERTH+Vector3.BACK*2.*PI*cos(PI*u)
	boat.rotation.y = atan2(-tangent.z,tangent.x)
	return boat.to_global(Vector3(1.05,.25,0))

func _process(delta: float) -> void:
	phase += delta
	for i in boats.size():
		boats[i].position.y = .52+.057*sin(phase*1.48+i)
		boats[i].rotation.z = .032*sin(phase*1.94+i*2.)

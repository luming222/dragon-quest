extends Node3D

const Move = preload("res://scripts/pose.gd").Move

const OCHRE := Color("ffbe43")
const AQUA := Color("32e8ff")
const VERMILION := Color("ff531b")
const WARN := Color("ff3418")

func material(color: Color, brightness := 1.) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	mat.albedo_color *= Color(brightness,brightness,brightness)
	mat.vertex_color_use_as_albedo = true
	return mat

func mesh_node(mesh: Mesh, mat: Material, p: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.position = p
	return node

# Swept ribbons share the same ground-space angles as hit tests.
func arc(p: Vector3, direction: Vector3, radius: float, width: float, angle: float, color: Color, life := .32) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 64
	for i in range(steps):
		for offset in [0,1,2,2,1,3]:
			var t := float(i+offset/2)/steps
			var outer: bool = offset%2 == 1
			var weight := sin(t*PI) if angle<TAU else 1.
			var arm := Vector3.FORWARD.rotated(Vector3.UP,(t-.5)*angle)
			st.set_color(Color(1,1,1,weight if outer else .07))
			st.add_vertex(arm*(radius if outer else radius-width))
	var mat := material(color,2.65)
	var node := mesh_node(st.commit(),mat,p)
	node.rotation.y = atan2(-direction.x,-direction.z)
	if life>0.:
		node.scale = Vector3.ONE*.54
		var tween := node.create_tween()
		tween.set_parallel()
		tween.tween_property(node,"scale",Vector3.ONE,life).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tween.tween_property(mat,"albedo_color:a",0.,life).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tween.chain().tween_callback(node.queue_free)
	return node

func pulse(p: Vector3, radius: float, color: Color) -> void:
	p.y = .072
	arc(p,Vector3.FORWARD,radius,.23,TAU,color,.54)
	for i in range(3):
		var dir := Vector3.FORWARD.rotated(Vector3.UP,i*TAU/3.)
		var curl := arc(p+Vector3.UP*(.17*i+.13),dir,radius*.91,.38,1.93,color,.48)
		curl.rotate_object_local(Vector3.RIGHT,.12)
		curl.create_tween().tween_property(curl,"rotation:y",curl.rotation.y+1.,.48)
	burst(p,color,21)

func burst(p: Vector3, color: Color, amount := 12) -> void:
	var system := GPUParticles3D.new()
	var shader := ParticleProcessMaterial.new()
	shader.direction = Vector3.UP
	shader.spread = 88
	shader.gravity = Vector3(0,-13,0)
	shader.initial_velocity_min = 1.8
	shader.initial_velocity_max = 5.2
	shader.scale_min = .24
	shader.scale_max = 1.
	shader.particle_flag_align_y = true
	var spark := BoxMesh.new()
	spark.size = Vector3(.042,.24,.042)
	spark.material = material(color,4.)
	system.draw_pass_1 = spark
	system.lifetime = .41
	system.amount = amount
	system.one_shot = true
	system.explosiveness = 1.
	system.process_material = shader
	add_child(system)
	system.position = p
	system.finished.connect(system.queue_free)
	system.restart()
	var lamp := OmniLight3D.new()
	lamp.omni_range = 3.8
	lamp.light_energy = 3.7
	lamp.light_color = color
	add_child(lamp)
	lamp.position = p+Vector3.UP*.54
	var tween := lamp.create_tween()
	tween.tween_property(lamp,"light_energy",0.,.24)
	tween.tween_callback(lamp.queue_free)

# Loft an irregular brush stroke along a sweep. UV.y runs from the ink wash to the tip.
func brush(origin: Vector3, dir: Vector3, r: float, span: float, width: float, lift: float,
		style: int, dye: Color, life: float, sweep: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(97):
		var u := i/96.
		var a := (u-.5)*span
		var reach := pow(maxf(.0,sin(PI*u)),.63)
		var edge := Vector3.FORWARD.rotated(Vector3.UP,a)
		var noise := .08*sin(33.*u)+.06*sin(68.*u)
		for j in range(5):
			var v := j*.25
			var point := edge*(r-width*(1.-v)*reach+noise*.36)
			point.y = (v-.31)*lift*reach
			if style==1:
				point.y *= .8+.32*sin(11.*a)+noise
				point += edge*(.18*sin(v*PI*1.53))
			elif style==2:
				point.y *= .83+.19*cos(22.*u)+noise*1.8
			else:
				point.y += sin(a)*lift
			st.set_uv(Vector2(u,v))
			st.add_vertex(point)
			if i>0 and j>0:
				var k := i*5+j
				for ix in [k-6,k-5,k,k-6,k,k-1]:
					st.add_index(ix)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/brush.gdshader")
	mat.set_shader_parameter("style",style)
	mat.set_shader_parameter("dye",dye)
	var stroke := mesh_node(st.commit(),mat,origin)
	var angle := atan2(-dir.x,-dir.z)
	stroke.rotation.y = angle-sweep*.52
	stroke.scale = Vector3.ONE*(.72 if style==0 or style==3 else .25)
	var tw := stroke.create_tween().set_parallel()
	tw.tween_property(stroke,"scale",Vector3.ONE,life*.84).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(stroke,"rotation:y",angle+sweep*.48,life).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(value): mat.set_shader_parameter("phase",value),0.,1.,life)
	tw.tween_method(func(value): mat.set_shader_parameter("strength",value),1.,0.,life*.62).set_delay(life*.38)
	tw.chain().tween_callback(stroke.queue_free)
	return stroke

func slash(p: Vector3, dir: Vector3, r: float, combo: int, heavy: bool) -> void:
	if combo==Move.LUNGE:
		for s in [-1,1]:
			brush(p+dir*r*.52,dir,r*.48,.88,r*.88,.19*s,0,AQUA,.234,.22*s)
		burst(p+dir*r,AQUA,7)
		return
	if combo==Move.BREAK:
		pulse(p,r,OCHRE)
		burst(p+dir*1.2,OCHRE,34)
		return
	if combo==Move.WHIRL:
		for s in [-1,1]:
			brush(p,dir*s,r,PI,.81,.54*s,3,Color("31535a"),.32,2.38)
			brush(p,dir*s,r+.06,PI,.32,.54*s,0,AQUA,.33,2.38)
		return
	if combo==Move.RISE:
		brush(p,dir,r,1.94,.89,1.38,3,Color("305264"),.32,1.1)
		brush(p,dir,r+.04,2.,.28,1.41,0,Color("deffe8"),.35,1.08)
		return
	var sign_dir := -1. if combo==Move.RETURN else 1.
	var span := 3.38 if heavy else 2.61
	var life := .36 if heavy else .254
	brush(p,dir,r,span,.77,.47*sign_dir,3,Color("648387"),life,sign_dir*1.12)
	brush(p,dir,r+.035,span,.28,.48*sign_dir,0,OCHRE if heavy else Color("b8fff7"),life,sign_dir*1.12)
	brush(p,dir,r-.54,span*.89,.12,.5*sign_dir,0,Color("f6f8e5"),life*.8,sign_dir*1.25)

func spell(p: Vector3, dir: Vector3, r: float, kind: int, empowered: bool) -> void:
	p.y = .08
	match kind:
		0:
			pulse(p,r,OCHRE)
			for i in range(12):
				var edge := dir.rotated(Vector3.UP,TAU*i/12.)
				var at := p+edge*(1.48+.63*sin(i*2.3))
				var rock := preload("res://assets/polyhaven_nature/boulder_01/boulder_01_1k.gltf").instantiate() as Node3D
				add_child(rock)
				rock.position = at-Vector3.UP*.42
				rock.rotation = Vector3(.28*edge.z,float(i),-.28*edge.x)
				var spike := Vector3(.5,.88+randf()*.92,.48)
				rock.scale = spike*.07
				var tw := rock.create_tween().set_parallel()
				tw.tween_property(rock,"scale",spike,.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(rock,"position",at+edge*.64,.22)
				tw.chain().tween_property(rock,"position:y",-1.8,.51).set_delay(.24)
				tw.chain().tween_callback(rock.queue_free)
				if i%3==0:
					burst(at,OCHRE,16)
			for i in 3:
				brush(p+Vector3.UP*.24,dir.rotated(Vector3.UP,i*TAU/3.),2.52,2.32,.34,.57,0,OCHRE,.7,1.5)
		1:
			for i in 5:
				var side := dir.rotated(Vector3.UP,i*TAU/5.)
				brush(p+Vector3.UP*.22,side,r,1.83,1.45,2.03,1,AQUA,.81,1.42)
				brush(p+Vector3.UP*.31,side,r*.66,1.89,1.02,1.68,1,AQUA,.73,2.16)
				burst(p+side*1.87,AQUA,17)
			arc(p,dir,r,.18,TAU,AQUA,.88)
		2:
			for i in range(8):
				var edge := dir.rotated(Vector3.UP,(i-3.5)*.28)
				brush(p+Vector3.UP*.36,edge,r*(1.-absf(i-3.5)*.035),.51,2.87,1.77,2,VERMILION,.53,.62)
				burst(p+edge*3.9,VERMILION,23)
			brush(p+Vector3.UP*.95,dir,r,2.33,.43,.57,0,Color("ffc34d"),.51,.82)
	if empowered:
		for i in range(4):
			brush(p+Vector3.UP*.33,dir.rotated(Vector3.UP,i*PI*.5),2.18,1.87,.86,1.12,3,OCHRE,.47,1.71)

extends Node3D
## EL 25 — Escena de demostración de calidad (Fase C). NO forma parte del juego: es la "vara" de calidad.
##
## Teclas: 1 = broadcast 3/4 · 2 = broadcast lateral · 3 = broadcast de fondo (como la referencia)
##         4 = primer plano del personaje · 5 = pelota y suelo · 6 = muro · P = cambiar pose · G = luz indirecta
## Línea de comandos (pruebas): -- --shots=carpeta  saca una captura de cada cámara y cierra.
##                                 -- --gi=sdfgi|none   elige la luz indirecta en tiempo real.

const ENV_SCENE := "res://assets/environments/demo/demo_env.glb"
const HERO_SCENE := "res://assets/characters/hero/hero_nico.glb"
const PBR := "res://assets/environments/pbr/"
const DEMO := "res://assets/environments/demo/"

var cams: Array[Camera3D] = []
var cam_names := ["broadcast_34", "broadcast_lateral", "broadcast_fondo", "primer_plano", "pelota_suelo", "muro"]
var hero_anim: AnimationPlayer
var poses := ["pose_kick", "pose_ready"]
var pose_i := 0
var env: Environment
var _label: Label


func _ready() -> void:
	_build_environment()
	_build_lights()
	var level := (load(ENV_SCENE) as PackedScene).instantiate()
	add_child(level)
	_apply_level_materials(level)
	_add_hero()
	_add_ball()
	_add_decals()
	_add_probe()
	_build_cameras()
	_build_hud()
	_set_camera(0)
	var opts := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() > 1 else "true"
	if opts.get("gi", "sdfgi") == "none":
		env.sdfgi_enabled = false
	if opts.has("shots"):
		_take_shots(String(opts["shots"]))


# ---------------------------------------------------------------- ambiente: cielo HDRI, tonemap, AO, luz indirecta
func _build_environment() -> void:
	env = Environment.new()
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = load("res://assets/environments/sky/venice_sunset_2k.hdr")
	sky_mat.energy_multiplier = 0.9
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 1.0
	env.ssao_intensity = 1.8
	env.ssao_power = 1.4
	env.ssil_enabled = true
	env.ssil_intensity = 0.8
	env.sdfgi_enabled = true
	env.sdfgi_use_occlusion = true
	env.sdfgi_energy = 0.9
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.3
	env.fog_enabled = true
	env.fog_light_color = Color(0.86, 0.72, 0.6)
	env.fog_density = 0.0025
	env.fog_aerial_perspective = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_lights() -> void:
	# sol de atardecer, bajo y lateral: las vigas del techo dibujan franjas en la cancha
	var sun := DirectionalLight3D.new()
	sun.name = "Sol"
	sun.rotation_degrees = Vector3(-42, -62, 0)
	sun.light_color = Color(1.0, 0.82, 0.62)
	sun.light_energy = 2.4
	sun.light_angular_distance = 1.2  # sombras de borde suave (penumbra)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)
	# luz de contorno suave y fría desde el lado contrario (sin sombras)
	var rim := DirectionalLight3D.new()
	rim.name = "Contorno"
	rim.rotation_degrees = Vector3(-18, 140, 0)
	rim.light_color = Color(0.55, 0.68, 1.0)
	rim.light_energy = 0.45
	rim.shadow_enabled = false
	add_child(rim)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-6.5, 5.0, -5.3)
	lamp.light_color = Color(1.0, 0.78, 0.5)
	lamp.light_energy = 1.2
	lamp.omni_range = 9.0
	add_child(lamp)


# ---------------------------------------------------------------- materiales por nombre
func _pbr(name: String, scale: float) -> ORMMaterial3D:
	var m := ORMMaterial3D.new()
	m.albedo_texture = load(PBR + name + "/" + name + "_albedo.jpg")
	m.normal_enabled = true
	m.normal_texture = load(PBR + name + "/" + name + "_normal.jpg")
	m.orm_texture = load(PBR + name + "/" + name + "_orm.jpg")
	m.uv1_scale = Vector3(scale, scale, scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _shader(path: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func _alpha_tex(path: String, scissor := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if scissor:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	else:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.roughness = 0.6
	return m


func _material_for(name: String) -> Material:
	var rust := {
		"rust_albedo": load(PBR + "rust/rust_albedo.jpg"),
		"rust_normal": load(PBR + "rust/rust_normal.jpg"),
		"rust_orm": load(PBR + "rust/rust_orm.jpg"),
	}
	match name:
		"Court_Painted":
			return _shader("res://assets/shaders/painted_concrete.gdshader", {
				"concrete_albedo": load(PBR + "court_concrete/court_concrete_albedo.jpg"),
				"concrete_normal": load(PBR + "court_concrete/court_concrete_normal.jpg"),
				"concrete_orm": load(PBR + "court_concrete/court_concrete_orm.jpg"),
				"paint_mask": load(DEMO + "court_paint_mask.png"),
				"lines_mask": load(DEMO + "court_lines.png"),
			})
		"Concrete_Grey":
			return _pbr("concrete_grey", 1.0)
		"Brick":
			return _pbr("brick", 1.0)
		"Plaster_Painted":
			return _shader("res://assets/shaders/plaster_wall.gdshader", {
				"plaster_albedo": load(PBR + "plaster/plaster_albedo.jpg"),
				"plaster_normal": load(PBR + "plaster/plaster_normal.jpg"),
				"plaster_orm": load(PBR + "plaster/plaster_orm.jpg"),
				"split_x": 0.4,
			})
		"Metal_Painted":
			var mp := rust.duplicate()
			mp["paint_color"] = Color(0.13, 0.22, 0.18)
			mp["rust_amount"] = 0.42
			return _shader("res://assets/shaders/worn_paint_metal.gdshader", mp)
		"Metal_Goal":
			var mg := rust.duplicate()
			mg["paint_color"] = Color(0.86, 0.86, 0.82)
			mg["rust_amount"] = 0.3
			mg["uv_scale"] = 4.0
			return _shader("res://assets/shaders/worn_paint_metal.gdshader", mg)
		"Chainlink":
			var c := _alpha_tex(DEMO + "chainlink.png")
			c.metallic = 0.6
			c.roughness = 0.45
			return c
		"Net":
			return _alpha_tex(DEMO + "net.png")
		"Graffiti_EL25":
			return _alpha_tex(DEMO + "graffiti_el25.png", false)
		"Graffiti_Barrio":
			return _alpha_tex(DEMO + "graffiti_barrio.png", false)
		"Wood":
			var w := StandardMaterial3D.new()
			w.albedo_texture = load(DEMO + "wood.png")
			w.roughness = 0.75
			return w
		"Facade":
			var f := StandardMaterial3D.new()
			f.albedo_texture = load(DEMO + "facade_tile.png")
			f.roughness = 0.9
			f.emission_enabled = true
			f.emission_texture = load(DEMO + "facade_tile.png")
			f.emission_energy_multiplier = 0.05
			return f
		"Lamp_Emit":
			var e := StandardMaterial3D.new()
			e.albedo_color = Color(1, 0.9, 0.7)
			e.emission_enabled = true
			e.emission = Color(1.0, 0.82, 0.55)
			e.emission_energy_multiplier = 6.0
			return e
	return null


func _apply_level_materials(root: Node) -> void:
	var cache := {}
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if String(mi.name).begins_with("Roof_"):
			# el techo solo proyecta sombra: dibuja las franjas de luz sin tapar la cámara
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src == null:
				continue
			var key := src.resource_name
			if not cache.has(key):
				cache[key] = _material_for(key)
			if cache[key]:
				mi.set_surface_override_material(i, cache[key])


# ---------------------------------------------------------------- personaje, pelota, calcomanías, reflejos
func _add_hero() -> void:
	var hero := (load(HERO_SCENE) as PackedScene).instantiate() as Node3D
	hero.name = "Heroe"
	hero.position = Vector3(2.6, 0, 0.7)
	hero.rotation_degrees.y = 90  # mira hacia el arco (+X)
	add_child(hero)
	for n in hero.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m == null:
				continue
			m = m.duplicate()
			var nm := m.resource_name.to_lower()
			if "skin" in nm:
				m.subsurf_scatter_enabled = true
				m.subsurf_scatter_strength = 0.25
				m.roughness = 0.55
			elif "hair" in nm or "eyebrow" in nm or "eyelash" in nm:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold = 0.35
				m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.roughness = 0.6
			mi.set_surface_override_material(i, m)
	hero_anim = hero.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if hero_anim:
		hero_anim.play(poses[pose_i])


func _add_ball() -> void:
	var ball := MeshInstance3D.new()
	ball.name = "Pelota"
	var sm := SphereMesh.new()
	sm.radius = 0.11
	sm.height = 0.22
	sm.radial_segments = 64
	sm.rings = 32
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/props/ball/ball_albedo.png")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/props/ball/ball_normal.png")
	m.normal_scale = 0.8
	m.roughness = 0.45
	m.clearcoat_enabled = true
	m.clearcoat = 0.3
	sm.material = m
	ball.mesh = sm
	ball.position = Vector3(3.15, 0.115, 0.85)
	ball.rotation_degrees = Vector3(20, 35, 10)
	add_child(ball)


func _add_decals() -> void:
	# manchas oscuras de humedad y marcas de pelotazos sobre la cancha (sin geometría extra)
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		for x in 256:
			var d := Vector2(x - 128, y - 128).length() / 128.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.08, 0.07, 0.06, a * a * 0.55))
	var tex := ImageTexture.create_from_image(img)
	var spots := [Vector3(-2.0, 0, 1.5), Vector3(4.6, 0, -1.2), Vector3(0.5, 0, -2.6), Vector3(-4.8, 0, -0.4)]
	var sizes := [2.4, 1.6, 3.0, 1.8]
	for i in spots.size():
		var d := Decal.new()
		d.texture_albedo = tex
		d.size = Vector3(sizes[i], 0.3, sizes[i] * 0.7)
		d.position = spots[i]
		d.rotation_degrees.y = i * 37.0
		d.albedo_mix = 0.8
		add_child(d)


func _add_probe() -> void:
	var p := ReflectionProbe.new()
	p.size = Vector3(18, 7, 13)
	p.position = Vector3(0, 2.5, 0)
	p.box_projection = true
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(p)


# ---------------------------------------------------------------- cámaras
func _broadcast(focus: Vector3, yaw_deg: float, pitch_deg: float, dist: float, fov: float) -> Camera3D:
	var c := Camera3D.new()
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(pitch_deg)
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	c.fov = fov
	add_child(c)
	c.global_position = focus + back * dist
	c.look_at(focus, Vector3.UP)
	return c


func _build_cameras() -> void:
	var f := Vector3(2.4, 0.9, 0.0)
	cams.append(_broadcast(f, -30, 36, 15.0, 42))       # 1. igual que el juego (3/4)
	cams.append(_broadcast(f, 0, 36, 15.0, 42))         # 2. lateral pura
	cams.append(_broadcast(Vector3(2.8, 0.6, 0.0), -90, 34, 15.5, 48))  # 3. de fondo, mirando al arco
	var hero := get_node("Heroe") as Node3D
	var c4 := Camera3D.new()
	c4.fov = 30
	add_child(c4)
	c4.global_position = hero.global_position + Vector3(1.9, 1.35, 2.2)
	c4.look_at(hero.global_position + Vector3(0.1, 1.05, 0), Vector3.UP)
	cams.append(c4)
	var c5 := Camera3D.new()
	c5.fov = 35
	add_child(c5)
	c5.global_position = Vector3(3.9, 0.55, 2.1)
	c5.look_at(Vector3(3.15, 0.08, 0.85), Vector3.UP)
	cams.append(c5)
	var c6 := Camera3D.new()
	c6.fov = 50
	add_child(c6)
	c6.global_position = Vector3(-0.5, 2.0, 1.5)
	c6.look_at(Vector3(-1.2, 1.4, -5.6), Vector3.UP)
	cams.append(c6)


func _set_camera(i: int) -> void:
	cams[i].current = true
	if _label:
		_label.text = "Cámara %d: %s   ·   1-6 cámaras · P pose · G luz indirecta (%s)" % [
			i + 1, cam_names[i], "SDFGI" if env.sdfgi_enabled else "apagada"]


func _build_hud() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	_label = Label.new()
	_label.position = Vector2(16, 12)
	var ls := LabelSettings.new()
	ls.font_size = 18
	ls.outline_size = 6
	ls.outline_color = Color.BLACK
	_label.label_settings = ls
	cl.add_child(_label)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		var k: int = e.physical_keycode
		if k >= KEY_1 and k <= KEY_6:
			_set_camera(k - KEY_1)
		elif k == KEY_P and hero_anim:
			pose_i = (pose_i + 1) % poses.size()
			hero_anim.play(poses[pose_i])
		elif k == KEY_G:
			env.sdfgi_enabled = not env.sdfgi_enabled
			_set_camera(cams.find(get_viewport().get_camera_3d()))


# ---------------------------------------------------------------- capturas automáticas (para comparar)
func _take_shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	_label.visible = false
	await get_tree().create_timer(2.0).timeout  # deja converger la luz indirecta
	for i in cams.size():
		_set_camera(i)
		for _f in 45:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%d_%s.png" % [dir, i + 1, cam_names[i]])
		print("CAPTURA ", cam_names[i])
	get_tree().quit()

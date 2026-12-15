class_name StreetLook
extends RefCounted
## EL 25 — "Calle Remasterizada": el look de la demo de calidad, para usarlo en el juego.
## Todo es estático: StreetLook.make_environment(), StreetLook.add_lights(nodo), etc.
##
## Calidad gráfica ([mixto] GameManager.calidad de Pudú, la del menú de video):
##   2 Alta  = luz indirecta en tiempo real (SDFGI) + SSIL + SSAO + sombras finas
##   1 Media = sin SDFGI ni SSIL (la cancha se ve casi igual, mucho más liviano)
##   0 Baja  = además sin SSAO, sin niebla y sombras más simples
## Los personajes se ven igual en las tres (regla del proyecto: no bajar calidad de personajes).

const PBR := "res://kurt/assets/environments/pbr/"

## Perfiles de calidad (Fase H). Lo caro se ajusta aquí; los personajes NO cambian entre perfiles.
##   gi: luz indirecta. 0 = sin · 1 = SDFGI (en tiempo real, caro) · 2 = VoxelGI horneada (barata; ver
##       tools/court/bake_voxelgi.gd) · gi_half: a media resolución (mucho más barata, casi igual)
##   ssil / ssao: luz rebotada y sombras de contacto en pantalla (·_half = a media resolución)
##   splits: tramos de sombra del sol · shadow_dist: hasta dónde hay sombra (m) · atlas: resolución de sombras
##   soft: suavizado del borde de sombra (0 duro … 5 ultra) · sun_size: tamaño del sol (sombras más blandas, caras)
##   blur: desenfoque barato del borde de sombra (sin él, las franjas de las vigas se ven "serruchadas")
## Para medir: cualquier valor se puede pisar con  -- --rs_<nombre>=<valor>  (ej. --rs_gi=0)
const PROFILES := {
	2: {"gi": 2, "gi_half": 1, "gi_cascades": 3, "gi_cell": 0.25, "ssil": 0, "ssil_half": 1,
		"ssao": 1, "ssao_half": 0, "ssao_q": 2, "splits": 4, "shadow_dist": 40.0, "atlas": 4096,
		"soft": 2, "sun_size": 0.5, "blur": 1.0, "fog": 1},
	1: {"gi": 0, "gi_half": 1, "gi_cascades": 3, "gi_cell": 0.25, "ssil": 0, "ssil_half": 1,
		"ssao": 1, "ssao_half": 1, "ssao_q": 1, "splits": 2, "shadow_dist": 36.0, "atlas": 4096,
		"soft": 2, "sun_size": 0.4, "blur": 1.5, "fog": 1},
	0: {"gi": 0, "gi_half": 1, "gi_cascades": 3, "gi_cell": 0.25, "ssil": 0, "ssil_half": 1,
		"ssao": 0, "ssao_half": 1, "ssao_q": 1, "splits": 2, "shadow_dist": 32.0, "atlas": 4096,
		"soft": 2, "sun_size": 0.4, "blur": 1.5, "fog": 0},  # sombras como Media: con menos se ven "serruchadas"
}
const DEMO := "res://kurt/assets/environments/demo/"
const SKY_HDR := "res://kurt/assets/environments/sky/venice_sunset_2k.hdr"


static func profile(q := -1) -> Dictionary:
	if q < 0:
		q = quality()
	var p: Dictionary = PROFILES[q].duplicate()
	var tree := Engine.get_main_loop() as SceneTree
	var gm: Node = tree.root.get_node_or_null("/root/GameManager") if tree else null
	if gm and gm.get("options") is Dictionary:  # [mixto] el GameManager de Pudú no tiene "options"
		var opts: Dictionary = gm.get("options")
		for k in p:
			if opts.has("rs_" + k):
				p[k] = float(opts["rs_" + k])
	return p


## Ajustes globales del renderizador (sombras, media resolución...). Se llama una vez al cargar la cancha.
static func apply_render_settings(env: Environment, q := -1) -> void:
	var p := profile(q)
	RenderingServer.gi_set_use_half_resolution(p.gi_half > 0)
	RenderingServer.environment_set_sdfgi_frames_to_update_light(RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_8_FRAMES)
	RenderingServer.environment_set_ssao_quality(int(p.ssao_q), p.ssao_half > 0, 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, p.ssil_half > 0,
			0.5, 2, 50.0, 300.0)
	RenderingServer.directional_shadow_atlas_set_size(int(p.atlas), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(p.soft))
	RenderingServer.positional_soft_shadow_filter_set_quality(int(p.soft))
	env.sdfgi_enabled = int(p.gi) == 1
	env.ssil_enabled = p.ssil > 0
	env.ssao_enabled = p.ssao > 0
	env.fog_enabled = p.fog > 0
	env.sdfgi_cascades = int(p.gi_cascades)
	env.sdfgi_min_cell_size = p.gi_cell


static func quality() -> int:
	var tree := Engine.get_main_loop() as SceneTree
	var gm: Node = tree.root.get_node_or_null("/root/GameManager") if tree else null
	# [mixto] lee la calidad del GameManager de Pudú ("calidad": 0 baja, 1 media, 2 alta, menú de video)
	return int(gm.get("calidad")) if gm and gm.get("calidad") != null else 2


# ---------------------------------------------------------------- ambiente
static func make_environment(q := -1) -> Environment:
	if q < 0:
		q = quality()
	var env := Environment.new()
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = load(SKY_HDR)
	sky_mat.energy_multiplier = 0.9
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6 if int(profile(q).gi) > 0 else 0.85  # sin luz indirecta, un poco más de ambiente
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = q >= 1
	env.ssao_radius = 1.0
	env.ssao_intensity = 1.8
	env.ssao_power = 1.4
	env.ssil_enabled = q >= 2
	env.ssil_intensity = 0.8
	env.sdfgi_enabled = q >= 2
	env.sdfgi_use_occlusion = true
	env.sdfgi_energy = 0.9
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.2
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.3
	env.fog_enabled = q >= 1
	env.fog_light_color = Color(0.86, 0.72, 0.6)
	env.fog_density = 0.0022
	env.fog_aerial_perspective = 0.4
	return env


## [mixto-kurt] La Calle sobre el ambiente de día (el de Barrio, que no cambia): tarde clara de Santiago.
## Neblina más baja y gris azulada (lejos se ve aire, cerca los colores no se lavan), sol algo más cálido.
static func tune_calle(env: Environment, sun: DirectionalLight3D) -> void:
	env.fog_light_color = Color(0.7, 0.76, 0.84)
	env.fog_density = 0.0013
	env.fog_aerial_perspective = 0.7
	env.tonemap_exposure = 1.05
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.06
	if sun:
		sun.light_color = Color(1.0, 0.86, 0.7)
		sun.light_energy = 2.6


# ---------------------------------------------------------------- atardecer (cancha "Valparaíso", Fase 5)
## El mismo cielo de atardecer de siempre, pero con el sol bajo sobre el mar (al costado del arco, +X),
## más naranjo, con bruma marina. Solo lo usa Valparaíso: las otras canchas no cambian.
static func make_sunset_environment(q := -1) -> Environment:
	if q < 0:
		q = quality()
	var env := make_environment(q)
	# Cielo propio: el panorama de las otras canchas trae edificios de Venecia en el horizonte, y aquí el
	# horizonte (el mar) sí se ve. Cielo generado de atardecer; el disco del sol lo pone la luz "Sol".
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.32, 0.55)
	sky_mat.sky_horizon_color = Color(0.98, 0.62, 0.38)
	sky_mat.sky_curve = 0.09
	sky_mat.sky_energy_multiplier = 1.0
	# bajo el horizonte el "suelo" del cielo es MAR (lo que asome entre el borde del agua y el horizonte)
	sky_mat.ground_horizon_color = Color(0.5, 0.36, 0.33)
	sky_mat.ground_bottom_color = Color(0.06, 0.13, 0.2)
	sky_mat.ground_curve = 0.02
	sky_mat.sun_angle_max = 16.0   # el resplandor alrededor del sol poniente
	sky_mat.sun_curve = 0.06
	env.sky.sky_material = sky_mat
	env.tonemap_exposure = 1.05
	env.ambient_light_energy *= 0.85
	env.fog_light_color = Color(0.95, 0.66, 0.45)
	env.fog_density = 0.00045
	env.fog_aerial_perspective = 0.1  # con más, el mar lejano tomaba el color del cielo naranjo y parecía arena
	env.fog_sun_scatter = 0.2
	env.fog_sky_affect = 0.3
	env.fog_enabled = true  # la bruma separa cerro, plan y bahía (barata: también en Baja)
	return env


## Dónde se pone el sol (hacia el barco fondeado en la bahía): casi en el horizonte, sobre el mar.
const SUNSET_SUN_DIR := Vector3(0.94, 0.008, -0.342)  # v0.16.2: tocando el horizonte (el mar tapa la parte de abajo)


static func add_sunset_lights(parent: Node, q := -1) -> DirectionalLight3D:
	var sun := add_lights(parent, q)
	# El sol que ILUMINA queda más alto y de lado (si estuviera en el horizonte, el cerro dejaría la cancha a la
	# sombra); el que se VE en el cielo, poniéndose sobre el barco, es otra luz que solo dibuja el disco.
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	var disc := DirectionalLight3D.new()
	disc.name = "SolHorizonte"
	disc.sky_mode = DirectionalLight3D.SKY_MODE_SKY_ONLY
	disc.light_color = Color(1.0, 0.55, 0.25)
	disc.light_energy = 2.2
	disc.light_angular_distance = 1.6
	disc.shadow_enabled = false
	parent.add_child(disc)
	disc.basis = Basis.looking_at(-SUNSET_SUN_DIR, Vector3.UP)
	sun.rotation_degrees = Vector3(-13, 70, 0)  # bajo, desde el mar: ilumina de lado las casas del fondo
	sun.light_color = Color(1.0, 0.68, 0.42)
	sun.light_energy = 2.2
	sun.directional_shadow_max_distance = maxf(sun.directional_shadow_max_distance, 60.0)
	var rim := parent.get_node_or_null("Contorno") as DirectionalLight3D
	if rim:
		rim.rotation_degrees = Vector3(-25, -110, 0)
		rim.light_color = Color(0.5, 0.6, 0.95)
		rim.light_energy = 0.55
	return sun


# ---------------------------------------------------------------- noche (cancha "Sintético", Fase 5)
## Cielo de noche con el resplandor naranjo de la ciudad en el horizonte. La luz fuerte la ponen los focos
## (Court._add_floodlights); aquí solo un ambiente bajo para que las sombras no queden negras.
static func make_night_environment(q := -1) -> Environment:
	if q < 0:
		q = quality()
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.004, 0.007, 0.02)
	sky_mat.sky_horizon_color = Color(0.09, 0.06, 0.05)
	sky_mat.ground_horizon_color = Color(0.05, 0.04, 0.035)
	sky_mat.ground_bottom_color = Color(0.01, 0.01, 0.012)
	sky_mat.sky_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.16, 0.18, 0.25)
	env.ambient_light_energy = 0.45
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.1
	env.ssao_enabled = q >= 1
	env.ssao_radius = 1.0
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.4       # los focos "brillan" (bloom), sin lavar a los jugadores
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.4
	env.fog_enabled = q >= 1
	env.fog_light_color = Color(0.1, 0.1, 0.13)
	env.fog_density = 0.004
	env.fog_aerial_perspective = 0.3
	if q >= 2:
		# Alta: neblina que "atrapa" la luz de los focos (conos de luz visibles)
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.0022   # poquita: con más, todo se ve lechoso
		env.volumetric_fog_albedo = Color(0.55, 0.55, 0.6)
		env.volumetric_fog_length = 40.0
	return env


## Luna: luz azulada y suave, sin sombras (barata). Solo contorno; ilumina de verdad los focos.
static func add_night_lights(parent: Node) -> void:
	var moon := DirectionalLight3D.new()
	moon.name = "Luna"
	moon.rotation_degrees = Vector3(-50, 120, 0)
	moon.light_color = Color(0.55, 0.65, 1.0)
	moon.light_energy = 0.22
	moon.shadow_enabled = false
	parent.add_child(moon)


static func add_lights(parent: Node, q := -1) -> DirectionalLight3D:
	if q < 0:
		q = quality()
	# sol de atardecer bajo y lateral: las vigas del techo dibujan franjas en la cancha
	var sun := DirectionalLight3D.new()
	sun.name = "Sol"
	sun.rotation_degrees = Vector3(-42, -62, 0)
	sun.light_color = Color(1.0, 0.82, 0.62)
	sun.light_energy = 2.4
	var p := profile(q)
	sun.light_angular_distance = p.sun_size
	# con luz indirecta horneada el sol ya está "dentro" del horneado: no se recalcula cada cuadro
	sun.light_bake_mode = Light3D.BAKE_STATIC if int(p.gi) == 2 else Light3D.BAKE_DYNAMIC
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if p.splits >= 4 \
			else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = p.shadow_dist
	sun.shadow_blur = p.blur
	sun.directional_shadow_blend_splits = p.splits >= 4
	parent.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.name = "Contorno"
	rim.rotation_degrees = Vector3(-18, 140, 0)
	rim.light_color = Color(0.55, 0.68, 1.0)
	rim.light_energy = 0.45
	rim.shadow_enabled = false
	parent.add_child(rim)
	return sun


# ---------------------------------------------------------------- materiales del escenario (por nombre)
static func _pbr(name: String, scale: float) -> ORMMaterial3D:
	var m := ORMMaterial3D.new()
	m.albedo_texture = load(PBR + name + "/" + name + "_albedo.jpg")
	m.normal_enabled = true
	m.normal_texture = load(PBR + name + "/" + name + "_normal.jpg")
	m.orm_texture = load(PBR + name + "/" + name + "_orm.jpg")
	m.uv1_scale = Vector3(scale, scale, scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


static func _shader(path: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


## Materiales con hoyos (rejas, red): borde recortado SIN alpha-to-coverage (en planos tan grandes como las
## rejas era caro en una RTX 3050 de notebook). Sus texturas van SIN mipmaps a propósito: con mipmaps, de lejos
## el alambre se "disuelve" y la reja desaparece (y son texturas diminutas, no cuestan).
## El pelo de los jugadores sí conserva alpha-to-coverage (ver dress_character).
static func _alpha_tex(path: String, threshold := 0.5, double_sided := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = threshold
	m.cull_mode = BaseMaterial3D.CULL_DISABLED if double_sided else BaseMaterial3D.CULL_BACK
	m.roughness = 0.85
	return m


## Pintura sobre muro (grafitis, mural): bordes gastados semitransparentes. Mezcla simple, sin pre-pasada
## de profundidad ni sombra propia (la sombra ya la hace el muro): lo más barato que se ve bien.
static func _paint_tex(path: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED  # el plano del mural mira hacia el muro
	m.roughness = 0.85
	return m


## level_dir: carpeta con court_lines.png, court_paint_mask.png (y mural_sun.png si hay).
static func material_for(name: String, level_dir: String) -> Material:
	var rust := {
		"rust_albedo": load(PBR + "rust/rust_albedo.jpg"),
		"rust_normal": load(PBR + "rust/rust_normal.jpg"),
		"rust_orm": load(PBR + "rust/rust_orm.jpg"),
	}
	match name:
		"Court_Painted":
			return _shader("res://kurt/assets/shaders/painted_concrete.gdshader", {
				"concrete_albedo": load(PBR + "court_concrete/court_concrete_albedo.jpg"),
				"concrete_normal": load(PBR + "court_concrete/court_concrete_normal.jpg"),
				"concrete_orm": load(PBR + "court_concrete/court_concrete_orm.jpg"),
				"paint_mask": load(level_dir + "court_paint_mask.png"),
				"lines_mask": load(level_dir + "court_lines.png"),
			})
		"Concrete_Grey":
			return _pbr("concrete_grey", 1.0)
		"Brick":
			return _pbr("brick", 1.0)
		"Plaster_Painted":
			return _shader("res://kurt/assets/shaders/plaster_wall.gdshader", {
				"plaster_albedo": load(PBR + "plaster/plaster_albedo.jpg"),
				"plaster_normal": load(PBR + "plaster/plaster_normal.jpg"),
				"plaster_orm": load(PBR + "plaster/plaster_orm.jpg"),
				"split_x": 0.4,
			})
		"Metal_Painted":
			var mp := rust.duplicate()
			mp["paint_color"] = Color(0.13, 0.22, 0.18)
			mp["rust_amount"] = 0.26  # más pintura verde, menos óxido: las rejas no roban la mirada
			return _shader("res://kurt/assets/shaders/worn_paint_metal.gdshader", mp)
		"Metal_Goal":
			var mg := rust.duplicate()
			mg["paint_color"] = Color(0.86, 0.86, 0.82)
			mg["rust_amount"] = 0.3
			mg["uv_scale"] = 4.0
			return _shader("res://kurt/assets/shaders/worn_paint_metal.gdshader", mg)
		"Chainlink":
			var c := _alpha_tex(DEMO + "chainlink.png")
			c.metallic = 0.6
			c.roughness = 0.45
			return c
		"Net":
			# la red se infla con el gol: la deforma street_vfx.gd moviendo los vértices (busca esta marca)
			var nm := _alpha_tex(DEMO + "net.png")
			nm.set_meta(&"el25_net", true)
			return nm
		"Graffiti_EL25":
			return _paint_tex(DEMO + "graffiti_el25.png")
		"Graffiti_Barrio":
			return _paint_tex(DEMO + "graffiti_barrio.png")
		"Mural_Sun":
			return _paint_tex(level_dir + "mural_sun.png")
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
		# ---- cancha "Sintético" (Fase 5)
		"Turf":
			return _shader("res://kurt/assets/shaders/turf.gdshader", {
				"field_tex": load(level_dir + "turf_field.png"),
				"detail_tex": load(level_dir + "turf_detail.png"),
				"detail_normal": load(level_dir + "turf_normal.png"),
			})
		"Board_Ads":
			var ba := StandardMaterial3D.new()
			ba.albedo_texture = load(level_dir + "board_ads.png")
			ba.roughness = 0.55
			return ba
		"Board_Back":
			var bb := StandardMaterial3D.new()
			bb.albedo_color = Color(0.06, 0.12, 0.08)
			bb.roughness = 0.6
			return bb
		"Facade_Night":
			var fn := StandardMaterial3D.new()
			fn.albedo_texture = load(level_dir + "facade_night.png")
			fn.roughness = 0.9
			fn.emission_enabled = true
			fn.emission_texture = load(level_dir + "facade_night.png")
			fn.emission_energy_multiplier = 1.4  # ventanas prendidas
			return fn
		"Window_Lit":
			var wl := StandardMaterial3D.new()
			wl.albedo_color = Color(1.0, 0.85, 0.6)
			wl.emission_enabled = true
			wl.emission = Color(1.0, 0.8, 0.5)
			wl.emission_energy_multiplier = 2.0
			return wl
		"Lamp_Emit":
			var e := StandardMaterial3D.new()
			e.albedo_color = Color(1, 0.9, 0.7)
			e.emission_enabled = true
			e.emission = Color(1.0, 0.82, 0.55)
			e.emission_energy_multiplier = 6.0
			return e
		# ---- cancha "Calle" (pasaje chileno, Fase 5)
		"Street_Field":
			return _shader("res://kurt/assets/shaders/street_ground.gdshader", {
				"asphalt_albedo": load(PBR + "asphalt/asphalt_albedo.jpg"),
				"asphalt_normal": load(PBR + "asphalt/asphalt_normal.jpg"),
				"asphalt_orm": load(PBR + "asphalt/asphalt_orm.jpg"),
				"concrete_albedo": load(PBR + "concrete_grey/concrete_grey_albedo.jpg"),
				"concrete_normal": load(PBR + "concrete_grey/concrete_grey_normal.jpg"),
				"concrete_orm": load(PBR + "concrete_grey/concrete_grey_orm.jpg"),
				"marks": load(level_dir + "street_marks.png"),
			})
		"Asphalt":
			return _pbr("asphalt", 1.0)
		"Sidewalk":
			var sw := _pbr("concrete_grey", 1.6)
			sw.albedo_color = Color(1.08, 1.08, 1.06)
			return sw
		"Plaster_C0", "Plaster_C1", "Plaster_C2", "Plaster_C3", "Plaster_C4", "Plaster_C5":
			# fachadas pintadas de colores, como en cualquier villa: salmón, crema, celeste, verde agua, ocre, blanco
			var cols := [Color(0.86, 0.55, 0.45), Color(0.9, 0.82, 0.62), Color(0.55, 0.72, 0.82),
					Color(0.56, 0.78, 0.66), Color(0.85, 0.66, 0.32), Color(0.9, 0.89, 0.85)]
			return _shader("res://kurt/assets/shaders/plaster_wall.gdshader", {
				"plaster_albedo": load(PBR + "plaster/plaster_albedo.jpg"),
				"plaster_normal": load(PBR + "plaster/plaster_normal.jpg"),
				"plaster_orm": load(PBR + "plaster/plaster_orm.jpg"),
				"paint_color": cols[int(name.right(1))],
				"split_x": 100000.0,
				"wall_height": 2.7,
			})
		"Roof_Tiles":
			var rt := StandardMaterial3D.new()
			rt.albedo_texture = load(level_dir + "roof_tiles.png")
			rt.roughness = 0.8
			rt.cull_mode = BaseMaterial3D.CULL_DISABLED
			return rt
		"Roof_Zinc_Red":
			return _siding(level_dir, Color(0.55, 0.16, 0.12), 0.4, 0.8)
		"Roof_Zinc_Green":
			return _siding(level_dir, Color(0.2, 0.38, 0.3), 0.4, 0.8)
		"Roof_Zinc":
			var rz := StandardMaterial3D.new()
			rz.albedo_color = Color(0.55, 0.57, 0.58)
			rz.metallic = 0.6
			rz.roughness = 0.45
			rz.cull_mode = BaseMaterial3D.CULL_DISABLED
			return rz
		"Calle_Atlas":
			var ca := StandardMaterial3D.new()
			ca.albedo_texture = load(level_dir + "calle_atlas.png")
			ca.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			ca.alpha_scissor_threshold = 0.5
			ca.roughness = 0.7
			return ca
		"Reja":
			var rj := _alpha_tex(level_dir + "reja.png")
			rj.metallic = 0.4
			rj.roughness = 0.55
			return rj
		"Metal_Plain":
			var mp2 := StandardMaterial3D.new()
			mp2.albedo_color = Color(0.5, 0.52, 0.53)
			mp2.metallic = 0.7
			mp2.roughness = 0.4
			return mp2
		"Cable":
			var cb := StandardMaterial3D.new()
			cb.albedo_color = Color(0.04, 0.04, 0.04)
			cb.roughness = 0.6
			return cb
		"Polycarbonate":
			var pc := StandardMaterial3D.new()
			pc.albedo_color = Color(0.75, 0.9, 0.95, 0.35)
			pc.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pc.cull_mode = BaseMaterial3D.CULL_DISABLED
			pc.roughness = 0.2
			return pc
		"Yard_Grass":
			var yg := StandardMaterial3D.new()
			yg.albedo_texture = load(level_dir + "grass_yard.png")
			yg.roughness = 0.95
			return yg
		"Tree_Leaves":
			var tl := StandardMaterial3D.new()
			tl.albedo_texture = load(level_dir + "grass_yard.png")
			tl.albedo_color = Color(0.55, 0.75, 0.5)
			tl.uv1_scale = Vector3(3, 3, 3)
			tl.roughness = 0.9
			return tl
		"Bark":
			var bk := StandardMaterial3D.new()
			bk.albedo_color = Color(0.3, 0.22, 0.16)
			bk.roughness = 0.95
			return bk
		"Road_Yellow":
			var ry := StandardMaterial3D.new()
			ry.albedo_color = Color(0.92, 0.72, 0.15)
			ry.roughness = 0.7
			return ry
		# ---- [mixto-kurt] renovación visual de la Calle (tools/court/build_court_calle.py, texturas CC0 de
		# Poly Haven en pbr/). Nombres "Calle_*" propios: así Valparaíso (Roof_Tiles, Sidewalk...) no cambia.
		"Calle_Sidewalk":
			return _pbr("pavers", 1.25)  # pastelones de vereda
		"Calle_Tiles":
			var ct := _pbr("roof_clay", 1.4)
			ct.cull_mode = BaseMaterial3D.CULL_DISABLED
			return ct
		"Calle_Zinc":
			var cz := _pbr("corrugated", 1.0)
			cz.cull_mode = BaseMaterial3D.CULL_DISABLED
			cz.metallic = 1.0  # el canal azul del ORM dice dónde es metal
			return cz
		"Calle_Brick":
			return _pbr("brick", 1.0)
		"Calle_Bloque":
			return _pbr("red_plaster", 0.5)
		"Calle_Planks":
			return _pbr("planks", 1.0)
		"Calle_Shutter":
			return _pbr("shutter", 2.0)
		"Calle_Paradero":
			return _pbr("green_metal", 2.0)
		"Calle_Bin":
			return _flat(Color(0.12, 0.36, 0.2), 0.55)
		"Calle_Extras":
			var ce := StandardMaterial3D.new()
			ce.albedo_texture = load(level_dir + "calle_extras.png")
			ce.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			ce.alpha_scissor_threshold = 0.5
			ce.cull_mode = BaseMaterial3D.CULL_DISABLED
			ce.roughness = 0.65
			return ce
		"Calle_Extras_Glow":
			# vidrio de los refrigeradores del minimarket: se ve con luz propia
			var cg := StandardMaterial3D.new()
			cg.albedo_texture = load(level_dir + "calle_extras.png")
			cg.emission_enabled = true
			cg.emission_texture = cg.albedo_texture
			cg.emission_energy_multiplier = 0.9
			cg.roughness = 0.1
			return cg
		"Glass_Shop":
			var gs := StandardMaterial3D.new()
			gs.albedo_color = Color(0.55, 0.65, 0.68, 0.22)
			gs.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gs.metallic = 0.2
			gs.roughness = 0.04
			gs.cull_mode = BaseMaterial3D.CULL_DISABLED
			return gs
		"Interior_Floor":
			var fl := _pbr("concrete_grey", 1.0)
			fl.albedo_color = Color(0.95, 0.9, 0.82)
			return fl
		"Interior_Wall":
			return _flat(Color(0.88, 0.86, 0.8), 0.8)
		"Plinth":
			var pl := _pbr("plaster", 1.0)  # zócalo: más oscuro, como con humedad
			pl.albedo_color = Color(0.42, 0.4, 0.37)
			return pl
		"Trim":
			var tr := _pbr("plaster", 1.0)  # alféizares, dinteles, tapacanes, cornisas
			tr.albedo_color = Color(0.93, 0.91, 0.86)
			return tr
		# ---- cancha "La joya del Pacífico, Valparaíso" (Fase 5)
		"Calamina_C0", "Calamina_C1", "Calamina_C2", "Calamina_C3", "Calamina_C4", "Calamina_C5", "Calamina_C6", "Calamina_C7":
			# calamina pintada de los colores de los cerros: amarillo, celeste, rojo óxido, verde, blanco, rosado,
			# azul, y una oscura (la casona de mansarda)
			var sc := [Color(0.93, 0.74, 0.25), Color(0.45, 0.68, 0.82), Color(0.72, 0.26, 0.2), Color(0.42, 0.66, 0.45),
					Color(0.92, 0.9, 0.84), Color(0.9, 0.55, 0.58), Color(0.22, 0.38, 0.65), Color(0.2, 0.22, 0.26)]
			return _siding(level_dir, sc[int(name.right(1))], 0.3, 1.0)
		"Zinc_Plain":
			return _siding(level_dir, Color(0.62, 0.64, 0.66), 0.45, 1.0)
		"Container_Red", "Container_Blue", "Container_Green", "Container_Orange", "Container_Grey":
			var cc := {"Container_Red": Color(0.6, 0.14, 0.1), "Container_Blue": Color(0.14, 0.28, 0.55),
					"Container_Green": Color(0.16, 0.42, 0.28), "Container_Orange": Color(0.88, 0.46, 0.12),
					"Container_Grey": Color(0.55, 0.57, 0.6)}
			return _siding(level_dir, cc[name], 0.2, 1.2)
		"Frame_White":
			return _flat(Color(0.9, 0.89, 0.85), 0.6)
		"Wood_Trim":
			return _flat(Color(0.18, 0.3, 0.34), 0.7)
		"Tank_Black":
			return _flat(Color(0.06, 0.06, 0.07), 0.5)
		"Ship_White":
			return _flat(Color(0.88, 0.88, 0.86), 0.4)
		"Lamp_Warm":
			var lw := StandardMaterial3D.new()
			lw.albedo_color = Color(1.0, 0.85, 0.6)
			lw.emission_enabled = true
			lw.emission = Color(1.0, 0.75, 0.45)
			lw.emission_energy_multiplier = 4.0  # los faroles recién prendidos al atardecer
			return lw
		"Adoquin":
			var ad := StandardMaterial3D.new()
			ad.albedo_texture = load(level_dir + "adoquin_albedo.png")
			ad.normal_enabled = true
			ad.normal_texture = load(level_dir + "adoquin_normal.png")
			ad.roughness = 0.8
			return ad
		"Leaf_Card":
			var lc := StandardMaterial3D.new()
			lc.albedo_texture = load(level_dir + "leaves_card.png")
			lc.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			lc.alpha_scissor_threshold = 0.45
			lc.cull_mode = BaseMaterial3D.CULL_DISABLED
			lc.roughness = 0.85
			lc.backlight_enabled = true   # el sol bajo se cuela entre las hojas
			lc.backlight = Color(0.35, 0.4, 0.15)
			return lc
		"Palm_Frond":
			var pf := StandardMaterial3D.new()
			pf.albedo_texture = load(level_dir + "palm_frond.png")
			pf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			pf.alpha_scissor_threshold = 0.45
			pf.cull_mode = BaseMaterial3D.CULL_DISABLED
			pf.roughness = 0.8
			return pf
		"Valpo_Atlas":
			var va := StandardMaterial3D.new()
			va.albedo_texture = load(level_dir + "valpo_atlas.png")
			va.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			va.alpha_scissor_threshold = 0.5
			va.cull_mode = BaseMaterial3D.CULL_DISABLED
			va.roughness = 0.35  # vidrios: brillan con el sol bajo
			return va
		"Mural_Paredon":
			return _paint_tex(level_dir + "mural_paredon.png")
		"Mural_Culata":
			return _paint_tex(level_dir + "mural_culata.png")
		"Court_Valpo":
			return _shader("res://kurt/assets/shaders/painted_concrete.gdshader", {
				"concrete_albedo": load(PBR + "court_concrete/court_concrete_albedo.jpg"),
				"concrete_normal": load(PBR + "court_concrete/court_concrete_normal.jpg"),
				"concrete_orm": load(PBR + "court_concrete/court_concrete_orm.jpg"),
				"paint_mask": load(level_dir + "court_paint_mask.png"),
				"lines_mask": load(level_dir + "court_lines.png"),
				"paint_color": Color(0.13, 0.36, 0.42),   # multicancha azul petróleo, gastada
			})
		"Concrete_Wall":
			# muros de contención: hormigón con chorreado de humedad (el mismo shader de los muros pintados)
			return _shader("res://kurt/assets/shaders/plaster_wall.gdshader", {
				"plaster_albedo": load(PBR + "concrete_grey/concrete_grey_albedo.jpg"),
				"plaster_normal": load(PBR + "concrete_grey/concrete_grey_normal.jpg"),
				"plaster_orm": load(PBR + "concrete_grey/concrete_grey_orm.jpg"),
				"paint_color": Color(0.62, 0.6, 0.56),
				"split_x": 100000.0,
				"wall_height": 3.2,
			})
		"Far_Facade_C0", "Far_Facade_C1", "Far_Facade_C2", "Far_Facade_C3":
			var fc := [Color(0.98, 0.86, 0.6), Color(0.72, 0.86, 0.95), Color(0.95, 0.72, 0.68), Color(0.82, 0.92, 0.78)]
			var ff := StandardMaterial3D.new()
			ff.albedo_texture = load(level_dir + "far_facade.png")
			ff.albedo_color = fc[int(name.right(1))]
			ff.roughness = 0.9
			return ff
		"Terrain_Dirt":
			var td := StandardMaterial3D.new()
			td.albedo_texture = load(level_dir + "cerro_ground.png")  # tierra seca, pasto ralo y piedras
			td.uv1_scale = Vector3(1.5, 1.5, 1.5)
			td.roughness = 0.95
			return td
		"Riser_C0", "Riser_C1", "Riser_C2", "Riser_C3", "Riser_C4", "Riser_C5":
			var rc := [Color(0.85, 0.2, 0.2), Color(0.95, 0.6, 0.1), Color(0.95, 0.85, 0.2), Color(0.3, 0.7, 0.35),
					Color(0.2, 0.5, 0.85), Color(0.6, 0.3, 0.75)]
			return _flat(rc[int(name.right(1))], 0.7)
		"Crane_Paint":
			return _flat(Color(0.25, 0.42, 0.72), 0.5)
		"Ship_Hull":
			return _flat(Color(0.1, 0.18, 0.4), 0.5)
		"Ship_Hull_Red":
			return _flat(Color(0.6, 0.12, 0.1), 0.5)
		"Sea":
			return _shader("res://kurt/assets/shaders/bahia.gdshader", {
				"wave_a": _wave_normals(0.028, 11),
				"wave_b": _wave_normals(0.012, 23),
				"sun_dir": SUNSET_SUN_DIR,
			})
		"Far_Hills":
			var fh := StandardMaterial3D.new()
			fh.albedo_texture = load(level_dir + "far_hills.png")
			fh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			fh.alpha_scissor_threshold = 0.5
			fh.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			fh.cull_mode = BaseMaterial3D.CULL_DISABLED
			fh.albedo_color = Color(0.85, 0.72, 0.7)
			return fh
		"Cordillera":
			# la cordillera de fondo: sin luz propia (se ve igual a cualquier hora), con la bruma de la escena
			var co := StandardMaterial3D.new()
			co.albedo_texture = load(level_dir + "cordillera.png")
			co.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			co.alpha_scissor_threshold = 0.5
			co.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			co.cull_mode = BaseMaterial3D.CULL_DISABLED
			co.albedo_color = Color(0.92, 0.94, 1.0)
			return co
	return null


## Normales de olas para el mar (ruido que se repite sin costura; Godot lo genera al cargar, no hay archivo).
static func _wave_normals(freq: float, seed_v: int) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.seed = seed_v
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = 5.0
	t.noise = n
	return t


static func _siding(level_dir: String, c: Color, rust: float, relief: float) -> ShaderMaterial:
	return _shader("res://kurt/assets/shaders/painted_siding.gdshader", {
		"paint_color": c,
		"siding_normal": load(level_dir + "siding_normal.png"),
		"siding_detail": load(level_dir + "siding_detail.png"),
		"rust_albedo": load(PBR + "rust/rust_albedo.jpg"),
		"rust_orm": load(PBR + "rust/rust_orm.jpg"),
		"rust_amount": rust,
		"relief": relief,
	})


static func _flat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


## Materiales ya armados, por cancha y calidad: al volver a una cancha (menú -> partido, o cambiando de cancha
## en el menú) se reutilizan al tiro, sin volver a cargar texturas ni compilar sombreadores (v0.16.2).
static var _mat_cache := {}


static func apply_level_materials(root: Node, level_dir: String) -> void:
	var pre := "%s|%d|" % [level_dir, quality()]
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if String(mi.name).begins_with("Graffiti") or String(mi.name).begins_with("Mural"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # pintura plana: sin sombra propia
		if String(mi.name) in ["Set_Cordillera", "Set_Cable", "Set_Polycarbonate", "Vina_Hills", "Sea"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if String(mi.name).begins_with("Roof_"):
			# el techo solo proyecta sombra: franjas de luz sin tapar la cámara
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src == null:
				continue
			var key := pre + src.resource_name
			if not _mat_cache.has(key):
				_mat_cache[key] = material_for(src.resource_name, level_dir)
			if _mat_cache[key]:
				mi.set_surface_override_material(i, _mat_cache[key])


# ---------------------------------------------------------------- personajes y pelota
## Piel con dispersión bajo la superficie; pelo, cejas y pestañas recortados con alpha-to-coverage.
static func dress_character(model: Node) -> void:
	for n in model.find_children("*", "MeshInstance3D", true, false):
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
			elif "hair" in nm or "eyebrow" in nm or "eyelash" in nm or "afro" in nm or "ponytail" in nm:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold = 0.35
				m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.roughness = 0.6
			mi.set_surface_override_material(i, m)


static func ball_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://kurt/assets/props/ball/ball_albedo.png")
	m.normal_enabled = true
	m.normal_texture = load("res://kurt/assets/props/ball/ball_normal.png")
	m.normal_scale = 0.8
	m.roughness = 0.45
	m.clearcoat_enabled = true
	m.clearcoat = 0.3
	return m

class_name Court
extends Node3D
## La cancha: carga lo visual (hecho en Blender), le pone los materiales y crea colisiones simples.
## [mixto] Copiado de kurt/dev. Cambios para el proyecto de Pudú: la cancha se elige con court_id (Inspector),
## no con el GameManager de Kurt; los choques propios se pueden apagar (crear_choques) para usar los de Pudú;
## los autos de la Calle (Traffic) no se trajeron todavía. Depende de StreetLook (kurt/scripts/visual/street_look.gd).
## Medidas IGUALES en todas las canchas: 20 x 13 m centrada en el origen; arco en +X (x = 9,6).
## Cada cancha: COURTS abajo.
##  - "barrio": de día, losa pintada, grafitis (tools/court/build_court_v2.py) — Fase D.
##  - "sintetico": pasto sintético de noche con focos (tools/court/build_court_sintetico.py) — Fase 5.
##  - "calle": un pasaje chileno; el arco es el portón de una cochera y por la calle que cruza pasan autos
##    (tools/court/build_court_calle.py + scripts/gameplay/traffic.gd) — Fase 5.
##  - "valparaiso": multicancha en un cerro porteño al atardecer, con la bahía al costado del arco y un ascensor
##    que sube y baja (tools/court/build_court_valparaiso.py + scripts/visual/valparaiso_ambience.gd) — Fase 5.

const COURTS := {
	"barrio": {"name": "Barrio (de día)", "short": "BARRIO", "visual": "res://kurt/assets/environments/barrio_v2/court_v2.glb",
		"dir": "res://kurt/assets/environments/barrio_v2/", "gi": "court_gi.res", "night": false},
	"sintetico": {"name": "Pasto sintético (de noche)", "short": "SINTÉTICO", "visual": "res://kurt/assets/environments/sintetico/sintetico.glb",
		"dir": "res://kurt/assets/environments/sintetico/", "gi": "sintetico_gi.res", "night": true},
	"calle": {"name": "Calle (pasaje chileno)", "short": "CALLE", "visual": "res://kurt/assets/environments/calle/calle.glb",
		"dir": "res://kurt/assets/environments/calle/", "gi": "calle_gi.res", "night": false, "traffic": true, "end_x": 10.6},
	"valparaiso": {"name": "La joya del Pacífico, Valparaíso", "short": "VALPARAÍSO",
		"visual": "res://kurt/assets/environments/valparaiso/valparaiso.glb", "dir": "res://kurt/assets/environments/valparaiso/",
		"gi": "valparaiso_gi.res", "night": false, "sky": "atardecer", "ambience": "res://kurt/scripts/visual/valparaiso_ambience.gd"},
}
## Torres de focos de la cancha sintética (cabezales, en coordenadas de Godot).
const TOWERS := [Vector3(-12.4, 8.9, -9.4), Vector3(12.4, 8.9, -9.4), Vector3(-12.4, 8.9, 9.6), Vector3(12.4, 8.9, 9.6)]

## Qué cancha de COURTS se carga ("barrio", "sintetico", "calle" o "valparaiso").
@export var court_id := "barrio"
## false = no crea sus propios piso y muros (la escena de Pudú pone los suyos).
@export var crear_choques := true
var LEVEL_DIR := "res://kurt/assets/environments/barrio_v2/"


static func info(id: String) -> Dictionary:
	return COURTS.get(id, COURTS["barrio"])


static func is_night(id: String) -> bool:
	return bool(info(id).night)

@export var walls_height := 6.0
## Límites interiores (donde chocan pelota y jugadores).
@export var back_z := -7.6  ## muro de grafitis (fondo de la cámara)
@export var front_z := 7.35  ## muro bajo del lado de la cámara (+ barrera invisible)
@export var end_x := 10.85  ## rejas de los extremos


func _ready() -> void:
	if not COURTS.has(court_id):
		court_id = "barrio"
	var c := info(court_id)
	LEVEL_DIR = c.dir
	end_x = float(c.get("end_x", end_x))  # la calle: fachada del portón y reja del pasaje en x = ±10,6
	var v := (load(c.visual) as PackedScene).instantiate()
	v.name = "Visual"
	add_child(v)
	StreetLook.apply_level_materials(v, LEVEL_DIR)
	if crear_choques:
		_build_colliders()
	if c.night:
		_add_floodlights()
	elif court_id == "barrio":
		_add_lamp_lights()
		_add_decals()
	if c.has("ambience"):
		var amb := Node3D.new()
		amb.name = "Ambiente"
		amb.set_script(load(String(c.ambience)))
		add_child(amb)
	# [mixto] Los autos de la Calle (Traffic, kurt-version scripts/gameplay/traffic.gd) no se trajeron todavía:
	# vuelven cuando se traiga la cancha Calle.
	#if c.get("traffic", false):
	#	var t := Traffic.new()
	#	t.name = "Trafico"
	#	add_child(t)
	_add_probe()
	_add_baked_gi(c.gi)


## Focos de la cancha sintética: 4 torres que apuntan a la cancha. Sombras según la calidad
## (Alta: las 4 · Media: las 2 del fondo · Baja: ninguna).
func _add_floodlights() -> void:
	var q := StreetLook.quality()
	for i in TOWERS.size():
		var p: Vector3 = TOWERS[i]
		var s := SpotLight3D.new()
		s.name = "Foco%d" % i
		add_child(s)
		s.position = p
		s.look_at(Vector3(p.x * 0.22, 0.0, p.z * 0.18), Vector3.UP)
		s.light_color = Color(1.0, 0.97, 0.9)
		s.light_energy = 9.0
		s.spot_range = 34.0
		s.spot_angle = 44.0
		s.spot_angle_attenuation = 0.7
		s.spot_attenuation = 0.55
		s.light_volumetric_fog_energy = 1.4
		s.shadow_enabled = q >= 2 or (q == 1 and p.z < 0.0)
		s.shadow_bias = 0.04
		s.shadow_blur = 1.5


func _build_colliders() -> void:
	var body := StaticBody3D.new()
	body.name = "Colisiones"
	body.collision_layer = 1
	body.collision_mask = 0
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.55
	pm.friction = 0.7
	body.physics_material_override = pm
	add_child(body)
	_box(body, Vector3(80, 1, 80), Vector3(0, -0.5, 0))  # piso
	var h := walls_height
	var lx := end_x * 2 + 2
	_box(body, Vector3(lx, h, 0.4), Vector3(0, h / 2, back_z - 0.2))
	_box(body, Vector3(lx, h, 0.4), Vector3(0, h / 2, front_z + 0.2))
	var lz := (front_z - back_z) + 2
	var cz := (front_z + back_z) / 2
	_box(body, Vector3(0.4, h, lz), Vector3(end_x + 0.2, h / 2, cz))
	_box(body, Vector3(0.4, h, lz), Vector3(-end_x - 0.2, h / 2, cz))


func _box(body: StaticBody3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	body.add_child(cs)


func _add_lamp_lights() -> void:
	for p in [Vector3(-6.5, 6.0, -7.0), Vector3(6.5, 6.0, -7.0)]:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color(1.0, 0.78, 0.5)
		l.light_energy = 1.2
		l.omni_range = 10.0
		add_child(l)


## Manchas de humedad y marcas de pelotazos sobre la losa (sin geometría extra).
func _add_decals() -> void:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		for x in 256:
			var d := Vector2(x - 128, y - 128).length() / 128.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.08, 0.07, 0.06, a * a * 0.55))
	var tex := ImageTexture.create_from_image(img)
	var spots := [Vector3(-3.0, 0, 2.5), Vector3(6.6, 0, -2.0), Vector3(1.0, 0, -4.2), Vector3(-7.5, 0, -1.0),
			Vector3(3.5, 0, 4.6), Vector3(-1.5, 0, -1.2)]
	var sizes := [2.8, 1.8, 3.4, 2.0, 2.2, 1.5]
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
	p.size = Vector3(24, 8, 17)
	p.position = Vector3(0, 3.0, 0)
	p.box_projection = true
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(p)


## Calidad Alta: luz indirecta horneada (tools/court/bake_voxelgi.gd). Mucho más barata que SDFGI.
func _add_baked_gi(file: String) -> void:
	if int(StreetLook.profile().gi) != 2 or not ResourceLoader.exists(LEVEL_DIR + file):
		return
	var gi := VoxelGI.new()
	gi.name = "LuzRebotada"
	gi.size = Vector3(30, 9, 22)
	gi.position = Vector3(0.5, 4.0, 0.0)
	gi.data = load(LEVEL_DIR + file)
	add_child(gi)

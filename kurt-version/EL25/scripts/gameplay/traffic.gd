class_name Traffic
extends Node3D
## Cancha "Calle" (Fase 5): cada cierto rato pasa un auto por la calle que cruza el pasaje (x = -3).
## 1) AVISO: aparece el auto al fondo de la calle, el HUD grita "¡AUTOOO!" y el piso de la calle se pinta
##    con franjas. Quedan ~3,3 s para salirse.
## 2) PASA: el auto cruza a ~40 km/h. Al que sigue en la calle LO PASA A LLEVAR: sale volando, cae y queda
##    en el suelo ~2,4 s (no cambia el puntaje: las reglas son las mismas). A la pelota la empuja.
## La IA se sale sola (a veces alguno se queda pegado, más en Fácil). En el menú los autos solo pasan.
## La crea Court (court.gd) cuando la cancha tiene "traffic".

const LANE_X := -3.0          ## centro de la calle que cruza (ver tools/court/build_court_calle.py)
const HIT_HALF := 1.2         ## mitad del ancho donde el auto te alcanza (auto de 1,8 m + tu cuerpo)
const SAFE_HALF := 2.2        ## la IA se considera a salvo más allá de esto
const SPEED := 11.0           ## m/s (unos 40 km/h)
const START_Z := -47.0        ## aparece al fondo de la calle (se ve venir)
const END_Z := 62.0
const FIELD_Z := Vector2(-7.6, 7.35)
const FIRST_GAP := Vector2(12.0, 20.0)  ## segundos de juego hasta el primer auto
const GAP := Vector2(18.0, 32.0)        ## entre un auto y el siguiente
const MENU_GAP := Vector2(7.0, 14.0)
const STUN := 2.4             ## lo que queda en el suelo el atropellado
## Probabilidad de que un jugador de la IA "no escuche" el aviso (Fácil / Normal / Difícil)
const AI_DAZED := [0.22, 0.1, 0.03]
const CAR_TYPES := [["Car_Sedan", 35], ["Car_Hatch", 30], ["Car_Colectivo", 20], ["Car_Furgon", 15]]
const PAINTS := [Color(0.62, 0.05, 0.05), Color(0.85, 0.85, 0.82), Color(0.12, 0.2, 0.45), Color(0.45, 0.47, 0.5),
		Color(0.08, 0.08, 0.09), Color(0.2, 0.36, 0.25), Color(0.55, 0.45, 0.3), Color(0.25, 0.55, 0.7)]
const AUTOS := "res://assets/environments/calle/autos.glb"

enum Phase { IDLE, COMING }

static var current: Traffic = null

var phase := Phase.IDLE
var _next := 0.0
var _car: Node3D
var _car_half := 2.2
var _car_z := 0.0
var _hit := {}
var _dazed := {}
var _ball_cd := 0.0
var _match: Node
var _menu := false
var _stripes: MeshInstance3D
var _stripes_mat: StandardMaterial3D
var _scene: PackedScene
var _mats := {}
var _paint: StandardMaterial3D
var _signs_tex: Texture2D = preload("res://assets/environments/calle/autos_signs.png")
var _pool := {}               ## un auto de cada tipo, armado una sola vez (ver _warm_up)
var _warm := 0
var _rng := RandomNumberGenerator.new()
var passes := 0               ## autos que ya pasaron (pruebas)
var hits := 0                 ## atropellos (pruebas)


func _ready() -> void:
	current = self
	_rng.randomize()
	_scene = load(AUTOS)
	# Match/<cancha>/Trafico -> el MatchManager es hermano de la cancha (en el menú no hay)
	var root := get_parent().get_parent()
	_match = root.get_node_or_null("MatchManager") if root else null
	_menu = _match == null
	_build_stripes()
	_warm_up()
	var gap := MENU_GAP if _menu else FIRST_GAP
	_next = _rng.randf_range(gap.x, gap.y)
	if GameManager.options.has("auto-en"):
		_next = float(GameManager.options["auto-en"])  # pruebas: --auto-en=3


func _exit_tree() -> void:
	if current == self:
		current = null


# ---------------------------------------------------------------- consultas (IA, HUD)
## ¿Viene un auto y todavía no termina de cruzar la cancha?
func is_danger() -> bool:
	return phase == Phase.COMING and _car_z - _car_half < FIELD_Z.y + 0.5


## Corrige el movimiento de un jugador de la IA: si está en la calle, que salga por el lado más cercano;
## si está cerca, que no se meta. Devuelve [move, sprint].
func steer(p: Node3D, move: Vector3) -> Array:
	if not is_danger() or _dazed.get(p, 0.0) > 0.0:
		return [move, false]
	var pos := p.global_position
	if pos.z > _car_z + _car_half + 0.6:
		pass  # el auto todavía no llega a su altura: sigue siendo peligroso
	elif pos.z < _car_z - _car_half - 0.6:
		return [move, false]  # el auto ya pasó por donde está él
	var dx := pos.x - LANE_X
	if absf(dx) < SAFE_HALF:
		var side := signf(dx) if absf(dx) > 0.05 else 1.0
		return [Vector3(side, 0, 0), true]
	if absf(dx) < SAFE_HALF + 1.2 and signf(move.x) == -signf(dx):
		move.x = 0.0
	return [move, false]


# ---------------------------------------------------------------- bucle
func _physics_process(delta: float) -> void:
	_ball_cd = maxf(_ball_cd - delta, 0.0)
	for k in _dazed.keys():
		_dazed[k] = maxf(float(_dazed[k]) - delta, 0.0)
	match phase:
		Phase.IDLE:
			if _menu or _match.ball_in_play():
				_next -= delta
			if _next <= 0.0:
				_start()
		Phase.COMING:
			_car_z += SPEED * delta
			_car.position = Vector3(LANE_X, 0.0, _car_z)
			if not _menu:
				_check_hits()
			if _car_z - _car_half > END_Z:
				_end()
	_update_stripes()


func _start() -> void:
	var total := 0
	for t in CAR_TYPES:
		total += int(t[1])
	var r := _rng.randi_range(1, total)
	var kind: String = CAR_TYPES[0][0]
	for t in CAR_TYPES:
		r -= int(t[1])
		if r <= 0:
			kind = t[0]
			break
	_car = _pool.get(kind)
	if _car == null:
		_next = 5.0
		return
	_paint.albedo_color = PAINTS[_rng.randi() % PAINTS.size()]
	_car.visible = true
	_car_half = 2.5 if kind == "Car_Furgon" else (1.95 if kind == "Car_Hatch" else 2.25)
	_car_z = START_Z
	_car.position = Vector3(LANE_X, 0.0, _car_z)
	_car.rotation = Vector3.ZERO
	_hit.clear()
	_dazed.clear()
	phase = Phase.COMING
	if _menu:
		return
	var chance: float = AI_DAZED[clampi(GameManager.difficulty_level, 0, 2)]
	for p in _match.all_players():
		if not p.is_human and _rng.randf() < chance:
			_dazed[p] = _rng.randf_range(2.8, 4.2)  # no escuchó: reacciona tarde (si está en la calle, lo alcanza)
	_match.announce.emit("¡AUTOOO!  ¡Sálganse de la calle!", &"auto")
	if GameManager.options.has("auto-en"):
		print("TRAFICO viene ", kind, " despistados=", _dazed.size())


func _end() -> void:
	phase = Phase.IDLE
	passes += 1
	if GameManager.options.has("auto-en") and not _menu:
		print("TRAFICO paso ", passes, " atropellos=", hits)
	if is_instance_valid(_car):
		_car.visible = false
		_car.position = Vector3(LANE_X, -6.0, 0.0)
	_car = null
	var gap := MENU_GAP if _menu else GAP
	_next = _rng.randf_range(gap.x, gap.y)


func _check_hits() -> void:
	var z0 := _car_z - _car_half - 0.3
	var z1 := _car_z + _car_half + 0.3
	for p in _match.all_players():
		if _hit.has(p):
			continue
		var pos: Vector3 = p.global_position
		if absf(pos.x - LANE_X) < HIT_HALF and pos.z > z0 and pos.z < z1 and pos.y < 1.0:
			_hit[p] = true
			hits += 1
			if GameManager.options.has("auto-en"):
				print("TRAFICO atropello ", p.display_name, " humano=", p.is_human)
			var side := signf(pos.x - LANE_X) if absf(pos.x - LANE_X) > 0.05 else 1.0
			p.run_over(Vector3(side * 4.0, 0.0, SPEED * 0.4))
			var who: String = "¡TE PASÓ A LLEVAR EL AUTO!" if p.is_human and GameManager.human_count() <= 1 \
					else "¡Al %s lo pasó a llevar el auto!" % p.display_name
			_match.announce.emit(who, &"auto")
	var b: Ball = _match.ball
	if b and b.state == Ball.State.FREE and _ball_cd <= 0.0:
		var bp := b.global_position
		if absf(bp.x - LANE_X) < 1.05 and bp.z > z0 + 0.2 and bp.z < z1 - 0.2 and bp.y < 1.5:
			_ball_cd = 0.4
			var s := signf(bp.x - LANE_X) if absf(bp.x - LANE_X) > 0.05 else 1.0
			b.linear_velocity = Vector3(s * 4.0, 3.2, SPEED * 1.15)  # el parachoques la manda lejos


# ---------------------------------------------------------------- se ve
## v0.15.1: el juego se quedaba pegado cuando venía un auto. La causa era el material de los letreros
## (colectivo / furgón): ver "Car_Signs" en _car_mat. Además, para que no haya tirones, los 4 autos se arman
## UNA vez al cargar la cancha y se dibujan unos cuadros escondidos bajo el suelo (sin que se vean): así la
## tarjeta de video prepara sus materiales antes de jugar. Después se reutilizan.
func _warm_up() -> void:
	_paint = StandardMaterial3D.new()
	_paint.albedo_color = PAINTS[0]
	_paint.metallic = 0.35
	_paint.roughness = 0.32
	_paint.clearcoat_enabled = true
	_paint.clearcoat = 0.6
	var all := _scene.instantiate()
	for t in CAR_TYPES:
		var src := all.get_node_or_null(String(t[0])) as Node3D
		if src == null:
			continue
		for n in src.find_children("*", "", true, false):
			n.owner = src
		src.owner = null
		all.remove_child(src)
		src.name = String(t[0])
		add_child(src)
		_dress(src)
		src.position = Vector3(LANE_X, -6.0, 0.0)  # bajo el suelo: se dibuja pero no se ve
		_pool[String(t[0])] = src
	all.queue_free()
	_warm = 45  # cuadros
	if _stripes:
		_stripes.visible = true
		_stripes_mat.albedo_color.a = 0.01


func _dress(car: Node) -> void:
	var paint := _paint
	for n in car.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src == null:
				continue
			var key := src.resource_name
			var m: Material = paint if key == "Car_Paint" else _car_mat(key)
			if m:
				mi.set_surface_override_material(i, m)


func _car_mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	match key:
		"Car_Paint_Black":
			m.albedo_color = Color(0.03, 0.03, 0.035)
			m.metallic = 0.4
			m.roughness = 0.25
			m.clearcoat_enabled = true
		"Car_Paint_Yellow":
			m.albedo_color = Color(0.95, 0.72, 0.05)
			m.metallic = 0.2
			m.roughness = 0.35
			m.clearcoat_enabled = true
		"Car_Glass":
			m.albedo_color = Color(0.1, 0.13, 0.16)
			m.metallic = 0.5
			m.roughness = 0.06
		"Car_Tire":
			m.albedo_color = Color(0.05, 0.05, 0.05)
			m.roughness = 0.9
		"Car_Rim":
			m.albedo_color = Color(0.7, 0.7, 0.72)
			m.metallic = 0.85
			m.roughness = 0.3
		"Car_Black":
			m.albedo_color = Color(0.07, 0.07, 0.07)
			m.roughness = 0.6
		"Car_Plate":
			m.albedo_color = Color(0.95, 0.95, 0.92)
		"Car_Light_F":
			m.albedo_color = Color(1, 1, 0.92)
			m.emission_enabled = true
			m.emission = Color(1, 0.97, 0.88)
			m.emission_energy_multiplier = 3.0
		"Car_Light_R":
			m.albedo_color = Color(0.7, 0.05, 0.05)
			m.emission_enabled = true
			m.emission = Color(1, 0.1, 0.08)
			m.emission_energy_multiplier = 2.0
		"Car_Signs":
			# Solo la textura. Con brillo propio (emission_texture) + dos caras, Godot se quedaba trabado
			# para siempre preparando este material: era lo que congelaba el juego al venir el colectivo o el furgón.
			m.albedo_texture = _signs_tex
			m.roughness = 0.6
		_:
			m = null
	_mats[key] = m
	return m


## Franjas amarillas y rojas en el piso de la calle mientras viene el auto (también en 1ª persona).
func _build_stripes() -> void:
	if _menu:
		return
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var band := int(floor((x + y) / 16.0)) % 2 == 0
			img.set_pixel(x, y, Color(1.0, 0.82, 0.1, 1) if band else Color(0.85, 0.08, 0.05, 1))
	var tex := ImageTexture.create_from_image(img)
	var pm := PlaneMesh.new()
	pm.size = Vector2(HIT_HALF * 2.0 + 0.6, FIELD_Z.y - FIELD_Z.x)
	_stripes_mat = StandardMaterial3D.new()
	_stripes_mat.albedo_texture = tex
	_stripes_mat.uv1_scale = Vector3(1.0, 6.0, 1.0)
	_stripes_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stripes_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stripes_mat.albedo_color = Color(1, 1, 1, 0)
	pm.material = _stripes_mat
	_stripes = MeshInstance3D.new()
	_stripes.name = "FranjasAuto"
	_stripes.mesh = pm
	_stripes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stripes.position = Vector3(LANE_X, 0.025, (FIELD_Z.x + FIELD_Z.y) / 2)
	_stripes.visible = false
	add_child(_stripes)


func _update_stripes() -> void:
	if _warm > 0:
		_warm -= 1
		if _warm == 0:
			for c in _pool.values():
				if c != _car:
					c.visible = false
		return
	if _stripes == null:
		return
	var on := is_danger()
	_stripes.visible = on
	if on:
		var t := Time.get_ticks_msec() / 1000.0
		_stripes_mat.albedo_color.a = 0.35 + 0.25 * sin(t * 12.0)

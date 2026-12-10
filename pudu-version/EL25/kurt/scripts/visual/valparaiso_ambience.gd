extends Node3D
## Cancha "La joya del Pacífico, Valparaíso": lo que se mueve en el paisaje (solo se ve; no toca el juego).
##  - el ASCENSOR: el carro baja por la ladera al plan, espera, y vuelve a subir, despacio (pedido de Kurt).
##  - el SEGUNDO ASCENSOR, en el cerro de enfrente (+Z, entre sus terrazas), con su propio ritmo.
##  - los FAROLES recién prendidos: una luz cálida chica en cada uno (sin sombra; en calidad Baja no van).
##  - la VISTA LEJANA: la cámara del partido dibuja hasta 200 m (bien para las otras canchas); aquí el mar, el
##    barco y el horizonte están mucho más lejos, así que en esta cancha la cámara ve hasta 4,5 km (v0.16.2).
## Medidas de la vía: tools/court/build_court_valparaiso.py (ASC_TOP, ASC_BOT, ASC_Z).

const ASC_Z := -9.0
const RAIL_A := Vector2(15.4, 3.45)       # (x, alto) arriba: la caseta está en la calle de atrás (nivel 3,2)
const RAIL_B := Vector2(55.0, -37.25)     # (x, alto) abajo
const TOP_X := 16.8                       # dónde se detiene el carro arriba (afuera de la caseta)
const BOTTOM_X := 52.6
const TRAVEL := 32.0                      # segundos de viaje (los de verdad tardan cerca de un minuto)
const WAIT := 7.0                         # segundos detenido en cada estación
## Segundo ascensor (cerro de enfrente): sube a lo largo de z. Medidas: ASC2_* y rail2_h en el constructor.
const ASC2_X := 0.0
const ASC2_A := Vector2(34.0, -2.15)      # (z, alto del riel) abajo, en la 1ª calle
const ASC2_B := Vector2(72.0, 16.25)      # (z, alto del riel) arriba, en la 5ª calle
const ASC2_TRAVEL := 40.0
## Hasta dónde dibuja la cámara en esta cancha (metros).
const VIEW_FAR := 4500.0

## Faroles: (x, alto del foco, z) — los mismos de tools/court/build_court_valparaiso.py (LAMPS)
const LAMPS := [Vector3(-10.0, 6.95, -8.2), Vector3(2.0, 6.95, -8.2), Vector3(10.5, 6.95, -8.2), Vector3(-28.5, 11.55, -9.5),
		Vector3(-20.0, 3.75, 9.5), Vector3(-12.0, 3.75, 9.1), Vector3(10.8, 3.75, 5.5),
		Vector3(-24.0, 1.35, 30.2), Vector3(-12.0, 1.35, 30.2), Vector3(10.0, 1.35, 30.2), Vector3(-3.5, 5.95, 40.7)]

var _car: Node3D
var _car2: Node3D
var _t := 0.0
var _t2 := 0.0


func _ready() -> void:
	# la cancha (Court) carga el modelo antes de crear este nodo
	_car = get_parent().find_child("Ascensor_Carro", true, false) as Node3D
	_car2 = get_parent().find_child("Ascensor2_Carro", true, false) as Node3D
	_t = randf() * (TRAVEL + WAIT) * 2.0
	_t2 = randf() * (ASC2_TRAVEL + WAIT) * 2.0
	if StreetLook.quality() >= 1:
		for p in LAMPS:
			var l := OmniLight3D.new()
			l.position = p
			l.light_color = Color(1.0, 0.72, 0.42)
			l.light_energy = 1.4
			l.omni_range = 7.0
			l.shadow_enabled = false
			add_child(l)


func _rail_h(x: float) -> float:
	return RAIL_A.y + (x - RAIL_A.x) / (RAIL_B.x - RAIL_A.x) * (RAIL_B.y - RAIL_A.y)


## 0 = en una estación, 1 = en la otra, con esperas y partida/llegada suaves.
static func _shuttle(t: float, travel: float) -> float:
	if t < WAIT:
		return 0.0
	if t < WAIT + travel:
		return smoothstep(0.0, 1.0, (t - WAIT) / travel)
	if t < WAIT * 2.0 + travel:
		return 1.0
	return 1.0 - smoothstep(0.0, 1.0, (t - WAIT * 2.0 - travel) / travel)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and cam.far < VIEW_FAR:
		cam.far = VIEW_FAR
	if _car:
		_t = fmod(_t + delta, (TRAVEL + WAIT) * 2.0)
		var x := lerpf(TOP_X, BOTTOM_X, _shuttle(_t, TRAVEL))
		_car.position = Vector3(x, _rail_h(x) + 0.3, ASC_Z)
	if _car2:
		_t2 = fmod(_t2 + delta, (ASC2_TRAVEL + WAIT) * 2.0)
		var z := lerpf(ASC2_A.x + 2.4, ASC2_B.x - 2.0, _shuttle(_t2, ASC2_TRAVEL))
		var h := ASC2_A.y + (z - ASC2_A.x) / (ASC2_B.x - ASC2_A.x) * (ASC2_B.y - ASC2_A.y)
		_car2.position = Vector3(ASC2_X, h + 0.3, z)

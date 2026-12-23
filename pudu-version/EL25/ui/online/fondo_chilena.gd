# fondo_chilena.gd — FONDO ANIMADO de la sala online: un jugador hace una CHILENA al arco en una cancha de Kurt, en cámara
# lenta justo cuando le pega, y se repite cambiando de ángulo de cámara (y de personaje: pasan los de la sala).
# LARGO (~170 líneas): personaje, pelota y cámaras van sincronizados con el mismo reloj. En la versión base: escena propia.
# No es un partido: la pelota y el jugador se mueven aquí (sin física). La cancha trae el cielo, el sol y los efectos de Kurt.
# Lo crea ui/online/online.gd detrás del panel. Depende de: GameManager (CANCHAS, red.miembros), kurt/ (personajes, StreetLook)
#   y la animación mixamo/chilena. No emite señales.
extends Node3D

const PERSONAJE := "res://kurt/assets/characters/players/%s.glb"
const STREET_LOOK := preload("res://kurt/scripts/visual/street_look.gd")
const MODELO_KURT := preload("res://escenas/pruebas/jugador/modelo/modelo_kurt.gd")
const MIXAMO := preload("res://escenas/pruebas/jugador/modelo/mixamo/animaciones_mixamo_kurt.res")
const PELOTA := preload("res://escenas/pruebas/pelota/pelota.tscn")

## Cancha del fondo (un nombre de GameManager.CANCHAS).
@export var cancha: String = "Valparaíso"
## Dónde hace la chilena (de espaldas al arco, que está en z = −7) y su altura (m).
@export var lugar: Vector3 = Vector3(1.0, 0.25, -1.5)
@export var altura_jugador: float = 1.75
## Segundos de la animación: empieza, le pega y termina (los mismos de golpe_chilena.gd).
@export var desde: float = 0.3
@export var golpe: float = 0.9
@export var hasta: float = 2.55
## Rapidez alrededor del golpe (0,15 = cámara lenta) y cuántos segundos de animación dura la cámara lenta a cada lado.
@export_range(0.05, 1.0) var camara_lenta: float = 0.16
@export var tramo_lento: float = 0.22
## Segundos parado entre una chilena y otra.
@export var pausa: float = 1.2
## Ángulos de cámara: [posición, hacia dónde mira] respecto del jugador. Va cambiando en cada chilena.
@export var camaras: Array = [
	[Vector3(-2.4, 0.45, 2.2), Vector3(-0.97, 1.3, -0.18)],
	[Vector3(-0.9, 1.0, 3.3), Vector3(-1.1, 1.3, -0.4)],
	[Vector3(2.2, 0.6, 2.9), Vector3(-0.74, 1.3, 0.62)],
]

var _animador: AnimationPlayer
var _jugador: Node3D
var _pelota: RigidBody3D
var _camara: Camera3D
var _t := 0.0  # segundo de la animación
var _espera := 0.0
var _vuelta := -1
var _pie := Vector3.ZERO  # dónde está el pie en el golpe
var _brillo := false


func _ready() -> void:
	var ruta: String = GameManager.CANCHAS.get(cancha, "")
	if ResourceLoader.exists(ruta):
		var escena: Node = load(ruta).instantiate()
		for sobra in ["con_autos", "con_peatones", "muros_transparentes"]:
			escena.set(sobra, false)
		escena.name = "Cancha"
		add_child(escena)
	_pelota = PELOTA.instantiate()
	_pelota.freeze = true
	_pelota.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_pelota)
	_pelota.get_node("Fulgor").process_mode = Node.PROCESS_MODE_ALWAYS
	_camara = Camera3D.new()
	_camara.fov = 42.0
	var lente := CameraAttributesPractical.new()  # el fondo un poco desenfocado, como una foto
	lente.dof_blur_far_enabled = GameManager.calidad >= 1
	lente.dof_blur_far_distance = 7.5
	lente.dof_blur_far_transition = 6.0
	lente.dof_blur_amount = 0.05
	_camara.attributes = lente
	add_child(_camara)
	_camara.make_current()
	_siguiente()


## Otra chilena: siguiente cámara y siguiente personaje (los de la sala; sin sala, los de Kurt en orden).
func _siguiente() -> void:
	_vuelta += 1
	var nombres: Array = []
	for miembro in GameManager.red.miembros:
		nombres.append(str(miembro.get("personaje", "nico")))
	if nombres.is_empty():
		nombres = MODELO_KURT.PERSONAJES_KURT
	_poner_personaje(nombres[_vuelta % nombres.size()])
	_t = desde
	_espera = pausa
	_brillo = false


func _poner_personaje(nombre: String) -> void:
	if _jugador != null and _jugador.get_meta("quien") == nombre:
		return
	if _jugador != null:
		_jugador.queue_free()
	_jugador = (load(PERSONAJE % nombre) as PackedScene).instantiate()
	_jugador.set_meta("quien", nombre)
	add_child(_jugador)
	_jugador.position = lugar  # el modelo mira hacia +Z: de espaldas al arco
	var esqueleto := _jugador.find_child("Skeleton3D", true, false) as Skeleton3D
	var cabeza := esqueleto.find_bone("mixamorig_Head")
	_jugador.scale = Vector3.ONE * altura_jugador / (esqueleto.get_bone_global_rest(cabeza).origin.y + 0.12)
	STREET_LOOK.dress_character(_jugador)
	_animador = _jugador.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not _animador.has_animation_library("mixamo"):
		_animador.add_animation_library("mixamo", MIXAMO)
	MODELO_KURT.respiracion(_animador)
	# el pie más alto en el golpe: ahí tiene que estar la pelota
	_animador.play("mixamo/chilena")
	_animador.seek(golpe, true)
	_pie = lugar + Vector3(0, 1.6, 0)
	var alto := -INF
	for hueso in ["mixamorig_LeftToeBase", "mixamorig_RightToeBase"]:
		var i := esqueleto.find_bone(hueso)
		if i >= 0:
			var p := esqueleto.global_transform * esqueleto.get_bone_global_pose(i).origin
			if p.y > alto:
				alto = p.y
				_pie = p + Vector3(0, 0.12, 0)


func _process(delta: float) -> void:
	if _espera > 0.0:
		_espera -= delta
		if _animador.current_animation != "el25/respirar":
			_animador.play("el25/respirar", 0.3)
	else:
		if _animador.current_animation != "mixamo/chilena":
			_animador.play("mixamo/chilena", 0.15)
			_animador.seek(desde, true)
		var cerca := clampf(absf(_t - golpe) / tramo_lento, 0.0, 1.0)
		_animador.speed_scale = lerpf(camara_lenta, 1.0, smoothstep(0.5, 1.0, cerca))
		_t += delta * _animador.speed_scale
		if _t >= hasta:
			_animador.speed_scale = 1.0
			_siguiente()
	_mover_pelota()
	_mover_camara()


## La pelota cae hacia el pie, y desde el golpe sale fuerte hacia el arco (−Z), con fulgor.
func _mover_pelota() -> void:
	var d := _t - golpe
	var p := _pie
	if d < 0.0:  # viene de un pase alto desde el lado
		p += Vector3(-2.2 * d, -2.6 * d - 4.9 * d * d, -1.0 * d)
	else:
		p += Vector3(-1.6 * d, 1.6 * d - 4.9 * d * d, -14.0 * d)
		if not _brillo:
			_brillo = true
			_pelota.get_node("Fulgor").encender(_pelota.get_node("Fulgor").color_chilena)
	p.z = maxf(p.z, -7.7)
	p.y = maxf(p.y, lugar.y + 0.11)
	_pelota.visible = _espera <= 0.0 and d < 0.9
	_pelota.global_position = p
	_pelota.rotation = Vector3(-_t * 9.0, _t * 2.0, 0.0)


## Cada chilena, un ángulo; la cámara se acerca y gira despacio.
func _mover_camara() -> void:
	var toma: Array = camaras[_vuelta % camaras.size()]
	var k := clampf((_t - desde) / (hasta - desde), 0.0, 1.0)
	var mira: Vector3 = lugar + toma[1]
	var brazo: Vector3 = (toma[0] - toma[1]).rotated(Vector3.UP, lerpf(-0.12, 0.16, k)) * lerpf(1.08, 0.96, k)
	_camara.look_at_from_position(mira + brazo, mira)

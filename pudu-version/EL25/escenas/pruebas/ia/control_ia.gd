# control_ia.gd — IA: un "Control" que aprieta los MISMOS botones que un humano (moverse, golpear, atajar).
# LARGO (~650 líneas): se acepta en la prueba porque jugador y arquero comparten la lectura de la pelota. En la
# versión base: separar ia_jugador.gd e ia_arquero.gd sobre una base común.
# Va en jugador.tscn como nodo "IA". Con "activa" encendida apaga el Control de teclado de ese jugador.
# JUGADOR: si es el más cercano a donde caerá la pelota, va, se ubica para dejarla en el punto dulce y golpea:
#   GOLES PRIMERO: domina poco y remata al palo que el arquero deja libre; solo pasa si está lejos del arco y un
#   compañero está bastante más cerca. PASES AL HUMANO: a veces (probabilidad_pase_humano) la levanta y se la pasa
#   al jugador sin IA, esté donde esté (también el saque del arquero). Cerca del arco a veces busca un GOL DE LUJO: CABEZAZO (una dominada cargada
#   la sube a la frente) o CHILENA (3 dominadas = las cargas, una más cargada para subirla recta, y mantener Remate + Saltar
#   de espaldas al arco). Si pierde las cargas o la pelota baja de la frente, remata normal.
#   Si no le toca, espera en su lugar. [mixto-kurt] HUMANO QUIETO: si un humano no se mueve hace segundos_humano_quieto,
#   la IA no le deja la pelota ni se la pasa (antes el partido quedaba parado esperándolo). Nunca la toca si fue el último y la pelota picó (doble toque).
#   MUROS: si su lugar ideal queda detrás de una pared (pelota pegada al muro), la pasa en diagonal contra la pared
#   (rebota hacia la cancha); si igual se traba empujando, le pega hacia donde mira (segundos_trabado).
# ARQUERO (al_arco): se pone entre la pelota y el arco, sale según el perfil, estira las manos (atajar) cuando
#   un tiro viene (y se tira si no alcanza), y con la pelota en las manos hace el saque (o quema, si se puede) hacia un jugador.
# No sabe de puntos ni de reglas: eso es del árbitro. Los errores vienen del perfil (perfil_ia.gd).
extends Node

const PERFILES := [
	preload("res://escenas/pruebas/ia/perfiles/torpe.tres"),
	preload("res://escenas/pruebas/ia/perfiles/normal.tres"),
	preload("res://escenas/pruebas/ia/perfiles/bueno.tres"),
]

## El jugador que esta IA mueve (normalmente el nodo padre).
@export var jugador: CharacterBody3D
## Encendida = juega la IA (el teclado de este jugador no hace nada). Apagada = juega un humano.
@export var activa: bool = false
## Cómo juega (vacío = uno al azar entre torpe, normal y bueno).
@export var perfil: PerfilIA

## [+turbo] Encendido: juega a UN toque (nadie le pega dos veces seguidas): no domina, pasa o remata de primera.
@export var toque_unico: bool = false
## [+turbo] Segundos que se puede equivocar en el timing (se achica con la precisión del perfil).
@export var error_timing: float = 0.35

@export_group("Golpe")
## Altura (m desde los pies) a la que golpea una pelota que viene cayendo.
@export var altura_golpe: float = 0.2
## Qué tan cerca del punto dulce (m) espera una pelota en el piso antes de golpearla.
@export var tolerancia: float = 0.1
## Distancia (m) que mantiene con la pelota cuando no le toca (para no tocarla sin querer).
@export var distancia_respeto: float = 1.3
## Cuando no le toca, a cuántos metros de la pelota se ofrece para recibir (apoyo). Más cerca = pases más cortos.
@export var distancia_apoyo: float = 5.0
## El apoyo no sale de este cuadrado (m desde el centro de la cancha), para no pegarse a los muros.
## [mixto] Si la cancha avisa su área (grupo "cancha", variable area_de_juego), se usa esa área en vez de este cuadrado.
@export var limite_apoyo: float = 6.0
## [mixto] Con el área de la cancha: cuántos m deja el apoyo hasta los muros y hasta cuántos m del arco se aleja.
@export var margen_apoyo: float = 1.5
@export var lejos_del_arco: float = 13.0
## Lo más cerca (m) que se para de la pelota para golpearla (los pies miden 0,2 de radio).
@export var distancia_minima: float = 0.5
## Parte del camino que el pase de la IA va por el aire (el resto rueda). Más bajo = pase más suave.
@export_range(0.2, 1.0) var vuelo_pase: float = 0.45
## Si la pelota queda a menos de esto (m) de su camino, la rodea.
@export var distancia_rodeo: float = 0.75
## Si le faltan más de estos metros para llegar a donde va, corre (como un humano manteniendo Correr).
@export var distancia_correr: float = 3.0

@export_group("Apoyo sin pelota (que no se vean de palo)")
## Zona muerta: no se reubica mientras su lugar ideal no se aleje más que esto (m) de donde ya fue.
## Se sortea por jugador entre x e y (así cada uno aguanta distinto). 0 = se reubica con cada paso (como antes).
@export var margen_reubicar: Vector2 = Vector2(1.2, 2.4)
## Segundos que tarda en reaccionar cuando su lugar ideal se salió de la zona muerta (sorteado cada vez entre x e y).
@export var retraso_reubicar: Vector2 = Vector2(0.25, 0.9)
## Variación propia de cada jugador (sorteada al empezar): ± metros a la distancia de apoyo y ± grados alrededor
## de la pelota. Así no quedan todos a la misma distancia ni en fila.
@export var variacion_distancia: float = 1.0
@export var variacion_angulo: float = 20.0

@export_group("Goles (lo primero)")
## A menos de esta distancia del arco (m) a veces busca un gol de lujo (cabezazo o chilena).
@export var distancia_lujo: float = 8.0
## Probabilidad (0–1) de buscar una chilena: domina 3 veces (las cargas), la sube recta y se tira de espaldas al arco.
@export_range(0.0, 1.0) var probabilidad_chilena: float = 0.15
## Probabilidad (0–1) de buscar un cabezazo: la sube con una dominada cargada y remata de cabeza.
@export_range(0.0, 1.0) var probabilidad_cabezazo: float = 0.3
## Solo da un pase si está lejos del arco y un compañero está al menos esto (m) más cerca; si no, remata.
@export var ventaja_pase: float = 2.0
## A qué parte del medio ancho del arco apunta el remate, hacia el palo que el arquero deja libre (0 = al centro, 1 = al palo).
@export_range(0.0, 1.0) var apuntar_al_palo: float = 0.85
## A qué altura (m desde los pies) espera la pelota para el cabezazo y para la chilena.
@export var altura_cabezazo: float = 1.6
@export var altura_chilena: float = 1.5

@export_group("Pases al humano")
## Probabilidad (0–1) de que, cuando le toca, levante la pelota y se la pase al jugador SIN IA (el humano), esté donde
## esté. El arquero IA también le saca a él con esta probabilidad. 0 = como antes (goles primero). 1 = siempre a él.
@export_range(0.0, 1.0) var probabilidad_pase_humano: float = 0.6

## [mixto-kurt] Si un humano lleva estos segundos sin moverse, la IA hace como si no estuviera: le quita la pelota
## que le quedaba cerca y no se la pasa. Apenas se mueve vuelve a contar. 0 = nunca (la IA siempre lo espera).
@export var segundos_humano_quieto: float = 4.0

@export_group("Muros")
## Distancia (m) que deja entre su centro y un muro cuando su lugar ideal queda detrás de él (el cuerpo mide 0,22 de radio).
@export var margen_muro: float = 0.35
## Con la pelota pegada a un muro, cuántos grados contra la pared le pega (rebota hacia la cancha). Menos de ~30 no cabe.
@export_range(30.0, 80.0) var angulo_banda: float = 40.0
## Si lleva estos segundos empujando sin avanzar (trabado contra algo), le pega igual hacia donde mira.
@export var segundos_trabado: float = 1.0

@export_group("Arquero")
## Dónde se para el arquero: esta distancia (m) delante de la línea del arco.
@export var distancia_linea: float = 1.0
## Hasta dónde se corre a los costados: parte de la mitad del ancho del arco (1 = hasta el palo).
@export_range(0.0, 1.0) var cobertura: float = 0.7
## Distancia (m) a la que un tiro que viene al arco le hace estirar las manos.
@export var distancia_atajar: float = 3.0
## [mixto 2026-12-14] Atajar es APRETAR justo (como el humano): la IA aprieta cuando la pelota está a menos de esto (m).
## Más grande = aprieta antes y la ataja menos (la rechaza más).
@export var distancia_apretar_atajar: float = 1.1
## [mixto 2026-12-14] Probabilidad (0 a 1) de que la IA apriete a tiempo en cada tiro. Si no, la pelota le pega y la
## rechaza lejos (o entra). Más bajo = ataja menos directo.
@export_range(0.0, 1.0) var probabilidad_atajar: float = 0.4
## Si un tiro que viene va a pasar a más de esto (m) a su costado, se tira (salto + lado, como un humano).
@export var distancia_estirada: float = 1.0

var _pelota: RigidBody3D
var _arco: Node3D
var _teclado: Node
# Quién la tocó último y si la pelota picó después (para no hacer doble toque).
var _ultimo_toque: Node = null
var _pico: bool = false
var _fue_golpe: bool = false  # [+turbo] el último que la tocó le pegó con botón (no fue un roce)
# Plan del próximo toque: golpe ("Dominar", "Pase", "Remate"), a quién, errores sorteados y si espera el punto dulce.
var _plan: String = ""
var _receptor: Node3D = null
var _error: Vector3 = Vector3.ZERO
var _error_apuntar: float = 0.0
var _paciente: bool = true
var _dominadas: int = 0
var _dominadas_meta: int = 0
var _objetivo: Vector3 = Vector3.ZERO
var _reaccion_hasta_ms: int = 0
var _venia: bool = false  # el tiro venía al arco en el ciclo anterior
var _atajara: bool = true  # en este tiro, ¿aprieta a tiempo? (se sortea al empezar a venir)
var _lugar_espera: Vector3 = Vector3.ZERO
var _con_pelota_desde_ms: int = -1
var _lujo: String = ""  # gol de lujo que busca en esta jugada: "", "cabeza" o "chilena"
var _trabado_desde_ms: int = -1  # desde cuándo empuja sin avanzar (−1 = no está trabado)
var _al_humano: bool = false  # en esta jugada se la pasa al jugador sin IA
var _blanco_saque: Node3D = null  # a quién le saca el arquero (se elige al tomar la pelota)
# [mixto] Apoyo sin pelota: el lugar al que ya fue, desde cuándo puede moverse otra vez y su variación propia.
var _apoyo: Vector3 = Vector3.INF  # INF = todavía no eligió (va directo la primera vez)
var _reubicar_ms: int = -1
var _margen_propio: float = 0.0
var _distancia_propia: float = 0.0
var _angulo_propio: float = 0.0
# [mixto] Guardados al empezar (antes se buscaban en cada cuadro): el auto, la cancha y los jugadores de campo.
var _auto: Node = null
var _cancha: Node = null
var _proxima_busqueda_ms: int = 0
var _campo: Array = []
var _campo_cuadro: int = -1


func _ready() -> void:
	process_physics_priority = -1  # como el Control: decide antes de que el jugador se mueva
	if perfil == null:
		perfil = PERFILES.pick_random()
	_margen_propio = randf_range(margen_reubicar.x, margen_reubicar.y)
	_distancia_propia = distancia_apoyo + randf_range(-variacion_distancia, variacion_distancia)
	_angulo_propio = deg_to_rad(randf_range(-variacion_angulo, variacion_angulo))
	_teclado = jugador.get_node_or_null("Control")
	activar(activa)
	jugador.golpeo.connect(_al_golpear_yo)
	_conectar.call_deferred()


## Prende o apaga la IA (apagada, vuelve a mandar el teclado).
func activar(si: bool) -> void:
	activa = si
	if _teclado != null:
		_teclado.set_physics_process(not si)
	jugador.direccion_deseada = Vector3.ZERO


func _conectar() -> void:
	_pelota = jugador.pelota()
	_arco = get_tree().get_first_node_in_group("arco") as Node3D
	_lugar_espera = jugador.global_position
	if _pelota == null:
		return
	_pelota.golpeada.connect(_al_tocar_pelota)
	_pelota.toco_piso.connect(func(): _pico = true)
	_pelota.reiniciada.connect(_al_reiniciar)


func _al_tocar_pelota(por: Node, golpe: String) -> void:
	_fue_golpe = " " in golpe or (por == _ultimo_toque and _fue_golpe)
	_ultimo_toque = por
	_pico = false
	if por != jugador:
		_reaccion_hasta_ms = Time.get_ticks_msec() + int(perfil.tiempo_reaccion * 1000.0)
		_dominadas = 0
		_nuevo_plan()


func _al_golpear_yo(golpe: String, _calidad: float) -> void:
	_dominadas = _dominadas + 1 if golpe == "dominar" else 0
	_nuevo_plan()


func _al_reiniciar() -> void:
	_ultimo_toque = null
	_fue_golpe = false
	_pico = false
	_dominadas = 0
	_nuevo_plan()
	_apoyo = Vector3.INF
	_reubicar_ms = -1
	# El árbitro ya puso a todos en su lugar: ese es el lugar de espera.
	(func(): _lugar_espera = jugador.global_position).call_deferred()


## Sortea los errores del próximo toque (el golpe se elige cuando le toque).
func _nuevo_plan() -> void:
	_plan = ""
	var angulo := randf() * TAU
	_error = Vector3(cos(angulo), 0.0, sin(angulo)) * randf() * perfil.error_posicion
	_error_apuntar = randf_range(-1.0, 1.0) * perfil.error_apuntar
	_paciente = randf() < perfil.precision
	if _dominadas == 0:
		_dominadas_meta = randi_range(perfil.dominadas_min, perfil.dominadas_max)
		# GOLES PRIMERO: cerca del arco, a veces busca un gol de lujo; si no, domina poco y remata.
		_lujo = ""
		# PASES AL HUMANO: a veces la levanta y se la da al jugador sin IA (en vez de buscar el gol).
		_al_humano = _humano() != null and randf() < probabilidad_pase_humano
		if _al_humano:
			_dominadas_meta = mini(_dominadas_meta, 1)
		elif _arco != null and _a_distancia_del_arco(jugador.global_position) < distancia_lujo:
			var suerte := randf()
			if suerte < probabilidad_chilena and not jugador.esta_lesionado():
				_lujo = "chilena"
				var cargas := jugador.get_node_or_null("Cargas")
				_dominadas_meta = (cargas.maximo if cargas != null else 3) + 1  # las cargas y una más, cargada, la sube recta para tirarse
			elif suerte < probabilidad_chilena + probabilidad_cabezazo:
				_lujo = "cabeza"
				_dominadas_meta = 1  # una dominada cargada la sube a la altura de la frente
			else:
				_dominadas_meta = mini(_dominadas_meta, 1)
		if toque_unico:
			_lujo = ""
			_dominadas_meta = 0


func _physics_process(_delta: float) -> void:
	if not activa or _pelota == null:
		return
	jugador.fijar_mirada = false  # camina mirando hacia donde va, salvo cuando se acomoda o espera
	if jugador.al_arco:
		_jugar_arquero()
	else:
		_jugar_campo()


# ---------------------------------------------------------------- Jugador de campo

func _jugar_campo() -> void:
	if jugador.esta_en_el_suelo():
		# Haciendo la chilena (o tirado tras ella): no cambia de plan ni de mirada. Antes, al gastar las cargas
		# volvía al plan "Remate", se giraba hacia el arco en plena chilena y la pelota salía para el lado opuesto.
		jugador.direccion_deseada = Vector3.ZERO
		return
	# [mixto] Viene el auto (cancha Calle de Kurt) y está en la calle: lo primero es salirse, corriendo.
	var auto := _el_auto()
	var salida: Vector3 = auto.salida_para(jugador) if auto != null else Vector3.ZERO
	if salida != Vector3.ZERO:
		_caminar(jugador.global_position + salida * 3.0)
		jugador.corriendo = true
		return
	if _alguien_la_tiene_en_las_manos() or _prohibido(jugador) or _mas_cercano() != jugador:
		_esperar()
		return
	_apoyo = Vector3.INF  # le toca la pelota: al volver a esperar elige su lugar de nuevo
	if Time.get_ticks_msec() < _reaccion_hasta_ms:
		_caminar(_objetivo)  # todavía reaccionando: sigue hacia donde iba
		return
	# Gol de lujo que ya no se puede (perdió las cargas o la pelota bajó de la frente): vuelve al remate normal.
	if (_lujo == "chilena" and _dominadas >= _dominadas_meta and not _tiene_cargas()) \
			or (_lujo == "cabeza" and _plan == "Remate" and _pelota.linear_velocity.y < 0.0 and jugador.altura_sobre_pies(_pelota) < 1.2):
		_lujo = ""
		_plan = ""
	# RECIBIR: una pelota rápida de otro (pase, rebote) se recibe de frente y dominando (levantándola).
	var recibiendo := _va_rapida() and _ultimo_toque != jugador
	if recibiendo and not toque_unico:
		_plan = "Dominar"
	elif _plan == "":
		_elegir_golpe(_punto_para(jugador))
	# Cabezazo y chilena esperan la pelota más arriba (frente o sobre la cabeza), no en los pies.
	var altura_objetivo := altura_golpe
	if _plan == "Chilena":
		altura_objetivo = altura_chilena
	elif _plan == "Remate" and _lujo == "cabeza":
		altura_objetivo = altura_cabezazo
	var punto := _punto_para(jugador, altura_objetivo)
	var v := _pelota.linear_velocity
	var hacia := -Vector3(v.x, 0.0, v.z).normalized() if recibiendo and not toque_unico else _direccion_del_golpe(punto)
	if _plan == "Chilena":
		hacia = -hacia  # de espaldas al arco: la chilena sale hacia la espalda
	var distancia_ideal: float = jugador.get_node("Golpes/" + _plan).distancia_ideal
	if _plan == "Remate" and _lujo == "cabeza":
		distancia_ideal = jugador.get_node("Golpes/Remate").distancia_ideal_cabeza
	_objetivo = punto - hacia * distancia_ideal + _error
	# Nunca pararse encima de la pelota (los pies la tocarían sin querer).
	var separacion := _objetivo - punto
	separacion.y = 0.0
	if separacion.length() < distancia_minima:
		_objetivo = punto + (separacion.normalized() if separacion.length() > 0.01 else -hacia) * distancia_minima
	# Pelota pegada a un muro: su lugar ideal queda detrás de la pared. Como una persona, la pasa en diagonal
	# contra el muro (rebota hacia la cancha) desde un lugar donde cabe; en una esquina, contra la esquina.
	var muro := _muro_entre(punto, _objetivo)
	if not recibiendo and not muro.is_empty():
		var hacia_cancha: Vector3 = muro.normal
		var a_lo_largo := hacia - hacia_cancha * hacia.dot(hacia_cancha)
		if a_lo_largo.length() < 0.1:
			a_lo_largo = hacia_cancha.cross(Vector3.UP)
		hacia = (a_lo_largo.normalized() * cos(deg_to_rad(angulo_banda)) - hacia_cancha * sin(deg_to_rad(angulo_banda))).normalized()
		if _plan == "Dominar":
			_plan = "Pase"  # dominar contra la pared no la saca de ahí
		distancia_ideal = jugador.get_node("Golpes/" + _plan).distancia_ideal
		_objetivo = punto - hacia * distancia_ideal
		var esquina := _muro_entre(punto, _objetivo)
		if not esquina.is_empty():
			_objetivo = esquina.lugar
			var hacia_bola := Vector3(punto.x - _objetivo.x, 0.0, punto.z - _objetivo.z)
			if hacia_bola.length() > 0.05:
				hacia = hacia_bola.normalized()
	_caminar(_rodeando(_objetivo))
	_intentar(hacia, distancia_ideal, recibiendo)


## Si la pelota está en el camino hacia "destino", primero va a un costado de ella (la rodea).
func _rodeando(destino: Vector3) -> Vector3:
	var desde := jugador.global_position
	var bola := _pelota.global_position
	var tramo := destino - desde
	tramo.y = 0.0
	if tramo.length() < 0.05:
		return destino
	var f := clampf((bola - desde).dot(tramo) / tramo.length_squared(), 0.0, 1.0)
	var cerca := desde + tramo * f
	var lado := Vector3(cerca.x - bola.x, 0.0, cerca.z - bola.z)
	if f <= 0.0 or f >= 1.0 or lado.length() > distancia_rodeo:
		return destino
	if lado.length() < 0.01:
		lado = tramo.cross(Vector3.UP)
	return Vector3(bola.x, desde.y, bola.z) + lado.normalized() * (distancia_rodeo + 0.2)


## Rápida = un pase o un tiro en camino (no una dominada, que sube casi recta).
func _va_rapida() -> bool:
	return Vector2(_pelota.linear_velocity.x, _pelota.linear_velocity.z).length() > 2.5


## Dónde le conviene a "quien" tomar la pelota: donde baja a la altura de golpe y, si va rápida,
## el punto de su camino más cercano a "quien" (así el receptor de un pase sale a cortarla).
func _punto_para(quien: Node3D, altura: float = -1.0) -> Vector3:
	var punto := _punto_de_golpe(altura_golpe if altura < 0.0 else altura)
	if _va_rapida():
		var camino := Vector3(_pelota.linear_velocity.x, 0.0, _pelota.linear_velocity.z).normalized()
		punto += camino * clampf((quien.global_position - punto).dot(camino), 0.0, 8.0)
		punto.y = jugador.global_position.y
	return punto


## Dónde estará la pelota cuando baje a "altura" (m desde los pies; si rueda: un poco más adelante en su camino).
func _punto_de_golpe(altura: float) -> Vector3:
	var p := _pelota.global_position
	var v := _pelota.linear_velocity
	var g: float = float(ProjectSettings.get_setting("physics/3d/default_gravity")) * _pelota.gravity_scale
	var sobre := p.y - (_pies() + altura)
	var discriminante := v.y * v.y + 2.0 * g * sobre
	var t := 0.25
	if sobre > 0.02 and discriminante > 0.0:
		t = (v.y + sqrt(discriminante)) / g
	var punto := p + Vector3(v.x, 0.0, v.z) * t
	punto.y = jugador.global_position.y
	return punto


## GOLES PRIMERO: domina lo que planeó y después remata (o se tira la chilena). Solo da un pase si está lejos del
## arco y un compañero está bastante más cerca ("ventaja_pase"); si no, remata igual desde donde esté.
func _elegir_golpe(punto: Vector3) -> void:
	_receptor = _mejor_ubicado(punto)
	var distancia := _a_distancia_del_arco(punto)
	if _al_humano and is_instance_valid(_humano()):
		_receptor = _humano()
	if _dominadas < _dominadas_meta:
		_plan = "Dominar"
	elif _al_humano and _receptor != null:
		_plan = "Pase"
	elif _lujo == "chilena":
		_plan = "Chilena"
	elif _lujo == "cabeza" or distancia < perfil.distancia_remate or _receptor == null:
		_plan = "Remate"
	else:
		_plan = "Pase"


## El compañero de cancha que está al menos "ventaja_pase" m más cerca del arco que "punto" (el más cercano al arco), o null.
func _mejor_ubicado(punto: Vector3) -> Node3D:
	var mejor: Node3D = null
	var mejor_distancia := _a_distancia_del_arco(punto) - ventaja_pase
	for j in _jugadores_de_campo():
		if j == jugador:
			continue
		var d := _a_distancia_del_arco(j.global_position)
		if d < mejor_distancia:
			mejor = j
			mejor_distancia = d
	return mejor


## GOLES PRIMERO: apunta al palo que el arquero deja más libre ("apuntar_al_palo" del medio ancho del arco), no al centro.
## Devuelve cuánto correrse del centro, a lo ancho del arco (m).
func _lado_libre() -> float:
	var arquero: Node3D = null
	for j in get_tree().get_nodes_in_group("jugadores"):
		if j.al_arco:
			arquero = j
	var medio: float = (_arco.get("ancho") if _arco.get("ancho") != null else 3.0) * 0.5 * apuntar_al_palo
	if arquero == null:
		return 0.0
	var donde := (arquero.global_position - _arco.global_position).dot(_arco.global_basis.x)
	return -medio if donde > 0.0 else medio


## Hacia dónde quiere mandar la pelota: al compañero (pase) o al arco (remate y dominadas).
func _direccion_del_golpe(punto: Vector3) -> Vector3:
	var destino := _arco.global_position + _arco.global_basis.x * (_lado_libre() + _error_apuntar) if _arco != null else Vector3.FORWARD * 20.0
	if _plan == "Pase" and is_instance_valid(_receptor):
		destino = _receptor.global_position
	var hacia := destino - punto
	hacia.y = 0.0
	return hacia.normalized() if hacia.length() > 0.01 else jugador.mirando


## Golpea cuando la pelota está donde la quiere (o apenas puede, si este toque no es "paciente").
## "recibiendo": control de primera, golpea apenas la pelota entra a una zona (si espera, le pega en el cuerpo).
func _intentar(hacia: Vector3, distancia_ideal: float, recibiendo: bool = false) -> void:
	jugador.mirar_hacia(hacia)
	# Cerca de su lugar se acomoda sin girar hacia donde camina (así queda mirando hacia donde golpeará).
	jugador.fijar_mirada = jugador.global_position.distance_to(_objetivo) < 1.5
	if _plan == "Chilena":
		_intentar_chilena()
		return
	if not jugador.golpe_listo(_plan):
		return
	if _plan == "Remate" and _lujo == "cabeza":
		# Cabezazo: espera que la pelota esté en la frente (y mirar al arco).
		if jugador.zona_de_la_pelota() == "frente" and jugador.mirando.dot(hacia) > 0.8:
			jugador.intentar_golpe(_plan, _carga())
		return
	var altura: float = jugador.altura_sobre_pies(_pelota)
	var en_el_piso: bool = altura < _pelota.radio() + 0.05 and absf(_pelota.linear_velocity.y) < 0.5
	var bajando: bool = _pelota.linear_velocity.y < 0.0
	var rodando: bool = en_el_piso and Vector2(_pelota.linear_velocity.x, _pelota.linear_velocity.z).length() > 0.4
	var listo := false
	if rodando or recibiendo:
		listo = true  # rodando o recibiendo: apenas entra a la zona (si espera, la toca sin querer con el cuerpo)
	elif en_el_piso:
		var ideal := jugador.global_position + hacia * distancia_ideal
		var llego := Vector2(jugador.global_position.x - _objetivo.x, jugador.global_position.z - _objetivo.z).length() < 0.1
		listo = not _paciente or llego or Vector2(_pelota.global_position.x - ideal.x, _pelota.global_position.z - ideal.z).length() < tolerancia
	elif bajando:
		listo = not _paciente or altura <= altura_golpe + 0.05
	# Gira de a poco: si todavía no mira hacia donde quiere mandarla, espera (salvo rodando o recibiendo).
	if not (rodando or recibiendo) and jugador.mirando.dot(hacia) < 0.9:
		listo = false
	# Seguro: trabado contra algo (muro, otro jugador) hace rato = le pega igual, hacia donde mira.
	if _trabado_desde_ms >= 0 and Time.get_ticks_msec() - _trabado_desde_ms > int(segundos_trabado * 1000.0):
		listo = true
	if listo:
		if toque_unico:
			jugador.anticipo_golpe = randf() * (1.0 - perfil.precision) * error_timing
		jugador.intentar_golpe(_plan, _carga())
		jugador.anticipo_golpe = -1.0


## Chilena (con las cargas y la pelota subida recta): de espaldas al arco, la empieza (mantener Remate + Saltar,
## igual que un humano: jugador.chilena()) cuando calcula que la pelota estará a la altura de la patada justo cuando
## patee. Si la pelota ya bajó demasiado, igual se tira (y se cae).
func _intentar_chilena() -> void:
	if not jugador.is_on_floor() or jugador.esta_en_el_suelo():
		return
	var chilena := jugador.get_node("Golpes/Chilena")
	var t: float = (chilena.patada_desde + chilena.patada_hasta) * 0.5 - chilena.inicio_animacion
	t /= maxf(chilena.velocidad_animacion, 0.05)
	var g: float = float(ProjectSettings.get_setting("physics/3d/default_gravity")) * _pelota.gravity_scale
	var altura: float = jugador.altura_sobre_pies(_pelota)
	var altura_al_patear: float = altura + _pelota.linear_velocity.y * t - 0.5 * g * t * t
	var lado := Vector3(_pelota.global_position.x - jugador.global_position.x, 0.0, _pelota.global_position.z - jugador.global_position.z)
	var de_espaldas: bool = jugador.mirando.dot(-_direccion_al_arco()) > 0.7
	if de_espaldas and lado.length() < 0.8 and absf(altura_al_patear - chilena.altura_ideal) < 0.3:
		jugador.chilena()
	elif altura < 1.0 and _pelota.linear_velocity.y < 0.0:
		jugador.chilena()  # la pelota ya bajó: igual se tira (se cae)


func _direccion_al_arco() -> Vector3:
	if _arco == null:
		return Vector3.FORWARD
	var hacia := _arco.global_position - jugador.global_position
	hacia.y = 0.0
	return hacia.normalized()


func _tiene_cargas() -> bool:
	var cargas := jugador.get_node_or_null("Cargas")
	return cargas != null and cargas.tiene_4_cargas


func _carga() -> float:
	match _plan:
		"Dominar":
			# La última dominada antes de un gol de lujo va cargada: sube recta, a la frente o sobre la cabeza.
			return 1.0 if _lujo != "" and _dominadas == _dominadas_meta - 1 else 0.0
		"Remate":
			return perfil.fuerza_remate
		"Pase":
			if not is_instance_valid(_receptor):
				return 0.5
			var pase := jugador.get_node("Golpes/Pase")
			var distancia := jugador.global_position.distance_to(_receptor.global_position)
			# Vuela "vuelo_pase" del camino y rueda el resto. Alcance de un tiro: v² · sen(2·ángulo) / g.
			var rapidez := sqrt(9.8 * distancia * vuelo_pase / sin(deg_to_rad(2.0 * pase.angulo_pase)))
			return clampf((rapidez / pase.rapidez_pase - pase.fuerza_sin_carga) / (1.0 - pase.fuerza_sin_carga), 0.0, 1.0)
	return 0.0


## No le toca: se ofrece de apoyo a "distancia_apoyo" de la pelota (del lado de su lugar de inicio, para
## que los jugadores no se amontonen), mirando la pelota y sin acercarse a ella.
## [mixto] Sin sincronizarse: cada uno tiene su distancia y ángulo propios, no se mueve mientras su lugar ideal
## quede dentro de su zona muerta (margen_reubicar) y, cuando sale, reacciona con un retraso sorteado.
func _esperar() -> void:
	var bola := _pelota.global_position
	var lejos := jugador.global_position - bola
	lejos.y = 0.0
	if lejos.length() < distancia_respeto:
		_apoyo = Vector3.INF  # muy cerca de la pelota: se aleja ya, sin zona muerta
		_caminar(jugador.global_position + lejos.normalized())
	else:
		var lado := _lugar_espera - bola
		lado.y = 0.0
		var hacia := (lado.normalized() if lado.length() > 0.5 else lejos.normalized()).rotated(Vector3.UP, _angulo_propio)
		var ideal := _dentro_de_la_cancha(bola + hacia * _distancia_propia)
		ideal.y = jugador.global_position.y
		var ahora := Time.get_ticks_msec()
		if _apoyo == Vector3.INF:
			_apoyo = ideal
		elif Vector2(ideal.x - _apoyo.x, ideal.z - _apoyo.z).length() <= _margen_propio:
			_reubicar_ms = -1  # sigue dentro de su zona muerta: se queda donde está
		elif _reubicar_ms < 0:
			_reubicar_ms = ahora + int(randf_range(retraso_reubicar.x, retraso_reubicar.y) * 1000.0)
		elif ahora >= _reubicar_ms:
			_apoyo = ideal
			_reubicar_ms = -1
		_apoyo.y = jugador.global_position.y
		_caminar(_apoyo)
	jugador.mirar_hacia(bola - jugador.global_position)
	jugador.fijar_mirada = true  # se reubica mirando la pelota


# ---------------------------------------------------------------- Arquero

func _jugar_arquero() -> void:
	if jugador.tiene_pelota_en_manos():
		_sacar()
		return
	_con_pelota_desde_ms = -1
	if _arco == null:
		return
	var base := _arco.global_position + _arco.global_basis.z * distancia_linea
	base.y = jugador.global_position.y
	var p := _pelota.global_position
	var v := _pelota.linear_velocity
	var al_arco_z := (base - p).dot(_arco.global_basis.z)  # > 0: la pelota está delante del arco
	var viene := v.dot(-_arco.global_basis.z) > 1.5 and al_arco_z < 0.0
	if viene and not _venia:
		_atajara = randf() < probabilidad_atajar  # un sorteo por tiro
	_venia = viene
	if Time.get_ticks_msec() >= _reaccion_hasta_ms:
		var destino: Vector3
		if viene:
			# Dónde cruzará la pelota la línea del arquero.
			var t := (base - p).dot(_arco.global_basis.z) / v.dot(_arco.global_basis.z)
			destino = base + _arco.global_basis.x * ((p + v * maxf(t, 0.0) - base).dot(_arco.global_basis.x))
		else:
			var hacia := p - base
			hacia.y = 0.0
			destino = base + hacia.normalized() * minf(perfil.salida_arquero, maxf(hacia.length() - 1.0, 0.0))
		var lateral := clampf((destino - _arco.global_position).dot(_arco.global_basis.x), -_medio_ancho(), _medio_ancho())
		var adelante := (destino - _arco.global_position).dot(_arco.global_basis.z)
		_objetivo = _arco.global_position + _arco.global_basis.x * lateral + _arco.global_basis.z * adelante + _error
		_objetivo.y = jugador.global_position.y
	_caminar(_objetivo)
	jugador.mirar_hacia(p - jugador.global_position)
	jugador.fijar_mirada = true  # se corre de lado mirando la pelota
	if viene and p.distance_to(jugador.global_position) < distancia_atajar:
		if _atajara and p.distance_to(jugador.global_position) < distancia_apretar_atajar:
			jugador.intentar_atajar()  # ventana corta + enfriamiento, como el humano
		# Si no alcanza caminando, se tira hacia ese lado (salto + lado, igual que un humano).
		var falta := _objetivo - jugador.global_position
		falta.y = 0.0
		var lado: Vector3 = falta - jugador.mirando * falta.dot(jugador.mirando)
		if lado.length() > distancia_estirada and jugador.is_on_floor() and not jugador.esta_en_estirada():
			jugador.direccion_deseada = lado.normalized()
			jugador.saltar()


## Con la pelota en las manos: espera un poco, mira a un jugador y la lanza (quema si puede).
func _sacar() -> void:
	jugador.direccion_deseada = Vector3.ZERO
	var ahora := Time.get_ticks_msec()
	if _con_pelota_desde_ms < 0:
		_con_pelota_desde_ms = ahora
		# PASES AL HUMANO: a veces le saca al jugador sin IA; si no, al compañero más cercano.
		_blanco_saque = _humano() if randf() < probabilidad_pase_humano else null
		if _blanco_saque == null:
			_blanco_saque = _companero_mas_cercano()
	if is_instance_valid(_blanco_saque):
		jugador.mirar_hacia(_blanco_saque.global_position - jugador.global_position)
	if ahora - _con_pelota_desde_ms >= int(perfil.espera_saque * 1000.0):
		_con_pelota_desde_ms = -1
		jugador.intentar_golpe("Remate" if jugador.puede_quemar else "Pase")


# ---------------------------------------------------------------- Ayudantes

func _caminar(destino: Vector3) -> void:
	# [mixto] Pasa el auto y su camino cruza la calle: se queda QUIETO en la orilla (sin caminar en el lugar).
	var auto := _el_auto()
	if auto != null and auto.cruzaria_la_calle(jugador, destino):
		jugador.direccion_deseada = Vector3.ZERO
		jugador.corriendo = false
		_trabado_desde_ms = -1
		return
	var falta := destino - jugador.global_position
	falta.y = 0.0
	if falta.length() < 0.06:
		jugador.direccion_deseada = Vector3.ZERO
	else:
		jugador.direccion_deseada = falta.normalized() * clampf(falta.length() / 0.35, 0.25, 1.0) * perfil.rapidez
	jugador.corriendo = falta.length() > distancia_correr
	# Trabado = quiere avanzar (le faltan más de 0,3 m) pero casi no se mueve.
	var empuja := falta.length() > 0.3 and Vector2(jugador.velocity.x, jugador.velocity.z).length() < 0.2 and jugador.is_on_floor()
	if not empuja:
		_trabado_desde_ms = -1
	elif _trabado_desde_ms < 0:
		_trabado_desde_ms = Time.get_ticks_msec()


## ¿Hay un muro (capa 1, mundo) entre "desde" y "hasta" (más el margen)? Vacío = no. Si hay:
## "lugar" = el último punto antes del muro y "normal" = hacia dónde mira la pared (hacia la cancha, horizontal).
func _muro_entre(desde: Vector3, hasta: Vector3) -> Dictionary:
	var tramo := Vector3(hasta.x - desde.x, 0.0, hasta.z - desde.z)
	if tramo.length() < 0.01:
		return {}
	var dir := tramo.normalized()
	var altura := Vector3(0.0, jugador.global_position.y - desde.y, 0.0)  # a la altura del centro del jugador
	var rayo := PhysicsRayQueryParameters3D.create(desde + altura, hasta + altura + dir * margen_muro, 1)
	var choque := jugador.get_world_3d().direct_space_state.intersect_ray(rayo)
	if choque.is_empty():
		return {}
	var lugar: Vector3 = choque.position - dir * margen_muro
	var normal := Vector3(choque.normal.x, 0.0, choque.normal.z)
	return {"lugar": Vector3(lugar.x, hasta.y, lugar.z), "normal": normal.normalized() if normal.length() > 0.1 else -dir}


func _pies() -> float:
	return jugador.global_position.y - jugador.media_altura


func _jugadores_de_campo() -> Array:
	var cuadro := Engine.get_physics_frames()
	if cuadro != _campo_cuadro:  # una vez por cuadro de física, aunque se pregunte varias veces
		_campo_cuadro = cuadro
		_campo = get_tree().get_nodes_in_group("jugadores").filter(func(j): return not j.al_arco)
		var ahora := Time.get_ticks_msec()
		for j in _campo:  # [mixto-kurt] cuándo se movió cada uno por última vez (ver _quieto())
			if not j.has_meta("movio_ms") or j.direccion_deseada.length_squared() > 0.0025:
				j.set_meta("movio_ms", ahora)
	return _campo


## [mixto-kurt] Un humano (sin IA) que lleva segundos_humano_quieto sin moverse: la IA no lo espera ni se la pasa.
func _quieto(j: Node) -> bool:
	if segundos_humano_quieto <= 0.0 or j == jugador:
		return false
	var ia: Node = j.get_node_or_null("IA")
	if ia != null and ia.activa:
		return false
	return Time.get_ticks_msec() - int(j.get_meta("movio_ms", Time.get_ticks_msec())) > int(segundos_humano_quieto * 1000.0)


## No puede tocarla: fue el último y la pelota picó (sería doble toque), o le pegó y se juega a un toque (+turbo).
func _prohibido(quien: Node) -> bool:
	return quien == _ultimo_toque and (_pico or (toque_unico and _fue_golpe))


## El jugador de campo (humano o IA) más cercano a su punto para tomar la pelota. No cuenta al que no puede
## tocarla, ni al que la acaba de patear (va rápida y fue el último): ese no persigue su propio pase.
func _mas_cercano() -> Node:
	var mejor: Node = null
	var mejor_distancia := INF
	for j in _jugadores_de_campo():
		if _prohibido(j) or (j == _ultimo_toque and _va_rapida()) or _quieto(j):  # [mixto-kurt] _quieto
			continue
		var punto := _punto_para(j)
		var d: float = Vector2(j.global_position.x - punto.x, j.global_position.z - punto.z).length()
		if d < mejor_distancia:
			mejor = j
			mejor_distancia = d
	return mejor


## El jugador de cancha SIN IA (el humano), o null si no hay. Si hay varios, el más cercano.
func _humano() -> Node3D:
	var mejor: Node3D = null
	for j in _jugadores_de_campo():
		var ia: Node = j.get_node_or_null("IA")
		if j == jugador or (ia != null and ia.activa) or _quieto(j):  # [mixto-kurt] al quieto no se la pasa
			continue
		if mejor == null or j.global_position.distance_to(jugador.global_position) < mejor.global_position.distance_to(jugador.global_position):
			mejor = j
	return mejor


func _companero_mas_cercano() -> Node3D:
	var mejor: Node3D = null
	for j in _jugadores_de_campo():
		if j != jugador and (mejor == null or j.global_position.distance_to(jugador.global_position) < mejor.global_position.distance_to(jugador.global_position)):
			mejor = j
	return mejor


func _alguien_la_tiene_en_las_manos() -> bool:
	for j in get_tree().get_nodes_in_group("arquero"):
		if j.tiene_pelota_en_manos():
			return true
	return false


func _a_distancia_del_arco(punto: Vector3) -> float:
	return INF if _arco == null else Vector2(punto.x - _arco.global_position.x, punto.z - _arco.global_position.z).length()


func _medio_ancho() -> float:
	var ancho: float = _arco.get("ancho") if _arco.get("ancho") != null else 3.0
	return ancho * 0.5 * cobertura


## [mixto] Deja un lugar de apoyo dentro de la cancha: la que avisa su área (canchas de Kurt, grupo "cancha") o, si
## ninguna la avisa, el cuadrado de siempre (limite_apoyo).
func _dentro_de_la_cancha(lugar: Vector3) -> Vector3:
	var cancha := _la_cancha()
	var area: Rect2 = cancha.get("area_de_juego") if cancha != null and cancha.get("area_de_juego") is Rect2 else Rect2()
	if area.size == Vector2.ZERO:
		lugar.x = clampf(lugar.x, -limite_apoyo, limite_apoyo)
		lugar.z = clampf(lugar.z, -limite_apoyo, limite_apoyo)
		return lugar
	area = area.grow(-margen_apoyo)
	var hasta_z := area.end.y
	if _arco != null:
		hasta_z = minf(hasta_z, _arco.global_position.z + lejos_del_arco)
	lugar.x = clampf(lugar.x, area.position.x, area.end.x)
	lugar.z = clampf(lugar.z, area.position.y, hasta_z)
	return lugar


## [mixto] El auto de la Calle (grupo "auto") y la cancha (grupo "cancha"): se buscan una vez y quedan guardados.
## Si todavía no están (o la cancha no tiene auto), se vuelve a mirar como mucho una vez por segundo.
func _buscar_auto_y_cancha() -> void:
	var ahora := Time.get_ticks_msec()
	if (_en_juego(_auto) and _en_juego(_cancha)) or ahora < _proxima_busqueda_ms:
		return
	_proxima_busqueda_ms = ahora + 1000
	if not _en_juego(_auto):
		_auto = get_tree().get_first_node_in_group("auto")
	if not _en_juego(_cancha):
		_cancha = get_tree().get_first_node_in_group("cancha")


## [mixto-kurt] Existe y sigue en la escena. Al cambiar de cancha en el menú, la vieja sale del árbol un momento antes
## de borrarse: su auto seguía "válido" y la IA le preguntaba igual (se caía con "get_nodes_in_group on a null value").
func _en_juego(nodo) -> bool:
	return is_instance_valid(nodo) and nodo.is_inside_tree()


func _el_auto() -> Node:
	_buscar_auto_y_cancha()
	return _auto if _en_juego(_auto) else null


func _la_cancha() -> Node:
	_buscar_auto_y_cancha()
	return _cancha if _en_juego(_cancha) else null

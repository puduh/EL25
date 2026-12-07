# control_ia.gd — IA: un "Control" que aprieta los MISMOS botones que un humano (moverse, golpear, atajar).
# LARGO (~490 líneas): se acepta en la prueba porque jugador y arquero comparten la lectura de la pelota. En la
# versión base: separar ia_jugador.gd e ia_arquero.gd sobre una base común.
# Va en jugador.tscn como nodo "IA". Con "activa" encendida apaga el Control de teclado de ese jugador.
# JUGADOR: si es el más cercano a donde caerá la pelota, va, se ubica para dejarla en el punto dulce y golpea:
#   domina unas veces (según el perfil), y después pasa al compañero más cercano o remata si está cerca del arco.
#   Si no le toca, espera en su lugar. Nunca la toca si fue el último y la pelota picó (doble toque).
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
@export var limite_apoyo: float = 6.0
## Lo más cerca (m) que se para de la pelota para golpearla (los pies miden 0,2 de radio).
@export var distancia_minima: float = 0.5
## Parte del camino que el pase de la IA va por el aire (el resto rueda). Más bajo = pase más suave.
@export_range(0.2, 1.0) var vuelo_pase: float = 0.45
## Si la pelota queda a menos de esto (m) de su camino, la rodea.
@export var distancia_rodeo: float = 0.75
## Si le faltan más de estos metros para llegar a donde va, corre (como un humano manteniendo Correr).
@export var distancia_correr: float = 3.0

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
@export_range(0.0, 1.0) var cobertura: float = 0.85
## Distancia (m) a la que un tiro que viene al arco le hace estirar las manos.
@export var distancia_atajar: float = 4.0
## Si un tiro que viene va a pasar a más de esto (m) a su costado, se tira (salto + lado, como un humano).
@export var distancia_estirada: float = 1.0

var _pelota: RigidBody3D
var _arco: Node3D
var _teclado: Node
var _nombre_base: String = ""
# Quién la tocó último y si la pelota picó después (para no hacer doble toque).
var _ultimo_toque: Node = null
var _pico: bool = false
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
var _lugar_espera: Vector3 = Vector3.ZERO
var _con_pelota_desde_ms: int = -1
var _trabado_desde_ms: int = -1  # desde cuándo empuja sin avanzar (−1 = no está trabado)


func _ready() -> void:
	process_physics_priority = -1  # como el Control: decide antes de que el jugador se mueva
	if perfil == null:
		perfil = PERFILES.pick_random()
	_nombre_base = jugador.nombre_jugador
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
	jugador.nombre_jugador = "%s (IA %s)" % [_nombre_base, perfil.nombre] if si else _nombre_base


func _conectar() -> void:
	_pelota = jugador.pelota()
	_arco = get_tree().get_first_node_in_group("arco") as Node3D
	_lugar_espera = jugador.global_position
	if _pelota == null:
		return
	_pelota.golpeada.connect(_al_tocar_pelota)
	_pelota.toco_piso.connect(func(): _pico = true)
	_pelota.reiniciada.connect(_al_reiniciar)


func _al_tocar_pelota(por: Node, _golpe: String) -> void:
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
	_pico = false
	_dominadas = 0
	_nuevo_plan()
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
	var punto := _punto_para(jugador)
	if _alguien_la_tiene_en_las_manos() or _prohibido(jugador) or _mas_cercano() != jugador:
		_esperar()
		return
	if Time.get_ticks_msec() < _reaccion_hasta_ms:
		_caminar(_objetivo)  # todavía reaccionando: sigue hacia donde iba
		return
	# RECIBIR: una pelota rápida de otro (pase, rebote) se recibe de frente y dominando (levantándola).
	var recibiendo := _va_rapida() and _ultimo_toque != jugador
	if recibiendo:
		_plan = "Dominar"
	elif _plan == "":
		_elegir_golpe(punto)
	var v := _pelota.linear_velocity
	var hacia := -Vector3(v.x, 0.0, v.z).normalized() if recibiendo else _direccion_del_golpe(punto)
	var distancia_ideal: float = jugador.get_node("Golpes/" + _plan).distancia_ideal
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
func _punto_para(quien: Node3D) -> Vector3:
	var punto := _punto_de_golpe()
	if _va_rapida():
		var camino := Vector3(_pelota.linear_velocity.x, 0.0, _pelota.linear_velocity.z).normalized()
		punto += camino * clampf((quien.global_position - punto).dot(camino), 0.0, 8.0)
		punto.y = jugador.global_position.y
	return punto


## Dónde estará la pelota cuando baje a "altura_golpe" (si rueda: un poco más adelante en su camino).
func _punto_de_golpe() -> Vector3:
	var p := _pelota.global_position
	var v := _pelota.linear_velocity
	var g: float = float(ProjectSettings.get_setting("physics/3d/default_gravity")) * _pelota.gravity_scale
	var sobre := p.y - (_pies() + altura_golpe)
	var discriminante := v.y * v.y + 2.0 * g * sobre
	var t := 0.25
	if sobre > 0.02 and discriminante > 0.0:
		t = (v.y + sqrt(discriminante)) / g
	var punto := p + Vector3(v.x, 0.0, v.z) * t
	punto.y = jugador.global_position.y
	return punto


func _elegir_golpe(punto: Vector3) -> void:
	_receptor = _companero_mas_cercano()
	if _dominadas < _dominadas_meta:
		_plan = "Dominar"
	elif _receptor == null or _a_distancia_del_arco(punto) < perfil.distancia_remate:
		_plan = "Remate"
	else:
		_plan = "Pase"


## Hacia dónde quiere mandar la pelota: al compañero (pase) o al arco (remate y dominadas).
func _direccion_del_golpe(punto: Vector3) -> Vector3:
	var destino := _arco.global_position + _arco.global_basis.x * _error_apuntar if _arco != null else Vector3.FORWARD * 20.0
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
	if not jugador.golpe_listo(_plan):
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
		jugador.intentar_golpe(_plan, _carga())


func _carga() -> float:
	match _plan:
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
func _esperar() -> void:
	var bola := _pelota.global_position
	var lejos := jugador.global_position - bola
	lejos.y = 0.0
	if lejos.length() < distancia_respeto:
		_caminar(jugador.global_position + lejos.normalized())
	else:
		var lado := _lugar_espera - bola
		lado.y = 0.0
		var apoyo := bola + (lado.normalized() if lado.length() > 0.5 else lejos.normalized()) * distancia_apoyo
		apoyo.x = clampf(apoyo.x, -limite_apoyo, limite_apoyo)
		apoyo.z = clampf(apoyo.z, -limite_apoyo, limite_apoyo)
		apoyo.y = jugador.global_position.y
		_caminar(apoyo)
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
		jugador.atajar()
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
	var blanco := _companero_mas_cercano()
	if blanco != null:
		jugador.mirar_hacia(blanco.global_position - jugador.global_position)
	if ahora - _con_pelota_desde_ms >= int(perfil.espera_saque * 1000.0):
		_con_pelota_desde_ms = -1
		jugador.intentar_golpe("Remate" if jugador.puede_quemar else "Pase")


# ---------------------------------------------------------------- Ayudantes

func _caminar(destino: Vector3) -> void:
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
	return get_tree().get_nodes_in_group("jugadores").filter(func(j): return not j.al_arco)


## No puede tocarla: fue el último y la pelota picó (sería doble toque).
func _prohibido(quien: Node) -> bool:
	return quien == _ultimo_toque and _pico


## El jugador de campo (humano o IA) más cercano a su punto para tomar la pelota. No cuenta al que no puede
## tocarla, ni al que la acaba de patear (va rápida y fue el último): ese no persigue su propio pase.
func _mas_cercano() -> Node:
	var mejor: Node = null
	var mejor_distancia := INF
	for j in _jugadores_de_campo():
		if _prohibido(j) or (j == _ultimo_toque and _va_rapida()):
			continue
		var punto := _punto_para(j)
		var d: float = Vector2(j.global_position.x - punto.x, j.global_position.z - punto.z).length()
		if d < mejor_distancia:
			mejor = j
			mejor_distancia = d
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

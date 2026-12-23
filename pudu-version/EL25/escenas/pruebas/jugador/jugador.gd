# jugador.gd — Cuerpo del jugador: camina, corre (mantener Correr), salta, gira de a poco (rapidez_giro) y lleva Pies y CuerpoFisico (empujan la pelota).
# LARGO (~410 líneas): se acepta en la prueba porque reúne lo que el jugador expone a los demás (moverse, golpes, manos, zonas). En la versión base: separar el rol al arco (manos y estirada) y las preguntas de zonas.
# Los botones los lee Control; los golpes viven en Golpes (uno por script) y se piden con intentar_golpe().
# Las zonas de toque las calcula Cuerpo/Zonas. Persona de 1,70 m: el centro está a 0,85 m de los pies.
# AL ARCO (al_arco): se mueve y golpea igual, pero además usa las manos (ZonaAtajada): atajar() la toma y,
# con la pelota en las manos, pase = saque y remate = quemar (si puede_quemar). El árbitro no le cobra doble toque.
# FIJAR MIRADA (fijar_mirada): camina sin girar, para acomodarse (mantener Atajar fuera del arco). El taco se pide al soltar (ver Control).
# GIRO CONTINUO: mira hacia cualquier ángulo (no 4 u 8 direcciones). Con teclado el Control lo hace girar más suave (rapidez_giro_este_ciclo).
# ESTAMINA: correr la gasta (segundos_correr) y se recarga sin correr; vacía, camina hasta recargar un poco.
# ESTIRADA: al arco, saltar con una dirección hacia el lado = tirarse hacia ese lado con las manos listas.
# CHILENA: desde el piso, mantener Remate + apretar Saltar (chilena() → Golpes/Chilena). Después queda tirado (tirar_al_suelo) y, si falló, quizás lesionado (lesionar: lento y sin correr).
extends CharacterBody3D

const MODO := preload("res://escenas/pruebas/modos/modo_pudu_mas_mas.gd")  # [Pudú++] valores del modo

## El jugador le pegó a la pelota con este golpe ("dominar", "pase", "remate", "saque", "quemar") y su calidad
## (0 a 1, punto dulce = 1; −1 = sin calidad: saque y quemar). Así el destello, la vibración y los textos no la buscan.
signal golpeo(golpe: String, calidad: float)
## Se apretó un golpe pero la pelota no estaba en la zona de toque.
signal sin_alcance(golpe: String)
## Estando al arco, tomó la pelota con las manos.
signal atajada(pelota: Node3D)

## Nombre que aparece en pantalla en las faltas (por ejemplo "PLAYER 1 AL ARCO").
@export var nombre_jugador: String = "PLAYER 1"

@export_group("Rol")
## Empieza al arco. Durante el juego lo cambia el árbitro con poner_al_arco() (el que hace falta va al arco).
@export var al_arco: bool = false

@export_group("Movimiento")
## Rapidez al caminar (m/s).
@export var velocidad: float = 5.0
## Rapidez al CORRER (m/s, mantener Correr). ~1,8 veces caminar (en jugador.tscn caminar = 3, un trote):
## como pasar de trotar (2–4 m/s) a correr fuerte en un partido (~20 km/h), y el correr → sprint de los juegos
## (1,3 a 1,7 veces). No es un pique total (~8 m/s): la cancha es chica. Cruza los 30 m en 5,5 s.
@export var velocidad_correr: float = 5.5

@export_group("Estamina (correr)")
## Segundos que se puede correr con la estamina llena (1,33 s ≈ 7 m: un pique corto; antes 4 s). Al vaciarse, vuelve a caminar.
@export var segundos_correr: float = 1.33
## Segundos para recargarla entera sin correr. Quieto recarga el doble de rápido.
@export var segundos_recarga: float = 5.0
## Si se vació, no puede volver a correr hasta recargar esta parte (0,3 = 30 %): así no corre a tirones.
@export_range(0.0, 1.0) var minimo_para_volver: float = 0.3
## Fuerza del salto (m/s hacia arriba). 3,6 = sube ~0,66 m (un buen salto real: 0,4–0,7 m). Antes 4,5 = 1 m.
@export var salto: float = 3.6
## Cuánto se conserva la velocidad hacia adelante al saltar y cuánto se puede mover en el aire
## (0 = salto recto hacia arriba, 1 = salta y avanza como si caminara). Más bajo = salto más vertical.
@export_range(0.0, 1.0) var control_en_el_aire: float = 0.3

@export_group("Giro")
## Grados por segundo que gira para mirar hacia donde camina (o hacia donde lo manda la IA).
## Más alto = gira más brusco (0 = instantáneo). 720 = media vuelta en 0,25 s.
@export var rapidez_giro: float = 720.0

@export_group("Estirada (al arco: salto + un lado)")
## Rapidez hacia el lado al tirarse (m/s). Con 3,5 y salto 2,0 cubre ~1,8 m: llega al palo de un arco de 3 m.
@export var fuerza_estirada: float = 3.5
## Cuánto sube al tirarse (m/s hacia arriba). Más alto = vuela más lejos y más rato.
@export var salto_estirada: float = 2.0
## Segundos en el suelo después de caer, antes de poder moverse otra vez.
@export var tiempo_levantarse: float = 0.45
## Cuánto se inclina el cuerpo hacia el lado al tirarse (grados).
@export var inclinacion_estirada: float = 70.0

@export_group("Atajar (apretar justo)")
## [mixto 2026-12-14] Al arco, apretar Atajar abre las manos esta cantidad de segundos: si la pelota entra a las manos
## en ese rato, la toma. Más corto = más difícil (hay que apretar justo cuando llega).
@export var ventana_atajada: float = 0.15
## Segundos después de la ventana en que apretar no hace nada (no se puede spamear). Más largo = más difícil.
@export var enfriamiento_atajada: float = 0.8
## Encendido = al tirarse (estirada), las manos toman solas la pelota que alcanzan (Clásico). Apagado (Pudú++): al
## tirarse solo la RECHAZA (adivinar la esquina), salvo que apriete Atajar justo.
@export var estirada_ataja_sola: bool = true

@export_group("Cuerpo")
## Distancia del centro del jugador a sus pies (mitad de la altura del cuerpo: 1,70 / 2).
@export var media_altura: float = 0.85

## Hacia dónde mira el jugador (horizontal). Gira de a poco (rapidez_giro) hacia donde camina.
var mirando: Vector3 = Vector3.FORWARD
## Hacia dónde quiere caminar (largo 0 a 1). La escribe el nodo Control en cada ciclo.
var direccion_deseada: Vector3 = Vector3.ZERO
## Encendido = camina sin girar (sigue mirando hacia donde miraba): para acomodarse.
## La escribe el Control (mantener Atajar fuera del arco) o la IA.
var fijar_mirada: bool = false
## Encendido = corre (velocidad_correr en vez de velocidad). La escribe el Control (mantener Correr) o la IA.
var corriendo: bool = false
## Estamina para correr (0 a 1). Se gasta corriendo y se recarga sin correr. La muestra el anillo de los pies.
var estamina: float = 1.0
## Si es mayor que 0, en ESTE ciclo gira a esta rapidez (grados por segundo) en vez de rapidez_giro.
## La escribe el Control con teclado o cruz (giro más suave para apuntar fino); después de girar vuelve a −1.
var rapidez_giro_este_ciclo: float = -1.0
## Al arco, el remate con la pelota en las manos quema. Lo decide el árbitro (del 15 al 24).
var puede_quemar: bool = false
## Entre jugadas (gol, salida, falta) las manos no toman la pelota. Lo decide el árbitro.
var manos_cerradas: bool = false
## [online] En un INVITADO: cómo está el jugador según el anfitrión (lo escribe escenas/pruebas/red/red_partida.gd).
## Vacío = este PC calcula el jugador (siempre, offline). Lo leen las preguntas de abajo (esta_corriendo, en_piso...).
var espejo: Dictionary = {}

var _pedir_salto: bool = false
var _mirar_objetivo: Vector3 = Vector3.FORWARD
var _estirandose: bool = false
var _lado_estirada: float = 0.0  # +1 = hacia su derecha, −1 = hacia su izquierda
var _quieto_hasta_ms: int = 0
var _agotado: bool = false
var _corriendo_ahora: bool = false
var _ultimo_atajar_ms: int = -1000
var _manos_abiertas_hasta_ms: int = 0  # ventana de atajar (intentar_atajar)
var _atajar_de_nuevo_ms: int = 0  # desde cuándo se puede volver a apretar
var _en_el_suelo_hasta_ms: int = 0  # tirado tras una chilena
var _lesionado_hasta_ms: int = 0
var _ritmo_lesionado: float = 1.0
# Dónde van las partes físicas respecto al centro del jugador (se lee de su posición en el editor).
var _partes_fisicas: Array[Node3D] = []
var _desfases: Array[Vector3] = []
var _pelota: RigidBody3D = null  # la de la cancha, guardada la primera vez que se pide (pelota())

## [+turbo] Timing del golpe que se está pidiendo: segundos que el botón se soltó ANTES de que llegara la pelota.
## −1 = no esperó: el golpe mide cuánto llevaba la pelota a tu alcance. Lo ponen el Control y la IA antes de golpear.
var anticipo_golpe: float = -1.0

@onready var _cuerpo: Node3D = $Cuerpo
@onready var _golpes: Node = $Golpes
@onready var _zonas: Node3D = $Cuerpo/Zonas
@onready var _manos: Area3D = $ZonaAtajada


## [Pudú++] Antes que los hijos estén listos (así el indicador de cargas ya ve el máximo del modo): los valores del modo.
func _enter_tree() -> void:
	MODO.aplicar(self, MODO.JUGADOR)


func _ready() -> void:
	add_to_group("jugadores")
	# Pies y CuerpoFisico se mueven "sueltos" (top_level) y este script los lleva a su lugar en cada
	# ciclo de física. Colgados del jugador sin más, Godot no les calcula la velocidad y atraviesan la pelota.
	for parte in [$Pies, $CuerpoFisico]:
		_partes_fisicas.append(parte)
		_desfases.append(parte.position)
		parte.top_level = true
		parte.global_position = global_position + parte.position
	_manos.atajada.connect(func(balon): atajada.emit(balon))
	poner_al_arco(al_arco)


## Cambia el rol: al arco (usa las manos y empieza mirando a la cancha) o jugador.
func poner_al_arco(si: bool) -> void:
	al_arco = si
	_manos.activa = si
	_manos.soltar()
	if si:
		add_to_group("arquero")
		mirar_hacia(Vector3.BACK, true)
	else:
		remove_from_group("arquero")
		mirar_hacia(Vector3.FORWARD, true)


## Al arco: intenta tomar la pelota con las manos ahora (la IA y la estirada lo llaman; el humano, con intentar_atajar).
func atajar() -> void:
	if al_arco:
		_ultimo_atajar_ms = Time.get_ticks_msec()
		_manos.tomar()


## Al arco: APRETAR Atajar (el Control humano lo llama al apretar). Abre las manos "ventana_atajada" segundos; después,
## "enfriamiento_atajada" segundos sin poder volver a apretar. Devuelve true si abrió las manos.
func intentar_atajar() -> bool:
	var ahora := Time.get_ticks_msec()
	if not al_arco or ahora < _atajar_de_nuevo_ms:
		return false
	_manos_abiertas_hasta_ms = ahora + int(ventana_atajada * 1000.0)
	_atajar_de_nuevo_ms = _manos_abiertas_hasta_ms + int(enfriamiento_atajada * 1000.0)
	atajar()
	return true


## La ventana de atajar está abierta ahora (apretó Atajar hace un instante).
func manos_abiertas() -> bool:
	if not espejo.is_empty():
		return espejo.get("manos_abiertas", false)
	return Time.get_ticks_msec() < _manos_abiertas_hasta_ms


## Está al arco y manteniendo atajar ahora mismo (el modelo estira los brazos).
func esta_atajando() -> bool:
	if not espejo.is_empty():
		return espejo.get("atajando", false)
	return al_arco and Time.get_ticks_msec() - _ultimo_atajar_ms < 100


## Tiene la pelota en las manos (el modelo pone los brazos adelante).
func tiene_pelota_en_manos() -> bool:
	if not espejo.is_empty():
		return espejo.get("en_manos", false)
	return _manos.pelota_en_manos != null


## Al arco: empieza con la pelota en las manos (al reiniciar el nivel).
func dar_pelota(balon: RigidBody3D) -> void:
	if al_arco:
		_manos.sostener(balon)


## Suelta la pelota de las manos sin lanzarla (al reiniciar).
func soltar_pelota() -> void:
	_manos.soltar()


## Lo deja quieto en un lugar (al reiniciar el nivel), con sus partes físicas.
func colocar(lugar: Vector3) -> void:
	global_position = lugar
	velocity = Vector3.ZERO
	_pedir_salto = false
	_estirandose = false
	_quieto_hasta_ms = 0
	_en_el_suelo_hasta_ms = 0  # colocado = de pie (la chilena lo endereza)
	_cuerpo.rotation.z = 0.0
	for i in _partes_fisicas.size():
		_partes_fisicas[i].global_position = lugar + _desfases[i]


func _physics_process(delta: float) -> void:
	_corriendo_ahora = false  # lo prende _caminar si de verdad corre
	if Time.get_ticks_msec() < _manos_abiertas_hasta_ms:
		atajar()  # ventana de atajar abierta (intentar_atajar)
	if not is_on_floor():
		velocity += get_gravity() * delta
	if _estirandose:
		_estirada(delta)
	elif Time.get_ticks_msec() < _quieto_hasta_ms:
		# En el suelo tras tirarse: se levanta (no camina).
		velocity.x = move_toward(velocity.x, 0.0, velocidad * delta * 6.0)
		velocity.z = move_toward(velocity.z, 0.0, velocidad * delta * 6.0)
		_cuerpo.rotation.z = move_toward(_cuerpo.rotation.z, 0.0, delta / maxf(tiempo_levantarse, 0.05) * deg_to_rad(inclinacion_estirada))
	else:
		_cuerpo.rotation.z = 0.0
		_caminar(delta)
	_pedir_salto = false
	_girar(delta)
	_gastar_estamina(delta)
	move_and_slide()
	for i in _partes_fisicas.size():
		_partes_fisicas[i].global_position = global_position + _desfases[i]


func _caminar(delta: float) -> void:
	if _pedir_salto and is_on_floor():
		velocity.y = salto
		# Al despegar se pierde parte del avance: el salto sale más hacia arriba que hacia adelante.
		velocity.x *= control_en_el_aire
		velocity.z *= control_en_el_aire
	if is_on_floor():
		if direccion_deseada.length() > 0.01:
			_corriendo_ahora = corriendo and not _agotado and estamina > 0.0 and not esta_lesionado()
			var rapidez: float = velocidad_correr if _corriendo_ahora else velocidad
			if esta_lesionado():
				rapidez *= _ritmo_lesionado
			velocity.x = direccion_deseada.x * rapidez
			velocity.z = direccion_deseada.z * rapidez
			if not fijar_mirada:
				mirar_hacia(direccion_deseada)
		else:
			velocity.x = move_toward(velocity.x, 0.0, velocidad)
			velocity.z = move_toward(velocity.z, 0.0, velocidad)
	elif direccion_deseada.length() > 0.01:
		# En el aire solo se corrige un poco la dirección (control_en_el_aire de la velocidad normal).
		var objetivo := direccion_deseada * velocidad * control_en_el_aire
		velocity.x = move_toward(velocity.x, objetivo.x, velocidad * delta * 4.0)
		velocity.z = move_toward(velocity.z, objetivo.z, velocidad * delta * 4.0)
		if not fijar_mirada:
			mirar_hacia(direccion_deseada)


## Al arco: se tira hacia un lado (salto + izquierda o derecha). Vuela con las manos listas y cae al suelo.
func _tirarse(lado: Vector3) -> void:
	_estirandose = true
	_lado_estirada = signf(lado.dot(mirando.cross(Vector3.UP)))
	velocity = lado * fuerza_estirada + Vector3.UP * salto_estirada
	_quieto_hasta_ms = Time.get_ticks_msec() + 200  # para no "aterrizar" en el mismo ciclo del despegue


func _estirada(delta: float) -> void:
	if estirada_ataja_sola:
		atajar()  # en el aire las manos toman la pelota sola
	var inclinacion := -_lado_estirada * deg_to_rad(inclinacion_estirada)
	_cuerpo.rotation.z = move_toward(_cuerpo.rotation.z, inclinacion, delta * 8.0)
	if is_on_floor() and Time.get_ticks_msec() > _quieto_hasta_ms:
		_estirandose = false
		_quieto_hasta_ms = Time.get_ticks_msec() + int(tiempo_levantarse * 1000.0)


## Gira de a poco "mirando" (y el cuerpo) hacia _mirar_objetivo.
func _girar(delta: float) -> void:
	var actual := atan2(-mirando.x, -mirando.z)
	var meta := atan2(-_mirar_objetivo.x, -_mirar_objetivo.z)
	var rapidez: float = rapidez_giro_este_ciclo if rapidez_giro_este_ciclo > 0.0 else rapidez_giro
	rapidez_giro_este_ciclo = -1.0
	if rapidez > 0.0:
		actual = rotate_toward(actual, meta, deg_to_rad(rapidez) * delta)
	else:
		actual = meta
	mirando = Vector3(-sin(actual), 0.0, -cos(actual))
	_cuerpo.rotation.y = actual


## Pide un salto (sale en el próximo ciclo si está en el piso). No hay doble salto.
## La chilena va con otro botón: chilena().
## AL ARCO, saltar con una dirección hacia el lado = TIRARSE (estirada) hacia ese lado.
func saltar() -> void:
	if al_arco and is_on_floor() and not _estirandose and not tiene_pelota_en_manos():
		# [mixto-kurt] El "lado" se mide respecto de la cancha (mirando desde el arco), no de hacia dónde mira el
		# arquero: al moverse hacia un lado él se gira hacia ese lado y el salto nunca contaba como estirada.
		var frente := _frente_al_campo()
		var lado := direccion_deseada - frente * direccion_deseada.dot(frente)
		lado.y = 0.0
		if lado.length() > 0.5:
			mirar_hacia(frente, true)  # se tira de frente a la cancha (así cae de costado, hacia ese lado)
			_tirarse(lado.normalized())
			return
	if not is_on_floor():
		return
	_pedir_salto = true


## [mixto-kurt] Hacia la cancha desde el arco (grupo "arco"): el frente del arquero. Sin arco, hacia donde mira.
func _frente_al_campo() -> Vector3:
	var arco := get_tree().get_first_node_in_group("arco") as Node3D
	if arco == null:
		return mirando
	var hacia := -arco.global_position  # el centro de la media cancha está en el origen
	hacia.y = 0.0
	return hacia.normalized() if hacia.length() > 0.5 else mirando


## CHILENA (Golpes/Chilena, golpes/golpe_chilena.gd): mantener Remate + apretar Saltar. Solo desde el piso.
## Devuelve true si empezó (la patada sale sola un momento después, en la ventana de la animación).
func chilena() -> bool:
	if not _golpes.has_node("Chilena") or _manos.pelota_en_manos != null or _estirandose:
		return false
	return _golpes.get_node("Chilena").empezar(self)


## Intenta un golpe por su nombre de nodo dentro de Golpes ("Dominar", "Pase", "Remate").
## "variante": "" normal, "globo" = pase alto (mantener pase + apretar dominar), "taco" = soltado apuntando hacia atrás.
## "direccion": hacia dónde pidió el Control el golpe (taco: hacia donde tiraste el stick). ZERO = la de siempre.
## Si sale, avisa golpeo y devuelve true; si la pelota no está al alcance, avisa sin_alcance y devuelve false.
func intentar_golpe(nombre: String, carga: float = 0.0, variante: String = "", direccion: Vector3 = Vector3.ZERO) -> bool:
	if esta_en_el_suelo() and nombre != "Chilena":
		return false  # haciendo la chilena o tirado tras ella: no golpea (la patada de la chilena sí)
	if _manos.pelota_en_manos != null:
		# Con la pelota en las manos: pase = saque, remate = quemar (si se puede; si no, saque).
		if nombre == "Dominar":
			return false
		var quemar: bool = nombre == "Remate" and puede_quemar
		_manos.lanzar(quemar)
		golpeo.emit("quemar" if quemar else "saque", -1.0)
		return true
	var golpe := _golpes.get_node_or_null(nombre)
	if golpe == null:
		push_warning("jugador.gd: no hay un golpe llamado '%s' dentro de Golpes." % nombre)
		return false
	golpe.motivo_fallo = ""
	golpe.carga = carga
	golpe.variante = variante
	golpe.direccion_pedida = direccion
	var salio: bool = golpe.intentar(self)
	golpe.direccion_pedida = Vector3.ZERO  # vale solo para este intento (la mira no debe seguir usándola)
	if salio:
		golpeo.emit(nombre.to_lower(), golpe.calidad_ultimo_toque)
		return true
	sin_alcance.emit(nombre.to_lower() + golpe.motivo_fallo)
	return false


## ¿Saldría ese golpe (con esa variante) ahora? Lo usa el buffer del Control (un apretón temprano espera a la pelota).
func golpe_listo(nombre: String, variante: String = "", direccion: Vector3 = Vector3.ZERO) -> bool:
	var golpe := _golpes.get_node_or_null(nombre)
	if golpe == null or _manos.pelota_en_manos != null:
		return false
	var antes: String = golpe.variante
	var antes_direccion: Vector3 = golpe.direccion_pedida
	golpe.variante = variante
	golpe.direccion_pedida = direccion
	var listo: bool = golpe.se_puede(self)
	golpe.variante = antes  # solo pregunta: no cambia la variante del último golpe (la muestra el panel)
	golpe.direccion_pedida = antes_direccion
	return listo


## Gira el cuerpo (no la raíz, para no girar la cámara pegada al jugador) hacia una dirección horizontal.
## Gira de a poco (rapidez_giro); "inmediato" = de golpe (al colocarlo o cambiar de rol).
func mirar_hacia(direccion: Vector3, inmediato: bool = false) -> void:
	direccion.y = 0.0
	if direccion.length() < 0.01:
		return
	_mirar_objetivo = direccion.normalized()
	if inmediato:
		mirando = _mirar_objetivo
		_cuerpo.rotation.y = atan2(-mirando.x, -mirando.z)


## Está tirado o levantándose tras una estirada (no camina).
func esta_en_estirada() -> bool:
	if not espejo.is_empty():
		return espejo.get("estirada", false)
	return _estirandose or Time.get_ticks_msec() < _quieto_hasta_ms


# ---------------------------------------------------------------- Zonas de toque (las calcula Cuerpo/Zonas)

## La pelota si está en alguna zona de toque; si no, null.
func pelota_en_zona() -> RigidBody3D:
	return pelota() if zona_de_la_pelota() != "" else null


## Zona donde está la pelota: "pies", "taco", "rodilla", "pecho", "frente", "cabeza" o "" (ninguna).
func zona_de_la_pelota() -> String:
	return _zonas.zona_de(pelota())


## Altura del centro de algo (la pelota) medida desde los pies del jugador.
func altura_sobre_pies(cosa: Node3D) -> float:
	return cosa.global_position.y - (global_position.y - media_altura)


## Con qué parte la tocó cuando choca SIN botón con Pies o CuerpoFisico (lo pregunta la pelota):
## "taco", "pies", "pecho" o "cuerpo".
func tipo_de_toque(parte: Node, balon: Node3D) -> String:
	var zona: String = _zonas.zona_de(balon)
	if parte.name == "Pies":
		return "taco" if zona == "taco" else "pies"
	return "pecho" if zona == "pecho" else "cuerpo"


## La pelota de la cancha (grupo "pelota"). Los nodos hijos del jugador la buscan aquí, en un solo lugar.
func pelota() -> RigidBody3D:
	if not is_instance_valid(_pelota):  # [mixto] se busca una vez y queda guardada (es siempre la misma pelota)
		_pelota = get_tree().get_first_node_in_group("pelota") as RigidBody3D
	return _pelota


## Corriendo gasta estamina; sin correr se recarga (quieto, el doble). Vacía = no corre hasta minimo_para_volver.
func _gastar_estamina(delta: float) -> void:
	if _corriendo_ahora:
		estamina = maxf(estamina - delta / maxf(segundos_correr, 0.1), 0.0)
		if estamina <= 0.0:
			_agotado = true
	else:
		var recarga := delta / maxf(segundos_recarga, 0.1)
		if direccion_deseada.length() < 0.01:
			recarga *= 2.0
		estamina = minf(estamina + recarga, 1.0)
		if _agotado and estamina >= minimo_para_volver:
			_agotado = false


## Lo deja tirado en el suelo "segundos" (no camina ni golpea). Lo usa la chilena al caer.
func tirar_al_suelo(segundos: float) -> void:
	_en_el_suelo_hasta_ms = Time.get_ticks_msec() + int(segundos * 1000.0)
	_quieto_hasta_ms = maxi(_quieto_hasta_ms, _en_el_suelo_hasta_ms)


## Está tirado en el suelo tras una chilena.
func esta_en_el_suelo() -> bool:
	if not espejo.is_empty():
		return espejo.get("en_el_suelo", false)
	return Time.get_ticks_msec() < _en_el_suelo_hasta_ms


## Lesionado "segundos": camina a "ritmo" (0,6 = 60 %), no corre y no hace chilenas. Lo usa la chilena fallida.
func lesionar(segundos: float, ritmo: float) -> void:
	_lesionado_hasta_ms = Time.get_ticks_msec() + int(segundos * 1000.0)
	_ritmo_lesionado = ritmo


func esta_lesionado() -> bool:
	if not espejo.is_empty():
		return espejo.get("lesionado", false)
	return Time.get_ticks_msec() < _lesionado_hasta_ms


## Segundos que le quedan de lesión (0 = sano). Lo muestra el panel de debug.
func segundos_lesion() -> int:
	if not espejo.is_empty():
		return espejo.get("segundos_lesion", 0)
	return ceili(maxf(_lesionado_hasta_ms - Time.get_ticks_msec(), 0) / 1000.0)


## Está corriendo de verdad en este momento (apretando Correr, con estamina y moviéndose).
func esta_corriendo() -> bool:
	if not espejo.is_empty():
		return espejo.get("corriendo", false)
	return _corriendo_ahora


## Está parado en el piso (no en el aire). [online] En un invitado lo dice el anfitrión: ahí no hay física e
## is_on_floor() no sirve.
func en_piso() -> bool:
	if not espejo.is_empty():
		return espejo.get("piso", true)
	return is_on_floor()

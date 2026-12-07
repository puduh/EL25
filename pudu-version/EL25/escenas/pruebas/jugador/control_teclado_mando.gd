# control_teclado_mando.gd — El ÚNICO script que lee botones (teclado y mando) y hace vibrar el mando. La IA es otro "Control".
# LARGO (~190 líneas): se acepta porque botones y vibración son el mismo mando. En la versión base: la vibración en su propio nodo de feedback.
# Mover → dirección según la cámara activa; mantener Correr (Shift izq. / Shift der. / X) = correr; saltar. Dominar, pase y remate golpean al SOLTAR;
# mantener = carga (dominar sube más; pase y remate salen más fuertes). Acciones con prefijo (p1_, p2_, p3_, p4_):
# p1 WASD, Espacio, K dominar, L pase, J remate, I atajar · p2 flechas, Num0, Num1/2/3, Num5 atajar
# · p3 TFGH, Y, V/B/N, C atajar · p4 solo mando · MANDO (P1 = mando 0…): stick o cruz mover, A dominar, X pase, B remate, Y saltar, LB atajar, RT o RB correr. Atajar: al arco toma la pelota (se mantiene); fuera del arco, mantenerlo = caminar sin girar.
# Al arco, salto + un lado = tirarse (estirada, la hace jugador.saltar()).
# BUFFER (generoso): si sueltas un golpe y la pelota todavía no llega, el apretón queda guardado unos
# instantes y sale solo apenas la pelota entra a la zona (jugador.golpe_listo()). Así no se frena el juego.
# GLOBO: mantener Pase y, sin soltarlo, apretar Dominar = pase alto. SALTO en el aire = chilena (jugador.saltar()).
extends Node

## Mientras se mantiene un golpe: su nombre ("Dominar", "Pase", "Remate") y la carga (0 a 1).
## Golpe "" = se soltó (lo usa el anillo de carga en los pies).
signal carga_cambio(golpe: String, fraccion: float)

## El jugador que este control mueve (normalmente el nodo padre).
@export var jugador: CharacterBody3D
## Prefijo de las acciones del Mapa de entrada. "p1_" = jugador 1; un segundo jugador usaría "p2_".
@export var prefijo: String = "p1_"
## Encendido: W = hacia el fondo de la pantalla según la cámara activa. Apagado: W = siempre hacia el arco (−Z).
@export var mover_segun_camara: bool = true
## Si mantienes el botón menos que esto (s), es un toque sin carga.
@export var toque_corto: float = 0.12
## Dominar: segundos manteniendo K para llegar a la carga máxima.
@export var tiempo_carga_max: float = 0.5
## Pase y remate: segundos manteniendo L o J para llegar a la fuerza máxima.
@export var tiempo_carga_tiro: float = 0.8

@export_group("Buffer (apretar antes de tiempo)")
## Segundos que un golpe apretado antes de tiempo espera a la pelota. 0 = sin buffer.
@export var buffer: float = 0.4

@export_group("Vibración del mando")
## Encendido = el mando vibra con los toques (solo si este jugador lo maneja un humano con mando).
@export var vibrar: bool = true
## Número del mando de este jugador. −1 = según el prefijo (p1_ → mando 0, p2_ → 1, p3_ → 2, p4_ → 3).
@export var mando: int = -1
## Cada vibración: x = fuerza (0 a 1), y = segundos.
## Golpe normal (dominar, pase, remate, saque).
@export var vibracion_golpe: Vector2 = Vector2(0.25, 0.07)
## Toque casi perfecto (desde "desde_calidad_perfecto"): el mismo momento en que destella la pelota.
@export var vibracion_perfecto: Vector2 = Vector2(0.7, 0.14)
@export_range(0.0, 1.0) var desde_calidad_perfecto: float = 0.9
## Roce sin querer con el cuerpo o los pies: avisa que ese toque cuenta (ojo con el doble toque).
@export var vibracion_roce: Vector2 = Vector2(0.45, 0.12)
## Atajada con las manos (al arco).
@export var vibracion_atajada: Vector2 = Vector2(0.8, 0.2)

# Acción del Mapa de entrada (sin prefijo) → nodo del golpe. Todos golpean al SOLTAR el botón.
const GOLPES := {"dominar": "Dominar", "pasar": "Pase", "rematar": "Remate"}
var _inicio_carga_ms: Dictionary = {}
# Golpes guardados por el buffer: nombre del golpe → [carga, hasta cuándo (ms)].
var _guardados: Dictionary = {}
var _avisando: bool = false


func _ready() -> void:
	# Corre ANTES que el jugador en cada ciclo de física: el jugador usa los botones de este ciclo.
	process_physics_priority = -1
	if jugador != null:
		jugador.golpeo.connect(_vibrar_golpe)
		jugador.atajada.connect(func(_pelota): _vibrar(vibracion_atajada))
	_conectar_pelota.call_deferred()


func _conectar_pelota() -> void:
	var pelota: RigidBody3D = jugador.pelota()
	if pelota != null:
		pelota.golpeada.connect(_vibrar_roce)


func _physics_process(_delta: float) -> void:
	if jugador == null:
		return
	var entrada := Input.get_vector(prefijo + "izquierda", prefijo + "derecha", prefijo + "adelante", prefijo + "atras")
	jugador.direccion_deseada = _direccion_segun_camara(entrada)
	jugador.corriendo = InputMap.has_action(prefijo + "correr") and Input.is_action_pressed(prefijo + "correr")
	if Input.is_action_just_pressed(prefijo + "saltar"):
		jugador.saltar()
	# Atajar: AL ARCO, mientras se mantiene, toma la pelota apenas entra a las manos.
	# FUERA del arco, mantenerlo = FIJAR MIRADA: camina sin girar (acomodarse, dar la espalda para el taco).
	var atajar_apretado := InputMap.has_action(prefijo + "atajar") and Input.is_action_pressed(prefijo + "atajar")
	if atajar_apretado:
		jugador.atajar()
	jugador.fijar_mirada = atajar_apretado and not jugador.al_arco
	for accion in GOLPES:
		if not InputMap.has_action(prefijo + accion):
			continue  # esa tecla no está en el Mapa de entrada para este prefijo
		if Input.is_action_just_pressed(prefijo + accion):
			if accion == "dominar" and _inicio_carga_ms.has("pasar"):
				_globo()  # mantener pase + apretar dominar
				continue
			_inicio_carga_ms[accion] = Time.get_ticks_msec()
		if Input.is_action_just_released(prefijo + accion) and _inicio_carga_ms.has(accion):
			var carga := _carga(accion)
			_inicio_carga_ms.erase(accion)
			_guardados.erase(GOLPES[accion])
			if not jugador.intentar_golpe(GOLPES[accion], carga):
				if buffer > 0.0:
					_guardados[GOLPES[accion]] = [carga, Time.get_ticks_msec() + int(buffer * 1000.0)]
	_soltar_guardados()
	_avisar_carga()


## GLOBO: con Pase apretado (sin soltarlo), Dominar lanza un pase alto con la fuerza que llevaba Pase.
## Después, soltar Pase o Dominar no hace nada. Si la pelota no llega todavía, espera como el buffer.
func _globo() -> void:
	var carga := _carga("pasar")
	_inicio_carga_ms.erase("pasar")
	_guardados.erase("Pase")
	if not jugador.intentar_golpe("Pase", carga, "globo") and buffer > 0.0:
		_guardados["Pase"] = [carga, Time.get_ticks_msec() + int(buffer * 1000.0), "globo"]


## Buffer: un golpe guardado sale apenas se puede; si pasa su tiempo, se olvida.
## Cada guardado: [carga, hasta cuándo (ms), variante opcional].
func _soltar_guardados() -> void:
	for golpe in _guardados.keys():
		var guardado: Array = _guardados[golpe]
		if Time.get_ticks_msec() > guardado[1]:
			_guardados.erase(golpe)
		elif jugador.golpe_listo(golpe):
			_guardados.erase(golpe)
			jugador.intentar_golpe(golpe, guardado[0], guardado[2] if guardado.size() > 2 else "")


## Carga de un golpe que se está manteniendo: 0 hasta "toque_corto", 1 al llegar al máximo.
func _carga(accion: String) -> float:
	var segundos: float = (Time.get_ticks_msec() - _inicio_carga_ms[accion]) / 1000.0
	var maximo: float = tiempo_carga_max if accion == "dominar" else tiempo_carga_tiro
	return clampf((segundos - toque_corto) / (maximo - toque_corto), 0.0, 1.0)


## Avisa la carga del último botón apretado (para el anillo de carga). Golpe "" = no se está cargando.
func _avisar_carga() -> void:
	var ultima := ""
	for accion in _inicio_carga_ms:
		if ultima == "" or _inicio_carga_ms[accion] > _inicio_carga_ms[ultima]:
			ultima = accion
	var segundos: float = 0.0 if ultima == "" else (Time.get_ticks_msec() - _inicio_carga_ms[ultima]) / 1000.0
	if ultima != "" and segundos > toque_corto:
		carga_cambio.emit(GOLPES[ultima], _carga(ultima))
		_avisando = true
	elif _avisando:
		carga_cambio.emit("", 0.0)
		_avisando = false


## Convierte las teclas en una dirección en la cancha.
## Con "mover_segun_camara": W = alejarse de la cámara, S = acercarse, A/D = izquierda/derecha de la pantalla.
func _direccion_segun_camara(entrada: Vector2) -> Vector3:
	var camara := get_viewport().get_camera_3d()
	if not mover_segun_camara or camara == null:
		return Vector3(entrada.x, 0.0, entrada.y).limit_length(1.0)
	# Frente y derecha de la cámara, aplastados al piso (sin la inclinación hacia abajo).
	var frente := -camara.global_basis.z
	frente.y = 0.0
	var derecha := camara.global_basis.x
	derecha.y = 0.0
	if frente.length() < 0.01:
		# Cámara mirando justo hacia abajo: se usa su "arriba" de pantalla como frente.
		frente = camara.global_basis.y
		frente.y = 0.0
	return (derecha.normalized() * entrada.x - frente.normalized() * entrada.y).limit_length(1.0)


# ---------------------------------------------------------------- Vibración

func _vibrar_golpe(_golpe: String, calidad: float) -> void:
	_vibrar(vibracion_perfecto if calidad >= desde_calidad_perfecto else vibracion_golpe)


## Un toque SIN botón (roce): la pelota lo avisa con un nombre sin espacio ("pies", "cuerpo", "pecho", "taco").
func _vibrar_roce(por: Node, golpe: String) -> void:
	if por == jugador and not " " in golpe:
		_vibrar(vibracion_roce)


## Vibra el mando de este jugador, solo si lo maneja un humano (con la IA activa este Control está apagado).
func _vibrar(cual: Vector2) -> void:
	var numero := mando if mando >= 0 else maxi(int(prefijo.substr(1, 1)) - 1, 0)
	if not vibrar or not is_physics_processing() or not numero in Input.get_connected_joypads():
		return
	Input.start_joy_vibration(numero, cual.x * 0.5, cual.x, cual.y)

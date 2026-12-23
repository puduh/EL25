# control_teclado_mando.gd — El ÚNICO script que lee botones (teclado y mando) y hace vibrar el mando. La IA es otro "Control".
# LARGO (~310 líneas): se acepta porque botones, giro fino, mirar (1a persona) y vibración son el mismo mando. En la versión base: la vibración en su propio nodo de feedback y el mirar en el rig de la cámara.
# Mover → dirección según la cámara activa; mantener Correr (Shift izq. / Shift der. / X) = correr; saltar. Dominar, pase y remate golpean al SOLTAR;
# mantener = carga (dominar sube más; pase y remate salen más fuertes). Acciones con prefijo (p1_, p2_, p3_, p4_):
# p1 WASD, Espacio, K dominar, L pase, J remate, I atajar · p2 flechas, Num0, Num1/2/3, Num5 atajar
# · p3 TFGH, Y, V/B/N, C atajar · p4 solo mando · MANDO (P1 = mando 0…): stick o cruz mover, A dominar, X pase, B remate, Y saltar, LT o LB atajar, RT o RB correr. Atajar: al arco, APRETARLO justo cuando llega la pelota (ventana corta + enfriamiento); fuera del arco, mantenerlo = caminar sin girar.
# Al arco, salto + un lado = tirarse (estirada, la hace jugador.saltar()).
# BUFFER (generoso): si sueltas un golpe y la pelota todavía no llega, el apretón queda guardado unos
# instantes y sale solo apenas la pelota entra a la zona (jugador.golpe_listo()). Así no se frena el juego.
# GLOBO: mantener Pase y, sin soltarlo, apretar Dominar = pase alto. CHILENA: mantener Remate y, sin soltarlo, apretar Saltar
# (jugador.chilena() → Golpes/Chilena); después, soltar Remate no hace nada.
# GIRO FINO: el jugador mira a cualquier ángulo. Con el stick es continuo; con teclado o cruz (8 direcciones) gira de a
# poco (giro_grados_por_segundo) y al soltar se queda mirando donde iba: un toque corto = un giro chico (apuntar fino).
# CARGAR NO BLOQUEA: mientras cargas Pase o Remate te mueves y giras libre (también hacia atrás: te das vuelta normal).
# TACO CON DOS BOTONES (2026-12-23): mantener Pase o Remate y, sin soltarlo, apretar ATAJAR (I / LT) = taco al tiro, hacia donde
# tiras el stick si es hacia atrás o, si no, justo a tu espalda. Misma idea que el globo y la chilena. La flecha del piso se pone
# MORADA cuando soltar daría taco (mira_tiro.gd). El taco al soltar de siempre sigue igual:
# TACO: se decide solo al SOLTAR. Si apuntas hacia atrás (más de angulo_taco) respecto a como mirabas hace un ratito
# (memoria_mirada_taco: aunque ya te estés dando vuelta), sale taco hacia donde tiras el stick (variante "taco"; la
# pelota tiene que estar cerca y de ese lado; si no, el buffer espera buffer_taco). Ej.: corres a la bola, pasas por
# encima y sueltas tirando hacia atrás. Caminar sin girar = solo mantener Atajar fuera del arco.
# PRIMERA Y TERCERA PERSONA: si la cámara activa cuelga de este jugador (1A o Camara3aPersona de P1), el STICK DERECHO o el MOUSE la giran
# para mirar (izquierda/derecha y arriba/abajo). Con esa cámara el mouse queda atrapado en la ventana: Esc lo suelta, clic lo vuelve a atrapar.
# [online] Los botones se leen en un solo lugar (_vector, _mantiene, _apreto, _solto, _base_camara). En el ANFITRIÓN, el
# jugador de un invitado lee los botones que llegan por red ("remoto"); en el INVITADO, su Control solo los junta y los
# manda ("solo_enviar"). Ver escenas/pruebas/red/red_partida.gd. Offline todo queda igual que antes.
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
## [Pudú++] APUNTAR CARGANDO: mientras mantienes Pase o Remate, te mueves a esta parte de tu rapidez (y sin correr),
## pero giras igual: así diriges el tiro sin desplazarte tanto. 1 = te mueves normal (Clásico).
@export_range(0.0, 1.0) var rapidez_al_cargar: float = 1.0

@export_group("Giro y taco")
## Teclado o cruz del mando (solo 8 direcciones): grados por segundo que gira el jugador hacia donde apuntas.
## Más bajo = más suave y más fácil apuntar entre medio. Con el stick manda "Rapidez Giro" del jugador (giro continuo).
## Si pones más que "Rapidez Giro" del jugador, igual gira a lo que diga este número.
@export var giro_grados_por_segundo: float = 360.0
## TACO: al soltar Pase o Remate, si apuntas a más de estos grados de como mirabas, sale taco (180 = justo atrás).
## 100: atrás y atrás-diagonal son taco; los lados justos no. Más bajo = más fácil.
@export_range(90.0, 180.0) var angulo_taco: float = 100.0
## Segundos hacia atrás que se recuerda cómo mirabas: si tiraste el stick atrás hasta este tiempo antes de soltar,
## igual cuenta como taco aunque el jugador ya se haya empezado a dar vuelta. Más alto = más fácil. 0 = solo la mirada actual.
@export var memoria_mirada_taco: float = 0.35
## Segundos que un taco soltado antes de tiempo espera a que la pelota quede al alcance (más que el buffer normal).
@export var buffer_taco: float = 0.6

@export_group("Buffer (apretar antes de tiempo)")
## Segundos que un golpe apretado antes de tiempo espera a la pelota. 0 = sin buffer.
@export var buffer: float = 0.4
## [Pudú++] Buffer solo de Dominar (s). −1 = el mismo de arriba.
@export var buffer_dominar: float = -1.0

@export_group("Mirar en primera persona (stick derecho o mouse)")
## Grados por segundo con el stick derecho a fondo.
@export var giro_stick: float = 140.0
## Grados por cada píxel que se mueve el mouse.
@export var giro_mouse: float = 0.15
## Lo más que se puede mirar hacia arriba y hacia abajo (grados). Hacia abajo se ven los pies.
@export var limite_arriba: float = 60.0
@export var limite_abajo: float = 80.0
## Encendido = stick o mouse hacia arriba mira hacia abajo (como en un avión).
@export var invertir_vertical: bool = false
## Movimiento mínimo del stick que se toma en cuenta (evita que la cámara se mueva sola).
@export_range(0.0, 0.5) var zona_muerta_stick: float = 0.15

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
## [online] Botones que se aprietan y se sueltan (los que viajan por red, con sus contadores).
const BOTONES := ["saltar", "atajar", "dominar", "pasar", "rematar"]

## [online] ANFITRIÓN: los botones de un invitado, tal como llegaron por red (red_partida.gd). Vacío = teclado y mando de este PC.
var remoto: Dictionary = {}
## [online] INVITADO: este Control no mueve al jugador; solo junta los botones y los manda al anfitrión.
var solo_enviar: bool = false
var _bordes: Dictionary = {}  # este ciclo: botón → [se apretó, se soltó]
var _vistos: Dictionary = {}  # remoto: contadores ya usados, botón → [apretones, sueltas]
var _apretones: Dictionary = {}  # solo_enviar: cuántas veces se apretó cada botón (así un apretón corto nunca se pierde)
var _sueltas: Dictionary = {}
var _inicio_carga_ms: Dictionary = {}
# Golpes guardados por el buffer: nombre del golpe → [carga, hasta cuándo (ms), variante, dirección pedida, cuándo se soltó (ms)].
var _guardados: Dictionary = {}
# Cómo miraba el jugador en los últimos memoria_mirada_taco segundos: [ms, mirando], del más viejo al más nuevo.
var _miradas: Array = []
# Última dirección con el stick o las teclas (por si se suelta el stick un instante antes que el botón).
var _ultima_direccion: Vector3 = Vector3.ZERO
var _ultima_direccion_ms: int = -100000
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


func _physics_process(delta: float) -> void:
	if jugador == null:
		return
	if solo_enviar:
		_enviar()
		_mirar(delta)
		return
	_leer_bordes()
	var entrada := _vector()
	var direccion := _direccion_segun_camara(entrada)
	jugador.direccion_deseada = direccion
	jugador.corriendo = _mantiene("correr")
	if rapidez_al_cargar < 1.0 and (_inicio_carga_ms.has("pasar") or _inicio_carga_ms.has("rematar")):
		jugador.direccion_deseada = direccion * rapidez_al_cargar  # [Pudú++] apuntar cargando: gira igual, se mueve poco
		jugador.corriendo = false
	if _apreto("saltar"):
		if _inicio_carga_ms.has("rematar"):
			# CHILENA: mantener remate + saltar. El remate que se estaba cargando se cancela.
			_inicio_carga_ms.erase("rematar")
			_guardados.erase("Remate")
			jugador.chilena()
		else:
			if jugador.al_arco:
				var tirarse := _direccion_estirada(entrada, direccion)  # [mixto-kurt]
				if tirarse != Vector3.ZERO:
					jugador.direccion_deseada = tirarse
			jugador.saltar()
	# Atajar: AL ARCO, APRETARLO justo cuando llega la pelota (jugador.intentar_atajar: ventana corta y después
	# enfriamiento, sin spam; pedido de Pudú 2026-12-14: antes se mantenía). FUERA del arco, mantenerlo = FIJAR MIRADA.
	var atajar_apretado := _mantiene("atajar")
	if _apreto("atajar") and not _taco_con_atajar():
		jugador.intentar_atajar()
	_recordar(direccion)
	for accion in GOLPES:
		if not InputMap.has_action(prefijo + accion):
			continue  # esa tecla no está en el Mapa de entrada para este prefijo
		if _apreto(accion):
			if accion == "dominar" and _inicio_carga_ms.has("pasar"):
				_globo()  # mantener pase + apretar dominar
				continue
			_inicio_carga_ms[accion] = Time.get_ticks_msec()
		if _solto(accion) and _inicio_carga_ms.has(accion):
			var carga := _carga(accion)
			# TACO: soltar Pase o Remate tirando hacia atrás → sale hacia donde tiras.
			var hacia_taco := Vector3.ZERO if accion == "dominar" else _direccion_taco()
			var variante := "taco" if hacia_taco != Vector3.ZERO else ""
			_inicio_carga_ms.erase(accion)
			_guardados.erase(GOLPES[accion])
			if not jugador.intentar_golpe(GOLPES[accion], carga, variante, hacia_taco):
				var espera := buffer_taco if variante == "taco" else buffer
				if accion == "dominar" and buffer_dominar >= 0.0:
					espera = buffer_dominar  # [Pudú++] buffer propio de Dominar
				if espera > 0.0:
					_guardar(GOLPES[accion], carga, espera, variante, hacia_taco)
	jugador.fijar_mirada = atajar_apretado and not jugador.al_arco
	_girar(direccion, entrada)
	_soltar_guardados()
	_avisar_carga()
	_mirar(delta)


## Olvida lo que se estaba cargando y lo guardado en el buffer (después de la pausa de una falta: si el botón se soltó
## durante la pausa, el juego no se enteró y quedaba "apretado").
func olvidar() -> void:
	_inicio_carga_ms.clear()
	_guardados.clear()
	_miradas.clear()
	_avisar_carga()


## TACO CON DOS BOTONES: con Pase o Remate apretado, Atajar (fuera del arco) = taco con la carga que llevaba. Devuelve
## true si lo hizo. Después, soltar Pase o Remate no hace nada. Si la pelota no llega todavía, espera (buffer_taco).
func _taco_con_atajar() -> bool:
	var accion := "rematar" if _inicio_carga_ms.has("rematar") else ("pasar" if _inicio_carga_ms.has("pasar") else "")
	if jugador.al_arco or accion == "":
		return false
	var carga := _carga(accion)
	var hacia := _direccion_taco()
	if hacia == Vector3.ZERO:
		hacia = -jugador.mirando
	_inicio_carga_ms.erase(accion)
	_guardados.erase(GOLPES[accion])
	if not jugador.intentar_golpe(GOLPES[accion], carga, "taco", hacia):
		_guardar(GOLPES[accion], carga, buffer_taco, "taco", hacia)
	return true


## Hacia dónde saldría un TACO si soltaras ahora (ZERO = saldría un golpe normal). Lo pregunta la flecha del piso.
func taco_ahora() -> Vector3:
	return Vector3.ZERO if solo_enviar else _direccion_taco()


## GLOBO: con Pase apretado (sin soltarlo), Dominar lanza un pase alto con la fuerza que llevaba Pase.
## Después, soltar Pase o Dominar no hace nada. Si la pelota no llega todavía, espera como el buffer.
func _globo() -> void:
	var carga := _carga("pasar")
	_inicio_carga_ms.erase("pasar")
	_guardados.erase("Pase")
	if not jugador.intentar_golpe("Pase", carga, "globo") and buffer > 0.0:
		_guardar("Pase", carga, buffer, "globo", Vector3.ZERO)


## Guarda un golpe soltado antes de tiempo, para que espere a la pelota "espera" segundos.
func _guardar(golpe: String, carga: float, espera: float, variante: String, hacia: Vector3) -> void:
	var ahora := Time.get_ticks_msec()
	_guardados[golpe] = [carga, ahora + int(espera * 1000.0), variante, hacia, ahora]


## Buffer: un golpe guardado sale apenas se puede; si pasa su tiempo, se olvida.
## Cada guardado: [carga, hasta cuándo (ms), variante, dirección, cuándo se soltó el botón (ms)].
func _soltar_guardados() -> void:
	for golpe in _guardados.keys():
		var guardado: Array = _guardados[golpe]
		if Time.get_ticks_msec() > guardado[1]:
			_guardados.erase(golpe)
		else:
			var variante: String = guardado[2]
			var hacia: Vector3 = guardado[3]
			if jugador.golpe_listo(golpe, variante, hacia):
				_guardados.erase(golpe)
				jugador.anticipo_golpe = (Time.get_ticks_msec() - guardado[4]) / 1000.0  # [+turbo] timing: cuánto se adelantó
				jugador.intentar_golpe(golpe, guardado[0], variante, hacia)
				jugador.anticipo_golpe = -1.0


## Anota cómo mira el jugador ahora (y olvida lo más viejo que memoria_mirada_taco) y la última dirección apuntada.
func _recordar(direccion: Vector3) -> void:
	var ahora := Time.get_ticks_msec()
	_miradas.append([ahora, jugador.mirando])
	while _miradas.size() > 1 and ahora - _miradas[0][0] > int(memoria_mirada_taco * 1000.0):
		_miradas.pop_front()
	if direccion.length() > 0.3:
		_ultima_direccion = direccion.normalized()
		_ultima_direccion_ms = ahora


## TACO al soltar: si apuntas (o apuntaste hace un instante) a más de angulo_taco de como mirabas en los últimos
## memoria_mirada_taco segundos, devuelve hacia dónde apuntas; si no, Vector3.ZERO. Con la pelota en las manos, nunca.
func _direccion_taco() -> Vector3:
	if jugador.tiene_pelota_en_manos() or Time.get_ticks_msec() - _ultima_direccion_ms > int(memoria_mirada_taco * 1000.0):
		return Vector3.ZERO
	for mirada in _miradas:
		if rad_to_deg(_ultima_direccion.angle_to(mirada[1])) > angulo_taco:
			return _ultima_direccion
	return Vector3.ZERO


## GIRO FINO. Sin apuntar: se queda mirando donde está (no termina un giro a medias: un toque corto = giro chico).
## Teclado o cruz: gira a giro_grados_por_segundo. Stick: a la "Rapidez Giro" del jugador (continuo).
## Al caminar, el jugador mismo gira hacia "direccion" (salvo con fijar_mirada).
func _girar(direccion: Vector3, entrada: Vector2) -> void:
	if direccion.length() < 0.01:
		jugador.mirar_hacia(jugador.mirando)
	elif _es_digital(entrada) and giro_grados_por_segundo > 0.0:
		jugador.rapidez_giro_este_ciclo = giro_grados_por_segundo


## Teclado o cruz: dirección a fondo justo en una de las 8 direcciones. El stick da cualquier otra (continua).
## (Solo se mira de dónde viene la dirección; no se redondea nada.)
func _es_digital(entrada: Vector2) -> bool:
	if entrada.length() < 0.99:
		return false
	var octavos := entrada.angle() / (PI / 4.0)
	return absf(octavos - roundf(octavos)) < 0.01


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
	var base = _base_camara()
	if not mover_segun_camara or base == null:
		return Vector3(entrada.x, 0.0, entrada.y).limit_length(1.0)
	# Frente y derecha de la cámara, aplastados al piso (sin la inclinación hacia abajo).
	var frente: Vector3 = -base.z
	frente.y = 0.0
	var derecha: Vector3 = base.x
	derecha.y = 0.0
	if frente.length() < 0.01:
		# Cámara mirando justo hacia abajo: se usa su "arriba" de pantalla como frente.
		frente = base.y
		frente.y = 0.0
	return (derecha.normalized() * entrada.x - frente.normalized() * entrada.y).limit_length(1.0)


## [mixto-kurt] AL ARCO: hacia dónde se tira con Saltar. Si la flecha ya va a lo largo del arco (como antes), esa.
## Si no, IZQUIERDA/DERECHA de la pantalla (A/D, stick a los lados) se pasan al lado del arco que queda a la izquierda
## o a la derecha en pantalla; en las cámaras que miran el arco de costado (Lateral TV, FIFA), D = hacia el fondo de
## la pantalla y A = hacia la cámara. Así, Saltar + A/D siempre tira al arquero, con cualquier cámara.
## Devuelve ZERO si no hay que tirarse (sin flecha, o solo hacia la cancha o el arco).
func _direccion_estirada(entrada: Vector2, direccion: Vector3) -> Vector3:
	var frente: Vector3 = jugador._frente_al_campo()
	var linea := frente.cross(Vector3.UP).normalized()  # a lo largo del arco
	if absf(direccion.dot(linea)) > 0.5:
		return Vector3.ZERO  # ya va de lado: saltar() lo tira como siempre
	if absf(entrada.x) < 0.3:
		return Vector3.ZERO
	var base = _base_camara()
	if base == null:
		return linea * signf(entrada.x)
	var signo: float = base.x.dot(linea)  # ¿la derecha de la pantalla va hacia +linea?
	if absf(signo) < 0.3:
		signo = (-base.z).dot(linea)  # arco de costado: derecha = hacia el fondo de la pantalla
	return linea * signf(signo) * signf(entrada.x)


# ---------------------------------------------------------------- [online] Botones en un solo lugar

## Hacia dónde mira la cámara (su Basis), o null si no hay. Remoto: la cámara del invitado, que viene en su paquete.
func _base_camara() -> Variant:
	if not remoto.is_empty():
		return Basis(remoto.get("x", Vector3.RIGHT), remoto.get("y", Vector3.UP), remoto.get("z", Vector3.BACK))
	var camara := get_viewport().get_camera_3d()
	return camara.global_basis if camara != null else null


## Las flechas o el stick (−1 a 1 en cada eje).
func _vector() -> Vector2:
	if not remoto.is_empty():
		return remoto.get("e", Vector2.ZERO)
	return Input.get_vector(prefijo + "izquierda", prefijo + "derecha", prefijo + "adelante", prefijo + "atras")


## ¿Se mantiene apretado este botón ("correr", "atajar"...)?
func _mantiene(accion: String) -> bool:
	if not remoto.is_empty():
		return accion in remoto.get("m", [])
	return InputMap.has_action(prefijo + accion) and Input.is_action_pressed(prefijo + accion)


func _apreto(accion: String) -> bool:
	return _bordes.get(accion, [false, false])[0]


func _solto(accion: String) -> bool:
	return _bordes.get(accion, [false, false])[1]


## Al empezar cada ciclo: qué botones se apretaron y soltaron. Remoto: comparando los contadores que manda el invitado
## (si un apretón y su suelta llegan juntos, la suelta cuenta en el ciclo siguiente: así el golpe sale igual).
func _leer_bordes() -> void:
	_bordes.clear()
	for accion in BOTONES:
		if remoto.is_empty():
			if InputMap.has_action(prefijo + accion):
				_bordes[accion] = [Input.is_action_just_pressed(prefijo + accion), Input.is_action_just_released(prefijo + accion)]
			continue
		var apretones: int = remoto.get("a", {}).get(accion, 0)
		var sueltas: int = remoto.get("s", {}).get(accion, 0)
		var visto: Array = _vistos.get(accion, [apretones, sueltas])
		var apreto: bool = apretones != visto[0]
		var solto: bool = sueltas != visto[1] and not apreto
		_vistos[accion] = [apretones, sueltas if not apreto else visto[1]]
		_bordes[accion] = [apreto, solto]


## INVITADO: junta los botones de este ciclo y los manda al anfitrión (GameManager.red → red_partida.gd).
func _enviar() -> void:
	var mantenidos := []
	for accion in BOTONES + ["correr"]:
		if not InputMap.has_action(prefijo + accion):
			continue
		if Input.is_action_just_pressed(prefijo + accion):
			_apretones[accion] = _apretones.get(accion, 0) + 1
		if Input.is_action_just_released(prefijo + accion):
			_sueltas[accion] = _sueltas.get(accion, 0) + 1
		if Input.is_action_pressed(prefijo + accion):
			mantenidos.append(accion)
	var paquete := {"e": _vector(), "m": mantenidos, "a": _apretones.duplicate(), "s": _sueltas.duplicate()}
	var camara := get_viewport().get_camera_3d()
	if camara != null:
		paquete.x = camara.global_basis.x
		paquete.y = camara.global_basis.y
		paquete.z = camara.global_basis.z
	GameManager.red.enviar_entrada(paquete)


# ---------------------------------------------------------------- Mirar en primera persona

var _mouse_suelto: bool = false  # el jugador soltó el mouse con Esc


func _unhandled_input(evento: InputEvent) -> void:
	if not is_physics_processing() or not remoto.is_empty() or _camara_propia() == null:
		return
	if evento is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_girar_camara(_camara_propia(), -evento.relative.x * giro_mouse, -evento.relative.y * giro_mouse)
	elif evento is InputEventKey and evento.pressed and evento.keycode == KEY_ESCAPE:
		_mouse_suelto = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif evento is InputEventMouseButton and evento.pressed:
		_mouse_suelto = false


## Cada ciclo: atrapa o suelta el mouse según la cámara activa y gira con el stick derecho.
func _mirar(delta: float) -> void:
	if not remoto.is_empty():
		return  # [online] el jugador de un invitado mira con la cámara del invitado, en su PC
	var camara := _camara_propia()
	if camara == null:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if not _mouse_suelto and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var stick := Vector2(Input.get_joy_axis(_numero_mando(), JOY_AXIS_RIGHT_X), Input.get_joy_axis(_numero_mando(), JOY_AXIS_RIGHT_Y))
	if stick.length() > zona_muerta_stick:
		_girar_camara(camara, -stick.x * giro_stick * delta, -stick.y * giro_stick * delta)


## La cámara activa si cuelga de este jugador (primera persona); si no, null.
func _camara_propia() -> Camera3D:
	var camara := get_viewport().get_camera_3d()
	return camara if camara != null and jugador != null and jugador.is_ancestor_of(camara) else null


## Gira la cámara: horizontal sin límite; vertical entre limite_abajo y limite_arriba (grados).
## Primera persona: gira la cámara misma. Tercera persona (Rig → Pivot → Camera3D): gira el Pivot y la cámara
## da vueltas alrededor del jugador; ahí no sube de la horizontal (si no, quedaría bajo el piso).
func _girar_camara(camara: Camera3D, horizontal: float, vertical: float) -> void:
	if invertir_vertical:
		vertical = -vertical
	var nodo: Node3D = camara.get_parent() if camara.get_parent().name == "Pivot" else camara
	nodo.rotation.y += deg_to_rad(horizontal)
	nodo.rotation.x = clampf(nodo.rotation.x + deg_to_rad(vertical), deg_to_rad(-limite_abajo), deg_to_rad(limite_arriba if nodo == camara else 0.0))


## Número del mando de este jugador (el del Inspector, o según el prefijo: p1_ → 0, p2_ → 1...).
func _numero_mando() -> int:
	return mando if mando >= 0 else maxi(int(prefijo.substr(1, 1)) - 1, 0)


# ---------------------------------------------------------------- Vibración

func _vibrar_golpe(_golpe: String, calidad: float) -> void:
	_vibrar(vibracion_perfecto if calidad >= desde_calidad_perfecto else vibracion_golpe)


## Un toque SIN botón (roce): la pelota lo avisa con un nombre sin espacio ("pies", "cuerpo", "pecho", "taco").
func _vibrar_roce(por: Node, golpe: String) -> void:
	if por == jugador and not " " in golpe:
		_vibrar(vibracion_roce)


## Vibra el mando de este jugador, solo si lo maneja un humano (con la IA activa este Control está apagado).
func _vibrar(cual: Vector2) -> void:
	var numero := _numero_mando()
	if not vibrar or not is_physics_processing() or not numero in Input.get_connected_joypads():
		return
	Input.start_joy_vibration(numero, cual.x * 0.5, cual.x, cual.y)

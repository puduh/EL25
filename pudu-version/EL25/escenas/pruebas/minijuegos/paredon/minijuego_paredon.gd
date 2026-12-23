# minijuego_paredon.gd — MINIJUEGO DEL PAREDÓN (castigo al final, otra opción además de las patadas; idea del juego de
# Kurt, rehecha para esta versión el 2026-12-14). El que perdió se para DE ESPALDAS pegado a un MURO LATERAL (el de
# los grafitis en las canchas de Kurt) y los demás, por turnos, le tiran UN pelotazo cada uno desde unos 7 m.
#   · El que perdió NO ataja, pero se mueve de lado a lado para esquivar (izquierda/derecha; la CPU se mueve sola).
#     Si le pegan, se queja un rato sin moverse.
#   · El que tira, en 2 fases (botón = REMATE):
#     1. CARGA: durante "duracion_carga" segundos aprieta Remate muchas veces. Con cada apretón da un paso atrás:
#        más apretones = más VUELO = el pelotazo sale más fuerte.
#     2. APUNTAR: una MIRA en el muro muestra dónde va a pegar la pelota; se mueve con izquierda/derecha para
#        alcanzar al que perdió, que se está moviendo. Remate = corre y patea. Si se acaba "tiempo_apuntar", patea solo.
#   · Los CPU cargan y apuntan solos. Al final: cuántos pelotazos le dieron, y Otra partida / Volver al menú.
# Abierta directo con F6: pierde el puesto 4 y PLAYER 1 tira con teclado (A/D o flechas + J).
# LARGO (~350 líneas): turnos + 2 fases + esquivar. En la versión base: las fases y el esquive en su propio nodo.
# Depende de: GameManager (participantes, perdedor, humano_de, nombre_puesto, apariencia_de, vestir,
#   empezar_con_arquero, ir_al_menu), la cancha (grupo "cancha": area_de_juego dice dónde está el muro lateral),
#   jugador.tscn (se crean aquí, con el Control apagado; el tiro es el golpe "patadon" para la animación de Kurt) y la
#   pelota (pelota.tscn: su señal golpeada dice si le pegó). Señales: ninguna.
# [online] En una partida online lo juega el anfitrión y los demás lo ven y mandan sus botones (red/red_minijuego.gd).
extends Node3D

const RED_MINIJUEGO := preload("res://escenas/pruebas/red/red_minijuego.gd")  # [online]
const JUGADOR := preload("res://escenas/pruebas/jugador/jugador.tscn")

## Muro lateral si la cancha no dice dónde está (x), y el centro del paredón a lo largo del muro (z; en las canchas
## de Kurt, el medio de los grafitis).
@export var muro_x_sin_cancha: float = -8.0
@export var centro_z: float = -1.7
## Cuánto se puede mover de lado el que perdió (m desde el centro) y a qué distancia del muro está parado.
@export var ancho_esquive: float = 2.3
@export var despegue_muro: float = 0.55
## Distancia del muro a la pelota (m) y del que tira a la pelota antes de tomar vuelo.
@export var distancia_tiro: float = 7.0
@export var distancia_tirador: float = 0.8
## Los que esperan su turno: en fila, a estos metros del muro, separados así.
@export var fila_x: float = 10.0
@export var separacion: float = 1.6

@export_group("Fase 1: carga (vuelo)")
## Segundos que dura la carga, apretones que cuentan como máximo, y metros que retrocede con cada apretón.
@export var duracion_carga: float = 3.0
@export var apretones_maximos: int = 20
@export var paso_vuelo: float = 0.2
## Rapidez del pelotazo sin carga y con carga máxima (m/s).
@export var rapidez_minima: float = 12.0
@export var rapidez_maxima: float = 25.0
## Desde esta carga (0 a 1) el pelotazo sale con FULGOR (brilla y deja estela, como el remate con las 4 cargas).
@export_range(0.0, 1.0) var carga_para_fulgor: float = 0.7

@export_group("Fase 2: apuntar")
## Segundos para apuntar; rapidez de la mira (m/s); altura del muro a la que va (m sobre el piso).
@export var tiempo_apuntar: float = 6.0
@export var rapidez_mira: float = 3.0
@export var altura_tiro: float = 1.0
## Rapidez de la carrera hacia la pelota (m/s) y lo que tarda el pie en llegar desde que empieza el "patadón".
@export var rapidez_carrera: float = 6.0
@export var espera_impacto: float = 0.3

@export_group("Esquivar")
## Rapidez de lado del que perdió (m/s), humano y CPU. Segundos quejándose si le pegan.
@export var rapidez_esquive: float = 2.6
@export var rapidez_esquive_cpu: float = 1.8
@export var segundos_dolor: float = 1.6

@export_group("CPU")
## Error de puntería de la CPU (m hacia un lado, al azar) y apretones por segundo (mínimo y máximo).
@export var error_cpu: float = 0.5
@export var ritmo_cpu_minimo: float = 3.0
@export var ritmo_cpu_maximo: float = 7.0

@export_group("Animaciones y sonidos (vacío = nada)")
@export var animacion_perdedor: String = "lament"
@export var animacion_golpe: String = "hit"
@export var animacion_festejo: String = "celebrate"
@export var sonido_tiro: AudioStream = preload("res://audio/efectos/remate_2.wav")
@export var sonido_golpe: AudioStream = preload("res://audio/efectos/cuerpo_1.wav")
@export var sonido_quejido: AudioStream = preload("res://audio/efectos/grito_esfuerzo.wav")
@export var tono_quejido: float = 0.7
@export var sonido_paso: AudioStream = preload("res://audio/efectos/menu_mover.wav")

var _red_mini: Node = null  # [online] la copia por red; null = offline
var _por_puesto: Array = []  # los muñecos en orden de puesto
var _turno: int = -1  # puesto del que tira
var _puesto_perdedor: int = -1
var _muro_x: float = -8.0
var _perdedor: CharacterBody3D
var _prefijo_perdedor: String = ""  # botones del que perdió ("" = CPU: esquiva sola)
var _dolor_hasta_ms: int = 0
var _destino_cpu: float = 0.0
var _cambia_destino_ms: int = 0
var _le_pego: bool = false  # el tiro de este turno le pegó
var _apreto: bool = false  # el que tiene el turno apretó Remate (lo pone _unhandled_input)
var _prefijo: String = ""  # botones del que tira ("" = CPU)
var _caminante: CharacterBody3D = null  # el que camina hacia "_destino"
var _destino: Vector3


func _ready() -> void:
	_poner_cancha()
	for auto in get_tree().get_nodes_in_group("auto"):  # en la Calle no pasan autos durante el castigo
		auto.queue_free()
	var cancha := get_tree().get_first_node_in_group("cancha")
	_muro_x = muro_x_sin_cancha
	if cancha != null and cancha.get("area_de_juego") is Rect2 and (cancha.area_de_juego as Rect2).size.x > 0.0:
		_muro_x = (cancha.area_de_juego as Rect2).position.x  # el muro de los grafitis de Kurt
	var perdedor: int = GameManager.perdedor if GameManager.perdedor >= 0 else GameManager.PUESTOS - 1
	var puestos: int = maxi(GameManager.participantes.size(), GameManager.PUESTOS)
	_por_puesto.resize(puestos)
	_puesto_perdedor = perdedor
	_perdedor = _crear(perdedor, Vector3(_muro_x + despegue_muro, 0, centro_z), Vector3.LEFT)
	_perdedor.velocidad = rapidez_esquive
	_perdedor.fijar_mirada = true  # se corre de lado mirando el muro
	_prefijo_perdedor = GameManager.humano_de(perdedor).get("prefijo", "")
	var tiradores: Array = range(puestos).filter(func(p): return p != perdedor)
	for i in tiradores.size():
		var z := centro_z + (i - (tiradores.size() - 1) / 2.0) * separacion + 3.0
		tiradores[i] = [tiradores[i], _crear(tiradores[i], Vector3(_muro_x + fila_x, 0, z), Vector3.LEFT)]
	var camara: Camera3D = $Camara
	camara.look_at_from_position(Vector3(_muro_x + distancia_tiro + 9.0, 5.0, centro_z + 2.0), Vector3(_muro_x + 1.5, 0.8, centro_z))
	%Marca.rotation = Vector3(0, 0, PI / 2.0)  # el disco, de frente (pegado al muro)
	%Marca.visible = false
	%Botones.visible = false
	%OtraPartida.pressed.connect(GameManager.empezar_con_arquero.bind(perdedor))
	%VolverMenu.pressed.connect(GameManager.ir_al_menu)
	_apagar_ayudas.call_deferred()
	RED_MINIJUEGO.acomodar_botones(%OtraPartida, %VolverMenu)
	_red_mini = RED_MINIJUEGO.agregar(self, _por_puesto, $Pelota, _estado_online, _mostrar_online)
	if _red_mini != null:
		if not _red_mini.es_anfitrion():
			set_physics_process(false)
			return  # [online] el invitado solo mira y manda sus botones
		await _red_mini.esperar_a_todos()
	$Pelota.golpeada.connect(_al_tocar_pelota)
	_pelotazos(tiradores)


## [online] Lo que el anfitrión le cuenta a los invitados, y cómo lo muestran.
func _estado_online() -> Dictionary:
	return {"a": %Aviso.text, "b": %Botones.visible, "m": %Marca.visible, "mz": %Marca.position.z}


func _mostrar_online(estado: Dictionary) -> void:
	%Aviso.text = estado.a
	if estado.b and not %Botones.visible:
		%Botones.visible = true
		%VolverMenu.grab_focus()
	%Marca.visible = estado.m
	%Marca.position = Vector3(_muro_x + 0.05, altura_tiro, estado.mz)


## Izquierda/derecha de un puesto: de este PC o del suyo.
func _eje(puesto: int, prefijo: String) -> float:
	if _red_mini != null and (_red_mini.es_remoto(puesto) or GameManager.humano_de(puesto).is_empty()):
		return _red_mini.eje(puesto)
	return Input.get_axis(prefijo + "izquierda", prefijo + "derecha")


## [online] ¿El turno es de alguien de otro PC (o que se acaba de ir)?
func _es_remoto() -> bool:
	return _red_mini != null and _turno >= 0 and (_red_mini.es_remoto(_turno) or GameManager.humano_de(_turno).is_empty())


func _process(_delta: float) -> void:
	if _prefijo != "" and _es_remoto() and _red_mini.apreto(_turno):
		_apreto = true


func _unhandled_input(evento: InputEvent) -> void:
	if _prefijo != "" and not _es_remoto() and evento.is_action_pressed(_prefijo + "rematar"):
		_apreto = true


func _physics_process(_delta: float) -> void:
	_esquivar()
	if _caminante == null:
		return
	var falta := _destino - _caminante.global_position
	falta.y = 0.0
	if falta.length() < 0.08:
		_caminante.direccion_deseada = Vector3.ZERO
		_caminante.velocity = Vector3(0, _caminante.velocity.y, 0)
		_caminante.mirar_hacia(Vector3.LEFT)
		_caminante = null
	else:
		_caminante.direccion_deseada = falta.normalized()


## El que perdió se mueve de lado pegado al muro (humano con izquierda/derecha; la CPU va a puntos al azar).
func _esquivar() -> void:
	if _perdedor == null:
		return
	var lado := 0.0
	var ahora := Time.get_ticks_msec()
	if ahora < _dolor_hasta_ms:
		lado = 0.0
	elif _prefijo_perdedor != "":
		# De espaldas a la cámara mirando el muro (−X): su derecha en la pantalla es −Z.
		lado = -_eje(_puesto_perdedor, _prefijo_perdedor)
	else:
		if ahora > _cambia_destino_ms:
			_destino_cpu = centro_z + randf_range(-ancho_esquive, ancho_esquive)
			_cambia_destino_ms = ahora + randi_range(700, 1600)
		var falta := _destino_cpu - _perdedor.global_position.z
		lado = clampf(falta * 2.0, -1.0, 1.0) * rapidez_esquive_cpu / rapidez_esquive if absf(falta) > 0.1 else 0.0
	var z := _perdedor.global_position.z
	if (z <= centro_z - ancho_esquive and lado < 0.0) or (z >= centro_z + ancho_esquive and lado > 0.0):
		lado = 0.0  # no sale del paredón
	_perdedor.direccion_deseada = Vector3(0, 0, lado)
	_perdedor.mirar_hacia(Vector3.LEFT, true)  # siempre de espaldas: mirando el muro


func _pelotazos(tiradores: Array) -> void:
	var total := tiradores.size()
	var aciertos := 0
	%Aviso.text = "PELOTAZO EN LA RAJA PARA %s: %d %s" % [_perdedor.nombre_jugador, total, "PELOTAZO" if total == 1 else "PELOTAZOS"]  # [mixto-kurt]
	_animar(_perdedor, "quieto_con", animacion_perdedor)
	await _esperar(2.0)
	var marca := Vector3(_muro_x + distancia_tiro, 0, centro_z)
	for t in tiradores:
		var cuerpo: CharacterBody3D = t[1]
		_turno = t[0]
		_prefijo = GameManager.humano_de(_turno).get("prefijo", "")
		if _red_mini != null and _red_mini.es_remoto(_turno):
			_red_mini.empezar_turno(_turno)
		var fila: Vector3 = cuerpo.global_position
		cuerpo.colocar(marca + Vector3(distancia_tirador, cuerpo.media_altura, 0))
		cuerpo.mirar_hacia(Vector3.LEFT, true)
		$Pelota.colocar(marca + Vector3(0, 0.11, 0))
		await _esperar(0.4)
		if await _un_pelotazo(cuerpo, marca):
			aciertos += 1
			_animar(cuerpo, "gesto", animacion_festejo)
		await _esperar(1.2)
		cuerpo.colocar(fila)
	_prefijo = ""
	_turno = -1
	%Marca.visible = false
	%Aviso.text = "¡LISTO! A %s le dieron %d de %d" % [_perdedor.nombre_jugador, aciertos, total]
	%Botones.visible = true
	%OtraPartida.grab_focus()


## Un turno: carga (vuelo), apuntar, correr y patear. Devuelve true si le pegó.
func _un_pelotazo(cuerpo: CharacterBody3D, marca: Vector3) -> bool:
	cuerpo.fijar_mirada = true  # toma vuelo caminando hacia atrás sin darse vuelta
	var fuerza: float = await _cargar(cuerpo)
	var rapidez := lerpf(rapidez_minima, rapidez_maxima, fuerza)
	var apunta: float = await _apuntar(cuerpo, marca, rapidez)
	%Aviso.text = "¡%s!" % cuerpo.nombre_jugador
	_caminar_a(cuerpo, marca + Vector3(distancia_tirador * 0.6, 0, 0), rapidez_carrera)
	while _caminante != null:
		await get_tree().physics_frame
	cuerpo.golpeo.emit("patadon", fuerza)  # animación de la patada (modelo_kurt.gd)
	await _esperar(espera_impacto)
	%Marca.visible = false
	_le_pego = false
	_tirar(Vector3(_muro_x, altura_tiro, apunta), rapidez)
	if fuerza >= carga_para_fulgor:
		$Pelota.get_node("Fulgor").encender()  # pateó bien: la pelota brilla
		if _red_mini != null:
			_red_mini.avisar("fulgor", [])
	_sonar(sonido_tiro)
	var hasta := Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < hasta and not _le_pego and $Pelota.global_position.x > _muro_x + 0.25:
		await get_tree().physics_frame
	%Aviso.text = "¡LE DIO!" if _le_pego else "¡LO ESQUIVÓ!"
	return _le_pego


## FASE 1: apretar Remate muchas veces; cada apretón = un paso atrás (vuelo). Devuelve la fuerza (0 a 1).
func _cargar(cuerpo: CharacterBody3D) -> float:
	var humano := _prefijo != ""
	%Aviso.text = "%s: ¡APRIETA REMATE MUCHAS VECES!" % cuerpo.nombre_jugador if humano else "%s toma vuelo…" % cuerpo.nombre_jugador
	var ritmo := randf_range(ritmo_cpu_minimo, ritmo_cpu_maximo)
	var apretones := 0
	var tiempo := 0.0
	var siguiente_cpu := 0.0
	var desde := cuerpo.global_position
	_apreto = false
	while tiempo < duracion_carga:
		await get_tree().process_frame
		tiempo += get_process_delta_time()
		var apreto := _apreto if humano else tiempo >= siguiente_cpu
		_apreto = false
		if not humano and apreto:
			siguiente_cpu = tiempo + 1.0 / ritmo
		if apreto and apretones < apretones_maximos:
			apretones += 1
			_sonar(sonido_paso, 0.8 + 0.6 * apretones / float(apretones_maximos))
			_caminar_a(cuerpo, Vector3(desde.x + paso_vuelo * apretones, desde.y, desde.z), 3.0)
			var llenos := roundi(10.0 * apretones / apretones_maximos)
			var barra := "▮".repeat(llenos) + "▯".repeat(10 - llenos)
			%Aviso.text = "%s: %s" % [cuerpo.nombre_jugador, barra]
	return apretones / float(apretones_maximos)


## FASE 2: la mira en el muro marca dónde va a pegar (z); se mueve con izquierda/derecha. Remate = patea.
## La CPU apunta adonde va a estar el que perdió (con error). Devuelve la z de la mira.
func _apuntar(cuerpo: CharacterBody3D, marca: Vector3, rapidez: float) -> float:
	var apunta := centro_z
	%Marca.visible = true
	%Marca.position = Vector3(_muro_x + 0.05, altura_tiro, apunta)
	if _prefijo == "":
		%Aviso.text = "%s apunta…" % cuerpo.nombre_jugador
		var vuelo := (marca.x - _muro_x) / rapidez + (cuerpo.global_position.x - marca.x) / rapidez_carrera
		var meta := _perdedor.global_position.z + _perdedor.velocity.z * vuelo + randf_range(-error_cpu, error_cpu)
		var hasta := Time.get_ticks_msec() + randi_range(900, 1800)
		while Time.get_ticks_msec() < hasta:
			await get_tree().process_frame
			apunta = move_toward(apunta, meta, rapidez_mira * get_process_delta_time())
			%Marca.position.z = apunta
		return apunta
	%Aviso.text = "%s: MUEVE LA MIRA y aprieta REMATE" % cuerpo.nombre_jugador
	_apreto = false
	var inicio := Time.get_ticks_msec()
	while not _apreto and Time.get_ticks_msec() - inicio < int(tiempo_apuntar * 1000.0):
		await get_tree().process_frame
		var lado := -_eje(_turno, _prefijo)  # derecha en pantalla = −Z
		apunta = clampf(apunta + lado * rapidez_mira * get_process_delta_time(),
				centro_z - ancho_esquive - 0.5, centro_z + ancho_esquive + 0.5)
		%Marca.position.z = apunta
	return apunta


## Pelotazo hacia "mira" con esa rapidez horizontal, compensando la caída para llegar a la altura de la mira.
func _tirar(mira: Vector3, rapidez: float) -> void:
	var pelota: RigidBody3D = $Pelota
	var al_muro := mira - pelota.global_position
	var plano := Vector3(al_muro.x, 0.0, al_muro.z)
	var t := plano.length() / rapidez
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity") * pelota.gravity_scale
	var subida := al_muro.y / t + 0.5 * g * t
	pelota.golpear(plano.normalized() * rapidez + Vector3.UP * subida, null, "pelotazo")


func _al_tocar_pelota(por: Node, _golpe: String) -> void:
	if por != _perdedor or _le_pego:
		return
	_le_pego = true
	_dolor_hasta_ms = Time.get_ticks_msec() + int(segundos_dolor * 1000.0)
	_animar(_perdedor, "gesto", animacion_golpe)
	_sonar(sonido_golpe)
	_sonar(sonido_quejido, tono_quejido)


func _caminar_a(cuerpo: CharacterBody3D, destino: Vector3, rapidez: float) -> void:
	cuerpo.velocidad = rapidez
	_destino = destino
	_caminante = cuerpo


## El castigo se hace en la cancha de Kurt de la partida que se acaba de jugar (igual que las patadas).
func _poner_cancha() -> void:
	var ruta: String = GameManager.CANCHAS.get(GameManager.cancha_para_jugar(), "")
	var vieja := get_node_or_null("Cancha")
	if ruta == "" or vieja == null or vieja.scene_file_path == ruta or not ResourceLoader.exists(ruta):
		return
	var nueva: Node = load(ruta).instantiate()
	var lugar := vieja.get_index()
	remove_child(vieja)
	vieja.free()
	nueva.name = "Cancha"
	add_child(nueva)
	move_child(nueva, lugar)


## Crea un personaje vestido como ese puesto, parado (pies) en "lugar", mirando hacia "mira" y sin leer botones.
func _crear(puesto: int, lugar: Vector3, mira: Vector3) -> CharacterBody3D:
	var cuerpo: CharacterBody3D = JUGADOR.instantiate()
	GameManager.vestir(cuerpo.get_node("Cuerpo/Modelo"), GameManager.apariencia_de(puesto))
	cuerpo.nombre_jugador = GameManager.participantes[puesto].nombre if puesto < GameManager.participantes.size() \
			else GameManager.nombre_puesto(puesto)
	cuerpo.get_node("IA").activa = false
	add_child(cuerpo)
	cuerpo.get_node("Control").process_mode = Node.PROCESS_MODE_DISABLED
	cuerpo.colocar(lugar + Vector3.UP * cuerpo.media_altura)
	cuerpo.mirar_hacia(mira, true)
	_por_puesto[puesto] = cuerpo
	return cuerpo


func _animar(cuerpo: Node, metodo: String, animacion: String) -> void:
	var modelo := cuerpo.get_node_or_null("Cuerpo/Modelo") if is_instance_valid(cuerpo) else null
	if animacion != "" and modelo != null and modelo.has_method(metodo):
		modelo.call(metodo, animacion)
		if _red_mini != null:
			_red_mini.avisar("animar", [_por_puesto.find(cuerpo), metodo, animacion])


func _sonar(sonido: AudioStream, tono: float = 1.0) -> void:
	RED_MINIJUEGO.sonar(self, sonido, tono)
	if _red_mini != null and sonido != null:
		_red_mini.avisar("sonar", [sonido.resource_path, tono])


func _esperar(segundos: float) -> void:
	await get_tree().create_timer(segundos).timeout


## Las zonas de colores y textos de depuración (grupo "ayudas_visuales") no se ven en el minijuego.
func _apagar_ayudas() -> void:
	for ayuda in get_tree().get_nodes_in_group("ayudas_visuales"):
		ayuda.visible = false

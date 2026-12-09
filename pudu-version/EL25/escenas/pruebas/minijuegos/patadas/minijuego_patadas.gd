# minijuego_patadas.gd — MINIJUEGO DE PATADAS (castigo al final). El que perdió está de espaldas frente al arco y
# los demás, por turnos, le pegan UNA patada cada uno. Cada patada tiene 2 fases (botón = REMATE del que patea):
#   FASE 1, TIMING: una flecha va y viene por una barra roja con verde al medio; hay que apretar en lo verde, 3 veces.
#     Con cada apretón el que patea camina un paso hacia atrás (toma vuelo, como para un penal); después corre a patear.
#   FASE 2, FUERZA: durante "duracion_bombeo" segundos se aprieta muchas veces; la barra de bombeo sube con cada
#     apretón y baja sola. El que patea brilla más mientras más fuerza junta.
# RESULTADO: 3 aciertos + fuerza ≥ "fuerza_perfecta" = PERFECTA (sale de cara al piso) · 3 aciertos + fuerza media =
#   MEDIA (salta un poco y se queja) · 3 aciertos sin fuerza = DÉBIL (no le pasa nada) · sin los 3 aciertos = al aire
#   (fuerte o débil, según la fuerza). Los CPU patean solos. Al final: Otra partida o Volver al menú.
# Abierta directo con F6: pierde el puesto 4 y PLAYER 1 patea con teclado (J).
# LARGO (~285 líneas): turnos + 2 fases + reacciones. En la versión base: cada fase y las reacciones en su propio nodo.
# Depende de: GameManager (participantes, perdedor, humano_de, nombre_puesto, apariencia_de, vestir, empezar_con_arquero),
#   jugador.tscn (se crean aquí; su Control queda apagado y la patada es el gesto del modelo) y Barras (barras_patada.gd).
extends Node3D

const JUGADOR := preload("res://escenas/pruebas/jugador/jugador.tscn")

## Donde está el que perdió (sus pies), mirando al arco (−Z).
@export var lugar_perdedor: Vector3 = Vector3(0, 0, -5.0)
## Metros detrás de él donde queda el pie del que patea, y cuánto se corre si la patada va al aire.
@export var distancia_patada: float = 0.9
@export var desvio_al_aire: float = 0.8
## Los que esperan su turno: en fila, en esta z.
@export var fila_z: float = 3.0
@export var separacion: float = 2.0

@export_group("Fase 1: timing")
## Velocidad de la flecha (idas por segundo). Más alto = más difícil.
@export var velocidad_barra: float = 1.6
## Ancho de la zona verde (fracción de la barra).
@export_range(0.05, 1.0) var ancho_verde: float = 0.2
## Metros que retrocede con cada apretón (toma vuelo) y a qué rapidez camina hacia atrás (m/s).
@export var paso_vuelo: float = 0.8
## Dónde va el centro de la barra de timing: metros detrás del punto de partida del que patea (en el piso, fija).
@export var distancia_barra: float = 2.05
@export var rapidez_vuelo: float = 1.6
## Rapidez (m/s) de la carrera hacia la patada.
@export var rapidez_carrera: float = 5.0

@export_group("Fase 2: fuerza (bombeo)")
## Segundos que dura el bombeo.
@export var duracion_bombeo: float = 3.0
## Apretones que cuentan, como máximo, en esos segundos (con todos, la barra llega arriba).
@export var presiones_maximas: int = 24
## Cuánto baja sola la barra por segundo (0 a 1).
@export var bajada_bombeo: float = 0.25
## Fuerza (0 a 1) para patada media y para patada perfecta.
@export_range(0.0, 1.0) var fuerza_media: float = 0.35
@export_range(0.0, 1.0) var fuerza_perfecta: float = 0.7
## Brillo máximo del que patea (luz) con la barra llena.
@export var brillo_maximo: float = 4.0

@export_group("CPU")
## Probabilidad de que un CPU acierte cada timing, y cuánto aprieta (fracción de presiones_maximas).
@export_range(0.0, 1.0) var acierto_cpu: float = 0.65
@export_range(0.0, 1.0) var ganas_cpu_minimo: float = 0.4

@export_group("Sonidos (bus Efectos; vacío = sin sonido)")
@export var sonido_patada: AudioStream = preload("res://audio/efectos/remate_2.wav")
@export var sonido_quejido: AudioStream
@export var sonido_al_aire: AudioStream = preload("res://audio/efectos/pase_1.wav")

var _perdedor: CharacterBody3D
var _apreto: bool = false  # el que tiene el turno apretó Remate (lo pone _unhandled_input)
var _flecha_al_apretar: float = 0.0  # dónde estaba la flecha justo al apretar
var _prefijo: String = ""  # botones del que patea ("" = CPU)
var _flecha_t: float = 0.0
var _caminante: CharacterBody3D = null  # el que camina hacia "_destino" (con sus animaciones de caminar y trotar)
var _destino: Vector3
var _pateador: CharacterBody3D = null  # el que está pateando (las barras lo siguen en la pantalla)


func _ready() -> void:
	var perdedor: int = GameManager.perdedor if GameManager.perdedor >= 0 else GameManager.PUESTOS - 1
	var puestos: int = maxi(GameManager.participantes.size(), GameManager.PUESTOS)
	_perdedor = _crear(perdedor, lugar_perdedor)
	var pateadores: Array = range(puestos).filter(func(p): return p != perdedor)
	for i in pateadores.size():
		var x := (i - (pateadores.size() - 1) / 2.0) * separacion
		pateadores[i] = [pateadores[i], _crear(pateadores[i], Vector3(x, 0, fila_z))]
	%Botones.visible = false
	%Barras.ancho_verde = ancho_verde
	%Barras.fuerza_necesaria = fuerza_perfecta
	%OtraPartida.pressed.connect(GameManager.empezar_con_arquero.bind(perdedor))
	%VolverMenu.pressed.connect(GameManager.ir_al_menu)
	_apagar_ayudas.call_deferred()
	_patadas(pateadores)


func _unhandled_input(evento: InputEvent) -> void:
	if _prefijo != "" and evento.is_action_pressed(_prefijo + "rematar"):
		_apreto = true
		_flecha_al_apretar = %Barras.flecha


func _process(delta: float) -> void:
	if _pateador != null:
		%Barras.pies = $Camara.unproject_position(_pateador.global_position - Vector3(0, _pateador.media_altura, 0))
	if %Barras.ver_timing:
		_flecha_t += delta * velocidad_barra
		%Barras.flecha = pingpong(_flecha_t, 1.0)


func _physics_process(_delta: float) -> void:
	if _caminante == null:
		return
	var falta := _destino - _caminante.global_position
	falta.y = 0.0
	if falta.length() < 0.08:
		_caminante.direccion_deseada = Vector3.ZERO
		_caminante.velocity = Vector3(0, _caminante.velocity.y, 0)
		_caminante.mirar_hacia(Vector3.FORWARD)  # vuelve a mirar al que va a recibir
		_caminante = null
	else:
		_caminante.direccion_deseada = falta.normalized()


## Hace caminar (o correr) a un personaje hasta un punto; se puede esperar con _llegar().
func _caminar_a(cuerpo: CharacterBody3D, destino: Vector3, rapidez: float) -> void:
	cuerpo.velocidad = rapidez
	_destino = destino
	_caminante = cuerpo


func _llegar() -> void:
	while _caminante != null:
		await get_tree().physics_frame


func _patadas(pateadores: Array) -> void:
	var total := pateadores.size()
	%Aviso.text = "%s, TE GANASTE %d %s EN LA RAJA" % [_perdedor.nombre_jugador, total, "PATADA" if total == 1 else "PATADAS"]
	await _esperar(2.0)
	for i in total:
		var cuerpo: CharacterBody3D = pateadores[i][1]
		_prefijo = GameManager.humano_de(pateadores[i][0]).get("prefijo", "")
		await _una_patada(cuerpo)
		await _esperar(1.5)
		_perdedor_de_pie()
		cuerpo.colocar(Vector3(cuerpo.global_position.x + 2.5 * (1 if i % 2 == 0 else -1), cuerpo.media_altura, fila_z))
	_prefijo = ""
	%Aviso.text = "¡LISTO! %s quedó con la raja ardiendo" % _perdedor.nombre_jugador
	%Botones.visible = true
	%OtraPartida.grab_focus()


func _una_patada(cuerpo: CharacterBody3D) -> void:
	var detras := lugar_perdedor + Vector3(0, cuerpo.media_altura, distancia_patada)
	cuerpo.colocar(detras)
	cuerpo.mirar_hacia(Vector3.FORWARD, true)
	var luz := OmniLight3D.new()
	luz.light_color = Color(1, 0.6, 0.15)
	luz.light_energy = 0.0
	luz.omni_range = 2.5
	cuerpo.add_child(luz)
	_pateador = cuerpo
	%Barras.pies_timing = $Camara.unproject_position(lugar_perdedor + Vector3(0, 0, distancia_patada + distancia_barra))
	# FASE 1: timing, 3 apretones; con cada uno retrocede un paso (toma vuelo).
	var quien := "¡aprieta REMATE en lo verde!" if _prefijo != "" else "apuntando…"
	%Aviso.text = "%s: %s" % [cuerpo.nombre_jugador, quien]
	%Barras.aciertos = []
	%Barras.ver_timing = true
	for paso in 3:
		await _esperar_apreton()
		var acierto: bool = absf(_flecha_al_apretar - 0.5) <= ancho_verde / 2.0
		%Barras.aciertos.append(acierto)
		luz.light_energy = brillo_maximo * 0.15 * %Barras.aciertos.count(true)
		_caminar_a(cuerpo, detras + Vector3(0, 0, paso_vuelo * (paso + 1)), rapidez_vuelo)
	await _llegar()
	await _esperar(0.3)
	%Barras.ver_timing = false
	var certero: bool = %Barras.aciertos.count(true) == 3
	# FASE 2: bombeo.
	%Aviso.text = "%s: ¡APRIETA REMATE MUCHAS VECES!" % cuerpo.nombre_jugador if _prefijo != "" else "%s junta fuerza…" % cuerpo.nombre_jugador
	var fuerza: float = await _bombear(luz)
	# PATADA: corre y patea (al trasero si fue certero; al aire si no).
	var destino := detras if certero else detras + Vector3(desvio_al_aire, 0, 0)
	_caminar_a(cuerpo, destino, rapidez_carrera)
	await _llegar()
	cuerpo.golpeo.emit("remate", fuerza)
	await _esperar(0.15)
	luz.queue_free()
	await _resultado(certero, fuerza)


## Espera el apretón del que patea (humano) o lo simula (CPU: aprieta en lo verde con probabilidad acierto_cpu).
func _esperar_apreton() -> void:
	_apreto = false
	if _prefijo != "":
		while not _apreto:
			await get_tree().process_frame
		return
	var en_verde := randf() < acierto_cpu
	await _esperar(randf_range(0.3, 0.8))
	while (absf(%Barras.flecha - 0.5) <= ancho_verde / 2.0) != en_verde:
		await get_tree().process_frame
	_flecha_al_apretar = %Barras.flecha


## Fase 2: devuelve la fuerza (0 a 1) = nivel de la barra al terminar el tiempo.
func _bombear(luz: OmniLight3D) -> float:
	var subida := (1.0 + bajada_bombeo * duracion_bombeo) / presiones_maximas
	var ritmo_cpu := randf_range(ganas_cpu_minimo, 1.0) * presiones_maximas / duracion_bombeo
	var apretones := 0
	var tiempo := 0.0
	var siguiente_cpu := 0.0
	%Barras.bombeo = 0.0
	%Barras.ver_bombeo = true
	_apreto = false
	while tiempo < duracion_bombeo:
		var delta := get_process_delta_time()
		tiempo += delta
		var apreto := _apreto if _prefijo != "" else tiempo >= siguiente_cpu
		if _prefijo == "" and apreto:
			siguiente_cpu = tiempo + 1.0 / ritmo_cpu
		_apreto = false
		if apreto and apretones < presiones_maximas:
			apretones += 1
			%Barras.bombeo += subida
		%Barras.bombeo = clampf(%Barras.bombeo - bajada_bombeo * delta, 0.0, 1.0)
		luz.light_energy = brillo_maximo * (0.45 * %Barras.aciertos.count(true) / 3.0 + %Barras.bombeo)
		await get_tree().process_frame
	var fuerza: float = %Barras.bombeo
	await _esperar(0.3)
	%Barras.ver_bombeo = false
	return fuerza


## Qué le pasa al que recibe, según el timing (certero) y la fuerza.
func _resultado(certero: bool, fuerza: float) -> void:
	var modelo: Node3D = _perdedor.get_node("Cuerpo")
	if not certero:
		_sonar(sonido_al_aire)
		%Aviso.text = "¡PIFIA PEEEEENCAAAAA!" if fuerza >= fuerza_media else "VALISTE PICO"
		return
	_sonar(sonido_patada)
	if fuerza >= fuerza_perfecta:
		%Aviso.text = "¡FRACTURA DE ANO!"
		var cae := create_tween().set_parallel()
		cae.tween_property(modelo, "position", modelo.position + Vector3(0, -0.55, -1.4), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		cae.tween_property(modelo, "rotation:x", -PI / 2.0, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		await cae.finished
	elif fuerza >= fuerza_media:
		%Aviso.text = "¡TOMA QLO!"
		_sonar(sonido_quejido)
		var salto := create_tween()
		salto.tween_property(modelo, "position", modelo.position + Vector3(0, 0.35, -0.3), 0.15).set_ease(Tween.EASE_OUT)
		salto.tween_property(modelo, "position", modelo.position, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		await salto.finished
	else:
		%Aviso.text = "MARICOOOOON"


## Vuelve a pararse para la patada siguiente.
func _perdedor_de_pie() -> void:
	var modelo: Node3D = _perdedor.get_node("Cuerpo")
	var parar := create_tween().set_parallel()
	parar.tween_property(modelo, "position", Vector3.ZERO, 0.4)
	parar.tween_property(modelo, "rotation:x", 0.0, 0.4)


func _sonar(sonido: AudioStream) -> void:
	if sonido == null:
		return
	var reproductor := AudioStreamPlayer.new()
	reproductor.stream = sonido
	reproductor.bus = &"Efectos"
	add_child(reproductor)
	reproductor.finished.connect(reproductor.queue_free)
	reproductor.play()


func _esperar(segundos: float) -> void:
	await get_tree().create_timer(segundos).timeout


## Crea un personaje vestido como ese puesto, parado (pies) en "lugar", mirando al arco y sin leer botones.
func _crear(puesto: int, lugar: Vector3) -> CharacterBody3D:
	var cuerpo: CharacterBody3D = JUGADOR.instantiate()
	GameManager.vestir(cuerpo.get_node("Cuerpo/Modelo"), GameManager.apariencia_de(puesto))
	cuerpo.nombre_jugador = GameManager.participantes[puesto].nombre if puesto < GameManager.participantes.size() \
			else GameManager.nombre_puesto(puesto)
	cuerpo.get_node("IA").activa = false
	add_child(cuerpo)
	cuerpo.get_node("Control").process_mode = Node.PROCESS_MODE_DISABLED
	cuerpo.colocar(lugar + Vector3.UP * cuerpo.media_altura)
	cuerpo.mirar_hacia(Vector3.FORWARD, true)
	return cuerpo


## Las zonas de colores y textos de depuración (grupo "ayudas_visuales") no se ven en el minijuego.
func _apagar_ayudas() -> void:
	for ayuda in get_tree().get_nodes_in_group("ayudas_visuales"):
		ayuda.visible = false

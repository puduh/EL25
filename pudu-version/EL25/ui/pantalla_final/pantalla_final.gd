# pantalla_final.gd — PANTALLA FINAL "cinemática": al llegar a 25 (señal llegaron_a_la_meta de Puntos) el juego se
# congela, entran franjas negras arriba y abajo, una cámara se acerca despacio al que quedó AL ARCO y aparece:
#   "PLAYER 3, TE GANASTE 3 PATADAS EN LA RAJA"  (patadas = cantidad de jugadores − 1).
# Mientras se anuncia, suena la hinchada gritando (hinchada_final.wav).
# Después: ¡A las patadas! o Al paredón (dos castigos a elegir, escenas aparte), Revancha (misma partida) o Volver al menú.
# [online] Los castigos, la revancha y "Volver a la sala" los elige el anfitrión y van todos; el invitado puede salir.
# Depende de: Puntos (puntos_25.gd), grupos "arquero" y "jugadores", GameManager (autoload).
extends CanvasLayer

const RED_MINIJUEGO := preload("res://escenas/pruebas/red/red_minijuego.gd")  # [online]

## De aquí sale la señal llegaron_a_la_meta.
@export var puntos: Node
## Apagada = no aparece (las pruebas automáticas la apagan para que el juego no se congele).
@export var activa: bool = true

@export_group("Cámara")
## Segundos de gol antes de que empiece la escena (se alcanza a ver el gol).
@export var espera_antes: float = 0.8
## Distancia (m) entre la cámara y el arquero al empezar, y cuánto se acerca durante la escena.
@export var distancia: float = 3.5
@export var acercamiento: float = 1.2
## Altura de la cámara y del punto que mira (m sobre los pies del arquero).
@export var altura_camara: float = 1.6
@export var altura_mirada: float = 1.0
## Segundos que dura el acercamiento.
@export var duracion: float = 3.0

@export_group("Franjas y texto")
## Alto de cada franja negra (fracción de la pantalla).
@export_range(0.0, 0.3) var alto_franjas: float = 0.12

@export_group("Sonido")
## La hinchada gritando mientras se anuncian las patadas (bus "Efectos"; vacío = sin sonido).
@export var hinchada: AudioStream = preload("res://audio/efectos/hinchada_final.wav")
## Volumen (dB) de la hinchada.
@export var volumen_hinchada: float = 0.0

var _camara: Camera3D
var _puesto_perdedor: int = -1  # puesto del que quedó al arco (lo anota partida_prueba.gd en cada jugador)
var _al_paredon: Button  # [2026-12-14] botón "Al paredón" (copia de APatadas, hecha aquí: otro castigo a elegir)


func _ready() -> void:
	%Fondo.visible = false
	%APatadas.pressed.connect(func(): GameManager.ir_a_patadas(_puesto_perdedor))
	_al_paredon = %APatadas.duplicate() as Button
	_al_paredon.unique_name_in_owner = false
	_al_paredon.name = "AlParedon"
	_al_paredon.text = "Pelotazo en la raja"  # [mixto-kurt] antes "Al paredón"
	%APatadas.add_sibling(_al_paredon)
	_al_paredon.pressed.connect(func(): GameManager.ir_al_paredon(_puesto_perdedor))
	%Revancha.pressed.connect(GameManager.reiniciar_partida)
	%VolverMenu.pressed.connect(GameManager.ir_al_menu)
	if puntos != null:
		puntos.llegaron_a_la_meta.connect(_al_terminar)


func _al_terminar() -> void:
	if not activa:
		return
	await get_tree().create_timer(espera_antes).timeout
	var arquero := get_tree().get_first_node_in_group("arquero") as Node3D
	if arquero == null:
		return
	_puesto_perdedor = arquero.get_meta("puesto", -1)
	GameManager.perdedor = _puesto_perdedor  # en la revancha juega con la etiqueta de perdedor
	%APatadas.visible = _puesto_perdedor >= 0
	_al_paredon.visible = _puesto_perdedor >= 0
	if GameManager.red.en_partida:  # [online] decide el anfitrión
		if GameManager.red.es_anfitrion():
			RED_MINIJUEGO.boton_sala(%VolverMenu)
			%Botones.add_theme_constant_override("separation", 6)  # son 5 botones: más chicos para que quepan
			for boton in %Botones.get_children():
				boton.add_theme_font_size_override("font_size", 19)
		else:
			%APatadas.visible = false
			_al_paredon.visible = false
			%Revancha.visible = false
			%VolverMenu.text = "Salir de la sala"
	var patadas: int = get_tree().get_nodes_in_group("jugadores").size() - 1
	var nombre: String = str(arquero.get("nombre_jugador")).get_slice(" (", 0)
	%Texto.text = "%s\nTE GANASTE %d %s EN LA RAJA" % [nombre, patadas, "PATADA" if patadas == 1 else "PATADAS"]
	if GameManager.red.en_partida and not GameManager.red.es_anfitrion():
		%Texto.text += "\n(el anfitrión elige el castigo)"
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_poner_camara(arquero)
	_animar()


## Cámara frente al arquero, mirando hacia él desde el lado de la cancha.
func _poner_camara(arquero: Node3D) -> void:
	var pies := arquero.global_position - Vector3(0, arquero.get("media_altura"), 0)
	var hacia_cancha := Vector3(-pies.x, 0, 3.0 - pies.z).normalized()
	_camara = Camera3D.new()
	_camara.fov = 50.0
	add_child(_camara)
	_camara.global_position = pies + hacia_cancha * distancia + Vector3.UP * altura_camara
	_camara.look_at(pies + Vector3.UP * altura_mirada)
	_camara.current = true
	var destino := _camara.global_position - hacia_cancha * acercamiento
	create_tween().tween_property(_camara, "global_position", destino, duracion).set_trans(Tween.TRANS_SINE)


func _animar() -> void:
	_sonar_hinchada()
	get_tree().call_group("flecha_pelota", "hide")
	%Fondo.visible = true
	%Texto.modulate.a = 0.0
	%Botones.modulate.a = 0.0
	%Botones.visible = true
	var alto := get_viewport().get_visible_rect().size.y * alto_franjas
	var tween := create_tween()
	tween.tween_property(%FranjaArriba, "custom_minimum_size:y", alto, 0.6)
	tween.parallel().tween_property(%FranjaAbajo, "custom_minimum_size:y", alto, 0.6)
	tween.tween_property(%Texto, "modulate:a", 1.0, 0.8)
	tween.tween_interval(duracion - 1.4)
	tween.tween_property(%Botones, "modulate:a", 1.0, 0.4)
	var primero: Button = %APatadas if %APatadas.visible else (%Revancha if %Revancha.visible else %VolverMenu)
	tween.tween_callback(primero.grab_focus)


## La hinchada suena una vez, mientras aparece el anuncio (el juego está en pausa: esta pantalla sigue andando).
func _sonar_hinchada() -> void:
	if hinchada == null:
		return
	var reproductor := AudioStreamPlayer.new()
	reproductor.stream = hinchada
	reproductor.volume_db = volumen_hinchada
	reproductor.bus = &"Efectos"
	add_child(reproductor)
	reproductor.finished.connect(reproductor.queue_free)
	reproductor.play()

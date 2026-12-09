# menu_inicio.gd — PANTALLA INICIAL: fondo fijo (chilena con la pelota con fulgor) y los botones a la izquierda.
# Partida rápida → elegir_jugadores · Partida custom → elegir_jugadores y después colores y minijuego de dominadas · Opciones,
# Cómo jugar y Créditos se abren ENCIMA de esta pantalla (cada uno avisa con su señal "cerrado") · Salir cierra el juego.
# Se maneja con mouse, teclado (flechas + Enter) o mando (cruz o stick + A; B = volver).
# Depende de: GameManager (autoload) solo para el arranque del juego.
extends Control

const ELEGIR_JUGADORES := "res://ui/elegir_jugadores/elegir_jugadores.tscn"
const OPCIONES := preload("res://ui/opciones/opciones.tscn")
const COMO_JUGAR := preload("res://ui/como_jugar/como_jugar.tscn")
const CREDITOS := preload("res://ui/creditos/creditos.tscn")

@onready var _partida_rapida: Button = %PartidaRapida


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameManager.limpiar_partida()
	_partida_rapida.pressed.connect(func(): get_tree().change_scene_to_file(ELEGIR_JUGADORES))
	%PartidaCustom.pressed.connect(GameManager.empezar_custom)
	%Opciones.pressed.connect(_abrir.bind(OPCIONES, %Opciones))
	%ComoJugar.pressed.connect(_abrir.bind(COMO_JUGAR, %ComoJugar))
	%Creditos.pressed.connect(_abrir.bind(CREDITOS, %Creditos))
	%Salir.pressed.connect(func(): get_tree().quit())
	_partida_rapida.grab_focus()


## Abre una pantalla encima; al cerrarla, el foco vuelve al botón que la abrió.
func _abrir(escena: PackedScene, boton: Button) -> void:
	var pantalla := escena.instantiate()
	add_child(pantalla)
	pantalla.cerrado.connect(func():
		pantalla.queue_free()
		boton.grab_focus())

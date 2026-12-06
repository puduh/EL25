# feedback_dominadas.gd — Texto arriba a la izquierda (debajo del panel de datos) con:
#   1) dominadas seguidas y récord (cambia de color a los 5, 10 y 20);
#   2) el último golpe: zona, calidad, carga y control ("DOMINAR RODILLA · toque 80% · control 65%").
# La serie termina cuando la pelota toca el piso, se reinicia o se da un pase / remate.
# SONIDO: cada dominada (también levantarla del piso) suena.
#   El sonido NO es ayuda visual: sigue sonando con F1 apagado.
extends Node3D

## El jugador al que se le cuentan las dominadas (normalmente el nodo padre).
@export var jugador: CharacterBody3D
## Posición del texto en pantalla (píxeles desde arriba a la izquierda). Queda debajo del panel de datos.
@export var posicion: Vector2 = Vector2(12, 205)
## Tamaño de la letra (el panel de datos usa 18).
@export var tamano_letra: int = 18
## Muestra la línea del último golpe.
@export var mostrar_control: bool = true

@export_group("Colores")
@export var color_normal: Color = Color.WHITE
## Desde 5, 10 y 20 dominadas.
@export var color_5: Color = Color(1.0, 0.85, 0.1)
@export var color_10: Color = Color(1.0, 0.5, 0.1)
@export var color_20: Color = Color(1.0, 0.2, 0.6)

@export_group("Sonido")
## Sonido de cada dominada (vacío = sin sonido).
@export var sonido_dominada: AudioStream = preload("res://escenas/pruebas/feedback/dominada.wav")
## Volumen (dB). 0 = como viene el archivo; −6 = la mitad.
@export var volumen: float = -4.0

var _cuenta: int = 0
var _sonido: AudioStreamPlayer
var _ultima_serie: int = 0
var _record: int = 0
var _texto_dominadas: Label
var _texto_golpe: Label


func _ready() -> void:
	_crear_textos()
	_actualizar_dominadas()
	_sonido = AudioStreamPlayer.new()
	_sonido.stream = sonido_dominada
	_sonido.volume_db = volumen
	_sonido.max_polyphony = 3  # dos dominadas muy seguidas no se cortan
	add_child(_sonido)
	if jugador != null:
		jugador.golpeo.connect(_al_golpear)
	# La pelota entra a su grupo en su propio _ready, que puede correr después de este.
	_conectar_pelota.call_deferred()


func _conectar_pelota() -> void:
	var pelota := get_tree().get_first_node_in_group("pelota")
	if pelota != null:
		pelota.toco_piso.connect(_terminar_serie)
		pelota.reiniciada.connect(_terminar_serie)


func _al_golpear(golpe: String) -> void:
	if golpe == "dominar":
		_cuenta += 1
		_record = max(_record, _cuenta)
		_actualizar_dominadas()
		if _sonido.stream != null:
			_sonido.play()
	else:
		_terminar_serie()
	_mostrar_golpe(golpe)


func _terminar_serie() -> void:
	if _cuenta == 0:
		return
	_ultima_serie = _cuenta
	_cuenta = 0
	_actualizar_dominadas()


func _actualizar_dominadas() -> void:
	var quien: String = jugador.nombre_jugador if jugador != null else ""
	_texto_dominadas.text = "%s · Dominadas: %d · última serie: %d · récord: %d" % [quien, _cuenta, _ultima_serie, _record]
	_texto_dominadas.add_theme_color_override("font_color", _color_para(_cuenta))


func _color_para(cuenta: int) -> Color:
	if cuenta >= 20:
		return color_20
	if cuenta >= 10:
		return color_10
	if cuenta >= 5:
		return color_5
	return color_normal


## Zona y calidad del último golpe (más la carga, o el control si es Dominar). Verde = bien, rojo = mal.
func _mostrar_golpe(golpe: String) -> void:
	var nodo := jugador.get_node_or_null("Golpes/" + golpe.capitalize())
	if nodo == null or not mostrar_control:
		_texto_golpe.text = ""
		return
	var calidad: float = nodo.calidad_ultimo_toque
	var nombre: String = nodo.variante if nodo.variante != "" else golpe  # "globo" se muestra como GLOBO
	var texto := "%s %s · toque %d%%" % [nombre.to_upper(), nodo.ultima_zona.to_upper(), roundi(calidad * 100.0)]
	if golpe == "dominar":
		calidad = nodo.control
		texto += " · control %d%%" % roundi(calidad * 100.0)
	if nodo.carga > 0.0:
		texto += " · carga %d%%" % roundi(nodo.carga * 100.0)
	_texto_golpe.text = texto
	_texto_golpe.add_theme_color_override("font_color", Color(1.0, 0.25, 0.2).lerp(Color(0.3, 1.0, 0.4), calidad))


func _crear_textos() -> void:
	var capa := CanvasLayer.new()
	# AYUDA VISUAL (debug): este texto se prende y apaga con "Mostrar Ayudas" (raíz de la escena) o F1.
	capa.add_to_group("ayudas_visuales")
	add_child(capa)
	_texto_dominadas = _crear_label(capa, posicion)
	_texto_golpe = _crear_label(capa, posicion + Vector2(0, tamano_letra * 1.5))


func _crear_label(capa: CanvasLayer, en: Vector2) -> Label:
	var label := Label.new()
	label.position = en
	label.add_theme_font_size_override("font_size", tamano_letra)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	capa.add_child(label)
	return label

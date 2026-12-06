# feedback_dominadas.gd — Contador de dominadas sobre la cabeza: suma 1 por toque de Dominar, cambia de color
# a los 5, 10 y 20 y muestra total y récord cuando la serie termina (piso, pase o remate).
# Debajo: zona y calidad del último toque ("RODILLA · toque 80% · control 65%").
extends Node3D

## El jugador al que se le cuentan las dominadas (normalmente el nodo padre).
@export var jugador: CharacterBody3D
## Altura del número sobre el centro del jugador (m). El centro está a 0,85 m de los pies.
@export var altura_texto: float = 1.25
## Tamaño de la letra del contador.
@export var tamano_letra: int = 96
## Cuánto se agranda el número en cada toque (1 = nada, 1,6 = 60 % más grande).
@export var tamano_salto: float = 1.6
## Segundos que se ve el total después de que la pelota cae.
@export var duracion_total: float = 1.5
## Muestra debajo la zona y la calidad del último toque (y el control, al dominar).
@export var mostrar_control: bool = true

@export_group("Colores")
## Color normal del contador.
@export var color_normal: Color = Color.WHITE
## Color desde 5 dominadas.
@export var color_5: Color = Color(1.0, 0.85, 0.1)
## Color desde 10 dominadas.
@export var color_10: Color = Color(1.0, 0.5, 0.1)
## Color desde 20 dominadas.
@export var color_20: Color = Color(1.0, 0.2, 0.6)

var _cuenta: int = 0
var _record: int = 0
var _texto: Label3D
var _texto_control: Label3D
var _animacion: Tween


func _ready() -> void:
	_crear_texto()
	if jugador != null:
		jugador.golpeo.connect(_al_golpear)
	# La pelota se agrega a su grupo en su propio _ready, que puede correr después de este:
	# por eso se busca un momento más tarde.
	_conectar_pelota.call_deferred()


func _conectar_pelota() -> void:
	var pelota := get_tree().get_first_node_in_group("pelota")
	if pelota != null:
		pelota.toco_piso.connect(_terminar_serie)
		pelota.reiniciada.connect(_terminar_serie)


func _al_golpear(golpe: String) -> void:
	if golpe != "dominar":
		_terminar_serie()
		_mostrar_calidad(golpe)
		return
	_cuenta += 1
	_record = max(_record, _cuenta)
	_texto.text = str(_cuenta)
	_texto.modulate = _color_para(_cuenta)
	_mostrar_calidad(golpe)
	_saltar_numero()


func _terminar_serie() -> void:
	if _cuenta == 0:
		return
	var nuevo_record := _cuenta == _record and _cuenta > 1
	_texto.text = "%d dominadas%s\nrécord %d" % [_cuenta, " ¡RÉCORD!" if nuevo_record else "", _record]
	_cuenta = 0
	_texto_control.text = ""
	if _animacion != null:
		_animacion.kill()
	_animacion = create_tween()
	_animacion.tween_property(_texto, "scale", Vector3.ONE, 0.1)
	_animacion.tween_interval(duracion_total)
	_animacion.tween_property(_texto, "modulate:a", 0.0, 0.4)


func _saltar_numero() -> void:
	if _animacion != null:
		_animacion.kill()
	_texto.scale = Vector3.ONE * tamano_salto
	_animacion = create_tween()
	_animacion.tween_property(_texto, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _color_para(cuenta: int) -> Color:
	if cuenta >= 20:
		return color_20
	if cuenta >= 10:
		return color_10
	if cuenta >= 5:
		return color_5
	return color_normal


## Crea el número 3D sobre la cabeza: siempre mira a la cámara y se ve a través de las cosas.
func _crear_texto() -> void:
	_texto = Label3D.new()
	_texto.name = "Contador"
	_texto.position = Vector3(0.0, altura_texto, 0.0)
	_texto.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_texto.no_depth_test = true
	_texto.font_size = tamano_letra
	_texto.outline_size = 24
	_texto.pixel_size = 0.004
	_texto.text = ""
	add_child(_texto)
	# Línea chica debajo del número: calidad del último toque y control actual.
	_texto_control = Label3D.new()
	_texto_control.name = "Control"
	_texto_control.position = Vector3(0.0, altura_texto - 0.22, 0.0)
	_texto_control.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_texto_control.no_depth_test = true
	_texto_control.font_size = tamano_letra / 3
	_texto_control.outline_size = 10
	_texto_control.pixel_size = 0.004
	_texto_control.text = ""
	add_child(_texto_control)


## Línea chica: zona y calidad del último toque (y el control, si es Dominar). Verde = bien, rojo = mal.
func _mostrar_calidad(golpe: String) -> void:
	var nodo := jugador.get_node_or_null("Golpes/" + golpe.capitalize())
	if nodo == null or not mostrar_control:
		_texto_control.text = ""
		return
	var calidad: float = nodo.calidad_ultimo_toque
	_texto_control.text = "%s %s · toque %d%%" % [golpe.to_upper(), nodo.ultima_zona.to_upper(), roundi(calidad * 100.0)]
	if golpe == "dominar":
		calidad = nodo.control
		_texto_control.text += " · control %d%%" % roundi(calidad * 100.0)
	_texto_control.modulate = Color(1.0, 0.25, 0.2).lerp(Color(0.3, 1.0, 0.4), calidad)

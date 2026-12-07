# feedback_dominadas.gd — Cuenta las dominadas de un jugador y arma sus 2 líneas de debug:
#   1) dominadas seguidas y récord (cambia de color a los 5, 10 y 20);
#   2) el último golpe: zona, calidad, carga y control ("DOMINAR RODILLA · toque 80% · control 65%").
# Las líneas las muestra el panel de debug (PanelDebug, panel_partida.gd), todas juntas, con texto_debug().
# La serie termina cuando la pelota toca el piso, se reinicia o se da un pase / remate.
# SONIDO: cada dominada (también levantarla del piso) suena.
#   El sonido NO es ayuda visual: sigue sonando con las ayudas apagadas (Retroceso).
extends Node3D

## El jugador al que se le cuentan las dominadas (normalmente el nodo padre).
@export var jugador: CharacterBody3D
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
var _texto_golpe: String = ""
var _color_golpe: Color = Color.WHITE


func _ready() -> void:
	add_to_group("feedback_jugador")  # el panel de debug junta las líneas de todos los de este grupo
	_sonido = AudioStreamPlayer.new()
	_sonido.stream = sonido_dominada
	_sonido.volume_db = volumen
	_sonido.max_polyphony = 3  # dos dominadas muy seguidas no se cortan
	_sonido.bus = &"Efectos"  # volumen de efectos del menú de opciones
	add_child(_sonido)
	if jugador != null:
		jugador.golpeo.connect(_al_golpear)
	# La pelota entra a su grupo en su propio _ready, que puede correr después de este.
	_conectar_pelota.call_deferred()


func _conectar_pelota() -> void:
	var pelota: RigidBody3D = jugador.pelota()
	if pelota != null:
		pelota.toco_piso.connect(_terminar_serie)
		pelota.reiniciada.connect(_terminar_serie)


## Las 2 líneas de debug de este jugador, con colores (BBCode, para un RichTextLabel).
func texto_debug() -> String:
	var quien: String = jugador.nombre_jugador if jugador != null else ""
	var texto := "[color=#%s]%s · Dominadas: %d · última serie: %d · récord: %d[/color]" % [
		_color_para(_cuenta).to_html(false), quien, _cuenta, _ultima_serie, _record]
	if jugador != null and jugador.esta_lesionado():
		texto += " [color=#ff5050]· LESIONADO %d s[/color]" % jugador.segundos_lesion()
	if _texto_golpe != "":
		texto += "\n[color=#%s]      %s[/color]" % [_color_golpe.to_html(false), _texto_golpe]
	return texto


func _al_golpear(golpe: String, calidad: float) -> void:
	if golpe == "dominar":
		_cuenta += 1
		_record = max(_record, _cuenta)
		if _sonido.stream != null:
			_sonido.play()
	else:
		_terminar_serie()
	_mostrar_golpe(golpe, calidad)


func _terminar_serie() -> void:
	if _cuenta == 0:
		return
	_ultima_serie = _cuenta
	_cuenta = 0


func _color_para(cuenta: int) -> Color:
	if cuenta >= 20:
		return color_20
	if cuenta >= 10:
		return color_10
	if cuenta >= 5:
		return color_5
	return color_normal


## Zona y calidad del último golpe (más la carga, o el control si es Dominar). Verde = bien, rojo = mal.
func _mostrar_golpe(golpe: String, calidad: float) -> void:
	var nodo := jugador.get_node_or_null("Golpes/" + golpe.capitalize())
	if nodo == null or not mostrar_control:
		_texto_golpe = ""
		return
	var nombre: String = nodo.variante if nodo.variante != "" else golpe  # "globo" se muestra como GLOBO
	var texto := "%s %s · toque %d%%" % [nombre.to_upper(), nodo.ultima_zona.to_upper(), roundi(calidad * 100.0)]
	if golpe == "dominar":
		calidad = nodo.control
		texto += " · control %d%%" % roundi(calidad * 100.0)
	if nodo.carga > 0.0:
		texto += " · carga %d%%" % roundi(nodo.carga * 100.0)
	_texto_golpe = texto
	_color_golpe = Color(1.0, 0.25, 0.2).lerp(Color(0.3, 1.0, 0.4), calidad)

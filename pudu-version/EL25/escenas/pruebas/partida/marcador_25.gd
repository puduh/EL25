# marcador_25.gd — Puntaje del 25, arriba al centro (como el tiempo en un juego de peleas).
# Puntos por gol según el último toque: cabeza 10, volea 5, taco 5, normal 1 (chilena 15, cuando exista).
# Del 20 al 25 solo cuentan los goles especiales y valen 1. El color cambia mientras más cerca de 25.
# Lo crea partida_prueba.gd. Escucha a la pelota (quién la tocó y con qué) y al arco (gol).
extends CanvasLayer

## Avisa cuando se llega a la meta (25).
signal llegaron_a_la_meta

@export_group("Puntos por gol")
@export var puntos_chilena: int = 15
@export var puntos_cabeza: int = 10
@export var puntos_volea: int = 5
@export var puntos_taco: int = 5
@export var puntos_normal: int = 1

@export_group("Reglas")
## Puntaje final del juego.
@export var meta: int = 25
## Desde aquí solo cuentan los goles especiales y valen "puntos_tramo_final". Antes, un gol no pasa de aquí.
@export var inicio_tramo_final: int = 20
@export var puntos_tramo_final: int = 1
## Segundos que se ve "¡25!" antes de volver a 0.
@export var espera_reinicio: float = 4.0

@export_group("Aspecto")
@export var tamano_letra: int = 64
## Segundos que se ve el aviso "GOL DE CABEZA +10".
@export var duracion_aviso: float = 2.0
## Color lejos de la meta, a la mitad y cerca de ella.
@export var color_lejos: Color = Color.WHITE
@export var color_medio: Color = Color(1.0, 0.85, 0.1)
@export var color_cerca: Color = Color(1.0, 0.15, 0.1)

var puntos: int = 0

var _ultimo_golpe: String = ""
var _numero: Label
var _aviso: Label


func _ready() -> void:
	_numero = _crear_label(tamano_letra, 8)
	_aviso = _crear_label(tamano_letra / 3, 8 + tamano_letra * 1.5)
	_mostrar()
	_conectar.call_deferred()


func _conectar() -> void:
	var pelota := get_tree().get_first_node_in_group("pelota")
	if pelota != null:
		pelota.golpeada.connect(func(por, golpe): _ultimo_golpe = golpe if por != null else _ultimo_golpe)
		pelota.reiniciada.connect(func(): _ultimo_golpe = "")
	var arco := get_tree().get_first_node_in_group("arco")
	if arco != null:
		arco.gol.connect(_al_gol)


## Tipo de gol según el último golpe ("remate volea", "pase frente", "taco"...): la última palabra es la zona.
func tipo_de_gol(golpe: String) -> String:
	var zona := golpe.get_slice(" ", golpe.get_slice_count(" ") - 1)
	match zona:
		"chilena":
			return "chilena"
		"frente", "cabeza":
			return "cabeza"
		"volea", "rodilla":
			return "volea"
		"taco":
			return "taco"
	return "normal"


func _al_gol(_pelota: Node) -> void:
	if _ultimo_golpe == "" or puntos >= meta:
		return  # nadie la tocó (por ejemplo, cayó sola al reiniciar) o ya se terminó
	var tipo := tipo_de_gol(_ultimo_golpe)
	var suma := 0
	if puntos >= inicio_tramo_final:
		suma = puntos_tramo_final if tipo != "normal" else 0
	else:
		suma = mini(puntos + _puntos_de(tipo), inicio_tramo_final) - puntos
	puntos += suma
	_anunciar("GOL %s  +%d" % [_nombre_tipo(tipo), suma] if suma > 0 else "GOL NORMAL: del %d al %d no cuenta" % [inicio_tramo_final, meta])
	_mostrar()
	if puntos >= meta:
		llegaron_a_la_meta.emit()
		_anunciar("¡%d! FIN DEL JUEGO" % meta)
		await get_tree().create_timer(espera_reinicio).timeout
		puntos = 0
		_mostrar()


func _puntos_de(tipo: String) -> int:
	match tipo:
		"chilena":
			return puntos_chilena
		"cabeza":
			return puntos_cabeza
		"volea":
			return puntos_volea
		"taco":
			return puntos_taco
	return puntos_normal


func _nombre_tipo(tipo: String) -> String:
	return "NORMAL" if tipo == "normal" else "DE " + tipo.to_upper()


func _mostrar() -> void:
	_numero.text = str(puntos)
	var t := clampf(float(puntos) / meta, 0.0, 1.0)
	var color := color_lejos.lerp(color_medio, t * 2.0) if t < 0.5 else color_medio.lerp(color_cerca, (t - 0.5) * 2.0)
	_numero.add_theme_color_override("font_color", color)


func _anunciar(texto: String) -> void:
	_aviso.text = texto
	await get_tree().create_timer(duracion_aviso).timeout
	if _aviso.text == texto:
		_aviso.text = ""


## Texto centrado arriba de la pantalla, a "arriba" píxeles del borde.
func _crear_label(tamano: int, arriba: float) -> Label:
	var label := Label.new()
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position.y = arriba
	label.add_theme_font_size_override("font_size", tamano)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", maxi(6, tamano / 6))
	var fondo := StyleBoxFlat.new()  # caja oscura detrás, para que se lea encima de todo
	fondo.bg_color = Color(0, 0, 0, 0.55)
	fondo.set_corner_radius_all(8)
	fondo.set_content_margin_all(maxf(4.0, tamano * 0.15))
	label.add_theme_stylebox_override("normal", fondo)
	add_child(label)
	return label

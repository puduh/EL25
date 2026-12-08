# indicador_cargas.gd — Lo que se VE y se OYE de las cargas de la chilena (es parte del juego, no ayuda visual):
#   · una luz por carga sobre la cabeza del jugador (tantas como Cargas.maximo, hoy 3): se prenden una por dominada seguida;
#   · con todas (chilena lista): las luces se ponen doradas y laten, aparece un aro dorado en los pies y suena un "ding".
# Escucha la señal cargas_cambiaron del nodo Cargas (jugador/cargas.gd). Va en jugador.tscn como hijo del jugador.
# El sonido se arma solo (dos notas) si no se le pone uno en "sonido_lista".
extends Node3D

## El nodo Cargas del jugador.
@export var cargas: Node

@export_group("Luces sobre la cabeza")
## Altura de las luces sobre el centro del jugador (m). La cabeza llega a ~0,85.
@export var altura: float = 1.15
## Distancia entre luces (m) y tamaño de cada una (m de diámetro).
@export var separacion: float = 0.14
@export var tamano: float = 0.08
## Color de una carga prendida, de las apagadas y de todas cuando la chilena está lista.
@export var color_carga: Color = Color(0.3, 0.85, 1.0)
@export var color_apagada: Color = Color(1.0, 1.0, 1.0, 0.25)
@export var color_lista: Color = Color(1.0, 0.8, 0.1)

@export_group("Chilena lista")
## Veces por segundo que laten las luces y el aro.
@export var latidos: float = 3.0
## Radio del aro dorado en los pies (m).
@export var radio_aro: float = 0.45
## Sonido al juntar todas las cargas (vacío = un "ding" de dos notas armado aquí).
@export var sonido_lista: AudioStream
## Volumen (dB).
@export var volumen: float = -6.0

var _luces: Array[MeshInstance3D] = []
var _materiales: Array[StandardMaterial3D] = []
var _aro: MeshInstance3D
var _material_aro: StandardMaterial3D
var _sonido: AudioStreamPlayer
var _lista: bool = false


func _ready() -> void:
	var cuantas_luces: int = cargas.maximo if cargas != null else 3
	for i in cuantas_luces:
		var material := _material(color_apagada)
		var esfera := SphereMesh.new()
		esfera.radius = tamano * 0.5
		esfera.height = tamano
		var luz := MeshInstance3D.new()
		luz.mesh = esfera
		luz.material_override = material
		luz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		luz.position = Vector3((i - (cuantas_luces - 1) * 0.5) * separacion, altura, 0.0)
		add_child(luz)
		_luces.append(luz)
		_materiales.append(material)
	var toro := TorusMesh.new()
	toro.inner_radius = radio_aro - 0.04
	toro.outer_radius = radio_aro
	_material_aro = _material(color_lista)
	_aro = MeshInstance3D.new()
	_aro.mesh = toro
	_aro.material_override = _material_aro
	_aro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aro.position = Vector3(0.0, -0.8, 0.0)  # en los pies (el centro del jugador está a 0,85)
	add_child(_aro)
	_sonido = AudioStreamPlayer.new()
	_sonido.stream = sonido_lista if sonido_lista != null else _ding()
	_sonido.volume_db = volumen
	_sonido.bus = &"Efectos"  # volumen de efectos del menú de opciones
	add_child(_sonido)
	if cargas != null:
		cargas.cargas_cambiaron.connect(_al_cambiar)
	_al_cambiar(0, false)


func _process(_delta: float) -> void:
	if not _lista:
		return
	# Late: el brillo sube y baja.
	var latido := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 1000.0 * TAU * latidos)
	for material in _materiales:
		material.albedo_color = Color(color_lista, latido)
	_material_aro.albedo_color = Color(color_lista, latido * 0.8)


func _al_cambiar(cuantas: int, lista: bool) -> void:
	if lista and not _lista:
		_sonido.play()
	_lista = lista
	for i in _luces.size():
		_luces[i].visible = cuantas > 0  # sin cargas no se ve nada
		_materiales[i].albedo_color = color_lista if lista else (color_carga if i < cuantas else color_apagada)
	_aro.visible = lista


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true  # se ve aunque algo lo tape
	material.albedo_color = color
	return material


## "Ding" de dos notas que suben (la → mi), armado con números: no necesita archivo de sonido.
func _ding() -> AudioStreamWAV:
	var frecuencia_muestreo := 22050
	var datos := PackedByteArray()
	for nota in [880.0, 1318.5]:
		var muestras := int(frecuencia_muestreo * 0.16)
		for n in muestras:
			var t := float(n) / frecuencia_muestreo
			var valor := sin(TAU * nota * t) * exp(-t * 14.0) * 0.6
			var entero := int(clampf(valor, -1.0, 1.0) * 32767.0)
			datos.append(entero & 0xFF)
			datos.append((entero >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = frecuencia_muestreo
	wav.data = datos
	return wav

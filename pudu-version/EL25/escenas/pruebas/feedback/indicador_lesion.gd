# indicador_lesion.gd — Lo que se VE cuando el jugador está LESIONADO (tras una chilena fallida, golpe_chilena.gd):
#   · una cruz roja sobre la cabeza que late, con los segundos que le quedan;
#   · [2026-12-23] una MANCHA ROJA en el piso, bajo sus pies, que late y se va achicando mientras se recupera (cuando
#     desaparece, ya está sano), y para el que lo maneja en este PC, el borde de ABAJO de la pantalla se pone rojo;
#   · COJERA: al caminar, el modelo se ladea y baja en cada paso del pie malo.
# Es parte del juego (no ayuda visual). Va en jugador.tscn como hijo del jugador. Pregunta al jugador
# esta_lesionado() y segundos_lesion() (jugador.gd); mueve solo el nodo Modelo (lo visual), nunca el choque.
# No emite señales.
extends Node3D

## El jugador (normalmente el nodo padre).
@export var jugador: CharacterBody3D
## El modelo que cojea (Cuerpo/Modelo). Vacío = sin cojera, solo la cruz.
@export var modelo: Node3D

@export_group("Cruz sobre la cabeza")
## Altura de la cruz sobre el centro del jugador (m). Las luces de las cargas van a 1,15.
@export var altura: float = 1.72
## Tamaño de la cruz (m).
@export var tamano: float = 0.22
@export var color: Color = Color(1.0, 0.15, 0.15)

@export_group("Color abajo")
## Radio de la mancha del piso recién lesionado (m) y su color. 0 = sin mancha.
@export var radio_mancha: float = 0.62
@export var color_mancha: Color = Color(0.85, 0.0, 0.05, 0.75)
## Latidos por segundo.
@export var latido: float = 1.5
## Alto del borde rojo de abajo de la pantalla (parte de la pantalla: 0,28 = 28 %) y qué tan fuerte es. 0 = sin borde.
@export_range(0.0, 1.0) var alto_borde: float = 0.28
@export_range(0.0, 1.0) var fuerza_borde: float = 0.55

@export_group("Cojera")
## Pasos por segundo al caminar lesionado.
@export var pasos: float = 2.2
## Cuánto se ladea hacia el pie malo (grados) y cuánto baja en ese paso (m).
@export var ladeo: float = 9.0
@export var bajada: float = 0.07

var _cruz: Node3D
var _material: StandardMaterial3D
var _texto: Label3D
var _mancha: MeshInstance3D
var _borde: TextureRect
var _segundos_al_empezar: float = 0.0
var _fase: float = 0.0
var _altura_modelo: float = 0.0


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED  # siempre de frente a la cámara
	_material.no_depth_test = true
	_material.albedo_color = color
	_cruz = Node3D.new()
	_cruz.position = Vector3(0.0, altura, 0.0)
	add_child(_cruz)
	for medida in [Vector3(tamano, tamano * 0.3, 0.01), Vector3(tamano * 0.3, tamano, 0.01)]:
		var caja := BoxMesh.new()
		caja.size = medida
		var barra := MeshInstance3D.new()
		barra.mesh = caja
		barra.material_override = _material
		barra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cruz.add_child(barra)
	_texto = Label3D.new()
	_texto.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_texto.no_depth_test = true
	_texto.modulate = color
	_texto.font_size = 40
	_texto.pixel_size = 0.004
	_texto.position = Vector3(0.0, altura + tamano * 0.8, 0.0)
	add_child(_texto)
	_crear_color_abajo()
	if modelo != null:
		_altura_modelo = modelo.position.y
	_mostrar(false)


## La mancha del piso y el borde rojo de la pantalla.
func _crear_color_abajo() -> void:
	var disco := CylinderMesh.new()
	disco.top_radius = 1.0
	disco.bottom_radius = 1.0
	disco.height = 0.01
	disco.rings = 0
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mancha = MeshInstance3D.new()
	_mancha.mesh = disco
	_mancha.material_override = material
	_mancha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mancha.top_level = true  # queda plana en el piso aunque el jugador salte
	add_child(_mancha)
	var degradado := Gradient.new()
	degradado.colors = PackedColorArray([Color(color_mancha, 0.0), Color(color_mancha, 1.0)])
	var textura := GradientTexture2D.new()
	textura.gradient = degradado
	textura.fill_from = Vector2(0, 0)
	textura.fill_to = Vector2(0, 1)
	textura.width = 4
	textura.height = 64
	_borde = TextureRect.new()
	_borde.texture = textura
	_borde.stretch_mode = TextureRect.STRETCH_SCALE
	_borde.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_borde.set_anchors_preset(Control.PRESET_FULL_RECT)
	_borde.anchor_top = 1.0 - alto_borde
	var capa := CanvasLayer.new()
	capa.layer = 0  # detrás del marcador
	capa.add_child(_borde)
	add_child(capa)


## ¿Este jugador lo maneja una persona en ESTE PC? (la CPU y los jugadores de otros PC no pintan la pantalla)
func _es_de_este_pc() -> bool:
	var ia := jugador.get_node_or_null("IA")
	if ia != null and ia.activa:
		return false
	return not GameManager.red.en_partida or int(jugador.get_meta("puesto", -1)) == GameManager.red.puesto_local()


func _process(delta: float) -> void:
	var lesionado: bool = jugador != null and jugador.esta_lesionado()
	_mostrar(lesionado)
	if lesionado:
		_material.albedo_color = Color(color, 0.6 + 0.4 * sin(Time.get_ticks_msec() / 1000.0 * TAU * 1.5))
		_texto.text = "%d" % jugador.segundos_lesion()
		_pintar_abajo()
	else:
		_segundos_al_empezar = 0.0
	_cojear(lesionado, delta)


func _mostrar(si: bool) -> void:
	_cruz.visible = si
	_texto.visible = si
	_mancha.visible = si and radio_mancha > 0.0
	_borde.visible = si and alto_borde > 0.0 and _es_de_este_pc()


## La mancha late y se achica con los segundos que quedan; el borde de la pantalla se va apagando igual.
func _pintar_abajo() -> void:
	var queda: float = jugador.segundos_lesion()
	_segundos_al_empezar = maxf(_segundos_al_empezar, queda)
	var parte := queda / maxf(_segundos_al_empezar, 1.0)
	var pulso := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU * latido)
	var radio := radio_mancha * lerpf(0.45, 1.0, parte) * lerpf(0.94, 1.06, pulso)
	_mancha.scale = Vector3(radio, 1.0, radio)
	_mancha.global_position = jugador.global_position + Vector3.UP * (0.02 - jugador.media_altura)
	(_mancha.material_override as StandardMaterial3D).albedo_color = Color(color_mancha, color_mancha.a * lerpf(0.65, 1.0, pulso))
	_borde.modulate.a = fuerza_borde * lerpf(0.35, 1.0, parte) * lerpf(0.75, 1.0, pulso)


## Cojera: mientras camina, un paso normal y uno que se hunde y ladea. Quieto o sano, vuelve a su lugar.
func _cojear(lesionado: bool, delta: float) -> void:
	if modelo == null:
		return
	var caminando: bool = Vector2(jugador.velocity.x, jugador.velocity.z).length() > 0.3 and jugador.en_piso()
	if lesionado and caminando:
		_fase = fmod(_fase + delta * pasos, 2.0)  # 0–1 pie bueno, 1–2 pie malo
		var malo := sin((_fase - 1.0) * PI) if _fase >= 1.0 else 0.0  # solo se hunde en el paso del pie malo
		modelo.rotation.z = deg_to_rad(ladeo) * malo
		modelo.position.y = _altura_modelo - bajada * malo
	else:
		_fase = 0.0
		modelo.rotation.z = move_toward(modelo.rotation.z, 0.0, delta * 2.0)
		modelo.position.y = move_toward(modelo.position.y, _altura_modelo, delta * 0.5)

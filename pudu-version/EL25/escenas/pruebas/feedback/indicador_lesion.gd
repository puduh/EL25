# indicador_lesion.gd — Lo que se VE cuando el jugador está LESIONADO (tras una chilena fallida, golpe_chilena.gd):
#   · una cruz roja sobre la cabeza que late, con los segundos que le quedan;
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
@export var altura: float = 1.35
## Tamaño de la cruz (m).
@export var tamano: float = 0.22
@export var color: Color = Color(1.0, 0.15, 0.15)

@export_group("Cojera")
## Pasos por segundo al caminar lesionado.
@export var pasos: float = 2.2
## Cuánto se ladea hacia el pie malo (grados) y cuánto baja en ese paso (m).
@export var ladeo: float = 9.0
@export var bajada: float = 0.07

var _cruz: Node3D
var _material: StandardMaterial3D
var _texto: Label3D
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
	if modelo != null:
		_altura_modelo = modelo.position.y
	_mostrar(false)


func _process(delta: float) -> void:
	var lesionado: bool = jugador != null and jugador.esta_lesionado()
	_mostrar(lesionado)
	if lesionado:
		_material.albedo_color = Color(color, 0.6 + 0.4 * sin(Time.get_ticks_msec() / 1000.0 * TAU * 1.5))
		_texto.text = "%d" % jugador.segundos_lesion()
	_cojear(lesionado, delta)


func _mostrar(si: bool) -> void:
	_cruz.visible = si
	_texto.visible = si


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

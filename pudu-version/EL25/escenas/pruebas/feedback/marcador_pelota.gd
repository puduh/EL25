# marcador_pelota.gd — NUNCA PERDER LA PELOTA (equipo, 2026-12-16): una flechita amarilla flota sobre la pelota y se ve
# aunque la tape un jugador o un muro; si la pelota sale de la pantalla, la flecha se queda en el borde apuntando hacia ella.
# Los muros que la tapan ya se transparentan aparte (kurt/scripts/visual/muros_transparentes.gd).
# Lo crea partida_prueba.gd. Depende de: la pelota (grupo "pelota") y la cámara que se esté viendo. No emite señales.
extends CanvasLayer

@export var color: Color = Color(1.0, 0.82, 0.1)
## Qué tan visible es sobre la pelota (0 a 1). En el borde siempre se ve entera.
@export_range(0.0, 1.0) var visible_encima: float = 0.6
## Metros sobre la pelota, tamaño (px) y margen con el borde de la pantalla (px).
@export var altura: float = 0.32
@export var tamano: float = 9.0
@export var margen: float = 46.0

var _flecha: Polygon2D
var _borde: Line2D


func _ready() -> void:
	add_to_group("flecha_pelota")  # la pantalla final la esconde
	layer = 0  # bajo el marcador y los menús
	_flecha = Polygon2D.new()
	_flecha.polygon = PackedVector2Array([Vector2(0, 0), Vector2(-1, -1.5), Vector2(1, -1.5)])  # la punta es el (0, 0)
	add_child(_flecha)
	_borde = Line2D.new()
	_borde.points = _flecha.polygon
	_borde.closed = true
	_borde.width = 0.22
	_borde.default_color = Color(0, 0, 0, 0.7)
	_flecha.add_child(_borde)


func _process(_delta: float) -> void:
	var pelota := get_tree().get_first_node_in_group("pelota") as Node3D
	var camara := get_viewport().get_camera_3d()
	_flecha.visible = pelota != null and camara != null
	if not _flecha.visible:
		return
	var pantalla := get_viewport().get_visible_rect()
	var detras := camara.is_position_behind(pelota.global_position)
	var lugar := camara.unproject_position(pelota.global_position)
	if not detras and pantalla.has_point(lugar):
		_flecha.position = camara.unproject_position(pelota.global_position + Vector3.UP * altura)
		_flecha.rotation = 0.0
		_flecha.scale = Vector2.ONE * tamano
		_flecha.color = Color(color, visible_encima)
		return
	var centro := pantalla.get_center()
	var hacia := (lugar - centro) * (-1.0 if detras else 1.0)
	if hacia.length() < 1.0:
		hacia = Vector2.DOWN
	var mitad := pantalla.size * 0.5 - Vector2.ONE * margen
	_flecha.position = centro + hacia * minf(mitad.x / maxf(absf(hacia.x), 0.01), mitad.y / maxf(absf(hacia.y), 0.01))
	_flecha.rotation = hacia.angle() - PI * 0.5
	_flecha.scale = Vector2.ONE * tamano * 1.8
	_flecha.color = color

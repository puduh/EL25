# barras_patada.gd — Las dos BARRAS del minijuego de patadas (solo se dibujan; el minijuego les dice qué mostrar).
#   · TIMING (chica, fija en un punto del piso detrás del que patea, algo transparente): barra roja con la zona verde al medio y una flecha amarilla que va y viene.
#     Abajo, tres puntos: verde = acertó, rojo = falló.
#   · BOMBEO (al costado izquierdo del que patea, chica y transparente): barra vertical que sube con cada apretón y baja sola; la línea blanca es la fuerza
#     que hace falta para una patada buena.
# Depende de: nada. La usa minijuego_patadas.gd (nodo Hud/Pantalla/Barras).
extends Control

## Colores de las barras.
@export var color_borde: Color = Color(0.1, 0.9, 0.1)
@export var color_malo: Color = Color(1, 0, 0)
@export var color_bueno: Color = Color(0, 1, 0)
@export var color_flecha: Color = Color(0.95, 0.9, 0.1)
@export var color_bombeo: Color = Color(1, 0.55, 0.1)
## Tamaño de la barra de timing y de la de bombeo (píxeles).
@export var tamano_timing: Vector2 = Vector2(170, 14)
@export var tamano_bombeo: Vector2 = Vector2(22, 140)
## Opacidad de cada barra (0 = invisible, 1 = sólida).
@export_range(0.0, 1.0) var opacidad_timing: float = 0.7
@export_range(0.0, 1.0) var opacidad_bombeo: float = 0.55
## Corre la barra de timing hacia abajo (píxeles) desde su punto fijo (0 = centrada en el punto).
@export var separacion_abajo: float = 0.0
## Distancia (píxeles) entre el que patea y la barra de bombeo (a su izquierda).
@export var separacion_lado: float = 70.0

var ver_timing: bool = false
var ver_bombeo: bool = false
## 0 = borde izquierdo, 1 = borde derecho.
var flecha: float = 0.0
## Ancho de la zona verde (fracción de la barra).
var ancho_verde: float = 0.2
var aciertos: Array = []  # true / false por cada apretón
## Nivel de la barra de bombeo (0 a 1) y la fuerza que hace falta.
var bombeo: float = 0.0
var fuerza_necesaria: float = 0.6
## Dónde están los pies del que patea en la pantalla (lo pone el minijuego cada cuadro).
var pies: Vector2 = Vector2(576, 500)
## Punto fijo de la barra de timing, su centro (lo pone el minijuego al empezar cada turno; no se mueve).
var pies_timing: Vector2 = Vector2(576, 500)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if ver_timing:
		_dibujar_timing()
	if ver_bombeo:
		_dibujar_bombeo()


func _dibujar_timing() -> void:
	var o := opacidad_timing
	var k := tamano_timing.y / 40.0  # la flecha y los puntos se achican junto con la barra
	var esquina := pies_timing - tamano_timing / 2.0 + Vector2(0, separacion_abajo)
	# que no se salga de la pantalla (deja espacio para la flecha y los tres puntos)
	esquina.x = clampf(esquina.x, 12.0, size.x - tamano_timing.x - 130.0 * k)
	esquina.y = clampf(esquina.y, 12.0, size.y - tamano_timing.y - 40.0 * k)
	var caja := Rect2(esquina, tamano_timing)
	draw_rect(caja.grow(4), _a(Color.BLACK, o))
	draw_rect(caja.grow(2.5), _a(color_borde, o))
	draw_rect(caja.grow(1), _a(Color.BLACK, o))
	draw_rect(caja, _a(color_malo, o))
	var verde := Rect2(caja.position + Vector2(caja.size.x * (0.5 - ancho_verde / 2.0), 0), Vector2(caja.size.x * ancho_verde, caja.size.y))
	draw_rect(verde, _a(color_bueno, o))
	var x := caja.position.x + caja.size.x * flecha
	var punta := Vector2(x, caja.position.y + caja.size.y * 0.4)
	var base := caja.end.y + 30.0 * k
	draw_colored_polygon(PackedVector2Array([punta, Vector2(x - 17 * k, base), Vector2(x + 17 * k, base)]), _a(Color.BLACK, o))
	draw_colored_polygon(PackedVector2Array([punta + Vector2(0, 5 * k), Vector2(x - 13 * k, base - 3 * k), Vector2(x + 13 * k, base - 3 * k)]), _a(color_flecha, o))
	for i in 3:
		var centro := Vector2(caja.end.x + (40.0 + i * 34.0) * k, caja.get_center().y)
		draw_circle(centro, 12.0 * k, _a(Color.BLACK, o))
		draw_circle(centro, 9.0 * k, _a(Color(0.3, 0.3, 0.3) if i >= aciertos.size() else (color_bueno if aciertos[i] else color_malo), o))


func _dibujar_bombeo() -> void:
	var o := opacidad_bombeo
	var esquina := Vector2(pies.x - separacion_lado - tamano_bombeo.x, pies.y - tamano_bombeo.y)
	esquina.x = clampf(esquina.x, 12.0, size.x - tamano_bombeo.x - 12.0)
	esquina.y = clampf(esquina.y, 12.0, size.y - tamano_bombeo.y - 12.0)
	var caja := Rect2(esquina, tamano_bombeo)
	draw_rect(caja.grow(5), _a(Color.BLACK, o))
	draw_rect(caja.grow(3), _a(color_borde, o))
	draw_rect(caja.grow(1), _a(Color.BLACK, o))
	draw_rect(caja, _a(Color(0.15, 0.15, 0.15), o))
	var alto := caja.size.y * clampf(bombeo, 0.0, 1.0)
	draw_rect(Rect2(Vector2(caja.position.x, caja.end.y - alto), Vector2(caja.size.x, alto)), _a(color_bombeo.lerp(Color.WHITE, bombeo * 0.4), o))
	var linea := caja.end.y - caja.size.y * fuerza_necesaria
	draw_line(Vector2(caja.position.x - 6, linea), Vector2(caja.end.x + 6, linea), _a(Color.WHITE, o), 2.0)


## El mismo color con la opacidad de su barra.
func _a(color: Color, opacidad: float) -> Color:
	return Color(color, color.a * opacidad)

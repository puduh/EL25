# numero_25_cabeza.gd — [mixto-kurt] El NOMBRE de cada jugador (antes un "25") flotando sobre su cabeza, del color de ese jugador
# (el de su camiseta si la eligió en la custom; si no, el color de su puesto en los menús: P1 amarillo, P2 naranjo...).
# También dice de qué color es cada jugador (color_de), para que el tablero y el nombre de abajo usen el mismo.
# Lo llama marcador_25.gd al empezar la partida. Depende de: GameManager (apariencia_de) y StreetUI (colores, letras).
class_name Numero25Cabeza
extends RefCounted

const UI := preload("res://kurt/scripts/ui/street_ui.gd")
const NOMBRE_NODO := "Numero25"


## Puesto (0, 1, 2...) de un jugador según su nombre "PLAYER n".
static func puesto_de(jugador: Node) -> int:
	if jugador and jugador.has_meta("puesto"):
		return jugador.get_meta("puesto")  # [online] el que anota partida_prueba.gd (online el nombre es el de Steam)
	var nombre: String = String(jugador.get("nombre_jugador")) if jugador else ""
	var n := nombre.get_slice(" ", 1).to_int()
	return maxi(0, n - 1)


## El color de un jugador: el de la camiseta elegida en la custom, o el de su puesto.
static func color_de(jugador: Node) -> Color:
	var puesto := puesto_de(jugador)
	var apariencia: Dictionary = GameManager.apariencia_de(puesto)
	if apariencia.has("color_polera") and apariencia.get("camiseta", "") == "propia":
		return apariencia.color_polera
	return UI.PLAYER_COLORS[puesto % UI.PLAYER_COLORS.size()]


## Pone (o actualiza) el nombre sobre la cabeza del jugador ("PLAYER 1" o, online, el de Steam). altura = metros sobre sus pies.
static func poner(jugador: Node3D, altura: float = 2.15, tamano: int = 56) -> Label3D:
	var l: Label3D = jugador.get_node_or_null(NOMBRE_NODO)
	if l == null:
		l = Label3D.new()
		l.name = NOMBRE_NODO
		jugador.add_child(l)
	var nombre := String(jugador.get("nombre_jugador")).get_slice(" (", 0)
	l.text = nombre if nombre != "" else "25"
	l.font = UI.FONT_TITLE
	l.font_size = tamano
	l.pixel_size = 0.005  # ~28 cm de alto (un nombre es más ancho que el "25")
	l.outline_size = 14
	l.outline_modulate = Color(0.05, 0.05, 0.06, 0.95)
	l.modulate = color_de(jugador)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true  # se ve aunque un muro o el arco lo tapen
	l.fixed_size = false
	l.double_sided = true
	l.render_priority = 10
	# el cuerpo del jugador está a media altura (cápsula): se mide desde los pies del modelo
	var modelo: Node3D = jugador.find_child("Modelo", true, false)
	var pies := modelo.global_position.y - jugador.global_position.y if modelo else -0.85
	l.position = Vector3(0.0, pies + altura, 0.0)
	return l

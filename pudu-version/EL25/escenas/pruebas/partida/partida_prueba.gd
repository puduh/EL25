# partida_prueba.gd — Reglas mínimas de la escena de prueba + panel de datos en pantalla.
# Qué hace: escucha los avisos del arco (gol, fuera), del arquero (atajada) y del PJ (golpes),
#           los muestra en pantalla y reinicia la pelota cuando corresponde.
#           Si la pelota se va de la cancha por otro lado (costados o por encima de todo), solo reinicia.
# Depende de: nodos en los grupos "pelota", "arco", "arquero" y "jugadores" (cada script se agrega solo),
#             y de un nodo hijo PanelDebug/Texto (Label) para el panel.
# Señales que emite: ninguna (es el "árbitro" de la prueba: solo escucha).
extends Node3D

## Segundos que espera antes de reiniciar la pelota después de un gol, fuera, atajada o salida.
@export var espera_reinicio: float = 1.5
## Si la pelota pasa más allá de esta distancia del centro (en X o Z), salió de la cancha.
@export var limite_cancha: float = 16.0
## Si la pelota sube por encima de esta altura, salió por arriba.
@export var altura_maxima: float = 12.0
## Altura de la superficie del piso (para mostrar la altura real de la pelota).
@export var altura_piso: float = 0.25

var _pelota: RigidBody3D
var _ultimo_evento: String = "—"
var _reiniciando: bool = false

@onready var _texto: Label = $PanelDebug/Texto


func _ready() -> void:
	_pelota = get_tree().get_first_node_in_group("pelota") as RigidBody3D
	var arco := get_tree().get_first_node_in_group("arco")
	if arco != null:
		arco.gol.connect(func(_p): _evento("¡GOL!", true))
		arco.fuera.connect(func(_p): _evento("FUERA (lado o arriba del arco)", true))
	var arquero := get_tree().get_first_node_in_group("arquero")
	if arquero != null:
		arquero.atajada.connect(func(_p): _evento("ATAJADA del arquero", true))
	for jugador in get_tree().get_nodes_in_group("jugadores"):
		jugador.golpeo.connect(func(golpe): _evento("Golpe: " + golpe))
		jugador.sin_alcance.connect(func(golpe): _evento("Sin alcance para " + golpe))


func _physics_process(_delta: float) -> void:
	if _pelota == null or _reiniciando:
		return
	var p := _pelota.global_position
	if abs(p.x) > limite_cancha or abs(p.z) > limite_cancha or p.y > altura_maxima:
		_evento("Salió de la cancha: reinicio", true)


func _process(_delta: float) -> void:
	if _pelota == null:
		return
	# Altura de la parte de abajo de la pelota sobre el piso (por eso se resta el radio).
	var altura: float = _pelota.global_position.y - altura_piso - _pelota.radio()
	var rapidez := _pelota.linear_velocity.length()
	_texto.text = "Pelota: altura %.2f m · rapidez %.1f m/s\nÚltimo evento: %s\n\n%s" % [
		max(altura, 0.0), rapidez, _ultimo_evento,
		"Mover: WASD / flechas · Saltar: Espacio\nJ levantar · K dominar · L pasar · U rematar · R reiniciar pelota"]


func _evento(texto: String, reiniciar_pelota: bool = false) -> void:
	_ultimo_evento = texto
	print("[evento] ", texto)
	if reiniciar_pelota and not _reiniciando:
		_reiniciando = true
		await get_tree().create_timer(espera_reinicio).timeout
		_pelota.reiniciar()
		_reiniciando = false

# panel_partida.gd — AYUDA VISUAL (debug): el ÚNICO texto de debug, arriba a la izquierda (va en el nodo PanelDebug).
# Muestra la altura y rapidez de la pelota, la cadena de toques del árbitro, el último evento,
# las líneas de cada jugador (dominadas y último golpe, de su nodo Feedback, grupo "feedback_jugador") y las teclas.
# Se prende y apaga con la casilla "Mostrar Ayudas" (raíz de la escena) o la tecla Retroceso. Se borrará en el juego final.
extends CanvasLayer

## El árbitro (de él salen la cadena de toques y los eventos).
@export var arbitro: Node
## Altura de la superficie del piso (para mostrar la altura real de la pelota).
@export var altura_piso: float = 0.25

const TECLAS := "P1: WASD, Shift izq. correr, Espacio, K/L/J, I atajar · P2: flechas, Shift der., Num0, Num1/2/3, Num5 · P3: TFGH, X, Y, V/B/N, C · P4: solo mando 4\n" \
		+ "Al arco: mantener atajar = tomarla · salto + lado = tirarse · con ella en las manos: pase = saque, remate = quemar (20–24)\n" \
		+ "Fuera del arco: mantener atajar = caminar sin girar (taco) · R pelota · Retroceso = ayudas · F2 o Select del mando = cambiar cámara · mando: LT = atajar"

var _ultimo_evento: String = "—"

@onready var _texto: RichTextLabel = $Texto


func _ready() -> void:
	add_to_group("ayudas_visuales")
	if arbitro != null:
		arbitro.evento.connect(func(texto): _ultimo_evento = texto)


func _process(_delta: float) -> void:
	var pelota := get_tree().get_first_node_in_group("pelota") as RigidBody3D
	if pelota == null or arbitro == null or not visible:
		return
	# Altura de la parte de abajo de la pelota sobre el piso (por eso se resta el radio).
	var altura: float = pelota.global_position.y - altura_piso - pelota.radio()
	var quien: String = "—" if arbitro.ultimo_toque == null else arbitro.nombre(arbitro.ultimo_toque)
	var jugadores := ""
	for feedback in get_tree().get_nodes_in_group("feedback_jugador"):
		jugadores += feedback.texto_debug() + "\n"
	_texto.text = "Pelota: altura %.2f m · rapidez %.1f m/s\nÚltimo toque: %s · toques en la cadena: %d · picó: %s\nÚltimo evento: %s · Cámara: %s\n\n%s\n%s" % [
		maxf(altura, 0.0), pelota.linear_velocity.length(), quien, arbitro.toques_en_cadena,
		"sí" if arbitro.pico_despues_del_toque else "no", _ultimo_evento, _nombre_camara(), jugadores, TECLAS]


## Nombre de la cámara activa: el de su rig (Rig → Pivot → Camera3D) o el de la cámara si no tiene rig.
func _nombre_camara() -> String:
	var camara := get_viewport().get_camera_3d()
	if camara == null:
		return "—"
	if camara.get_parent().name == "Pivot":
		return camara.get_parent().get_parent().name
	return camara.name

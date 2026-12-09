# cancha_potrero.gd — Raíz de la cancha de tierra (potrero). Mismas medidas y límites que cancha_baby.tscn
# (se juega en la mitad del arco: 16 × 14 m, arco contra el muro de z = −7).
# Lo que cambia la TIERRA (MECANICAS_A_CONSEGUIR §16: "rebota poco, frena más, bote algo irregular"):
#   · rebota poco  → lo hace el material físico del nodo Piso (Physics Material Override, "Absorbent" encendido:
#                    le resta su "Bounce" al rebote de la pelota). No es código: se ajusta en el Inspector del Piso.
#   · frena más    → este script le pone a la pelota (grupo "pelota") su "frenado_rodando" de tierra al empezar.
#   · bote irregular → este script escucha cuando la pelota choca con el Piso y le tuerce un poco la dirección.
# MÚSICA: la canción de esta cancha va en "musica". GameManager la pone en vez de la de la partida
# (busca la cancha por el grupo "cancha"). Vacía = suena la de siempre.
# Depende de: una pelota en el grupo "pelota" con la variable frenado_rodando (pelota.gd). No emite señales.
extends Node3D

## Canción que suena en esta cancha durante la partida (en vez de musika25/gameplay.mp3).
@export var musica: AudioStream

## Cuánto frena la pelota al rodar por la tierra (m/s por segundo). En cemento es 1,0. Más alto = rueda menos.
@export var frenado_rodando_tierra: float = 1.8

@export_group("Bote irregular")
## Lo máximo (grados) que la tierra tuerce la dirección de la pelota al botar. 0 = bota derecho, como en cemento.
@export_range(0.0, 45.0) var desvio_maximo_grados: float = 10.0
## Solo se tuerce si la pelota cae al menos así de rápido (m/s hacia abajo). Así no tiembla cuando rueda.
@export var rapidez_minima_caida: float = 1.5

@onready var _piso: Node = $Piso

var _pelota: RigidBody3D
# Rapidez de caída que traía la pelota en el paso anterior (al chocar, Godot ya la hizo rebotar).
var _caida_anterior: float = 0.0


func _enter_tree() -> void:
	add_to_group("cancha")


func _ready() -> void:
	# Espera un cuadro: la pelota puede estar más abajo en el árbol y todavía no entró a su grupo.
	await get_tree().process_frame
	_pelota = get_tree().get_first_node_in_group("pelota") as RigidBody3D
	if _pelota == null:
		push_warning("cancha_potrero.gd: no hay pelota en el grupo \"pelota\"; la tierra no cambia nada.")
		return
	_pelota.set("frenado_rodando", frenado_rodando_tierra)
	_pelota.body_entered.connect(_al_tocar_algo)


func _physics_process(_delta: float) -> void:
	if _pelota != null:
		_caida_anterior = -_pelota.linear_velocity.y


func _al_tocar_algo(cuerpo: Node) -> void:
	if cuerpo != _piso or desvio_maximo_grados <= 0.0 or _caida_anterior < rapidez_minima_caida:
		return
	# Gira la velocidad horizontal (no la cambia de tamaño): la pelota sale un poco para un lado.
	var v := _pelota.linear_velocity
	var horizontal := Vector3(v.x, 0.0, v.z)
	var girada := horizontal.rotated(Vector3.UP, deg_to_rad(randf_range(-desvio_maximo_grados, desvio_maximo_grados)))
	_pelota.apply_central_impulse((girada - horizontal) * _pelota.mass)

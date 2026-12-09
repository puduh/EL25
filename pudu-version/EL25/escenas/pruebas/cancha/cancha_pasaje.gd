# cancha_pasaje.gd — Raíz de la cancha del pasaje (dibujos de Pudú). Mismas medidas y límites que cancha_baby.tscn
# (se juega en la mitad del arco: 16 × 14 m, arco contra el muro de z = −7). Todo lo demás está armado en la escena:
#   · desnivel: veredas 12 cm más altas (nodo Veredas, solo choca la pelota: los jugadores caminan por el piso de abajo);
#   · soleras: el borde del desnivel, donde la pelota rebota (nodo Soleras, su "Bounce" se ajusta en el Inspector);
#   · un árbol por vereda (nodo Arboles: el tronco choca con pelota y jugadores); casas con reja; público y terrenos al fondo.
# MÚSICA: la canción de esta cancha va en "musica". GameManager la pone en vez de la de la partida
# (busca la cancha por el grupo "cancha"). Vacía = suena la de siempre.
# No depende de nada ni emite señales.
extends Node3D

## Canción que suena en esta cancha durante la partida (en vez de musika25/gameplay.mp3).
@export var musica: AudioStream


func _enter_tree() -> void:
	add_to_group("cancha")

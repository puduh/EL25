# aros_jugadores.gd — AROS EN EL PISO bajo los jugadores (pedido de Pudú 2026-12-14), siempre visibles:
#   · BLANCO = ese muñeco lo maneja una persona (no la IA): así sabes cuál eres.
#   · AMARILLO = fue el último en tocar la pelota: puede seguir dominando, pero si la pelota pica y la vuelve a tocar, es falta.
#   · ROJO que late = la pelota ya picó después de su toque: NO la toques (sería "la tocó dos veces"). En +turbo sale apenas le
#     pegas: tiene que tocarla otro (arbitro_25.gd: toque_unico).
# El amarillo y el rojo valen para todos (personas e IA); el que está al arco no tiene doble toque (a él no se le muestra).
# El aro va por fuera del anillo de carga y estamina (que está en los pies, más chico).
# Va en Testing3d.tscn (nodo ArosJugadores). Depende de: el Arbitro (arbitro_25.gd: ultimo_toque, no_puede_tocar),
# el grupo "jugadores" y el nodo IA de cada jugador (activa = lo maneja la IA). Señales: ninguna.
extends Node3D

## El árbitro de la partida (de él se lee quién tocó último y si la pelota ya picó).
@export var arbitro: Node
## Radio del aro (m) y metros sobre el piso.
@export var radio: float = 0.72
@export var altura_sobre_pies: float = 0.04
@export var color_persona: Color = Color(1.0, 1.0, 1.0, 0.75)
@export var color_tocaste: Color = Color(1.0, 0.85, 0.1, 0.95)
@export var color_no_toques: Color = Color(1.0, 0.12, 0.1, 1.0)
## Latidos por segundo del aro rojo.
@export var latido: float = 3.0

var _aros: Dictionary = {}  # jugador → MeshInstance3D


func _process(_delta: float) -> void:
	var ultimo: Node = arbitro.get("ultimo_toque") if arbitro != null else null
	var pico: bool = arbitro != null and ultimo != null and (arbitro.pico_despues_del_toque or arbitro.no_puede_tocar(ultimo))
	var pulso := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU * latido)
	for jugador in get_tree().get_nodes_in_group("jugadores"):
		var aro: MeshInstance3D = _aros.get(jugador)
		if aro == null:
			aro = _nuevo_aro()
			_aros[jugador] = aro
		var color := Color.TRANSPARENT
		var tamano := 1.0
		var ia := jugador.get_node_or_null("IA")
		if not (ia != null and ia.get("activa")):
			color = color_persona
		if jugador == ultimo and not jugador.get("al_arco"):
			color = color_no_toques if pico else color_tocaste
			if pico:
				color.a = lerpf(0.6, 1.0, pulso)
				tamano = lerpf(1.0, 1.15, pulso)
		aro.visible = color.a > 0.0
		if aro.visible:
			(aro.material_override as StandardMaterial3D).albedo_color = color
			aro.scale = Vector3(tamano, 0.3, tamano)  # aplastado: un aro pintado en el piso
			aro.global_position = jugador.global_position + Vector3.UP * (altura_sobre_pies - jugador.get("media_altura"))
	for jugador in _aros.keys():
		if not is_instance_valid(jugador):
			_aros[jugador].queue_free()
			_aros.erase(jugador)


func _nuevo_aro() -> MeshInstance3D:
	var malla := TorusMesh.new()
	malla.inner_radius = radio * 0.86
	malla.outer_radius = radio
	malla.ring_segments = 6
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var aro := MeshInstance3D.new()
	aro.mesh = malla
	aro.material_override = material
	aro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aro.scale = Vector3(1.0, 0.3, 1.0)
	add_child(aro)
	return aro

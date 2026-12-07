# escenario_pase.gd — Escenario de prueba: carga el nivel (Testing3d, hijo "Nivel") y, a los "espera" segundos,
# el que pasa (PLAYER 2) le da un pase a donde está EN ESE MOMENTO el que recibe (PLAYER 1).
# Sirve para practicar la recepción. Se abre escenario_pase.tscn y se prueba con F6.
extends Node3D

## El que da el pase y el que lo recibe (dentro de Nivel).
@export var pasador: CharacterBody3D
@export var receptor: CharacterBody3D
@export var pelota: RigidBody3D
## Segundos desde que empieza la escena hasta el pase.
@export var espera: float = 2.0

@export_group("Pase")
## Lo más alto que sube la pelota en el pase (m). Bajo = pase rasante; alto = globo.
@export var altura_pase: float = 0.6
## Cuántos metros antes del receptor cae (0 = justo donde está).
@export var caer_antes: float = 0.0


func _ready() -> void:
	await get_tree().create_timer(espera).timeout
	_pasar()


func _pasar() -> void:
	var hacia := receptor.global_position - pasador.global_position
	hacia.y = 0.0
	var destino := receptor.global_position - hacia.normalized() * caer_antes
	pasador.mirar_hacia(hacia, true)
	# La pelota se pone quieta en el piso, en el punto dulce del pie del que pasa.
	var pies: Vector3 = pasador.global_position + Vector3.DOWN * pasador.media_altura
	pelota.colocar(pies + pasador.mirando * 0.5 + Vector3.UP * pelota.radio())
	await get_tree().physics_frame
	await get_tree().physics_frame
	var golpe: GolpeBase = pasador.get_node("Golpes/Pase")
	pelota.golpear(golpe.velocidad_hacia_arriba(pelota, altura_pase, destino), pasador, "pase pies")
	print("[escenario] pase de %s a %s (%.1f m)" % [pasador.nombre_jugador, receptor.nombre_jugador, hacia.length()])

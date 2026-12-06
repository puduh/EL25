# zona_atajada.gd — Zona de atajada (una esfera en la cara). Solo funciona cuando el jugador es arquero:
# si la pelota entra, la detiene y avisa "atajada". La enciende y apaga jugador.gd (poner_de_arquero).
extends Area3D

## La pelota entró a la zona y se detuvo.
signal atajada(pelota: Node3D)

## Encendida = ataja. Solo se enciende mientras el jugador es arquero.
@export var activa: bool = false


func _ready() -> void:
	body_entered.connect(_al_entrar)


func _al_entrar(cuerpo: Node3D) -> void:
	if not activa or not cuerpo.is_in_group("pelota"):
		return
	if cuerpo.has_method("detener"):
		cuerpo.detener()
	atajada.emit(cuerpo)

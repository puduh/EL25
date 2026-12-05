# arquero.gd — Arquero de prueba (greybox). No se mueve y no tiene IA.
# Qué hace: si la pelota entra a la zona de atajada (centrada en la cara), la ataja:
#           la deja quieta y avisa "atajada" (regla "directo al arquero").
# Depende de: que la pelota esté en el grupo "pelota" y tenga la función detener() (pelota.gd).
# Señales que emite: atajada(pelota).
# Nodos: Cuerpo (malla azul), CollisionShape3D (choque del cuerpo), ZonaAtajada (Area3D en la cara).
extends CharacterBody3D

## El arquero atajó la pelota.
signal atajada(pelota: Node3D)

## Si está apagado, la zona no ataja (sirve para probar remates sin arquero).
@export var atajar_activo: bool = true

@onready var _zona_atajada: Area3D = $ZonaAtajada


func _ready() -> void:
	add_to_group("arquero")
	_zona_atajada.body_entered.connect(_al_entrar_pelota)


func _al_entrar_pelota(cuerpo: Node3D) -> void:
	if not atajar_activo or not cuerpo.is_in_group("pelota"):
		return
	if cuerpo.has_method("detener"):
		cuerpo.detener()
	atajada.emit(cuerpo)

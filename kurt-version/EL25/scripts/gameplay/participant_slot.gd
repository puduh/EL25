class_name ParticipantSlot
extends Resource
## Un lugar en la partida: qué personaje es y quién lo controla.
## El rol (campo / arquero) NO va aquí: cambia durante la partida.

enum ControlType { HUMAN, AI, NETWORK }

@export var character: CharacterData
@export var control := ControlType.AI
## Para humanos: qué jugador del InputManager es (0 = teclado + primer mando).
@export var input_slot := 0
@export_range(0.0, 1.0, 0.05) var ai_skill := 0.7
@export_range(0.0, 1.0, 0.05) var ai_boldness := 0.5

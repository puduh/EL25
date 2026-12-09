class_name CharacterData
extends Resource
## Ficha de un personaje: cómo se ve y qué tan bueno es en cada cosa.
## Los archivos están en resources/characters/*.tres y se editan en el Inspector.

@export var display_name := "Jugador"
@export_group("Apariencia")
## Modelo 3D "Calle Remasterizada" (tools/hero/build_squad.sh). Si está vacío se usa el modelo anterior.
@export var model: PackedScene
@export var shirt: Texture2D
@export var shorts: Texture2D
@export var face: Texture2D
@export var skin_color := Color(0.8, 0.55, 0.4)
@export_enum("Corto", "Afro", "Rapado", "Gorra") var hair_style := 0
@export var hair_color := Color(0.09, 0.07, 0.05)
@export var cap_color := Color(0.75, 0.1, 0.1)
@export var shoe_color := Color(1, 1, 1)
@export_group("Juego")
## Multiplica la velocidad de carrera (0,9 = lento, 1,1 = rápido).
@export_range(0.85, 1.15, 0.01) var speed := 1.0
@export_range(0.85, 1.15, 0.01) var shot_power := 1.0
## 1 = siempre apunta donde quiere.
@export_range(0.0, 1.0, 0.05) var accuracy := 0.7
## Qué tan bueno es atajando cuando le toca ir al arco.
@export_range(0.0, 1.0, 0.05) var keeping := 0.6

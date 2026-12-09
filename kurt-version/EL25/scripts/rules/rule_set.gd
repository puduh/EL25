class_name RuleSet
extends Resource
## Todas las reglas del 25 en un solo lugar. Se editan en el Inspector,
## sin tocar código (resources/game_rules/reglas_clasicas.tres).

@export_group("Puntaje")
## Puntos que hay que juntar entre todos para ganar.
@export var target_score := 25
## Un gol normal.
@export var normal_goal_points := 5
## Desde este puntaje, un gol normal vale late_goal_points.
@export var late_threshold := 20
@export var late_goal_points := 1
@export var header_points := 10
@export var volley_points := 10
## Caño AL ARQUERO que termina en gol.
@export var nutmeg_points := 10
## Desde este puntaje, cabezazo, volea y caño valen como un gol normal.
@export var special_threshold := 15
## La chilena vale 25 en cualquier momento.
@export var bicycle_points := 25
@export var bicycle_instant_win := true

@export_group("Cambio de arquero")
## Quien patea afuera, va al arco.
@export var shot_out_swaps := true
## Si el arquero la atrapa sin bote, el que pateó va al arco.
@export var catch_without_bounce_swaps := true
## Nadie puede tocarla dos veces seguidas (se juega a un toque).
@export var double_touch_enabled := true

@export_group("Quemar")
@export var burn_enabled := true
## Desde este puntaje el arquero puede quemar (15 o 20).
@export var burn_from_score := 15

@export_group("Final")
@export var penitence_enabled := true

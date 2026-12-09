class_name AIDifficulty
extends Resource
## Qué tan "amistosa" es la IA. Se cambia en el juego con F2 (Fácil / Normal / Difícil).

@export var display_name := "Normal"
## Error extra (m) en los remates de la IA. Más = falla más.
@export var extra_spread := 0.35
## Suma/resta a la probabilidad de atajada del arquero IA.
@export var keeper_bonus := -0.1
## Probabilidad de que el arquero IA se lance a un remate.
@export var keeper_dive_chance := 0.7
## Ganas de rematar de primera (0..1).
@export var shoot_eagerness := 0.45
## Cuánto prefieren pasarte la pelota a ti.
@export var pass_to_human := 3.0
## Segundos de "ventaja" que te dan para que tú vayas a la pelota.
@export var human_priority := 0.5
## Probabilidad de esquivar una quemada y tiempo de reacción (s).
@export var dodge_chance := 0.55
@export var dodge_reaction := 0.25
## Error (m) del arquero IA al quemar.
@export var burn_error := 0.7


static func preset(level: int) -> AIDifficulty:
	var d := AIDifficulty.new()
	match level:
		0:
			d.display_name = "Fácil"
			d.extra_spread = 0.65
			d.keeper_bonus = -0.25
			d.keeper_dive_chance = 0.45
			d.shoot_eagerness = 0.3
			d.pass_to_human = 5.0
			d.human_priority = 0.9
			d.dodge_chance = 0.3
			d.dodge_reaction = 0.4
			d.burn_error = 1.1
		2:
			d.display_name = "Difícil"
			d.extra_spread = 0.1
			d.keeper_bonus = 0.05
			d.keeper_dive_chance = 0.9
			d.shoot_eagerness = 0.65
			d.pass_to_human = 1.5
			d.human_priority = 0.2
			d.dodge_chance = 0.85
			d.dodge_reaction = 0.13
			d.burn_error = 0.35
	return d

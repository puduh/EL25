class_name RuleEngine
extends RefCounted
## El "árbitro" del 25. Lógica pura: no toca nodos, no sabe de física ni de pantallas.
## Recibe hechos ("Ana pateó afuera") y devuelve decisiones ("Ana va al arco").
## Por eso se puede probar solo, con tests/test_rule_engine.gd.
##
## Los jugadores se identifican con un número (id). El puntaje es del EQUIPO:
## todos suman al mismo total y nunca se restan puntos.

enum GoalType { NORMAL, HEADER, VOLLEY, NUTMEG, BICYCLE }

const GOAL_NAMES := {
	GoalType.NORMAL: "Gol",
	GoalType.HEADER: "Cabezazo",
	GoalType.VOLLEY: "Volea",
	GoalType.NUTMEG: "Caño",
	GoalType.BICYCLE: "Chilena",
}

var rules: RuleSet
var score := 0
var keeper_id := -1
var finished := false
var loser_id := -1


func _init(rule_set: RuleSet, first_keeper_id: int) -> void:
	rules = rule_set
	keeper_id = first_keeper_id


## Cuántos puntos daría un gol de este tipo con el puntaje actual.
func points_for(goal_type: GoalType) -> int:
	if goal_type == GoalType.BICYCLE:
		return rules.bicycle_points
	var special := goal_type in [GoalType.HEADER, GoalType.VOLLEY, GoalType.NUTMEG]
	if special and score < rules.special_threshold:
		match goal_type:
			GoalType.HEADER:
				return rules.header_points
			GoalType.VOLLEY:
				return rules.volley_points
			GoalType.NUTMEG:
				return rules.nutmeg_points
	# gol normal (o especial después de special_threshold)
	if score >= rules.late_threshold:
		return rules.late_goal_points
	return rules.normal_goal_points


## Un gol. Devuelve { points, score, won, loser_id }.
func goal(goal_type: GoalType) -> Dictionary:
	if finished:
		return {"points": 0, "score": score, "won": false, "loser_id": -1}
	var pts := points_for(goal_type)
	score += pts
	var won := score >= rules.target_score
	if goal_type == GoalType.BICYCLE and rules.bicycle_instant_win:
		won = true
	if won:
		finished = true
		loser_id = keeper_id  # pierde el que está al arco cuando se llega a 25
	return {"points": pts, "score": score, "won": won, "loser_id": loser_id}


## Patearon afuera. Devuelve { swap, new_keeper, old_keeper }.
func shot_out(kicker_id: int) -> Dictionary:
	return _swap_if(rules.shot_out_swaps, kicker_id)


## El arquero atrapó la pelota. bounced = la pelota tocó el piso desde la patada.
func keeper_caught(kicker_id: int, bounced: bool) -> Dictionary:
	return _swap_if(rules.catch_without_bounce_swaps and not bounced, kicker_id)


## Un jugador la tocó dos veces seguidas.
func double_touch(player_id: int) -> Dictionary:
	return _swap_if(rules.double_touch_enabled, player_id)


## ¿El arquero puede quemar ahora?
func can_burn() -> bool:
	return rules.burn_enabled and score >= rules.burn_from_score and not finished


## El arquero quemó a un jugador (le pegó con la pelota lanzada con la mano, sin bote).
func burn_hit(victim_id: int) -> Dictionary:
	return _swap_if(can_burn(), victim_id)


func _swap_if(condition: bool, new_keeper: int) -> Dictionary:
	if finished or not condition or new_keeper < 0 or new_keeper == keeper_id:
		return {"swap": false, "new_keeper": keeper_id, "old_keeper": keeper_id}
	var old := keeper_id
	keeper_id = new_keeper
	return {"swap": true, "new_keeper": new_keeper, "old_keeper": old}

extends SceneTree
## Pruebas automáticas del árbitro del 25.
## Ejecutar desde la carpeta del proyecto:
##   godot --headless --script res://tests/test_rule_engine.gd
## Si todo está bien, imprime "TODAS LAS PRUEBAS PASARON" y termina con código 0.

var _fails := 0
var _count := 0


func _init() -> void:
	var rs := RuleSet.new()

	# --- puntaje normal: 5 por gol, 1 desde los 20, no hace falta llegar exacto
	var e := RuleEngine.new(rs, 0)
	_eq(e.goal(RuleEngine.GoalType.NORMAL).points, 5, "gol normal vale 5")
	e.score = 20
	_eq(e.goal(RuleEngine.GoalType.NORMAL).points, 1, "desde 20 un gol vale 1")
	e.score = 24
	var r := e.goal(RuleEngine.GoalType.NORMAL)
	_eq(r.won, true, "con 24 + 1 se gana")
	_eq(r.loser_id, 0, "pierde el que está al arco")

	# --- especiales: 10 antes de 15; después cuentan como gol normal
	e = RuleEngine.new(rs, 0)
	_eq(e.goal(RuleEngine.GoalType.HEADER).points, 10, "cabezazo vale 10")
	_eq(e.goal(RuleEngine.GoalType.VOLLEY).points, 10, "volea vale 10")
	e.score = 15
	_eq(e.points_for(RuleEngine.GoalType.NUTMEG), 5, "caño desde 15 vale como gol normal (5)")
	e.score = 20
	_eq(e.points_for(RuleEngine.GoalType.HEADER), 1, "cabezazo desde 20 vale 1")
	e.score = 14
	_eq(e.points_for(RuleEngine.GoalType.NUTMEG), 10, "caño con 14 todavía vale 10")
	e.score = 18
	r = e.goal(RuleEngine.GoalType.NORMAL)
	_eq(r.score, 23, "con 18 un gol normal suma 5 (todavía no llega a 20)")
	_eq(r.won, false, "23 no gana")

	# --- se pasa de 25: gana igual (no exacto)
	e = RuleEngine.new(rs, 3)
	e.score = 14
	r = e.goal(RuleEngine.GoalType.HEADER)
	_eq(r.score, 24, "14 + cabezazo (10) = 24")
	r = e.goal(RuleEngine.GoalType.NORMAL)
	_eq(r.won, true, "24 + 1 gana")

	# --- chilena: 25 y victoria inmediata en cualquier fase
	e = RuleEngine.new(rs, 2)
	r = e.goal(RuleEngine.GoalType.BICYCLE)
	_eq(r.won, true, "chilena gana al tiro")
	_eq(r.loser_id, 2, "chilena: pierde el arquero")

	# --- cambios de arquero
	e = RuleEngine.new(rs, 0)
	r = e.shot_out(4)
	_eq(r.swap, true, "tiro afuera: cambia")
	_eq(e.keeper_id, 4, "el que pateó afuera va al arco")
	r = e.keeper_caught(1, true)
	_eq(r.swap, false, "atrapada CON bote: no cambia")
	r = e.keeper_caught(1, false)
	_eq(r.swap, true, "atrapada SIN bote: cambia")
	_eq(e.keeper_id, 1, "el que pateó va al arco")
	r = e.double_touch(2)
	_eq(r.swap, true, "doble toque: cambia")
	_eq(e.keeper_id, 2, "el del doble toque va al arco")
	var before := e.score
	e.shot_out(3)
	_eq(e.score, before, "nunca se restan puntos")

	# --- quemar solo desde 15
	e = RuleEngine.new(rs, 0)
	e.score = 10
	_eq(e.can_burn(), false, "con 10 no se puede quemar")
	_eq(e.burn_hit(3).swap, false, "quemada con 10 no cuenta")
	e.score = 15
	_eq(e.can_burn(), true, "con 15 se puede quemar")
	r = e.burn_hit(3)
	_eq(r.swap, true, "quemado va al arco")
	_eq(e.keeper_id, 3, "el quemado es el nuevo arquero")

	# --- reglas desactivables
	var rs2 := RuleSet.new()
	rs2.double_touch_enabled = false
	rs2.burn_from_score = 20
	e = RuleEngine.new(rs2, 0)
	_eq(e.double_touch(5).swap, false, "doble toque desactivado")
	e.score = 15
	_eq(e.can_burn(), false, "quemar configurado desde 20")

	print("")
	if _fails == 0:
		print("TODAS LAS PRUEBAS PASARON (%d)" % _count)
		quit(0)
	else:
		print("FALLARON %d DE %d PRUEBAS" % [_fails, _count])
		quit(1)


func _eq(got: Variant, expected: Variant, what: String) -> void:
	_count += 1
	if got == expected:
		print("  ok  ", what)
	else:
		_fails += 1
		print("  FALLA ", what, " -> obtuve ", got, ", esperaba ", expected)

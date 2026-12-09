extends Node
## Prueba del arquero humano (Fase 5): 12 tiros por caso y cuenta atajadas.
## Uso: godot --path . --fixed-fps 60 --headless tools/vfx_test/arquero_prueba.tscn -- --jugador=pato
## Casos: no hace nada · aprieta atajar a tiempo · aprieta muy temprano · se tira al lado correcto a tiempo.
var m; var mm; var kp; var ball
func _ready() -> void:
	process_priority = -100
	m = load("res://scenes/main/match.tscn").instantiate()
	add_child(m)
	mm = m.get_node("MatchManager")
	for i in 30: await get_tree().physics_frame
	kp = mm.keeper(); ball = mm.ball
	print("ARQUERO ", kp.display_name, " humano=", kp.is_human)
	for mode in ["nada", "a_tiempo", "temprano", "estirada"]:
		var res := {"atajó": 0, "desvió/rebote": 0, "pasó": 0}
		for trial in 12:
			var r: String = await _shot(mode, trial)
			res[r] += 1
		print("MODO ", mode, " ", res)
	get_tree().quit()

func _shot(mode: String, trial: int) -> String:
	if mm.keeper() != kp:
		mm.participants.set_keeper(kp)
	mm.state = mm.State.PLAY
	kp.holding_ball = false
	kp._dive_t = 0.0
	kp._catch_t = 0.0
	kp._stun = 0.0
	kp.global_position = Vector3(9.0, 0, 0)
	kp.velocity = Vector3.ZERO
	for p in mm.all_players():
		if p != kp: p.global_position = Vector3(-6, 0, p.global_position.z)
	await get_tree().physics_frame
	var z := 0.0
	var side := 0.0
	if mode == "estirada":
		side = 1.2 if trial % 2 == 0 else -1.2
	var from := Vector3(3.0, 1.0, 0.0)
	ball.place(from)
	await get_tree().physics_frame
	var target := Vector3(9.0, 1.1, side)
	var speed := 16.0
	var t := from.distance_to(target) / speed
	var v := (target - from) / t
	v.y += 0.5 * 9.8 * t
	ball.kick(mm.all_players()[0], v, Vector3.ZERO, Ball.KickType.GROUND_SHOT)
	var press_at := -1.0
	if mode == "a_tiempo": press_at = t - 0.12
	elif mode == "temprano": press_at = t - 0.6
	elif mode == "estirada": press_at = t - 0.22
	var el := 0.0
	var pressed := false
	var res := "pasó"
	while el < 1.2:
		if not pressed and press_at >= -0.5 and el >= maxf(press_at, 0.0):
			pressed = true
			if mode == "estirada":
				kp._start_dive(Vector3(0, 0, signf(side)))  # lo mismo que hace I + dirección
			else:
				Input.action_press(InputManager.action_name(0, "pass"))
			await get_tree().physics_frame
			for a in ["pass", "skill", "move_down", "move_up"]:
				Input.action_release(InputManager.action_name(0, a))
		await get_tree().physics_frame
		el += 1.0 / 60.0
		if kp.holding_ball:
			res = "atajó"; break
		if ball.last_toucher == kp:
			res = "desvió/rebote"; break
	await get_tree().create_timer(0.7).timeout
	if mode == "estirada" and trial < 2:
		print("  estirada lado ", side, " arquero terminó en z=", snappedf(kp.global_position.z, 0.01))
	return res

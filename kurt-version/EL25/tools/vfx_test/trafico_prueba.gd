extends Node
## Prueba del tráfico de la cancha "Calle" (Fase 5).
## Uso: godot --path . --fixed-fps 60 --headless tools/vfx_test/trafico_prueba.tscn -- --cancha=calle --auto-en=0.5
## Deja a un jugador "pegado" en medio de la calle y la pelota también: el auto debe pasarlo a llevar
## (queda en el suelo) y mandar lejos la pelota. Los demás (IA) deben salirse solos.
var m; var mm; var tr: Traffic; var victim; var ball
func _ready() -> void:
	process_priority = -100
	GameManager.court_id = "calle"
	m = load("res://scenes/main/match.tscn").instantiate()
	add_child(m)
	mm = m.get_node("MatchManager")
	for i in 20: await get_tree().physics_frame
	tr = Traffic.current
	ball = mm.ball
	var players: Array = mm.field_players()
	victim = players[0]
	victim.controller = null  # no se mueve: "no escuchó"
	print("TRAFICO_PRUEBA victima=", victim.display_name)
	var t := 0.0
	var stun_seen := 0.0
	var ball_v := 0.0
	var others_in_lane := 0
	while t < 12.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if tr.phase == Traffic.Phase.COMING and tr._car_z < -12.0:
			victim.global_position = Vector3(Traffic.LANE_X, 0, 1.0)
			victim.velocity = Vector3.ZERO
			if ball.state == Ball.State.FREE:
				ball.place(Vector3(Traffic.LANE_X + 0.3, 0.11, -2.0))
		if tr.phase == Traffic.Phase.COMING and tr._car_z > -7.0 and tr._car_z < 7.0:
			for p in mm.all_players():
				if p != victim and absf(p.global_position.x - Traffic.LANE_X) < Traffic.HIT_HALF:
					others_in_lane += 1
		if victim._stun > 0.0 and int(t * 60) % 6 == 0:
			print("  t=", snappedf(t, 0.01), " pos=", victim.global_position.snappedf(0.01), " vel=", victim.velocity.snappedf(0.01), " bola=", ball.global_position.snappedf(0.01), " bv=", ball.linear_velocity.snappedf(0.1))
		stun_seen = maxf(stun_seen, victim._stun)
		ball_v = maxf(ball_v, ball.linear_velocity.z)
		if tr.passes >= 1:
			break
	print("TRAFICO_PRUEBA pasadas=", tr.passes, " atropellos=", tr.hits, " stun_max=", snappedf(stun_seen, 0.01),
		" pelota_vz_max=", snappedf(ball_v, 0.1), " otros_en_la_calle(frames)=", others_in_lane,
		" victima_x=", snappedf(victim.global_position.x, 0.01))
	get_tree().quit()

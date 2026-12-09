extends Node3D
## EL 25 — Efectos visuales (solo se ven: no cambian reglas, física ni tiempos del juego).
##   1. Polvo: al correr rápido, al frenar en seco y cuando el arquero cae de una estirada.
##   2. Impacto al patear: un estallido chico en la pelota y una estela en los tiros fuertes (no en los pases).
##   3. La red del arco se infla donde entra la pelota (se mueven sus vértices un momento; la red está dividida en grilla).
##   4. Chilena: estela dorada más larga, destello de luz y estallido grande
##      (la cámara lenta de la chilena ya la hace MatchManager).
## Escucha señales que ya existían (Ball.kicked) y una nueva que solo avisa (MatchManager.goal_scored).

@export var match_ref: NodePath

## Ajustes (para afinar a ojo sin tocar el código)
@export var sprint_speed := 6.2        ## desde esta velocidad (m/s) los pies levantan polvo
@export var brake_decel := 16.0        ## frenada (m/s²) que levanta un golpe de polvo
@export var strong_kick_speed := 15.0  ## desde esta velocidad de pelota (m/s) hay estela
@export var dive_land_delay := 0.38    ## segundos desde que empieza la estirada hasta que toca el suelo

const DUST := Color(0.78, 0.66, 0.54, 0.38)
const DUST_PUFF := Color(0.82, 0.72, 0.6, 0.55)
const GRANULES := Color(0.06, 0.06, 0.06, 0.9)  # caucho del pasto sintético  # golpe de polvo (frenada, caída del arquero): más marcado
const WHITE := Color(1.0, 0.97, 0.9, 0.55)
const GOLD := Color(1.0, 0.72, 0.12, 1.0)

var _mm: Node
var _ball: Ball
var _soft: Texture2D
var _players := {}  # Player -> {run, puff, prev_speed, prev_anim, land_t}
var _hit: CPUParticles3D
var _trail: MeshInstance3D       # cinta que sigue a la pelota (más pareja que partículas a alta velocidad)
var _trail_mesh := ImmediateMesh.new()
var _trail_pts: Array = []        # [[posición, edad], ...]
var _trail_t := 0.0               # segundos que queda dibujando puntos nuevos
var _trail_life := 0.28           # cuánto dura cada punto de la cinta
var _trail_width := 0.16
var _trail_col := WHITE
var _flash: OmniLight3D
var _glow: MeshInstance3D        # destello dorado de la chilena (se ve aunque el piso esté muy iluminado)
var _glow_t := 1.0
var _net_mi: MeshInstance3D       # la malla de la red (de la cancha)
var _net_mesh: ArrayMesh          # copia propia para poder deformarla
var _net_mat: Material
var _net_base: Array              # vértices originales (para volver a la forma quieta)
var _net_age := 100.0             # segundos desde el gol (grande = quieta)
var _net_hit := Vector3.ZERO      # dónde entró (local a la malla)
var _net_push := Vector3.ZERO     # hacia dónde empuja (local a la malla), ya multiplicado por la fuerza
const NET_RADIUS := 0.85          # tamaño de la zona que se mueve (m)
const NET_TIME := 1.6             # segundos que dura el movimiento


func _ready() -> void:
	_mm = get_node_or_null(match_ref)
	if _mm == null:
		return
	_ball = _mm.ball
	_soft = _soft_texture()
	_hit = _particles(18, 0.45, WHITE, 0.16, true, 0.95)
	_hit.initial_velocity_min = 1.5
	_hit.initial_velocity_max = 3.5
	_hit.spread = 70.0
	_hit.gravity = Vector3(0, -6, 0)
	_trail = _make_trail()
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.85, 0.45)
	_flash.omni_range = 7.0
	_flash.light_energy = 0.0
	add_child(_flash)
	_glow = _make_glow()
	_ball.kicked.connect(_on_kicked)
	_mm.goal_scored.connect(_on_goal_scored)
	_find_net.call_deferred()


func _process(delta: float) -> void:
	if _mm == null:
		return
	_update_players(delta)
	_update_trail(delta)
	_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * 20.0)
	_update_glow(delta)
	_update_net(delta)


# ---------------------------------------------------------------- 1. polvo
func _update_players(delta: float) -> void:
	for p: Player in _mm.all_players():
		if not _players.has(p):
			_players[p] = _new_player_fx()
		var fx: Dictionary = _players[p]
		var v := Vector2(p.velocity.x, p.velocity.z).length()
		var on_floor := p.is_on_floor()
		# correr rápido: polvo continuo en los pies
		fx.run.global_position = p.global_position + Vector3(0, 0.05, 0)
		fx.run.emitting = on_floor and v > sprint_speed
		# frenada en seco: un golpe de polvo
		var decel: float = (fx.prev_speed - v) / maxf(delta, 0.001)
		if on_floor and fx.prev_speed > 4.5 and decel > brake_decel:
			_burst(fx.puff, p.global_position, 0.8)
		fx.prev_speed = v
		# estirada del arquero: polvo cuando cae al suelo
		var anim: String = p.visual.current_anim() if p.visual else ""
		if anim.begins_with("keeper_dive") and not String(fx.prev_anim).begins_with("keeper_dive"):
			fx.land_t = dive_land_delay
		fx.prev_anim = anim
		if fx.land_t > 0.0:
			fx.land_t -= delta
			if fx.land_t <= 0.0:
				_burst(fx.puff, p.global_position, 1.4)


func _new_player_fx() -> Dictionary:
	# en el pasto sintético no hay polvo: saltan granitos de caucho negro (más chicos y pesados)
	var turf := GameManager.court_id == "sintetico"
	var run := _particles(14, 0.7, GRANULES if turf else DUST, 0.14 if turf else 0.38, false, 0.0)
	run.emitting = false
	run.direction = Vector3(0, 1, 0)
	run.spread = 60.0
	run.initial_velocity_min = 0.3
	run.initial_velocity_max = 0.9
	run.gravity = Vector3(0, 0.3, 0)
	if turf:
		run.gravity = Vector3(0, -9.0, 0)  # los granitos caen, no flotan
		run.initial_velocity_min = 1.0
		run.initial_velocity_max = 2.4
	var puff := _particles(20, 0.9, GRANULES if turf else DUST_PUFF, 0.18 if turf else 0.55, true, 1.0)
	puff.direction = Vector3(0, 0.4, 0)
	puff.spread = 90.0
	puff.initial_velocity_min = 0.8
	puff.initial_velocity_max = 2.0
	puff.gravity = Vector3(0, 0.2, 0)
	puff.damping_min = 2.0
	puff.damping_max = 3.0
	return {"run": run, "puff": puff, "prev_speed": 0.0, "prev_anim": "", "land_t": 0.0}


# ---------------------------------------------------------------- 2 y 4. patadas y chilena
func _on_kicked(_who: Node3D, kt: Ball.KickType) -> void:
	if kt == Ball.KickType.THROW or kt == Ball.KickType.BODY:
		return
	var bicycle := kt == Ball.KickType.BICYCLE
	_hit.color = GOLD if bicycle else WHITE
	_hit.amount = 40 if bicycle else 18
	_hit.initial_velocity_max = 6.5 if bicycle else 3.5
	_burst(_hit, _ball.global_position, 0.75 if bicycle else 1.0)
	if bicycle:
		_flash.global_position = _ball.global_position
		_flash.light_energy = 9.0
		_glow.global_position = _ball.global_position
		_glow_t = 0.0
	# la velocidad real se sabe un cuadro de física después de la patada
	await get_tree().physics_frame
	var speed := _ball.linear_velocity.length()
	var is_pass := kt in [Ball.KickType.GROUND_PASS, Ball.KickType.VOLLEY_PASS, Ball.KickType.HEADER_PASS, Ball.KickType.PARRY]
	if bicycle or kt == Ball.KickType.BURN_THROW or (speed > strong_kick_speed and not is_pass):
		_trail_col = GOLD if bicycle else (Color(1.0, 0.45, 0.35, 0.6) if kt == Ball.KickType.BURN_THROW else WHITE)
		_trail_life = 0.6 if bicycle else 0.25
		_trail_width = 0.32 if bicycle else 0.14
		_trail_t = 1.0 if bicycle else 0.55
		_trail_pts.clear()


func _make_trail() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _trail_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true                     # los colores de arriba están pensados como se ven en pantalla
	m.albedo_texture = _edge_texture()                # bordes suaves a lo ancho
	mi.material_override = m
	mi.top_level = true  # puntos en coordenadas del mundo
	add_child(mi)
	return mi


func _update_trail(delta: float) -> void:
	_trail_t = maxf(_trail_t - delta, 0.0)
	for pt in _trail_pts:
		pt[1] += delta
	while not _trail_pts.is_empty() and _trail_pts[0][1] > _trail_life:
		_trail_pts.pop_front()
	if _trail_t > 0.0 and _ball.linear_velocity.length() > 6.0:
		_trail_pts.append([_ball.global_position, 0.0])
	_trail_mesh.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	if _trail_pts.size() < 2 or cam == null:
		return
	var eye := cam.global_position
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _trail_pts.size()
	for i in n:
		var pos: Vector3 = _trail_pts[i][0]
		var nxt: Vector3 = _trail_pts[mini(i + 1, n - 1)][0]
		var prv: Vector3 = _trail_pts[maxi(i - 1, 0)][0]
		var along := (nxt - prv)
		var side := along.cross(eye - pos).normalized()
		var k := 1.0 - float(_trail_pts[i][1]) / _trail_life   # 1 = recién puesto, 0 = por desaparecer
		var tail := float(i) / float(n - 1)                     # 0 = cola, 1 = junto a la pelota
		var w := _trail_width * k * (0.25 + 0.75 * tail)
		var c := _trail_col
		c.a = _trail_col.a * k * (0.25 + 0.75 * tail)
		_trail_mesh.surface_set_color(c)
		_trail_mesh.surface_set_uv(Vector2(tail, 0.0))
		_trail_mesh.surface_add_vertex(pos + side * w)
		_trail_mesh.surface_set_color(c)
		_trail_mesh.surface_set_uv(Vector2(tail, 1.0))
		_trail_mesh.surface_add_vertex(pos - side * w)
	_trail_mesh.surface_end()


func _make_glow() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	m.albedo_texture = _soft
	m.albedo_color = Color(1.0, 0.8, 0.35)
	q.material = m
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	mi.visible = false
	add_child(mi)
	return mi


## Crece y se apaga en ~0,25 s (en cámara lenta dura más, a propósito).
func _update_glow(delta: float) -> void:
	if _glow_t >= 0.25:
		_glow.visible = false
		return
	_glow_t += delta
	var k := clampf(_glow_t / 0.25, 0.0, 1.0)
	_glow.visible = true
	_glow.scale = Vector3.ONE * lerpf(0.4, 2.2, sqrt(k))
	var m := (_glow.mesh as QuadMesh).material as StandardMaterial3D
	m.albedo_color = Color(1.0, 0.8, 0.35) * (1.0 - k)


# ---------------------------------------------------------------- 3. la red
func _find_net() -> void:
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() != 1:
			continue
		var m := mi.get_surface_override_material(0)
		if m and m.has_meta(&"el25_net"):
			_net_mi = mi
			_net_mat = m
			_net_base = mi.mesh.surface_get_arrays(0)
			_net_mesh = ArrayMesh.new()
			_net_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _net_base)
			mi.mesh = _net_mesh
			mi.set_surface_override_material(0, _net_mat)
			return


func _on_goal_scored(at: Vector3, vel: Vector3, kt: int) -> void:
	_shake_door(vel)
	if _net_mi:
		var dir := vel.normalized() if vel.length() > 0.5 else Vector3.RIGHT
		var inv := _net_mi.global_transform.affine_inverse()
		_net_hit = inv * (at + dir * 0.25)
		_net_push = (inv.basis * dir) * clampf(vel.length() * 0.045, 0.25, 0.8)
		_net_age = 0.0
	_hit.color = GOLD if kt == Ball.KickType.BICYCLE else WHITE
	_burst(_hit, at, 1.0)


## Cancha "Calle": el arco es un portón de lata. Con el gol, el portón se sacude (y suena en tu cabeza).
func _shake_door(vel: Vector3) -> void:
	var door := get_tree().root.find_child("Garage_Door", true, false) as Node3D
	if door == null:
		return
	if not door.has_meta(&"el25_rest"):
		door.set_meta(&"el25_rest", door.position)
	var rest: Vector3 = door.get_meta(&"el25_rest")
	var k := clampf(vel.length() * 0.005, 0.03, 0.09)
	var tw := door.create_tween()
	for i in 7:
		var a := k * (1.0 - i / 7.0) * (-1.0 if i % 2 == 0 else 0.35)  # hacia afuera y vuelve (hacia adentro se metería en el muro)
		tw.tween_property(door, "position", rest + Vector3(a, 0, 0), 0.045)
	tw.tween_property(door, "position", rest, 0.06)


## Mueve los vértices cerca del golpe hacia donde iba la pelota y los hace rebotar hasta quedarse quietos.
## Solo trabaja durante NET_TIME segundos después del gol (la red tiene ~2.000 vértices: es barato).
func _update_net(delta: float) -> void:
	if _net_mi == null or _net_age > NET_TIME:
		return
	_net_age += delta
	var arrays := _net_base.duplicate()
	var base: PackedVector3Array = _net_base[Mesh.ARRAY_VERTEX]
	var verts := base.duplicate()
	if _net_age <= NET_TIME:
		var t := _net_age
		var wobble := exp(-t * 3.2) * sin(t * 9.0)   # empieza en 0, máximo cuando la pelota llega al fondo (~0,15 s)
		var r2 := NET_RADIUS * NET_RADIUS
		for i in verts.size():
			var d2 := verts[i].distance_squared_to(_net_hit)
			if d2 < r2 * 6.0:
				verts[i] += _net_push * (exp(-d2 / r2) * wobble)
	arrays[Mesh.ARRAY_VERTEX] = verts
	_net_mesh.clear_surfaces()
	_net_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_net_mi.set_surface_override_material(0, _net_mat)


# ---------------------------------------------------------------- piezas
func _burst(ps: CPUParticles3D, at: Vector3, size: float) -> void:
	ps.global_position = at + Vector3(0, 0.05, 0)
	ps.scale_amount_min = 0.7 * size
	ps.scale_amount_max = 1.2 * size
	ps.restart()
	ps.emitting = true


func _particles(amount: int, life: float, col: Color, size: float, one_shot: bool, explo: float) -> CPUParticles3D:
	var ps := CPUParticles3D.new()
	ps.amount = amount
	ps.lifetime = life
	ps.one_shot = one_shot
	ps.explosiveness = explo
	ps.local_coords = false
	ps.emitting = false
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.albedo_texture = _soft
	quad.material = mat
	ps.mesh = quad
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ps.color = col
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	ps.color_ramp = fade
	var grow := Curve.new()
	grow.max_value = 1.5
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 1.3))
	ps.scale_amount_curve = grow
	add_child(ps)
	return ps


## Franja con bordes suaves (transparente arriba y abajo, llena al medio) para la estela.
func _edge_texture() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1)
	t.width = 4
	t.height = 32
	return t


func _soft_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t

class_name PlayerVisual
extends Node3D
## Carga el modelo 3D del personaje y reproduce sus animaciones.
## Si la ficha (CharacterData) trae "model", usa el personaje "Calle Remasterizada" (MakeHuman + esqueleto
## Mixamo, mismas animaciones y cuadros de contacto). Si no, usa el modelo anterior con su ropa pintada.

const MODEL := preload("res://kurt/assets/characters/base/character_base.glb")
const LOOPS := ["idle", "jog", "run", "sprint", "keeper_idle", "keeper_hold", "keeper_side", "celebrate", "lament"]
const HAIRS := ["Hair_Short", "Hair_Afro", "Hair_Buzz", "Hair_Cap"]
## Transiciones (solo se ven: no cambian tiempos ni velocidades del juego)
const LOCO := ["idle", "jog", "run", "sprint"]
const BLEND_LOCO := 0.28          # mezcla entre quieto/trote/carrera/sprint (s)
const BLEND_FROM_ACTION := 0.22   # al volver de un tiro, pase, etc.
const SWITCH_DELAY := 0.12        # cuánto debe durar un cambio de ritmo antes de cambiar de animación
const MAX_ROLL := 12.0            # inclinación máxima al girar (grados)
const MAX_PITCH := 7.0            # inclinación máxima al acelerar o frenar (grados)

var anim: AnimationPlayer
var _current := ""
var _lock := 0.0
var _pending := ""
var _pending_t := 0.0
var _target_speed := 1.0
var _lean := Vector2.ZERO  # x = hacia adelante/atrás, y = hacia los lados (grados)
var _prev_yaw := 0.0
var _prev_speed := 0.0
var _fast_t := 0.0  # venía corriendo hace poco (para la animación de frenar)
var _soft_t := 0.0  # "frenar" en curso: es solo visual, no frena al jugador


func setup(data: CharacterData) -> void:
	if data.model:
		_setup_remastered(data)
		return
	var model := MODEL.instantiate()
	add_child(model)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_set_loops()
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var nm := String(mi.name)
		if nm.begins_with("Hair_"):
			mi.visible = nm == HAIRS[data.hair_style]
		_dress(mi, data)
	play_loop("idle")


func _setup_remastered(data: CharacterData) -> void:
	var model := data.model.instantiate() as Node3D
	model.rotation_degrees.y = 180.0  # el modelo nuevo mira a +Z; el jugador mira a -Z
	add_child(model)
	StreetLook.dress_character(model)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_set_loops()
	play_loop("idle")


func _set_loops() -> void:
	for n in LOOPS:
		if anim and anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_make_carry()


## "keeper_carry": el arquero camina con la pelota en las manos. No existe en Mixamo, así que se arma aquí:
## piernas y cadera del trote ("jog") + tronco, brazos y cabeza quietos en la pose de "keeper_hold".
## (Antes se deslizaba con la pose de "sostener" y los pies quietos, como un robot.)
const LOWER_BODY := ["Hips", "UpLeg", "Leg", "Foot", "Toe"]

func _make_carry() -> void:
	if anim == null or not anim.has_animation("jog") or not anim.has_animation("keeper_hold") \
			or anim.has_animation("keeper_carry"):
		return
	var walk := anim.get_animation("jog").duplicate(true) as Animation
	var hold := anim.get_animation("keeper_hold")
	for i in walk.get_track_count():
		var bone := String(walk.track_get_path(i).get_concatenated_subnames())
		var lower := false
		for part in LOWER_BODY:
			if bone.contains(part):
				lower = true
		if lower:
			continue
		var j := hold.find_track(walk.track_get_path(i), walk.track_get_type(i))
		if j < 0 or hold.track_get_key_count(j) == 0:
			continue
		# una sola llave = pose fija (sin saltos al repetir el ciclo)
		var v: Variant = hold.track_get_key_value(j, 0)
		while walk.track_get_key_count(i) > 0:
			walk.track_remove_key(i, 0)
		walk.track_insert_key(i, 0.0, v)
	walk.loop_mode = Animation.LOOP_LINEAR
	anim.get_animation_library(&"").add_animation(&"keeper_carry", walk)


func _dress(mi: MeshInstance3D, d: CharacterData) -> void:
	for i in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
		if src == null:
			continue
		var m := src.duplicate() as BaseMaterial3D
		match src.resource_name:
			"Shirt":
				if d.shirt: m.albedo_texture = d.shirt
			"Shorts":
				if d.shorts: m.albedo_texture = d.shorts
			"Face":
				if d.face: m.albedo_texture = d.face
			"Skin":
				m.albedo_color = d.skin_color
			"Hair":
				m.albedo_color = d.hair_color
			"Cap":
				m.albedo_color = d.cap_color
			"Shoes":
				m.albedo_color = d.shoe_color
		m.roughness = 0.85
		mi.set_surface_override_material(i, m)


func _process(delta: float) -> void:
	_lock = maxf(_lock - delta, 0.0)
	_pending_t += delta
	_soft_t = maxf(_soft_t - delta, 0.0)
	if anim == null:
		return
	if _lock <= 0.0:
		anim.speed_scale = lerpf(anim.speed_scale, _target_speed, 1.0 - exp(-8.0 * delta))
	_body_motion(delta)


## Inclina el cuerpo al girar y al acelerar o frenar, y dispara "frenar" si existe esa animación.
func _body_motion(delta: float) -> void:
	var body := get_parent() as CharacterBody3D
	if body == null or delta <= 0.0:
		return
	var v := Vector2(body.velocity.x, body.velocity.z).length()
	var yaw_rate := wrapf(body.rotation.y - _prev_yaw, -PI, PI) / delta
	var accel := (v - _prev_speed) / delta
	_prev_yaw = body.rotation.y
	_prev_speed = v
	var target := Vector2.ZERO
	if _lock <= 0.0 and _current in LOCO:
		target.x = -clampf(accel * 0.9 + v * 0.55, -MAX_PITCH, MAX_PITCH)
		target.y = clampf(rad_to_deg(yaw_rate * v / 9.8) * 0.35, -MAX_ROLL, MAX_ROLL)
	_lean = _lean.lerp(target, 1.0 - exp(-6.0 * delta))
	rotation_degrees.x = _lean.x
	rotation_degrees.z = _lean.y
	# frenar: venía rápido y casi se detuvo
	_fast_t = 0.45 if v > 4.5 else maxf(_fast_t - delta, 0.0)
	if _soft_t > 0.0 and v > 2.0:
		_soft_t = 0.0  # volvió a correr: se corta el frenado
	if v < 1.2 and _fast_t > 0.0 and _lock <= 0.0 and _current in ["run", "sprint"] and anim.has_animation("stop"):
		_fast_t = 0.0
		_current = "stop"
		_target_speed = 1.0
		anim.speed_scale = 1.0
		anim.play("stop", 0.12)
		_soft_t = anim.get_animation("stop").length * 0.85


## Dónde están las palmas de las manos ahora mismo (según la animación), para dibujar la pelota en las manos
## del arquero. Devuelve Vector3.INF si el modelo no tiene esos huesos. Solo se usa para dibujar.
func hands_point() -> Vector3:
	if _skel == null:
		_find_hands()
		if _skel == null:
			return Vector3.INF
	var palms: Array[Vector3] = []
	for pair in _hand_bones:
		var wrist := _skel.global_transform * _skel.get_bone_global_pose(pair[0]).origin
		var knuckle := _skel.global_transform * _skel.get_bone_global_pose(pair[1]).origin
		palms.append(wrist.lerp(knuckle, 0.55))
	var mid: Vector3 = (palms[0] + palms[1]) * 0.5
	# si las manos están muy juntas, la pelota va delante de ellas (no adentro)
	var gap: float = palms[0].distance_to(palms[1])
	var fwd := -global_basis.z.normalized()
	return mid + fwd * (0.11 * clampf(1.0 - gap / 0.22, 0.0, 1.0))


## Altura de los ojos ahora mismo (según la animación), para la cámara en primera persona.
## Devuelve Vector3.INF si el modelo no tiene el hueso de la cabeza.
func eyes_point() -> Vector3:
	if _skel == null:
		_find_hands()
	if _skel == null or _head_bone < 0:
		return Vector3.INF
	var t := _skel.global_transform * _skel.get_bone_global_pose(_head_bone)
	return t.origin + t.basis.y.normalized() * 0.09


## Dónde está el pecho (hueso Spine2) ahora mismo. La 1ª persona lo usa para no ver la polera al mirar abajo.
func chest_point() -> Vector3:
	if _skel == null:
		_find_hands()
	if _skel == null or _chest_bone < 0:
		return Vector3.INF
	return _skel.global_transform * _skel.get_bone_global_pose(_chest_bone).origin


## 1ª persona: esconde la cabeza de este jugador (ver HeadHider). Solo se ve; no cambia nada del juego.
func set_head_hidden(on: bool) -> void:
	if _head_hider == null:
		if not on:
			return
		if _skel == null:
			_find_hands()
		if _skel == null:
			return
		_head_hider = HeadHider.new()
		_skel.add_child(_head_hider)
	_head_hider.active = on


var _head_hider: HeadHider
var _chest_bone := -1
var _skel: Skeleton3D
var _hand_bones: Array = []  # [[muñeca, nudillo], [muñeca, nudillo]]
var _head_bone := -1


func _find_hands() -> void:
	var list := find_children("*", "Skeleton3D", true, false)
	if list.is_empty():
		return
	var sk := list[0] as Skeleton3D
	var pairs: Array = []
	for side in ["Left", "Right"]:
		var wrist := sk.find_bone("mixamorig_%sHand" % side)
		var knuckle := sk.find_bone("mixamorig_%sHandMiddle1" % side)
		if wrist < 0 or knuckle < 0:
			return  # modelo antiguo: se queda la pelota donde estaba
		pairs.append([wrist, knuckle])
	_skel = sk
	_hand_bones = pairs
	_head_bone = sk.find_bone("mixamorig_Head")
	_chest_bone = sk.find_bone("mixamorig_Spine2")


func has_anim(n: String) -> bool:
	return anim != null and anim.has_animation(n)


## Nombre de la animación que se está viendo (lo usan los efectos visuales).
func current_anim() -> String:
	return _current


func is_locked() -> bool:
	return _lock > 0.0


## Animación que se repite (correr, quieto...). No interrumpe una acción en curso.
## Entre ritmos de carrera espera SWITCH_DELAY antes de cambiar (evita el "tiritón" quieto/trote).
func play_loop(n: String, speed := 1.0) -> void:
	if anim == null or _lock > 0.0:
		return
	_target_speed = speed
	if n == _current:
		_pending = ""
		return
	if _soft_t > 0.0 and n in ["idle", "jog"]:
		return  # deja terminar el frenado
	if _current in LOCO and n in LOCO:
		if _pending != n:
			_pending = n
			_pending_t = 0.0
			return
		if _pending_t < SWITCH_DELAY:
			return
	var blend := BLEND_LOCO if _current in LOCO else BLEND_FROM_ACTION
	_current = n
	_pending = ""
	_soft_t = 0.0
	anim.play(n, blend)


## Animación de una vez (tiro, cabezazo...). start_frame permite empezar justo antes del contacto.
func play_action(n: String, start_frame := 0, lock := -1.0) -> void:
	if anim == null or not anim.has_animation(n):
		return
	anim.speed_scale = 1.0
	_target_speed = 1.0
	_pending = ""
	_soft_t = 0.0
	_current = n
	anim.play(n, 0.06)
	anim.seek(start_frame / 30.0, true)
	var length := anim.get_animation(n).length - start_frame / 30.0
	_lock = length if lock < 0.0 else lock

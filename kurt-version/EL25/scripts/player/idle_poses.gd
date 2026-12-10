class_name IdlePoses
extends RefCounted
## Movimientos de REPOSO PASIVO (v0.17.2, pedido de Kurt): en vez del "quieto" de fútbol que rebota siempre igual,
## los personajes se quedan como gente esperando en la cancha. Hay varias versiones y cada personaje las va
## cambiando al azar y a su propio ritmo (eso lo decide PlayerVisual):
##   reposo_respira  de pie, respirando, cambiando el peso de pie y mirando alrededor
##   reposo_brazos   brazos cruzados
##   reposo_cintura  manos en la cintura
##   reposo_chicle   inflando un chicle (el globo rosado lo pone PlayerVisual, sincronizado con BUBBLE_*)
##   reposo_mirar    mira por encima del hombro, a lo lejos
##   reposo_estira   se estira con los brazos arriba
##   reposo_nuca     se rasca la nuca
## No hay animaciones nuevas en los modelos: se arman aquí, una vez, sobre el esqueleto Mixamo de los personajes,
## con "cinemática" simple: se dice dónde van las manos, los pies y hacia dónde mira la cabeza, y se calcula
## cómo girar cada hueso. Solo cambia cómo se VE el personaje quieto; nada del juego.

const NAMES := ["reposo_respira", "reposo_brazos", "reposo_cintura", "reposo_chicle", "reposo_mirar",
		"reposo_estira", "reposo_nuca"]
const FPS := 10.0
## Globo de chicle en "reposo_chicle": crece de BUBBLE_START a BUBBLE_POP (segundos) y revienta.
const BUBBLE_START := 1.6
const BUBBLE_POP := 4.6
const BUBBLE_MAX := 0.075   # radio máximo (m)
## Boca, respecto de la articulación de la cabeza, en el espacio del esqueleto en reposo (m).
const MOUTH := Vector3(0.0, 0.025, 0.135)

static var _cache := {}     # firma del esqueleto -> {nombre: Animation}

var _n := 0
var _parent: PackedInt32Array
var _rest_o: PackedVector3Array
var _rest_q: Array[Quaternion] = []
var _q: Array[Quaternion] = []
var _hips := Vector3.ZERO
var _gq: Array[Quaternion] = []
var _gp: PackedVector3Array
var _rest_gq: Array[Quaternion] = []
var _b := {}                # nombre corto -> índice ("LeftArm" -> 13)
var _base_fingers := {}     # índice -> Quaternion (dedos y puntas de pie relajados, tomados de "idle")


## Agrega las animaciones de reposo al AnimationPlayer (las arma la primera vez; después las reutiliza).
## Devuelve los nombres agregados (vacío si el esqueleto no es el Mixamo de los personajes).
static func install(ap: AnimationPlayer, sk: Skeleton3D) -> Array[String]:
	var out: Array[String] = []
	if ap == null or sk == null or sk.find_bone("mixamorig_Hips") < 0 or not ap.has_animation("idle"):
		return out
	var prefix := String(ap.get_node(ap.root_node).get_path_to(sk)) + ":"
	var sig := "%s|%d|%.2f" % [prefix, sk.get_bone_count(), sk.get_bone_rest(sk.find_bone("mixamorig_LeftLeg")).origin.y]
	if not _cache.has(sig):
		var b := IdlePoses.new()
		b._setup(sk, ap.get_animation("idle"), prefix)
		_cache[sig] = b._build_all(prefix)
	var lib := ap.get_animation_library(&"")
	for n in NAMES:
		if not ap.has_animation(n):
			lib.add_animation(StringName(n), _cache[sig][n])
		out.append(n)
	return out


## Dónde poner el globo: posición de la boca en el sistema del hueso de la cabeza (para un BoneAttachment3D).
static func mouth_in_head(sk: Skeleton3D) -> Vector3:
	var h := sk.find_bone("mixamorig_Head")
	if h < 0:
		return MOUTH
	return sk.get_bone_global_rest(h).basis.inverse() * MOUTH


## Tamaño del globo (0 a 1) en el segundo t de "reposo_chicle".
static func bubble_size(t: float) -> float:
	if t < BUBBLE_START or t > BUBBLE_POP:
		return 0.0
	var u := (t - BUBBLE_START) / (BUBBLE_POP - BUBBLE_START)
	return pow(u, 0.7) * (0.92 + 0.08 * sin(t * 9.0))


# ---------------------------------------------------------------- armado
func _setup(sk: Skeleton3D, idle: Animation, prefix: String) -> void:
	_n = sk.get_bone_count()
	_parent.resize(_n)
	_rest_o.resize(_n)
	_gp.resize(_n)
	for i in _n:
		_parent[i] = sk.get_bone_parent(i)
		var r := sk.get_bone_rest(i)
		_rest_o[i] = r.origin
		_rest_q.append(r.basis.get_rotation_quaternion())
		_q.append(_rest_q[i])
		_gq.append(Quaternion.IDENTITY)
		_rest_gq.append(Quaternion.IDENTITY)
		_b[sk.get_bone_name(i).trim_prefix("mixamorig_")] = i
	_hips = _rest_o[_b.Hips]
	_fk()
	for i in _n:
		_rest_gq[i] = _gq[i]
	# dedos y puntas de pie: la mano relajada del "idle" (en reposo Mixamo están estirados como tabla)
	for t in idle.get_track_count():
		if idle.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var bn := String(idle.track_get_path(t).get_concatenated_subnames()).trim_prefix("mixamorig_")
		if bn.contains("Hand") and bn != "LeftHand" and bn != "RightHand" or bn.contains("Toe"):
			if _b.has(bn):
				_base_fingers[_b[bn]] = idle.rotation_track_interpolate(t, 0.0)


func _fk() -> void:
	for i in _n:
		var p := _parent[i]
		if p < 0:
			_gq[i] = _q[i]
			_gp[i] = _hips
		else:
			_gq[i] = _gq[p] * _q[i]
			_gp[i] = _gp[p] + _gq[p] * _rest_o[i]


## Gira el hueso i (en el espacio del esqueleto) con la rotación r, manteniendo la de su padre.
func _turn(i: int, r: Quaternion) -> void:
	var p := _parent[i]
	var g := r * _gq[i]
	_q[i] = (_gq[p].inverse() * g).normalized() if p >= 0 else g.normalized()
	_fk()


func _turn_axis(bone: String, axis: Vector3, deg: float) -> void:
	_turn(_b[bone], Quaternion(axis.normalized(), deg_to_rad(deg)))


## Apunta el hueso i para que su hijo c quede en la dirección dir.
func _aim(i: int, c: int, dir: Vector3) -> void:
	var cur := (_gp[c] - _gp[i]).normalized()
	var d := dir.normalized()
	if cur.dot(d) > 0.99999:
		return
	_turn(i, Quaternion(cur, d))


## Deja el hueso con la misma orientación global que en reposo (pies planos, manos naturales).
func _keep_rest(bone: String, extra := Quaternion.IDENTITY) -> void:
	var i: int = _b[bone]
	_q[i] = (_gq[_parent[i]].inverse() * (extra * _rest_gq[i])).normalized()
	_fk()


## Dos huesos (brazo o pierna): pone la punta en target, con el codo/rodilla hacia pole.
func _ik(upper: String, lower: String, tip: String, target: Vector3, pole: Vector3) -> void:
	var u: int = _b[upper]
	var l: int = _b[lower]
	var t: int = _b[tip]
	var s := _gp[u]
	var a := _rest_o[l].length()
	var bb := _rest_o[t].length()
	var to := target - s
	var d := clampf(to.length(), absf(a - bb) + 0.002, a + bb - 0.002)
	var dir := to.normalized()
	var ca := clampf((a * a + d * d - bb * bb) / (2.0 * a * d), -1.0, 1.0)
	var pn := pole - dir * pole.dot(dir)
	pn = pn.normalized() if pn.length() > 0.0001 else Vector3.FORWARD
	var elbow := s + dir * a * ca + pn * a * sqrt(1.0 - ca * ca)
	_aim(u, l, elbow - s)
	_aim(l, t, (s + dir * d) - _gp[l])


## Pose de pie relajada + lo que pida cada versión en el segundo t. Ojo, en el esqueleto: +Z adelante,
## +X a la izquierda del personaje, +Y arriba.
func _pose(name: String, t: float, L: float) -> void:
	for i in _n:
		_q[i] = _base_fingers.get(i, _rest_q[i])
	var w := TAU / L                              # todo es periódico: el ciclo se repite sin saltos
	var breath := sin(t * TAU / (L / 2.0))        # dos respiraciones por ciclo
	var shift := sin(t * w)                        # cambia el peso de un pie al otro
	_hips = _rest_o[_b.Hips] + Vector3(0.025 * shift, -0.018 + 0.004 * breath, 0.0)
	_fk()
	# piernas: pies plantados, rodillas apenas dobladas hacia adelante
	for s in [["Left", 1.0], ["Right", -1.0]]:
		var side: String = s[0]
		var sx: float = s[1]
		var foot := Vector3(0.125 * sx, 0.077, 0.02)
		_ik(side + "UpLeg", side + "Leg", side + "Foot", foot, Vector3(0, 0, 1))
		_keep_rest(side + "Foot")
	# tronco: respira y se balancea un poco con el peso
	_turn_axis("Spine", Vector3.FORWARD, -1.5 * shift)
	_turn_axis("Spine1", Vector3.RIGHT, -1.2 * breath)
	_turn_axis("Spine2", Vector3.RIGHT, -1.0 * breath)
	# cabeza: mira alrededor, lento
	var look := 9.0 * sin(t * w * 1.0 + 0.7) + 4.0 * sin(t * w * 3.0)
	var nod := 2.0 * sin(t * w * 2.0 + 1.3)
	var arms := "down"
	match name:
		"reposo_brazos":
			arms = "crossed"
		"reposo_cintura":
			arms = "hips"
		"reposo_chicle":
			nod += 6.0 * _bump(t, BUBBLE_START - 0.4, BUBBLE_POP + 0.2)   # cabeza un poco arriba mientras infla
			look *= 0.4
		"reposo_mirar":
			var over := _bump(t, 1.2, L - 1.4)
			look = look * (1.0 - over) + 55.0 * over
			_turn_axis("Spine1", Vector3.UP, 14.0 * over)
			arms = "hips_r"
		"reposo_estira":
			arms = "stretch"
		"reposo_nuca":
			arms = "nape"
	_turn_axis("Neck", Vector3.UP, look * 0.4)
	_turn_axis("Head", Vector3.UP, look * 0.6)
	_turn_axis("Head", Vector3.RIGHT, -nod)
	_arms(arms, t, L, breath)


## Sube suave de 0 a 1 entre a y b (con rampas de 0,8 s) y vuelve a 0.
func _bump(t: float, a: float, b: float) -> float:
	return smoothstep(a, a + 0.8, t) * (1.0 - smoothstep(b - 0.8, b, t))


func _arms(mode: String, t: float, L: float, breath: float) -> void:
	var chest := _gp[_b.Spine2]
	for s in [["Left", 1.0], ["Right", -1.0]]:
		var side: String = s[0]
		var sx: float = s[1]
		var down := _gp[_b.Hips] + Vector3(0.23 * sx, -0.22 + 0.006 * breath, 0.035)
		var target := down
		var pole := Vector3(0.35 * sx, 0.0, -1.0)
		match mode:
			"crossed":
				# cada mano bajo el codo contrario
				target = chest + Vector3(-0.12 * sx, -0.08 + (0.03 if sx > 0 else 0.0), 0.25 if sx > 0 else 0.3)
				pole = Vector3(1.0 * sx, -0.8, -0.2)
			"hips":
				target = _gp[_b.Hips] + Vector3(0.19 * sx, 0.04, 0.03)
				pole = Vector3(1.0 * sx, 0.0, -0.45)
			"hips_r":
				if sx < 0:
					target = _gp[_b.Hips] + Vector3(0.19 * sx, 0.04, 0.03)
					pole = Vector3(1.0 * sx, 0.0, -0.45)
			"stretch":
				var up := _bump(t, 1.0, L - 1.0)
				var high := _gp[_b.Neck] + Vector3(0.12 * sx, 0.5, 0.03)
				target = down.lerp(high, up)
				pole = Vector3(0.6 * sx, -0.3 * up, -1.0 + up)
			"nape":
				if sx < 0:
					var up := _bump(t, 0.8, L - 1.0)
					var scratch := Vector3(0.025 * sin(t * 22.0), 0.015 * sin(t * 17.0), 0.0) * up
					var nape := _gp[_b.Head] + Vector3(-0.04, 0.06, -0.09) + scratch
					target = down.lerp(nape, up)
					pole = Vector3(-1.0, 0.4 * up, 0.3 * up - 0.6 * (1.0 - up))
		_ik(side + "Arm", side + "ForeArm", side + "Hand", target, pole)
		if mode == "crossed":
			# la mano se dobla hacia el cuerpo y queda apoyada en el brazo contrario (no "flotando" afuera)
			_aim(_b[side + "Hand"], _b[side + "HandMiddle1"], Vector3(-0.5 * sx, -0.15, -0.6))


func _build_all(prefix: String) -> Dictionary:
	var lens := {"reposo_respira": 8.0, "reposo_brazos": 9.0, "reposo_cintura": 8.0, "reposo_chicle": 7.0,
			"reposo_mirar": 7.0, "reposo_estira": 6.0, "reposo_nuca": 6.5}
	var out := {}
	for name in NAMES:
		out[name] = _bake(name, lens[name], prefix)
	return out


func _bake(name: String, L: float, prefix: String) -> Animation:
	var a := Animation.new()
	a.length = L
	a.loop_mode = Animation.LOOP_LINEAR
	var tracks := {}
	var hips_t := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(hips_t, NodePath(prefix + "mixamorig_Hips"))
	for i in _n:
		var tr := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, NodePath(prefix + "mixamorig_" + _b.find_key(i)))
		tracks[i] = tr
	var steps := int(round(L * FPS))
	for k in steps + 1:
		var t := minf(k / FPS, L)
		_pose(name, fmod(t, L), L)
		a.position_track_insert_key(hips_t, t, _hips)
		for i in _n:
			if _base_fingers.has(i) and k > 0:
				continue   # dedos: una sola llave
			a.rotation_track_insert_key(tracks[i], t, _q[i])
	return a

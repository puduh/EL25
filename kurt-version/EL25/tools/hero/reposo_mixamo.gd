## EL 25 — Pasa los "reposos" de Mixamo (_externos/mixamo/reposo/*.fbx) a los 6 jugadores (v0.17.3).
## Uso (headless, después de que Godot importó los .fbx):
##   godot --headless --path . -s tools/hero/reposo_mixamo.gd
## Salida: assets/characters/players/<id>_reposo.res (una AnimationLibrary por jugador). PlayerVisual la carga y
## agrega esas animaciones al personaje: no hay que regenerar los modelos.
## Cómo se adapta (mismo método que tools/hero/mixamo_hero.py, pero aquí en Godot):
##   Mixamo viene en pose "T" y nuestros jugadores descansan en pose "A". No se copian los giros tal cual: se
##   copia CUÁNTO GIRA cada hueso desde su reposo, corregido para que apunte hacia donde apunta en Mixamo.
##   La cadera sube/baja (y se mece) proporcional al tamaño del jugador. Los dedos que Mixamo no trae quedan
##   relajados (los del "idle" del jugador). Las que son una pose fija (1 cuadro) se alargan a 6 s y respiran.
extends SceneTree

const SRC_DIR := "res://_externos/mixamo/reposo/"
const IDS := ["benja", "coke", "fena", "nico", "pato", "tomi"]
const FPS := 30.0
const LOOP_BLEND := 12        # cuadros finales que se funden con el primero (sin salto al repetir)
const CHAIN := {"Hips": "Spine", "Spine": "Spine1", "Spine1": "Spine2", "Spine2": "Neck", "Neck": "Head",
		"LeftShoulder": "LeftArm", "LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "LeftHand": "LeftHandMiddle1",
		"RightShoulder": "RightArm", "RightArm": "RightForeArm", "RightForeArm": "RightHand",
		"RightHand": "RightHandMiddle1", "LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot", "LeftFoot": "LeftToeBase",
		"RightUpLeg": "RightLeg", "RightLeg": "RightFoot", "RightFoot": "RightToeBase"}


class Rig:
	var names: Array[String] = []
	var idx := {}
	var parent: PackedInt32Array
	var rest_o: PackedVector3Array
	var rest_q: Array[Quaternion] = []
	var rgq: Array[Quaternion] = []   # reposo global
	var rgp: PackedVector3Array
	var dirs: PackedVector3Array      # dirección de cada hueso en reposo (mundo)

	func _init(sk: Skeleton3D) -> void:
		var n := sk.get_bone_count()
		parent.resize(n)
		rest_o.resize(n)
		rgp.resize(n)
		dirs.resize(n)
		for i in n:
			var nm := sk.get_bone_name(i).trim_prefix("mixamorig_")
			names.append(nm)
			idx[nm] = i
			parent[i] = sk.get_bone_parent(i)
			var r := sk.get_bone_rest(i)
			rest_o[i] = r.origin
			rest_q.append(r.basis.get_rotation_quaternion())
			rgq.append(Quaternion.IDENTITY)
		var W := sk.global_transform.basis.get_rotation_quaternion()
		for i in n:
			var p := parent[i]
			if p < 0:
				rgq[i] = W * rest_q[i]
				rgp[i] = sk.global_transform * rest_o[i]
			else:
				rgq[i] = rgq[p] * rest_q[i]
				rgp[i] = rgp[p] + rgq[p] * (rest_o[i] * sk.global_transform.basis.get_scale())
		for i in n:
			var nxt = CHAIN.get(names[i])
			var kids := []
			for j in n:
				if parent[j] == i:
					kids.append(j)
			var c := -1
			if nxt != null and idx.has(nxt) and parent[idx[nxt]] == i:
				c = idx[nxt]
			elif nxt == null and kids.size() == 1:
				c = kids[0]
			var d := (rgp[c] - rgp[i]) if c >= 0 else Vector3.ZERO
			dirs[i] = d.normalized() if d.length() > 1e-5 else (rgq[i] * Vector3.UP).normalized()


func _initialize() -> void:
	var files: Array[String] = []
	for f in DirAccess.get_files_at(SRC_DIR):
		if f.ends_with(".fbx"):
			files.append(f.get_basename())
	files.sort()
	print("REPOSOS ", files)
	for id in IDS:
		var d := load("res://resources/characters/%s.tres" % id) as CharacterData
		var model := d.model.instantiate()
		root.add_child(model)
		var tsk := model.find_child("Skeleton3D", true, false) as Skeleton3D
		var tap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var prefix := String(tap.get_node(tap.root_node).get_path_to(tsk)) + ":"
		var T := Rig.new(tsk)
		var relaxed := _relaxed(tap.get_animation("idle"), T)
		var lib := AnimationLibrary.new()
		for f in files:
			var src := (load(SRC_DIR + f + ".fbx") as PackedScene).instantiate()
			root.add_child(src)
			var a := _retarget(src, T, relaxed, prefix)
			if a:
				lib.add_animation(StringName(f), a)
			src.queue_free()
		var out := "res://assets/characters/players/%s_reposo.res" % id
		var err := ResourceSaver.save(lib, out, ResourceSaver.FLAG_COMPRESS)
		print("REPOSO_OK ", id, " ", lib.get_animation_list().size(), " -> ", out, " err ", err)
		model.queue_free()
	quit()


## Dedos (y otros huesos que Mixamo no trae) relajados: los del "idle" del jugador en t = 0.
func _relaxed(idle: Animation, T: Rig) -> Dictionary:
	var out := {}
	for t in idle.get_track_count():
		if idle.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			var bn := String(idle.track_get_path(t).get_concatenated_subnames()).trim_prefix("mixamorig_")
			if T.idx.has(bn):
				out[T.idx[bn]] = idle.rotation_track_interpolate(t, 0.0)
	return out


func _retarget(src: Node, T: Rig, relaxed: Dictionary, prefix: String) -> Animation:
	var ssk := src.find_child("Skeleton3D", true, false) as Skeleton3D
	var sap := src.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var sa := sap.get_animation(sap.get_animation_list()[0])
	var S := Rig.new(ssk)
	var W := ssk.global_transform.basis.get_rotation_quaternion()
	var scale := ssk.global_transform.basis.get_scale().y
	# pistas de la animación de Mixamo por hueso
	var rot_t := {}
	var hips_t := -1
	for t in sa.get_track_count():
		var bn := String(sa.track_get_path(t).get_concatenated_subnames()).trim_prefix("mixamorig_")
		if sa.track_get_type(t) == Animation.TYPE_ROTATION_3D and S.idx.has(bn):
			rot_t[S.idx[bn]] = t
		elif sa.track_get_type(t) == Animation.TYPE_POSITION_3D and bn == "Hips":
			hips_t = t
	# corrección de reposo (T -> A): giro mínimo de la dirección del hueso nuestro a la de Mixamo
	var C := {}
	for i in T.names.size():
		var nm := T.names[i]
		if S.idx.has(nm) and rot_t.has(S.idx[nm]):
			C[i] = Quaternion(T.dirs[i], S.dirs[S.idx[nm]])
	var static_pose := sa.length < 0.2
	var length := 6.0 if static_pose else sa.length
	var frames := int(round(length * FPS))
	var k := (T.rest_o[0].y) / (S.rest_o[0].y * scale)
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR
	var hip_track := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(hip_track, NodePath(prefix + "mixamorig_Hips"))
	var tracks := {}
	for i in T.names.size():
		var tr := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, NodePath(prefix + "mixamorig_" + T.names[i]))
		tracks[i] = tr
	var first := {}
	var first_hips := Vector3.ZERO
	var hips0 := Vector3.ZERO
	var nS := S.names.size()
	var sq: Array[Quaternion] = []
	sq.resize(nS)
	var gs: Array[Quaternion] = []
	gs.resize(nS)
	var nT := T.names.size()
	var tg: Array[Quaternion] = []
	tg.resize(nT)
	var G: Array[Quaternion] = []
	G.resize(nT)
	for f in frames + 1:
		var t := minf(f / FPS, length)
		var st := 0.0 if static_pose else minf(t, sa.length)
		# pose de Mixamo en el mundo
		for i in nS:
			sq[i] = sa.rotation_track_interpolate(rot_t[i], st) if rot_t.has(i) else S.rest_q[i]
			var p := S.parent[i]
			gs[i] = (W * sq[i]) if p < 0 else gs[p] * sq[i]
		var hp := (sa.position_track_interpolate(hips_t, st) if hips_t >= 0 else S.rest_o[0]) * scale
		if f == 0:
			hips0 = hp
		# giro de cada hueso nuestro, desde su reposo (mundo)
		for i in nT:
			var p := T.parent[i]
			if C.has(i):
				var si: int = S.idx[T.names[i]]
				G[i] = gs[si] * S.rgq[si].inverse() * C[i]
			else:
				G[i] = G[p] if p >= 0 else Quaternion.IDENTITY
		var breath := sin(t * TAU / 3.0) if static_pose else 0.0
		var hips := Vector3(T.rest_o[0].x + (hp.x - hips0.x) * k, T.rest_o[0].y + (hp.y - S.rest_o[0].y * scale) * k,
				T.rest_o[0].z + (hp.z - hips0.z) * k)
		hips.y += 0.004 * breath
		for i in nT:
			var p := T.parent[i]
			var q: Quaternion
			if not C.has(i) and relaxed.has(i):
				q = relaxed[i]
				tg[i] = (tg[p] * q) if p >= 0 else q
			else:
				tg[i] = G[i] * T.rgq[i]
				q = (tg[p].inverse() * tg[i]) if p >= 0 else tg[i]
			if static_pose and T.names[i] in ["Spine1", "Spine2"]:
				q = q * Quaternion(Vector3.RIGHT, deg_to_rad(-1.2 * breath))   # respira (la pose fija no se congela)
				tg[i] = ((tg[p] * q) if p >= 0 else q)
			q = q.normalized()
			if f == 0:
				first[i] = q
				first_hips = hips
			elif not static_pose and f > frames - LOOP_BLEND:
				var w := float(f - (frames - LOOP_BLEND)) / LOOP_BLEND
				q = q.slerp(first[i], w)
				if i == 0:
					hips = hips.lerp(first_hips, w)
			a.rotation_track_insert_key(tracks[i], t, q)
		a.position_track_insert_key(hip_track, t, hips)
	a.compress()
	return a

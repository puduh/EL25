"""EL 25 — Pasa las animaciones de Mixamo (FBX) a un jugador, con los TIEMPOS del juego.

Uso: python3 mixamo_hero.py <entrada.blend> <salida.blend> <carpeta_mixamo>

Cómo funciona (para 10 años):
 1. Mixamo devuelve el esqueleto en pose "T" (brazos estirados); el nuestro descansa en pose "A".
    Por eso no se copian los giros "tal cual": se copia HACIA DÓNDE APUNTA cada hueso en el mundo.
 2. El juego espera que el pie toque la pelota en un cuadro exacto (por ejemplo el tiro en el cuadro 10).
    Cada animación se "estira o encoge" por tramos para que el contacto caiga en ese mismo cuadro
    y dure lo mismo que antes: el juego se siente igual, pero con movimiento real.
 3. El desplazamiento por la cancha lo hace el juego (la física), no la animación: se quita
    el avance horizontal de la cadera y se deja solo el subir/bajar.
Las animaciones que no están en la tabla se quedan como estaban (animate_hero.py).
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

SRC, OUT, MIX = sys.argv[-3:]
PACK = os.path.join(MIX, "pack")

# nombre en el juego: (archivo, cuadros de Mixamo, cuadros del juego, bucle)
# None en los cuadros = se usa el clip completo con su velocidad original.
CLIPS = {
    "idle": ("pack/offensive idle.fbx", [1, 129], [1, 129], True),  # tranquilo; sin el tramo 145-217 (pie sobre la pelota)
    "run": ("run.fbx", [1, 22], [1, 21], True),
    "sprint": ("sprint.fbx", [1, 17], [1, 17], True),
    "jog": ("jog.fbx", "cycle", [1, 25], True),
    "shoot": ("shoot.fbx", [14, 19, 24, 28, 42], [1, 6, 10, 16, 26], False),
    "pass": ("pack/kick soccerball (2).fbx", [1, 14, 16], [1, 7, 12], False),
    "volley": ("pack/strike foward jog.fbx", [7, 15, 24, 34], [1, 9, 15, 24], False),
    "header": ("header.fbx", [16, 25, 34, 40, 49], [1, 4, 9, 14, 20], False),
    "bicycle": ("pack/scissor kick.fbx", [8, 17, 24, 31, 45, 60, 84], [1, 7, 14, 20, 28, 44, 56], False),
    "keeper_idle": ("pack/goalkeeper idle.fbx", None, None, True),
    "keeper_hold": ("pack/goalkeeper idle (2).fbx", None, None, True),
    "keeper_catch": ("pack/goalkeeper catch (2).fbx", [4, 13, 28], [1, 6, 14], False),
    "keeper_dive_l": ("pack/goalkeeper diving save.fbx", [19, 31, 43, 58], [1, 6, 14, 30], False),
    "keeper_dive_r": ("pack/goalkeeper diving save (2).fbx", [16, 28, 43, 58], [1, 6, 14, 30], False),
    "throw": ("pack/goalkeeper overhand throw.fbx", [22, 37, 45, 58], [1, 8, 12, 22], False),
    "celebrate": ("celebrate.fbx", None, None, True),
    # opcionales: si el archivo no está, queda la animación anterior
    "stop": ("run_to_stop.fbx", None, None, False),        # frenar (solo visual)
    "hit": ("hit.fbx", [14, 22, 40], [1, 5, 18], False),   # cuando te queman: golpe en el cuadro 5, mismo largo que antes (0,6 s)
    "lament": ("lament.fbx", None, None, True),            # el que pierde
    # paso lateral del arquero (hacia SU izquierda; hacia la derecha el juego lo reproduce al revés).
    # Es un ciclo exacto de 17 cuadros: casi sin fundido al repetir (12 cuadros borrarían el paso).
    "keeper_side": ("goalkeepersidestep.fbx", [1, 17], [1, 17], True, 2),
}

bpy.ops.wm.open_mainfile(filepath=SRC)
sc = bpy.context.scene
sc.render.fps = 30
rig = bpy.data.objects["Hero_Body.rig"]
TW = rig.matrix_world.to_3x3().normalized()
T_REST = {b.name: TW @ b.matrix_local.to_3x3().normalized() for b in rig.data.bones}  # en el mundo
T_HEAD = {b.name: rig.matrix_world @ b.head_local for b in rig.data.bones}
T_HIPS_Z = T_HEAD["mixamorig:Hips"].z
for pb in rig.pose.bones:
    pb.rotation_mode = "QUATERNION"


# hueso que "sigue" a cada uno (la cadena del cuerpo). No se usa "el primer hijo" porque el orden de
# los hijos cambia entre esqueletos: en el de Mixamo estándar el primer hijo de Spine2 es el hombro, no el cuello.
CHAIN = {"Hips": "Spine", "Spine": "Spine1", "Spine1": "Spine2", "Spine2": "Neck", "Neck": "Head",
         "LeftShoulder": "LeftArm", "LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "LeftHand": "LeftHandMiddle1",
         "RightShoulder": "RightArm", "RightArm": "RightForeArm", "RightForeArm": "RightHand",
         "RightHand": "RightHandMiddle1",
         "LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot", "LeftFoot": "LeftToeBase",
         "RightUpLeg": "RightLeg", "RightLeg": "RightFoot", "RightFoot": "RightToeBase"}


def bone_dir(heads, bones, name, rest_mats):
    """Dirección del hueso en reposo: hacia el hueso que lo sigue en la cadena del cuerpo."""
    short = name.split(":")[-1]
    nxt = CHAIN.get(short)
    kids = {c.name.split(":")[-1]: c.name for c in bones[name].children}
    if nxt is None and len(kids) == 1:
        nxt = next(iter(kids))  # dedos y puntas: tienen un solo hijo
    if nxt in kids:
        d = heads[kids[nxt]] - heads[name]
        if d.length > 1e-5:
            return d.normalized()
    return (rest_mats[name] @ Vector((0, 1, 0))).normalized()


def interp(t, xs, ys):
    for i in range(len(xs) - 1):
        if t <= xs[i + 1] or i == len(xs) - 2:
            k = (t - xs[i]) / (xs[i + 1] - xs[i])
            return ys[i] + (ys[i + 1] - ys[i]) * k
    return ys[-1]


def find_cycle(arm, a, b, lo=18, hi=40):
    """Busca el largo de un paso completo (bucle) comparando poses."""
    def pose(fr):
        sc.frame_set(fr)
        return [pb.matrix.to_quaternion() for pb in arm.pose.bones]
    start = a + 4
    p0 = pose(start)
    best, bestp = 1e9, lo
    for p in range(lo, min(hi, b - start) + 1):
        pp = pose(start + p)
        err = sum(1 - abs(q0.dot(q1)) for q0, q1 in zip(p0, pp))
        if err < best:
            best, bestp = err, p
    return start, start + bestp


def retarget(game_name, path, src_keys, dst_keys, loop, blend=12):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    arm = next(o for o in new if o.type == "ARMATURE")
    act_src = arm.animation_data.action
    a, b = [int(x) for x in act_src.frame_range]
    if isinstance(src_keys, str) and src_keys.startswith("first:"):
        src_keys = [a, min(b, a + int(src_keys.split(":")[1]))]
    if src_keys == "cycle":
        s0, s1 = find_cycle(arm, a, b)
        src_keys = [s0, s1]
        print(f"  {game_name}: ciclo encontrado {s0}-{s1}")
    if src_keys is None:
        src_keys, dst_keys = [a, b], [1, 1 + (b - a)]
    SW = arm.matrix_world.to_3x3().normalized()
    S_REST = {bn.name: SW @ bn.matrix_local.to_3x3().normalized() for bn in arm.data.bones}
    S_HEAD = {bn.name: arm.matrix_world @ bn.head_local for bn in arm.data.bones}
    s_hips_z = S_HEAD["mixamorig:Hips"].z
    if loop:
        # un bucle "sentado" (cadera baja todo el rato) se vería sentado en el aire: se rechaza
        zs = []
        for fr in range(a, b + 1, max(1, (b - a) // 12)):
            sc.frame_set(fr)
            zs.append((arm.matrix_world @ arm.pose.bones["mixamorig:Hips"].head).z)
        if sorted(zs)[len(zs) // 2] < 0.75 * s_hips_z:
            print(f"  ({os.path.basename(path)} es una animación sentada: {game_name} queda con la anterior)")
            for o in new:
                bpy.data.objects.remove(o, do_unlink=True)
            bpy.data.actions.remove(act_src)
            return False
    k_len = T_HIPS_Z / s_hips_z
    # corrección de pose de reposo (T -> A): giro mínimo que lleva la dirección del hueso nuestro a la de Mixamo
    C = {}
    for bn in rig.data.bones:
        if bn.name not in arm.data.bones:
            continue
        dt = bone_dir(T_HEAD, rig.data.bones, bn.name, T_REST)
        ds = bone_dir(S_HEAD, arm.data.bones, bn.name, S_REST)
        C[bn.name] = dt.rotation_difference(ds).to_matrix()
    # acción nueva en nuestro esqueleto (reemplaza la anterior del mismo nombre)
    old = bpy.data.actions.get(game_name)
    if old:
        for tr in list(rig.animation_data.nla_tracks):
            if tr.name == game_name:
                rig.animation_data.nla_tracks.remove(tr)
        bpy.data.actions.remove(old)
    act = bpy.data.actions.new(game_name)
    act.use_fake_user = True
    rig.animation_data_create()
    rig.animation_data.action = act
    hips0 = None
    last = dst_keys[-1]
    BLEND = blend if loop else 0  # en los bucles, los últimos cuadros se funden con el primero (sin salto al repetir)
    first_pose = {}
    for f in range(dst_keys[0], last + 1):
        sf = interp(f, dst_keys, src_keys)
        fi = int(math.floor(sf))
        sc.frame_set(fi, subframe=sf - fi)
        G = {}  # giro de cada hueso respecto de su reposo (mundo), ya corregido T->A
        for bn in rig.data.bones:
            name = bn.name
            if name in C:
                spb = arm.pose.bones[name]
                Ps = (arm.matrix_world @ spb.matrix).to_3x3().normalized()
                D = Ps @ S_REST[name].inverted()
                G[name] = D @ C[name]
            else:
                G[name] = G[bn.parent.name] if bn.parent else Matrix.Identity(3)
        for bn in rig.data.bones:
            name = bn.name
            Gp = G[bn.parent.name] if bn.parent else Matrix.Identity(3)
            M = T_REST[name]
            L = M.inverted() @ Gp.inverted() @ G[name] @ M
            pb = rig.pose.bones[name]
            qv = L.to_quaternion()
            if f == dst_keys[0]:
                first_pose[name] = qv.copy()
            elif BLEND and f > last - BLEND:
                w = (f - (last - BLEND)) / BLEND
                qv = qv.slerp(first_pose[name], w)
            pb.rotation_quaternion = qv
            pb.keyframe_insert("rotation_quaternion", frame=f)
        # cadera: solo sube y baja (el avance lo hace el juego)
        hp = arm.matrix_world @ arm.pose.bones["mixamorig:Hips"].head
        if hips0 is None:
            hips0 = hp.copy()
        delta_world = Vector((0.0, 0.0, hp.z * k_len - T_HIPS_Z))
        hpb = rig.pose.bones["mixamorig:Hips"]
        loc = T_REST["mixamorig:Hips"].inverted() @ delta_world
        if f == dst_keys[0]:
            first_pose["_loc"] = loc.copy()
        elif BLEND and f > last - BLEND:
            loc = loc.lerp(first_pose["_loc"], (f - (last - BLEND)) / BLEND)
        hpb.location = loc
        hpb.keyframe_insert("location", frame=f)
    for fc in act.fcurves if hasattr(act, "fcurves") else []:
        for kp in fc.keyframe_points:
            kp.interpolation = "LINEAR"
    tr = rig.animation_data.nla_tracks.new()
    tr.name = game_name
    tr.strips.new(game_name, dst_keys[0], act)
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.rotation_quaternion = Quaternion()
        pb.location = Vector()
    # limpiar lo importado
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.actions.remove(act_src)
    print(f"  {game_name} <- {os.path.basename(path)}  cuadros {dst_keys[0]}-{last}")
    return True


done = []
for name, entry in CLIPS.items():
    fname, sk, dk, loop = entry[:4]
    blend = entry[4] if len(entry) > 4 else 12
    path = os.path.join(MIX, fname)
    if not os.path.exists(path):
        print(f"  (falta {fname}: {name} queda con la animación anterior)")
        continue
    if retarget(name, path, sk, dk, loop, blend):
        done.append(name)
bpy.ops.wm.save_as_mainfile(filepath=OUT)
print("MIXAMO_OK", done)

"""EL 25 — Animaciones del jugador (esqueleto Mixamo) para el juego.

Uso: python3 animate_hero.py <entrada.blend> <salida.blend>

Son las MISMAS 19 animaciones del modelo anterior (mismos nombres, mismos cuadros de contacto),
pasadas al esqueleto nuevo. Así el juego no cambia: el tiro sigue saliendo en el mismo instante.
Cuando lleguen las animaciones de Mixamo, reemplazan a estas una por una.

Convención de las poses (heredada de tools/build_character.py): el personaje "viejo" mira a +Y.
El nuevo mira a -Y, así que cada rotación (x, y, z) se convierte en (-x, -y, z) y la posición igual.
"""
import math
import sys

import bpy
from mathutils import Euler, Quaternion, Vector

SRC, OUT = sys.argv[-2:]
bpy.ops.wm.open_mainfile(filepath=SRC)
bpy.context.scene.render.fps = 30
rig = bpy.data.objects["Hero_Body.rig"]
REST = {b.name: b.matrix_local.to_3x3() for b in rig.data.bones}
for pb in rig.pose.bones:
    pb.rotation_mode = "QUATERNION"
HIPS = "mixamorig:Hips"
# las distancias del modelo viejo (cadera a 0,93 m) se escalan a este cuerpo
K = (rig.matrix_world @ rig.data.bones[HIPS].head_local).z / 0.93

# hueso viejo -> [(hueso Mixamo, fracción de la rotación)]
MAP = {"hips": [("Hips", 1.0)], "spine": [("Spine", 1.0)], "chest": [("Spine1", 0.5), ("Spine2", 0.5)],
       "neck": [("Neck", 1.0)], "head": [("Head", 1.0)]}
for old, new in (("shoulder", "Shoulder"), ("upper_arm", "Arm"), ("forearm", "ForeArm"), ("hand", "Hand"),
                 ("thigh", "UpLeg"), ("shin", "Leg"), ("foot", "Foot")):
    MAP[old + ".R"] = [("Right" + new, 1.0)]
    MAP[old + ".L"] = [("Left" + new, 1.0)]

# pose relajada del cuerpo nuevo (brazos abajo), en ejes del personaje nuevo
BASE = {"LeftArm": (6, 52, 0), "RightArm": (-4, -50, 0), "LeftForeArm": (-16, 0, 0), "RightForeArm": (-14, 0, 0)}


def q(bone, deg):
    R = Euler([math.radians(a) for a in deg], "XYZ").to_matrix()
    M = REST[bone]
    return (M.inverted() @ R @ M).to_quaternion()


def mirror_pose(pose):
    """Pose espejo (derecha <-> izquierda), en ejes del modelo viejo."""
    out = {}
    for k, val in pose.items():
        if k == "_loc":
            out[k] = (-val[0], val[1], val[2])
            continue
        nk = k.replace(".R", ".TMP").replace(".L", ".R").replace(".TMP", ".L")
        x, y, z = val
        out[nk] = (x, -y, -z)
    return out


def convert(pose):
    """Pose vieja -> {hueso Mixamo: grados} en ejes del personaje nuevo."""
    full = {}
    for k, v in pose.items():
        if k == "_loc" or v is None:
            continue
        x, y, z = v
        for bone, frac in MAP[k]:
            r = (-x * frac, -y * frac, z * frac)
            full[bone] = tuple(a + b for a, b in zip(full.get(bone, (0, 0, 0)), r))
    return full


def rot(deg):
    return Euler([math.radians(x) for x in deg], "XYZ").to_matrix()


def solve(full):
    """Cada giro se aplica en los ejes del cuerpo, DESPUÉS de mover al hueso padre.
    Así, si el brazo ya bajó, doblar el codo "hacia adelante" sigue siendo hacia adelante.
    Devuelve el cuaternión local de cada hueso."""
    W = {}
    out = {}
    for bone in rig.data.bones:  # orden: padres antes que hijos
        short = bone.name.split(":")[-1]
        R = rot(full.get(short, (0, 0, 0)))
        if short in BASE:
            R = R @ rot(BASE[short])
        Wp = W[bone.parent.name] if bone.parent else rot((0, 0, 0))
        W[bone.name] = R @ Wp
        M = REST[bone.name]
        out[short] = (M.inverted() @ Wp.inverted() @ R @ Wp @ M).to_quaternion()
    return out


ALL = set()
for vals in MAP.values():
    ALL |= {b for b, _ in vals}
ALL |= set(BASE)


def make_action(name, keys, loop=True):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data_create()
    rig.animation_data.action = act
    for frame, pose in keys:
        local = solve(convert(pose))
        for b in ALL:
            pb = rig.pose.bones["mixamorig:" + b]
            pb.rotation_quaternion = local[b]
            pb.keyframe_insert("rotation_quaternion", frame=frame)
        lx, ly, lz = pose.get("_loc", (0, 0, 0))
        hips = rig.pose.bones[HIPS]
        hips.location = REST[HIPS].inverted() @ (Vector((-lx, -ly, lz)) * K)
        hips.keyframe_insert("location", frame=frame)
    tr = rig.animation_data.nla_tracks.new()
    tr.name = name
    tr.strips.new(name, int(keys[0][0]), act)
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.rotation_quaternion = Quaternion()
        pb.location = Vector()
    return act


# --- Quieto (respira, se balancea)
idle0 = {"spine": (2, 0, 0), "chest": (1, 0, 0), "head": (-3, 0, 0), "thigh.R": (2, 0, -6), "thigh.L": (-1, 0, 5),
         "shin.R": (-4, 0, 0), "shin.L": (-2, 0, 0), "_loc": (0, 0, -0.01)}
idle1 = dict(idle0, chest=(3, 0, 0), head=(-1, 0, 2), upper_arm_R=None)
idle1.pop("upper_arm_R")
idle1["_loc"] = (0.006, 0, -0.018)
make_action("idle", [(1, idle0), (31, idle1), (61, idle0)])


# --- Correr / sprint (ciclo de 2 pasos)
def run_cycle(name, frames, amp_t, amp_s, lean, bob, arm):
    h = frames // 2
    a = {"hips": (0, 0, 8), "spine": (-lean, 0, -4), "chest": (-lean * 0.4, 0, -6), "head": (lean * 0.9, 0, 6),
         "thigh.R": (amp_t, 0, 0), "shin.R": (-amp_s * 0.4, 0, 0), "foot.R": (-8, 0, 0),
         "thigh.L": (-amp_t * 0.75, 0, 0), "shin.L": (-amp_s, 0, 0), "foot.L": (18, 0, 0),
         "upper_arm.R": (-arm, 0, 0), "forearm.R": (35, 0, 0), "upper_arm.L": (arm, 0, 0), "forearm.L": (75, 0, 0),
         "_loc": (0, 0, -0.03)}
    m = {"hips": (0, 0, 0), "spine": (-lean, 0, 0), "chest": (-lean * 0.4, 0, 0), "head": (lean * 0.9, 0, 0),
         "thigh.R": (amp_t * 0.2, 0, 0), "shin.R": (-amp_s * 1.1, 0, 0), "foot.R": (10, 0, 0),
         "thigh.L": (-amp_t * 0.1, 0, 0), "shin.L": (-amp_s * 0.2, 0, 0), "foot.L": (0, 0, 0),
         "upper_arm.R": (0, 0, 0), "forearm.R": (55, 0, 0), "upper_arm.L": (0, 0, 0), "forearm.L": (55, 0, 0),
         "_loc": (0, 0, bob)}
    b = mirror_pose(a)
    m2 = mirror_pose(m)
    make_action(name, [(1, a), (1 + h // 2, m), (1 + h, b), (1 + h + h // 2, m2), (1 + frames, a)])


run_cycle("run", 20, 38, 70, 10, 0.03, 32)
run_cycle("sprint", 16, 55, 95, 18, 0.045, 50)
run_cycle("jog", 24, 26, 55, 6, 0.02, 22)

# --- Tiro potente (contacto en el cuadro 10 = 0,30 s)
ready = {"spine": (-6, 0, 0), "thigh.R": (0, 0, 0), "thigh.L": (8, 0, 0), "shin.L": (-14, 0, 0), "_loc": (0, 0, -0.03)}
wind = {"hips": (0, 0, 22), "spine": (6, 0, 10), "chest": (0, 0, 14), "thigh.R": (-48, 0, 0), "shin.R": (-100, 0, 0),
        "foot.R": (25, 0, 0), "thigh.L": (14, 0, 0), "shin.L": (-22, 0, 0), "upper_arm.L": (0, 60, 10),
        "upper_arm.R": (-30, -30, 0), "_loc": (0, 0, -0.05)}
strike = {"hips": (0, 0, -18), "spine": (-14, 0, -10), "chest": (-6, 0, -10), "thigh.R": (62, 0, 0),
          "shin.R": (-10, 0, 0), "foot.R": (-30, 0, 0), "thigh.L": (10, 0, 0), "shin.L": (-25, 0, 0),
          "upper_arm.L": (10, 70, 0), "upper_arm.R": (20, -45, 0), "_loc": (0, 0.05, -0.06)}
follow = {"hips": (0, 0, -25), "spine": (-18, 0, -12), "thigh.R": (88, 0, 0), "shin.R": (-25, 0, 0),
          "thigh.L": (6, 0, 0), "shin.L": (-20, 0, 0), "upper_arm.L": (20, 55, 0), "upper_arm.R": (25, -40, 0),
          "_loc": (0, 0.12, -0.04)}
make_action("shoot", [(1, ready), (6, wind), (10, strike), (16, follow), (26, ready)], loop=False)

# --- Pase (interior del pie, contacto en cuadro 7)
pwind = {"hips": (0, 0, 10), "thigh.R": (-28, 0, -20), "shin.R": (-40, 0, 0), "foot.R": (0, 0, -40),
         "thigh.L": (8, 0, 0), "shin.L": (-16, 0, 0), "upper_arm.L": (0, 30, 0), "_loc": (0, 0, -0.04)}
pstrike = {"hips": (0, 0, -6), "thigh.R": (28, 0, -28), "shin.R": (-12, 0, 0), "foot.R": (0, 0, -45),
           "thigh.L": (8, 0, 0), "shin.L": (-18, 0, 0), "upper_arm.L": (0, 35, 0), "upper_arm.R": (0, -20, 0),
           "_loc": (0, 0.03, -0.04)}
make_action("pass", [(1, ready), (4, pwind), (7, pstrike), (12, ready)], loop=False)

# --- Volea (pierna alta, contacto en cuadro 9)
vstrike = dict(strike, **{"thigh.R": (92, 0, -10), "shin.R": (-5, 0, 0), "spine": (12, 0, -8), "_loc": (0, 0.03, -0.02)})
make_action("volley", [(1, ready), (5, wind), (9, vstrike), (15, follow), (24, ready)], loop=False)

# --- Cabezazo (salto, contacto en cuadro 9)
hpre = {"spine": (10, 0, 0), "chest": (12, 0, 0), "head": (14, 0, 0), "thigh.R": (20, 0, 0), "thigh.L": (20, 0, 0),
        "shin.R": (-45, 0, 0), "shin.L": (-45, 0, 0), "upper_arm.R": (0, -50, 0), "upper_arm.L": (0, 50, 0),
        "_loc": (0, 0, -0.12)}
hup = {"spine": (14, 0, 0), "chest": (14, 0, 0), "head": (20, 0, 0), "thigh.R": (10, 0, 0), "thigh.L": (-5, 0, 0),
       "shin.R": (-50, 0, 0), "shin.L": (-30, 0, 0), "upper_arm.R": (-20, -70, 0), "upper_arm.L": (-20, 70, 0),
       "_loc": (0, 0, 0.32)}
hhit = {"spine": (-16, 0, 0), "chest": (-14, 0, 0), "head": (-28, 0, 0), "thigh.R": (25, 0, 0), "thigh.L": (12, 0, 0),
        "shin.R": (-40, 0, 0), "shin.L": (-35, 0, 0), "upper_arm.R": (10, -60, 0), "upper_arm.L": (10, 60, 0),
        "_loc": (0, 0.05, 0.36)}
make_action("header", [(1, ready), (4, hpre), (7, hup), (9, hhit), (14, dict(hhit, _loc=(0, 0.08, 0.1))),
                       (20, ready)], loop=False)

# --- Chilena (rotación de espaldas, contacto en cuadro 14)
c0 = {"spine": (-5, 0, 0), "thigh.R": (10, 0, 0), "thigh.L": (10, 0, 0), "shin.R": (-40, 0, 0), "shin.L": (-40, 0, 0),
      "_loc": (0, 0, -0.1)}
c1 = {"hips": (-55, 0, 0), "spine": (-10, 0, 0), "thigh.L": (80, 0, 0), "shin.L": (-60, 0, 0), "thigh.R": (20, 0, 0),
      "shin.R": (-30, 0, 0), "upper_arm.R": (0, -80, 0), "upper_arm.L": (0, 80, 0), "_loc": (0, -0.05, 0.55)}
c2 = {"hips": (-82, 0, 0), "spine": (-12, 0, 0), "head": (20, 0, 0), "thigh.L": (20, 0, 0), "shin.L": (-80, 0, 0),
      "thigh.R": (120, 0, 0), "shin.R": (-5, 0, 0), "upper_arm.R": (40, -85, 0), "upper_arm.L": (40, 85, 0),
      "_loc": (0, -0.12, 0.72)}
c3 = {"hips": (-100, 0, 0), "spine": (-5, 0, 0), "head": (25, 0, 0), "thigh.L": (60, 0, 0), "shin.L": (-40, 0, 0),
      "thigh.R": (60, 0, 0), "shin.R": (-30, 0, 0), "upper_arm.R": (60, -70, 0), "upper_arm.L": (60, 70, 0),
      "_loc": (0, -0.3, 0.42)}
cland = {"hips": (-88, 0, 0), "spine": (10, 0, 0), "head": (35, 0, 0), "thigh.L": (85, 0, 0), "thigh.R": (80, 0, 0),
         "shin.L": (-10, 0, 0), "shin.R": (-10, 0, 0), "upper_arm.R": (-30, -40, 0), "upper_arm.L": (-30, 40, 0),
         "_loc": (0, -0.45, -0.72)}
make_action("bicycle", [(1, c0), (7, c1), (14, c2), (20, c3), (28, cland), (44, cland), (56, ready)], loop=False)

# --- Regate (finta/bicicleta: la pierna derecha pasa sobre la pelota)
d0 = {"thigh.R": (5, 0, 0), "shin.R": (-10, 0, 0), "thigh.L": (5, 0, 0), "shin.L": (-15, 0, 0), "_loc": (0, 0, -0.04)}
d1 = {"hips": (0, 0, 20), "thigh.R": (35, 0, 25), "shin.R": (-55, 0, 0), "thigh.L": (5, 0, 0), "shin.L": (-25, 0, 0),
      "spine": (0, 12, -10), "upper_arm.L": (0, 40, 0), "_loc": (0.05, 0, -0.06)}
d2 = {"hips": (0, 0, -15), "thigh.R": (20, 0, -15), "shin.R": (-35, 0, 0), "thigh.L": (-10, 0, 0),
      "shin.L": (-30, 0, 0), "spine": (0, -14, 10), "upper_arm.R": (0, -45, 0), "_loc": (-0.08, 0, -0.08)}
make_action("skill", [(1, d0), (5, d1), (10, d2), (16, d0)], loop=False)

# --- Arquero: espera, estiradas, atrapada, lanzamiento
kready = {"spine": (-22, 0, 0), "chest": (-8, 0, 0), "head": (18, 0, 0), "thigh.R": (35, 0, -14),
          "thigh.L": (35, 0, 14), "shin.R": (-60, 0, 0), "shin.L": (-60, 0, 0), "foot.R": (25, 0, 0),
          "foot.L": (25, 0, 0), "upper_arm.R": (40, -30, 0), "upper_arm.L": (40, 30, 0), "forearm.R": (40, 0, 0),
          "forearm.L": (40, 0, 0), "_loc": (0, -0.05, -0.17)}
kready2 = dict(kready, _loc=(0, -0.05, -0.15), head=(16, 0, 3))
make_action("keeper_idle", [(1, kready), (21, kready2), (41, kready)])

dive_r = {"hips": (0, 75, 0), "spine": (0, 10, 0), "head": (0, -10, 0), "thigh.R": (5, 0, 0), "thigh.L": (0, 0, 35),
          "shin.L": (-30, 0, 0), "upper_arm.R": (0, -165, 0), "upper_arm.L": (0, 150, 0), "forearm.R": (0, 0, 0),
          "forearm.L": (0, 0, 0), "_loc": (0.15, 0, 0.05)}
dive_r_land = dict(dive_r, hips=(0, 88, 0), _loc=(0.3, 0, -0.68))  # el desplazamiento lo hace la física
make_action("keeper_dive_r", [(1, kready), (6, dive_r), (14, dive_r_land), (30, dive_r_land)], loop=False)
make_action("keeper_dive_l", [(1, kready), (6, mirror_pose(dive_r)), (14, mirror_pose(dive_r_land)),
                              (30, mirror_pose(dive_r_land))], loop=False)
hold = {"spine": (-12, 0, 0), "upper_arm.R": (55, 25, 0), "upper_arm.L": (55, -25, 0), "forearm.R": (95, 0, 0),
        "forearm.L": (95, 0, 0), "thigh.R": (10, 0, 0), "thigh.L": (10, 0, 0), "shin.R": (-18, 0, 0),
        "shin.L": (-18, 0, 0), "_loc": (0, 0, -0.04)}
make_action("keeper_catch", [(1, kready), (6, hold), (14, hold)], loop=False)
make_action("keeper_hold", [(1, hold), (31, dict(hold, _loc=(0, 0, -0.035))), (61, hold)])
t0 = {"spine": (10, 0, 30), "chest": (6, 0, 20), "upper_arm.R": (-150, -10, 0), "forearm.R": (60, 0, 0),
      "upper_arm.L": (40, 40, 0), "thigh.L": (25, 0, 0), "shin.L": (-10, 0, 0), "thigh.R": (-15, 0, 0),
      "shin.R": (-25, 0, 0), "_loc": (0, -0.08, -0.03)}
t1 = {"spine": (-18, 0, -25), "chest": (-10, 0, -15), "upper_arm.R": (20, -15, 0), "forearm.R": (10, 0, 0),
      "upper_arm.L": (-10, 50, 0), "thigh.L": (30, 0, 0), "shin.L": (-25, 0, 0), "thigh.R": (-20, 0, 0),
      "shin.R": (-35, 0, 0), "_loc": (0, 0.12, -0.06)}
make_action("throw", [(1, hold), (8, t0), (12, t1), (22, ready)], loop=False)

# --- Celebrar, lamentar, ser quemado
cel0 = {"upper_arm.R": (0, -160, 0), "upper_arm.L": (0, 160, 0), "forearm.R": (0, 0, 0), "forearm.L": (0, 0, 0),
        "head": (-15, 0, 0), "spine": (6, 0, 0), "_loc": (0, 0, 0.0)}
cel1 = dict(cel0, thigh_R=None)
cel1.pop("thigh_R")
cel1.update({"thigh.R": (40, 0, 0), "shin.R": (-80, 0, 0), "_loc": (0, 0, 0.22), "head": (-25, 0, 0)})
make_action("celebrate", [(1, cel0), (8, cel1), (16, cel0)])
lam = {"spine": (-25, 0, 0), "head": (30, 0, 0), "upper_arm.R": (-20, -60, 0), "upper_arm.L": (-20, 60, 0),
       "forearm.R": (130, 0, 0), "forearm.L": (130, 0, 0), "_loc": (0, 0, -0.03)}
make_action("lament", [(1, lam), (30, dict(lam, head=(38, 0, 8))), (60, lam)])
hit = {"spine": (25, 0, 10), "head": (-30, 0, 0), "upper_arm.R": (-60, -70, 0), "upper_arm.L": (-60, 70, 0),
       "thigh.R": (-20, 0, 0), "thigh.L": (25, 0, 0), "shin.L": (-40, 0, 0), "_loc": (0, -0.15, -0.05)}
make_action("hit", [(1, ready), (5, hit), (18, ready)], loop=False)


rig.animation_data.action = bpy.data.actions.get("pose_ready")
bpy.ops.wm.save_as_mainfile(filepath=OUT)
print("ANIM_OK", sorted(a.name for a in bpy.data.actions))

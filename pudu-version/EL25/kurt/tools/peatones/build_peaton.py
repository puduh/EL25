"""EL 25 — [mixto-kurt] Gente del barrio para la cancha Calle (peatones), con MPFB 2 (MakeHuman, assets CC0).

Uso:  python3 build_peaton.py <peatones.json> <id> <salida.glb>

Hace en un solo paso lo que para los jugadores son varios scripts (kurt-version tools/hero/):
 1. Cuerpo de MakeHuman con sus proporciones (niño, mamá, abuela...) y esqueleto "mixamo" (mismos huesos que los
    jugadores).
 2. Piel, ojos, cejas, pestañas, pelo, ropa y zapatos de la biblioteca CC0.
 3. Tres animaciones hechas a mano (como animate_hero.py de los jugadores): "idle" (respira), "walk" (camina
    tranquilo) y "phone" (esperando la micro, mirando el celular).
 4. Exporta el GLB con las texturas achicadas (512 px; la piel 1024) para que pese poco.
Los colores de la ropa y del pelo los pone el juego (escenas/pruebas/peatones/peatones.gd), no este script.
"""
import json
import math
import sys

import bpy  # noqa: I001  (bpy primero: habilita addon_utils)
import addon_utils
from mathutils import Euler, Quaternion, Vector

MOD = "bl_ext.user_default.mpfb"
if MOD not in bpy.context.preferences.addons:
    addon_utils.enable(MOD, default_set=True)

from bl_ext.user_default.mpfb.services.humanservice import HumanService  # noqa: E402
from bl_ext.user_default.mpfb.services.locationservice import LocationService  # noqa: E402
from bl_ext.user_default.mpfb.services.exportservice import ExportService  # noqa: E402

CFG_PATH, PID, OUT = sys.argv[-3:]
CFG = json.load(open(CFG_PATH))[PID]
DATA = LocationService.get_user_data()
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.render.fps = 30

# ---------------------------------------------------------------- 1 y 2: cuerpo, esqueleto, piel, pelo y ropa
macros = {"cupsize": 0.5, "firmness": 0.5}
macros.update(CFG["macros"])
human = HumanService.create_human(macro_detail_dict=macros, detailed_helpers=True, extra_vertex_groups=True)
human.name = "Hero_Body"
HumanService.add_builtin_rig(human, "mixamo")
HumanService.set_character_skin(f"{DATA}/skins/{CFG['skin']}/{CFG['skin']}.mhmat", human, skin_type="GAMEENGINE")


def add(rel, kind):
    return HumanService.add_mhclo_asset(f"{DATA}/{rel}", human, asset_type=kind, subdiv_levels=0, material_type="MAKESKIN")


add("eyes/low-poly/low-poly.mhclo", "Eyes")
add(f"eyebrows/{CFG['eyebrows']}/{CFG['eyebrows']}.mhclo", "Eyebrows")
add("eyelashes/eyelashes01/eyelashes01.mhclo", "Eyelashes")
add(f"hair/{CFG['hair']}/{CFG['hair']}.mhclo", "Hair")
for c in CFG["clothes"]:
    add(f"clothes/{c}/{c}.mhclo", "Clothes")
add(f"clothes/{CFG['shoes']}/{CFG['shoes']}.mhclo", "Clothes")

rig = bpy.data.objects["Hero_Body.rig"]

# ---------------------------------------------------------------- 3: animaciones (mismo sistema que animate_hero.py)
REST = {b.name: b.matrix_local.to_3x3() for b in rig.data.bones}
for pb in rig.pose.bones:
    pb.rotation_mode = "QUATERNION"
HIPS = "mixamorig:Hips"
K = (rig.matrix_world @ rig.data.bones[HIPS].head_local).z / 0.93
MAP = {"hips": [("Hips", 1.0)], "spine": [("Spine", 1.0)], "chest": [("Spine1", 0.5), ("Spine2", 0.5)],
       "neck": [("Neck", 1.0)], "head": [("Head", 1.0)]}
for old, new in (("shoulder", "Shoulder"), ("upper_arm", "Arm"), ("forearm", "ForeArm"), ("hand", "Hand"),
                 ("thigh", "UpLeg"), ("shin", "Leg"), ("foot", "Foot")):
    MAP[old + ".R"] = [("Right" + new, 1.0)]
    MAP[old + ".L"] = [("Left" + new, 1.0)]
BASE = {"LeftArm": (6, 60, 0), "RightArm": (-4, -58, 0), "LeftForeArm": (30, 0, 0), "RightForeArm": (30, 0, 0)}  # codos casi rectos


def rot(deg):
    return Euler([math.radians(x) for x in deg], "XYZ").to_matrix()


def mirror_pose(pose):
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
    full = {}
    for k, v in pose.items():
        if k == "_loc" or v is None:
            continue
        x, y, z = v
        for bone, frac in MAP[k]:
            r = (-x * frac, -y * frac, z * frac)
            full[bone] = tuple(a + b for a, b in zip(full.get(bone, (0, 0, 0)), r))
    return full


def solve(full):
    W, out = {}, {}
    for bone in rig.data.bones:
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


def make_action(name, keys):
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


# quieto: respira y pasa el peso de un pie al otro (2 s)
idle0 = {"spine": (2, 0, 0), "chest": (1, 0, 0), "head": (-3, 0, 0), "thigh.R": (2, 0, -5), "thigh.L": (-1, 0, 4),
         "shin.R": (-4, 0, 0), "shin.L": (-2, 0, 0), "_loc": (0, 0, -0.01)}
idle1 = dict(idle0, chest=(3, 0, 0), head=(-1, 0, 3))
idle1["_loc"] = (0.008, 0, -0.016)
make_action("idle", [(1, idle0), (31, idle1), (61, idle0)])

# caminar tranquilo: ciclo de 2 pasos en 1,1 s (un paso ~0,65 m a 1,2 m/s en un adulto)
FR = 34
h = FR // 2
a = {"hips": (0, 0, 5), "spine": (-2, 0, -3), "chest": (0, 0, -4), "head": (2, 0, 4),
     "thigh.R": (24, 0, 0), "shin.R": (-6, 0, 0), "foot.R": (-10, 0, 0),
     "thigh.L": (-16, 0, 0), "shin.L": (-14, 0, 0), "foot.L": (14, 0, 0),
     "upper_arm.R": (-14, 0, 0), "forearm.R": (12, 0, 0), "upper_arm.L": (16, 0, 0), "forearm.L": (22, 0, 0),
     "_loc": (0, 0, -0.012)}
m = {"hips": (0, 0, 0), "spine": (-2, 0, 0), "chest": (0, 0, 0), "head": (2, 0, 0),
     "thigh.R": (2, 0, 0), "shin.R": (-38, 0, 0), "foot.R": (8, 0, 0),
     "thigh.L": (2, 0, 0), "shin.L": (-4, 0, 0), "foot.L": (0, 0, 0),
     "upper_arm.R": (0, 0, 0), "forearm.R": (14, 0, 0), "upper_arm.L": (0, 0, 0), "forearm.L": (14, 0, 0),
     "_loc": (0, 0, 0.008)}
make_action("walk", [(1, a), (1 + h // 2, m), (1 + h, mirror_pose(a)), (1 + h + h // 2, mirror_pose(m)), (1 + FR, a)])

# esperando la micro: mira el celular (mano derecha arriba, cabeza abajo), se mueve un poco (3 s)
ph0 = dict(idle0, head=(-18, 0, 0), neck=(-6, 0, 0), **{"upper_arm.R": (28, 0, 14), "forearm.R": (68, 0, 0),
                                                        "hand.R": (-20, 0, 0)})
ph1 = dict(ph0, head=(-14, 0, 4), **{"forearm.R": (62, 0, 0)})
ph1["_loc"] = (0.006, 0, -0.016)
make_action("phone", [(1, ph0), (46, ph1), (91, ph0)])

# ---------------------------------------------------------------- 4: exportar
ExportService.bake_modifiers_remove_helpers(human, bake_masks=True, bake_subdiv=False, remove_helpers=True)
rig.name = "Hero_Rig"
human.name = "Hero_Body"
for o in bpy.data.objects:
    if o.type == "MESH" and o.name.startswith("Hero_Body."):
        o.name = "Hero_" + o.name.split(".", 1)[1]
for o in bpy.data.objects:
    if o.type == "MESH" and o.data.shape_keys:
        bpy.context.view_layer.objects.active = o
        for x in bpy.data.objects:
            x.select_set(x == o)
        bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
# menos triángulos (los peatones se ven de lejos): ~1/3, menos ojos y cejas que ya son livianos
for o in list(bpy.data.objects):
    if o.type == "MESH" and len(o.data.polygons) > 1500:
        dm = o.modifiers.new("Menos", "DECIMATE")
        dm.ratio = 0.35
        bpy.context.view_layer.objects.active = o
        for x in bpy.data.objects:
            x.select_set(x == o)
        bpy.ops.object.modifier_apply(modifier=dm.name)
for img in bpy.data.images:
    if img.size[0] > 0:
        lado = 1024 if "skin" in img.name.lower() or "body" in img.name.lower() else 512
        if img.size[0] > lado:
            img.scale(lado, int(img.size[1] * lado / img.size[0]))
tris = 0
for o in bpy.data.objects:
    if o.type == "MESH":
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
for o in bpy.data.objects:
    o.select_set(o.type in ("MESH", "ARMATURE"))
bpy.context.view_layer.objects.active = rig
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_skins=True,
                          export_animations=True, export_apply=False, export_yup=True,
                          export_image_format="AUTO", export_animation_mode="NLA_TRACKS",
                          export_force_sampling=True, export_frame_step=1)
print("PEATON_OK", PID, OUT, "triangulos", tris, [o.name for o in bpy.data.objects if o.type == "MESH"])

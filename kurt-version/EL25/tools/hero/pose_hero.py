"""EL 25 — Poses fijas del héroe (mientras llegan las animaciones de Mixamo).

Uso: python3 pose_hero.py <entrada.blend> <salida.blend>
Crea las acciones "pose_ready" y "pose_kick" (1 cuadro cada una). Godot las ve como animaciones.
Ejes: el personaje mira hacia -Y; su izquierda es +X. Rotaciones en grados XYZ del mundo:
  X negativo en una pierna = adelante; Y positivo en el brazo izquierdo = bajarlo.
"""
import math
import sys

import bpy
from mathutils import Euler

SRC, OUT = sys.argv[-2:]
bpy.ops.wm.open_mainfile(filepath=SRC)
rig = bpy.data.objects["Hero_Body.rig"]
REST = {b.name: b.matrix_local.to_3x3() for b in rig.data.bones}
for pb in rig.pose.bones:
    pb.rotation_mode = "QUATERNION"


def q(bone, deg):
    R = Euler([math.radians(a) for a in deg], "XYZ").to_matrix()
    M = REST[bone]
    return (M.inverted() @ R @ M).to_quaternion()


def pose_action(name, pose):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data_create()
    rig.animation_data.action = act
    for pb in rig.pose.bones:
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
    for bone, rot in pose.items():
        if bone == "_hips_loc":
            pb = rig.pose.bones["mixamorig:Hips"]
            pb.location = REST["mixamorig:Hips"].inverted() @ __import__("mathutils").Vector(rot)
            pb.keyframe_insert("location", frame=1)
            continue
        pb = rig.pose.bones["mixamorig:" + bone]
        pb.rotation_quaternion = q("mixamorig:" + bone, rot)
    for pb in rig.pose.bones:
        pb.keyframe_insert("rotation_quaternion", frame=1)
    tr = rig.animation_data.nla_tracks.new()
    tr.name = name
    tr.strips.new(name, 1, act)
    rig.animation_data.action = None


ARMS_DOWN = {"LeftArm": (0, 32, 0), "RightArm": (0, -32, 0), "LeftForeArm": (-12, 0, 0), "RightForeArm": (-12, 0, 0)}

pose_action("pose_ready", {
    **ARMS_DOWN,
    "LeftArm": (6, 52, 0), "RightArm": (-4, -50, 0),
    "LeftForeArm": (-18, 0, 0), "RightForeArm": (-14, 0, 0),
    "Spine": (-4, 0, 6), "Spine1": (-3, 0, 4), "Head": (4, 0, -8),
    "LeftUpLeg": (-8, 0, -4), "LeftLeg": (16, 0, 0), "LeftFoot": (-6, 0, 0),
    "RightUpLeg": (6, 0, 6), "RightLeg": (12, 0, 0),
    "_hips_loc": (0, 0, -0.03),
})
pose_action("pose_kick", {
    "Hips": (0, 0, -18), "Spine": (6, 0, 10), "Spine1": (4, 0, 8), "Head": (-8, 0, -10),
    "LeftArm": (-25, 10, -30), "LeftForeArm": (-30, 0, 0),
    "RightArm": (30, -15, 20), "RightForeArm": (-25, 0, 0),
    "RightUpLeg": (38, 0, 0), "RightLeg": (70, 0, 0), "RightFoot": (-20, 0, 0),
    "LeftUpLeg": (-18, 0, 0), "LeftLeg": (22, 0, 0), "LeftFoot": (-4, 0, 0),
    "_hips_loc": (0, 0, -0.05),
})
# deja el modelo en la pose "lista" para las vistas previas
rig.animation_data.action = bpy.data.actions["pose_ready"]
bpy.ops.wm.save_as_mainfile(filepath=OUT)
print("POSE_OK")

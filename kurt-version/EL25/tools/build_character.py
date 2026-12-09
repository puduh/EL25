"""EL 25 — Construye el personaje base en Blender (estilo PS2) y lo exporta a glTF.

Ejecutar:  python3 build_character.py <carpeta_texturas> <salida.glb>

Qué hace (como para 10 años):
  1. Dibuja un "esqueleto de alambre" con grosores y Blender lo convierte en un cuerpo (Skin modifier).
  2. Pinta cada zona del cuerpo con su material: camiseta, short, piel, calcetas, zapatillas.
  3. Agrega cabeza con cara pintada y 4 peinados (uno visible a la vez, se elige en Godot).
  4. Crea los huesos (Armature) y los une al cuerpo.
  5. Anima los huesos: quieto, correr, sprint, tiros, cabezazo, chilena, arquero, lanzar, celebrar...
  6. Exporta todo a un archivo .glb que Godot entiende.

Convenciones: Blender Z arriba; el personaje MIRA HACIA +Y (en Godot queda mirando -Z,
que es el "adelante" de look_at). Su derecha es +X. Huesos .R en +X, .L en -X.
"""
import math
import sys
from pathlib import Path

import bpy  # noqa: E402  (bpy debe importarse antes que bmesh)
import bmesh
from mathutils import Euler, Matrix, Quaternion, Vector

TEX = Path(sys.argv[-2]).resolve()
OUT = Path(sys.argv[-1]).resolve()
FPS = 30

# ------------------------------------------------------------------ escena limpia
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = FPS


def deselect_all():
    for o in bpy.context.view_layer.objects:
        o.select_set(False)


def activate(obj):
    deselect_all()
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


# ------------------------------------------------------------------ 1. cuerpo con Skin modifier
# (nombre, posición, radio x, radio y)
V = {
    "pelvis": ((0.0, 0.0, 0.97), 0.165, 0.115),
    "spine": ((0.0, 0.0, 1.13), 0.150, 0.108),
    "chest": ((0.0, 0.018, 1.31), 0.222, 0.132),
    "neck": ((0.0, 0.0, 1.49), 0.070, 0.068),
    "neck_top": ((0.0, 0.008, 1.545), 0.062, 0.062),
    "shoulder.R": ((0.24, 0.0, 1.425), 0.09, 0.084),
    "bicep.R": ((0.282, 0.0, 1.30), 0.068, 0.066),
    "elbow.R": ((0.305, -0.01, 1.16), 0.054, 0.054),
    "forearm_mid.R": ((0.325, 0.01, 1.05), 0.057, 0.052),
    "wrist.R": ((0.345, 0.02, 0.93), 0.042, 0.036),
    "hand.R": ((0.36, 0.035, 0.83), 0.056, 0.030),
    "hip.R": ((0.105, 0.0, 0.915), 0.098, 0.098),
    "thigh_mid.R": ((0.110, 0.012, 0.73), 0.096, 0.100),
    "knee.R": ((0.112, 0.014, 0.52), 0.066, 0.068),
    "calf.R": ((0.114, -0.012, 0.36), 0.072, 0.078),
    "ankle.R": ((0.116, -0.005, 0.105), 0.048, 0.050),
    "heel.R": ((0.116, -0.06, 0.05), 0.046, 0.044),
    "toe.R": ((0.128, 0.185, 0.042), 0.058, 0.040),
}
for k in list(V):
    if k.endswith(".R"):
        (x, y, z), rx, ry = V[k]
        V[k[:-2] + ".L"] = ((-x, y, z), rx, ry)

EDGES = [
    ("pelvis", "spine"), ("spine", "chest"), ("chest", "neck"), ("neck", "neck_top"),
    ("chest", "shoulder.R"), ("shoulder.R", "bicep.R"), ("bicep.R", "elbow.R"), ("elbow.R", "forearm_mid.R"),
    ("forearm_mid.R", "wrist.R"), ("wrist.R", "hand.R"),
    ("chest", "shoulder.L"), ("shoulder.L", "bicep.L"), ("bicep.L", "elbow.L"), ("elbow.L", "forearm_mid.L"),
    ("forearm_mid.L", "wrist.L"), ("wrist.L", "hand.L"),
    ("pelvis", "hip.R"), ("hip.R", "thigh_mid.R"), ("thigh_mid.R", "knee.R"), ("knee.R", "calf.R"),
    ("calf.R", "ankle.R"), ("ankle.R", "toe.R"), ("ankle.R", "heel.R"),
    ("pelvis", "hip.L"), ("hip.L", "thigh_mid.L"), ("thigh_mid.L", "knee.L"), ("knee.L", "calf.L"),
    ("calf.L", "ankle.L"), ("ankle.L", "toe.L"), ("ankle.L", "heel.L"),
]
names = list(V)
mesh = bpy.data.meshes.new("BodyMesh")
mesh.from_pydata([V[n][0] for n in names], [(names.index(a), names.index(b)) for a, b in EDGES], [])
body = bpy.data.objects.new("Body", mesh)
scene.collection.objects.link(body)
activate(body)
skin = body.modifiers.new("Skin", "SKIN")
skin.branch_smoothing = 0.6
for i, n in enumerate(names):
    sv = mesh.skin_vertices[0].data[i]
    sv.radius = (V[n][1], V[n][2])
    sv.use_root = n == "pelvis"
sub = body.modifiers.new("Sub", "SUBSURF")
sub.levels = 1
sub.render_levels = 1
bpy.ops.object.modifier_apply(modifier="Skin")
bpy.ops.object.modifier_apply(modifier="Sub")
bpy.ops.object.shade_smooth()


# ------------------------------------------------------------------ 2. materiales por zona
def make_mat(name, color=(1, 1, 1, 1), tex=None, rough=0.85):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = rough
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.25
    if tex:
        img = bpy.data.images.load(str(TEX / tex))
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = img
        nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
    return m


MATS = {
    "Shirt": make_mat("Shirt", tex="shirt_0.png"),
    "Shorts": make_mat("Shorts", tex="shorts_0.png"),
    "Skin": make_mat("Skin", (0.80, 0.52, 0.38, 1)),
    "Socks": make_mat("Socks", (0.93, 0.93, 0.92, 1)),
    "Shoes": make_mat("Shoes", tex="shoe.png", rough=0.6),
}
for m in MATS.values():
    mesh.materials.append(m)
MI = {n: i for i, n in enumerate(MATS)}

bm = bmesh.new()
bm.from_mesh(mesh)
uv_layer = bm.loops.layers.uv.new("UVMap")


def zone(c):
    """Decide la zona de ropa según el centro de la cara."""
    x, y, z = c
    ax = abs(x)
    if z < 0.14:
        return "Shoes"
    if z < 0.225 and ax > 0.05:
        return "Socks"
    is_arm = ax > 0.20 and z > 0.80
    if is_arm:
        return "Shirt" if z > 1.255 else "Skin"
    if z > 1.49:
        return "Skin"  # cuello
    if z > 0.925:
        return "Shirt"
    if z > 0.495:
        return "Shorts"
    return "Skin"


for f in bm.faces:
    f.material_index = MI[zone(f.calc_center_median())]

# ropa holgada: empuja hacia afuera los vértices de short y camiseta (estilo callejero)
axis_pts = {
    "torso": (Vector((0, 0.0, 0)), None),
}
for v in bm.verts:
    mats = {MATS_k for MATS_k in (list(MATS)[f.material_index] for f in v.link_faces)}
    x, y, z = v.co
    if "Shorts" in mats and z < 0.93:
        cx = 0.11 if x > 0 else -0.11
        d = Vector((x - cx, y, 0))
        v.co.x = cx + d.x * 1.16
        v.co.y = d.y * 1.16
    elif "Shirt" in mats and abs(x) < 0.22 and z < 1.45:
        v.co.x *= 1.05
        v.co.y *= 1.06

# UV cilíndricas (u = 0.5 en la espalda); v según altura de cada prenda
RANGES = {"Shirt": (0.90, 1.53), "Shorts": (0.47, 0.97), "Skin": (0.0, 1.6), "Socks": (0.1, 0.25), "Shoes": (0.0, 0.16)}
for f in bm.faces:
    mname = list(MATS)[f.material_index]
    z0, z1 = RANGES[mname]
    cu = None
    for loop in f.loops:
        x, y, z = loop.vert.co
        if mname == "Shoes":
            u = 0.5 + 0.5 * max(-1, min(1, y / 0.18))
            v = max(0, min(1, z / 0.16))
        else:
            px = x
            if mname == "Shorts":
                px = x - (0.105 if f.calc_center_median().x > 0 else -0.105)
            u = 0.5 + math.atan2(px, -y) / math.tau
            v = (z - z0) / (z1 - z0)
        # evita que una cara cruce la costura (u 0/1)
        if cu is None:
            cu = u
        elif abs(u - cu) > 0.5:
            u += 1 if u < cu else -1
        loop[uv_layer].uv = (u, v)
bm.to_mesh(mesh)
bm.free()

# ------------------------------------------------------------------ 3. cabeza, cara y peinados
HEAD_C = Vector((0.0, 0.014, 1.655))
HEAD_R = Vector((0.106, 0.120, 0.132))


def uv_sphere(name, seg, rings, center, radii, keep=None, mat=None, uv_mode="head"):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    if keep:  # keep() recibe coordenadas normalizadas (esfera de radio 1)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not keep(v.co)], context="VERTS")
    for v in bm.verts:
        v.co = Vector((v.co.x * radii.x, v.co.y * radii.y, v.co.z * radii.z))
    for v in bm.verts:
        v.co += center
    uvl = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        cu = None
        for loop in f.loops:
            d = loop.vert.co - center
            u = 0.5 + math.atan2(d.x, d.y) / math.tau  # frente (+Y) en u = 0.5
            v = 0.5 + 0.5 * max(-1.0, min(1.0, d.z / radii.z))
            if cu is None:
                cu = u
            elif abs(u - cu) > 0.5:
                u += 1 if u < cu else -1
            loop[uvl].uv = (u, v)
    me = bpy.data.meshes.new(name + "Mesh")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    if mat:
        me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = True
    return ob


face_mat = make_mat("Face", tex="face_0.png", rough=0.8)
head = uv_sphere("Head", 18, 12, HEAD_C, HEAD_R, mat=face_mat)
# mandíbula y mentón: estrecha la parte baja y adelanta el mentón
for v in head.data.vertices:
    d = v.co - HEAD_C
    if d.z < 0:
        t = -d.z / HEAD_R.z
        v.co.x = HEAD_C.x + d.x * (1 - 0.28 * t)
        if d.y > 0:
            v.co.y = HEAD_C.y + d.y * (1 - 0.05 * t)
    if d.y > 0.07 and abs(d.x) < 0.03 and -0.04 < d.z < 0.02:  # nariz
        v.co.y += 0.018

hair_mat = make_mat("Hair", (0.06, 0.045, 0.035, 1), tex="hair_noise.png", rough=0.9)
hair_short = uv_sphere(
    "Hair_Short", 18, 12, HEAD_C + Vector((0, -0.006, 0.012)), HEAD_R * 1.07,
    keep=lambda c: c.z > 0.25 - 0.9 * max(0.0, -c.y) and not (c.y > 0.55 and c.z < 0.55), mat=hair_mat)
hair_afro = uv_sphere(
    "Hair_Afro", 16, 10, HEAD_C + Vector((0, -0.02, 0.05)), Vector((0.15, 0.155, 0.14)),
    keep=lambda c: c.z > -0.25 and not (c.y > 0.45 and c.z < 0.45), mat=hair_mat)
hair_buzz = uv_sphere(
    "Hair_Buzz", 18, 12, HEAD_C + Vector((0, -0.003, 0.004)), HEAD_R * 1.02,
    keep=lambda c: c.z > 0.05 - 0.8 * max(0.0, -c.y) and not (c.y > 0.5 and c.z < 0.62), mat=hair_mat)
cap_mat = make_mat("Cap", (0.75, 0.1, 0.1, 1), rough=0.7)
hair_cap = uv_sphere(
    "Hair_Cap", 18, 10, HEAD_C + Vector((0, -0.004, 0.02)), HEAD_R * 1.09,
    keep=lambda c: c.z > 0.22, mat=cap_mat)
# visera de la gorra hacia atrás (estilo calle)
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
for v in bm.verts:
    v.co = Vector((v.co.x * 0.16, v.co.y * 0.11, v.co.z * 0.012)) + Vector((0, -0.165, 0.0))
bmesh.ops.rotate(bm, verts=bm.verts, cent=Vector((0, -0.1, 0)), matrix=Matrix.Rotation(math.radians(-12), 3, "X"))
for v in bm.verts:
    v.co += HEAD_C + Vector((0, 0, 0.055))
bm.verts.ensure_lookup_table()
uvl = bm.loops.layers.uv.new("UVMap")
tmp = bpy.data.meshes.new("Brim")
bm.to_mesh(tmp)
bm.free()
bm = bmesh.new()
bm.from_mesh(hair_cap.data)
bm.from_mesh(tmp)
bm.to_mesh(hair_cap.data)
bm.free()
bpy.data.meshes.remove(tmp)

# ------------------------------------------------------------------ 4. esqueleto
arm_data = bpy.data.armatures.new("Rig")
rig = bpy.data.objects.new("Rig", arm_data)
scene.collection.objects.link(rig)
activate(rig)
bpy.ops.object.mode_set(mode="EDIT")
eb = arm_data.edit_bones


def P(n):
    return Vector(V[n][0])


def bone(name, head, tail, parent=None, connect=False):
    b = eb.new(name)
    b.head, b.tail = Vector(head), Vector(tail)
    b.roll = 0.0
    if parent:
        b.parent = eb[parent]
        b.use_connect = connect
    return b


bone("hips", (0, 0, 0.93), (0, 0, 1.08))
bone("spine", (0, 0, 1.08), (0, 0, 1.25), "hips", True)
bone("chest", (0, 0, 1.25), (0, 0, 1.47), "spine", True)
bone("neck", (0, 0, 1.47), (0, 0.005, 1.55), "chest", True)
bone("head", (0, 0.005, 1.55), (0, 0.01, 1.80), "neck", True)
for s, sx in ((".R", 1), (".L", -1)):
    bone("shoulder" + s, (0.04 * sx, 0, 1.43), (0.19 * sx, 0, 1.44), "chest")
    bone("upper_arm" + s, P("shoulder" + s) + Vector((-0.02 * sx, 0, 0)), P("elbow" + s), "shoulder" + s)
    bone("forearm" + s, P("elbow" + s), P("wrist" + s), "upper_arm" + s, True)
    bone("hand" + s, P("wrist" + s), P("hand" + s) + Vector((0.005 * sx, 0.005, -0.04)), "forearm" + s, True)
    bone("thigh" + s, P("hip" + s), P("knee" + s), "hips")
    bone("shin" + s, P("knee" + s), P("ankle" + s), "thigh" + s, True)
    bone("foot" + s, P("ankle" + s), P("toe" + s), "shin" + s, True)
bpy.ops.object.mode_set(mode="OBJECT")

# pesos automáticos del cuerpo
deselect_all()
body.select_set(True)
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type="ARMATURE_AUTO")

# cabeza y peinados: 100% al hueso "head"
for ob in (head, hair_short, hair_afro, hair_buzz, hair_cap):
    vg = ob.vertex_groups.new(name="head")
    vg.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
    ob.parent = rig
    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = rig

# ------------------------------------------------------------------ 5. animaciones
REST = {pb.name: pb.bone.matrix_local.to_3x3() for pb in rig.pose.bones}
for pb in rig.pose.bones:
    pb.rotation_mode = "QUATERNION"


def to_local_quat(bname, deg):
    """Rotación (grados XYZ en ejes del personaje) -> cuaternión local del hueso."""
    R = Euler([math.radians(a) for a in deg], "XYZ").to_matrix()
    M = REST[bname]
    return (M.inverted() @ R @ M).to_quaternion()


def to_local_loc(bname, loc):
    return REST[bname].inverted() @ Vector(loc)


def mirror_pose(pose):
    """Pose espejo (derecha <-> izquierda)."""
    out = {}
    for k, val in pose.items():
        if k == "_loc":
            out[k] = (-val[0], val[1], val[2])
            continue
        nk = k.replace(".R", ".TMP").replace(".L", ".R").replace(".TMP", ".L")
        x, y, z = val
        out[nk] = (x, -y, -z)
    return out


# Pose base relajada: los brazos del modelo nacen en "A"; los bajamos un poco.
BASE = {"upper_arm.R": (0, -14, 0), "upper_arm.L": (0, 14, 0), "forearm.R": (12, 0, 0), "forearm.L": (12, 0, 0)}


def compose(pose):
    full = dict(BASE)
    for k, v in pose.items():
        if k in full and k != "_loc":
            full[k] = tuple(a + b for a, b in zip(full[k], v))
        else:
            full[k] = v
    return full


def make_action(name, keys, loop=True):
    """keys: lista de (frame, pose). pose = {hueso: (x,y,z) grados, "_loc": (x,y,z) cadera}."""
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data_create()
    rig.animation_data.action = act
    bones_used = set(BASE)
    for _, pose in keys:
        bones_used |= {k for k in pose if k != "_loc"}
    for frame, pose in keys:
        full = compose(pose)
        for pb in rig.pose.bones:
            if pb.name in bones_used:
                pb.rotation_quaternion = to_local_quat(pb.name, full.get(pb.name, (0, 0, 0)))
                pb.keyframe_insert("rotation_quaternion", frame=frame)
        hips = rig.pose.bones["hips"]
        hips.location = to_local_loc("hips", pose.get("_loc", (0, 0, 0)))
        hips.keyframe_insert("location", frame=frame)
    if loop:
        # el último cuadro repite el primero para que el loop no salte
        pass
    # pista NLA para que el exportador la incluya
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

# ------------------------------------------------------------------ 6. exportar
for ob in (hair_afro, hair_buzz, hair_cap):  # en Blender se ocultan; en Godot se elige el peinado
    ob.hide_render = False
activate(rig)
for ob in scene.objects:
    ob.select_set(True)
bpy.ops.export_scene.gltf(
    filepath=str(OUT),
    export_format="GLB",
    use_selection=False,
    export_animations=True,
    export_animation_mode="NLA_TRACKS",
    export_force_sampling=True,
    export_frame_step=1,
    export_skins=True,
    export_yup=True,
    export_apply=False,
)
tris = sum(len(p.vertices) - 2 for o in scene.objects if o.type == "MESH" for p in o.data.polygons)
print("EXPORT_OK", OUT, "triangulos_totales(incluye 4 peinados):", tris,
      "acciones:", [a.name for a in bpy.data.actions])

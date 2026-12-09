"""EL 25 — Escenario de la escena de demostración (Fase C).

Uso: python3 build_demo_env.py <salida.glb>

Trozo de cancha de 14 x 9 m con:
 - losa pintada (terracota) con líneas, rodeada de cemento gris,
 - muro de revoque con zonas caídas que dejan ver ladrillo (con volumen real) y grafiti,
 - reja con postes y marcos, arco con estructura trasera, banca, farol,
 - vigas de techo que cortan el sol en franjas (como la referencia de día).
Los materiales se nombran por tipo; Godot les asigna las texturas PBR (demo_materials.gd).
UV0 = metros / escala (texturas que se repiten). UV1 (solo cancha) = 0..1 para líneas y desgaste.
"""
import math
import random
import sys

import bpy
import bmesh
from mathutils import Vector

OUT = sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
MATS = {}
random.seed(25)


def mat(name):
    if name not in MATS:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        MATS[name] = m
    return MATS[name]


def world_uv(bm, scale, layer_name="UVMap"):
    uvl = bm.loops.layers.uv.get(layer_name) or bm.loops.layers.uv.new(layer_name)
    for f in bm.faces:
        n = f.normal
        for lp in f.loops:
            p = lp.vert.co
            if abs(n.z) >= max(abs(n.x), abs(n.y)):
                uv = (p.x, p.y)
            elif abs(n.x) >= abs(n.y):
                uv = (p.y, p.z)
            else:
                uv = (p.x, p.z)
            lp[uvl].uv = (uv[0] / scale, uv[1] / scale)
    return uvl


def obj_from_bm(name, bm, material, loc=(0, 0, 0)):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.location = loc
    me.materials.append(mat(material))
    sc.collection.objects.link(ob)
    return ob


def box(name, center, size, material, uv_scale=2.0, bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) + Vector(center)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect="EDGES")
    bm.normal_update()
    world_uv(bm, uv_scale)
    return obj_from_bm(name, bm, material)


def tube(name, pts, r, material, seg=12, uv_scale=1.0):
    """Tubo redondo que pasa por varios puntos (postes, travesaños, marcos)."""
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = r
    curve.bevel_resolution = seg // 4
    curve.use_fill_caps = True
    sp = curve.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        sp.points[i].co = (*p, 1)
    ob = bpy.data.objects.new(name, curve)
    sc.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    for o in sc.objects:
        o.select_set(o == ob)
    bpy.ops.object.convert(target="MESH")
    ob = bpy.context.active_object
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    world_uv(bm, uv_scale)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.materials.append(mat(material))
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


def plane(name, corners, uvs, material, uvs2=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata([Vector(c) for c in corners], [], [(0, 1, 2, 3)])
    l = me.uv_layers.new(name="UVMap")
    for i, lp in enumerate(me.loops):
        l.data[i].uv = uvs[lp.vertex_index]
    if uvs2:
        l2 = me.uv_layers.new(name="UV2")
        for i, lp in enumerate(me.loops):
            l2.data[i].uv = uvs2[lp.vertex_index]
    me.materials.append(mat(material))
    ob = bpy.data.objects.new(name, me)
    sc.collection.objects.link(ob)
    return ob


# ------------------------------------------------------------ suelo
CW, CD = 14.0, 9.0  # cancha pintada
# losa pintada subdividida (para que la luz horneada y la deformación sutil se vean bien)
bm = bmesh.new()
bmesh.ops.create_grid(bm, x_segments=28, y_segments=18, size=1.0)
for v in bm.verts:
    v.co.x *= CW / 2
    v.co.y *= CD / 2
    v.co.z = 0.004 + random.uniform(-0.002, 0.002)  # leve irregularidad del vaciado
uv0 = world_uv(bm, 3.0)
uv1 = bm.loops.layers.uv.new("UV2")
for f in bm.faces:
    for lp in f.loops:
        lp[uv1].uv = ((lp.vert.co.x + CW / 2) / CW, (lp.vert.co.y + CD / 2) / CD)
obj_from_bm("Court_Paint", bm, "Court_Painted")
# cemento gris alrededor (vereda)
bm = bmesh.new()
bmesh.ops.create_grid(bm, x_segments=20, y_segments=14, size=1.0)
for v in bm.verts:
    v.co.x *= 12
    v.co.y *= 9
world_uv(bm, 3.0)
obj_from_bm("Ground_Concrete", bm, "Concrete_Grey")
# solera (borde) alrededor de la losa
for i, (cx, cy, sx, sy) in enumerate([(0, CD / 2 + 0.1, CW + 0.4, 0.2), (0, -CD / 2 - 0.1, CW + 0.4, 0.2),
                                      (CW / 2 + 0.1, 0, 0.2, CD), (-CW / 2 - 0.1, 0, 0.2, CD)]):
    box(f"Curb{i}", (cx, cy, 0.03), (sx, sy, 0.07), "Concrete_Grey", 1.5, 0.015)

# ------------------------------------------------------------ muro del fondo (+Y en Blender = -Z en Godot)
WY = CD / 2 + 1.2
box("Wall_Brick", (0, WY + 0.12, 1.6), (CW + 4, 0.24, 3.2), "Brick", 1.2)
# revoque: panel con "islas" caídas que dejan ver el ladrillo (con espesor real)
bm = bmesh.new()
bmesh.ops.create_grid(bm, x_segments=72, y_segments=16, size=1.0)
for v in bm.verts:
    v.co = Vector((v.co.x * (CW + 4) / 2, 0, (v.co.y + 1) * 1.6))
holes = [(-5.6, 2.3, 0.8), (-1.2, 0.5, 0.5), (3.2, 2.6, 0.9), (6.4, 1.0, 0.6), (-7.4, 0.9, 0.55)]


def in_hole(x, z):
    for hx, hz, r in holes:
        d = math.hypot((x - hx) / 1.4, z - hz) + 0.12 * math.sin(x * 7 + z * 5)
        if d < r:
            return True
    return False


bmesh.ops.delete(bm, geom=[f for f in bm.faces if in_hole(f.calc_center_median().x, f.calc_center_median().z)],
                 context="FACES")
for v in bm.verts:
    v.co.y = WY - 0.005
bm.normal_update()
ext = bmesh.ops.extrude_face_region(bm, geom=list(bm.faces))
for v in [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]:
    v.co.y -= 0.025  # 2,5 cm de revoque
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
world_uv(bm, 2.5)
obj_from_bm("Wall_Plaster", bm, "Plaster_Painted")
box("Wall_Cap", (0, WY + 0.05, 3.25), (CW + 4.2, 0.42, 0.1), "Concrete_Grey", 1.0, 0.02)
plane("Graffiti_EL25", [(0.6, WY - 0.035, 0.4), (4.27, WY - 0.035, 0.4), (4.27, WY - 0.035, 2.8), (0.6, WY - 0.035, 2.8)],
      [(0, 0), (1, 0), (1, 1), (0, 1)], "Graffiti_EL25")
plane("Graffiti_Barrio", [(-6.6, WY - 0.035, 0.55), (-3.15, WY - 0.035, 0.55), (-3.15, WY - 0.035, 2.05), (-6.6, WY - 0.035, 2.05)],
      [(0, 0), (1, 0), (1, 1), (0, 1)], "Graffiti_Barrio")

# ------------------------------------------------------------ reja de los extremos (postes, marcos y malla)
for side in (-1, 1):
    x = side * (CW / 2 + 1.0)
    ys = [-CD / 2 - 1.0 + k * 2.75 for k in range(5)]
    for k, y in enumerate(ys):
        tube(f"FencePost_{side}_{k}", [(x, y, 0), (x, y, 4.2)], 0.045, "Metal_Painted")
    tube(f"FenceRailTop_{side}", [(x, ys[0], 4.15), (x, ys[-1], 4.15)], 0.03, "Metal_Painted")
    tube(f"FenceRailMid_{side}", [(x, ys[0], 1.2), (x, ys[-1], 1.2)], 0.025, "Metal_Painted")
    rep = 0.6
    L = ys[-1] - ys[0]
    plane(f"Fence_Mesh_{side}", [(x, ys[0], 0), (x, ys[-1], 0), (x, ys[-1], 4.15), (x, ys[0], 4.15)],
          [(0, 0), (L / rep, 0), (L / rep, 4.15 / rep), (0, 4.15 / rep)], "Chainlink")

# ------------------------------------------------------------ techo de vigas (corta el sol en franjas)
RZ = 5.6
for k in range(-6, 7):
    box(f"Roof_Beam_{k}", (k * 1.25, 0.6, RZ), (0.22, CD + 3.4, 0.32), "Metal_Painted", 1.0, 0.01)
for y in (-CD / 2 - 0.9, CD / 2 + 1.9):
    box(f"Roof_Girder_{y:.0f}", (0, y, RZ - 0.25), (CW + 3, 0.3, 0.45), "Metal_Painted", 1.0, 0.01)

# ------------------------------------------------------------ arco (3 x 2 m) en +X, de cara a -X
GX, GW, GH, GD = CW / 2 - 0.4, 3.0, 2.0, 1.0
r = 0.045
tube("Goal_Frame", [(GX, -GW / 2, 0), (GX, -GW / 2, GH), (GX, GW / 2, GH), (GX, GW / 2, 0)], r, "Metal_Goal", 16)
tube("Goal_BackL", [(GX, -GW / 2, GH), (GX + GD, -GW / 2, GH * 0.75), (GX + GD, -GW / 2, 0)], 0.022, "Metal_Goal", 8)
tube("Goal_BackR", [(GX, GW / 2, GH), (GX + GD, GW / 2, GH * 0.75), (GX + GD, GW / 2, 0)], 0.022, "Metal_Goal", 8)
tube("Goal_Ground", [(GX + GD, -GW / 2, 0.02), (GX + GD, GW / 2, 0.02)], 0.022, "Metal_Goal", 8)
nr = 0.12
plane("Goal_Net_Back", [(GX + GD, -GW / 2, 0), (GX + GD, GW / 2, 0), (GX + GD, GW / 2, GH * 0.75), (GX + GD, -GW / 2, GH * 0.75)],
      [(0, 0), (GW / nr, 0), (GW / nr, GH * 0.75 / nr), (0, GH * 0.75 / nr)], "Net")
plane("Goal_Net_Top", [(GX, -GW / 2, GH), (GX, GW / 2, GH), (GX + GD, GW / 2, GH * 0.75), (GX + GD, -GW / 2, GH * 0.75)],
      [(0, 0), (GW / nr, 0), (GW / nr, GD / nr), (0, GD / nr)], "Net")
for s in (-1, 1):
    y = s * GW / 2
    plane(f"Goal_Net_Side{s}", [(GX, y, 0), (GX + GD, y, 0), (GX + GD, y, GH * 0.75), (GX, y, GH)],
          [(0, 0), (GD / nr, 0), (GD / nr, GH * 0.75 / nr), (0, GH / nr)], "Net")

# ------------------------------------------------------------ banca y farol
bx, by = -3.5, WY - 0.6
for k in range(3):
    box(f"Bench_Slat{k}", (bx, by - 0.12 + k * 0.12, 0.46), (2.0, 0.1, 0.04), "Wood", 1.0, 0.008)
for s in (-1, 1):
    box(f"Bench_Leg{s}", (bx + s * 0.85, by, 0.22), (0.06, 0.36, 0.44), "Metal_Painted", 1.0, 0.006)
tube("Lamp_Pole", [(-CW / 2 - 0.6, WY - 0.4, 0), (-CW / 2 - 0.6, WY - 0.4, 5.0), (-CW / 2 + 0.4, WY - 0.4, 5.3)], 0.06,
     "Metal_Painted", 12)
box("Lamp_Head", (-CW / 2 + 0.5, WY - 0.4, 5.22), (0.55, 0.28, 0.12), "Lamp_Emit", 1.0, 0.02)

# ------------------------------------------------------------ fondo (bloques de edificios con volumen)
for i, (x, w, h) in enumerate([(-8, 6, 12), (-1.5, 7, 15), (6, 6, 10), (12, 5, 13)]):
    box(f"Building_{i}", (x, WY + 4.5, h / 2), (w, 6, h), "Facade", 3.0)

for o in sc.objects:
    if o.type == "MESH" and not o.name.startswith(("Goal_Frame", "Goal_Back", "Lamp_Pole", "FencePost", "FenceRail")):
        for p in o.data.polygons:
            p.use_smooth = False
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_apply=True)
tris = 0
for o in sc.objects:
    if o.type == "MESH":
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
print("DEMO_ENV_OK", OUT, "objetos", len(sc.objects), "triangulos", tris, "materiales", sorted(MATS))

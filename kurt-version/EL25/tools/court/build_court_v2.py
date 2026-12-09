"""EL 25 — Cancha "Barrio" remasterizada para el JUEGO (Fase D).

Uso: python3 build_court_v2.py <salida.glb>

Mismas medidas que la cancha anterior (las colisiones de scripts/gameplay/court.gd no cambian):
 - losa pintada de 20 x 13 m centrada en el origen; arco de 3 x 2 m con la línea en x = 9,6 (Godot +X),
 - muro de grafitis al fondo (Godot z = -7,6) con reja encima, rejas en los extremos (x = ±10,9),
 - muro bajo del lado de la cámara (Godot z = +7,55), muro con mural detrás del arco,
 - vigas de techo que cortan el sol en franjas (solo sombra en el juego), banca, faroles, edificios.
Mismos nombres de materiales que la demo: Godot les pone las texturas PBR (scripts/visual/street_look.gd).
Blender: +Y = Godot -Z.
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



# ------------------------------------------------------------ medidas (iguales a court.gd)
CW, CD = 20.0, 13.0          # losa pintada
WY = 7.6                     # cara del muro del fondo
FY = -7.55                   # muro bajo (lado cámara)
EX = 10.9                    # rejas de los extremos
GX, GW, GH, GD = 9.6, 3.0, 2.0, 1.0

# ------------------------------------------------------------ suelo
bm = bmesh.new()
bmesh.ops.create_grid(bm, x_segments=40, y_segments=26, size=1.0)
for v in bm.verts:
    v.co.x *= CW / 2
    v.co.y *= CD / 2
    v.co.z = 0.004 + random.uniform(-0.002, 0.002)
world_uv(bm, 3.0)
uv1 = bm.loops.layers.uv.new("UV2")
for f in bm.faces:
    for lp in f.loops:
        lp[uv1].uv = ((lp.vert.co.x + CW / 2) / CW, (lp.vert.co.y + CD / 2) / CD)
obj_from_bm("Court_Paint", bm, "Court_Painted")
bm = bmesh.new()
bmesh.ops.create_grid(bm, x_segments=30, y_segments=24, size=1.0)
for v in bm.verts:
    v.co.x *= 30
    v.co.y *= 24
world_uv(bm, 3.0)
obj_from_bm("Ground_Concrete", bm, "Concrete_Grey")
for i, (cx, cy, sx, sy) in enumerate([(0, CD / 2 + 0.1, CW + 0.4, 0.2), (0, -CD / 2 - 0.1, CW + 0.4, 0.2),
                                      (CW / 2 + 0.1, 0, 0.2, CD), (-CW / 2 - 0.1, 0, 0.2, CD)]):
    box(f"Curb{i}", (cx, cy, 0.03), (sx, sy, 0.07), "Concrete_Grey", 1.5, 0.015)

# ------------------------------------------------------------ muro del fondo: ladrillo + revoque caído + grafitis
WL = 2 * EX + 0.6
WH = 2.9
box("Wall_Brick", (0, WY + 0.15, WH / 2), (WL, 0.3, WH), "Brick", 1.2)
bm = bmesh.new()
bmesh.ops.create_grid(bm, x_segments=110, y_segments=16, size=1.0)
for v in bm.verts:
    v.co = Vector((v.co.x * WL / 2, 0, (v.co.y + 1) * WH / 2))
holes = [(-8.6, 2.1, 0.7), (-1.2, 0.45, 0.5), (4.2, 2.4, 0.8), (9.4, 1.0, 0.6), (-4.6, 0.9, 0.45), (0.9, 2.5, 0.4)]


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
    v.co.y -= 0.025
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
world_uv(bm, 2.5)
obj_from_bm("Wall_Plaster", bm, "Plaster_Painted")
box("Wall_Cap", (0, WY + 0.1, WH + 0.05), (WL + 0.2, 0.42, 0.1), "Concrete_Grey", 1.0, 0.02)
GZ = WY - 0.035
plane("Graffiti_EL25", [(1.2, GZ, 0.3), (7.4, GZ, 0.3), (7.4, GZ, 2.68), (1.2, GZ, 2.68)],
      [(0, 0), (1, 0), (1, 1), (0, 1)], "Graffiti_EL25")
plane("Graffiti_Barrio", [(-9.4, GZ, 0.5), (-4.6, GZ, 0.5), (-4.6, GZ, 2.2), (-9.4, GZ, 2.2)],
      [(0, 0), (1, 0), (1, 1), (0, 1)], "Graffiti_Barrio")


def fence_run(name, a, b, z0, z1, every=2.8):
    """Reja: postes de tubo, pasamanos y malla."""
    a, b = Vector(a), Vector(b)
    L = (b - a).length
    n = max(1, round(L / every))
    for k in range(n + 1):
        p = a + (b - a) * (k / n)
        tube(f"{name}_Post{k}", [(p.x, p.y, z0), (p.x, p.y, z1 + 0.05)], 0.045, "Metal_Painted")
    tube(f"{name}_RailTop", [(a.x, a.y, z1), (b.x, b.y, z1)], 0.03, "Metal_Painted")
    if z0 < 0.1:
        tube(f"{name}_RailMid", [(a.x, a.y, 1.2), (b.x, b.y, 1.2)], 0.025, "Metal_Painted")
    rep = 0.6
    plane(f"{name}_Mesh", [(a.x, a.y, z0), (b.x, b.y, z0), (b.x, b.y, z1), (a.x, a.y, z1)],
          [(0, 0), (L / rep, 0), (L / rep, (z1 - z0) / rep), (0, (z1 - z0) / rep)], "Chainlink")


fence_run("Fence_BackTop", (-EX, WY + 0.15, WH + 0.1), (EX, WY + 0.15, WH + 0.1), WH + 0.1, 5.0)
fence_run("Fence_GoalEnd", (EX, -7.7, 0), (EX, WY + 0.1, 0), 0, 5.0)
fence_run("Fence_FarEnd", (-EX, -7.7, 0), (-EX, WY + 0.1, 0), 0, 4.0)

# ------------------------------------------------------------ muro bajo del lado de la cámara (para sentarse)
box("Wall_Front", (0, FY - 0.17, 0.4), (2 * EX + 0.4, 0.34, 0.8), "Brick", 1.2, 0.01)
box("Wall_Front_Cap", (0, FY - 0.17, 0.83), (2 * EX + 0.5, 0.44, 0.07), "Concrete_Grey", 1.0, 0.015)

# ------------------------------------------------------------ detrás del arco: muro de ladrillo con mural (sol de 25 rayos)
MX = EX + 2.2
box("Wall_Mural", (MX + 0.15, 0, 3.5), (0.3, 18, 7.0), "Brick", 1.2)
plane("Mural_Sun", [(MX - 0.02, -4.6, 0.6), (MX - 0.02, 3.4, 0.6), (MX - 0.02, 3.4, 6.4), (MX - 0.02, -4.6, 6.4)],
      [(1, 0), (0, 0), (0, 1), (1, 1)], "Mural_Sun")

# ------------------------------------------------------------ techo de vigas (solo sombra en el juego)
RZ = 6.2
for k in range(-8, 9):
    box(f"Roof_Beam_{k}", (k * 1.3, 0.3, RZ), (0.22, CD + 3.2, 0.32), "Metal_Painted", 1.0, 0.01)
for y in (-CD / 2 - 1.2, CD / 2 + 1.5):
    box(f"Roof_Girder_{y:.0f}", (0, y, RZ - 0.25), (CW + 3, 0.3, 0.45), "Metal_Painted", 1.0, 0.01)

# ------------------------------------------------------------ arco (3 x 2 m) en +X, de cara a -X
r = 0.05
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

# la red se divide en una grilla para que pueda "inflarse" cuando entra la pelota (la mueve scripts/visual/street_vfx.gd)
for o in [o for o in sc.objects if o.name.startswith("Goal_Net")]:
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=11, use_grid_fill=True)
    bm.to_mesh(o.data)
    bm.free()

# ------------------------------------------------------------ banca, faroles, cajas
bx, by = -2.5, WY - 0.5
for k in range(3):
    box(f"Bench_Slat{k}", (bx, by - 0.12 + k * 0.12, 0.46), (2.2, 0.1, 0.04), "Wood", 1.0, 0.008)
for s in (-1, 1):
    box(f"Bench_Leg{s}", (bx + s * 0.95, by, 0.22), (0.06, 0.36, 0.44), "Metal_Painted", 1.0, 0.006)
for i, lx in enumerate((-6.5, 6.5)):
    tube(f"Lamp_Pole{i}", [(lx, WY + 0.6, 0), (lx, WY + 0.6, 6.0), (lx, WY - 0.5, 6.3)], 0.07, "Metal_Painted", 12)
    box(f"Lamp_Head{i}", (lx, WY - 0.6, 6.22), (0.3, 0.55, 0.12), "Lamp_Emit", 1.0, 0.02)
for i, (x, y, s) in enumerate([(-10.2, WY - 0.4, 0.5), (-9.7, WY - 0.35, 0.4), (-10.0, WY - 0.4, 0.35)]):
    box(f"Crate{i}", (x, y, s / 2 + (0.5 if i == 2 else 0)), (s, s, s), "Wood", 0.6, 0.01)

# ------------------------------------------------------------ fondo: edificios
for i, (x, w, h) in enumerate([(-15, 8, 13), (-6, 9, 16), (3.5, 8, 11), (12, 7, 14), (20, 7, 12)]):
    box(f"Building_{i}", (x, WY + 5.0, h / 2), (w, 7, h), "Facade", 3.0)
for i, (y, w, h) in enumerate([(-10, 8, 10), (10, 8, 12)]):
    box(f"BuildingE_{i}", (MX + 5, y, h / 2), (8, w, h), "Facade", 3.0)
for i, (y, w, h) in enumerate([(-6, 10, 11), (5, 9, 13)]):
    box(f"BuildingW_{i}", (-EX - 7, y, h / 2), (8, w, h), "Facade", 3.0)

for o in sc.objects:
    if o.type == "MESH" and not o.name.startswith(("Goal_Frame", "Goal_Back", "Lamp_Pole", "Fence_")):
        for p in o.data.polygons:
            p.use_smooth = False
# ------------------------------------------------------------ optimización (Fase H): unir piezas por material
# Menos objetos = menos "llamadas de dibujo" (en cada sombra también). Las vigas del techo van aparte
# porque en el juego solo proyectan sombra. La losa (Court_Paint) va aparte por su segunda UV.
for o in list(sc.objects):
    if o.type == "CURVE":
        bpy.context.view_layer.objects.active = o
        for x in sc.objects:
            x.select_set(x == o)
        bpy.ops.object.convert(target="MESH")
groups = {}
for o in sc.objects:
    if o.type != "MESH" or o.name == "Court_Paint" or not o.data.materials:
        continue
    key = ("Roof_" if o.name.startswith("Roof_") else "") + o.data.materials[0].name
    groups.setdefault(key, []).append(o)
for key, objs in groups.items():
    if len(objs) < 2:
        continue
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    objs[0].name = key if key.startswith("Roof_") else "Set_" + key
print("UNIDOS: objetos finales", len([o for o in sc.objects if o.type == "MESH"]))
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_apply=True)
tris = 0
for o in sc.objects:
    if o.type == "MESH":
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
print("COURT_V2_OK", OUT, "objetos", len(sc.objects), "triangulos", tris, "materiales", sorted(MATS))

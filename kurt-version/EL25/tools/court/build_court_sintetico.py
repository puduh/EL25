"""EL 25 — Cancha de PASTO SINTÉTICO, de noche (Fase 5). Diseño original.

Uso: python3 build_court_sintetico.py <salida.glb>
MISMAS MEDIDAS que la cancha del barrio (las colisiones de scripts/gameplay/court.gd y el arco no cambian):
 - pasto de 20 x 13 m (más el borde hasta las tablas), arco de 3 x 2 m con la línea en x = 9,6 (Godot +X);
 - tablas de 1,1 m con publicidad en los 4 lados; reja alta atrás (Godot z = -7,6) y en los extremos (x = ±10,9);
   del lado de la cámara (Godot z = +7,55) solo tablas, para que la reja no tape el juego;
 - 4 torres de focos en las esquinas (las luces de verdad las pone court.gd), camarín, edificios de noche.
Blender: +Y = Godot -Z. Texturas: tools/court/gen_sintetico_textures.py.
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
CW, CD = 20.0, 13.0
WY = 7.6                     # tablas del fondo (Godot z = -7,6)
FY = -7.55                   # tablas del lado de la cámara (Godot z = +7,55)
EX = 10.9                    # tablas/rejas de los extremos
GX, GW, GH, GD = 9.6, 3.0, 2.0, 1.0
BH = 1.1                     # alto de las tablas
FH = 5.0                     # alto de la reja

# ------------------------------------------------------------ suelo de afuera (asfalto) y pasto
bm = bmesh.new()
bmesh.ops.create_grid(bm, x_segments=30, y_segments=24, size=1.0)
for v in bm.verts:
    v.co.x *= 36
    v.co.y *= 26
    v.co.z = -0.01
world_uv(bm, 3.0)
obj_from_bm("Ground_Asphalt", bm, "Concrete_Grey")

bm = bmesh.new()
bmesh.ops.create_grid(bm, x_segments=44, y_segments=30, size=1.0)
for v in bm.verts:
    v.co.x *= EX
    v.co.y = (v.co.y + 1) / 2 * (WY - FY) + FY
    v.co.z = 0.004 + random.uniform(-0.002, 0.002)
world_uv(bm, 1.5)
uv2 = bm.loops.layers.uv.new("UV2")
for f in bm.faces:
    for lp in f.loops:
        lp[uv2].uv = ((lp.vert.co.x + CW / 2) / CW, (lp.vert.co.y + CD / 2) / CD)
obj_from_bm("Turf_Field", bm, "Turf")

# ------------------------------------------------------------ tablas con publicidad (4 lados)
AD_M = 12.0   # la textura de publicidad (4 tablas) cubre 12 m


def boards(name, a, b, inward):
    """Tabla de BH m entre a y b (Blender XY). inward = hacia dónde está la cancha (para la cara con avisos)."""
    a, b = Vector(a), Vector(b)
    up = Vector((0, 0, 1))
    if (Vector((b.x - a.x, b.y - a.y, 0)).cross(up)).dot(Vector((inward[0], inward[1], 0))) < 0:
        a, b = b, a   # la cara con avisos tiene que mirar a la cancha (si no, no se dibuja)
    L = (b - a).length
    mid = (a + b) / 2
    d = (b - a).normalized()
    n = Vector(inward).normalized()
    sx = L if abs(d.x) > 0.5 else 0.06
    sy = L if abs(d.y) > 0.5 else 0.06
    box(name + "_Back", (mid.x - n.x * 0.03, mid.y - n.y * 0.03, BH / 2), (sx, sy, BH), "Board_Back", 1.0, 0.0)
    o = n * 0.002
    p0, p1 = a + o, b + o
    plane(name + "_Ads", [(p0.x, p0.y, 0.02), (p1.x, p1.y, 0.02), (p1.x, p1.y, BH), (p0.x, p0.y, BH)],
          [(0, 0), (L / AD_M, 0), (L / AD_M, 1), (0, 1)], "Board_Ads")
    for k in range(int(L // 3) + 1):
        q = a + d * min(k * 3.0, L)
        box(f"{name}_Post{k}", (q.x - n.x * 0.08, q.y - n.y * 0.08, BH / 2 + 0.02), (0.08, 0.08, BH + 0.04), "Metal_Painted", 1.0, 0.005)


boards("Board_Back", (EX, WY), (-EX, WY), (0, -1))        # la cara mira a la cancha (-Y Blender)
boards("Board_Front", (-EX, FY), (EX, FY), (0, 1))
boards("Board_GoalEnd", (EX, FY), (EX, WY), (-1, 0))
boards("Board_FarEnd", (-EX, WY), (-EX, FY), (1, 0))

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



fence_run("Fence_Back", (-EX, WY + 0.05, BH), (EX, WY + 0.05, BH), BH, FH)
fence_run("Fence_GoalEnd", (EX + 0.05, FY, BH), (EX + 0.05, WY, BH), BH, FH)
fence_run("Fence_FarEnd", (-EX - 0.05, FY, BH), (-EX - 0.05, WY, BH), BH, FH)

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


# ------------------------------------------------------------ torres de focos (4 esquinas, afuera)
TOWERS = [(-12.4, 9.4), (12.4, 9.4), (-12.4, -9.6), (12.4, -9.6)]
for i, (tx, ty) in enumerate(TOWERS):
    tube(f"Tower_Pole{i}", [(tx, ty, 0), (tx, ty, 9.0)], 0.11, "Metal_Painted", 12)
    # cabezal: barra con 3 focos apuntando a la cancha
    to_c = Vector((-tx, -ty)).normalized()
    side = Vector((-to_c.y, to_c.x))
    a = Vector((tx, ty)) + side * 1.0
    b = Vector((tx, ty)) - side * 1.0
    tube(f"Tower_Bar{i}", [(a.x, a.y, 9.0), (b.x, b.y, 9.0)], 0.06, "Metal_Painted", 8)
    for k in range(3):
        q = a + (b - a) * (0.15 + 0.35 * k) + to_c * 0.18
        box(f"Tower_Lamp{i}_{k}", (q.x, q.y, 8.9), (0.42, 0.42, 0.3), "Lamp_Emit", 1.0, 0.02)
    box(f"Tower_Base{i}", (tx, ty, 0.25), (0.6, 0.6, 0.5), "Concrete_Grey", 1.0, 0.02)

# ------------------------------------------------------------ camarín con kiosko (detrás del fondo) y bancas
box("Clubhouse", (-4.5, WY + 5.0, 1.6), (9.0, 4.0, 3.2), "Plaster_Painted", 2.0, 0.02)
box("Clubhouse_Roof", (-4.5, WY + 5.0, 3.3), (9.6, 4.6, 0.2), "Concrete_Grey", 2.0, 0.02)
for k, wx in enumerate((-7.4, -1.6)):
    plane(f"Window_Lit{k}", [(wx - 0.9, WY + 2.98, 1.1), (wx + 0.9, WY + 2.98, 1.1), (wx + 0.9, WY + 2.98, 2.2),
                            (wx - 0.9, WY + 2.98, 2.2)], [(0, 0), (1, 0), (1, 1), (0, 1)], "Window_Lit")
box("Kiosk_Sign", (-4.5, WY + 2.95, 2.75), (3.0, 0.1, 0.55), "Lamp_Emit", 1.0, 0.01)
for k, bx in enumerate((3.0, 8.0)):
    for j in range(2):
        box(f"Bench{k}_Slat{j}", (bx, WY + 1.2 + j * 0.13, 0.46), (2.2, 0.1, 0.04), "Wood", 1.0, 0.008)
    for s in (-1, 1):
        box(f"Bench{k}_Leg{s}", (bx + s * 0.95, WY + 1.26, 0.22), (0.06, 0.36, 0.44), "Metal_Painted", 1.0, 0.006)

# ------------------------------------------------------------ fondo: edificios de noche (ventanas prendidas)
for i, (x, w, h) in enumerate([(-22, 9, 14), (-11, 8, 18), (6, 10, 12), (17, 8, 16), (28, 8, 13)]):
    box(f"Building_{i}", (x, WY + 17.0, h / 2), (w, 8, h), "Facade_Night", 4.0)
for i, (y, w, h) in enumerate([(-12, 9, 11), (6, 10, 15)]):
    box(f"BuildingE_{i}", (EX + 18, y, h / 2), (8, w, h), "Facade_Night", 4.0)
    box(f"BuildingW_{i}", (-EX - 18, -y, h / 2), (8, w, h), "Facade_Night", 4.0)

for o in sc.objects:
    if o.type == "MESH" and not o.name.startswith(("Goal_Frame", "Goal_Back", "Tower_", "Fence_")):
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
    if o.type != "MESH" or o.name == "Turf_Field" or not o.data.materials:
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
print("SINTETICO_OK", OUT, "objetos", len(sc.objects), "triangulos", tris, "materiales", sorted(MATS))

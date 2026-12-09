"""EL 25 — Construye la cancha "Barrio" (solo lo visual) y la exporta a glTF.

Ejecutar: python3 build_court.py <carpeta_texturas> <salida.glb>

Las colisiones NO salen de aquí: las arma Godot con formas simples (court.gd),
porque colisionar contra mallas detalladas es lento e impreciso.

Coordenadas Blender: Z arriba. Cancha de 20 x 13 m centrada en el origen.
El arco está en +X. El fondo de la vista de cámara (muro con grafitis) está en +Y
(en Godot queda en -Z). La cámara se ubica del lado -Y (Godot +Z).
Materiales cuyo nombre termina en "_Alpha" son recortes (reja, red, grafitis): Godot
los configura al cargar. "_Emit" brilla (focos).
"""
import math
import sys
from pathlib import Path

import bpy  # noqa: E402
import bmesh
from mathutils import Vector

TEX = Path(sys.argv[-2]).resolve()
OUT = Path(sys.argv[-1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
_mats = {}


def mat(name, tex=None, color=(1, 1, 1, 1), rough=0.9, metal=0.0):
    if name in _mats:
        return _mats[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = color
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if tex:
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(str(TEX / tex))
        m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
        if name.endswith("_Alpha"):
            m.node_tree.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
    _mats[name] = m
    return m


def box(name, center, size, material, uv_scale=1.0):
    """Caja con UV proyectadas por cara en metros * uv_scale (las texturas se repiten)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    uvl = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        n = f.normal
        for lp in f.loops:
            p = lp.vert.co + Vector(center)
            if abs(n.z) > 0.5:
                uv = (p.x, p.y)
            elif abs(n.x) > 0.5:
                uv = (p.y, p.z)
            else:
                uv = (p.x, p.z)
            lp[uvl].uv = (uv[0] * uv_scale, uv[1] * uv_scale)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.location = center
    me.materials.append(material)
    scene.collection.objects.link(ob)
    return ob


def quad(name, corners, uvs, material):
    """Plano de 4 esquinas con UV explícitas (para cancha, grafitis, red, reja)."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([Vector(c) for c in corners], [], [(0, 1, 2, 3)])
    uvl = me.uv_layers.new(name="UVMap")
    for i, lp in enumerate(me.loops):
        uvl.data[i].uv = uvs[lp.vertex_index]
    me.materials.append(material)
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    return ob


def wall_decal(name, tex, x0, x1, z0, z1, y, facing=-1, axis="y"):
    """Grafiti pegado a un muro. axis='y': muro paralelo a X ubicado en y; 'x': muro en x."""
    m = mat(name + "_Alpha", tex)
    off = 0.02 * facing
    if axis == "y":
        c = [(x0, y + off, z0), (x1, y + off, z0), (x1, y + off, z1), (x0, y + off, z1)]
    else:
        c = [(y + off, x0, z0), (y + off, x1, z0), (y + off, x1, z1), (y + off, x0, z1)]
    return quad(name, c, [(0, 0), (1, 0), (1, 1), (0, 1)], m)


def cylinder(name, a, b, r, material, seg=8):
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=r, depth=d.length, location=(a + b) / 2)
    ob = bpy.context.active_object
    ob.name = name
    ob.rotation_mode = "QUATERNION"
    ob.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    ob.data.materials.append(material)
    return ob


# ------------------------------------------------------------ piso
M_COURT = mat("Court", "court.png", rough=0.95)
quad("Ground_Court", [(-10, -6.5, 0), (10, -6.5, 0), (10, 6.5, 0), (-10, 6.5, 0)],
     [(0, 0), (1, 0), (1, 1), (0, 1)], M_COURT)
M_ASPH = mat("Asphalt", "asphalt.png", rough=0.95)
S = 4.0  # repeticiones cada 4 m
quad("Ground_Street", [(-26, -20, -0.01), (30, -20, -0.01), (30, 22, -0.01), (-26, 22, -0.01)],
     [(-26 / S, -20 / S), (30 / S, -20 / S), (30 / S, 22 / S), (-26 / S, 22 / S)], M_ASPH)

# ------------------------------------------------------------ muro del fondo (vista principal)
M_TEAL = mat("PlasterTeal", "plaster_teal.png")
M_YEL = mat("PlasterYellow", "plaster_yellow.png")
M_PINK = mat("PlasterPink", "plaster_pink.png")
M_BRICK = mat("BrickRed", "brick_red.png")
M_BRICK2 = mat("BrickDark", "brick_dark.png")
box("Wall_Back_A", (-5.5, 7.75, 1.4), (11, 0.3, 2.8), M_TEAL, 0.25)
box("Wall_Back_B", (5.5, 7.75, 1.4), (11, 0.3, 2.8), M_YEL, 0.25)
box("Wall_Back_Cap", (0, 7.75, 2.85), (22.2, 0.4, 0.1), mat("Concrete", color=(0.55, 0.55, 0.53, 1)))
wall_decal("Graffiti_EL25", "graffiti_el25.png", 1.2, 8.8, 0.25, 2.5, 7.6)
wall_decal("Graffiti_Barrio", "graffiti_barrio.png", -9.5, -3.5, 0.6, 2.4, 7.6)
wall_decal("Graffiti_Tags", "graffiti_tags.png", -3.4, 0.4, 0.3, 2.2, 7.6)

# ------------------------------------------------------------ rejas (postes + malla)
M_POST = mat("FencePost", color=(0.22, 0.32, 0.28, 1), rough=0.6, metal=0.6)
M_LINK = mat("Chainlink_Alpha", "chainlink.png", rough=0.5, metal=0.7)


def fence(name, a, b, z0, z1, post_every=3.0):
    a, b = Vector(a), Vector(b)
    length = (b - a).length
    n = max(1, round(length / post_every))
    for k in range(n + 1):
        p = a + (b - a) * (k / n)
        cylinder(f"{name}_Post{k}", (p.x, p.y, z0), (p.x, p.y, z1 + 0.05), 0.045, M_POST)
    cylinder(f"{name}_Rail", (a.x, a.y, z1), (b.x, b.y, z1), 0.03, M_POST)
    rep = 0.5  # una repetición de la textura cada 0,5 m
    quad(name, [(a.x, a.y, z0), (b.x, b.y, z0), (b.x, b.y, z1), (a.x, a.y, z1)],
         [(0, 0), (length / rep, 0), (length / rep, (z1 - z0) / rep), (0, (z1 - z0) / rep)], M_LINK)


fence("Fence_BackTop", (-11, 7.75, 2.9), (11, 7.75, 2.9), 2.9, 5.0)
fence("Fence_GoalEnd", (10.9, -7.6, 0), (10.9, 7.6, 0), 0, 5.0)
fence("Fence_FarEnd", (-10.9, -7.6, 0), (-10.9, 7.6, 0), 0, 4.0)
# lado de la cámara: muro bajo para sentarse (no tapa la vista)
box("Wall_Front", (0, -7.55, 0.4), (22, 0.35, 0.8), M_BRICK, 0.5)

# ------------------------------------------------------------ arco (3 x 2 m, profundidad 1 m)
M_GOAL = mat("GoalWhite", color=(0.92, 0.92, 0.9, 1), rough=0.5, metal=0.2)
M_NET = mat("Net_Alpha", "net.png", rough=0.9)
GX, GW, GH, GD = 9.6, 3.0, 2.0, 1.0
cylinder("Goal_PostL", (GX, -GW / 2, 0), (GX, -GW / 2, GH), 0.05, M_GOAL)
cylinder("Goal_PostR", (GX, GW / 2, 0), (GX, GW / 2, GH), 0.05, M_GOAL)
cylinder("Goal_Bar", (GX, -GW / 2, GH), (GX, GW / 2, GH), 0.05, M_GOAL)
cylinder("Goal_BackL", (GX + GD, -GW / 2, 0), (GX + GD, -GW / 2, GH * 0.7), 0.025, M_GOAL)
cylinder("Goal_BackR", (GX + GD, GW / 2, 0), (GX + GD, GW / 2, GH * 0.7), 0.025, M_GOAL)
cylinder("Goal_TopL", (GX, -GW / 2, GH), (GX + GD, -GW / 2, GH * 0.7), 0.025, M_GOAL)
cylinder("Goal_TopR", (GX, GW / 2, GH), (GX + GD, GW / 2, GH * 0.7), 0.025, M_GOAL)
cylinder("Goal_GroundBack", (GX + GD, -GW / 2, 0.02), (GX + GD, GW / 2, 0.02), 0.025, M_GOAL)
r = 0.25
quad("Net_Back", [(GX + GD, -GW / 2, 0), (GX + GD, GW / 2, 0), (GX + GD, GW / 2, GH * 0.7), (GX + GD, -GW / 2, GH * 0.7)],
     [(0, 0), (GW / r, 0), (GW / r, GH * 0.7 / r), (0, GH * 0.7 / r)], M_NET)
quad("Net_Top", [(GX, -GW / 2, GH), (GX, GW / 2, GH), (GX + GD, GW / 2, GH * 0.7), (GX + GD, -GW / 2, GH * 0.7)],
     [(0, 0), (GW / r, 0), (GW / r, GD / r), (0, GD / r)], M_NET)
for s in (-1, 1):
    y = s * GW / 2
    quad(f"Net_Side{s}", [(GX, y, 0), (GX + GD, y, 0), (GX + GD, y, GH * 0.7), (GX, y, GH)],
         [(0, 0), (GD / r, 0), (GD / r, GH * 0.7 / r), (0, GH / r)], M_NET)

# ------------------------------------------------------------ edificios del barrio
FAC = [mat("FacadeA", "facade_a.png"), mat("FacadeB", "facade_b.png"), mat("FacadeC", "facade_c.png")]
M_ROOF = mat("Roof", color=(0.35, 0.33, 0.32, 1))


def building(name, x, y, w, d, h, fm, front_axis="-y"):
    ob = box(name, (x, y, h / 2), (w, d, h), M_ROOF)
    # fachada frontal con la textura completa (una imagen = 1 edificio)
    if front_axis == "-y":
        yy = y - d / 2 - 0.01
        quad(name + "_Front", [(x - w / 2, yy, 0), (x + w / 2, yy, 0), (x + w / 2, yy, h), (x - w / 2, yy, h)],
             [(0, 0), (1, 0), (1, 1), (0, 1)], fm)
    else:  # mira hacia -x
        xx = x - w / 2 - 0.01
        quad(name + "_Front", [(xx, y + d / 2, 0), (xx, y - d / 2, 0), (xx, y - d / 2, h), (xx, y + d / 2, h)],
             [(0, 0), (1, 0), (1, 1), (0, 1)], fm)
    return ob


building("Bld_A", -12, 13, 10, 6, 11, FAC[0])
building("Bld_B", -1.5, 14, 9, 6, 14, FAC[1])
building("Bld_C", 8.5, 12.5, 9, 5, 8, FAC[2])
building("Bld_D", 18, 12, 8, 6, 12, FAC[0])
building("Bld_E", 19, -3, 6, 14, 10, FAC[1], front_axis="-x")
building("Bld_F", -20, 2, 6, 16, 9, FAC[2], front_axis="-x")
# tanques de agua en los techos
M_TANK = mat("Tank", color=(0.1, 0.12, 0.14, 1), rough=0.5)
for i, (x, y, h) in enumerate([(-13.5, 13.5, 11), (0.5, 14.5, 14), (19, 12, 12)]):
    cylinder(f"Tank{i}", (x, y, h), (x, y, h + 1.2), 0.6, M_TANK, seg=10)
# muro con mural detrás del arco
box("Wall_GoalEnd", (13.0, 0, 2.0), (0.3, 16, 4.0), M_BRICK2, 0.25)
wall_decal("Mural_Sun", "mural_sun.png", -2.0, 2.0, 0.0, 4.0, 12.84, facing=-1, axis="x")

# ------------------------------------------------------------ postes de luz, cables, utilería
M_POLE = mat("Pole", color=(0.3, 0.3, 0.32, 1), rough=0.6, metal=0.5)
M_EMIT = mat("Lamp_Emit", color=(1.0, 0.85, 0.55, 1))
for i, (x, y) in enumerate([(-7, 8.4), (7, 8.4), (11.6, -7.0)]):
    cylinder(f"LampPole{i}", (x, y, 0), (x, y, 7.0), 0.08, M_POLE)
    cylinder(f"LampArm{i}", (x, y, 6.9), (x, y - 1.1 * (1 if y > 0 else -1), 7.0), 0.05, M_POLE)
    box(f"LampHead{i}", (x, y - 1.2 * (1 if y > 0 else -1), 6.95), (0.5, 0.25, 0.12), M_EMIT)
M_CABLE = mat("Cable", color=(0.05, 0.05, 0.05, 1))
for k, (a, b, sag) in enumerate([((-7, 8.4, 6.6), (7, 8.4, 6.6), 0.8), ((7, 8.4, 6.4), (8.5, 10, 7.8), 0.3),
                                 ((-7, 8.4, 6.2), (-12, 10, 9.0), 0.4)]):
    a, b = Vector(a), Vector(b)
    pts = [a.lerp(b, t) - Vector((0, 0, sag * 4 * t * (1 - t))) for t in [i / 8 for i in range(9)]]
    for i in range(8):
        cylinder(f"Cable{k}_{i}", pts[i], pts[i + 1], 0.012, M_CABLE, seg=4)
M_WOOD = mat("Wood", color=(0.45, 0.3, 0.18, 1))
M_TIRE = mat("Tire", color=(0.06, 0.06, 0.06, 1), rough=0.8)
box("Bench_Seat", (-4, -8.4, 0.45), (2.4, 0.45, 0.06), M_WOOD)
for s in (-1, 1):
    box(f"Bench_Leg{s}", (-4 + s * 1.0, -8.4, 0.22), (0.08, 0.4, 0.44), M_POLE)
for i, (x, y) in enumerate([(-10.3, 7.1), (-10.3, 6.3), (-9.6, 7.1)]):
    bpy.ops.mesh.primitive_torus_add(major_radius=0.33, minor_radius=0.12, major_segments=12, minor_segments=6,
                                     location=(x, y, 0.12 + (0.24 if i == 2 else 0)))
    t = bpy.context.active_object
    t.name = f"Tire{i}"
    t.data.materials.append(M_TIRE)
box("Crate0", (10.3, 6.8, 0.25), (0.5, 0.5, 0.5), M_WOOD, 2.0)
box("Crate1", (10.3, 6.2, 0.25), (0.5, 0.5, 0.5), M_WOOD, 2.0)
box("Trash", (6, -8.3, 0.45), (0.6, 0.6, 0.9), mat("TrashGreen", color=(0.12, 0.35, 0.2, 1), rough=0.5))

# ------------------------------------------------------------ exportar
for ob in scene.objects:
    for p in getattr(ob.data, "polygons", []):
        p.use_smooth = False
bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", export_yup=True, export_apply=True)
tris = sum(len(p.vertices) - 2 for o in scene.objects if o.type == "MESH" for p in o.data.polygons)
print("EXPORT_OK", OUT, "triangulos:", tris, "objetos:", len(scene.objects))

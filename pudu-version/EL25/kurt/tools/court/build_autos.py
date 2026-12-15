"""EL 25 — Autos que pasan por la cancha "Calle" (Fase 5). Diseños genéricos, SIN marcas ni logos.

Uso: python3 build_autos.py <salida.glb>
Cada auto es un nodo vacío con su carrocería adentro; el origen está en el suelo, al centro del auto,
y el auto mira a Godot +Z (avanza hacia la cámara). Medidas en metros.
 - Car_Sedan, Car_Hatch: color de la pintura lo elige el juego (material "Car_Paint");
 - Car_Colectivo: sedán negro con el letrero de techo (los colectivos de Chile);
 - Car_Furgon: furgón escolar amarillo con el letrero "ESCOLARES".
Los letreros salen de autos_signs.png (tools/court/gen_calle_textures.py).
[mixto-kurt] Renovación visual (2026-12): ruedas con rayos y neumático redondeado, sombra en los pasos de rueda,
pilares A y C, marcos negros de vidrios, parrilla, manillas, molduras y uniones de puertas. Mismas medidas, mismos
nombres de material y de nodo (escenas/pruebas/auto/auto.gd los pinta por nombre): el tráfico no cambia.
"""
import math
import sys

import bpy
import bmesh
from mathutils import Vector

OUT = sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
MATS = {}


def mat(name):
    if name not in MATS:
        m = bpy.data.materials.new(name)
        MATS[name] = m
    return MATS[name]


def L(x, z, h):
    """Coordenadas del auto en Godot (x a la derecha, z hacia adelante del auto, h arriba) -> Blender."""
    return Vector((x, -z, h))


def add(name, bm, material, parent):
    bm.normal_update()
    if bm.loops.layers.uv.get("UVMap") is None:  # cajas y ruedas: UV simple; los letreros ya traen la suya
        uvl = bm.loops.layers.uv.new("UVMap")
        for f in bm.faces:
            for lp in f.loops:
                lp[uvl].uv = (lp.vert.co.x * 0.5, lp.vert.co.z * 0.5)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    me.materials.append(mat(material))
    sc.collection.objects.link(ob)
    ob.parent = parent
    return ob


def box(name, c, s, material, parent, bevel=0.0, taper=None):
    """Caja centrada en c (Godot x, z, h) de tamaño s (ancho x, largo z, alto h).
    taper = (ancho_arriba, largo_arriba, corrimiento_z_arriba): para la cabina con vidrios inclinados."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        x, y, z = v.co.x, v.co.y, v.co.z   # y de Blender = -z del auto
        if taper and z > 0:
            sx, sl, dz = taper
            v.co = L(c[0] + x * sx, c[1] + (-y) * sl + dz, c[2] + z * s[2])
        else:
            v.co = L(c[0] + x * s[0], c[1] + (-y) * s[1], c[2] + z * s[2])
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect="EDGES")
    return add(name, bm, material, parent)


def wheel(name, x, z, r, w, parent):
    """[mixto-kurt] Neumático con el canto redondeado, llanta hundida con 5 rayos y tapa central."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=r, radius2=r, depth=w)
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if len(e.link_faces) == 2 and abs(e.link_faces[0].normal.z - e.link_faces[1].normal.z) > 0.5],
                    offset=0.045, segments=2, affect="EDGES")
    for v in bm.verts:
        v.co = L(x + v.co.z, z + v.co.y, r + v.co.x)
    add(name + "_Tire", bm, "Car_Tire", parent)
    side = 1 if x > 0 else -1
    bm = bmesh.new()   # aro de la llanta (anillo) + rayos + tapa
    rr = r * 0.66
    ring = bmesh.ops.create_circle(bm, cap_ends=False, segments=20, radius=rr)["verts"]
    inner = bmesh.ops.create_circle(bm, cap_ends=False, segments=20, radius=rr * 0.86)["verts"]
    for a, b, c, d in zip(ring, ring[1:] + ring[:1], inner[1:] + inner[:1], inner):
        bm.faces.new((a, b, c, d))
    for k in range(5):
        ang = k * 2 * math.pi / 5
        ca, sa = math.cos(ang), math.sin(ang)
        pa, pb = math.cos(ang + 0.5 * math.pi), math.sin(ang + 0.5 * math.pi)
        wd = 0.045
        pts = [(ca * 0.08 + pa * wd, sa * 0.08 + pb * wd), (ca * rr * 0.9 + pa * wd, sa * rr * 0.9 + pb * wd),
               (ca * rr * 0.9 - pa * wd, sa * rr * 0.9 - pb * wd), (ca * 0.08 - pa * wd, sa * 0.08 - pb * wd)]
        bm.faces.new([bm.verts.new((px, py, 0.0)) for px, py in pts])
    hub = bmesh.ops.create_circle(bm, cap_ends=True, segments=10, radius=0.085)
    for v in bm.verts:
        v.co = L(x + side * (w / 2 + 0.004), z + v.co.y, r + v.co.x)
    bm.normal_update()
    for f in bm.faces:
        if (f.normal.x > 0) != (side > 0):
            f.normal_flip()
    add(name + "_Rim", bm, "Car_Rim", parent)
    bm = bmesh.new()   # fondo oscuro de la llanta (se ve entre los rayos)
    bmesh.ops.create_circle(bm, cap_ends=True, segments=20, radius=rr * 0.9)
    for v in bm.verts:
        v.co = L(x + side * (w / 2 - 0.03), z + v.co.y, r + v.co.x)
    bm.normal_update()
    for f in bm.faces:
        if (f.normal.x > 0) != (side > 0):
            f.normal_flip()
    add(name + "_Hole", bm, "Car_Black", parent)


def arch(name, x, z, r, parent):
    """[mixto-kurt] Sombra del paso de rueda: medio disco negro pegado al costado, un poco más grande que la rueda."""
    side = 1 if x > 0 else -1
    bm = bmesh.new()
    vs = [bm.verts.new(L(x, z, r))]
    for k in range(13):
        ang = math.pi * k / 12
        vs.append(bm.verts.new(L(x, z + math.cos(ang) * (r + 0.07), r + math.sin(ang) * (r + 0.07))))
    for a, b in zip(vs[1:], vs[2:]):
        bm.faces.new((vs[0], a, b))
    bm.normal_update()
    for f in bm.faces:
        if (f.normal.x > 0) != (side > 0):
            f.normal_flip()
    add(name, bm, "Car_Black", parent)


def sign_plane(name, c, w, h, face_z, v0, v1, parent):
    """Letrero plano (autos_signs.png: v0..v1 en vertical) mirando a +-z o a +-x."""
    bm = bmesh.new()
    if face_z in ("x+", "x-"):
        s = 1 if face_z == "x+" else -1
        pts = [L(c[0], c[1] + s * w / 2, c[2] - h / 2), L(c[0], c[1] - s * w / 2, c[2] - h / 2),
               L(c[0], c[1] - s * w / 2, c[2] + h / 2), L(c[0], c[1] + s * w / 2, c[2] + h / 2)]
    else:
        s = 1 if face_z == "z+" else -1
        pts = [L(c[0] - s * w / 2, c[1], c[2] - h / 2), L(c[0] + s * w / 2, c[1], c[2] - h / 2),
               L(c[0] + s * w / 2, c[1], c[2] + h / 2), L(c[0] - s * w / 2, c[1], c[2] + h / 2)]
    vs = [bm.verts.new(p) for p in pts]
    f = bm.faces.new(vs)
    uvl = bm.loops.layers.uv.new("UVMap")
    uvs = [(0, v0), (1, v0), (1, v1), (0, v1)]
    for lp, uv in zip(f.loops, uvs):
        lp[uvl].uv = uv
    return add(name, bm, "Car_Signs", parent)


def car(name, length, width, body_h, cab, paint, wheel_r=0.31, van=False):
    root = bpy.data.objects.new(name, None)
    sc.collection.objects.link(root)
    hl, hw = length / 2, width / 2
    clear = 0.22
    if van:
        box(name + "_Body", (0, 0, clear + body_h / 2), (width, length, body_h), paint, root, 0.1)
        # vidrios: parabrisas y laterales como cajas apenas salidas
        box(name + "_Wind", (0, hl - 0.55, clear + body_h * 0.78), (width - 0.12, 0.9, body_h * 0.32), "Car_Glass", root, 0.04,
            taper=(width - 0.16, 0.5, -0.25))
        for s in (-1, 1):
            box(name + f"_Side{s}", (s * (hw + 0.005), -0.2, clear + body_h * 0.75), (0.02, length * 0.7, body_h * 0.28), "Car_Glass", root)
    else:
        box(name + "_Body", (0, 0, clear + body_h / 2), (width, length, body_h), paint, root, 0.09)
        cl, cz = cab
        box(name + "_Cabin", (0, cz, clear + body_h + 0.28), (width - 0.12, cl, 0.56), "Car_Glass", root, 0.05,
            taper=(width - 0.3, cl * 0.62, 0.0))
        box(name + "_Roof", (0, cz, clear + body_h + 0.57), (width - 0.32, cl * 0.6, 0.05), paint, root, 0.02)
        for s in (-1, 1):  # pilares (para que no sea una burbuja de vidrio)
            box(name + f"_PillarB{s}", (s * (hw - 0.16), cz, clear + body_h + 0.28), (0.07, 0.09, 0.56), paint, root)
    # parachoques, luces, patente (blanca, sin texto)
    for zs in (-1, 1):
        box(name + f"_Bumper{zs}", (0, zs * (hl + 0.02), clear + 0.12), (width + 0.04, 0.14, 0.2), "Car_Black", root, 0.03)
        box(name + f"_Plate{zs}", (0, zs * (hl + 0.1), clear + 0.22), (0.42, 0.02, 0.12), "Car_Plate", root)
        for s in (-1, 1):
            m = "Car_Light_F" if zs > 0 else "Car_Light_R"
            box(name + f"_Light{zs}{s}", (s * (hw - 0.22), zs * (hl - 0.02), clear + body_h * 0.72), (0.32, 0.06, 0.14), m, root, 0.02)
    for s in (-1, 1):
        box(name + f"_Mirror{s}", (s * (hw + 0.07), hl * 0.35 if not van else hl - 0.7, clear + body_h + 0.05), (0.12, 0.08, 0.1), "Car_Black", root)
    axle = length * 0.31
    for s in (-1, 1):
        for zs in (-1, 1):
            wheel(name + f"_W{s}{zs}", s * (hw - 0.12), zs * axle, wheel_r, 0.22, root)
            arch(name + f"_Arch{s}{zs}", s * (hw + 0.004), zs * axle, wheel_r, root)
    car_details(name, length, width, body_h, cab, paint, van, clear, root)
    return root


def car_details(name, length, width, body_h, cab, paint, van, clear, root):
    """[mixto-kurt] Lo que hace que se lea como auto de verdad y no como cajas."""
    hl, hw = length / 2, width / 2
    top = clear + body_h
    # parrilla con una barra brillante, y moldura negra baja (zócalo) a los costados
    box(name + "_Grille", (0, hl + 0.005, clear + body_h * 0.62), (width * 0.48, 0.04, body_h * 0.22), "Car_Black", root, 0.01)
    box(name + "_GrilleBar", (0, hl + 0.03, clear + body_h * 0.62), (width * 0.46, 0.02, 0.03), "Car_Rim", root)
    for s in (-1, 1):
        box(name + f"_Skirt{s}", (s * (hw + 0.008), 0, clear + 0.06), (0.03, length * 0.42, 0.1), "Car_Black", root)
        # unión de las puertas y manillas
        for dz in ((-0.05, 0.95) if not van else (0.9, -0.6)):
            box(name + f"_Seam{s}{dz}", (s * (hw + 0.006), dz, clear + body_h * 0.5), (0.012, 0.012, body_h * 0.8), "Car_Black", root)
            box(name + f"_Handle{s}{dz}", (s * (hw + 0.018), dz - 0.32, clear + body_h * 0.78), (0.03, 0.16, 0.035), "Car_Rim", root)
        # franja negra a la altura de la cintura (marco de los vidrios)
        if not van:
            cl, cz = cab
            box(name + f"_Belt{s}", (s * (hw - 0.065), cz, top + 0.025), (0.04, cl * 0.98, 0.05), "Car_Black", root)
    if van:
        for s in (-1, 1):
            box(name + f"_VanTrim{s}", (s * (hw + 0.01), -0.2, clear + body_h * 0.6), (0.02, length * 0.72, 0.05), "Car_Black", root)
        return
    cl, cz = cab
    # pilares A (adelante) y C (atrás), inclinados como el vidrio de la cabina
    for s in (-1, 1):
        for zs, lean in ((1, -1), (-1, 1)):
            z0 = cz + zs * cl / 2 - zs * 0.05
            z1 = cz + zs * cl * 0.31
            x0, x1 = s * (hw - 0.09), s * (hw - 0.2)
            bm = bmesh.new()
            pts = [L(x0, z0, top), L(x0, z0 - zs * 0.12, top), L(x1, z1 - zs * 0.1, top + 0.56), L(x1, z1, top + 0.56)]
            vs = [bm.verts.new(p) for p in pts]
            f = bm.faces.new(vs)
            bm.normal_update()
            if (f.normal.x > 0) != (s > 0):
                f.normal_flip()
            bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.03)
            add(name + f"_Pillar{s}{zs}", bm, paint, root)


car("Car_Sedan", 4.4, 1.76, 0.62, (2.2, -0.25), "Car_Paint")
car("Car_Hatch", 3.85, 1.7, 0.64, (2.2, -0.5), "Car_Paint")
col = car("Car_Colectivo", 4.5, 1.78, 0.62, (2.2, -0.25), "Car_Paint_Black")
# letrero de techo del colectivo (caja con el letrero a los dos lados)
rb = box("Car_Colectivo_SignBox", (0, -0.25, 0.22 + 0.62 + 0.75), (0.08, 0.85, 0.3), "Car_Black", col)
sign_plane("Car_Colectivo_SignL", (-0.045, -0.25, 0.22 + 0.62 + 0.75), 0.82, 0.28, "x-", 0.5, 1.0, col)
sign_plane("Car_Colectivo_SignR", (0.045, -0.25, 0.22 + 0.62 + 0.75), 0.82, 0.28, "x+", 0.5, 1.0, col)
van = car("Car_Furgon", 4.9, 1.9, 1.72, None, "Car_Paint_Yellow", wheel_r=0.33, van=True)
box("Car_Furgon_SignBox", (0, 2.2, 0.22 + 1.72 + 0.16), (1.1, 0.08, 0.3), "Car_Black", van)
sign_plane("Car_Furgon_Sign", (0, 2.25, 0.22 + 1.72 + 0.16), 1.06, 0.27, "z+", 0.0, 0.5, van)
sign_plane("Car_Furgon_SignBack", (0, -2.47, 0.22 + 1.2), 1.2, 0.3, "z-", 0.0, 0.5, van)

# separar los autos en X para verlos en Blender (el juego los mueve igual)
for i, root in enumerate([o for o in sc.objects if o.type == "EMPTY"]):
    root.location.x = i * 3.0
# unir piezas de cada auto por material
for root in [o for o in sc.objects if o.type == "EMPTY"]:
    groups = {}
    for ch in root.children:
        groups.setdefault(ch.data.materials[0].name, []).append(ch)
    for key, objs in groups.items():
        if len(objs) > 1:
            bpy.ops.object.select_all(action="DESELECT")
            for o in objs:
                o.select_set(True)
            bpy.context.view_layer.objects.active = objs[0]
            bpy.ops.object.join()
        objs[0].name = root.name + "_" + key
for root in [o for o in sc.objects if o.type == "EMPTY"]:
    root.location.x = 0.0
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True)
tris = 0
for o in sc.objects:
    if o.type == "MESH":
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
print("AUTOS_OK", OUT, "triangulos", tris, sorted(MATS))

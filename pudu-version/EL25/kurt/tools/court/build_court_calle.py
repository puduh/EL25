"""EL 25 — Cancha "CALLE": un pasaje de una villa chilena (Fase 5). Diseño original, sin marcas reales.

Uso: python3 build_court_calle.py <salida.glb>
MISMAS MEDIDAS de juego que las otras canchas (ver scripts/gameplay/court.gd):
 - se juega en el pasaje: calzada entre z = -4 y 4, veredas hasta las rejas de las casas (z = -7,6 y 7,35);
 - el ARCO es el PORTÓN DE LA COCHERA de la casa del fondo (+X): 3 x 2 m. Delante tiene la cochera techada
   (dos pilares en la línea de gol, x = 9,6, el techo de policarbonato y rejas a los lados = los palos,
   el travesaño y los costados del arco). La fachada de esa casa está en x = 10,6;
 - en -X el pasaje está cerrado con reja (como tantos pasajes en Chile);
 - una CALLE CRUZA el pasaje en x = -6,5 .. 0,5 (centro x = -3): por ahí pasan los autos (scripts/gameplay/traffic.gd);
 - de fondo, mirando por la calle, la cordillera con nieve.
Todas las coordenadas de este archivo se escriben como en Godot (x, z, alto); P() las pasa a Blender (+Y = Godot -Z).
Texturas: tools/court/gen_calle_textures.py y tools/court/gen_calle_extras.py (minimarket, paradero, tapas).
[mixto-kurt] Renovación visual (2026-12): minimarket con interior, paradero de micros, detalles en las casas
(alféizares, canaletas, zócalo, protecciones, medidores), bloque de vivienda social al fondo, tapas y rejillas.
Los materiales nuevos se llaman "Calle_*" para no cambiar las otras canchas (Valparaíso usa Roof_Tiles, etc.).
Las medidas de juego NO cambian. Los detalles usan su propio azar (D) para no mover las casas de siempre.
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
random.seed(1825)
D = random.Random(2512)          # [mixto-kurt] azar aparte para los detalles nuevos

# ------------------------------------------------------------ medidas (iguales a court.gd / traffic.gd)
BACK_Z, FRONT_Z = -7.6, 7.35     # rejas de las casas = límites de la cancha
END_X = 10.6                     # fachada de la casa del portón (y la reja del pasaje en -END_X)
GX, GW, GH = 9.6, 3.0, 2.0       # línea de gol, ancho y alto del arco
ROAD_Z = 4.0                     # calzada del pasaje
LANE_X, CROSS_W = -3.0, 7.0      # calle que cruza
CX0, CX1 = LANE_X - CROSS_W / 2, LANE_X + CROSS_W / 2
SIDE_W = 2.2                     # veredas de la calle que cruza
AT = 2048.0                      # atlas
REG = {  # zonas del atlas (x, y, ancho, alto) en píxeles, desde arriba a la izquierda
    "win_a": (0, 0, 512, 512), "win_b": (512, 0, 512, 512), "win_c": (1536, 0, 512, 512),
    "door_wood": (1024, 0, 256, 512), "door_metal": (1280, 0, 256, 512),
    "porton": (0, 512, 1024, 683), "shop": (0, 1195, 1024, 256), "almacen": (0, 1536, 1024, 256),
    "sevende": (1024, 768, 512, 256), "sign_pje": (1536, 768, 512, 128), "sign_calle": (1536, 896, 512, 128),
    "pare": (1536, 512, 256, 256), "caballete": (1536, 1024, 512, 768), "ninos": (1792, 512, 256, 256),
    "num0": (1024, 1024, 256, 128), "num1": (1280, 1024, 256, 128), "num2": (1024, 1152, 256, 128), "num3": (1280, 1152, 256, 128),
}
EX = {  # [mixto-kurt] zonas de calle_extras.png (ver gen_calle_extras.py)
    "mm_sign": (0, 0, 1024, 256), "mm_posters": (0, 256, 1024, 256),
    "products_a": (0, 512, 512, 512), "products_b": (512, 512, 512, 512),
    "fridge": (1024, 0, 256, 512), "fridge2": (1280, 0, 256, 512),
    "route": (1536, 0, 256, 384), "papelero": (1792, 0, 256, 256),
    "par_head": (1024, 512, 1024, 128), "par_ad": (1536, 640, 512, 768),
    "mural": (0, 1024, 1024, 512), "manhole": (1024, 1152, 256, 256), "grate": (1280, 1152, 256, 128),
    "counter": (1024, 1408, 512, 256), "pizarra": (1536, 1408, 512, 640), "bloque_win": (0, 1536, 512, 512), "bloque_door": (512, 1536, 256, 512),
}
COLORS = ["Plaster_C0", "Plaster_C1", "Plaster_C2", "Plaster_C3", "Plaster_C4", "Plaster_C5"]


def P(x, z, h=0.0):
    return Vector((x, -z, h))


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


def obj_from_bm(name, bm, material):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    me.materials.append(mat(material))
    sc.collection.objects.link(ob)
    return ob


def gbox(name, x0, x1, z0, z1, h0, h1, material, uv_scale=2.0, bevel=0.0):
    """Caja alineada a los ejes, en coordenadas de Godot."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    c = P((x0 + x1) / 2, (z0 + z1) / 2, (h0 + h1) / 2)
    s = (abs(x1 - x0), abs(z1 - z0), h1 - h0)
    for v in bm.verts:
        v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + c
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES")
    bm.normal_update()
    world_uv(bm, uv_scale)
    return obj_from_bm(name, bm, material)


def flat(name, x0, x1, z0, z1, h, material, uv_scale=2.0, segs=(1, 1)):
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=segs[0], y_segments=segs[1], size=0.5)
    for v in bm.verts:
        x = x0 + (v.co.x + 0.5) * (x1 - x0)
        z = z0 + (v.co.y + 0.5) * (z1 - z0)
        v.co = P(x, z, h)
    bm.normal_update()
    if any(f.normal.z < 0 for f in bm.faces):
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    world_uv(bm, uv_scale)
    return obj_from_bm(name, bm, material)


def tube(name, pts, r, material, seg=8, uv_scale=1.0):
    """Tubo que pasa por varios puntos (Godot x, z, alto)."""
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = r
    curve.bevel_resolution = max(0, seg // 4 - 1)
    curve.use_fill_caps = True
    sp = curve.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        q = P(*p)
        sp.points[i].co = (q.x, q.y, q.z, 1)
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
    return ob


def wquad(name, x, z, face, w, h0, h1, material, region=None, rep=None, out=0.02, flip=False):
    """Plano vertical centrado en (x, z), que MIRA hacia `face` (vector Godot (fx, fz)).
    region = zona del atlas; rep = (repeticiones en u, en v) para texturas que se repiten."""
    f = P(face[0], face[1]).normalized()
    up = Vector((0, 0, 1))
    right = up.cross(f)
    c = P(x, z) + f * out
    corners = [c - right * w / 2 + up * h0, c + right * w / 2 + up * h0, c + right * w / 2 + up * h1, c - right * w / 2 + up * h1]
    if region:
        rx, ry, rw, rh = REG[region] if region in REG else EX[region]
        u0, u1 = rx / AT, (rx + rw) / AT
        v0, v1 = 1 - (ry + rh) / AT, 1 - ry / AT
        uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
    else:
        ru, rv = rep
        uvs = [(0, 0), (ru, 0), (ru, rv), (0, rv)]
    if flip:
        uvs = [uvs[1], uvs[0], uvs[3], uvs[2]]
    me = bpy.data.meshes.new(name)
    me.from_pydata(corners, [], [(0, 1, 2, 3)])
    l = me.uv_layers.new(name="UVMap")
    for i, lp in enumerate(me.loops):
        l.data[i].uv = uvs[lp.vertex_index]
    me.materials.append(mat(material))
    ob = bpy.data.objects.new(name, me)
    sc.collection.objects.link(ob)
    return ob


def roof(name, a0, a1, p_front, p_back, h, rise, axis, material, gable_mat):
    """Techo a dos aguas: cumbrera paralela a la calle. axis 'x' (calle a lo largo de x) o 'z'.
    p_front/p_back = coordenada perpendicular de los aleros. Las caras quedan hacia arriba."""
    def V(a, p, hh):
        return P(a, p, hh) if axis == "x" else P(p, a, hh)
    mid = (p_front + p_back) / 2
    bm = bmesh.new()
    vs = [bm.verts.new(V(a0, p_front, h)), bm.verts.new(V(a1, p_front, h)), bm.verts.new(V(a1, mid, h + rise)),
          bm.verts.new(V(a0, mid, h + rise)), bm.verts.new(V(a1, p_back, h)), bm.verts.new(V(a0, p_back, h))]
    bm.faces.new((vs[0], vs[1], vs[2], vs[3]))
    bm.faces.new((vs[3], vs[2], vs[4], vs[5]))
    bm.normal_update()
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    world_uv(bm, 2.0)
    obj_from_bm(name, bm, material)
    # frontones (triángulos de muro en los extremos)
    bm = bmesh.new()
    for a in (a0, a1):
        t = [bm.verts.new(V(a, p_front, h)), bm.verts.new(V(a, p_back, h)), bm.verts.new(V(a, mid, h + rise))]
        bm.faces.new(t)
    bm.normal_update()
    world_uv(bm, 2.0)
    obj_from_bm(name + "_Gable", bm, gable_mat)


# ================================================================ suelo
# Piso de la cancha (con UV2 para street_marks.png): x = -12..12, z = -8..8
bm = bmesh.new()
bmesh.ops.create_grid(bm, x_segments=48, y_segments=32, size=1.0)
for v in bm.verts:
    x = v.co.x * 12.0
    z = v.co.y * 8.0
    v.co = P(x, z, 0.004)
bm.normal_update()
if any(f.normal.z < 0 for f in bm.faces):
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
world_uv(bm, 3.0)
uv2 = bm.loops.layers.uv.new("UV2")
for f in bm.faces:
    for lp in f.loops:
        x, z = lp.vert.co.x, -lp.vert.co.y
        lp[uv2].uv = ((x + 12.0) / 24.0, 1.0 - (z + 8.0) / 16.0)
obj_from_bm("Street_Field", bm, "Street_Field")

flat("Ground_Yards", -70, 70, -270, 90, -0.03, "Yard_Grass", 3.0, (8, 16))
# el pasaje sigue detrás de la reja (-X) y la calle que cruza sigue hacia el fondo y hacia la cámara
flat("Road_PasajeW", -46, -12, -ROAD_Z, ROAD_Z, 0.0, "Asphalt", 4.0, (6, 2))
flat("Walk_PasajeW_B", -46, -12, BACK_Z, -ROAD_Z, 0.02, "Calle_Sidewalk", 2.0, (6, 1))
flat("Walk_PasajeW_F", -46, -12, ROAD_Z, FRONT_Z + 0.3, 0.02, "Calle_Sidewalk", 2.0, (6, 1))
for z0, z1 in ((-140, -8), (8, 75)):
    n = max(2, int(abs(z1 - z0) / 6))
    flat(f"Road_Cross_{z0}", CX0, CX1, z0, z1, 0.0, "Asphalt", 4.0, (2, n))
    flat(f"Walk_CrossW_{z0}", CX0 - SIDE_W, CX0, z0, z1, 0.06, "Calle_Sidewalk", 2.0, (1, n))
    flat(f"Walk_CrossE_{z0}", CX1, CX1 + SIDE_W, z0, z1, 0.06, "Calle_Sidewalk", 2.0, (1, n))
    gbox(f"Curb_CrossW_{z0}", CX0 - 0.15, CX0, z0, z1, -0.02, 0.1, "Concrete_Grey", 1.0)
    gbox(f"Curb_CrossE_{z0}", CX1, CX1 + 0.15, z0, z1, -0.02, 0.1, "Concrete_Grey", 1.0)
    # línea central amarilla (segmentada)
    z = z0 + 1.0
    while z < z1 - 3.0:
        flat(f"Mark_Cross_{z0}_{int(z)}", LANE_X - 0.06, LANE_X + 0.06, z, z + 3.0, 0.008, "Road_Yellow", 1.0)
        z += 6.0
# soleras del pasaje (dentro de la cancha son bajitas: 3 cm, la pelota no las nota)
for zs in (-1, 1):
    zc = zs * ROAD_Z
    for x0, x1 in ((-12.0, CX0 - 1.2), (CX1 + 1.2, END_X)):
        gbox(f"Curb_P_{zs}_{x0}", x0, x1, zc - 0.06, zc + 0.06, -0.01, 0.03, "Concrete_Grey", 1.0)
    gbox(f"Curb_PW_{zs}", -46, -12, zc - 0.07, zc + 0.07, -0.01, 0.1, "Concrete_Grey", 1.0)

# ================================================================ casas
house_count = 0


def lot(axis, fence, s, a0, a1, floors, color, *, yard=3.0, depth=9.0, reja_h=2.0, muro_h=0.5,
        tree=False, sevende=False, shop=False, zinc=False, door_left=None, gate=True):
    """Una casa con antejardín y reja. axis: la calle corre a lo largo de 'x' o 'z'.
    fence = coordenada perpendicular de la reja; s = +1 si el terreno crece hacia +perp, -1 si hacia -perp."""
    global house_count
    house_count += 1
    hid = f"H{house_count}"

    def BX(p0, p1, q0, q1, h0, h1, m, uvs=2.0, bev=0.0):  # caja: p = a lo largo, q = perpendicular
        if axis == "x":
            return gbox(hid + "_" + m, p0, p1, q0, q1, h0, h1, m, uvs, bev)
        return gbox(hid + "_" + m, q0, q1, p0, p1, h0, h1, m, uvs, bev)

    def XZ(p, q):
        return (p, q) if axis == "x" else (q, p)

    face = XZ(0, -s)          # hacia la calle
    along = a1 - a0
    mid_a = (a0 + a1) / 2
    fac = fence + s * (0.0 if shop else yard)   # fachada
    back = fac + s * depth
    h = 2.65 * floors if not shop else 3.0
    q0, q1 = sorted((fac, back))
    if not shop:
        BX(a0 + 0.05, a1 - 0.05, q0, q1, 0.0, h, color)
    if shop:
        # almacén de barrio: fachada que sube como "frontón" sobre el techo plano, con el letrero pintado
        # (antes el letrero quedaba bajo el alero del techo de tejas y lo atravesaba)
        qp0, qp1 = sorted((fac, fac + s * 0.22))
        BX(a0 + 0.05, a1 - 0.05, qp0, qp1, h, h + 1.35, color, 1.0)
        qr0, qr1 = sorted((fac + s * 0.2, back + s * 0.3))
        BX(a0, a1, qr0, qr1, h, h + 0.08, "Calle_Zinc", 1.0)
    else:
        roof(hid + "_Roof", a0 - 0.25, a1 + 0.25, fac - s * 0.45, back + s * 0.45, h, 1.5 if not zinc else 0.6, axis,
             "Calle_Zinc" if zinc else "Calle_Tiles", color)
    # ventanas y puerta en la fachada
    door_at = a0 + 1.4 if (door_left if door_left is not None else random.random() < 0.5) else a1 - 1.4
    if shop:
        minimarket(hid, a0, a1, fac, back, h, color)   # [mixto-kurt] fachada con vitrina, interior y letrero
    else:
        x, z = XZ(door_at, fac)
        wquad(hid + "_Door", x, z, face, 0.95, 0.0, 2.05, "Calle_Atlas", random.choice(["door_wood", "door_metal"]))
        x, z = XZ(door_at + (0.75 if door_at < mid_a else -0.75), fac)
        wquad(hid + "_Num", x, z, face, 0.3, 2.1, 2.25, "Calle_Atlas", random.choice(["num0", "num1", "num2", "num3"]))
        span = [a0 + 0.9, a1 - 0.9]
        cands = [a for a in [a0 + along * k / 4 for k in (1, 2, 3)] if abs(a - door_at) > 1.5 and span[0] < a < span[1]]
        win = random.choice(["win_a", "win_b"])
        for a in cands[:2]:
            x, z = XZ(a, fac)
            wquad(hid + "_Win", x, z, face, 1.45, 0.9, 2.2, "Calle_Atlas", win)
    if floors >= 2:
        for a in (a0 + along * 0.3, a0 + along * 0.7):
            x, z = XZ(a, fac)
            wquad(hid + "_Win2", x, z, face, 1.3, 3.5, 4.7, "Calle_Atlas", "win_c")
    if shop:
        return
    house_details(hid, axis, s, a0, a1, fac, h, floors, door_at, cands[:2], zinc)   # [mixto-kurt]
    # reja con muro bajo y pilares
    qf0, qf1 = sorted((fence, fence + s * 0.22))
    fence_mat = "Calle_Brick" if D.random() < 0.35 else color   # [mixto-kurt] algunos muros de ladrillo
    BX(a0, a1, qf0, qf1, 0.0, muro_h, fence_mat, 1.0)
    for a in (a0, a1):
        BX(a - 0.16, a + 0.16, qf0 - 0.05, qf1 + 0.05, 0.0, reja_h + 0.15, fence_mat, 1.0, 0.01)
    gate_w = 2.6 if gate and along > 6.0 else 0.0
    ga = a1 - 0.35 - gate_w / 2 if door_at > mid_a else a0 + 0.35 + gate_w / 2
    segs = [(a0 + 0.16, a1 - 0.16)]
    for (p0, p1) in segs:
        x, z = XZ((p0 + p1) / 2, fence + s * 0.11)
        wquad(hid + "_Reja", x, z, face, p1 - p0, muro_h, reja_h, "Reja", rep=(p1 - p0, 1.0), out=0.0)
    if sevende:
        x, z = XZ(mid_a, fence)
        wquad(hid + "_SeVende", x, z, face, 0.9, 1.0, 1.45, "Calle_Atlas", "sevende", out=0.05)
    if tree:
        x, z = XZ(random.uniform(a0 + 1.2, a1 - 1.2), fence + s * yard * 0.5)
        make_tree(hid + "_Tree", x, z, random.uniform(3.6, 5.2), random.uniform(1.3, 1.9))


# ================================================================ [mixto-kurt] detalles de las casas
def house_details(hid, axis, s, a0, a1, fac, h, floors, door_at, wins, zinc):
    """Zócalo, alféizares, dinteles, protecciones, canaleta con bajada, tapacán, medidor y antena.
    Todo con el azar D (no mueve las casas). Nada sale más allá de la reja: no toca la cancha."""
    def BX(p0, p1, q0, q1, h0, h1, m, uvs=1.0):
        q0, q1 = sorted((q0, q1))
        if axis == "x":
            return gbox(hid + "_" + m, p0, p1, q0, q1, h0, h1, m, uvs)
        return gbox(hid + "_" + m, q0, q1, p0, p1, h0, h1, m, uvs)

    def XZ(p, q):
        return (p, q) if axis == "x" else (q, p)

    face = XZ(0, -s)
    out = -s  # hacia la calle
    BX(a0 + 0.04, a1 - 0.04, fac + out * 0.03, fac - out * 0.02, 0.0, 0.45, "Plinth")          # zócalo con humedad
    grill = D.random() < 0.55
    for a in wins:
        BX(a - 0.82, a + 0.82, fac + out * 0.09, fac - out * 0.02, 0.8, 0.88, "Trim")         # alféizar
        BX(a - 0.8, a + 0.8, fac + out * 0.05, fac - out * 0.02, 2.2, 2.3, "Trim")            # dintel
        if grill:
            x, z = XZ(a, fac)
            wquad(hid + "_WinGrill", x, z, face, 1.55, 0.88, 2.2, "Reja", rep=(1.55, 0.66), out=0.1)
    if floors >= 2:
        along = a1 - a0
        for a in (a0 + along * 0.3, a0 + along * 0.7):
            BX(a - 0.72, a + 0.72, fac + out * 0.08, fac - out * 0.02, 3.42, 3.5, "Trim")
    # tapacán y canaleta en el alero de adelante (el alero sale 0,45 m)
    BX(a0 - 0.25, a1 + 0.25, fac + out * 0.47, fac + out * 0.43, h - 0.14, h + 0.02, "Trim")
    if not zinc or D.random() < 0.5:
        x0, z0 = XZ(a0 - 0.2, fac + out * 0.52)
        x1, z1 = XZ(a1 + 0.2, fac + out * 0.52)
        tube(hid + "_Gutter", [(x0, z0, h - 0.06), (x1, z1, h - 0.06)], 0.05, "Metal_Plain", 6)
        pa = a0 + 0.15 if D.random() < 0.5 else a1 - 0.15
        xa, za = XZ(pa, fac + out * 0.52)
        xb, zb = XZ(pa, fac + out * 0.06)
        tube(hid + "_Downpipe", [(xa, za, h - 0.06), (xb, zb, h - 0.35), (xb, zb, 0.05)], 0.04, "Metal_Plain", 6)
    # medidor de luz al lado de la puerta
    md = door_at + (-0.95 if D.random() < 0.5 else 0.95)
    BX(md - 0.18, md + 0.18, fac + out * 0.14, fac, 1.25, 1.7, "Metal_Painted", 0.5)
    if D.random() < 0.35:  # antena de televisión en el techo
        ax, az = XZ(a0 + (a1 - a0) * D.uniform(0.25, 0.75), fac - out * 2.5)
        tube(hid + "_Antenna", [(ax, az, h + 0.6), (ax, az, h + 2.6)], 0.02, "Metal_Plain", 4)
        tube(hid + "_AntennaBar", [(ax - 0.5, az, h + 2.3), (ax + 0.5, az, h + 2.3)], 0.012, "Metal_Plain", 4)


# ================================================================ [mixto-kurt] el minimarket de la esquina
def minimarket(hid, a0, a1, fac, back, h, color):
    """Reemplaza al almacén plano. Fila del fondo (calle a lo largo de x, mira a +Z): fachada en z = fac (la
    reja del fondo, que ya es el muro de la cancha; nada sale hacia el pasaje). Interior de ~3,6 m de fondo."""
    zi = fac - 3.8                       # pared del fondo del local
    t = 0.2                              # grosor de muros
    xl, xr = a0 + 0.05, a1 - 0.05
    # cuerpo: muros laterales, bloque de atrás (bodega) y muro de adelante con la vitrina y la puerta
    gbox(hid + "_WallL", xl, xl + t, back, fac, 0.0, h, color)
    gbox(hid + "_WallR", xr - t, xr, back, fac, 0.0, h, color)
    gbox(hid + "_Bodega", xl, xr, back, zi, 0.0, h, color)
    v0, v1 = xl + 0.45, xl + 3.25        # vitrina
    d0, d1 = v1 + 0.25, v1 + 1.25        # puerta
    zf = fac - t
    for (p0, p1, h0, h1) in ((xl + t, v0, 0.0, h), (v0, v1, 0.0, 0.6), (v1, d0, 0.0, h), (d1, xr - t, 0.0, h),
                             (v0, d1, 2.3, h)):
        gbox(hid + "_Front", p0, p1, zf, fac, h0, h1, color)
    gbox(hid + "_Plinth", xl, xr, fac, fac + 0.03, 0.0, 0.4, "Plinth")
    gbox(hid + "_Sill", v0 - 0.05, v1 + 0.05, fac - 0.05, fac + 0.08, 0.55, 0.62, "Trim")
    # vidrios, marcos y carteles
    wquad(hid + "_Glass", (v0 + v1) / 2, fac - 0.1, (0, 1), v1 - v0, 0.6, 2.3, "Glass_Shop", rep=(1, 1), out=0.0)
    wquad(hid + "_DoorGlass", (d0 + d1) / 2, fac - 0.1, (0, 1), d1 - d0, 0.0, 2.3, "Glass_Shop", rep=(1, 1), out=0.0)
    for x in (v0, (v0 + v1) / 2, v1, d0, d1):
        gbox(hid + "_Frame", x - 0.03, x + 0.03, fac - 0.13, fac - 0.07, 0.0 if x >= d0 else 0.6, 2.3, "Metal_Plain")
    gbox(hid + "_DoorBar", d0, d1, fac - 0.13, fac - 0.07, 1.0, 1.06, "Metal_Plain")
    wquad(hid + "_Posters", (v0 + v1) / 2, fac - 0.1, (0, 1), v1 - v0 - 0.1, 1.45, 2.15, "Calle_Extras", "mm_posters", out=0.012)
    # cortina metálica enrollada arriba de la vitrina y de la puerta, con sus guías
    tube(hid + "_ShutterRoll", [(v0 - 0.05, fac + 0.13, 2.47), (d1 + 0.05, fac + 0.13, 2.47)], 0.13, "Calle_Shutter", 10)
    for x in (v0 - 0.06, v1 + 0.06, d0 - 0.06, d1 + 0.06):
        gbox(hid + "_Guide", x - 0.03, x + 0.03, fac, fac + 0.06, 0.0, 2.35, "Metal_Plain")
    # letrero en cajón sobre el frontón
    gbox(hid + "_SignBox", xl + 0.15, xr - 0.15, fac, fac + 0.14, h + 0.08, h + 1.28, "Metal_Painted")
    wquad(hid + "_Sign", (xl + xr) / 2, fac + 0.14, (0, 1), xr - xl - 0.34, h + 0.1, h + 1.26, "Calle_Extras", "mm_sign", out=0.005)
    # interior: piso, cielo con lámpara, repisas, refrigeradores con luz y el mesón
    flat(hid + "_IFloor", xl + t, xr - t, zi, zf, 0.015, "Interior_Floor", 0.6)
    gbox(hid + "_Ceiling", xl + t, xr - t, zi, zf, h - 0.12, h - 0.05, "Interior_Wall")
    gbox(hid + "_Lamp", xl + 0.9, xr - 0.9, zi + 1.4, zi + 1.6, h - 0.17, h - 0.12, "Lamp_Emit")
    wquad(hid + "_ShelfBack", xl + t + 1.35, zi, (0, 1), 2.6, 0.05, 2.25, "Calle_Extras", "products_a", out=0.01)
    wquad(hid + "_ShelfLeft", xl + t, (zi + zf) / 2, (1, 0), zf - zi - 0.3, 0.05, 2.2, "Calle_Extras", "products_b", out=0.01)
    gbox(hid + "_Island", xl + 0.9, xl + 2.5, zi + 1.7, zi + 2.1, 0.0, 1.45, "Interior_Wall")
    wquad(hid + "_IslandFront", xl + 1.7, zi + 2.1, (0, 1), 1.6, 0.05, 1.42, "Calle_Extras", "products_b", out=0.01, flip=True)
    for k, reg in enumerate(("fridge", "fridge2")):
        x0 = xr - t - 0.05 - (k + 1) * 0.8
        gbox(hid + f"_Fridge{k}", x0, x0 + 0.76, zi, zi + 0.7, 0.0, 2.05, "Metal_Plain")
        wquad(hid + f"_FridgeGlass{k}", x0 + 0.38, zi + 0.7, (0, 1), 0.7, 0.05, 1.95, "Calle_Extras_Glow", reg, out=0.01)
    gbox(hid + "_Counter", xr - t - 0.7, xr - t, zi + 1.0, zf - 0.5, 0.0, 1.0, "Interior_Wall")
    wquad(hid + "_CounterFront", xr - t - 0.7, (zi + 1.0 + zf - 0.5) / 2, (-1, 0), zf - 0.5 - zi - 1.0, 0.0, 1.0,
          "Calle_Extras", "counter", out=0.01)
    gbox(hid + "_Register", xr - t - 0.55, xr - t - 0.2, zf - 1.3, zf - 0.95, 1.0, 1.22, "Metal_Painted")
    # mural pintado en el costado que da a la calle que cruza (lo ve el que espera micro)
    wquad(hid + "_Mural", xl, fac - 2.35, (-1, 0), 4.3, 0.35, 2.5, "Calle_Extras", "mural", out=0.01)


def fquad(name, x, z, w, d, h, material, region):
    """[mixto-kurt] Plano horizontal (tapas, rejillas) centrado en (x, z), con una zona de calle_extras.png."""
    rx, ry, rw, rh = EX[region]
    u0, u1, v0, v1 = rx / AT, (rx + rw) / AT, 1 - (ry + rh) / AT, 1 - ry / AT
    me = bpy.data.meshes.new(name)
    me.from_pydata([P(x - w / 2, z + d / 2, h), P(x + w / 2, z + d / 2, h), P(x + w / 2, z - d / 2, h),
                    P(x - w / 2, z - d / 2, h)], [], [(0, 1, 2, 3)])
    l = me.uv_layers.new(name="UVMap")
    uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
    for i, lp in enumerate(me.loops):
        l.data[i].uv = uvs[lp.vertex_index]
    me.materials.append(mat(material))
    ob = bpy.data.objects.new(name, me)
    sc.collection.objects.link(ob)
    return ob


def make_tree(name, x, z, h, r):
    tube(name + "_Trunk", [(x, z, 0), (x + random.uniform(-0.2, 0.2), z + random.uniform(-0.2, 0.2), h * 0.62)], 0.12, "Bark", 6)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r)
    c = P(x, z, h - r * 0.5)
    for v in bm.verts:
        k = 1.0 + random.uniform(-0.22, 0.18)
        v.co = Vector((v.co.x * k, v.co.y * k, v.co.z * k * 0.8)) + c
    bm.normal_update()
    world_uv(bm, 1.5)
    obj_from_bm(name + "_Leaves", bm, "Tree_Leaves")


def lots_along(axis, fence, s, start, end, width_range, floors_choices, **kw):
    a = start
    step = 1 if end > start else -1
    while (end - a) * step > 4.0:
        w = random.uniform(*width_range)
        b = a + step * w
        if (end - b) * step < 4.0:
            b = end
        lo, hi = sorted((a, b))
        lot(axis, fence, s, lo, hi, random.choice(floors_choices), random.choice(COLORS),
            tree=random.random() < kw.get("tree_p", 0.35), zinc=random.random() < 0.3,
            **{k: v for k, v in kw.items() if k != "tree_p"})
        a = b


# ---- pasaje, fila del fondo (detrás de la reja z = -7,6; las casas miran a +Z)
lots_along("x", BACK_Z, -1, CX0 - SIDE_W, -46, (7.0, 9.0), [1, 2])
lot("x", BACK_Z, -1, CX1 + SIDE_W, CX1 + SIDE_W + 5.2, 1, "Plaster_C3", shop=True)        # el almacén de la esquina
lot("x", BACK_Z, -1, CX1 + SIDE_W + 5.2, 13.6, 2, "Plaster_C1", tree=True, sevende=True)
lots_along("x", BACK_Z, -1, 13.6, 34, (7.0, 9.0), [1, 2])
# ---- pasaje, fila de adelante (lado de la cámara: rejas bajas, casas de un piso, sin árboles que tapen)
lots_along("x", FRONT_Z, 1, CX0 - SIDE_W, -46, (7.0, 9.0), [1], reja_h=1.25, muro_h=0.4, tree_p=0.0)
lots_along("x", FRONT_Z, 1, CX1 + SIDE_W, 34, (7.0, 9.0), [1], reja_h=1.25, muro_h=0.4, tree_p=0.0)
# ---- calle que cruza: casas mirando a la calle, hacia el fondo (la vista a la cordillera) y hacia la cámara
lots_along("z", CX0 - SIDE_W, -1, -21, -132, (7.5, 10.0), [1, 2], tree_p=0.55)
lots_along("z", CX1 + SIDE_W, 1, -21, -132, (7.5, 10.0), [1, 2], tree_p=0.55)
lots_along("z", CX0 - SIDE_W, -1, 21, 72, (7.5, 10.0), [1], tree_p=0.3)
lots_along("z", CX1 + SIDE_W, 1, 21, 72, (7.5, 10.0), [1], tree_p=0.3)
# fondo del pasaje detrás de la reja (-X): una casa de dos pisos cierra la vista
lot("z", -46, -1, -7.6, 7.6, 2, "Plaster_C2", yard=1.0, gate=False)
# árboles en la vereda de la calle que cruza (lejos de la cancha)
for zz in range(-30, -130, -14):
    make_tree(f"StreetTree_W{zz}", CX0 - 1.0, zz + random.uniform(-2, 2), random.uniform(5, 7), random.uniform(1.6, 2.3))
    make_tree(f"StreetTree_E{zz}", CX1 + 1.0, zz - 7 + random.uniform(-2, 2), random.uniform(5, 7), random.uniform(1.6, 2.3))

# ================================================================ LA CASA DEL PORTÓN (+X): el arco
HX1 = 19.0
gbox("EndHouse", END_X, HX1, BACK_Z - 0.4, FRONT_Z + 0.4, 0.0, 5.3, "Plaster_C4", 2.0)
roof("EndHouse_Roof", BACK_Z - 0.7, FRONT_Z + 0.7, END_X - 0.5, HX1 + 0.5, 5.3, 1.6, "z", "Calle_Tiles", "Plaster_C4")
# el portón (objeto aparte: tiembla con los goles — scripts/visual/street_vfx.gd)
wquad("Garage_Door", END_X, 0.0, (-1, 0), GW + 0.06, 0.0, GH + 0.02, "Calle_Atlas", "porton", out=0.03)
gbox("Garage_Lintel", END_X - 0.08, END_X, -GW / 2 - 0.2, GW / 2 + 0.2, GH + 0.02, GH + 0.3, "Concrete_Grey", 1.0)
for zs in (-1, 1):
    gbox(f"Garage_Jamb{zs}", END_X - 0.08, END_X, zs * (GW / 2 + 0.03) - 0.1, zs * (GW / 2 + 0.03) + 0.1, 0.0, GH + 0.3, "Concrete_Grey", 1.0)
# cochera techada delante del portón: pilares = palos, viga = travesaño, rejas a los lados = costados del arco
for zs in (-1, 1):
    tube(f"Carport_Post{zs}", [(GX, zs * GW / 2, 0.0), (GX, zs * GW / 2, GH + 0.05)], 0.05, "Metal_Goal", 12)
    tube(f"Carport_SideTop{zs}", [(GX, zs * GW / 2, GH), (END_X, zs * GW / 2, GH + 0.25)], 0.03, "Metal_Goal", 8)
    tube(f"Carport_SideLow{zs}", [(GX, zs * GW / 2, 0.06), (END_X, zs * GW / 2, 0.06)], 0.025, "Metal_Goal", 8)
    wquad(f"Carport_Reja{zs}", (GX + END_X) / 2, zs * (GW / 2 + 0.02), (0, zs), END_X - GX, 0.08, GH, "Reja",
          rep=(END_X - GX, 1.0), out=0.0)
tube("Carport_Beam", [(GX, -GW / 2 - 0.1, GH), (GX, GW / 2 + 0.1, GH)], 0.05, "Metal_Goal", 12)
bm = bmesh.new()
vs = [bm.verts.new(P(GX - 0.08, -GW / 2 - 0.15, GH + 0.05)), bm.verts.new(P(GX - 0.08, GW / 2 + 0.15, GH + 0.05)),
      bm.verts.new(P(END_X, GW / 2 + 0.15, GH + 0.3)), bm.verts.new(P(END_X, -GW / 2 - 0.15, GH + 0.3))]
pf = bm.faces.new(vs)
bm.normal_update()
if pf.normal.z < 0:
    pf.normal_flip()
world_uv(bm, 1.0)
obj_from_bm("Carport_Roof", bm, "Polycarbonate")
# resto de la fachada: puerta, ventanas, medidor, número; segundo piso con dos ventanas
wquad("EndHouse_Door", END_X, 4.6, (-1, 0), 0.95, 0.0, 2.05, "Calle_Atlas", "door_wood")
wquad("EndHouse_Num", END_X, 3.9, (-1, 0), 0.32, 2.1, 2.26, "Calle_Atlas", "num1")
wquad("EndHouse_Win0", END_X, -4.4, (-1, 0), 1.6, 0.9, 2.2, "Calle_Atlas", "win_a")
for k, z in enumerate((-4.6, -0.9, 2.8)):
    wquad(f"EndHouse_Win2_{k}", END_X, z, (-1, 0), 1.4, 3.3, 4.6, "Calle_Atlas", "win_c")
gbox("EndHouse_Meter", END_X - 0.12, END_X, 6.2, 6.7, 1.2, 1.8, "Metal_Painted", 0.5)

# ================================================================ reja que cierra el pasaje (-X)
gx = -END_X
zs_list = [BACK_Z + (FRONT_Z - BACK_Z) * k / 5 for k in range(6)]
for k, z in enumerate(zs_list):
    gbox(f"Gate_Pillar{k}", gx - 0.32, gx, z - 0.16, z + 0.16, 0.0, 2.6, "Concrete_Grey", 1.0, 0.01)
wquad("Gate_Reja", gx - 0.16, (BACK_Z + FRONT_Z) / 2, (1, 0), FRONT_Z - BACK_Z, 0.12, 2.45, "Reja",
      rep=(FRONT_Z - BACK_Z, 1.0), out=0.0)
tube("Gate_Rail", [(gx - 0.16, BACK_Z, 2.45), (gx - 0.16, FRONT_Z, 2.45)], 0.035, "Metal_Painted", 8)

# ================================================================ señales y letreros
def sign_post(name, x, z, h, panels):
    """panels: [(region, face (fx, fz), ancho, alto)] montados arriba del poste."""
    tube(name + "_Pole", [(x, z, 0), (x, z, h + 0.1)], 0.04, "Metal_Plain", 8)
    hh = h
    for region, face, w, ht in panels:
        wquad(f"{name}_{region}", x, z, face, w, hh - ht, hh, "Calle_Atlas", region, out=0.05)
        wquad(f"{name}_{region}_Back", x, z, (-face[0], -face[1]), w, hh - ht, hh, "Metal_Plain", rep=(1, 1), out=0.04)
        hh -= ht + 0.05


# esquinas del almacén y del frente (en el borde, pegadas a las rejas: no estorban)
sign_post("SignA", CX1 + 0.35, BACK_Z + 0.15, 2.9, [("sign_pje", (1, 0), 1.2, 0.3), ("sign_calle", (0, 1), 1.2, 0.3)])
sign_post("SignPare", CX1 + 0.35, FRONT_Z - 0.15, 2.3, [("pare", (1, 0), 0.75, 0.75)])
sign_post("SignPare2", CX0 - 0.35, BACK_Z + 0.15, 2.3, [("pare", (-1, 0), 0.75, 0.75)])
sign_post("SignNinos", CX0 - 0.6, -24.0, 2.5, [("ninos", (0, -1), 0.9, 0.9)])
sign_post("SignNinos2", CX1 + 0.6, 24.0, 2.5, [("ninos", (0, 1), 0.9, 0.9)])

# caballete del almacén en la vereda de la calle que cruza (fuera de la cancha), mirando al pasaje
def caballete(name, x, z, face):
    f = P(face[0], face[1]).normalized()
    up = Vector((0, 0, 1))
    right = up.cross(f)
    base = P(x, z)
    w, top, spread = 0.62, 1.02, 0.3
    for k, sgn in enumerate((1, -1)):  # cara de adelante y de atrás (las dos con la lista)
        foot = base + f * spread * sgn
        tp = base + up * top
        corners = [foot - right * w / 2, foot + right * w / 2, tp + right * w / 2, tp - right * w / 2]
        if sgn < 0:
            corners = [corners[1], corners[0], corners[3], corners[2]]
        rx, ry, rw, rh = EX["pizarra"]   # [mixto-kurt] pizarra de Don Lucho (antes: REG["caballete"])
        uvs = [(rx / AT, 1 - (ry + rh) / AT), ((rx + rw) / AT, 1 - (ry + rh) / AT), ((rx + rw) / AT, 1 - ry / AT), (rx / AT, 1 - ry / AT)]
        me = bpy.data.meshes.new(name)
        me.from_pydata(corners, [], [(0, 1, 2, 3)])
        l = me.uv_layers.new(name="UVMap")
        for i, lp in enumerate(me.loops):
            l.data[i].uv = uvs[lp.vertex_index]
        me.materials.append(mat("Calle_Extras"))
        ob = bpy.data.objects.new(f"{name}_{k}", me)
        sc.collection.objects.link(ob)
        for sx in (-1, 1):  # patas
            a = foot + right * sx * (w / 2 + 0.02)
            b = tp + right * sx * (w / 2 + 0.02)
            tube(f"{name}_Leg{k}{sx}", [(a.x, -a.y, -0.0), (b.x, -b.y, b.z)], 0.018, "Wood", 4)


caballete("Caballete", CX1 + 1.1, BACK_Z - 1.6, (0.35, 1.0))

# ================================================================ [mixto-kurt] paradero de micros
# En la vereda de la calle que cruza, pegado al costado del minimarket y DETRÁS de la reja del fondo (fuera de la
# cancha y lejos del carril del auto, x = -3). Mira hacia la calle (-X). Como los de Santiago: tubo gris verdoso,
# techo de policarbonato, franja con el nombre de la parada, panel de afiches, banca perforada y señal con recorridos.
PX0, PX1 = CX1 + 0.45, CX1 + 1.85        # poste de adelante / de atrás (vereda: CX1 .. CX1 + 2,2)
PZ0, PZ1 = BACK_Z - 4.2, BACK_Z - 7.7    # de -11,8 a -15,3
flat("Paradero_Slab", CX1 + 0.1, CX1 + SIDE_W, PZ1 - 0.3, PZ0 + 0.3, 0.07, "Concrete_Grey", 1.0)
for x, top in ((PX0, 2.5), (PX1, 2.62)):
    for z in (PZ0, PZ1):
        tube(f"Paradero_Post{x}{z}", [(x, z, 0.07), (x, z, top)], 0.045, "Calle_Paradero", 8)
        gbox(f"Paradero_Plate{x}{z}", x - 0.11, x + 0.11, z - 0.11, z + 0.11, 0.07, 0.09, "Calle_Paradero")
    tube(f"Paradero_Rail{x}", [(x, PZ0 - 0.05, top), (x, PZ1 + 0.05, top)], 0.04, "Calle_Paradero", 8)
for z in (PZ0, (PZ0 + PZ1) / 2, PZ1):
    tube(f"Paradero_Rib{z}", [(PX0 - 0.15, z, 2.5), (PX1 + 0.1, z, 2.62)], 0.03, "Calle_Paradero", 6)
bm = bmesh.new()
vs = [bm.verts.new(P(PX0 - 0.2, PZ0 + 0.1, 2.53)), bm.verts.new(P(PX0 - 0.2, PZ1 - 0.1, 2.53)),
      bm.verts.new(P(PX1 + 0.15, PZ1 - 0.1, 2.66)), bm.verts.new(P(PX1 + 0.15, PZ0 + 0.1, 2.66))]
pf = bm.faces.new(vs)
bm.normal_update()
if pf.normal.z < 0:
    pf.normal_flip()
world_uv(bm, 1.0)
obj_from_bm("Paradero_Roof", bm, "Polycarbonate")
gbox("Paradero_Trim", PX0 - 0.24, PX0 - 0.18, PZ1 - 0.12, PZ0 + 0.12, 2.3, 2.56, "Calle_Paradero")
wquad("Paradero_Head", PX0 - 0.24, (PZ0 + PZ1) / 2, (-1, 0), PZ0 - PZ1 + 0.2, 2.3, 2.56, "Calle_Extras", "par_head", out=0.005)
wquad("Paradero_Back", PX1 + 0.02, (PZ0 + PZ1) / 2, (-1, 0), PZ0 - PZ1 - 0.1, 0.35, 2.25, "Polycarbonate", rep=(1, 1), out=0.0)
# panel de afiches en el extremo que da hacia la cámara (+Z ve el pasaje) y por detrás también
gbox("Paradero_AdFrame", PX0 + 0.25, PX1, PZ0 - 0.04, PZ0 + 0.04, 0.25, 2.25, "Calle_Paradero")
wquad("Paradero_Ad", (PX0 + 0.25 + PX1) / 2, PZ0, (0, 1), PX1 - PX0 - 0.35, 0.32, 2.18, "Calle_Extras", "par_ad", out=0.045)
wquad("Paradero_Ad2", (PX0 + 0.25 + PX1) / 2, PZ0, (0, -1), PX1 - PX0 - 0.35, 0.32, 2.18, "Calle_Extras", "par_ad", out=0.045)
# banca perforada
gbox("Paradero_Bench", PX1 - 0.5, PX1 - 0.08, PZ0 - 0.6, PZ1 + 0.4, 0.44, 0.48, "Calle_Paradero")
for z in (PZ0 - 0.75, PZ1 + 0.55):
    gbox(f"Paradero_BenchLeg{z}", PX1 - 0.45, PX1 - 0.13, z - 0.03, z + 0.03, 0.07, 0.44, "Calle_Paradero")
# señal de parada con los recorridos (inventados) y un papelero
tube("Paradero_SignPole", [(CX1 + 0.3, PZ1 - 0.7, 0.07), (CX1 + 0.3, PZ1 - 0.7, 2.95)], 0.035, "Metal_Plain", 6)
wquad("Paradero_Route", CX1 + 0.3, PZ1 - 0.7, (0, 1), 0.5, 2.1, 2.85, "Calle_Extras", "route", out=0.04)
wquad("Paradero_RouteB", CX1 + 0.3, PZ1 - 0.7, (0, -1), 0.5, 2.1, 2.85, "Metal_Plain", rep=(1, 1), out=0.035)
tube("Papelero_Pole", [(CX1 + 0.3, PZ0 + 0.45, 0.07), (CX1 + 0.3, PZ0 + 0.45, 1.0)], 0.03, "Metal_Plain", 6)
tube("Papelero", [(CX1 + 0.3, PZ0 + 0.45, 0.45), (CX1 + 0.3, PZ0 + 0.45, 0.95)], 0.2, "Calle_Bin", 10)
# contenedor de basura verde con ruedas, al final del paradero
gbox("Contenedor", CX1 + 1.05, CX1 + 2.05, PZ1 - 1.0, PZ1 - 2.1, 0.12, 1.08, "Calle_Bin", 1.0, 0.03)
gbox("Contenedor_Tapa", CX1 + 1.0, CX1 + 2.12, PZ1 - 0.95, PZ1 - 2.15, 1.08, 1.16, "Calle_Bin", 1.0, 0.02)
for zz in (PZ1 - 1.15, PZ1 - 1.95):
    tube(f"Contenedor_Rueda{zz}", [(CX1 + 1.2, zz, 0.12), (CX1 + 1.9, zz, 0.12)], 0.06, "Cable", 6)

# ================================================================ [mixto-kurt] tapas y rejillas (planas, sin choque)
fquad("Tapa1", LANE_X + 1.6, 0.8, 0.75, 0.75, 0.0095, "Calle_Extras", "manhole")
fquad("Tapa2", LANE_X - 1.2, -22.0, 0.75, 0.75, 0.012, "Calle_Extras", "manhole")
fquad("Tapa3", LANE_X + 1.0, 18.0, 0.75, 0.75, 0.012, "Calle_Extras", "manhole")
for i, (x, z) in enumerate(((CX0 + 0.45, -3.6), (CX1 - 0.45, 3.6), (CX0 + 0.45, -14.0), (CX1 - 0.45, 12.0))):
    fquad(f"Rejilla{i}", x, z, 0.4, 0.8, 0.0095 if abs(z) < 8 else 0.012, "Calle_Extras", "grate")

# ================================================================ [mixto-kurt] bloque de vivienda social (fondo, -X)
# 4 pisos, rojo gastado, ventanas con protección negra y una ampliación de madera en un balcón (foto de referencia 1).
# Queda detrás de las casas de la calle que cruza: se asoma por encima de ellas, lejos del juego.
BXa, BXb, BZa, BZb = -36.0, -22.5, -30.0, -22.5
gbox("Bloque", BXa, BXb, BZa, BZb, 0.0, 11.0, "Calle_Bloque", 2.0)
gbox("Bloque_Cornisa", BXa - 0.15, BXb + 0.15, BZa - 0.15, BZb + 0.15, 11.0, 11.35, "Trim", 1.0)
for fl in range(4):
    y0 = 0.9 + fl * 2.7
    for k in range(5):
        x = BXa + 1.4 + k * (BXb - BXa - 2.8) / 4
        if fl == 0 and k == 2:
            wquad(f"Bloque_Door{k}", x, BZb, (0, 1), 1.0, 0.0, 2.1, "Calle_Extras", "bloque_door", out=0.02)
            continue
        wquad(f"Bloque_Win{fl}_{k}", x, BZb, (0, 1), 1.5, y0, y0 + 1.5, "Calle_Extras", "bloque_win", out=0.02)
    gbox(f"Bloque_Losa{fl}", BXa, BXb, BZb, BZb + 0.12, 2.6 + fl * 2.7, 2.72 + fl * 2.7, "Trim")
for fl in range(1, 4):
    for k in range(3):
        z = BZa + 1.5 + k * 2.4
        wquad(f"Bloque_WinS{fl}_{k}", BXb, z, (1, 0), 1.4, 0.9 + fl * 2.7, 2.3 + fl * 2.7, "Calle_Extras", "bloque_win", out=0.02)
# ampliación de madera colgada en el 2.o piso y balcón con reja negra en el 3.o
gbox("Bloque_Ampliacion", BXa + 4.0, BXa + 7.4, BZb, BZb + 1.3, 3.0, 5.4, "Calle_Planks", 1.0)
gbox("Bloque_AmpTecho", BXa + 3.9, BXa + 7.5, BZb - 0.1, BZb + 1.45, 5.4, 5.5, "Calle_Zinc", 1.0)
gbox("Bloque_Balcon", BXb - 6.0, BXb - 2.5, BZb, BZb + 1.1, 5.6, 5.72, "Trim")
wquad("Bloque_BalconReja", BXb - 4.25, BZb + 1.1, (0, 1), 3.5, 5.72, 6.7, "Reja", rep=(3.5, 0.8), out=0.0)

# ================================================================ postes de luz y cables (el tendido)
# Solo en la vereda del fondo: del lado de la cámara los postes y cables tapaban el juego.
POLES = [(-24.0, BACK_Z - 0.35), (-13.5, BACK_Z - 0.35), (CX1 + 0.6, BACK_Z - 0.35 - SIDE_W), (14.5, BACK_Z - 0.35), (26.0, BACK_Z - 0.35)]
for i, (x, z) in enumerate(POLES):
    tube(f"Pole{i}", [(x, z, 0), (x, z, 8.6)], 0.14, "Concrete_Grey", 8)
    gbox(f"Pole{i}_Cross", x - 0.7, x + 0.7, z - 0.06, z + 0.06, 8.0, 8.12, "Wood", 1.0)
    # brazo con luminaria hacia la calle
    dz = 1 if z < 0 else -1
    tube(f"Pole{i}_Arm", [(x, z, 7.2), (x, z + dz * 1.6, 7.5)], 0.04, "Metal_Plain", 6)
    gbox(f"Pole{i}_Lamp", x - 0.18, x + 0.18, z + dz * 1.6 - 0.25, z + dz * 1.6 + 0.25, 7.35, 7.5, "Metal_Plain", 1.0)
cross_poles = [(CX0 - 0.6, zz) for zz in range(-20, -135, -22)] + [(CX1 + 0.6, zz) for zz in range(-31, -135, -22)]
for i, (x, z) in enumerate(cross_poles):
    tube(f"CPole{i}", [(x, z, 0), (x, z, 8.6)], 0.14, "Concrete_Grey", 8)


def cable(name, a, b, sag):
    pts = []
    for k in range(11):
        t = k / 10
        p = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t - sag * 4 * t * (1 - t))
        pts.append(p)
    tube(name, pts, 0.012, "Cable", 4)


row = sorted(POLES)
for i in range(len(row) - 1):
    for k, hh in enumerate((8.05, 7.75, 7.45)):
        cable(f"CableB{i}_{k}", (row[i][0], row[i][1], hh), (row[i + 1][0], row[i + 1][1], hh), 0.45)
cp = sorted(cross_poles, key=lambda p: -p[1])
for i in range(len(cp) - 1):
    cable(f"CableC{i}", (cp[i][0], cp[i][1], 7.9), (cp[i + 1][0], cp[i + 1][1], 7.9), 0.5)

# ================================================================ lejos: la ciudad y la cordillera (mirando por la calle, -Z)
for i in range(70):
    x = random.uniform(-160, 160)
    z = random.uniform(-150, -250)
    if abs(x - LANE_X) < 14 and z > -200:
        continue
    w, d, h = random.uniform(8, 20), random.uniform(8, 16), random.uniform(3, 9) if random.random() < 0.85 else random.uniform(14, 30)
    gbox(f"Far_{i}", x - w / 2, x + w / 2, z - d / 2, z + d / 2, 0.0, h, random.choice(COLORS), 4.0)
PANELS = [((-520, -125), (-170, -300)), ((-170, -300), (170, -300)), ((170, -300), (520, -125))]
for i, ((a0, za), (a1, zb)) in enumerate(PANELS):
    # tres paños: el del medio de frente y los de los lados doblados hacia la cámara (no se ve plano)
    me = bpy.data.meshes.new("Cordillera")
    corners = [P(a0, za, -4), P(a1, zb, -4), P(a1, zb, 125), P(a0, za, 125)]
    me.from_pydata(corners, [], [(0, 1, 2, 3)])
    l = me.uv_layers.new(name="UVMap")
    u0, u1 = i / 3, (i + 1) / 3
    uvs = [(u0, 0), (u1, 0), (u1, 1), (u0, 1)]
    for k, lp in enumerate(me.loops):
        l.data[k].uv = uvs[lp.vertex_index]
    me.materials.append(mat("Cordillera"))
    ob = bpy.data.objects.new(f"Cordillera{i}", me)
    sc.collection.objects.link(ob)

# ================================================================ unir piezas por material
for o in list(sc.objects):
    if o.type == "CURVE":
        bpy.context.view_layer.objects.active = o
        for x in sc.objects:
            x.select_set(x == o)
        bpy.ops.object.convert(target="MESH")
for o in sc.objects:
    if o.type == "MESH":
        smooth = o.name.startswith(("Carport_Post", "Carport_Beam", "Pole", "CPole")) or "_Leaves" in o.name or "Trunk" in o.name
        for p in o.data.polygons:
            p.use_smooth = smooth
KEEP = ("Street_Field", "Garage_Door")
groups = {}
for o in sc.objects:
    if o.type != "MESH" or o.name in KEEP or not o.data.materials:
        continue
    groups.setdefault(o.data.materials[0].name, []).append(o)
for key, objs in groups.items():
    if len(objs) < 2:
        objs[0].name = "Set_" + key
        continue
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    objs[0].name = "Set_" + key
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_apply=True)
tris = 0
for o in sc.objects:
    if o.type == "MESH":
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
print("CALLE_OK", OUT, "objetos", len(sc.objects), "triangulos", tris, "casas", house_count, "materiales", sorted(MATS))

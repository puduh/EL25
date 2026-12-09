"""EL 25 — Cancha "La joya del Pacífico, Valparaíso" (Fase 5). Diseño original inspirado en los cerros porteños.

Uso: python3 build_court_valparaiso.py <salida.glb>
Propuesta aprobada por Kurt (doc "EL 25 — Propuesta cancha Valparaíso", 8-dic): multicancha en una terraza de
hormigón a media ladera, AL ATARDECER. Detrás (−Z) el cerro sube con casas en anfiteatro; AL COSTADO, pasado el
arco (+X), el cerro cae al plan, al puerto y a la bahía. Escalera de colores en −X. Del lado de la cámara (+Z) todo bajo.
MISMAS MEDIDAS DE JUEGO que las otras canchas (scripts/gameplay/court.gd): 20 x 13 m, arco 3 x 2 m en x = 9,6,
límites en x = ±10,85, z = −7,6 / +7,35. El muro del fondo (z = −7,6) lleva el mural donde se hace el paredón
(x de 1,2 a 7,4).
Etapa actual: MODELADO DEFINITIVO (Kurt aprobó la composición del blockout el 8-dic).
Coordenadas escritas como en Godot (x, z, alto); P() las pasa a Blender (+Y = Godot −Z).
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
random.seed(1906)

# ------------------------------------------------------------ medidas
BACK_Z, FRONT_Z, END_X = -7.6, 7.35, 10.85
GX, GW, GH, GD = 9.6, 3.0, 2.0, 1.0
WALL_H = 3.2                       # muro de contención del fondo (el pasaje alto queda a esta altura)
TER_X0, TER_X1 = -13.5, 11.2       # terraza de la cancha
TER_Z0, TER_Z1 = -8.2, 9.0
PLAN_H = -38.0                     # el plan
SEA_H = -40.2


def shore_x(z):
    """La orilla corre en diagonal: así la bahía queda al fondo a la derecha de la cámara de partido."""
    return max(72.0, min(150.0, 118.0 + 0.9 * z))
COLORS = ["Plaster_C0", "Plaster_C1", "Plaster_C2", "Plaster_C3", "Plaster_C4", "Plaster_C5"]


def P(x, z, h=0.0):
    return Vector((x, -z, h))


def mat(name):
    if name not in MATS:
        m = bpy.data.materials.new(name)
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
    if len(bm.faces) > 3 and not name.startswith(("Terrain", "Vina", "Court_Paint")):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    me.materials.append(mat(material))
    sc.collection.objects.link(ob)
    return ob


def gbox(name, x0, x1, z0, z1, h0, h1, material, uv_scale=2.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    c = P((x0 + x1) / 2, (z0 + z1) / 2, (h0 + h1) / 2)
    s = (abs(x1 - x0), abs(z1 - z0), h1 - h0)
    for v in bm.verts:
        v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + c
    bm.normal_update()
    world_uv(bm, uv_scale)
    return obj_from_bm(name, bm, material)


def tube(name, pts, r, material, seg=8):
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
    world_uv(bm, 1.0)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.materials.append(mat(material))
    return ob


def quad(name, corners, uvs, material):
    me = bpy.data.meshes.new(name)
    me.from_pydata([P(*c) for c in corners], [], [(0, 1, 2, 3)])
    l = me.uv_layers.new(name="UVMap")
    for i, lp in enumerate(me.loops):
        l.data[i].uv = uvs[lp.vertex_index]
    me.materials.append(mat(material))
    ob = bpy.data.objects.new(name, me)
    sc.collection.objects.link(ob)
    return ob


def roof(name, x0, x1, z0, z1, h, rise, ridge_along_x, material):
    """Techo a dos aguas sobre la caja x0..x1, z0..z1 (cumbrera a lo largo de x o de z)."""
    bm = bmesh.new()
    o = 0.3
    if ridge_along_x:
        zm = (z0 + z1) / 2
        vs = [bm.verts.new(P(x0 - o, z0 - o, h)), bm.verts.new(P(x1 + o, z0 - o, h)), bm.verts.new(P(x1 + o, zm, h + rise)),
              bm.verts.new(P(x0 - o, zm, h + rise)), bm.verts.new(P(x1 + o, z1 + o, h)), bm.verts.new(P(x0 - o, z1 + o, h))]
    else:
        xm = (x0 + x1) / 2
        vs = [bm.verts.new(P(x0 - o, z0 - o, h)), bm.verts.new(P(x0 - o, z1 + o, h)), bm.verts.new(P(xm, z1 + o, h + rise)),
              bm.verts.new(P(xm, z0 - o, h + rise)), bm.verts.new(P(x1 + o, z1 + o, h)), bm.verts.new(P(x1 + o, z0 - o, h))]
    bm.faces.new((vs[0], vs[1], vs[2], vs[3]))
    bm.faces.new((vs[3], vs[2], vs[4], vs[5]))
    bm.normal_update()
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    world_uv(bm, 2.0)
    obj_from_bm(name, bm, material)


# ================================================================ TOPOGRAFÍA: TERRAZAS, CALLES Y MUROS
# Valparaíso no tiene laderas de tierra entre las casas: el suelo se gana a la pendiente con TERRAZAS sostenidas
# por muros de contención; por cada terraza corre una CALLE (adoquín o asfalto, con vereda) que sigue el cerro,
# las casas se paran al lado de arriba de la calle, y ESCALERAS unen una calle con la siguiente.
# TERR = [(x0, x1, z0, z1, nivel, tipo)]; tipo: "adoq" / "asf" = calle, "patio" = suelo bajo casas, "plaza".
TERR = []
ROW_PITCH = 10.5          # cerro del fondo: calle (4 m) + fila de casas (6,5 m)
ROW_RISE = 4.6
BACK_ROWS = 6
ASC_Z = -9.0
ASC_CORR = (-11.6, -6.4)  # corredor del ascensor (quebrada con vegetación)


def street_level(k):
    return WALL_H + ROW_RISE * k


def back_x_end(k):
    return 14.6 - 1.5 * k   # la fila 0 termina antes de la caseta del ascensor (el carro no toca el muro)


for k in range(BACK_ROWS):
    zs0 = TER_Z0 - ROW_PITCH * k          # borde de la calle hacia la cámara
    zs1 = zs0 - 4.0                       # borde de atrás de la calle (fachadas)
    zb = zs1 - 6.5                        # fondo de las casas
    lvl = street_level(k)
    TERR.append((-48.0, back_x_end(k), zs1, zs0, lvl, "adoq" if k < 2 else "asf"))
    TERR.append((-48.0, back_x_end(k), zb, zs1, lvl, "patio"))
# −X: dos terrazas de casas que miran a la cancha y la "Calle Subida" (nivel de la calle B) que baja hacia la cámara
SUBIDA_LVL = street_level(1)
TERR.append((-19.5, TER_X0, -5.0, 6.0, 2.6, "patio"))
TERR.append((-26.5, -19.5, -5.0, 6.0, 5.2, "patio"))
TERR.append((-30.5, -26.5, -22.7, 6.0, SUBIDA_LVL, "adoq"))
TERR.append((-37.5, -30.5, -22.7, 6.0, SUBIDA_LVL, "patio"))
TERR.append((-30.5, TER_X0, 6.0, 17.0, 0.0, "plaza"))       # plazuela baja junto al almacén (no tapa la cámara)
# +X: la ladera que cae a la bahía, en terrazas que bajan; cada una con su calle por el borde de afuera
for k in range(5):
    x0 = TER_X1 + 0.4 + 9.0 * k
    lvl = -6.5 * (k + 1)
    for (z0, z1) in ((-60.0, ASC_CORR[0]), (ASC_CORR[1], 34.0)):
        TERR.append((x0, x0 + 6.0, z0, z1, lvl, "patio"))
        TERR.append((x0 + 6.0, x0 + 9.0, z0, z1, lvl, "asf"))
# lado de la cámara: dos calles más abajo, con casas de un piso (se ven sus techos)
TERR.append((-5.5, 34.0, TER_Z1 + 0.4, 13.0, -3.5, "asf"))
TERR.append((-5.5, 34.0, 13.0, 19.5, -3.5, "patio"))
TERR.append((-5.5, 34.0, 19.5, 23.0, -7.0, "asf"))
TERR.append((-5.5, 34.0, 23.0, 29.5, -7.0, "patio"))
# +Z: el CERRO DE ENFRENTE (v0.17, pedido de Kurt): terrazas que SUBEN, espejo del cerro del fondo, con calles,
# muros, escaleras y casas porteñas mirando a la cancha. Por el medio, su ascensor (corredor sin terrazas).
FRONT_Z0 = 30.0
FRONT_ROWS = 5
ASC2_X = 0.0
ASC2_CORR = (ASC2_X - 2.6, ASC2_X + 2.6)
ASC2_Z0 = FRONT_Z0 + 4.0                 # la vía parte en el borde de atrás de la primera calle ...
ASC2_Z1 = FRONT_Z0 + ROW_PITCH * 4       # ... y llega a la quinta calle
STAIR2_XS = (-16.0, 12.0)


def front_level(k):
    return -2.4 + ROW_RISE * k


def front_x_end(k):
    return 22.0 - 1.5 * k


def front_zs0(k):
    return FRONT_Z0 + ROW_PITCH * k


def rail2_h(z):
    return front_level(0) + 0.25 + (z - ASC2_Z0) / (ASC2_Z1 - ASC2_Z0) * (front_level(4) - front_level(0))


for k in range(FRONT_ROWS):
    zs0 = front_zs0(k)
    zs1 = zs0 + 4.0
    lvl = front_level(k)
    street = "adoq" if k < 2 else "asf"
    split = 1 <= k <= 3
    for (xa, xb) in (((-46.0, ASC2_CORR[0]), (ASC2_CORR[1], front_x_end(k))) if split else ((-46.0, front_x_end(k)),)):
        TERR.append((xa, xb, zs0, zs1, lvl, street))
    for (xa, xb) in (((-46.0, ASC2_CORR[0]), (ASC2_CORR[1], front_x_end(k))) if k <= 3 else ((-46.0, front_x_end(k)),)):
        TERR.append((xa, xb, zs1, zs0 + ROW_PITCH, lvl, "patio"))


def terrace_at(x, z):
    best = None
    for t in TERR:
        if t[0] <= x <= t[1] and t[2] <= z <= t[3]:
            if best is None or t[4] > best[4]:
                best = t
    return best


def rail_h(x):
    """Alto de la vía del ascensor (ASC_TOP -> ASC_BOT, ver más abajo)."""
    return WALL_H + 0.25 + (x - 15.4) / (55.0 - 15.4) * (PLAN_H + 0.75 - WALL_H - 0.25)


def far_ground(x, z):
    """El cerro lejano (y la caída al plan) como antes: pendiente continua."""
    rise = 0.0
    if z < TER_Z0:
        rise = WALL_H + min(55.0, (TER_Z0 - z) * 0.44)
    side = 0.0
    if x < TER_X0:
        side = min(14.0, (TER_X0 - x) * 0.35)
    front = 0.0
    if z > TER_Z1:
        front = -min(18.0, (z - TER_Z1) * 0.55)
        if z > 29.5:
            # v0.17: el cerro de enfrente sube con la misma pendiente que sus terrazas (y sigue lleno de casas)
            front = -9.0 + min(85.0, (z - 29.5) * 0.44)
    fall = 0.0
    if x > TER_X1:
        fall = -min(-PLAN_H + 30.0, (x - TER_X1) * 1.1)
    h = rise + side + front + fall
    if x > TER_X1:
        h = max(h, PLAN_H)
    sx = shore_x(z)
    if x > sx - 12.0 and x > TER_X1 + 20.0:
        h = min(h, PLAN_H)
    if x > sx:
        h = PLAN_H - min(8.0, (x - sx) * 1.5)
    return h


def ground(x, z):
    """Altura del suelo (Godot) en (x, z): la cancha, las terrazas, la quebrada del ascensor o el cerro lejano."""
    if TER_X0 <= x <= TER_X1 and TER_Z0 <= z <= TER_Z1:
        return 0.0
    if -13.5 <= x <= -5.5 and TER_Z1 <= z <= 14.8:
        return 0.0  # explanada del almacén
    t = terrace_at(x, z)
    if t:
        return t[4]
    if ASC2_CORR[0] < x < ASC2_CORR[1] and ASC2_Z0 - 0.1 < z < ASC2_Z1:
        return rail2_h(z) - 2.0  # el corredor del segundo ascensor
    if TER_X1 < x < 58.0 and ASC_CORR[0] < z < ASC_CORR[1]:
        return rail_h(x) - 2.0  # la quebrada bajo la vía del ascensor
    return far_ground(x, z)


# ---- suelo de base (malla): toma el MÍNIMO de los alrededores, así nunca asoma por encima de una calle o un patio;
# los escalones los tapan los muros de contención.
bm = bmesh.new()
# cerca, cada 2,5 m; lejos (cerro vecino y costado -X), cada 10 m
XS = [x * 10.0 for x in range(-26, -9)] + [x * 2.5 for x in range(-36, 70)]   # -260 .. 172
ZS = [z * 10.0 for z in range(-22, -15)] + [z * 2.5 for z in range(-60, 37)] + [z * 10.0 for z in range(10, 25)]  # -220 .. 240
grid = {}
for i, x in enumerate(XS):
    for j, z in enumerate(ZS):
        hs = [ground(x + dx, z + dz) for dx in (-1.6, 0.0, 1.6) for dz in (-1.6, 0.0, 1.6)]
        grid[i, j] = bm.verts.new(P(x, z, min(hs) - 0.35))
for i in range(len(XS) - 1):
    for j in range(len(ZS) - 1):
        bm.faces.new((grid[i, j], grid[i + 1, j], grid[i + 1, j + 1], grid[i, j + 1]))
bm.normal_update()
for f in bm.faces:
    if f.normal.z < 0:
        f.normal_flip()
world_uv(bm, 4.0)
obj_from_bm("Terrain", bm, "Terrain_Dirt")

# ---- las terrazas: losa de cada una, calles con vereda y solera, y muros de contención donde el vecino está más abajo
SURF = {"adoq": "Adoquin", "asf": "Asphalt", "patio": "Concrete_Grey", "plaza": "Adoquin"}
for i, (x0, x1, z0, z1, lvl, kind) in enumerate(TERR):
    gbox(f"Terr{i}", x0, x1, z0, z1, lvl - 1.2, lvl, SURF[kind], 1.0 if kind in ("adoq", "plaza") else 3.0)


def wall_run(name, ax, az, bx, bz, out_dx, out_dz, lvl, parapet):
    """Muro a lo largo de un borde de terraza: baja hasta el vecino (si está más abajo). Por tramos de ~1,5 m."""
    L = math.hypot(bx - ax, bz - az)
    n = max(1, int(L / 1.5))
    for s in range(n):
        t0, t1 = s / n, (s + 1) / n
        mx, mz = ax + (bx - ax) * (t0 + t1) / 2, az + (bz - az) * (t0 + t1) / 2
        below = ground(mx + out_dx * 0.6, mz + out_dz * 0.6)
        if below > lvl - 0.25:
            continue
        sx0, sz0 = ax + (bx - ax) * t0, az + (bz - az) * t0
        sx1, sz1 = ax + (bx - ax) * t1, az + (bz - az) * t1
        th = 0.35
        xa, xb = sorted((sx0, sx1 + out_dx * th))
        za, zb_ = sorted((sz0, sz1 + out_dz * th))
        gbox(f"{name}_{s}", xa, xb, za, zb_, below - 0.6, lvl + (0.8 if parapet else 0.0), "Concrete_Wall", 2.0)


for i, (x0, x1, z0, z1, lvl, kind) in enumerate(TERR):
    par = kind in ("adoq", "asf", "plaza")
    wall_run(f"TW{i}a", x0, z1, x1, z1, 0, 1, lvl, par)     # borde +Z
    wall_run(f"TW{i}b", x0, z0, x1, z0, 0, -1, lvl, par)    # borde -Z
    wall_run(f"TW{i}c", x1, z0, x1, z1, 1, 0, lvl, par)     # borde +X
    wall_run(f"TW{i}d", x0, z0, x0, z1, -1, 0, lvl, par)    # borde -X
# veredas (1 m, junto a las casas) con su solera, en las calles del cerro del fondo
for k in range(BACK_ROWS):
    zs1 = TER_Z0 - ROW_PITCH * k - 4.0
    lvl = street_level(k)
    gbox(f"Vereda{k}", -48.0, back_x_end(k), zs1, zs1 + 1.1, lvl - 0.2, lvl + 0.14, "Sidewalk", 2.0)
gbox("VeredaSubida", -30.5, -29.4, -22.7, 6.0, SUBIDA_LVL - 0.2, SUBIDA_LVL + 0.14, "Sidewalk", 2.0)
# escaleras entre las calles del fondo (pasan entre las casas, en x = -6 y x = 6,5)
STAIR_XS = (-6.0, 6.5)
for k in range(BACK_ROWS - 1):
    z_from = TER_Z0 - ROW_PITCH * k - 4.0
    z_to = TER_Z0 - ROW_PITCH * (k + 1)
    h0, h1 = street_level(k), street_level(k + 1)
    nst = int(round((h1 - h0) / 0.18))
    run = (z_from - z_to) / nst
    for sx in STAIR_XS:
        for s in range(nst):
            zz = z_from - s * run
            gbox(f"Esc{k}_{sx}_{s}", sx - 1.1, sx + 1.1, zz - run, zz, h0 - 0.3, h0 + (s + 1) * (h1 - h0) / nst, "Concrete_Grey", 1.0)
        for side in (-1, 1):
            tube(f"EscRail{k}_{sx}_{side}", [(sx + side * 1.05, z_from, h0 + 0.95), (sx + side * 1.05, z_to, h1 + 0.95)], 0.025, "Metal_Painted")
# cerro de enfrente: veredas junto a las casas y escaleras entre sus calles (suben hacia +Z)
for k in range(FRONT_ROWS):
    zs1 = front_zs0(k) + 4.0
    lvl = front_level(k)
    for (xa, xb) in (((-46.0, ASC2_CORR[0]), (ASC2_CORR[1], front_x_end(k))) if 1 <= k <= 3 else ((-46.0, front_x_end(k)),)):
        gbox(f"VeredaF{k}_{xa}", xa, xb, zs1 - 1.1, zs1, lvl - 0.2, lvl + 0.14, "Sidewalk", 2.0)
for k in range(FRONT_ROWS - 1):
    z_from = front_zs0(k) + 4.0
    z_to = front_zs0(k + 1)
    h0, h1 = front_level(k), front_level(k + 1)
    nst = int(round((h1 - h0) / 0.18))
    run = (z_to - z_from) / nst
    for sx in STAIR2_XS:
        for s_ in range(nst):
            zz = z_from + s_ * run
            gbox(f"EscF{k}_{sx}_{s_}", sx - 1.1, sx + 1.1, zz, zz + run, h0 - 0.3, h0 + (s_ + 1) * (h1 - h0) / nst, f"Riser_C{(s_ + k) % 6}" if sx < 0 and k == 0 else "Concrete_Grey", 1.0)
        for side in (-1, 1):
            tube(f"EscFRail{k}_{sx}_{side}", [(sx + side * 1.05, z_from, h0 + 0.95), (sx + side * 1.05, z_to, h1 + 0.95)], 0.025, "Metal_Painted")

# ---- la terraza (losa) y la cancha pintada (con UV2 para las líneas, como el Barrio)
gbox("Terrace_Slab", TER_X0, TER_X1, TER_Z0, TER_Z1, -0.6, -0.002, "Concrete_Grey", 3.0)
gbox("Almacen_Slab", -13.5, -5.5, TER_Z1, 14.8, -0.6, -0.002, "Concrete_Grey", 3.0)
CW, CD = 20.0, 13.0
bm = bmesh.new()
bmesh.ops.create_grid(bm, x_segments=40, y_segments=26, size=1.0)
for v in bm.verts:
    v.co.x *= CW / 2
    v.co.y *= CD / 2
    v.co.z = 0.004
world_uv(bm, 3.0)
uv2 = bm.loops.layers.uv.new("UV2")
for f in bm.faces:
    for lp in f.loops:
        lp[uv2].uv = ((lp.vert.co.x + CW / 2) / CW, (lp.vert.co.y + CD / 2) / CD)
obj_from_bm("Court_Paint", bm, "Court_Valpo")

# ================================================================ MUROS DE CONTENCIÓN
gbox("Wall_Back", TER_X0, TER_X1 + 0.4, BACK_Z - 0.6, BACK_Z, -0.3, WALL_H, "Concrete_Wall", 2.0)
gbox("Wall_GoalEdge", TER_X1, TER_X1 + 0.4, TER_Z0, TER_Z1 + 0.4, -14.0, 0.0, "Concrete_Wall", 2.0)
gbox("Wall_Front", TER_X0 + 7.8, TER_X1 + 0.4, TER_Z1, TER_Z1 + 0.4, -8.0, 0.0, "Concrete_Wall", 2.0)
gbox("Wall_AlmacenEdge", -13.5, -5.5, 14.8, 15.2, -6.0, 0.0, "Concrete_Wall", 2.0)
# mural del paredón (x de 1,2 a 7,4) — en el blockout es solo un color
quad("Mural_Paredon", [(1.2, BACK_Z + 0.01, 0.15), (7.4, BACK_Z + 0.01, 0.15), (7.4, BACK_Z + 0.01, WALL_H - 0.1), (1.2, BACK_Z + 0.01, WALL_H - 0.1)],
     [(0, 0), (1, 0), (1, 1), (0, 1)], "Mural_Paredon")
# reja sobre el muro del fondo y baranda en el borde del arco (se ve la bahía por encima)
for i, x in enumerate(range(int(TER_X0), int(TER_X1) + 1, 3)):
    tube(f"Rail_BackPost{i}", [(x, BACK_Z - 0.3, WALL_H), (x, BACK_Z - 0.3, WALL_H + 1.2)], 0.035, "Metal_Painted")
tube("Rail_BackTop", [(TER_X0, BACK_Z - 0.3, WALL_H + 1.2), (TER_X1, BACK_Z - 0.3, WALL_H + 1.2)], 0.03, "Metal_Painted")
for i, z in enumerate(range(int(TER_Z0), int(TER_Z1) + 1, 2)):
    tube(f"Rail_EdgePost{i}", [(TER_X1 + 0.2, z, 0), (TER_X1 + 0.2, z, 1.1)], 0.035, "Metal_Painted")
for hh in (0.55, 1.1):
    tube(f"Rail_Edge{hh}", [(TER_X1 + 0.2, TER_Z0, hh), (TER_X1 + 0.2, TER_Z1, hh)], 0.03, "Metal_Painted")
# del lado de la cámara: muro bajo y gradas (todo bajito)
gbox("Wall_LowFront", -10.85, 10.85, FRONT_Z, FRONT_Z + 0.2, 0.0, 0.8, "Concrete_Wall", 2.0)
for k in range(3):
    gbox(f"Grada{k}", -6.0, 8.0, FRONT_Z + 0.4 + k * 0.45, TER_Z1, 0.0, 0.42 * (k + 1), "Concrete_Grey", 2.0)

# ================================================================ ARCO de multicancha (3 x 2 m, en +X)
r = 0.05
tube("Goal_Frame", [(GX, -GW / 2, 0), (GX, -GW / 2, GH), (GX, GW / 2, GH), (GX, GW / 2, 0)], r, "Metal_Goal", 16)
tube("Goal_BackL", [(GX, -GW / 2, GH), (GX + GD, -GW / 2, GH * 0.75), (GX + GD, -GW / 2, 0)], 0.022, "Metal_Goal", 8)
tube("Goal_BackR", [(GX, GW / 2, GH), (GX + GD, GW / 2, GH * 0.75), (GX + GD, GW / 2, 0)], 0.022, "Metal_Goal", 8)
tube("Goal_Ground", [(GX + GD, -GW / 2, 0.02), (GX + GD, GW / 2, 0.02)], 0.022, "Metal_Goal", 8)
nr = 0.12
quad("Goal_Net_Back", [(GX + GD, -GW / 2, 0), (GX + GD, GW / 2, 0), (GX + GD, GW / 2, GH * 0.75), (GX + GD, -GW / 2, GH * 0.75)],
     [(0, 0), (GW / nr, 0), (GW / nr, GH * 0.75 / nr), (0, GH * 0.75 / nr)], "Net")
quad("Goal_Net_Top", [(GX, -GW / 2, GH), (GX, GW / 2, GH), (GX + GD, GW / 2, GH * 0.75), (GX + GD, -GW / 2, GH * 0.75)],
     [(0, 0), (GW / nr, 0), (GW / nr, GD / nr), (0, GD / nr)], "Net")
for s in (-1, 1):
    z = s * GW / 2
    quad(f"Goal_Net_Side{s}", [(GX, z, 0), (GX + GD, z, 0), (GX + GD, z, GH * 0.75), (GX, z, GH)],
         [(0, 0), (GD / nr, 0), (GD / nr, GH * 0.75 / nr), (0, GH / nr)], "Net")
for o in [o for o in sc.objects if o.name.startswith("Goal_Net")]:
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=11, use_grid_fill=True)
    bm.to_mesh(o.data)
    bm.free()

# ================================================================ ESCALERA DE COLORES (−X, sube a un pasaje alto)
STAIR_Z0, STAIR_Z1 = -7.4, -5.0
x = TER_X0
h = 0.0
k = 0
while h < SUBIDA_LVL - 0.05:
    gbox(f"Stair_Tread{k}", x - 0.3, x, STAIR_Z0, STAIR_Z1, h - 0.2, h + 0.18, "Concrete_Grey", 1.0)
    quad(f"Stair_Riser{k}", [(x, STAIR_Z1, h), (x, STAIR_Z0, h), (x, STAIR_Z0, h + 0.18), (x, STAIR_Z1, h + 0.18)],
         [(0, 0), (1, 0), (1, 1), (0, 1)], f"Riser_C{k % 6}")
    x -= 0.3
    h += 0.18
    k += 1
STAIR_TOP_X = x
gbox("Stair_Landing", STAIR_TOP_X - 4.0, STAIR_TOP_X, STAIR_Z0 - 3.0, STAIR_Z1 + 2.0, h - 0.5, h, "Concrete_Grey", 2.0)
for z in (STAIR_Z0 - 0.05, STAIR_Z1 + 0.05):
    tube(f"Stair_Rail{z}", [(TER_X0, z, 0.95), (STAIR_TOP_X, z, h + 0.95)], 0.025, "Metal_Painted")

# ================================================================ CASAS PORTEÑAS (modelado definitivo)
# Cada casa se arma con piezas con volumen: zócalo, cuerpo de calamina o estuco, esquineros y cornisas blancas,
# ventanas de guillotina con marco, alféizar y vidrio hundido, puerta con peldaño, y a veces mirador, balcón,
# ampliación de zinc, chimenea, antena y bajada de agua. Las casas lejanas son más simples (ver far_house).
AT = 2048.0
REG = {
    "win0": (0, 0, 256, 512), "win1": (256, 0, 256, 512), "win2": (512, 0, 256, 512), "win3": (768, 0, 256, 512),
    "mirador": (1024, 0, 512, 512), "door0": (1536, 0, 256, 512), "door1": (1792, 0, 256, 512),
    "almacen": (0, 512, 1024, 256), "ascensor": (1024, 512, 1024, 256), "pasaje": (0, 768, 512, 128),
    "arriendo": (512, 768, 512, 128), "glass": (1024, 1024, 512, 512), "car": (1536, 1024, 512, 512),
}
SIDING = [f"Calamina_C{i}" for i in range(8)]
ROOFS = ["Roof_Tiles", "Roof_Tiles", "Roof_Zinc_Red", "Roof_Zinc_Green", "Roof_Zinc", "flat"]
FH = 2.7                                         # alto de un piso
house_n = 0


def region_uvs(name):
    rx, ry, rw, rh = REG[name]
    u0, u1 = rx / AT, (rx + rw) / AT
    v0, v1 = 1 - (ry + rh) / AT, 1 - ry / AT
    return [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]


class Frame:
    """Sistema local de una casa: x = a lo ancho de la fachada, z = hacia afuera (la fachada está en z = 0 y la
    casa ocupa z de -D a 0), h = alto. rot: 0 = la fachada mira a +Z, 1 = a +X, 2 = a -Z, 3 = a -X."""

    def __init__(self, ox, oz, rot):
        self.ox, self.oz, self.rot = ox, oz, rot

    def w(self, lx, lz):
        r = self.rot
        if r == 0:
            return self.ox + lx, self.oz + lz
        if r == 1:
            return self.ox + lz, self.oz - lx
        if r == 2:
            return self.ox - lx, self.oz - lz
        return self.ox - lz, self.oz + lx

    def box(self, name, lx0, lx1, lz0, lz1, h0, h1, material, uvs=1.0):
        x0, z0 = self.w(lx0, lz0)
        x1, z1 = self.w(lx1, lz1)
        return gbox(name, min(x0, x1), max(x0, x1), min(z0, z1), max(z0, z1), h0, h1, material, uvs)

    def face(self, name, lx0, lx1, lz, h0, h1, material, uvs):
        """Plano en la fachada (mira hacia +z local), con las UV dadas (atlas o repetición)."""
        a = self.w(lx0, lz)
        b = self.w(lx1, lz)
        return quad(name, [(a[0], a[1], h0), (b[0], b[1], h0), (b[0], b[1], h1), (a[0], a[1], h1)], uvs, material)

    def side_face(self, name, lx, lz0, lz1, h0, h1, material, uvs):
        """Plano en un costado (mira hacia +x local si lz0 > lz1)."""
        a = self.w(lx, lz0)
        b = self.w(lx, lz1)
        return quad(name, [(a[0], a[1], h0), (b[0], b[1], h0), (b[0], b[1], h1), (a[0], a[1], h1)], uvs, material)


def window(f, hid, lx, h0, w=0.9, hh=1.5, region=None):
    region = region or random.choice(["win0", "win1", "win2", "win3"])
    f.face(f"{hid}_Glass", lx - w / 2, lx + w / 2, -0.06, h0, h0 + hh, "Valpo_Atlas", region_uvs(region))
    t = 0.09
    f.box(f"{hid}_FrL", lx - w / 2 - t, lx - w / 2, -0.06, 0.05, h0 - t, h0 + hh + t, "Frame_White")
    f.box(f"{hid}_FrR", lx + w / 2, lx + w / 2 + t, -0.06, 0.05, h0 - t, h0 + hh + t, "Frame_White")
    f.box(f"{hid}_FrT", lx - w / 2 - t, lx + w / 2 + t, -0.06, 0.08, h0 + hh, h0 + hh + 0.16, "Frame_White")
    f.box(f"{hid}_Sill", lx - w / 2 - 0.15, lx + w / 2 + 0.15, -0.06, 0.13, h0 - 0.1, h0, "Frame_White")


def door(f, hid, lx, h0):
    f.face(f"{hid}_Door", lx - 0.5, lx + 0.5, -0.07, h0, h0 + 2.2, "Valpo_Atlas", region_uvs(random.choice(["door0", "door1"])))
    t = 0.1
    f.box(f"{hid}_DFrL", lx - 0.6, lx - 0.5, -0.07, 0.05, h0, h0 + 2.3, "Frame_White")
    f.box(f"{hid}_DFrR", lx + 0.5, lx + 0.6, -0.07, 0.05, h0, h0 + 2.3, "Frame_White")
    f.box(f"{hid}_DFrT", lx - 0.6, lx + 0.6, -0.07, 0.1, h0 + 2.2, h0 + 2.42, "Frame_White")
    f.box(f"{hid}_Step", lx - 0.7, lx + 0.7, -0.05, 0.45, h0 - 0.4, h0 + 0.02, "Concrete_Grey")


def pitched(name, f, lx0, lx1, lz0, lz1, h, rise, material):
    """Techo a dos aguas con la cumbrera a lo largo de la fachada; aleros de 0,35 m."""
    o = 0.35
    zm = (lz0 + lz1) / 2
    pts = [(lx0 - o, lz1 + o, h), (lx1 + o, lz1 + o, h), (lx1 + o, zm, h + rise), (lx0 - o, zm, h + rise),
           (lx1 + o, lz0 - o, h), (lx0 - o, lz0 - o, h)]
    bm = bmesh.new()
    vs = []
    for (lx, lz, hh) in pts:
        x, z = f.w(lx, lz)
        vs.append(bm.verts.new(P(x, z, hh)))
    bm.faces.new((vs[0], vs[1], vs[2], vs[3]))
    bm.faces.new((vs[3], vs[2], vs[4], vs[5]))
    # canto del techo (grosor) para que no se vea de papel
    bm.normal_update()
    for fc in bm.faces:
        if fc.normal.z < 0:
            fc.normal_flip()
    world_uv(bm, 2.0)
    obj_from_bm(name, bm, material)
    # frontones con el material de la casa
    bm = bmesh.new()
    for lx in (lx0, lx1):
        tri = [f.w(lx, lz1), f.w(lx, lz0), f.w(lx, zm)]
        bm.faces.new([bm.verts.new(P(tri[0][0], tri[0][1], h)), bm.verts.new(P(tri[1][0], tri[1][1], h)),
                      bm.verts.new(P(tri[2][0], tri[2][1], h + rise))])
    bm.normal_update()
    world_uv(bm, 1.0)
    return bm


def porteña(ox, oz, rot, W, D, base, floors, *, siding=None, roof_kind=None, colgada_drop=0.0, detail=True,
            mirador=None, balcony=None, culata_mural=False):
    """Una casa porteña. (ox, oz) = esquina izquierda de la fachada; base = alto del piso del primer nivel."""
    global house_n
    house_n += 1
    hid = f"H{house_n}"
    f = Frame(ox, oz, rot)
    wall = siding or (random.choice(SIDING) if random.random() < 0.65 else random.choice(COLORS))
    top = base + floors * FH
    # zócalo (y pilares si la casa cuelga sobre la pendiente)
    f.box(f"{hid}_Plinth", -0.05, W + 0.05, -D, 0.06, base - 2.5, base + 0.45, "Concrete_Wall", 2.0)
    if colgada_drop > 0.5:
        for lx in (0.3, W / 2, W - 0.3):
            f.box(f"{hid}_Pile{lx}", lx - 0.22, lx + 0.22, 0.2, 0.64, base - colgada_drop - 1.0, base, "Concrete_Wall", 1.0)
        f.box(f"{hid}_Beam", 0.0, W, 0.15, 0.7, base - 0.45, base, "Concrete_Wall", 1.0)
    f.box(f"{hid}_Body", 0.0, W, -D, 0.0, base + 0.45, top, wall, 1.0)
    if culata_mural:
        f.face(f"{hid}_Mural", 0.4, W - 0.4, 0.02, base + 0.8, top - 0.3, "Mural_Culata",
               [(0, 0), (1, 0), (1, 1), (0, 1)])
    if detail:
        # esquineros y cornisas
        for lx in (-0.06, W - 0.1):
            f.box(f"{hid}_Corner{lx}", lx, lx + 0.16, -0.12, 0.06, base + 0.45, top, "Frame_White")
        for k in range(1, floors):
            f.box(f"{hid}_Band{k}", -0.08, W + 0.08, -0.1, 0.08, base + k * FH - 0.08, base + k * FH + 0.08, "Frame_White")
        f.box(f"{hid}_Cornice", -0.22, W + 0.22, -0.2, 0.22, top, top + 0.26, "Frame_White")
        # ventanas y puerta
        if not culata_mural:
            slots = max(1, int((W - 0.6) / 1.55))
            xs = [W * (i + 0.5) / slots for i in range(slots)]
            door_i = random.randrange(slots) if slots > 1 else 0
            for fl in range(floors):
                for i, lx in enumerate(xs):
                    if fl == 0 and i == door_i:
                        door(f, f"{hid}_{fl}{i}", lx, base + 0.45)
                    else:
                        window(f, f"{hid}_{fl}{i}", lx, base + fl * FH + 0.95)
            # mirador (balcón cerrado vidriado) o balcón con baranda, en el segundo piso
            if floors >= 2:
                has_m = mirador if mirador is not None else random.random() < 0.35
                has_b = (not has_m) and (balcony if balcony is not None else random.random() < 0.3)
                hb = base + FH + 0.5
                if has_m:
                    mw = min(2.4, W - 1.0)
                    mc = W / 2
                    f.box(f"{hid}_MirBase", mc - mw / 2, mc + mw / 2, 0.0, 0.85, hb - 0.25, hb + 0.55, "Wood_Trim")
                    f.box(f"{hid}_MirRoof", mc - mw / 2 - 0.1, mc + mw / 2 + 0.1, 0.0, 0.95, hb + 2.05, hb + 2.2, "Roof_Zinc")
                    f.face(f"{hid}_MirGlass", mc - mw / 2 + 0.05, mc + mw / 2 - 0.05, 0.85, hb + 0.55, hb + 2.05, "Valpo_Atlas", region_uvs("mirador"))
                    for sx in (mc - mw / 2, mc + mw / 2):
                        f.box(f"{hid}_MirPost{sx}", sx - 0.06, sx + 0.06, 0.0, 0.9, hb + 0.55, hb + 2.05, "Frame_White")
                        f.side_face(f"{hid}_MirSide{sx}", sx + (0.0 if sx > mc else 0.0), 0.85 if sx > mc else 0.0,
                                    0.0 if sx > mc else 0.85, hb + 0.55, hb + 2.05, "Valpo_Atlas", region_uvs("glass"))
                    for sx in (mc - mw / 2 + 0.2, mc + mw / 2 - 0.2):
                        f.box(f"{hid}_MirBrk{sx}", sx - 0.07, sx + 0.07, 0.0, 0.7, hb - 0.75, hb - 0.25, "Wood_Trim")
                elif has_b:
                    bw = min(2.8, W - 0.8)
                    bc = W / 2
                    f.box(f"{hid}_BalSlab", bc - bw / 2, bc + bw / 2, 0.0, 0.9, hb - 0.62, hb - 0.5, "Concrete_Grey")
                    f.face(f"{hid}_BalRail", bc - bw / 2, bc + bw / 2, 0.9, hb - 0.5, hb + 0.45, "Reja", [(0, 0), (bw, 0), (bw, 0.6), (0, 0.6)])
                    f.box(f"{hid}_BalTop", bc - bw / 2, bc + bw / 2, 0.85, 0.95, hb + 0.45, hb + 0.52, "Metal_Painted")
        # bajada de agua
        tube_pts = [f.w(W - 0.25, 0.12), f.w(W - 0.25, 0.12)]
        tube(f"{hid}_Pipe", [(tube_pts[0][0], tube_pts[0][1], base + 0.3), (tube_pts[1][0], tube_pts[1][1], top + 0.1)], 0.045, "Metal_Plain", 6)
    # techo
    kind = roof_kind or random.choice(ROOFS)
    if kind == "flat":
        f.box(f"{hid}_Parapet", -0.05, W + 0.05, -D - 0.05, 0.05, top, top + 0.55, wall, 1.0)
        f.box(f"{hid}_FlatRoof", 0.1, W - 0.1, -D + 0.1, -0.1, top, top + 0.2, "Concrete_Grey", 2.0)
        if detail and random.random() < 0.6:
            f.box(f"{hid}_Tank", W * 0.6, W * 0.6 + 1.0, -D * 0.6, -D * 0.6 + 1.0, top + 0.2, top + 1.3, "Tank_Black", 1.0)
    else:
        rise = 1.5 if kind == "Roof_Tiles" else 0.9
        gbm = pitched(f"{hid}_Roof", f, 0.0, W, -D, 0.0, top + (0.26 if detail else 0.0), rise, kind)
        me = bpy.data.meshes.new(f"{hid}_Gable")
        gbm.to_mesh(me)
        gbm.free()
        me.materials.append(mat(wall))
        ob = bpy.data.objects.new(f"{hid}_Gable", me)
        sc.collection.objects.link(ob)
        if detail and random.random() < 0.35:
            cx, cz = f.w(W * random.uniform(0.2, 0.8), -D * 0.35)
            gbox(f"{hid}_Chimney", cx - 0.3, cx + 0.3, cz - 0.3, cz + 0.3, top, top + rise + 0.9, "Concrete_Wall", 1.0)
        if detail and random.random() < 0.3:
            cx, cz = f.w(W * 0.3, -D * 0.5)
            tube(f"{hid}_Antenna", [(cx, cz, top + rise), (cx, cz, top + rise + 2.2)], 0.02, "Metal_Plain", 4)
            tube(f"{hid}_AntBar", [(cx - 0.6, cz, top + rise + 1.9), (cx + 0.6, cz, top + rise + 1.9)], 0.015, "Metal_Plain", 4)
    # ampliación de zinc arriba (lo típico de los cerros)
    if detail and floors <= 2 and kind != "flat" and random.random() < 0.22:
        ax0 = W * random.uniform(0.35, 0.55)
        f.box(f"{hid}_Ampl", ax0, W - 0.1, -D * 0.75, -0.6, top + 0.26, top + 2.6, random.choice(["Zinc_Plain", random.choice(SIDING)]), 1.0)
        f.box(f"{hid}_AmplRoof", ax0 - 0.2, W + 0.1, -D * 0.75 - 0.2, -0.4, top + 2.6, top + 2.75, "Roof_Zinc")
        window(f, f"{hid}_AmplW", (ax0 + W) / 2, top + 0.26 + 0.9, 0.8, 1.1)
    return f


def far_house(x0, x1, z0, z1, base, height, roof=True):
    """Casa lejana: caja con fachada de ventanas (textura que se repite) y techo simple."""
    global house_n
    house_n += 1
    c = random.choice([f"Far_Facade_C{i}" for i in range(4)])
    gbox(f"Far{house_n}", x0, x1, z0, z1, base - 3.0, base + height, c, 5.4)
    if roof and random.random() < 0.75:
        roof_box(f"Far{house_n}_Roof", x0, x1, z0, z1, base + height, random.choice(["Roof_Tiles", "Roof_Zinc_Red", "Roof_Zinc"]))
    else:  # azotea: losa con pretil
        gbox(f"Far{house_n}_Top", x0 - 0.05, x1 + 0.05, z0 - 0.05, z1 + 0.05, base + height, base + height + 0.4, "Concrete_Wall", 2.0)


def roof_box(name, x0, x1, z0, z1, h, material):
    bm = bmesh.new()
    o = 0.3
    zm = (z0 + z1) / 2
    vs = [bm.verts.new(P(x0 - o, z1 + o, h)), bm.verts.new(P(x1 + o, z1 + o, h)), bm.verts.new(P(x1 + o, zm, h + 1.2)),
          bm.verts.new(P(x0 - o, zm, h + 1.2)), bm.verts.new(P(x1 + o, z0 - o, h)), bm.verts.new(P(x0 - o, z0 - o, h))]
    bm.faces.new((vs[0], vs[1], vs[2], vs[3]))
    bm.faces.new((vs[3], vs[2], vs[4], vs[5]))
    bm.normal_update()
    for fc in bm.faces:
        if fc.normal.z < 0:
            fc.normal_flip()
    world_uv(bm, 2.0)
    obj_from_bm(name, bm, material)


# ---- dónde hay casas (para no poner árboles ni postes encima)
FOOT = []


def keep_foot(x0, x1, z0, z1):
    FOOT.append((min(x0, x1), max(x0, x1), min(z0, z1), max(z0, z1)))


def free_spot(x, z, r=1.2):
    return all(not (a - r <= x <= b + r and c - r <= z <= d + r) for (a, b, c, d) in FOOT)


# ---- cerro del fondo: cada fila de casas se para al lado de arriba de su calle (fachada hacia la cámara).
# Las 2 primeras filas, con todo el detalle; las de más arriba, simplificadas.
for k in range(BACK_ROWS):
    zs1 = TER_Z0 - ROW_PITCH * k - 4.0
    lvl = street_level(k)
    x = -47.5 + random.uniform(0, 1.5)
    while x < back_x_end(k) - 4.0:
        w = random.uniform(4.8, 7.5)
        if any(x - 1.3 < sx < x + w + 1.3 for sx in STAIR_XS):   # deja pasar las escaleras
            x = max(sx for sx in STAIR_XS if x - 1.3 < sx < x + w + 1.3) + 1.3
            continue
        if x + w > back_x_end(k):
            break
        d = 6.2
        floors = random.choice([2, 2, 3]) if k < 2 else random.choice([1, 2, 2, 3])
        if k <= 1 and -34.0 < x < 15.0:
            mural = (k == 1 and x <= 0.0 < x + w)
            porteña(x, zs1, 0, w - 0.2, d, lvl, 3 if mural else floors, culata_mural=mural, roof_kind="flat" if mural else None)
        else:
            far_house(x, x + w - 0.2, zs1 - d, zs1, lvl, floors * FH)
        keep_foot(x, x + w, zs1 - d, zs1)
        x += w
# la casona de mansarda (punto de referencia), en la segunda fila
mz = TER_Z0 - ROW_PITCH * 1 - 4.0
f = porteña(-15.0, mz, 0, 8.0, 6.2, street_level(1), 3, siding="Calamina_C7", roof_kind="Roof_Zinc", mirador=True)
tx, tz = f.w(6.5, -2.0)
tb = street_level(1) + 3 * FH
gbox("Mansarda_Torreon", tx - 1.3, tx + 1.3, tz - 1.3, tz + 1.3, tb, tb + 3.4, "Calamina_C7", 1.0)
roof_box("Mansarda_TorreonRoof", tx - 1.3, tx + 1.3, tz - 1.3, tz + 1.3, tb + 3.4, "Roof_Zinc")

# ---- −X: casas sobre los muros, mirando a la cancha (dos terrazas) y casas de la Calle Subida
for (xf, lvl, xd) in ((-14.0, 2.6, 5.2), (-20.0, 5.2, 6.0)):
    z = -4.8
    while z < 5.5:
        w = random.uniform(4.6, 6.0)
        if z + w > 6.0:
            w = 6.0 - z
        if w < 3.5:
            break
        # rot 1: fachada a +X; la esquina "izquierda" de la fachada queda en z + w
        porteña(xf, z + w, 1, w - 0.2, xd, lvl, random.choice([1, 2]) if lvl < 3 else random.choice([2, 2, 3]))
        keep_foot(xf - xd, xf, z, z + w)
        z += w
z = -22.5
while z < 5.5:
    w = random.uniform(5.0, 6.8)
    if z + w > 6.0:
        break
    porteña(-30.6, z + w, 1, w - 0.2, 6.2, SUBIDA_LVL, random.choice([2, 2, 3]))
    keep_foot(-36.8, -30.6, z, z + w)
    z += w

# ---- +X: en cada terraza que baja a la bahía, una fila de casas mirando al mar, con su calle por delante
for k in range(5):
    x0 = TER_X1 + 0.4 + 9.0 * k
    lvl = -6.5 * (k + 1)
    for (za, zb) in ((-60.0, ASC_CORR[0]), (ASC_CORR[1], 34.0)):
        z = za + random.uniform(0, 1.0)
        while z < zb - 4.0:
            w = random.uniform(4.8, 6.8)
            if z + w > zb:
                break
            xf = x0 + 6.0
            if k <= 2:
                porteña(xf, z + w, 1, w - 0.2, 5.6, lvl, 1 if k == 0 else random.choice([1, 2, 2]))
            else:
                far_house(xf - 5.6, xf, z, z + w - 0.2, lvl, random.choice([2.7, 5.4]))
            keep_foot(xf - 5.6, xf, z, z + w)
            z += w

# ---- lado de la cámara: casas de un piso bajo la cancha, mirando a su calle (-Z)
for (zf, lvl) in ((13.0, -3.5), (23.0, -7.0)):
    x = -5.0
    while x < 33.0:
        w = random.uniform(5.0, 6.8)
        if x + w > 34.0:
            break
        # rot 2: fachada a -Z; la esquina "izquierda" de la fachada queda en x + w
        porteña(x + w, zf, 2, w - 0.2, 6.2, lvl, 1, detail=(zf < 20))
        keep_foot(x, x + w, zf, zf + 6.2)
        x += w
keep_foot(-13.0, -8.0, 10.2, 14.4)   # el almacén

# ---- almacén de esquina: fachada de negocio que sube como frontón, con su letrero
gbox("Almacen", -13.0, -8.0, 10.2, 14.4, 0.0, 3.2, "Calamina_C2", 1.0)
gbox("Almacen_Parapet", -13.05, -7.95, 10.15, 10.4, 3.2, 4.4, "Calamina_C2", 1.0)
gbox("Almacen_Roof", -13.0, -8.0, 10.4, 14.4, 3.1, 3.3, "Roof_Zinc", 2.0)
quad("Almacen_Sign", [(-12.8, 10.13, 3.25), (-8.2, 10.13, 3.25), (-8.2, 10.13, 4.35), (-12.8, 10.13, 4.35)], region_uvs("almacen"), "Valpo_Atlas")
fA = Frame(-8.0, 10.2, 2)   # fachada hacia la cancha (-Z)
door(fA, "Alm_D", 1.3, 0.0)
window(fA, "Alm_W", 3.4, 0.9, 1.6, 1.4, "win3")

# ================================================================ ASCENSOR (caseta arriba, riel que baja a la bahía)
ASC_TOP = (15.4, WALL_H)
ASC_BOT = (55.0, PLAN_H + 0.5)
fc = porteña(11.0, ASC_Z + 1.6, 0, 3.6, 3.6, WALL_H, 1, siding="Calamina_C1", roof_kind="Roof_Zinc_Red", detail=False)
quad("Asc_Sign", [(11.1, ASC_Z + 1.66, WALL_H + 2.2), (14.5, ASC_Z + 1.66, WALL_H + 2.2), (14.5, ASC_Z + 1.66, WALL_H + 3.05),
                  (11.1, ASC_Z + 1.66, WALL_H + 3.05)], region_uvs("ascensor"), "Valpo_Atlas")
door(Frame(11.0, ASC_Z + 1.6, 0), "Asc_D", 1.0, WALL_H + 0.45)
porteña(54.6, ASC_Z + 1.8, 0, 5.0, 4.0, PLAN_H, 2, siding="Calamina_C1", roof_kind="Roof_Zinc_Red")
# vía: viga inclinada de hormigón con dos rieles y pilares
for dz in (-0.6, 0.6):
    tube(f"Asc_Rail{dz}", [(ASC_TOP[0], ASC_Z + dz, ASC_TOP[1] + 0.25), (ASC_BOT[0], ASC_Z + dz, ASC_BOT[1] + 0.25)], 0.05, "Metal_Painted", 6)
bm = bmesh.new()
pts = []
for (xx, hh) in (ASC_TOP, ASC_BOT):
    for dz in (-0.9, 0.9):
        pts.append(bm.verts.new(P(xx, ASC_Z + dz, hh)))
        pts.append(bm.verts.new(P(xx, ASC_Z + dz, hh - 0.6)))
a0, a1, a2, a3, b0, b1, b2, b3 = pts
for fc_ in ((a0, b0, b2, a2), (a1, a3, b3, b1), (a0, a1, b1, b0), (a2, b2, b3, a3)):
    bm.faces.new(fc_)
bm.normal_update()
world_uv(bm, 2.0)
obj_from_bm("Asc_Track", bm, "Concrete_Wall")
for i in range(1, 8):
    t = i / 8
    xx = ASC_TOP[0] + (ASC_BOT[0] - ASC_TOP[0]) * t
    hh = ASC_TOP[1] + (ASC_BOT[1] - ASC_TOP[1]) * t
    gbox(f"Asc_Pier{i}", xx - 0.3, xx + 0.3, ASC_Z - 0.6, ASC_Z + 0.6, ground(xx, ASC_Z) - 1.0, hh - 0.6, "Concrete_Wall", 2.0)
# el carro (objeto aparte: lo mueve scripts/visual/valparaiso_ambience.gd): madera roja con ventanas y techo
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
# como los carros de verdad: piso plano por dentro y la base escalonada siguiendo la pendiente (la parte de
# abajo más alta); así ninguna esquina se mete en la vía ni en los muros.
ASC_SLOPE = (PLAN_H + 0.75 - WALL_H - 0.25) / (55.0 - 15.4)
for v in bm.verts:
    lx = v.co.x * 2.8
    if v.co.z < 0:
        v.co = Vector((lx, v.co.y * 2.2, ASC_SLOPE * lx))
    else:
        v.co = Vector((lx, v.co.y * 2.2, 3.0))
uvl = bm.loops.layers.uv.new("UVMap")
car_uv = region_uvs("car")
for fc_ in bm.faces:
    for k, lp in enumerate(fc_.loops):
        lp[uvl].uv = car_uv[k % 4]
obj_car = obj_from_bm("Ascensor_Carro", bm, "Valpo_Atlas")
obj_car.location = P(16.8, ASC_Z, rail_h(16.8) + 0.3)
for nm, (x0, x1, z0, z1, h0, h1) in {"Ascensor_Carro_Roof": (-1.55, 1.55, -1.25, 1.25, 3.0, 3.15)}.items():
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * (x1 - x0), v.co.y * (z1 - z0), v.co.z * (h1 - h0) + (h0 + h1) / 2))
    world_uv(bm, 1.0)
    roof_obj = obj_from_bm(nm, bm, "Roof_Zinc_Red")
    roof_obj.parent = obj_car

# ================================================================ EL PLAN, EL PUERTO Y LA BAHÍA (lejos: poca geometría)
for bx in range(40, 140, 9):
    for bz in range(-110, 250, 11):
        if random.random() < 0.15 or bx + 8 > shore_x(bz) - 16.0 or ground(bx + 4, bz + 5) > PLAN_H + 0.5:
            continue
        if bx < 62 and bz + 10 > ASC_CORR[0] - 1.0 and bz < ASC_CORR[1] + 1.0:   # deja libre la llegada del ascensor
            continue
        hgt = random.choice([6, 8, 10, 12, 18, 24]) if bx > 70 else random.choice([6, 8, 10])
        far_house(bx, bx + random.uniform(6, 8), bz, bz + random.uniform(7, 10), PLAN_H + 3.0, hgt, roof=hgt < 12)
gbox("Port_Quay", 56.0, 73.0, -112.0, -50.0, PLAN_H - 3, PLAN_H + 0.5, "Concrete_Grey", 6.0)
CONT = ["Container_Red", "Container_Blue", "Container_Green", "Container_Orange", "Container_Grey"]
for cx in range(57, 66, 3):
    for cz in range(-110, -52, 7):
        for lvl in range(random.randint(1, 4)):
            gbox(f"Cont_{cx}_{cz}_{lvl}", cx, cx + 2.5, cz, cz + 6.0, PLAN_H + 0.5 + lvl * 2.6,
                 PLAN_H + 0.5 + (lvl + 1) * 2.6, random.choice(CONT), 1.0)


def crane(i, cz):
    """Grúa pórtico de muelle: patas en A, viga, pluma sobre el agua y cabina (simplificada: se ve de lejos)."""
    for lz in (cz - 4.0, cz + 4.0):
        for lx in (62.0, 72.0):
            tube(f"Crane{i}_Leg{lx}{lz}", [(lx, lz, PLAN_H + 0.5), (lx + (2.0 if lx < 67 else -2.0), lz, PLAN_H + 30.0)], 0.45, "Crane_Paint", 6)
        tube(f"Crane{i}_Tie{lz}", [(62.0, lz, PLAN_H + 12.0), (72.0, lz, PLAN_H + 12.0)], 0.3, "Crane_Paint", 6)
    gbox(f"Crane{i}_Portal", 63.0, 71.0, cz - 4.6, cz + 4.6, PLAN_H + 29.0, PLAN_H + 31.5, "Crane_Paint", 2.0)
    gbox(f"Crane{i}_Boom", 50.0, 118.0, cz - 1.0, cz + 1.0, PLAN_H + 31.5, PLAN_H + 33.5, "Crane_Paint", 2.0)
    tube(f"Crane{i}_Mast", [(66.0, cz, PLAN_H + 33.5), (66.0, cz, PLAN_H + 45.0)], 0.35, "Crane_Paint", 6)
    tube(f"Crane{i}_StayA", [(66.0, cz, PLAN_H + 45.0), (112.0, cz, PLAN_H + 33.5)], 0.08, "Cable", 4)
    tube(f"Crane{i}_StayB", [(66.0, cz, PLAN_H + 45.0), (52.0, cz, PLAN_H + 33.5)], 0.08, "Cable", 4)
    gbox(f"Crane{i}_Cab", 74.0, 77.0, cz - 1.4, cz + 1.4, PLAN_H + 28.5, PLAN_H + 31.5, "Ship_White", 1.0)


for i, cz in enumerate((-104, -88, -72, -58)):
    crane(i, cz)


def ship(name, x0, x1, z0, z1, hull_mat, decks):
    """Barco: casco con proa en punta (hacia -Z), puente blanco en popa y contenedores."""
    bm = bmesh.new()
    xm = (x0 + x1) / 2
    top_pts = [(x0, z1), (x1, z1), (x1, z0 + 14), (xm, z0)]
    lo = [bm.verts.new(P(x + (0.0 if x == xm else (1.5 if x == x0 else -1.5)), z, SEA_H - 4.0)) for x, z in top_pts]
    hi = [bm.verts.new(P(x, z, SEA_H + 9.0)) for x, z in top_pts]
    lo.insert(3, bm.verts.new(P(x0 + 1.5, z0 + 14, SEA_H - 4.0)))
    hi.insert(3, bm.verts.new(P(x0, z0 + 14, SEA_H + 9.0)))
    n = len(hi)
    for k in range(n):
        bm.faces.new((lo[k], lo[(k + 1) % n], hi[(k + 1) % n], hi[k]))
    bm.faces.new(hi)
    bm.normal_update()
    world_uv(bm, 4.0)
    obj_from_bm(name + "_Hull", bm, hull_mat)
    gbox(name + "_Bridge", x0 + 2.0, x1 - 2.0, z1 - 12.0, z1 - 3.0, SEA_H + 9.0, SEA_H + 24.0, "Ship_White", 3.0)
    gbox(name + "_Funnel", xm - 1.5, xm + 1.5, z1 - 6.0, z1 - 3.0, SEA_H + 24.0, SEA_H + 30.0, hull_mat, 2.0)
    if decks:
        for cz in range(int(z0) + 16, int(z1) - 14, 6):
            gbox(f"{name}_Cont{cz}", x0 + 2.0, x1 - 2.0, cz, cz + 5.5, SEA_H + 9.0, SEA_H + 9.0 + random.choice([2.6, 5.2, 7.8]),
                 random.choice(CONT), 1.0)


ship("Ship1", 78.0, 104.0, -116.0, -52.0, "Ship_Hull", True)
ship("Ship2", 223.0, 247.0, -128.0, -42.0, "Ship_Hull_Red", True)   # fondeado en el camino de luz, bajo el sol
ship("Ship3", 420.0, 438.0, 40.0, 100.0, "Ship_Hull", True)
# El mar: un plano grande + un "borde" vertical lejano (a 3,5 km, de la superficie hasta la altura de la cancha) con
# el mismo material: así el agua llega hasta la línea del horizonte, donde se esconde el sol, sin franja rara entre
# el final del plano y el cielo. Todo mar hacia el oeste: sin cerros al otro lado (pedido de Kurt, v0.16.2).
SEA_R = 3600.0
sea_v = [P(40.0, SEA_R, SEA_H), P(SEA_R, SEA_R, SEA_H), P(SEA_R, -SEA_R, SEA_H), P(40.0, -SEA_R, SEA_H)]
sea_f = [(0, 1, 2, 3)]   # (orden de las esquinas: la cara mira hacia ARRIBA)
SEG = 24
for side in (0, 1):          # las dos caras del borde (el shader del mar no apaga el culling)
    base = len(sea_v)
    for i in range(SEG + 1):
        a = math.radians(-80 + 160 * i / SEG)
        x, z = 3500.0 * math.cos(a), 3500.0 * math.sin(a)
        sea_v += [P(x, z, SEA_H), P(x, z, 1.0)]
    for i in range(SEG):
        q = (base + 2 * i, base + 2 * i + 2, base + 2 * i + 3, base + 2 * i + 1)
        sea_f.append(q if side == 0 else tuple(reversed(q)))
me = bpy.data.meshes.new("Sea")
me.from_pydata(sea_v, [], sea_f)
uvl_ = me.uv_layers.new(name="UVMap")
me.materials.append(mat("Sea"))
sea_ob = bpy.data.objects.new("Sea", me)
sc.collection.objects.link(sea_ob)
# el cerro sigue subiendo detrás de las filas de casas: casas lejanas simplificadas
for i in range(260):
    x = random.uniform(-170, 60)
    z = random.uniform(-170, -74)
    base = ground(x, z)
    if base < PLAN_H + 1.0:
        continue
    far_house(x, x + random.uniform(4, 8), z, z + random.uniform(5, 7), base, random.choice([2.7, 5.4, 5.4, 8.1]))

# ================================================================ CERRO DE ENFRENTE (+Z) y costado -X (v0.17)
# Filas de casas porteñas paradas al lado de arriba de su calle, con la fachada hacia la cancha (como en el cerro
# del fondo); las dos primeras con todo el detalle. Más arriba, el cerro sigue con casas lejanas.
for k in range(FRONT_ROWS):
    zf = front_zs0(k) + 4.0
    lvl = front_level(k)
    x = -45.5 + random.uniform(0, 1.5)
    while x < front_x_end(k) - 4.0:
        w = random.uniform(4.8, 7.5)
        cut = [sx for sx in STAIR2_XS if x - 1.3 < sx < x + w + 1.3]
        if cut:
            x = max(cut) + 1.3
            continue
        if k <= 3 and x - 0.3 < ASC2_CORR[1] and x + w + 0.3 > ASC2_CORR[0]:
            x = ASC2_CORR[1] + 0.4
            continue
        if x + w > front_x_end(k):
            break
        d = 6.2
        floors = random.choice([2, 2, 3]) if k < 2 else random.choice([1, 2, 2, 3])
        if k <= 1 and -34.0 < x < 20.0:
            # rot 2: fachada a -Z (hacia la cancha); la esquina "izquierda" de la fachada queda en x + w
            porteña(x + w, zf, 2, w - 0.2, d, lvl, floors)
        else:
            far_house(x, x + w - 0.2, zf, zf + d, lvl, floors * FH)
        keep_foot(x, x + w, zf, zf + d)
        x += w
# más arriba: el cerro sigue (casas lejanas)
z = front_zs0(FRONT_ROWS) + 1.0
while z < 230.0:
    x = -175.0 + random.uniform(0, 4)
    while x < 70.0:
        w = random.uniform(5.0, 8.5)
        d = random.uniform(5.0, 7.0)
        base = ground(x + w / 2, z + d / 2)
        if base >= PLAN_H + 1.0 and random.random() < 0.88:
            far_house(x, x + w, z, z + d, base, random.choice([2.7, 5.4, 5.4, 8.1]))
        x += w + random.uniform(0.4, 2.5)
    z += random.uniform(7.5, 9.5)
# a los lados de las terrazas de enfrente, también casas (para que no queden muros pelados)
for i in range(160):
    x = random.choice([random.uniform(-175, -47), random.uniform(18, 70)])
    z = random.uniform(30, 84)
    if terrace_at(x, z) or not free_spot(x, z, 3.0) or ground(x, z) < PLAN_H + 1.0:
        continue
    far_house(x, x + random.uniform(4, 8), z, z + random.uniform(5, 7), ground(x, z), random.choice([2.7, 5.4, 5.4, 8.1]))
for i in range(220):    # costado -X (detrás de la Calle Subida)
    x = random.uniform(-175, -48)
    z = random.uniform(-74, 28)
    if terrace_at(x, z) or not free_spot(x, z, 4.0):
        continue
    far_house(x, x + random.uniform(4, 8), z, z + random.uniform(5, 7), ground(x, z), random.choice([2.7, 5.4, 5.4, 8.1]))

# el segundo ascensor: vía por el corredor del cerro de enfrente, de la 1ª a la 5ª calle
h_b, h_t = rail2_h(ASC2_Z0), rail2_h(ASC2_Z1)
for dx in (-0.6, 0.6):
    tube(f"Asc2_Rail{dx}", [(ASC2_X + dx, ASC2_Z0, h_b + 0.25), (ASC2_X + dx, ASC2_Z1, h_t + 0.25)], 0.05, "Metal_Painted", 6)
bm = bmesh.new()
pts = []
for (zz, hh) in ((ASC2_Z0, h_b), (ASC2_Z1, h_t)):
    for dx in (-0.9, 0.9):
        pts.append(bm.verts.new(P(ASC2_X + dx, zz, hh)))
        pts.append(bm.verts.new(P(ASC2_X + dx, zz, hh - 0.6)))
a0, a1, a2, a3, b0, b1, b2, b3 = pts
for fc_ in ((a0, b0, b2, a2), (a1, a3, b3, b1), (a0, a1, b1, b0), (a2, b2, b3, a3)):
    bm.faces.new(fc_)
bm.normal_update()
world_uv(bm, 2.0)
obj_from_bm("Asc2_Track", bm, "Concrete_Wall")
for i in range(1, 6):
    zz = ASC2_Z0 + (ASC2_Z1 - ASC2_Z0) * i / 6
    gbox(f"Asc2_Pier{i}", ASC2_X - 0.3, ASC2_X + 0.3, zz - 0.3, zz + 0.3, ground(ASC2_X, zz) - 1.0, rail2_h(zz) - 0.6,
         "Concrete_Wall", 2.0)
# arriba: la caseta sobre la 5ª calle, mirando a la cancha, con su letrero
top_lvl = front_level(4)
porteña(ASC2_X + 2.0, ASC2_Z1 + 0.4, 2, 4.0, 3.6, top_lvl, 1, siding="Calamina_C3", roof_kind="Roof_Zinc_Red", detail=False)
quad("Asc2_Sign", [(ASC2_X + 1.9, ASC2_Z1 + 0.34, top_lvl + 2.2), (ASC2_X - 1.9, ASC2_Z1 + 0.34, top_lvl + 2.2),
                   (ASC2_X - 1.9, ASC2_Z1 + 0.34, top_lvl + 3.05), (ASC2_X + 1.9, ASC2_Z1 + 0.34, top_lvl + 3.05)],
     region_uvs("ascensor"), "Valpo_Atlas")
# abajo: un alero sobre la parada, en la 1ª calle
b_lvl = front_level(0)
for (px, pz) in ((ASC2_X - 2.0, FRONT_Z0 + 1.2), (ASC2_X + 2.0, FRONT_Z0 + 1.2), (ASC2_X - 2.0, ASC2_Z0 - 0.6),
                 (ASC2_X + 2.0, ASC2_Z0 - 0.6)):
    tube(f"Asc2_Post{px}_{pz}", [(px, pz, b_lvl), (px, pz, b_lvl + 3.0)], 0.06, "Metal_Painted", 6)
gbox("Asc2_Alero", ASC2_X - 2.3, ASC2_X + 2.3, FRONT_Z0 + 0.9, ASC2_Z0 - 0.3, b_lvl + 3.0, b_lvl + 3.15, "Roof_Zinc_Green", 1.0)
ASC2_SLOPE = (h_t - h_b) / (ASC2_Z1 - ASC2_Z0)
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
for v in bm.verts:
    lz = -v.co.y * 2.8          # z de Godot (a lo largo de la vía)
    if v.co.z < 0:
        v.co = Vector((v.co.x * 2.2, v.co.y * 2.8, ASC2_SLOPE * lz))
    else:
        v.co = Vector((v.co.x * 2.2, v.co.y * 2.8, 3.0))
uvl = bm.loops.layers.uv.new("UVMap")
for fc_ in bm.faces:
    for k, lp in enumerate(fc_.loops):
        lp[uvl].uv = car_uv[k % 4]
obj_car2 = obj_from_bm("Ascensor2_Carro", bm, "Valpo_Atlas")
obj_car2.location = P(ASC2_X, ASC2_Z0 + 2.4, rail2_h(ASC2_Z0 + 2.4) + 0.3)
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
for v in bm.verts:
    v.co = Vector((v.co.x * 2.5, v.co.y * 3.1, v.co.z * 0.15 + 3.07))
world_uv(bm, 1.0)
roof2 = obj_from_bm("Ascensor2_Carro_Roof", bm, "Roof_Zinc_Green")
roof2.parent = obj_car2
print("ASCENSOR2 x", ASC2_X, "z", ASC2_Z0, round(h_b + 0.25, 2), "->", ASC2_Z1, round(h_t + 0.25, 2))

# ================================================================ BARRIO VIVO: postes, cables, faroles, árboles
POLES = [(-24.0, -8.7), (-14.0, -8.7), (-4.0, -8.7), (6.0, -8.7), (14.0, -11.5), (19.5, -4.0), (19.5, 8.0),
         (-28.5, -4.0)]
for i, (x, z) in enumerate(POLES):
    g = ground(x, z)
    tube(f"Pole{i}", [(x, z, g - 0.5), (x, z, g + 8.8)], 0.14, "Concrete_Grey", 8)
    gbox(f"Pole{i}_Cross", x - 0.8, x + 0.8, z - 0.06, z + 0.06, g + 8.1, g + 8.22, "Wood_Trim", 1.0)
    if i % 3 == 0:  # el "tarro" (transformador) en algunos postes
        tube(f"Pole{i}_Trafo", [(x + 0.35, z, g + 6.2), (x + 0.35, z, g + 7.3)], 0.32, "Metal_Plain", 8)


def cable(name, a, b, sag):
    pts = []
    for k in range(9):
        t = k / 8
        pts.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t - sag * 4 * t * (1 - t)))
    tube(name, pts, 0.014, "Cable", 4)


# los cables corren por la calle de atrás y bajan por los costados; nunca cruzan entre la cámara y la cancha
for i in range(6):
    a, b = POLES[i], POLES[i + 1]
    ga, gb = ground(*a), ground(*b)
    for k, dh in enumerate((8.4, 8.05, 7.7, 7.2)):
        if i == 4 and k >= 2:
            continue   # los dos cables bajos de este tramo cruzaban el camino del ascensor
        cable(f"Cable{i}_{k}", (a[0], a[1], ga + dh), (b[0], b[1], gb + dh), 0.5 + 0.15 * k)
for (pa, pb) in ((7, 0), (7, 1)):
    a, b = POLES[pa], POLES[pb]
    ga, gb = ground(*a), ground(*b)
    for k, dh in enumerate((8.3, 7.8)):
        cable(f"CableS{pa}{pb}_{k}", (a[0], a[1], ga + dh), (b[0], b[1], gb + dh), 0.6)
# acometidas: del poste a las fachadas de la primera fila
for i, (x, z) in enumerate(POLES[:4]):
    g = ground(x, z)
    for dx in (-2.5, 2.5):
        cable(f"Drop{i}{dx}", (x, z, g + 7.6), (x + dx, -12.25, street_level(0) + 5.0), 0.4)

# cerro de enfrente: postes y cables por la 1ª y la 2ª calle (por el borde de abajo, junto al muro)
for r in range(2):
    zp = front_zs0(r) + 0.6
    FP = [(x_, zp) for x_ in (-40.0, -29.0, -20.5, -8.0, 6.0, 17.0 - 1.5 * r)]
    for i, (x, z) in enumerate(FP):
        g = ground(x, z)
        tube(f"FPole{r}_{i}", [(x, z, g - 0.5), (x, z, g + 8.8)], 0.14, "Concrete_Grey", 8)
        gbox(f"FPole{r}_{i}_Cross", x - 0.8, x + 0.8, z - 0.06, z + 0.06, g + 8.1, g + 8.22, "Wood_Trim", 1.0)
    for i in range(len(FP) - 1):
        a_, b_ = FP[i], FP[i + 1]
        g = ground(*a_)
        for kk, dh in enumerate((8.4, 8.05, 7.7)):
            cable(f"FCable{r}_{i}_{kk}", (a_[0], a_[1], g + dh), (b_[0], b_[1], g + dh), 0.5 + 0.15 * kk)
LAMPS = [(-10.0, -8.7), (2.0, -8.7), (10.5, -8.7), (-28.5, -10.0), (-20.0, 10.0), (-12.0, 9.6), (10.8, 6.0),
         (-24.0, front_zs0(0) + 0.7), (-12.0, front_zs0(0) + 0.7), (10.0, front_zs0(0) + 0.7), (-3.5, front_zs0(1) + 0.7)]
lamp_heads = []
for i, (x, z) in enumerate(LAMPS):
    g = ground(x, z)
    tube(f"Farol{i}", [(x, z, g), (x, z, g + 3.6)], 0.06, "Metal_Painted", 8)
    zz = z + (0.5 if z < 0 else -0.5)
    tube(f"Farol{i}_Arm", [(x, z, g + 3.5), (x, zz, g + 3.8)], 0.035, "Metal_Painted", 6)
    gbox(f"Farol{i}_Head", x - 0.2, x + 0.2, zz - 0.2, zz + 0.2, g + 3.55, g + 3.95, "Lamp_Warm", 1.0)
    lamp_heads.append((x, round(g + 3.75, 2), zz))
print("FAROLES", lamp_heads)


def card(name, c, size, yaw, tilt, material):
    """Tarjeta cuadrada (2 caras) de follaje, centrada en c, girada en Z (yaw) y ladeada (tilt)."""
    ax = Vector((math.cos(yaw), math.sin(yaw), 0.0))
    up = Vector((0.0, 0.0, 1.0))
    up = (up * math.cos(tilt) + Vector((-math.sin(yaw), math.cos(yaw), 0.0)) * math.sin(tilt)).normalized()
    h = size / 2
    corners = [c - ax * h - up * h, c + ax * h - up * h, c + ax * h + up * h, c - ax * h + up * h]
    me = bpy.data.meshes.new(name)
    me.from_pydata(corners, [], [(0, 1, 2, 3)])
    l = me.uv_layers.new(name="UVMap")
    for i, lp in enumerate(me.loops):
        l.data[i].uv = [(0, 0), (1, 0), (1, 1), (0, 1)][lp.vertex_index]
    me.materials.append(mat(material))
    ob = bpy.data.objects.new(name, me)
    sc.collection.objects.link(ob)


def tree(name, x, z, h, r):
    """Árbol con forma: tronco algo torcido con ramas, copa de varios racimos (volumen + tarjetas de hojas)."""
    g = ground(x, z)
    top = (x + random.uniform(-0.4, 0.4), z + random.uniform(-0.4, 0.4), g + h * 0.55)
    mid = (x + random.uniform(-0.2, 0.2), z + random.uniform(-0.2, 0.2), g + h * 0.3)
    tube(name + "_Trunk", [(x, z, g - 0.3), mid, top], 0.17, "Bark", 6)
    clusters = []
    for k in range(random.randint(3, 5)):
        a = random.uniform(0, math.tau)
        dist = r * random.uniform(0.35, 0.7)
        cc = (top[0] + math.cos(a) * dist, top[1] + math.sin(a) * dist, top[2] + h * random.uniform(0.15, 0.4))
        tube(f"{name}_Branch{k}", [top, cc], 0.07, "Bark", 4)
        clusters.append(cc)
    clusters.append((top[0], top[1], top[2] + h * 0.42))
    for k, cc in enumerate(clusters):
        rr = r * random.uniform(0.55, 0.8)
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=rr * 0.8)
        c = P(*cc)
        for v in bm.verts:
            s = 1.0 + random.uniform(-0.2, 0.2)
            v.co = Vector((v.co.x * s, v.co.y * s, v.co.z * s * 0.8)) + c
        bm.normal_update()
        world_uv(bm, 1.0)
        obj_from_bm(f"{name}_Leaves{k}", bm, "Tree_Leaves")
        for j in range(3):
            card(f"{name}_Card{k}_{j}", c + Vector((random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), random.uniform(-0.2, 0.3))),
                 rr * 2.6, random.uniform(0, math.pi), random.uniform(-0.5, 0.5), "Leaf_Card")


def palm(name, x, z, h):
    """Palmera: tronco curvo y una corona de hojas que caen."""
    g = ground(x, z)
    lean = Vector((random.uniform(-1, 1), random.uniform(-1, 1), 0)).normalized() * random.uniform(0.6, 1.4)
    pts = [(x + lean.x * (t ** 2), z + lean.y * (t ** 2), g - 0.3 + h * t) for t in (0, 0.3, 0.6, 0.85, 1.0)]
    tube(name + "_Trunk", pts, 0.22, "Bark", 6)
    tx, tz, th = pts[-1]
    for k in range(10):
        a = k / 10 * math.tau + random.uniform(-0.2, 0.2)
        d = Vector((math.cos(a), -math.sin(a), 0))     # en Blender
        side = Vector((-d.y, d.x, 0))
        base = P(tx, tz, th)
        p1 = base + d * 1.6 + Vector((0, 0, 0.5))
        p2 = base + d * 3.2 + Vector((0, 0, -0.6 - random.uniform(0, 0.6)))
        w = 0.5
        for j, (pa, pb) in enumerate(((base, p1), (p1, p2))):
            me = bpy.data.meshes.new(f"{name}_F{k}{j}")
            me.from_pydata([pa - side * w, pa + side * w, pb + side * w, pb - side * w], [], [(0, 1, 2, 3)])
            l = me.uv_layers.new(name="UVMap")
            v0, v1 = (0.0, 0.5) if j == 0 else (0.5, 1.0)
            uvs = [(0, v0), (1, v0), (1, v1), (0, v1)]
            for i, lp in enumerate(me.loops):
                l.data[i].uv = uvs[lp.vertex_index]
            me.materials.append(mat("Palm_Frond"))
            ob = bpy.data.objects.new(f"{name}_F{k}{j}", me)
            sc.collection.objects.link(ob)


TREE_SPOTS = [(-20.0, 13.0), (-26.0, 9.0), (-16.5, 15.5), (20.3, 16.0),
              (29.3, -30.0), (38.3, 24.0), (21.0, 11.6), (-22.0, -19.3), (2.5, -19.3), (47.3, -45.0), (-29.5, -15.0)]
PALM_SPOTS = [(-23.5, 15.5), (29.3, 3.0)]
planted = 0
for i, (x, z) in enumerate(TREE_SPOTS):
    if free_spot(x, z, 0.8):
        tree(f"Tree{i}", x, z, random.uniform(5.0, 7.0), random.uniform(1.7, 2.3))
        planted += 1
for i, (x, z) in enumerate(PALM_SPOTS):
    if free_spot(x, z, 0.6):
        palm(f"Palm{i}", x, z, random.uniform(7.0, 9.5))
        planted += 1
print("ARBOLES", planted)
# letrero del pasaje (en la calle de atrás)
quad("Sign_Pasaje", [(-6.0 - 1.8, -8.75, WALL_H + 2.0), (-4.6 - 1.8, -8.75, WALL_H + 2.0), (-4.6 - 1.8, -8.75, WALL_H + 2.35),
                     (-6.0 - 1.8, -8.75, WALL_H + 2.35)], region_uvs("pasaje"), "Valpo_Atlas")
tube("Sign_PasajePole", [(-7.1, -8.8, WALL_H), (-7.1, -8.8, WALL_H + 2.0)], 0.03, "Metal_Plain", 6)


# ================================================================ control: nada se cruza en el camino del carro
# Barre la caja del carro por toda la vía y avisa qué objetos toca (no debería tocar nada salvo su propia vía).
def _asc_check(car_name, positions, skip, tag):
    from mathutils.bvhtree import BVHTree
    car = sc.objects[car_name]
    bm = bmesh.new()
    for (cx, cz, ch) in positions:
        b = bmesh.new()
        b.from_mesh(car.data)
        for v in b.verts:
            v.co = Vector((v.co.x * 1.05 + cx, v.co.y * 1.05 - cz, v.co.z + ch + 0.08))
        tmp = bpy.data.meshes.new("tmp")
        b.to_mesh(tmp)
        bm.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
        b.free()
    sweep = BVHTree.FromBMesh(bm)
    hits = []
    for o in sc.objects:
        if o.type != "MESH" or o.name.startswith(skip + ("Sea", "Terrain")):
            continue
        ob = bmesh.new()
        ob.from_mesh(o.data)
        ob.transform(o.matrix_world)
        if ob.faces and sweep.overlap(BVHTree.FromBMesh(ob)):
            vs = [v.co for v in ob.verts]
            hits.append("%s x%.1f..%.1f z%.1f..%.1f h%.1f..%.1f" % (o.name, min(v.x for v in vs), max(v.x for v in vs),
                        -max(v.y for v in vs), -min(v.y for v in vs), min(v.z for v in vs), max(v.z for v in vs)))
        ob.free()
    print(tag, len(hits))
    for h in hits:
        print("  CHOQUE", h)


_asc_check("Ascensor_Carro", [(x_ * 0.5, ASC_Z, rail_h(x_ * 0.5) + 0.3) for x_ in range(34, 106)],
           ("Ascensor_Carro", "Asc_Track", "Asc_Rail", "Asc_Pier"), "ASCENSOR_CHOQUES")
_asc_check("Ascensor2_Carro", [(ASC2_X, z_ * 0.5, rail2_h(z_ * 0.5) + 0.3) for z_ in range(int(ASC2_Z0 * 2) + 5, int(ASC2_Z1 * 2) - 3)],
           ("Ascensor2_Carro", "Asc2_Track", "Asc2_Rail", "Asc2_Pier"), "ASCENSOR2_CHOQUES")

# ================================================================ unir por material y exportar
for o in list(sc.objects):
    if o.type == "CURVE":
        bpy.context.view_layer.objects.active = o
        for x_ in sc.objects:
            x_.select_set(x_ == o)
        bpy.ops.object.convert(target="MESH")
for o in sc.objects:
    if o.type == "MESH":
        smooth = o.name.startswith(("Goal_Frame", "Goal_Back", "Rail_", "Asc_Rail", "Stair_Rail", "Pole", "Farol", "Cable",
                                    "Drop", "Crane")) or o.name == "Terrain" or "_Leaves" in o.name or "Trunk" in o.name
        for p in o.data.polygons:
            p.use_smooth = smooth
KEEP = ("Court_Paint", "Ascensor_Carro", "Ascensor_Carro_Roof", "Ascensor2_Carro", "Ascensor2_Carro_Roof", "Sea", "Terrain")
# (los barcos se dibujan siempre: sus caras quedan hacia afuera con recalc_face_normals)
groups = {}
for o in sc.objects:
    if o.type != "MESH" or o.name in KEEP or not o.data.materials:
        continue
    groups.setdefault(o.data.materials[0].name, []).append(o)
for key, objs in groups.items():
    if len(objs) > 1:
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
print("VALPO_OK", OUT, "objetos", len(sc.objects), "triangulos", tris, "casas", house_n, "materiales", sorted(MATS))

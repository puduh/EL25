"""EL 25 — Viste al personaje héroe con ropa de fútbol callejero.

Uso: python3 dress_hero.py <squad.json> <id_jugador> <entrada.blend> <salida.blend> <carpeta_texturas_salida>

Qué hace (como para 10 años):
 1. Los jeans se cortan bajo la rodilla y se ensanchan: quedan shorts holgados.
 2. Se crean calcetas altas de fútbol a partir de las piernas.
 3. Se pinta una camiseta nueva (rayas, número, cuello) "proyectando" un diseño 3D sobre la tela.
    Se conservan las arrugas y la sombra de la ropa original (mapas normal y AO).
 4. La piel se broncea un poco.
Todo lo de MakeHuman usado aquí es CC0. Los diseños de camiseta son originales de EL 25.
"""
import json
import math
import os
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Vector, kdtree
from PIL import Image, ImageDraw, ImageFilter, ImageFont

CFG_PATH, PID, SRC, OUT, TEXDIR = sys.argv[-5:]
CFG = json.load(open(CFG_PATH))[PID]
os.makedirs(TEXDIR, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=SRC)

# ------------------------------------------------------------------ diseño del jugador (squad.json)
_k = CFG["kit"]
KIT = {"shirt": _k["shirt"], "stripe": _k["accent"], "trim": _k["trim"], "number": _k["number_col"],
       "number_out": _k["number_out"], "shorts": _k["shorts"], "shorts_stripe": _k["shorts_stripe"],
       "socks": _k["socks"], "socks_band": _k["socks_band"], "number_text": _k["number"], "pattern": _k["pattern"]}
HEM_Z = 0.47        # largo del short (bajo la rodilla, como en la referencia)
SOCK_TOP = 0.43     # calcetas hasta justo bajo la rodilla
SOCK_BOTTOM = 0.07

body = bpy.data.objects["Hero_Body"]
rig = bpy.data.objects["Hero_Body.rig"]
cloth = bpy.data.objects["Hero_Body.male_casualsuit06"]
cloth.name = "Hero_Kit"


def bone_head(name):
    return rig.matrix_world @ rig.data.bones[name].head_local


# escala de alturas: las medidas de abajo se tomaron en Nico (cuello a 1,59 m)
S = bone_head("mixamorig:Neck").z / 1.59
ARMX = bone_head("mixamorig:LeftArm").x
HEM_Z *= S
SOCK_TOP *= S
SOCK_BOTTOM *= S


# ------------------------------------------------------------------ 1. clasificar camiseta / jeans por color
mat = cloth.data.materials[0]
nodes = mat.node_tree.nodes
diff_img = next(n.image for n in nodes if n.type == "TEX_IMAGE" and "diffuse" in n.image.name)
ao_img = next(n.image for n in nodes if n.type == "TEX_IMAGE" and "_ao" in n.image.name)
nor_img = next(n.image for n in nodes if n.type == "TEX_IMAGE" and "normal" in n.image.name)


def img_np(img):
    w, h = img.size
    a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    return a[::-1]  # fila 0 = arriba (como PIL)


DIFF = img_np(diff_img)
AO = img_np(ao_img)
NOR = img_np(nor_img)
TW, TH = diff_img.size

bm = bmesh.new()
bm.from_mesh(cloth.data)
uvl = bm.loops.layers.uv.active
bm.faces.ensure_lookup_table()


def face_is_jeans(f):
    u = sum(lp[uvl].uv.x for lp in f.loops) / len(f.loops)
    v = sum(lp[uvl].uv.y for lp in f.loops) / len(f.loops)
    z = f.calc_center_median().z
    if z > 1.02 * S:
        return False  # arriba de la cintura siempre es camiseta (incluye el parche del logo)
    if z < 0.9 * S:
        return True
    px = DIFF[int((1 - v) * (TH - 1)) % TH, int(u * (TW - 1)) % TW]
    return px[:3].mean() < 0.55  # en la cintura: lo claro es camiseta, el resto es short


jeans_layer = bm.faces.layers.int.new("is_shorts")
for f in bm.faces:
    f[jeans_layer] = 1 if face_is_jeans(f) else 0

# ------------------------------------------------------------------ 2. jeans -> shorts holgados
cut = [f for f in bm.faces if f[jeans_layer] and f.calc_center_median().z < HEM_Z]
bmesh.ops.delete(bm, geom=cut, context="FACES")
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
legs = {}
for side in ("Left", "Right"):
    legs[side] = (bone_head(f"mixamorig:{side}UpLeg"), bone_head(f"mixamorig:{side}Leg"))
for v in bm.verts:
    if not any(f[jeans_layer] for f in v.link_faces) or v.co.z > 0.92 * S:
        continue
    side = "Left" if v.co.x > 0 else "Right"
    a, b = legs[side]
    ab = b - a
    t = max(0.0, min(1.0, (v.co - a).dot(ab) / ab.length_squared))
    axis_pt = a + ab * t
    off = v.co - axis_pt
    off.z = 0
    k = max(0.0, min(1.0, (0.92 * S - v.co.z) / (0.92 * S - HEM_Z)))
    grow = 1.0 + 0.38 * (k ** 0.8)  # más ancho hacia el borde
    v.co.x = axis_pt.x + off.x * grow
    v.co.y = axis_pt.y + off.y * grow
# camiseta un poco más suelta (corte de fútbol)
for v in bm.verts:
    if all(not f[jeans_layer] for f in v.link_faces) and 0.9 * S < v.co.z < 1.45 * S and abs(v.co.x) < ARMX * 0.95:
        v.co.x *= 1.03
        v.co.y *= 1.04
bm.to_mesh(cloth.data)
cloth.data.update()

# bordes (cuello, puños, bastas) para pintar ribetes
shirt_layer = bm.faces.layers.int["is_shorts"]
shirt_verts = [v for v in bm.verts if not any(f[shirt_layer] for f in v.link_faces)]
shirt_bottom = min(v.co.z for v in shirt_verts)
# ribetes solo en cuello, puños y basta inferior (no en agujeros internos de la malla)
boundary = [v.co.copy() for v in shirt_verts if any(e.is_boundary for e in v.link_edges)
            and (v.co.z > 1.42 * S or abs(v.co.x) > ARMX + 0.04 or v.co.z < shirt_bottom + 0.03)]
boundary_short = [v.co.copy() for v in bm.verts if any(e.is_boundary for e in v.link_edges)
                  and all(f[shirt_layer] for f in v.link_faces)]
kd_s = kdtree.KDTree(max(1, len(boundary_short)))
for i, c in enumerate(boundary_short):
    kd_s.insert(c, i)
kd_s.balance()
kd = kdtree.KDTree(len(boundary))
for i, c in enumerate(boundary):
    kd.insert(c, i)
kd.balance()

# ------------------------------------------------------------------ 3. pintar camiseta y short (proyección 3D -> textura)
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def number_mask(txt, w=512, h=512):
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype(FONT, 420)
    bb = d.textbbox((0, 0), txt, font=f)
    d.text(((w - bb[2] - bb[0]) / 2, (h - bb[3] - bb[1]) / 2), txt, font=f, fill=255, stroke_width=0)
    out = Image.new("L", (w, h), 0)
    ImageDraw.Draw(out).text(((w - bb[2] - bb[0]) / 2, (h - bb[3] - bb[1]) / 2), txt, font=f, fill=255,
                             stroke_width=18, stroke_fill=255)
    return np.array(im, dtype=np.float32) / 255, np.array(out, dtype=np.float32) / 255


NUM_IN, NUM_OUT = number_mask(KIT["number_text"])


def sample_mask(mask, u, v):
    h, w = mask.shape
    x = np.clip((u * (w - 1)).astype(int), 0, w - 1)
    y = np.clip(((1 - v) * (h - 1)).astype(int), 0, h - 1)
    return mask[y, x]


def sun_mask(w=256, h=256):
    """Dibujo original del pecho: un sol de 25 rayos (EL 25)."""
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    for r in range(25):
        a = r / 25 * math.tau
        d.line([w / 2 + math.cos(a) * 38, h / 2 + math.sin(a) * 38, w / 2 + math.cos(a) * 118,
                h / 2 + math.sin(a) * 118], fill=255, width=9)
    d.ellipse([w / 2 - 30, h / 2 - 30, w / 2 + 30, h / 2 + 30], outline=255, width=10)
    return np.array(im.filter(ImageFilter.GaussianBlur(1)), dtype=np.float32) / 255


SUN = sun_mask()


def paint_pattern(c, px, py, pz, f):
    """Diseño de la camiseta en coordenadas 3D (no se deforma con las costuras de la textura)."""
    acc = np.array(KIT["stripe"], dtype=np.float32)
    body_zone = np.abs(px) < ARMX * 0.95
    p = KIT["pattern"]
    if p == "stripes":
        c[(np.mod(px + 0.0225, 0.045) < 0.0075) & body_zone] = acc
    elif p == "hoop":
        c[(pz > 1.21 * S) & (pz < 1.30 * S) & (np.abs(px) < ARMX * 1.05)] = acc
    elif p == "print":
        if f.normal.y < -0.25:  # solo adelante
            u = (px + 0.11) / 0.22
            v = (pz - 1.10 * S) / 0.22
            ok = (u > 0) & (u < 1) & (v > 0) & (v < 1)
            m = sample_mask(SUN, u, v) * ok
            c = c * (1 - m[..., None]) + acc * m[..., None]
    elif p == "worn":
        n = (np.sin(px * 31 + 1.3) * np.sin(pz * 23 + 0.7) + np.sin(py * 37 + pz * 11 + 2.1) * 0.6
             + np.sin(px * 71 - pz * 53) * 0.25)
        m = np.clip((n - 0.45) * 2.5, 0, 1)
        c = c * (1 - 0.7 * m[..., None]) + acc * 0.7 * m[..., None]
    elif p == "collar":
        pass  # el diseño "cuello" es solo el cuello ancho (ver ribete más abajo)
    elif p == "sash":
        d = px * 0.78 + (pz - 1.2 * S) * 0.62
        c[(np.abs(d) < 0.045) & body_zone] = acc
    return c


col = np.zeros((TH, TW, 3), dtype=np.float32)
painted = np.zeros((TH, TW), dtype=bool)
bm.faces.ensure_lookup_table()
uvl = bm.loops.layers.uv.active
jeans_layer = bm.faces.layers.int["is_shorts"]

chest_c = (bone_head("mixamorig:Spine1") + bone_head("mixamorig:Spine2")) / 2

for f in bm.faces:
    is_shorts = f[jeans_layer] == 1
    loops = f.loops
    for tri in [[0, k, k + 1] for k in range(1, len(loops) - 1)]:  # abanico: sirve para cualquier polígono
        uv = np.array([[loops[i][uvl].uv.x * (TW - 1), (1 - loops[i][uvl].uv.y) * (TH - 1)] for i in tri])
        P = np.array([list(loops[i].vert.co) for i in tri])
        x0, y0 = np.floor(uv.min(0)).astype(int)
        x1, y1 = np.ceil(uv.max(0)).astype(int)
        x0, y0 = max(x0, 0), max(y0, 0)
        x1, y1 = min(x1, TW - 1), min(y1, TH - 1)
        if x1 < x0 or y1 < y0:
            continue
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        (ax, ay), (bx, by), (cx, cy) = uv
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-9:
            continue
        w0 = ((by - cy) * (xs - cx) + (cx - bx) * (ys - cy)) / den
        w1 = ((cy - ay) * (xs - cx) + (ax - cx) * (ys - cy)) / den
        w2 = 1 - w0 - w1
        inside = (w0 >= -0.02) & (w1 >= -0.02) & (w2 >= -0.02)
        if not inside.any():
            continue
        pos = w0[..., None] * P[0] + w1[..., None] * P[1] + w2[..., None] * P[2]
        px, py, pz = pos[..., 0], pos[..., 1], pos[..., 2]
        n = f.normal
        # distancia a un borde (para ribetes)
        tree = kd_s if is_shorts else kd
        dist = np.vectorize(lambda a, b, c: tree.find((a, b, c))[2])(px, py, pz)
        c = np.zeros(px.shape + (3,), dtype=np.float32)
        if is_shorts:
            c[:] = KIT["shorts"]
            # franja lateral: donde la tela mira hacia afuera (costado de la pierna)
            side = np.abs(px) > 0.0
            legx = np.where(px > 0, legs["Left"][0].x, legs["Right"][0].x)
            outward = (px - legx) * np.sign(px)
            stripe = (outward > 0.065) & (np.abs(py - legs["Left"][0].y) < 0.03) & side
            c[stripe] = KIT["shorts_stripe"]
            c[dist < 0.012] = np.array(KIT["shorts"]) * 0.6  # basta con costura
        else:
            c[:] = KIT["shirt"]
            c = paint_pattern(c, px, py, pz, f)
            c[dist < (0.04 if KIT["pattern"] == "collar" else 0.018)] = KIT["trim"]
            # número grande en la espalda (+Y) y chico en el pecho izquierdo (+X)
            if n.y > 0.25 and f.calc_center_median().y > chest_c.y + 0.02:
                u = (0.15 - px) / 0.30  # visto desde atrás, +X queda a la izquierda
                v = (pz - 1.08 * S) / 0.30
                ok = (u > 0) & (u < 1) & (v > 0) & (v < 1)
                mo = sample_mask(NUM_OUT, u, v) * ok
                mi = sample_mask(NUM_IN, u, v) * ok
                c = c * (1 - mo[..., None]) + np.array(KIT["number_out"]) * mo[..., None]
                c = c * (1 - mi[..., None]) + np.array(KIT["number"]) * mi[..., None]
            elif n.y < -0.25 and f.calc_center_median().y < chest_c.y - 0.02:
                u = (px - 0.045) / 0.09
                v = (pz - 1.33 * S) / 0.09
                ok = (u > 0) & (u < 1) & (v > 0) & (v < 1)
                mi = sample_mask(NUM_IN, u, v) * ok
                c = c * (1 - mi[..., None]) + np.array(KIT["number"]) * mi[..., None]
        sub = col[y0:y1 + 1, x0:x1 + 1]
        sub[inside] = c[inside]
        painted[y0:y1 + 1, x0:x1 + 1] |= inside

# sombra y arrugas de la prenda original
ao = AO[..., 0:1]
shade = 0.45 + 0.55 * ao
lum = DIFF[..., :3].mean(axis=2, keepdims=True)
fold = 1.0  # no usar el color original: arrastraría el logo; las arrugas vienen del mapa normal y AO
rgb = np.clip(col * shade * fold, 0, 1)
# tejido fino
rng = np.random.default_rng(3)
rgb *= (1 + rng.normal(0, 0.025, rgb.shape[:2])[..., None]).astype(np.float32)
img = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8))
mask = Image.fromarray((painted * 255).astype(np.uint8))
# relleno de bordes UV (evita costuras)
for _ in range(6):
    grown = img.filter(ImageFilter.MaxFilter(5))
    img = Image.composite(img, grown, mask)
    mask = mask.filter(ImageFilter.MaxFilter(5))
img.save(f"{TEXDIR}/hero_kit_diffuse.png")
# normal: suaviza la trama de mezclilla en el short (queda tela deportiva)
nor = NOR[..., :3].copy()
flat = np.array([0.5, 0.5, 1.0], dtype=np.float32)
short_mask = np.zeros((TH, TW), dtype=bool)
Image.fromarray((nor * 255).astype(np.uint8)).save(f"{TEXDIR}/hero_kit_normal.png")
print("KIT_TEXTURE_OK")

bm.to_mesh(cloth.data)
bm.free()

# ------------------------------------------------------------------ 4. mostrar la pierna bajo el short y crear calcetas
vg = body.vertex_groups.get("Delete.male_casualsuit06")
show = [v.index for v in body.data.vertices if v.co.z < HEM_Z + 0.05]
vg.remove(show)

sock_obj = body.copy()
sock_obj.data = body.data.copy()
sock_obj.name = "Hero_Socks"
bpy.context.scene.collection.objects.link(sock_obj)
for m in list(sock_obj.modifiers):
    if m.type != "ARMATURE":
        sock_obj.modifiers.remove(m)
bm = bmesh.new()
bm.from_mesh(sock_obj.data)
hide_body = set()
helper_idx = sock_obj.vertex_groups["body"].index if "body" in sock_obj.vertex_groups else None
deform = bm.verts.layers.deform.active
keep_faces = []
for f in bm.faces:
    ok = all(SOCK_BOTTOM < v.co.z < SOCK_TOP for v in f.verts)
    if ok and helper_idx is not None:
        ok = all(helper_idx in v[deform] for v in f.verts)
    if ok:
        keep_faces.append(f)
        hide_body.update(v.index for v in f.verts)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in set(keep_faces)], context="FACES")
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
bm.normal_update()
for v in bm.verts:
    v.co += v.normal * 0.0045
bm.to_mesh(sock_obj.data)
bm.free()
sock_obj.data.materials.clear()
sm = bpy.data.materials.new("Hero_Socks")
sm.use_nodes = True
bs = sm.node_tree.nodes["Principled BSDF"]
bs.inputs["Roughness"].default_value = 0.9
# textura de calceta: rojo con banda blanca arriba y canal acanalado (rib) en la normal
SW, SH = 512, 512
sock_img = Image.new("RGB", (SW, SH), tuple(int(c * 255) for c in KIT["socks"]))
sock_obj.data.uv_layers.new(name="SockUV")
uvs = sock_obj.data.uv_layers["SockUV"].data
for poly in sock_obj.data.polygons:
    for li in poly.loop_indices:
        co = sock_obj.data.vertices[sock_obj.data.loops[li].vertex_index].co
        side = 1 if co.x > 0 else -1
        cx = legs["Left" if side > 0 else "Right"][1].x
        ang = math.atan2(co.x - cx, co.y - legs["Left"][1].y)
        uvs[li].uv = (0.5 + ang / math.tau, (co.z - SOCK_BOTTOM) / (SOCK_TOP - SOCK_BOTTOM))
sock_obj.data.uv_layers.active = sock_obj.data.uv_layers["SockUV"]
d = ImageDraw.Draw(sock_img)
band = tuple(int(c * 255) for c in KIT["socks_band"])
d.rectangle([0, 0, SW, int(SH * 0.09)], fill=band)
d.rectangle([0, int(SH * 0.12), SW, int(SH * 0.16)], fill=band)
for x in range(0, SW, 8):  # canal acanalado sutil
    d.line([x, 0, x, SH], fill=tuple(int(c * 0.88) for c in sock_img.getpixel((x, SH - 5))), width=2)
sock_img.save(f"{TEXDIR}/hero_socks_diffuse.png")
nrm = Image.new("RGB", (SW, SH), (128, 128, 255))
dn = ImageDraw.Draw(nrm)
for x in range(0, SW, 8):
    dn.line([x, 0, x, SH], fill=(96, 128, 245), width=2)
    dn.line([x + 3, 0, x + 3, SH], fill=(160, 128, 245), width=2)
nrm = nrm.filter(ImageFilter.GaussianBlur(1))
nrm.save(f"{TEXDIR}/hero_socks_normal.png")
t = sm.node_tree.nodes.new("ShaderNodeTexImage")
t.image = bpy.data.images.load(f"{TEXDIR}/hero_socks_diffuse.png")
sm.node_tree.links.new(t.outputs["Color"], bs.inputs["Base Color"])
tn = sm.node_tree.nodes.new("ShaderNodeTexImage")
tn.image = bpy.data.images.load(f"{TEXDIR}/hero_socks_normal.png")
tn.image.colorspace_settings.name = "Non-Color"
nm = sm.node_tree.nodes.new("ShaderNodeNormalMap")
sm.node_tree.links.new(tn.outputs["Color"], nm.inputs["Color"])
sm.node_tree.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
sock_obj.data.materials.append(sm)
# ocultar la piel bajo las calcetas
g = body.vertex_groups.new(name="Delete.socks")
g.add(list(hide_body), 1.0, "REPLACE")
mm = body.modifiers.new("Delete.socks", "MASK")
mm.vertex_group = "Delete.socks"
mm.invert_vertex_group = True

# ------------------------------------------------------------------ 5. materiales finales del kit y piel bronceada
kimg = bpy.data.images.load(f"{TEXDIR}/hero_kit_diffuse.png")
for n in nodes:
    if n.type == "TEX_IMAGE" and "diffuse" in (n.image.name if n.image else ""):
        n.image = kimg
mat.name = "Hero_Kit"
bsdf = nodes.get("Principled BSDF")
if bsdf:
    bsdf.inputs["Roughness"].default_value = 0.78

skin_mat = body.data.materials[0]
skin_img = next(n.image for n in skin_mat.node_tree.nodes if n.type == "TEX_IMAGE")
sk = Image.fromarray((img_np(skin_img)[..., :3] * 255).astype(np.uint8))
arr = np.array(sk, dtype=np.float32) / 255
arr = arr * np.array(CFG["skin_tint"])  # tono de piel
Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8)).save(f"{TEXDIR}/hero_skin_diffuse.png")
tan_img = bpy.data.images.load(f"{TEXDIR}/hero_skin_diffuse.png")
for n in skin_mat.node_tree.nodes:
    if n.type == "TEX_IMAGE":
        n.image = tan_img
skin_mat.name = "Hero_Skin"

# pelo castaño oscuro
hair = bpy.data.objects["Hero_Body." + CFG["hair"]]
hm = hair.data.materials[0]
for n in hm.node_tree.nodes:
    if n.type == "TEX_IMAGE" and n.image:
        hp = img_np(n.image)
        rgb_h = np.clip(hp[..., :3] * np.array(CFG["hair_tint"]), 0, 1)
        out = np.concatenate([rgb_h, hp[..., 3:4]], axis=2)
        Image.fromarray((out * 255).astype(np.uint8), "RGBA").save(f"{TEXDIR}/hero_hair_diffuse.png")
        n.image = bpy.data.images.load(f"{TEXDIR}/hero_hair_diffuse.png")
hm.name = "Hero_Hair"

bpy.ops.wm.save_as_mainfile(filepath=OUT)
print("DRESS_OK", [(o.name, len(o.data.polygons)) for o in bpy.data.objects if o.type == "MESH"])

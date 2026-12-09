"""EL 25 — Texturas de la cancha "Calle" (pasaje chileno). Diseños originales, sin marcas reales.

Uso: python3 gen_calle_textures.py <carpeta_salida>   (normalmente assets/environments/calle)
 - street_marks.png : máscaras del piso de la cancha (24 x 16 m centrada; UV2 del piso):
       R = vereda de cemento · G = pintura blanca vial (PARE, líneas, cebra) · B = tiza de los cabros
       A = manchas (aceite, parches de bacheo)
 - calle_atlas.png  : ventanas con protecciones, puertas, portón de la cochera, letreros (almacén, PARE,
                      "NIÑOS JUGANDO", nombre del pasaje, se vende).
 - reja.png         : reja de fierro (barrotes con puntas), con transparencia. 1 m de ancho x 1,6 m de alto.
 - roof_tiles.png   : tejas de arcilla (se repite).
 - grass_yard.png   : pasto de antejardín (se repite).
 - cordillera.png   : la cordillera de los Andes con nieve, para el fondo (con transparencia arriba).
"""
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = Path(sys.argv[1])
OUT.mkdir(parents=True, exist_ok=True)
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
COND = "/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf"
random.seed(25)


def font(size, path=BOLD):
    return ImageFont.truetype(path, int(size))


def noise(w, h, scale, seed, octaves=4):
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32)
    amp = 1.0
    for o in range(octaves):
        s = max(2, int(scale * (2 ** o)))
        small = rng.random((s, max(2, int(s * w / h)))).astype(np.float32)
        big = np.array(Image.fromarray((small * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), np.float32) / 255
        out += big * amp
        amp *= 0.5
    out -= out.min()
    return out / out.max()


# ================================================================ 1. piso: street_marks.png
# Medidas en Godot: el piso con UV2 cubre x = -12..12, z = -8..8. Imagen: u = (x+12)/24, v = (z+8)/16
# (en Blender, y = -z; el constructor arma la UV2 con estas mismas fórmulas).
MW, MD = 24.0, 16.0
PPM = 128
W, H = int(MW * PPM), int(MD * PPM)


def px(x, z):
    return ((x + MW / 2) * PPM, (z + MD / 2) * PPM)


LANE_X = -3.0          # centro de la calle que cruza (por donde pasan los autos)
CROSS_W = 7.0          # ancho de la calle que cruza
CX0, CX1 = LANE_X - CROSS_W / 2, LANE_X + CROSS_W / 2
ROAD_Z = 4.0           # el pasaje: calzada entre z = -4 y 4; veredas hasta las rejas

side = Image.new("L", (W, H), 0)
sd = ImageDraw.Draw(side)
for z0, z1 in ((-8.0, -ROAD_Z), (ROAD_Z, 8.0)):
    a = px(-12, z0)
    b = px(CX0, z1)
    sd.rectangle([a[0], a[1], b[0], b[1]], fill=255)
    a = px(CX1, z0)
    b = px(12, z1)
    sd.rectangle([a[0], a[1], b[0], b[1]], fill=255)
# esquinas redondeadas de la vereda (radio 1,2 m)
r = 1.2 * PPM
for (cx, cz, sx, sz) in ((CX0, -ROAD_Z, -1, -1), (CX1, -ROAD_Z, 1, -1), (CX0, ROAD_Z, -1, 1), (CX1, ROAD_Z, 1, 1)):
    p = px(cx, cz)
    # quitar el cuadrado de la esquina y poner un cuarto de círculo
    qx0 = p[0] if sx > 0 else p[0] - r
    qz0 = p[1] if sz > 0 else p[1] - r
    sd.rectangle([qx0, qz0, qx0 + r, qz0 + r], fill=0)
    ccx = p[0] + sx * r
    ccz = p[1] + sz * r
    sd.ellipse([ccx - r, ccz - r, ccx + r, ccz + r], fill=255)
    # el círculo puede pasarse hacia la calzada: recortar
side_np = np.array(side, np.float32) / 255
# recorte: dentro de la calzada del pasaje (|z| < 4) y de la calle que cruza nunca hay vereda
zz = (np.arange(H) / PPM - MD / 2)[:, None]
xx = (np.arange(W) / PPM - MW / 2)[None, :]
side_np[(np.abs(zz) < ROAD_Z) & np.ones_like(xx, bool)] = 0
side_np[((xx > CX0) & (xx < CX1)) & np.ones_like(zz, bool)] = 0
# la vereda chilena: palmetas de cemento (juntas cada 0,5 m) y una solera más clara en el borde
joints = (((np.abs((xx * 2) % 1.0 - 0.5) > 0.47) | (np.abs((zz * 2) % 1.0 - 0.5) > 0.47))).astype(np.float32)
R = side_np * (1.0 - joints * 0.35)

paint = Image.new("L", (W, H), 0)
pd = ImageDraw.Draw(paint)
lw = int(0.15 * PPM)
# líneas de detención y "PARE" en el pasaje, a ambos lados de la calle que cruza
for sx, x_line in ((-1, CX0 - 0.6), (1, CX1 + 0.6)):
    a = px(x_line, -ROAD_Z + 0.15)
    b = px(x_line, ROAD_Z - 0.15)
    pd.line([a, b], fill=255, width=int(0.3 * PPM))
# letras PARE (largas, como las pinta vialidad), en la pista que llega a la esquina
f = font(1.25 * PPM, COND)
for sx, x_text, zc, rot in ((-1, CX0 - 2.2, 2.0, 90), (1, CX1 + 2.2, -2.0, -90)):
    t = Image.new("L", (int(3.2 * PPM), int(1.6 * PPM)), 0)
    ImageDraw.Draw(t).text((t.width / 2, t.height / 2), "PARE", font=f, fill=255, anchor="mm")
    t = t.resize((t.width, int(t.height * 1.6)))  # estiradas a lo largo
    t = t.rotate(rot, expand=True)
    c = px(x_text, zc)
    paint.paste(255, (int(c[0] - t.width / 2), int(c[1] - t.height / 2)), t)
# paso de cebra en la calle que cruza (en el borde del fondo y de adelante)
for zc in (-ROAD_Z - 0.0, ROAD_Z + 0.0):
    pass
for z0, z1 in ((-7.2, -4.6), (4.6, 7.0)):
    for k in range(9):
        x = CX0 + 0.45 + k * 0.72
        a = px(x, z0)
        b = px(x + 0.42, z1)
        pd.rectangle([a[0], a[1], b[0], b[1]], fill=255)
# línea de borde amarilla (no estacionar) en la solera junto a la cochera -> como pintura blanca gastada
paint_np = np.array(paint, np.float32) / 255
wear = noise(W, H, 10, 3)
grain = np.random.default_rng(4).random((H, W)).astype(np.float32)
G = paint_np * np.clip((wear * 1.4 - 0.15) * (0.55 + 0.45 * grain), 0, 1)

# ---- tiza de los cabros: el área frente al portón, una raya de "media cancha" y el marcador "25"
chalk = Image.new("L", (W, H), 0)
cd = ImageDraw.Draw(chalk)
clw = int(0.07 * PPM)
gx = px(9.6, 0)[0]
cy = px(0, 0)[1]
ra = 4.0 * PPM
off = 0.75 * PPM
cd.arc([gx - ra, cy - ra - off, gx + ra, cy + ra - off], 90, 180, fill=255, width=clw)
cd.arc([gx - ra, cy - ra + off, gx + ra, cy + ra + off], 180, 270, fill=255, width=clw)
cd.line([gx - ra, cy - off, gx - ra, cy + off], fill=255, width=clw)
cd.ellipse([gx - 6 * PPM - 14, cy - 14, gx - 6 * PPM + 14, cy + 14], fill=255)  # punto penal
# los palos dibujados al lado del portón (marcan dónde está el "arco")
for zs in (-1.5, 1.5):
    a = px(9.6, zs)
    cd.line([(a[0] - 0.5 * PPM, a[1]), (a[0], a[1])], fill=255, width=clw)
# marcador con palitos en la vereda del fondo: "25" y rayitas
cf = font(0.9 * PPM)
c = px(4.5, -6.4)
cd.text(c, "25", font=cf, fill=230, anchor="mm")
for k in range(4):
    a = px(5.6 + k * 0.22, -6.8)
    cd.line([a, (a[0] + 0.05 * PPM, a[1] + 0.7 * PPM)], fill=230, width=clw)
a = px(5.5, -6.2)
cd.line([a, (a[0] + 1.0 * PPM, a[1] - 0.6 * PPM)], fill=230, width=clw)
# rayuela (luche) en la vereda de adelante, como en cualquier pasaje
lx, lz = 6.0, 5.4
for k in range(6):
    a = px(lx + k * 0.55, lz - 0.3)
    b = px(lx + k * 0.55 + 0.55, lz + 0.3)
    cd.rectangle([a[0], a[1], b[0], b[1]], outline=220, width=clw)
cd.text(px(lx + 3.6, lz), "CIELO", font=font(0.22 * PPM), fill=220, anchor="lm")
chalk = chalk.filter(ImageFilter.GaussianBlur(2))
B = np.array(chalk, np.float32) / 255 * np.clip(noise(W, H, 24, 9) * 1.5 - 0.1, 0.25, 1)

# ---- manchas: aceite de autos estacionados, parches de bacheo, tapa de alcantarilla
stain = Image.new("L", (W, H), 0)
std = ImageDraw.Draw(stain)
for _ in range(16):
    x = random.uniform(-11, 11)
    z = random.choice((-1, 1)) * random.uniform(1.0, 3.6)
    s = random.uniform(0.3, 0.9)
    c = px(x, z)
    std.ellipse([c[0] - s * PPM, c[1] - s * 0.7 * PPM, c[0] + s * PPM, c[1] + s * 0.7 * PPM], fill=random.randint(90, 160))
stain = stain.filter(ImageFilter.GaussianBlur(18))
patches = Image.new("L", (W, H), 0)
ptd = ImageDraw.Draw(patches)
for (x0, z0, x1, z1) in ((1.8, -1.2, 4.6, 0.6), (-9.6, 1.0, -7.4, 3.3), (-5.6, -3.8, -1.2, -2.2), (6.2, 2.0, 7.4, 3.2)):
    a = px(x0, z0)
    b = px(x1, z1)
    ptd.rectangle([a[0], a[1], b[0], b[1]], fill=120)
# tapa de alcantarilla (círculo) en el centro del pasaje
c = px(-8.6, -0.8)
ptd.ellipse([c[0] - 0.35 * PPM, c[1] - 0.35 * PPM, c[0] + 0.35 * PPM, c[1] + 0.35 * PPM], fill=200)
for k in range(5):
    y = c[1] - 0.25 * PPM + k * 0.125 * PPM
    ptd.line([(c[0] - 0.25 * PPM, y), (c[0] + 0.25 * PPM, y)], fill=120, width=5)
A = np.maximum(np.array(stain, np.float32) / 255, np.array(patches, np.float32) / 255) * (1 - side_np)
# grietas finas en el asfalto
crack = Image.new("L", (W, H), 0)
ckd = ImageDraw.Draw(crack)
for _ in range(40):
    x, z = random.uniform(-12, 12), random.uniform(-4, 4)
    pts = [px(x, z)]
    ang = random.uniform(0, math.tau)
    for _ in range(random.randint(4, 10)):
        ang += random.uniform(-0.7, 0.7)
        x += math.cos(ang) * 0.35
        z += math.sin(ang) * 0.35
        pts.append(px(x, z))
    ckd.line(pts, fill=170, width=3)
A = np.maximum(A, np.array(crack, np.float32) / 255 * (1 - side_np))

rgba = np.stack([R, G, B, A], -1)
Image.fromarray((np.clip(rgba, 0, 1) * 255).astype(np.uint8), "RGBA").save(OUT / "street_marks.png")
print("street_marks.png", W, H)

# ================================================================ 2. atlas de detalles (2048 x 2048)
AT = 2048
atlas = Image.new("RGBA", (AT, AT), (0, 0, 0, 0))


def region(x, y, w, h):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return im, (x, y)


def put(im, at):
    atlas.paste(im, at)


def grime(im, amount=0.25, seed=1):
    a = np.array(im, np.float32)
    n = noise(im.width, im.height, 6, seed)
    a[..., :3] *= (1 - amount * (n[..., None] ** 2))
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


# A (0,0,512,512): ventana con protección de fierro y cortina
def window(curtain, frame, bars=True):
    im = Image.new("RGBA", (512, 512), frame)
    d = ImageDraw.Draw(im)
    d.rectangle([28, 28, 484, 484], fill=(40, 52, 60, 255))
    # vidrio con reflejo de cielo y cortina
    for y in range(28, 484):
        t = (y - 28) / 456
        d.line([(28, y), (484, y)], fill=(int(70 + 60 * (1 - t)), int(90 + 60 * (1 - t)), int(105 + 55 * (1 - t)), 255))
    d.rectangle([40, 40, 230, 472], fill=curtain)
    d.rectangle([282, 40, 472, 472], fill=curtain)
    for x in range(48, 230, 18):
        d.line([(x, 40), (x + 4, 472)], fill=tuple(int(c * 0.82) for c in curtain[:3]) + (255,), width=5)
    for x in range(290, 472, 18):
        d.line([(x, 40), (x - 4, 472)], fill=tuple(int(c * 0.82) for c in curtain[:3]) + (255,), width=5)
    d.rectangle([248, 28, 264, 484], fill=frame)   # parteluz
    if bars:
        ink = (22, 22, 22, 255)
        for x in range(60, 470, 46):
            d.line([(x, 10), (x, 502)], fill=ink, width=10)
        for y in (14, 256, 498):
            d.line([(10, y), (502, y)], fill=ink, width=12)
        # adornos de la protección (espirales en "C")
        for x in range(83, 470, 92):
            d.arc([x - 20, 200, x + 20, 240], 180, 0, fill=ink, width=7)
            d.arc([x - 20, 272, x + 20, 312], 0, 180, fill=ink, width=7)
    # alféizar
    d.rectangle([0, 488, 512, 512], fill=(150, 145, 135, 255))
    return grime(im, 0.2, random.randint(0, 99))


put(window((214, 196, 150, 255), (235, 235, 228, 255)), (0, 0))
put(window((170, 60, 55, 255), (110, 85, 60, 255)), (512, 0))


# C (1024,0,256,512) puerta de madera · D (1280,0,256,512) puerta de fierro con vidrio
def door(wood=True):
    im = Image.new("RGBA", (256, 512), (90, 60, 38, 255) if wood else (40, 60, 52, 255))
    d = ImageDraw.Draw(im)
    if wood:
        for x in range(0, 256, 22):
            d.line([(x, 0), (x, 512)], fill=(70, 46, 28, 255), width=3)
        d.rectangle([40, 50, 216, 220], outline=(60, 40, 24, 255), width=8)
        d.rectangle([40, 270, 216, 460], outline=(60, 40, 24, 255), width=8)
    else:
        d.rectangle([30, 40, 226, 300], fill=(120, 150, 160, 255))
        for x in range(46, 226, 30):
            d.line([(x, 40), (x, 300)], fill=(30, 45, 40, 255), width=8)
        d.rectangle([30, 330, 226, 480], outline=(28, 42, 36, 255), width=8)
    d.ellipse([200, 266, 216, 282], fill=(200, 180, 90, 255))
    return grime(im, 0.25, random.randint(0, 99))


put(door(True), (1024, 0))
put(door(False), (1280, 0))

# E (0,512,1024,683): EL PORTÓN de la cochera (plancha acanalada pintada) — 3 x 2 m
pw, ph = 1024, 683
im = Image.new("RGBA", (pw, ph), (36, 92, 70, 255))
d = ImageDraw.Draw(im)
for y in range(0, ph, 24):  # acanalado horizontal
    d.line([(0, y), (pw, y)], fill=(28, 74, 56, 255), width=6)
    d.line([(0, y + 8), (pw, y + 8)], fill=(56, 120, 94, 255), width=3)
d.rectangle([0, 0, pw - 1, ph - 1], outline=(24, 40, 34, 255), width=18)  # marco
d.line([(pw / 2, 0), (pw / 2, ph)], fill=(22, 38, 32, 255), width=10)  # dos hojas
for x in (pw / 2 - 40, pw / 2 + 28):
    d.rectangle([x, ph * 0.48, x + 12, ph * 0.58], fill=(170, 170, 160, 255))  # manillas
# letrero pintado a mano: NO ESTACIONAR / SALIDA DE VEHÍCULOS
t = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
td = ImageDraw.Draw(t)
td.rectangle([170, 120, 854, 330], fill=(238, 232, 214, 255))
td.text((512, 185), "NO ESTACIONAR", font=font(76), fill=(190, 30, 28, 255), anchor="mm")
td.text((512, 275), "SALIDA DE VEHÍCULOS", font=font(54), fill=(30, 30, 30, 255), anchor="mm")
t = t.rotate(-1.2, resample=Image.BICUBIC)
im.alpha_composite(t)
# marcas de pelotazos (redondas, de barro) — el arco de todos los días
mud = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
md = ImageDraw.Draw(mud)
for _ in range(38):
    x, y = random.uniform(60, pw - 60), random.uniform(ph * 0.25, ph - 50)
    rr = random.uniform(14, 26)
    md.ellipse([x - rr, y - rr, x + rr, y + rr], fill=(70, 55, 40, random.randint(60, 140)))
mud = mud.filter(ImageFilter.GaussianBlur(3))
im.alpha_composite(mud)
put(grime(im, 0.35, 11), (0, 512))

# F (0,1536,1024,256): letrero del almacén (rojo con letras amarillas, como los de barrio)
def red_board(w, h, seed):
    im = Image.new("RGBA", (w, h), (176, 22, 20, 255))
    a = np.array(im, np.float32)
    n = noise(w, h, 8, seed)
    streak = np.tile(noise(w, 8, 3, seed + 1)[:1, :], (h, 1)) if False else 0
    a[..., :3] *= (0.82 + 0.3 * n[..., None])
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def outlined(d, xy, text, f, fill, outline=(60, 10, 8, 255), w=4, anchor="mm"):
    for dx in range(-w, w + 1, 2):
        for dy in range(-w, w + 1, 2):
            d.text((xy[0] + dx, xy[1] + dy), text, font=f, fill=outline, anchor=anchor)
    d.text(xy, text, font=f, fill=fill, anchor=anchor)


im = red_board(1024, 256, 12)
d = ImageDraw.Draw(im)
d.rectangle([0, 0, 1023, 255], outline=(250, 214, 40, 255), width=10)
def fit(text, size, maxw, path=BOLD):
    while size > 10 and font(size, path).getlength(text) > maxw:
        size -= 2
    return font(size, path)


outlined(d, (512, 92), "ALMACÉN LA ESQUINA", fit("ALMACÉN LA ESQUINA", 92, 940), (255, 214, 30, 255))
sub = "PAN AMASADO  ·  BEBIDAS  ·  WEAS PAL PAN"
d.text((512, 200), sub, font=fit(sub, 40, 920), fill=(255, 255, 255, 255), anchor="mm")
put(grime(im, 0.25, 12), (0, 1536))

# P (1536,1024,512,768): caballete de la vereda (pizarra con la lista, como el de la foto de Kurt)
im = red_board(512, 768, 33)
d = ImageDraw.Draw(im)
d.rectangle([0, 0, 511, 767], outline=(40, 22, 16, 255), width=14)
outlined(d, (256, 70), "ALMACÉN", font(82), (255, 214, 30, 255), w=5)
outlined(d, (256, 140), "LA ESQUINA", font(40), (255, 255, 255, 255), w=3)
items = ["PAN CALIENTITO", "MARRAQUETA", "HALLULLA", "WEAS PAL PAN", "ABARROTES", "CECINAS", "LÁCTEOS", "HUEVOS", "CONFITES", "BEBIDAS HELADAS"]
y = 200
for it in items:
    hot = it in ("PAN CALIENTITO", "WEAS PAL PAN")
    d.text((40, y), "✓", font=font(36), fill=(255, 214, 30, 255), anchor="lm")
    d.text((80, y), it, font=font(36 if not hot else 38), fill=(255, 214, 30, 255) if hot else (255, 255, 255, 255), anchor="lm")
    y += 50
d.text((256, 730), "· HAY PAN ·", font=font(30), fill=(255, 214, 30, 255), anchor="mm")
put(grime(im, 0.2, 34), (1536, 1024))

# G (1024,768,512,256): "SE VENDE" (sin teléfono)
im = Image.new("RGBA", (512, 256), (250, 250, 245, 255))
d = ImageDraw.Draw(im)
d.rectangle([0, 0, 511, 255], outline=(200, 30, 30, 255), width=12)
d.text((256, 100), "SE VENDE", font=font(84), fill=(200, 30, 30, 255), anchor="mm")
d.text((256, 190), "TRATAR AQUÍ", font=font(40), fill=(30, 30, 30, 255), anchor="mm")
put(im, (1024, 768))


# H (1536,768,512,128) y (1536,896,512,128): letreros azules de nombre de calle
def street_sign(text):
    im = Image.new("RGBA", (512, 128), (20, 60, 140, 255))
    d = ImageDraw.Draw(im)
    d.rectangle([6, 6, 505, 121], outline=(240, 240, 240, 255), width=6)
    d.text((256, 64), text, font=font(56, COND), fill=(245, 245, 245, 255), anchor="mm")
    return im


put(street_sign("PJE. LOS AROMOS"), (1536, 768))
put(street_sign("CALLE LAS ACACIAS"), (1536, 896))

# I (1536,512,256,256): señal PARE (octágono) · K (1792,512,256,256): "NIÑOS JUGANDO" (rombo amarillo)
im = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
oct_pts = [(128 + 124 * math.cos(math.radians(22.5 + 45 * k)), 128 + 124 * math.sin(math.radians(22.5 + 45 * k))) for k in range(8)]
d.polygon(oct_pts, fill=(245, 245, 245, 255))
oct_in = [(128 + 112 * math.cos(math.radians(22.5 + 45 * k)), 128 + 112 * math.sin(math.radians(22.5 + 45 * k))) for k in range(8)]
d.polygon(oct_in, fill=(200, 24, 30, 255))
d.text((128, 130), "PARE", font=font(64), fill=(250, 250, 250, 255), anchor="mm")
put(im, (1536, 512))
im = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
d.polygon([(128, 4), (252, 128), (128, 252), (4, 128)], fill=(20, 20, 20, 255))
d.polygon([(128, 14), (242, 128), (128, 242), (14, 128)], fill=(250, 200, 20, 255))
# dos niños con pelota (siluetas simples)
ink = (20, 20, 20, 255)
for cx, h in ((104, 1.0), (150, 0.8)):
    d.ellipse([cx - 10 * h, 78, cx + 10 * h, 98], fill=ink)
    d.line([(cx, 98), (cx, 98 + 50 * h)], fill=ink, width=int(10 * h))
    d.line([(cx, 110), (cx - 18 * h, 130)], fill=ink, width=int(7 * h))
    d.line([(cx, 110), (cx + 18 * h, 124)], fill=ink, width=int(7 * h))
    d.line([(cx, 98 + 50 * h), (cx - 14 * h, 98 + 78 * h)], fill=ink, width=int(8 * h))
    d.line([(cx, 98 + 50 * h), (cx + 16 * h, 98 + 74 * h)], fill=ink, width=int(8 * h))
d.ellipse([170, 170, 188, 188], fill=ink)
d.text((128, 205), "NIÑOS", font=font(22), fill=ink, anchor="mm")
put(im, (1792, 512))

# L (1536,0,512,512): ventana del segundo piso (aluminio, sin protección, con cortina blanca)
put(window((236, 234, 226, 255), (200, 200, 196, 255), bars=False), (1536, 0))

# M (0,1195,1024,256): fachada del almacén (mostrador con reja y vitrina)
im = Image.new("RGBA", (1024, 256), (60, 60, 60, 255))
d = ImageDraw.Draw(im)
d.rectangle([20, 20, 1004, 236], fill=(70, 90, 100, 255))
for x in range(40, 1004, 60):
    d.rectangle([x, 40, x + 46, 230], fill=random.choice([(200, 60, 50, 255), (230, 200, 60, 255), (60, 140, 80, 255), (230, 230, 230, 255)]))
for x in range(20, 1004, 28):
    d.line([(x, 20), (x, 236)], fill=(30, 30, 30, 255), width=6)
put(grime(im, 0.3, 21), (0, 1195))

# N (1024,1024,512,512): medidor/caja de luz y número de casa (placas chicas)
im = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
for k, n in enumerate(("1825", "1831", "1837", "1843")):
    x, y = (k % 2) * 256, (k // 2) * 128
    d.rectangle([x + 8, y + 8, x + 248, y + 120], fill=(240, 236, 220, 255), outline=(40, 40, 40, 255), width=6)
    d.text((x + 128, y + 64), n, font=font(64), fill=(30, 30, 30, 255), anchor="mm")
put(im, (1024, 1024))

atlas.save(OUT / "calle_atlas.png")
print("calle_atlas.png")

# ================================================================ 3. reja (1 m x 1,6 m), con transparencia
RW, RH = 256, 410
im = Image.new("RGBA", (RW, RH), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
ink = (24, 26, 26, 255)
for k in range(8):
    x = 16 + k * 32
    d.line([(x, 30), (x, RH)], fill=ink, width=7)
    d.polygon([(x - 8, 34), (x, 6), (x + 8, 34)], fill=ink)   # punta de lanza
for y in (60, RH - 20):
    d.line([(0, y), (RW, y)], fill=ink, width=10)
for k in range(8):  # adorno en "C" entre barrotes
    x = 32 + k * 32
    d.arc([x - 12, 72, x + 12, 96], 0, 180, fill=ink, width=5)
im.save(OUT / "reja.png")

# ================================================================ 4. tejas (se repite) y pasto de antejardín
TW = 512
n = noise(TW, TW, 4, 31)
im = Image.new("RGB", (TW, TW))
a = np.zeros((TW, TW, 3), np.float32)
for row in range(8):
    y0 = row * 64
    shift = 32 if row % 2 else 0
    for col in range(9):
        x0 = col * 64 - shift
        base = np.array([150, 62, 40]) * random.uniform(0.75, 1.1)
        for yy in range(64):
            shade = 0.65 + 0.5 * (yy / 64)
            for_x = slice(max(0, x0), max(0, min(TW, x0 + 64)))
            xs = np.arange(for_x.start, for_x.stop)
            curve = 0.75 + 0.25 * np.sin((xs - x0) / 64 * math.pi)
            a[y0 + yy, for_x] = base * shade * curve[:, None]
a *= (0.8 + 0.4 * n[..., None])
Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(OUT / "roof_tiles.png")

g = noise(TW, TW, 16, 41)
g2 = np.random.default_rng(5).random((TW, TW)).astype(np.float32)
grass = np.stack([60 + 50 * g + 25 * g2, 95 + 70 * g + 30 * g2, 40 + 25 * g + 10 * g2], -1)
dry = noise(TW, TW, 5, 42)[..., None]
grass = grass * (1 - dry * 0.35) + np.array([150, 130, 80]) * dry * 0.35
Image.fromarray(np.clip(grass, 0, 255).astype(np.uint8)).save(OUT / "grass_yard.png")

# ================================================================ 5. cordillera (4096 x 1024, transparente arriba)
CWD, CHT = 4096, 1024
rng = np.random.default_rng(77)


def noise1d(n, points, seed):
    r = np.random.default_rng(seed)
    xs = np.linspace(0, n, points)
    return np.interp(np.arange(n), xs, r.random(points)).astype(np.float32)


def ridge(seed, base, amp, rough, peaks):
    r = np.random.default_rng(seed)
    x = np.arange(CWD)
    top = np.zeros(CWD, np.float32)
    for k in range(peaks):
        c = r.uniform(0, CWD)
        w = r.uniform(200, 520)
        hh = r.uniform(0.45, 1.0) * amp
        top = np.maximum(top, hh * np.clip(1 - np.abs(x - c) / w, 0, 1) ** 1.4)  # cerros con punta
    h = base + top
    h += (noise1d(CWD, 90, seed + 1) - 0.5) * rough
    h += (noise1d(CWD, 400, seed + 2) - 0.5) * rough * 0.4
    return h


img = np.zeros((CHT, CWD, 4), np.float32)
ys = np.arange(CHT)[:, None]
# 1) cordillera alta (lejos, azulada, mucha nieve)
h1 = ridge(1, 300, 560, 70, 26)
mask1 = ys > (CHT - h1)[None, :]
snow_line = CHT - h1 * 0.55 + (noise(CWD, CHT, 30, 5) - 0.5) * 120
snow = (ys < snow_line) & mask1
rock = np.array([110, 122, 150], np.float32)
snowc = np.array([236, 240, 248], np.float32)
shade = noise(CWD, CHT, 50, 6)[..., None]
col1 = np.where(snow[..., None], snowc * (0.82 + 0.18 * shade), rock * (0.8 + 0.4 * shade))
img[mask1, :3] = col1[mask1]
img[mask1, 3] = 255
# 2) precordillera (más cerca, café verdoso, sin nieve)
h2 = ridge(2, 120, 170, 40, 22)
mask2 = ys > (CHT - h2)[None, :]
pre = np.array([118, 116, 112], np.float32) * (0.75 + 0.45 * noise(CWD, CHT, 40, 8)[..., None])
img[mask2, :3] = pre[mask2]
img[mask2, 3] = 255
# bruma hacia abajo (el smog de la ciudad)
haze = np.clip((ys - (CHT * 0.55)) / (CHT * 0.45), 0, 1)[..., None]
img[..., :3] = img[..., :3] * (1 - haze * 0.55) + np.array([200, 190, 175]) * haze * 0.55
Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGBA").save(OUT / "cordillera.png")
print("CALLE_TEXTURAS_OK", OUT)

# ================================================================ 6. letreros de los autos (512 x 256)
# arriba: letrero de techo del colectivo · abajo: letrero del furgón escolar
im = Image.new("RGBA", (512, 256), (250, 250, 245, 255))
d = ImageDraw.Draw(im)
d.rectangle([0, 0, 511, 127], fill=(250, 246, 225, 255), outline=(20, 20, 20, 255), width=6)
d.text((180, 64), "COLECTIVO", font=font(52, COND), fill=(20, 20, 20, 255), anchor="mm")
d.rectangle([370, 18, 492, 110], fill=(200, 30, 30, 255))
d.text((431, 64), "25", font=font(64), fill=(255, 255, 255, 255), anchor="mm")
d.rectangle([0, 128, 511, 255], fill=(250, 200, 20, 255), outline=(20, 20, 20, 255), width=6)
d.text((256, 192), "ESCOLARES", font=font(70, COND), fill=(20, 20, 20, 255), anchor="mm")
im.save(OUT / "autos_signs.png")
print("autos_signs.png")

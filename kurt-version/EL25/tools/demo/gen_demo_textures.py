"""EL 25 — Texturas de la escena de demostración.

Uso: python3 gen_demo_textures.py <carpeta_polyhaven> <carpeta_salida_assets>

 - Copia los PBR de Poly Haven (CC0) a assets/environments/pbr/ (color, normal OpenGL, ARM=AO/Rugosidad/Metal).
 - Genera (original): líneas de la cancha, máscara de desgaste de la pintura, grafitis 2K,
   pelota (color + relieve de costuras), fachada repetible y madera.
"""
import math
import random
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

PH = Path(sys.argv[1])
OUT = Path(sys.argv[2])
PBR = OUT / "environments" / "pbr"
DEMO = OUT / "environments" / "demo"
BALL = OUT / "props" / "ball"
for d in (PBR, DEMO, BALL):
    d.mkdir(parents=True, exist_ok=True)
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

# ---------------------------------------------------------------- 1. PBR de Poly Haven
NAMES = {
    "concrete_floor_worn_001": "court_concrete",
    "concrete_floor_02": "concrete_grey",
    "concrete_wall_003": "plaster",
    "brick_wall_001": "brick",
    "asphalt_02": "asphalt",
    "rusty_metal_03": "rust",
}
for src, dst in NAMES.items():
    (PBR / dst).mkdir(exist_ok=True)
    for f in (PH / src).glob("*.jpg"):
        kind = "albedo" if ("_diff" in f.name) else ("normal" if "nor_gl" in f.name else "orm")
        shutil.copy(f, PBR / dst / f"{dst}_{kind}.jpg")
print("pbr ok")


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


# ---------------------------------------------------------------- 2. cancha: líneas + desgaste (UV2: 14 x 9 m)
CW, CD = 14.0, 9.0
W, H = 2048, int(2048 * CD / CW)
ppm = W / CW
lines = Image.new("L", (W, H), 0)
d = ImageDraw.Draw(lines)
lw = int(0.08 * ppm)
m = int(0.35 * ppm)
d.rectangle([m, m, W - m, H - m], outline=255, width=lw)
cy = H / 2
# media luna central (el centro de la cancha completa queda en el borde -X)
r = 2.6 * ppm
d.arc([m - r, cy - r, m + r, cy + r], 270, 90, fill=255, width=lw)
d.line([m, 0, m, H], fill=255, width=lw)
# área frente al arco (+X)
gx = W - m
ra = 3.6 * ppm
d.arc([gx - ra, cy - ra - 0.75 * ppm, gx + ra, cy + ra - 0.75 * ppm], 90, 180, fill=255, width=lw)
d.arc([gx - ra, cy - ra + 0.75 * ppm, gx + ra, cy + ra + 0.75 * ppm], 180, 270, fill=255, width=lw)
d.line([gx - ra, cy - 0.75 * ppm, gx - ra, cy + 0.75 * ppm], fill=255, width=lw)
d.ellipse([gx - 6 * ppm - 9, cy - 9, gx - 6 * ppm + 9, cy + 9], fill=255)
# texto de plantilla en el piso (como la referencia), original
stencil = Image.new("L", (W, H), 0)
sd = ImageDraw.Draw(stencil)
f = ImageFont.truetype(BOLD, int(1.1 * ppm))
sd.text((W * 0.30, H * 0.30), "BARRIO", font=f, fill=200)
stencil = stencil.rotate(180)  # leído desde el arco
wear_l = noise(W, H, 6, 3)
lines_np = np.array(lines, np.float32) / 255 * np.clip((wear_l - 0.18) * 2.2, 0, 1)
sten_np = np.array(stencil, np.float32) / 255 * np.clip((wear_l - 0.35) * 2.0, 0, 1) * 0.55
Image.fromarray((np.clip(lines_np + sten_np, 0, 1) * 255).astype(np.uint8)).save(DEMO / "court_lines.png")
# desgaste de la pintura: más gastado al centro y frente al arco (zonas de juego) y en los bordes
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
u, v = xx / W, yy / H
traffic = np.exp(-(((u - 0.82) / 0.16) ** 2 + ((v - 0.5) / 0.28) ** 2)) * 0.55 + \
          np.exp(-(((u - 0.45) / 0.25) ** 2 + ((v - 0.5) / 0.3) ** 2)) * 0.35
edge = np.clip(1 - np.minimum.reduce([u, 1 - u, v, 1 - v]) / 0.04, 0, 1) * 0.5
n1 = noise(W, H, 5, 11)
n2 = noise(W, H, 40, 12, 3)
paint = np.clip((n1 * 0.7 + n2 * 0.5) - traffic - edge + 0.25, 0, 1)
paint = np.clip((paint - 0.35) * 3.5, 0, 1)
Image.fromarray((paint * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)).save(DEMO / "court_paint_mask.png")
print("court ok")


# ---------------------------------------------------------------- 3. grafitis 2K (diseño original de EL 25)
def bubble_text(txt, size, top, bot, outline, glow, seed, w, h, wear=True):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fnt = ImageFont.truetype(BOLD, size)
    rnd = random.Random(seed)
    meas = ImageDraw.Draw(Image.new("L", (1, 1)))
    letters, x = [], w * 0.05
    for ch in txt:
        bb = meas.textbbox((0, 0), ch, font=fnt)
        y = h / 2 - (bb[3] - bb[1]) / 2 - bb[1] + rnd.uniform(-size * 0.07, size * 0.07)
        letters.append((ch, x, y, rnd.uniform(-7, 7)))
        x += (bb[2] - bb[0]) * 0.84
    big = Image.new("L", (w, h), 0)
    fill = Image.new("L", (w, h), 0)
    for ch, lx, ly, rot in letters:
        lay = Image.new("L", (w, h), 0)
        ImageDraw.Draw(lay).text((lx, ly), ch, font=fnt, fill=255, stroke_width=int(size * 0.15), stroke_fill=255)
        big = ImageChops.lighter(big, lay.rotate(rot, center=(lx + size * 0.3, ly + size * 0.5)))
        lay2 = Image.new("L", (w, h), 0)
        ImageDraw.Draw(lay2).text((lx, ly), ch, font=fnt, fill=255, stroke_width=int(size * 0.05), stroke_fill=255)
        fill = ImageChops.lighter(fill, lay2.rotate(rot, center=(lx + size * 0.3, ly + size * 0.5)))
    grad = Image.new("RGBA", (w, h))
    gd = ImageDraw.Draw(grad)
    for yy2 in range(h):
        t = yy2 / h
        gd.line([0, yy2, w, yy2], fill=tuple(int(a + (b - a) * t) for a, b in zip(top, bot)) + (255,))
    shadow = big.transform(big.size, Image.AFFINE, (1, 0, -size * 0.08, 0, 1, -size * 0.08))
    if glow:
        g = big.filter(ImageFilter.GaussianBlur(size * 0.2)).point(lambda vv: int(vv * 0.6))
        back = Image.new("RGBA", (w, h), glow + (0,))
        back.putalpha(g)
        img = Image.alpha_composite(img, back)
    img.paste(Image.new("RGBA", (w, h), (18, 18, 22, 255)), (0, 0), shadow)
    img.paste(Image.new("RGBA", (w, h), outline + (255,)), (0, 0), big)
    img.paste(grad, (0, 0), fill)
    dd = ImageDraw.Draw(img)
    for ch, lx, ly, rot in letters:  # brillos
        dd.ellipse([lx + size * 0.1, ly + size * 0.28, lx + size * 0.19, ly + size * 0.37], fill=(255, 255, 255, 220))
    for _ in range(len(txt) * 3):  # chorreados
        xx2 = rnd.uniform(w * 0.08, x)
        y0 = h / 2 + size * 0.4
        dd.line([xx2, y0, xx2, y0 + rnd.uniform(15, size * 0.7)], fill=bot + (255,), width=rnd.randint(4, 8))
    # textura de spray y desgaste: el muro se ve a través (el logo del menú va sin desgaste, más nítido)
    a = np.array(img, np.float32)
    grain = noise(w, h, 60, seed + 9, 2)
    if wear:
        a[..., 3] *= np.clip(0.65 + grain * 0.6, 0, 1)
    a[..., :3] *= (0.85 + grain[..., None] * 0.25)
    out = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    bb = out.getchannel("A").point(lambda vv: 255 if vv > 8 else 0).getbbox()
    pad = int(size * 0.12)
    out = out.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(w, bb[2] + pad), min(h, bb[3] + pad)))
    return out


bubble_text("EL25", 420, (255, 214, 40), (238, 62, 28), (16, 16, 18), (60, 200, 255), 1, 2400, 900).save(
    DEMO / "graffiti_el25.png")
# logo del menú: el MISMO grafiti del muro (misma semilla = mismas letras), sin desgaste
(OUT / "ui").mkdir(parents=True, exist_ok=True)
bubble_text("EL25", 420, (255, 214, 40), (238, 62, 28), (16, 16, 18), (60, 200, 255), 1, 2400, 900, wear=False).save(
    OUT / "ui" / "logo_el25.png")
bubble_text("BARRIO", 300, (96, 232, 128), (24, 120, 210), (245, 245, 245), (250, 70, 170), 2, 2600, 640).save(
    DEMO / "graffiti_barrio.png")
print("graffiti ok")

# ---------------------------------------------------------------- 4. pelota EL 25 (equirectangular 2048 x 1024)
BW, BH = 2048, 1024
lon = (np.arange(BW) + 0.5) / BW * 2 * math.pi - math.pi
lat = math.pi / 2 - (np.arange(BH) + 0.5) / BH * math.pi
LON, LAT = np.meshgrid(lon, lat)
# Godot SphereMesh: u recorre la longitud, v de arriba (+Y) a abajo
X = np.cos(LAT) * np.cos(LON)
Y = np.sin(LAT)
Z = np.cos(LAT) * np.sin(LON)
P = np.stack([X, Y, Z], -1)
phi = (1 + 5 ** 0.5) / 2
ico = np.array([(0, 1, phi), (0, -1, phi), (0, 1, -phi), (0, -1, -phi), (1, phi, 0), (-1, phi, 0), (1, -phi, 0),
                (-1, -phi, 0), (phi, 0, 1), (-phi, 0, 1), (phi, 0, -1), (-phi, 0, -1)], np.float32)
ico /= np.linalg.norm(ico, axis=1, keepdims=True)
# 20 centros de hexágonos = caras del icosaedro
faces = []
for i in range(12):
    for j in range(i + 1, 12):
        for k in range(j + 1, 12):
            if all(np.dot(ico[a], ico[b]) > 0.4 for a, b in ((i, j), (j, k), (i, k))):
                c = ico[i] + ico[j] + ico[k]
                faces.append(c / np.linalg.norm(c))
centers = np.concatenate([ico, np.array(faces)], 0)
is_pent = np.array([True] * 12 + [False] * len(faces))
dots = P @ centers.T
order = np.argsort(-dots, axis=-1)
d1 = np.take_along_axis(dots, order[..., :1], -1)[..., 0]
d2 = np.take_along_axis(dots, order[..., 1:2], -1)[..., 0]
cell = order[..., 0]
seam = np.clip((d1 - d2) / 0.012, 0, 1)  # 0 en la costura
pent = is_pent[cell]
col = np.ones(P.shape, np.float32) * np.array([0.93, 0.92, 0.88])
# diseño original: pentágonos grafito con un anillo rojo del color de EL 25
ring = pent & (d1 < 0.952)
col[pent] = [0.08, 0.08, 0.09]
col[ring] = [0.78, 0.12, 0.10]  # borde rojo fino alrededor de cada pentágono
col *= (0.55 + 0.45 * seam[..., None])
scuff = noise(BW, BH, 30, 77, 3)
col *= (0.92 + 0.08 * scuff[..., None])
col = col * (1 - 0.18 * np.clip((scuff - 0.6) * 3, 0, 1)[..., None]) + np.array([0.35, 0.33, 0.3]) * 0.18 * \
      np.clip((scuff - 0.6) * 3, 0, 1)[..., None]
Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)).save(BALL / "ball_albedo.png")
h = seam * 0.8 + scuff * 0.05
gy, gx = np.gradient(h)
nrm = np.stack([-gx * 6, gy * 6, np.ones_like(h)], -1)
nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
Image.fromarray(((nrm * 0.5 + 0.5) * 255).astype(np.uint8)).save(BALL / "ball_normal.png")
print("ball ok")

# ---------------------------------------------------------------- 5. fachada repetible (3 x 3 m: un piso, una ventana)
FW = 1024
fac = np.ones((FW, FW, 3), np.float32) * np.array([0.42, 0.36, 0.33])
fac *= (0.8 + 0.3 * noise(FW, FW, 8, 21)[..., None])
im = Image.fromarray((fac * 255).astype(np.uint8))
dd = ImageDraw.Draw(im)
dd.rectangle([FW * 0.28, FW * 0.18, FW * 0.72, FW * 0.75], fill=(70, 64, 58))
lit = (232, 196, 120)
dd.rectangle([FW * 0.31, FW * 0.21, FW * 0.69, FW * 0.72], fill=(32, 38, 46))
dd.rectangle([FW * 0.31, FW * 0.21, FW * 0.49, FW * 0.72], fill=lit)
for xg in range(int(FW * 0.31), int(FW * 0.69), 22):
    dd.line([xg, FW * 0.21, xg, FW * 0.72], fill=(25, 25, 25), width=4)
dd.rectangle([FW * 0.24, FW * 0.75, FW * 0.76, FW * 0.79], fill=(150, 140, 128))
im.save(DEMO / "facade_tile.png")

# madera de banca
wood = np.ones((512, 512, 3), np.float32) * np.array([0.42, 0.28, 0.16])
grain = noise(512, 512, 3, 31)
streak = (np.sin(np.linspace(0, 60, 512)[None, :] + grain * 12) * 0.5 + 0.5)
wood *= (0.75 + 0.35 * streak[..., None])
Image.fromarray((np.clip(wood, 0, 1) * 255).astype(np.uint8)).save(DEMO / "wood.png")

# malla de reja y red (alfa), en alta
for name, step, width, colr in (("chainlink", 64, 5, (176, 178, 172)), ("net", 64, 4, (236, 236, 230))):
    im = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    dd = ImageDraw.Draw(im)
    if name == "chainlink":
        for k in range(-512, 1024, step):
            dd.line([k, 0, k + 512, 512], fill=colr + (255,), width=width)
            dd.line([k, 512, k + 512, 0], fill=colr + (255,), width=width)
    else:
        for k in range(0, 512, step):
            dd.line([k, 0, k, 512], fill=colr + (255,), width=width)
            dd.line([0, k, 512, k], fill=colr + (255,), width=width)
    im.save(DEMO / f"{name}.png")
print("DEMO_TEX_OK")

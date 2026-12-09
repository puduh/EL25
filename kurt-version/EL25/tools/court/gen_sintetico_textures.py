"""EL 25 — Texturas de la cancha de PASTO SINTÉTICO (Fase 5). Diseños originales.

Uso: python3 gen_sintetico_textures.py <carpeta_salida>   (normalmente assets/environments/sintetico)
 - turf_field.png: la cancha entera (20 x 13 m) vista desde arriba: franjas de corte, desgaste y líneas blancas.
   Va en la segunda UV del pasto (0..1 sobre los 20 x 13 m).
 - turf_detail.png / turf_normal.png: fibras del pasto que se repiten cada 1,5 m (primera UV).
 - board_ads.png: tablas de publicidad (inventada) que rodean la cancha.
 - facade_night.png: fachada de noche con ventanas prendidas (edificios del fondo).
Medidas iguales a la cancha del barrio: el arco está en +X (x = 9,6), el centro en el origen.
"""
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = Path(sys.argv[1])
OUT.mkdir(parents=True, exist_ok=True)
BOLD = "/usr/share/fonts/truetype/google-fonts/Poppins-Bold.ttf"
random.seed(25)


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


# ------------------------------------------------------------ cancha entera (UV2)
CW, CD = 20.0, 13.0
GX = 9.6
W = 2048
H = int(W * CD / CW)
ppm = W / CW


def px(x, z):
    """Metros de la cancha (x a lo largo, z a lo ancho) -> pixel."""
    return ((x + CW / 2) * ppm, (z + CD / 2) * ppm)


xs = (np.arange(W) + 0.5) / ppm - CW / 2
zs = (np.arange(H) + 0.5) / ppm - CD / 2
X, Z = np.meshgrid(xs, zs)
band = (np.floor((X + CW / 2) / 2.0) % 2).astype(np.float32)        # franjas de corte cada 2 m
light = np.array([0.20, 0.50, 0.19], np.float32)
dark = np.array([0.15, 0.40, 0.15], np.float32)
col = dark[None, None, :] * (1 - band[..., None]) + light[None, None, :] * band[..., None]
n = noise(W, H, 6, 3)
col *= (0.88 + n[..., None] * 0.22)
# desgaste: frente al arco y al medio el pasto se aplasta (más claro y amarillento, se ve el caucho)
wear = np.exp(-(((X - (GX - 1.2)) / 2.6) ** 2 + (Z / 2.0) ** 2)) * 0.9
wear += np.exp(-((X / 3.5) ** 2 + (Z / 2.5) ** 2)) * 0.45
wear *= (0.6 + noise(W, H, 14, 8) * 0.8)
worn = np.array([0.42, 0.45, 0.24], np.float32)
col = col * (1 - np.clip(wear, 0, 0.75)[..., None]) + worn[None, None, :] * np.clip(wear, 0, 0.75)[..., None]
img = Image.fromarray(np.clip(col * 255, 0, 255).astype(np.uint8), "RGB")

lines = Image.new("L", (W, H), 0)
d = ImageDraw.Draw(lines)
lw = max(2, int(0.08 * ppm))
inset = 0.06
a, b = px(-CW / 2 + inset, -CD / 2 + inset), px(CW / 2 - inset, CD / 2 - inset)
d.rectangle([a[0], a[1], b[0], b[1]], outline=255, width=lw)
d.line([px(0, -CD / 2), px(0, CD / 2)], fill=255, width=lw)
c = px(0, 0)
r = 2.0 * ppm
d.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], outline=255, width=lw)
s = 0.12 * ppm
d.ellipse([c[0] - s, c[1] - s, c[0] + s, c[1] + s], fill=255)
g = px(GX, 0)
r = 3.5 * ppm
d.arc([g[0] - r, g[1] - r, g[0] + r, g[1] + r], 90, 270, fill=255, width=lw)   # área frente al arco
p = px(GX - 3.0, 0)
d.ellipse([p[0] - s, p[1] - s, p[0] + s, p[1] + s], fill=255)                  # punto penal
lines = lines.filter(ImageFilter.GaussianBlur(1.0))
la = np.array(lines, np.float32) / 255 * (0.8 + noise(W, H, 30, 5) * 0.2)
arr = np.array(img, np.float32)
white = np.array([238, 240, 232], np.float32)
arr = arr * (1 - la[..., None]) + white * la[..., None]
Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(OUT / "turf_field.png")

# ------------------------------------------------------------ fibras (se repiten)
T = 512
h = np.zeros((T, T), np.float32)
rng = np.random.default_rng(11)
blade = Image.new("L", (T, T), 0)
bd = ImageDraw.Draw(blade)
for _ in range(9000):
    x0, y0 = rng.random() * T, rng.random() * T
    ang = rng.normal(-90, 25) * math.pi / 180
    ln = rng.uniform(4, 11)
    v = int(rng.uniform(110, 255))
    for ox in (-T, 0, T):
        for oy in (-T, 0, T):
            bd.line([(x0 + ox, y0 + oy), (x0 + ox + math.cos(ang) * ln, y0 + oy + math.sin(ang) * ln)], fill=v, width=2)
blade = blade.filter(ImageFilter.GaussianBlur(0.6))
hb = np.array(blade, np.float32) / 255
grain = (rng.random((T, T)) < 0.04).astype(np.float32) * 0.5             # granitos de caucho entre las fibras
detail = np.clip(0.35 + hb * 0.65 - grain * 0.4, 0, 1)
Image.fromarray((detail * 255).astype(np.uint8), "L").convert("RGB").save(OUT / "turf_detail.png")
gy, gx = np.gradient(hb * 6.0)
nx, ny = -gx, -gy
nz = np.ones_like(nx)
ln = np.sqrt(nx * nx + ny * ny + nz * nz)
nrm = np.stack([nx / ln, ny / ln, nz / ln], -1) * 0.5 + 0.5
Image.fromarray((nrm * 255).astype(np.uint8), "RGB").save(OUT / "turf_normal.png")

# ------------------------------------------------------------ tablas con publicidad (inventada)
BW, BH = 2048, 256
ads = Image.new("RGB", (BW, BH))
ad = ImageDraw.Draw(ads)
panels = [((20, 90, 40), "CANCHAS EL 25", (255, 214, 40)),
          ((235, 235, 230), "ARRIENDO POR HORA", (30, 30, 30)),
          ((25, 25, 30), "KIOSKO DON TITO", (240, 90, 40)),
          ((200, 40, 40), "VAMOS QUE SE PUEDE", (255, 255, 255))]
pw = BW // len(panels)
for i, (bg, txt, fg) in enumerate(panels):
    ad.rectangle([i * pw, 0, (i + 1) * pw, BH], fill=bg)
    size = 64
    font = ImageFont.truetype(BOLD, size)
    while ad.textlength(txt, font=font) > pw - 60 and size > 20:
        size -= 2
        font = ImageFont.truetype(BOLD, size)
    tw = ad.textlength(txt, font=font)
    ad.text((i * pw + (pw - tw) / 2, BH / 2 - size * 0.62), txt, font=font, fill=fg)
    ad.rectangle([i * pw, 0, i * pw + 6, BH], fill=(15, 15, 15))  # unión entre tablas
arr = np.array(ads, np.float32)
dirt = noise(BW, BH, 8, 21)[..., None]
arr *= (0.8 + dirt * 0.25)
arr[int(BH * 0.78):] *= 0.75                                            # sucio abajo (pelotazos, barro)
Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(OUT / "board_ads.png")

# ------------------------------------------------------------ fachada de noche (ventanas prendidas)
FW, FH = 512, 512
fac = np.zeros((FH, FW, 3), np.float32)
fac[:] = (0.05, 0.05, 0.06)
fac *= (0.7 + noise(FW, FH, 6, 31)[..., None] * 0.6)
fimg = Image.fromarray((np.clip(fac, 0, 1) * 255).astype(np.uint8))
fd = ImageDraw.Draw(fimg)
for row in range(8):
    for colw in range(6):
        x0, y0 = 24 + colw * 82, 20 + row * 62
        lit = random.random() < 0.38
        if lit:
            warm = random.choice([(255, 200, 120), (255, 225, 170), (180, 210, 255)])
            fd.rectangle([x0, y0, x0 + 44, y0 + 34], fill=warm)
            fd.rectangle([x0 + 20, y0, x0 + 23, y0 + 34], fill=(60, 50, 40))
        else:
            fd.rectangle([x0, y0, x0 + 44, y0 + 34], fill=(18, 20, 26))
fimg.save(OUT / "facade_night.png")
print("SINTETICO_TEXTURAS_OK", OUT)

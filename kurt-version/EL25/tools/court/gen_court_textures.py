"""EL 25 — Texturas de la cancha del juego (20 x 13 m). Diseños originales.

Uso: python3 gen_court_textures.py <carpeta_salida>   (normalmente assets/environments/barrio_v2)
 - court_lines.png: líneas gastadas (borde, media luna en -X, área frente al arco en +X, plantilla "EL 25").
 - court_paint_mask.png: dónde queda pintura y dónde se ve el cemento (más gastado donde se juega).
 - mural_sun.png: mural del sol de 25 rayos con una pelota, detrás del arco.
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



CW, CD = 20.0, 13.0
W = 4096
H = int(W * CD / CW)
ppm = W / CW
lines = Image.new("L", (W, H), 0)
d = ImageDraw.Draw(lines)
lw = int(0.08 * ppm)
m = int(0.35 * ppm)
d.rectangle([m, m, W - m, H - m], outline=255, width=lw)
cy = H / 2
r = 2.6 * ppm
d.arc([m - r, cy - r, m + r, cy + r], 270, 90, fill=255, width=lw)
# área frente al arco (+X). El arco está en x = 9,6 m = borde interior de la línea
gx = (9.6 + CW / 2) / CW * W
ra = 4.0 * ppm
d.arc([gx - ra, cy - ra - 0.75 * ppm, gx + ra, cy + ra - 0.75 * ppm], 90, 180, fill=255, width=lw)
d.arc([gx - ra, cy - ra + 0.75 * ppm, gx + ra, cy + ra + 0.75 * ppm], 180, 270, fill=255, width=lw)
d.line([gx - ra, cy - 0.75 * ppm, gx - ra, cy + 0.75 * ppm], fill=255, width=lw)
d.ellipse([gx - 6 * ppm - 12, cy - 12, gx - 6 * ppm + 12, cy + 12], fill=255)
d.ellipse([m + 0 - 14, cy - 14, m + 14, cy + 14], fill=255)
stencil = Image.new("L", (W, H), 0)
sd = ImageDraw.Draw(stencil)
f = ImageFont.truetype(BOLD, int(1.3 * ppm))
sd.text((W * 0.36, H * 0.74), "EL 25", font=f, fill=200)
f2 = ImageFont.truetype(BOLD, int(0.7 * ppm))
sd.text((W * 0.08, H * 0.08), "BARRIO", font=f2, fill=180)
wear_l = noise(W, H, 8, 3)
lines_np = np.array(lines, np.float32) / 255 * np.clip((wear_l - 0.18) * 2.2, 0, 1)
sten_np = np.array(stencil, np.float32) / 255 * np.clip((wear_l - 0.35) * 2.0, 0, 1) * 0.55
Image.fromarray((np.clip(lines_np + sten_np, 0, 1) * 255).astype(np.uint8)).save(OUT / "court_lines.png")
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
u, v = xx / W, yy / H
gu = gx / W
traffic = np.exp(-(((u - (gu - 0.12)) / 0.13) ** 2 + ((v - 0.5) / 0.25) ** 2)) * 0.6 + \
          np.exp(-(((u - 0.5) / 0.25) ** 2 + ((v - 0.5) / 0.3) ** 2)) * 0.3
edge = np.clip(1 - np.minimum.reduce([u, 1 - u, v, 1 - v]) / 0.03, 0, 1) * 0.5
n1 = noise(W, H, 7, 11)
n2 = noise(W, H, 56, 12, 3)
paint = np.clip((n1 * 0.7 + n2 * 0.5) - traffic - edge + 0.25, 0, 1)
paint = np.clip((paint - 0.27) * 3.5, 0, 1)
Image.fromarray((paint * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.5)).save(OUT / "court_paint_mask.png")
print("court ok")

# ---------------------------------------------------------------- mural: sol de 25 rayos con pelota (original)
MW, MH = 2048, 1484
img = Image.new("RGBA", (MW, MH), (0, 0, 0, 0))
dm = ImageDraw.Draw(img)
cx, cy = MW * 0.5, MH * 0.5
R = MH * 0.47
dm.ellipse([cx - R, cy - R, cx + R, cy + R], fill=(44, 46, 120, 255))
dm.ellipse([cx - R * 0.93, cy - R * 0.93, cx + R * 0.93, cy + R * 0.93], fill=(58, 60, 150, 255))
for k in range(25):
    a = k / 25 * math.tau + 0.06
    col = (246, 178, 40, 255) if k % 2 == 0 else (236, 96, 52, 255)
    a0, a1 = a - 0.075, a + 0.075
    pts = [(cx + math.cos(a0) * R * 0.36, cy + math.sin(a0) * R * 0.36),
           (cx + math.cos(a) * R * 0.88, cy + math.sin(a) * R * 0.88),
           (cx + math.cos(a1) * R * 0.36, cy + math.sin(a1) * R * 0.36)]
    dm.polygon(pts, fill=col)
rb = R * 0.33
dm.ellipse([cx - rb - 10, cy - rb - 10, cx + rb + 10, cy + rb + 10], fill=(30, 30, 34, 255))
dm.ellipse([cx - rb, cy - rb, cx + rb, cy + rb], fill=(240, 238, 230, 255))
# parches de la pelota
for k in range(6):
    a = k / 5 * math.tau if k else 0
    pr = 0 if k == 0 else rb * 0.62
    px, py = cx + math.cos(a - math.pi / 2) * pr, cy + math.sin(a - math.pi / 2) * pr
    s = rb * (0.28 if k == 0 else 0.2)
    dm.regular_polygon((px, py, s), 5, rotation=(0 if k == 0 else 36), fill=(30, 30, 34, 255))
fm = ImageFont.truetype(BOLD, 150)
dm.text((cx + R * 0.6, cy + R * 0.55), "25", font=fm, fill=(246, 178, 40, 255), stroke_width=10, stroke_fill=(30, 30, 34, 255))
# envejecido: pintura descascarada (el ladrillo se ve por los huecos)
arr = np.array(img, np.float32)
wear = noise(MW, MH, 10, 21)
fine = noise(MW, MH, 90, 22, 2)
alpha = np.clip((wear * 0.7 + fine * 0.5 - 0.28) * 4.0, 0, 1)
arr[..., 3] *= alpha
arr[..., :3] *= (0.82 + 0.18 * fine[..., None])
Image.fromarray(arr.astype(np.uint8), "RGBA").save(OUT / "mural_sun.png")
print("mural ok")

"""EL 25 — Texturas de la cancha "La joya del Pacífico, Valparaíso". Diseños ORIGINALES (ningún mural ni letrero real).

Uso: python3 gen_valparaiso_textures.py <carpeta_salida>   (normalmente assets/environments/valparaiso)
 - siding_normal.png  : calamina (plancha acanalada) en relieve, nervios verticales; 1 m por repetición.
 - siding_detail.png  : R = suciedad/chorreado, G = pintura saltada (deja ver el metal u óxido), B = variación.
 - valpo_atlas.png    : ventanas de guillotina con cortinas, puertas, vidrios de mirador, letreros
                        (almacén, ascensor, pasaje), fachada lejana con ventanas.
 - mural_paredon.png  : el mural del muro del fondo (donde se hace el paredón): bahía, gaviotas, sol y "25".
 - mural_culata.png   : mural vertical para culatas de casas: una ballena-barco sobre los cerros.
 - court_lines.png / court_paint_mask.png : líneas y desgaste de la multicancha (20 x 13 m, igual que el Barrio).
 - far_hills.png      : los cerros de Viña al otro lado de la bahía (casas y edificios chicos, con transparencia arriba).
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
random.seed(1536)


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


def tileable(a):
    """Mezcla los bordes para que la textura se repita sin costura visible."""
    h, w = a.shape[:2]
    b = np.roll(np.roll(a, h // 2, 0), w // 2, 1)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    m = np.minimum(np.minimum(xx, w - 1 - xx) / (w * 0.25), np.minimum(yy, h - 1 - yy) / (h * 0.25))
    m = np.clip(m, 0, 1)
    if a.ndim == 3:
        m = m[..., None]
    return a * m + b * (1 - m)


# ================================================================ 1. calamina
S = 512
x = np.arange(S, dtype=np.float32)
ribs = 13                                   # nervios por metro (onda de ~7,6 cm)
phase = x / S * ribs * math.tau
dh = np.cos(phase) * 0.55                    # pendiente de la onda (derivada del seno)
nx = np.tile(-dh, (S, 1))
ny = np.zeros((S, S), np.float32)
dents = (noise(S, S, 6, 2) - 0.5) * 0.25     # abolladuras
nx += dents
ny += (noise(S, S, 6, 3) - 0.5) * 0.25
# traslapo de planchas cada ~1 m (una costura horizontal)
seam = np.zeros((S, S), np.float32)
seam[250:262, :] = np.linspace(-0.6, 0.6, 12)[:, None]
ny += seam
nz = np.ones((S, S), np.float32)
ln = np.sqrt(nx ** 2 + ny ** 2 + nz ** 2)
nrm = np.stack([nx / ln, ny / ln, nz / ln], -1) * 0.5 + 0.5
Image.fromarray((nrm * 255).astype(np.uint8)).save(OUT / "siding_normal.png")

dirt = noise(S, S, 4, 5)
streak = np.tile(noise(S, 8, 40, 6)[:1, :], (S, 1)) * np.linspace(1.0, 0.2, S)[:, None]   # chorreado desde arriba
grime = np.clip(dirt * 0.5 + streak * 0.7 - 0.25, 0, 1)
chip = noise(S, S, 10, 7) * 0.6 + noise(S, S, 60, 8, 2) * 0.4
chip = np.clip((chip - 0.62) * 5.0, 0, 1)
var = noise(S, S, 3, 9)
det = np.stack([tileable(grime), tileable(chip), tileable(var)], -1)
Image.fromarray((np.clip(det, 0, 1) * 255).astype(np.uint8)).save(OUT / "siding_detail.png")
print("calamina ok")

# ================================================================ 2. atlas (2048 x 2048)
AT = 2048
atlas = Image.new("RGBA", (AT, AT), (0, 0, 0, 0))


def put(im, at):
    atlas.paste(im, at)


def grime(im, amount, seed):
    a = np.array(im, np.float32)
    n = noise(im.width, im.height, 5, seed)
    a[..., :3] *= (1 - amount * n[..., None] ** 2)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def glass_window(w, h, curtain, frame=(240, 238, 232, 255), panes_v=2, panes_h=3, seed=0):
    """Ventana de guillotina porteña: alta, marco blanco, varios vidrios, cortina detrás."""
    im = Image.new("RGBA", (w, h), frame)
    d = ImageDraw.Draw(im)
    m = int(w * 0.07)
    # vidrio: reflejo del cielo de atardecer arriba, más oscuro abajo
    for y in range(m, h - m):
        t = (y - m) / (h - 2 * m)
        c = (int(120 - 70 * t), int(110 - 60 * t), int(120 - 50 * t), 255)
        d.line([(m, y), (w - m, y)], fill=c)
    # cortina
    if curtain:
        cw = int((w - 2 * m) * random.uniform(0.25, 0.45))
        for side in (0, 1):
            x0 = m if side == 0 else w - m - cw
            d.rectangle([x0, m, x0 + cw, h - m], fill=curtain)
            for xx in range(x0 + 6, x0 + cw, 14):
                d.line([(xx, m), (xx + 3, h - m)], fill=tuple(int(v * 0.8) for v in curtain[:3]) + (255,), width=4)
    # palillaje (divisiones del vidrio)
    for i in range(1, panes_v):
        xx = m + (w - 2 * m) * i // panes_v
        d.rectangle([xx - 5, m, xx + 5, h - m], fill=frame)
    for j in range(1, panes_h):
        yy = m + (h - 2 * m) * j // panes_h
        d.rectangle([m, yy - 5, w - m, yy + 5], fill=frame)
    # travesaño de la guillotina (más grueso, al medio)
    d.rectangle([m, h // 2 - 9, w - m, h // 2 + 9], fill=frame)
    return grime(im, 0.25, seed)


# fila 1: cuatro ventanas (256 x 512) con cortinas distintas
CURT = [(236, 226, 200, 255), (176, 60, 50, 255), (90, 120, 150, 255), None]
for i, cur in enumerate(CURT):
    put(glass_window(256, 512, cur, seed=i), (i * 256, 0))
# ventana ancha de mirador (512 x 512): 3 paños, sin cortina (se ve el interior oscuro con luz cálida)
im = glass_window(512, 512, (230, 190, 120, 255), panes_v=3, panes_h=2, seed=9)
put(im, (1024, 0))


# puertas (256 x 512): madera pintada con vidrio arriba
def door(color, seed):
    im = Image.new("RGBA", (256, 512), color)
    d = ImageDraw.Draw(im)
    dark = tuple(int(c * 0.7) for c in color[:3]) + (255,)
    d.rectangle([28, 28, 228, 200], fill=(70, 80, 90, 255))
    d.rectangle([28, 28, 228, 200], outline=dark, width=10)
    d.line([(128, 28), (128, 200)], fill=dark, width=8)
    d.rectangle([40, 240, 216, 470], outline=dark, width=10)
    d.rectangle([70, 270, 186, 440], outline=dark, width=6)
    d.ellipse([196, 300, 214, 318], fill=(200, 170, 80, 255))
    return grime(im, 0.35, seed)


put(door((40, 90, 120, 255), 21), (1536, 0))
put(door((140, 40, 40, 255), 22), (1792, 0))


# letreros (fila 2, y = 512)
def outlined(d, xy, text, f, fill, outline=(40, 20, 10, 255), w=4, anchor="mm"):
    for dx in range(-w, w + 1, 2):
        for dy in range(-w, w + 1, 2):
            d.text((xy[0] + dx, xy[1] + dy), text, font=f, fill=outline, anchor=anchor)
    d.text(xy, text, font=f, fill=fill, anchor=anchor)


def fit(text, size, maxw, path=BOLD):
    while size > 10 and font(size, path).getlength(text) > maxw:
        size -= 2
    return font(size, path)


# almacén (1024 x 256)
im = Image.new("RGBA", (1024, 256), (30, 80, 140, 255))
d = ImageDraw.Draw(im)
d.rectangle([0, 0, 1023, 255], outline=(250, 214, 40, 255), width=10)
outlined(d, (512, 92), "ALMACÉN EL MIRADOR", fit("ALMACÉN EL MIRADOR", 92, 930), (255, 214, 30, 255))
sub = "PAN AMASADO  ·  SOPAIPILLAS  ·  WEAS PAL PAN"
d.text((512, 200), sub, font=fit(sub, 40, 920), fill=(255, 255, 255, 255), anchor="mm")
put(grime(im, 0.3, 31), (0, 512))
# ascensor (1024 x 256): letrero de madera de la caseta, nombre inventado
im = Image.new("RGBA", (1024, 256), (238, 228, 200, 255))
d = ImageDraw.Draw(im)
d.rectangle([0, 0, 1023, 255], outline=(120, 30, 30, 255), width=14)
d.text((512, 96), "ASCENSOR LA JOYA", font=fit("ASCENSOR LA JOYA", 96, 940), fill=(120, 30, 30, 255), anchor="mm")
d.text((512, 196), "AÑO 1906  ·  SUBIDA Y BAJADA  ·  $100", font=fit("AÑO 1906  ·  SUBIDA Y BAJADA  ·  $100", 40, 900),
       fill=(40, 40, 40, 255), anchor="mm")
put(grime(im, 0.35, 32), (1024, 512))
# letrero de pasaje (512 x 128) y cartel "SE ARRIENDA PIEZA" (512 x 128)
im = Image.new("RGBA", (512, 128), (20, 60, 140, 255))
d = ImageDraw.Draw(im)
d.rectangle([6, 6, 505, 121], outline=(240, 240, 240, 255), width=6)
d.text((256, 64), "PJE. LAS GAVIOTAS", font=fit("PJE. LAS GAVIOTAS", 56, 470, COND), fill=(245, 245, 245, 255), anchor="mm")
put(im, (0, 768))
im = Image.new("RGBA", (512, 128), (250, 250, 240, 255))
d = ImageDraw.Draw(im)
d.rectangle([4, 4, 507, 123], outline=(30, 30, 30, 255), width=6)
d.text((256, 64), "SE ARRIENDA PIEZA", font=fit("SE ARRIENDA PIEZA", 50, 470), fill=(30, 30, 30, 255), anchor="mm")
put(im, (512, 768))

# fachada lejana (1024 x 1024, en y = 1024): un piso de 2,7 m = 256 px, 4 m de ancho; ventanas con algunas prendidas
im = Image.new("RGBA", (1024, 1024), (205, 200, 190, 255))
d = ImageDraw.Draw(im)
for row in range(4):
    for col in range(4):
        x0 = col * 256 + 70
        y0 = row * 256 + 70
        lit = random.random() < 0.25
        c = (255, 196, 120, 255) if lit else random.choice([(60, 70, 85, 255), (80, 88, 100, 255), (110, 80, 70, 255)])
        d.rectangle([x0 - 10, y0 - 10, x0 + 126, y0 + 160], fill=(240, 238, 230, 255))
        d.rectangle([x0, y0, x0 + 116, y0 + 150], fill=c)
        d.line([(x0 + 58, y0), (x0 + 58, y0 + 150)], fill=(240, 238, 230, 255), width=6)
put(grime(im, 0.3, 41), (0, 1024))
# la misma idea, en una textura que SE REPITE (casas lejanas y edificios del plan): 5,4 x 5,4 m = 2 pisos, 2 ventanas
FF = 512
ff = Image.new("RGB", (FF, FF), (225, 222, 215))
fd = ImageDraw.Draw(ff)
for row in range(2):
    for col in range(2):
        x0, y0 = col * 256 + 70, row * 256 + 60
        lit = random.random() < 0.3
        c = (255, 200, 130) if lit else random.choice([(60, 70, 85), (80, 88, 100), (100, 80, 72)])
        fd.rectangle([x0 - 8, y0 - 8, x0 + 124, y0 + 150], fill=(245, 243, 236))
        fd.rectangle([x0, y0, x0 + 116, y0 + 142], fill=c)
        fd.line([(x0 + 58, y0), (x0 + 58, y0 + 142)], fill=(245, 243, 236), width=6)
    fd.rectangle([0, row * 256 + 236, FF, row * 256 + 244], fill=(200, 196, 188))
ff.save(OUT / "far_facade.png")

# vidrio con reflejo (para miradores y el carro del ascensor) 512 x 512 en (1024, 1024)
im = Image.new("RGBA", (512, 512), (0, 0, 0, 255))
d = ImageDraw.Draw(im)
for y in range(512):
    t = y / 511
    d.line([(0, y), (511, y)], fill=(int(250 - 150 * t), int(170 - 90 * t), int(120 - 40 * t), 255))
hl = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
hd = ImageDraw.Draw(hl)
for k in range(5):
    x0 = random.randint(0, 400)
    hd.polygon([(x0, 0), (x0 + 40, 0), (x0 - 60, 511), (x0 - 100, 511)], fill=(255, 220, 180, 60))
im.alpha_composite(hl)
put(im, (1024, 1024))
# madera del carro del ascensor (512 x 512) en (1536, 1024): tablas rojas con ventanas
im = Image.new("RGBA", (512, 512), (150, 40, 30, 255))
d = ImageDraw.Draw(im)
for xx in range(0, 512, 24):
    d.line([(xx, 0), (xx, 511)], fill=(120, 30, 24, 255), width=4)
for k in range(3):
    x0 = 30 + k * 160
    d.rectangle([x0, 60, x0 + 130, 250], fill=(240, 230, 210, 255))
    d.rectangle([x0 + 10, 70, x0 + 120, 240], fill=(90, 100, 110, 255))
d.rectangle([0, 300, 511, 320], fill=(240, 230, 210, 255))
put(grime(im, 0.3, 42), (1536, 1024))
atlas.save(OUT / "valpo_atlas.png")
print("atlas ok")

# ================================================================ 3. murales (originales)
# 3a. paredón: 6,2 x 3,1 m -> 2048 x 1024. Bahía al atardecer con un barco, cerros de casitas, gaviotas y el "25".
MW, MH = 2048, 1024
img = Image.new("RGBA", (MW, MH), (0, 0, 0, 255))
d = ImageDraw.Draw(img)
for y in range(MH):  # cielo de atardecer
    t = y / MH
    d.line([(0, y), (MW, y)], fill=(int(250 - 30 * t), int(120 + 60 * t), int(70 + 30 * t), 255))
d.ellipse([1300, 380, 1620, 700], fill=(255, 220, 90, 255))  # sol
# cerros con casitas (a la izquierda)
d.polygon([(0, 560), (300, 360), (620, 470), (900, 600), (900, MH), (0, MH)], fill=(110, 60, 90, 255))
rnd = random.Random(7)
for k in range(70):
    hx = rnd.randint(0, 860)
    top = 560 - int(200 * math.exp(-((hx - 300) / 260) ** 2)) + rnd.randint(0, 60)
    w = rnd.randint(36, 70)
    h = rnd.randint(40, 80)
    col = rnd.choice([(240, 200, 60), (60, 150, 200), (220, 80, 70), (90, 190, 140), (250, 250, 240), (230, 130, 60)])
    d.rectangle([hx, top, hx + w, top + h], fill=col + (255,))
    d.polygon([(hx - 4, top), (hx + w // 2, top - 20), (hx + w + 4, top)], fill=(160, 50, 40, 255))
    d.rectangle([hx + 10, top + 14, hx + 22, top + 30], fill=(40, 40, 60, 255))
# mar con olas (cubre el pie del cerro: así queda la orilla)
for y in range(660, MH):
    t = (y - 660) / (MH - 660)
    d.line([(0, y), (MW, y)], fill=(int(30 + 20 * t), int(90 + 30 * t), int(150 + 20 * t), 255))
for row in range(9):
    y = 680 + row * 38
    for k in range(-1, 28):
        x0 = k * 80 + (row % 2) * 40
        d.arc([x0, y, x0 + 80, y + 36], 180, 360, fill=(220, 240, 250, 255), width=8)
# barco (siluetas simples)
d.polygon([(1150, 650), (1500, 650), (1460, 700), (1190, 700)], fill=(40, 40, 50, 255))
d.rectangle([1200, 600, 1300, 650], fill=(240, 240, 240, 255))
for k in range(5):
    d.rectangle([1310 + k * 32, 620, 1338 + k * 32, 650], fill=rnd.choice([(200, 60, 40), (40, 100, 170), (60, 140, 80)]) + (255,))
# gaviotas
for k in range(9):
    gx, gy = rnd.randint(950, 1950), rnd.randint(80, 340)
    s = rnd.randint(18, 34)
    d.arc([gx - s, gy, gx, gy + s], 200, 340, fill=(250, 250, 250, 255), width=7)
    d.arc([gx, gy, gx + s, gy + s], 200, 340, fill=(250, 250, 250, 255), width=7)
# el 25 grande, como firma del barrio
f = font(300)
d.text((1720, 250), "25", font=f, fill=(255, 255, 255, 255), anchor="mm", stroke_width=14, stroke_fill=(120, 30, 70, 255))
d.text((1720, 420), "LA JOYA", font=font(70), fill=(255, 255, 255, 255), anchor="mm", stroke_width=6, stroke_fill=(120, 30, 70, 255))
arr = np.array(img, np.float32)
wear = noise(MW, MH, 10, 21)
fine = noise(MW, MH, 90, 22, 2)
alpha = np.clip((wear * 0.7 + fine * 0.5 - 0.16) * 4.0, 0, 1)
arr[..., 3] = 255 * alpha
arr[..., :3] *= (0.85 + 0.15 * fine[..., None])
Image.fromarray(arr.astype(np.uint8), "RGBA").save(OUT / "mural_paredon.png")

# 3b. culata (vertical, 1024 x 2048): una ballena azul que nada sobre los cerros, con un barquito
MW, MH = 1024, 2048
img = Image.new("RGBA", (MW, MH), (240, 200, 70, 255))
d = ImageDraw.Draw(img)
for y in range(MH):
    t = y / MH
    d.line([(0, y), (MW, y)], fill=(int(240 - 40 * t), int(200 - 90 * t), int(70 + 60 * t), 255))
d.ellipse([120, 500, 900, 1250], fill=(30, 80, 150, 255))                      # cuerpo
d.polygon([(860, 860), (1010, 700), (1010, 1060)], fill=(30, 80, 150, 255))      # cola
d.ellipse([170, 900, 850, 1230], fill=(240, 240, 230, 255))                      # panza
for k in range(6):
    d.line([(260 + k * 90, 930), (240 + k * 90, 1200)], fill=(200, 200, 190, 255), width=10)
d.ellipse([300, 720, 360, 780], fill=(255, 255, 255, 255))
d.ellipse([318, 738, 346, 766], fill=(20, 20, 30, 255))
for k in range(3):  # chorro
    d.arc([380 + k * 40, 260, 520 + k * 40, 520], 200, 330, fill=(120, 200, 240, 255), width=16)
d.polygon([(0, 1700), (250, 1500), (520, 1620), (800, 1480), (MW, 1600), (MW, MH), (0, MH)], fill=(120, 50, 90, 255))
for k in range(40):
    hx = rnd.randint(0, 980)
    top = 1560 + rnd.randint(0, 300)
    col = rnd.choice([(240, 200, 60), (60, 150, 200), (220, 80, 70), (90, 190, 140), (250, 250, 240)])
    d.rectangle([hx, top, hx + 44, top + 50], fill=col + (255,))
arr = np.array(img, np.float32)
wear = noise(MW, MH, 8, 23)
alpha = np.clip((wear - 0.12) * 5.0, 0, 1)
arr[..., 3] = 255 * alpha
Image.fromarray(arr.astype(np.uint8), "RGBA").save(OUT / "mural_culata.png")
print("murales ok")

# ================================================================ 4. la multicancha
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
gx = (9.6 + CW / 2) / CW * W
ra = 4.0 * ppm
d.arc([gx - ra, cy - ra - 0.75 * ppm, gx + ra, cy + ra - 0.75 * ppm], 90, 180, fill=255, width=lw)
d.arc([gx - ra, cy - ra + 0.75 * ppm, gx + ra, cy + ra + 0.75 * ppm], 180, 270, fill=255, width=lw)
d.line([gx - ra, cy - 0.75 * ppm, gx - ra, cy + 0.75 * ppm], fill=255, width=lw)
d.ellipse([gx - 6 * ppm - 12, cy - 12, gx - 6 * ppm + 12, cy + 12], fill=255)
# línea de basquetbol (las multicanchas sirven para todo): un arco de tres puntos gastado en el lado -X
d.arc([m - 5.2 * ppm, cy - 5.2 * ppm, m + 5.2 * ppm, cy + 5.2 * ppm], 280, 80, fill=170, width=int(lw * 0.8))
sten = Image.new("L", (W, H), 0)
sd = ImageDraw.Draw(sten)
sd.text((W * 0.42, H * 0.78), "LA JOYA", font=font(1.0 * ppm), fill=200, anchor="mm")
sd.text((W * 0.42, H * 0.86), "DEL PACÍFICO", font=font(0.5 * ppm), fill=180, anchor="mm")
wear_l = noise(W, H, 8, 3)
lines_np = np.array(lines, np.float32) / 255 * np.clip((wear_l - 0.15) * 2.2, 0, 1)
sten_np = np.array(sten, np.float32) / 255 * np.clip((wear_l - 0.3) * 2.0, 0, 1) * 0.6
Image.fromarray((np.clip(lines_np + sten_np, 0, 1) * 255).astype(np.uint8)).save(OUT / "court_lines.png")
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
u, v = xx / W, yy / H
gu = gx / W
traffic = np.exp(-(((u - (gu - 0.12)) / 0.13) ** 2 + ((v - 0.5) / 0.25) ** 2)) * 0.55 + \
          np.exp(-(((u - 0.5) / 0.25) ** 2 + ((v - 0.5) / 0.3) ** 2)) * 0.25
edge = np.clip(1 - np.minimum.reduce([u, 1 - u, v, 1 - v]) / 0.03, 0, 1) * 0.5
n1 = noise(W, H, 7, 11)
n2 = noise(W, H, 56, 12, 3)
paint = np.clip((n1 * 0.7 + n2 * 0.5) - traffic - edge + 0.32, 0, 1)
paint = np.clip((paint - 0.25) * 3.5, 0, 1)
Image.fromarray((paint * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.5)).save(OUT / "court_paint_mask.png")
print("cancha ok")

# ================================================================ 5. cerros de Viña (lejos): 4096 x 1024, transparente arriba
FW, FH = 4096, 1024
img = np.zeros((FH, FW, 4), np.float32)
xs = np.arange(FW)
ridge = 420 + 160 * np.sin(xs / FW * math.tau * 1.3 + 0.5) + 80 * np.sin(xs / FW * math.tau * 3.7) \
    + (np.interp(xs, np.linspace(0, FW, 200), np.random.default_rng(51).random(200)) - 0.5) * 60
ys = np.arange(FH)[:, None]
mask = ys > (FH - ridge)[None, :]
base = np.array([150, 120, 110], np.float32)
img[mask, :3] = base
img[mask, 3] = 255
pil = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGBA")
d = ImageDraw.Draw(pil)
rnd = random.Random(52)
for k in range(2600):  # casitas y edificios chicos (en la distancia: puntitos de color)
    x0 = rnd.randint(0, FW - 10)
    top = int(FH - ridge[x0]) + rnd.randint(6, 700)
    if top > FH - 30:
        continue
    w = rnd.randint(6, 18)
    h = rnd.randint(5, 14) if rnd.random() < 0.9 else rnd.randint(30, 80)
    col = rnd.choice([(235, 220, 200), (220, 180, 150), (200, 205, 210), (240, 200, 120), (180, 150, 140)])
    d.rectangle([x0, top, x0 + w, top + h], fill=col + (255,))
    if rnd.random() < 0.3:
        d.point((x0 + w // 2, top + h // 2), fill=(255, 210, 140, 255))
pil.save(OUT / "far_hills.png")
print("VALPO_TEXTURAS_OK", OUT)

# ================================================================ 6. tierra de cerro (se repite): tierra seca, pasto ralo, piedras
G = 512
base = noise(G, G, 6, 61)
fine = noise(G, G, 48, 62, 3)
grass = np.clip((noise(G, G, 10, 63) - 0.55) * 3.0, 0, 1)
dirt = np.stack([150 + 50 * base, 118 + 40 * base, 86 + 30 * base], -1) * (0.8 + 0.3 * fine[..., None])
green = np.stack([95 + 40 * fine, 110 + 40 * fine, 60 + 20 * fine], -1)
col = dirt * (1 - grass[..., None] * 0.7) + green * grass[..., None] * 0.7
stones = np.clip((noise(G, G, 90, 64, 2) - 0.8) * 6.0, 0, 1)
col = col * (1 - stones[..., None] * 0.4) + np.array([175, 170, 160]) * stones[..., None] * 0.4
col = tileable(col)
Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)).save(OUT / "cerro_ground.png")
print("tierra ok")

# ================================================================ 7. adoquines (calles del cerro), 1 m x 1 m por repetición
A = 512
rng = random.Random(71)
alb = np.zeros((A, A, 3), np.float32)
hgt = np.zeros((A, A), np.float32)
rows = 8                      # adoquines de ~12 x 18 cm, hileras trabadas
rh = A // rows
for r in range(rows):
    y0 = r * rh
    off = (rh // 2) * (r % 2)
    x = -off
    while x < A:
        w = rng.randint(int(rh * 1.2), int(rh * 1.7))
        tone = rng.uniform(0.55, 1.0)
        base_c = np.array(rng.choice([(118, 112, 104), (104, 100, 96), (130, 120, 108), (96, 92, 90)]), np.float32) * tone
        for yy in range(y0 + 3, y0 + rh - 3):
            for xx in (x + 3, x + w - 3):
                pass
        x0c, x1c = max(0, x + 3), min(A, x + w - 3)
        if x1c > x0c:
            yy, xx = np.mgrid[y0 + 3:y0 + rh - 3, x0c:x1c]
            cx, cy = x + w / 2, y0 + rh / 2
            dome = 1 - (((xx - cx) / (w / 2)) ** 2 * 0.6 + ((yy - cy) / (rh / 2)) ** 2 * 0.6)
            hgt[y0 + 3:y0 + rh - 3, x0c:x1c] = np.clip(dome, 0, 1)
            alb[y0 + 3:y0 + rh - 3, x0c:x1c] = base_c
        x += w
gap = hgt <= 0.0
alb[gap] = (60, 56, 50)
n = noise(A, A, 30, 72, 3)
alb *= (0.8 + 0.35 * n[..., None])
alb = tileable(alb)
Image.fromarray(np.clip(alb, 0, 255).astype(np.uint8)).save(OUT / "adoquin_albedo.png")
gy, gx_ = np.gradient(tileable(hgt) * 6.0)
nrm = np.stack([-gx_, gy, np.ones_like(gx_)], -1)
nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
Image.fromarray(((nrm * 0.5 + 0.5) * 255).astype(np.uint8)).save(OUT / "adoquin_normal.png")
print("adoquin ok")

# ================================================================ 8. follaje: tarjeta de hojas (con transparencia) y hoja de palmera
L = 512
leaf = Image.new("RGBA", (L, L), (0, 0, 0, 0))
ld = ImageDraw.Draw(leaf)
rng = random.Random(81)
for k in range(1400):  # racimos de hojitas, más densos al centro
    a = rng.uniform(0, math.tau)
    rr = (rng.random() ** 0.7) * L * 0.46
    cx, cy = L / 2 + math.cos(a) * rr, L / 2 + math.sin(a) * rr * 0.85
    s = rng.uniform(7, 15)
    ang = rng.uniform(0, math.tau)
    g = rng.uniform(0.55, 1.0)
    col = (int(60 * g + rng.randint(0, 20)), int(110 * g + rng.randint(0, 30)), int(45 * g), 255)
    pts = [(cx + math.cos(ang) * s, cy + math.sin(ang) * s), (cx + math.cos(ang + 2.3) * s * 0.45, cy + math.sin(ang + 2.3) * s * 0.45),
           (cx - math.cos(ang) * s * 0.6, cy - math.sin(ang) * s * 0.6), (cx + math.cos(ang - 2.3) * s * 0.45, cy + math.sin(ang - 2.3) * s * 0.45)]
    ld.polygon(pts, fill=col)
leaf.save(OUT / "leaves_card.png")
frond = Image.new("RGBA", (256, 1024), (0, 0, 0, 0))
fd = ImageDraw.Draw(frond)
fd.line([(128, 1024), (128, 0)], fill=(90, 80, 40, 255), width=8)
for k in range(60):  # folíolos a ambos lados del nervio
    y = 1000 - k * 16
    ln = 115 * math.sin(math.pi * min(1.0, (k + 4) / 64)) + 8
    for sgn in (-1, 1):
        fd.polygon([(128, y), (128 + sgn * ln, y - 34), (128 + sgn * ln * 0.9, y - 26), (128, y - 8)],
                   fill=(70 + k % 3 * 8, 120 + k % 5 * 6, 50, 255))
frond.save(OUT / "palm_frond.png")
print("follaje ok")

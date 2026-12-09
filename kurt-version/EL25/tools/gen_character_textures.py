"""Genera las texturas de personajes de EL 25 (estilo PS2: 256-512 px, pintadas).

Uso: python3 gen_character_textures.py <carpeta_salida>
Todas las imágenes son originales, dibujadas por código.
"""
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "out")
OUT.mkdir(parents=True, exist_ok=True)

FONT_PATHS = [
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
]


def font(size):
    for p in FONT_PATHS:
        if Path(p).exists():
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def noise_layer(w, h, amount, seed, blur=0.8):
    rnd = random.Random(seed)
    img = Image.new("L", (w, h))
    px = img.load()
    for y in range(h):
        for x in range(w):
            px[x, y] = 128 + int(rnd.uniform(-amount, amount))
    return img.filter(ImageFilter.GaussianBlur(blur))


def apply_noise(img, amount=10, seed=0, blur=0.8):
    n = noise_layer(img.width, img.height, amount, seed, blur)
    base = img.convert("RGB")
    # mezcla aditiva simple
    px_b = base.load()
    px_n = n.load()
    for y in range(base.height):
        for x in range(base.width):
            d = px_n[x, y] - 128
            c = px_b[x, y]
            px_b[x, y] = tuple(max(0, min(255, v + d)) for v in c)
    return base


def text_wrapped(draw, img_w, cx, cy, txt, size, fill, outline=None):
    """Dibuja texto centrado en cx, repitiendo en cx±img_w para que cruce la costura."""
    f = font(size)
    bbox = draw.textbbox((0, 0), txt, font=f)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    for off in (-img_w, 0, img_w):
        x = cx + off - tw / 2 - bbox[0]
        y = cy - th / 2 - bbox[1]
        if outline:
            draw.text((x, y), txt, font=f, fill=fill, stroke_width=3, stroke_fill=outline)
        else:
            draw.text((x, y), txt, font=f, fill=fill)


# ---------------------------------------------------------------- CAMISETAS
# Mapeo: u = 0.5 en la ESPALDA, u = 0/1 en el pecho (costura al frente).
# v = 0 abajo (cintura), v = 1 arriba (cuello). Fila de imagen = (1 - v) * H.
SHIRTS = [
    dict(base=(196, 32, 38), trim=(245, 245, 240), pattern="stripes", number="10", num_col=(250, 250, 250)),
    dict(base=(24, 40, 92), trim=(250, 200, 30), pattern="hoop", number="7", num_col=(250, 200, 30)),
    dict(base=(22, 22, 24), trim=(60, 210, 120), pattern="print", number="23", num_col=(60, 210, 120)),
    dict(base=(232, 230, 222), trim=(40, 40, 40), pattern="worn", number="5", num_col=(30, 30, 30)),
    dict(base=(242, 214, 40), trim=(20, 130, 60), pattern="collar", number="11", num_col=(20, 110, 50)),
    dict(base=(236, 112, 28), trim=(70, 74, 82), pattern="sash", number="9", num_col=(255, 255, 255)),
]


def make_shirt(i, spec):
    W, H = 512, 256
    img = Image.new("RGB", (W, H), spec["base"])
    d = ImageDraw.Draw(img)
    trim = spec["trim"]
    p = spec["pattern"]
    if p == "stripes":
        for k in range(0, W, 42):
            d.rectangle([k, 0, k + 10, H], fill=trim)
    elif p == "hoop":
        d.rectangle([0, int(H * 0.30), W, int(H * 0.44)], fill=trim)
    elif p == "print":
        # dibujo original en el pecho: un sol callejero de 25 rayos
        for off in (0, W):
            cx, cy = off, int(H * 0.38)
            for r in range(25):
                a = r / 25 * math.tau
                d.line([cx, cy, cx + math.cos(a) * 46, cy + math.sin(a) * 34], fill=trim, width=3)
            d.ellipse([cx - 20, cy - 16, cx + 20, cy + 16], fill=spec["base"], outline=trim, width=3)
    elif p == "worn":
        rnd = random.Random(i)
        for _ in range(14):
            x, y = rnd.randrange(W), rnd.randrange(H)
            r = rnd.randrange(6, 22)
            d.ellipse([x - r, y - r * 0.6, x + r, y + r * 0.6], fill=(205, 198, 182))
    elif p == "collar":
        d.rectangle([0, int(H * 0.06), W, int(H * 0.12)], fill=trim)
    elif p == "sash":
        for off in (-W, 0, W):
            d.polygon([(off + W * 0.80, 0), (off + W * 0.92, 0), (off + W * 1.20, H), (off + W * 1.08, H)], fill=trim)
    # cuello y bastas
    d.rectangle([0, 0, W, 10], fill=trim)
    d.rectangle([0, H - 8, W, H], fill=tuple(int(c * 0.8) for c in spec["base"]))
    # número en la espalda (u = 0.5) y pequeño en el pecho (lado izquierdo del jugador)
    text_wrapped(d, W, W * 0.5, H * 0.45, spec["number"], 118, spec["num_col"], outline=tuple(int(c * 0.5) for c in spec["base"]))
    text_wrapped(d, W, W * 0.06, H * 0.26, spec["number"], 34, spec["num_col"])
    img = apply_noise(img, 9, seed=100 + i)
    # pliegues suaves: bandas oscuras verticales difusas
    shade = Image.new("L", (W, H), 0)
    sd = ImageDraw.Draw(shade)
    rnd = random.Random(7 + i)
    for _ in range(10):
        x = rnd.randrange(W)
        sd.line([x, H * 0.5, x + rnd.randint(-30, 30), H], fill=60, width=8)
    shade = shade.filter(ImageFilter.GaussianBlur(6))
    img = Image.composite(Image.new("RGB", (W, H), (0, 0, 0)), img, shade.point(lambda v: v // 3))
    img.save(OUT / f"shirt_{i}.png")


SHORTS = [
    ((30, 30, 34), (196, 32, 38)),
    ((235, 235, 235), (24, 40, 92)),
    ((60, 64, 70), (60, 210, 120)),
    ((40, 70, 140), (232, 230, 222)),
    ((24, 90, 170), (242, 214, 40)),
    ((20, 20, 22), (236, 112, 28)),
]


def make_shorts(i, base, stripe):
    W, H = 256, 128
    img = Image.new("RGB", (W, H), base)
    d = ImageDraw.Draw(img)
    for u in (0.25, 0.75):  # costados
        d.rectangle([W * u - 5, 0, W * u + 5, H], fill=stripe)
    d.rectangle([0, 0, W, 9], fill=tuple(int(c * 0.75) for c in base))  # elástico
    img = apply_noise(img, 8, seed=200 + i)
    img.save(OUT / f"shorts_{i}.png")


# ---------------------------------------------------------------- CARAS
# Mapeo de cabeza: u = 0.5 al FRENTE, v vertical (centro de la esfera = 0.5).
SKINS = [(232, 190, 160), (198, 142, 102), (140, 92, 62), (245, 208, 180), (110, 70, 46), (214, 164, 120)]
FACES = [
    dict(skin=0, beard=False, brow=(60, 40, 30), eye=(70, 50, 35)),
    dict(skin=1, beard=True, brow=(30, 22, 18), eye=(40, 28, 20)),
    dict(skin=2, beard=False, brow=(20, 16, 14), eye=(30, 20, 16)),
    dict(skin=3, beard=True, brow=(150, 90, 40), eye=(60, 100, 60)),
    dict(skin=4, beard=False, brow=(15, 12, 10), eye=(25, 18, 14)),
    dict(skin=5, beard=True, brow=(40, 28, 20), eye=(50, 34, 24)),
]


def make_face(i, spec):
    W = H = 256
    skin = SKINS[spec["skin"]]
    img = Image.new("RGB", (W, H), skin)
    d = ImageDraw.Draw(img)

    def uv(u, v):
        return (u * W, (1 - v) * H)

    dark = tuple(int(c * 0.72) for c in skin)
    # sombra lateral de mejillas y bajo la nariz
    nx, ny = uv(0.5, 0.40)
    d.polygon([uv(0.49, 0.53), uv(0.47, 0.40), uv(0.53, 0.40), uv(0.51, 0.53)], fill=tuple(int(c * 0.9) for c in skin))
    d.ellipse([nx - 9, ny - 4, nx + 9, ny + 5], fill=dark)
    # ojos
    for side in (-1, 1):
        cx, cy = uv(0.5 + side * 0.058, 0.56)
        d.ellipse([cx - 11, cy - 6, cx + 11, cy + 6], fill=(245, 242, 236))
        d.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=spec["eye"])
        d.ellipse([cx - 2, cy - 3, cx + 1, cy], fill=(255, 255, 255))
        d.line([cx - 12, cy - 6, cx + 12, cy - 6], fill=tuple(int(c * 0.4) for c in skin), width=3)
        # cejas: gesto serio/competitivo (inclinadas hacia el centro)
        bx, by = uv(0.5 + side * 0.062, 0.65)
        d.line([bx - 13 * side, by + 3, bx + 13 * side, by - 4], fill=spec["brow"], width=6)
    # boca
    mx, my = uv(0.5, 0.29)
    d.line([mx - 16, my, mx + 16, my - 2], fill=(110, 55, 50), width=4)
    d.line([mx - 10, my + 5, mx + 10, my + 5], fill=tuple(int(c * 0.82) for c in skin), width=2)
    if spec["beard"]:
        # barba de candado / barba corta: anillo alrededor de la boca y el mentón, con grano
        beard = Image.new("L", (W, H), 0)
        bd = ImageDraw.Draw(beard)
        x0, y0 = uv(0.37, 0.40)
        x1, y1 = uv(0.63, 0.08)
        bd.ellipse([x0, y0, x1, y1], fill=210)
        bd.ellipse([mx - 15, my - 9, mx + 15, my + 7], fill=0)  # labios libres
        bd.rectangle([x0, y0 - 2, x1, uv(0, 0.36)[1]], fill=0)  # mejillas libres
        grain = noise_layer(W, H, 90, seed=40 + i, blur=0.4)
        beard = Image.composite(beard, Image.new("L", (W, H), 0), grain.point(lambda v: 255 if v > 118 else 0))
        beard = beard.filter(ImageFilter.GaussianBlur(1.2))
        img = Image.composite(Image.new("RGB", (W, H), spec["brow"]), img, beard.point(lambda v: int(v * 0.8)))
        d = ImageDraw.Draw(img)
        d.line([mx - 13, my, mx + 13, my - 1], fill=(110, 55, 50), width=3)
    # orejas (costados, u = 0.25 / 0.75)
    for u in (0.25, 0.75):
        ex, ey = uv(u, 0.5)
        d.ellipse([ex - 7, ey - 12, ex + 7, ey + 12], fill=tuple(int(c * 0.9) for c in skin))
    img = apply_noise(img, 5, seed=300 + i, blur=1.0)
    img.save(OUT / f"face_{i}.png")


def make_hair_noise():
    W = H = 128
    rnd = random.Random(5)
    img = Image.new("L", (W, H), 200)
    d = ImageDraw.Draw(img)
    for _ in range(900):
        x, y = rnd.randrange(W), rnd.randrange(H)
        d.line([x, y, x + rnd.randint(-2, 2), y + rnd.randint(4, 10)], fill=rnd.randint(140, 255), width=1)
    img = img.filter(ImageFilter.GaussianBlur(0.6)).convert("RGB")
    img.save(OUT / "hair_noise.png")


def make_shoe():
    W, H = 128, 64
    img = Image.new("RGB", (W, H), (240, 240, 238))
    d = ImageDraw.Draw(img)
    d.rectangle([0, H - 14, W, H], fill=(40, 40, 44))  # suela
    d.polygon([(10, 40), (60, 18), (118, 22), (70, 36)], fill=(180, 180, 180))  # franja lateral (se tiñe)
    img = apply_noise(img, 6, seed=9)
    img.save(OUT / "shoe.png")


for i, s in enumerate(SHIRTS):
    make_shirt(i, s)
for i, (b, s) in enumerate(SHORTS):
    make_shorts(i, b, s)
for i, f in enumerate(FACES):
    make_face(i, f)
make_hair_noise()
make_shoe()
print("ok", sorted(p.name for p in OUT.iterdir()))

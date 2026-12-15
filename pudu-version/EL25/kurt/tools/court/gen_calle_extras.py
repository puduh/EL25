"""EL 25 — Texturas nuevas de la calle (renovación visual): minimarket, paradero, tapas y rejillas.
Uso: python3 gen_calle_extras.py <carpeta_salida>   -> calle_extras.png (2048 x 2048, con alfa)
Todo es dibujado aquí, con nombres inventados (sin marcas reales). Las zonas están en REG (igual que en
build_court_calle.py, que usa las mismas coordenadas).
"""
import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = sys.argv[-1]
random.seed(2512)
A = 2048
REG = {
    "mm_sign": (0, 0, 1024, 256), "mm_posters": (0, 256, 1024, 256),
    "products_a": (0, 512, 512, 512), "products_b": (512, 512, 512, 512),
    "fridge": (1024, 0, 256, 512), "fridge2": (1280, 0, 256, 512),
    "route": (1536, 0, 256, 384), "papelero": (1792, 0, 256, 256),
    "par_head": (1024, 512, 1024, 128), "par_ad": (1536, 640, 512, 768),
    "mural": (0, 1024, 1024, 512), "manhole": (1024, 1152, 256, 256), "grate": (1280, 1152, 256, 128),
    "counter": (1024, 1408, 512, 256), "pizarra": (1536, 1408, 512, 640), "bloque_win": (0, 1536, 512, 512), "bloque_door": (512, 1536, 256, 512),
}
FB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FC = "/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf"
FS = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
img = Image.new("RGBA", (A, A), (0, 0, 0, 0))


def font(path, size):
    return ImageFont.truetype(path, size)


def region(name, bg=None):
    x, y, w, h = REG[name]
    im = Image.new("RGBA", (w, h), bg if bg else (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def put(name, im):
    x, y, w, h = REG[name]
    img.paste(im, (x, y))


def grime(im, amount=0.18, seed=0):
    """Suciedad suave: manchas oscuras abajo y ruido, para que nada se vea recién impreso."""
    rnd = random.Random(seed)
    w, h = im.size
    g = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(g)
    for _ in range(int(w * h / 900)):
        x, y = rnd.uniform(0, w), rnd.uniform(0, h)
        r = rnd.uniform(1, 6)
        d.ellipse((x - r, y - r, x + r, y + r), fill=rnd.randint(10, 60))
    for k in range(h // 3):  # más sucio abajo
        yy = h - 1 - k
        d.line((0, yy, w, yy), fill=int(90 * (1 - k / (h / 3)) ** 2))
    g = g.filter(ImageFilter.GaussianBlur(2))
    dark = Image.new("RGBA", (w, h), (40, 32, 24, 255))
    mask = g.point(lambda v: int(v * amount * 2.2))
    out = im.copy()
    out.paste(dark, (0, 0), mask)
    if im.mode == "RGBA":
        out.putalpha(im.getchannel("A"))
    return out


def text_c(d, box, s, f, fill, stroke=0, stroke_fill=None):
    x0, y0, x1, y1 = box
    bb = d.textbbox((0, 0), s, font=f, stroke_width=stroke)
    while (bb[2] - bb[0] > (x1 - x0) * 0.92 or bb[3] - bb[1] > (y1 - y0) * 0.9) and f.size > 8:  # achica hasta que quepa
        f = ImageFont.truetype(f.path, f.size - 2)
        bb = d.textbbox((0, 0), s, font=f, stroke_width=stroke)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    d.text(((x0 + x1 - tw) / 2 - bb[0], (y0 + y1 - th) / 2 - bb[1]), s, font=f, fill=fill,
           stroke_width=stroke, stroke_fill=stroke_fill)


# ---------------------------------------------------------------- letrero del minimarket (cajón con borde)
im, d = region("mm_sign", (196, 32, 36, 255))
d.rectangle((0, 0, 1023, 255), outline=(250, 205, 40, 255), width=14)
d.rectangle((22, 22, 1001, 233), outline=(120, 16, 20, 255), width=4)
text_c(d, (30, 18, 994, 168), "MINIMARKET DON LUCHO", font(FC, 104), (255, 246, 225, 255), 5, (110, 14, 18, 255))
d.rectangle((70, 176, 954, 222), fill=(250, 205, 40, 255))
text_c(d, (70, 176, 954, 222), "ABARROTES  ·  BEBIDAS  ·  PAN AMASADO  ·  CONFITES", font(FB, 30), (120, 16, 20, 255))
put("mm_sign", grime(im, 0.12, 1))

# ---------------------------------------------------------------- carteles pegados en el vidrio (con alfa)
im, d = region("mm_posters")
posters = [
    ((14, 30, 230, 236), (255, 232, 60), "OFERTA", "Bebidas\n3 x $2.500", (200, 20, 20)),
    ((262, 12, 470, 244), (255, 255, 250), "HAY", "Pan\namasado\ncaliente", (30, 70, 160)),
    ((520, 40, 712, 220), (120, 220, 120), "SE VENDE", "Hielo\ny carbón", (20, 80, 30)),
    ((760, 20, 1006, 240), (255, 150, 40), "CARGAMOS", "tu tarjeta\ny celular", (90, 20, 10)),
]
for (x0, y0, x1, y1), bg, t1, t2, ink in posters:
    d.rectangle((x0, y0, x1, y1), fill=bg + (255,))
    d.rectangle((x0, y0, x1, y1), outline=(255, 255, 255, 255), width=5)
    text_c(d, (x0, y0 + 6, x1, y0 + 62), t1, font(FC, 40), ink + (255,))
    lines = t2.split("\n")
    lh = (y1 - y0 - 80) / len(lines)
    for k, ln in enumerate(lines):
        text_c(d, (x0, y0 + 70 + k * lh, x1, y0 + 70 + (k + 1) * lh), ln, font(FB, 36), (25, 25, 25, 255))
    for cx in (x0 + 10, x1 - 10):  # cinta adhesiva
        d.rectangle((cx - 14, y0 - 6, cx + 14, y0 + 10), fill=(235, 230, 200, 200))
put("mm_posters", im)


# ---------------------------------------------------------------- repisas con productos
def shelves(name, seed):
    rnd = random.Random(seed)
    im, d = region(name, (205, 200, 190, 255))
    w, h = im.size
    rows = 4
    rh = h / rows
    pal = [(220, 40, 40), (250, 200, 30), (40, 110, 200), (30, 160, 80), (240, 120, 30), (250, 250, 245),
           (140, 40, 140), (60, 60, 60), (200, 160, 110), (230, 90, 120)]
    for r in range(rows):
        y_shelf = int((r + 1) * rh) - 14
        d.rectangle((0, y_shelf, w, y_shelf + 14), fill=(150, 150, 155, 255))
        d.rectangle((0, y_shelf + 14, w, y_shelf + 16), fill=(70, 70, 75, 255))
        x = 4
        while x < w - 10:
            kind = rnd.random()
            col = rnd.choice(pal)
            if kind < 0.4:      # caja
                bw, bh = rnd.randint(26, 48), rnd.randint(40, int(rh) - 30)
            elif kind < 0.75:   # botella / tarro
                bw, bh = rnd.randint(14, 22), rnd.randint(36, int(rh) - 26)
            else:               # bolsa
                bw, bh = rnd.randint(30, 44), rnd.randint(30, 60)
            n = rnd.randint(2, 4)
            for _ in range(n):
                if x + bw > w - 4:
                    break
                y1 = y_shelf
                y0 = y1 - bh
                shade = tuple(int(c * rnd.uniform(0.85, 1.05)) for c in col)
                if kind < 0.4:
                    d.rectangle((x, y0, x + bw, y1), fill=shade + (255,))
                    d.rectangle((x + 3, y0 + bh * 0.35, x + bw - 3, y0 + bh * 0.6), fill=(250, 250, 245, 255))
                elif kind < 0.75:
                    d.rounded_rectangle((x, y0 + 10, x + bw, y1), 5, fill=shade + (255,))
                    d.rectangle((x + bw * 0.3, y0, x + bw * 0.7, y0 + 12), fill=(40, 40, 40, 255))
                    d.rectangle((x + 1, y0 + bh * 0.45, x + bw - 1, y0 + bh * 0.7), fill=(245, 245, 240, 255))
                else:
                    d.rounded_rectangle((x, y0, x + bw, y1), 8, fill=shade + (255,))
                x += bw + 2
            x += rnd.randint(2, 8)
    # precios escritos a mano en la orilla de cada repisa
    for r in range(rows):
        y_shelf = int((r + 1) * rh) - 14
        for k in range(3):
            px = rnd.randint(10, w - 60)
            d.rectangle((px, y_shelf, px + 44, y_shelf + 13), fill=(255, 250, 120, 255))
            d.text((px + 3, y_shelf), "$" + str(rnd.choice([590, 990, 1290, 1500, 2190])), font=font(FB, 11),
                   fill=(20, 20, 20, 255))
    put(name, grime(im, 0.08, seed))


shelves("products_a", 3)
shelves("products_b", 4)


# ---------------------------------------------------------------- refrigeradores de bebidas (se ven con luz)
def fridge(name, seed):
    rnd = random.Random(seed)
    im, d = region(name, (235, 240, 245, 255))
    w, h = im.size
    d.rectangle((0, 0, w - 1, 46), fill=(30, 90, 180, 255))
    text_c(d, (0, 0, w, 46), "BIEN HELADAS", font(FC, 24), (255, 255, 255, 255))
    rows = 5
    top, bot = 56, h - 20
    rh = (bot - top) / rows
    cols = [(200, 30, 30), (240, 140, 20), (40, 150, 60), (230, 220, 60), (60, 60, 160), (30, 30, 30), (190, 200, 210)]
    for r in range(rows):
        y1 = int(top + (r + 1) * rh) - 6
        d.rectangle((6, y1, w - 6, y1 + 5), fill=(170, 175, 180, 255))
        x = 10
        col = rnd.choice(cols)
        while x < w - 26:
            if rnd.random() < 0.18:
                col = rnd.choice(cols)
            bh = int(rh) - 16
            d.rounded_rectangle((x, y1 - bh + 10, x + 20, y1), 5, fill=col + (255,))
            d.rectangle((x + 6, y1 - bh, x + 14, y1 - bh + 11), fill=(40, 40, 40, 255))
            d.rectangle((x + 2, y1 - bh * 0.55, x + 18, y1 - bh * 0.35), fill=(250, 250, 250, 255))
            x += 23
    d.rectangle((0, 0, w - 1, h - 1), outline=(60, 60, 65, 255), width=8)
    d.line((w - 22, 70, w - 22, h - 70), fill=(80, 80, 85, 255), width=6)  # manilla
    put(name, im)


fridge("fridge", 11)
fridge("fridge2", 12)

# ---------------------------------------------------------------- señal de parada con recorridos (inventados)
im, d = region("route", (245, 245, 240, 255))
d.rectangle((0, 0, 255, 96), fill=(20, 110, 60, 255))
text_c(d, (0, 0, 256, 60), "PARADA", font(FC, 46), (255, 255, 255, 255))
text_c(d, (0, 56, 256, 94), "PC 1234", font(FB, 26), (255, 255, 255, 255))
for k, (num, col) in enumerate((("405", (220, 40, 40)), ("426", (30, 90, 200)), ("I09", (240, 150, 20)), ("B28", (40, 150, 70)))):
    y0 = 108 + k * 66
    d.rectangle((16, y0, 112, y0 + 54), fill=col + (255,))
    text_c(d, (16, y0, 112, y0 + 54), num, font(FC, 34), (255, 255, 255, 255))
    d.text((124, y0 + 12), ["Centro", "Estación", "Mall", "Hospital"][k], font=font(FB, 24), fill=(30, 30, 30, 255))
d.rectangle((0, 0, 255, 383), outline=(60, 60, 60, 255), width=6)
put("route", grime(im, 0.1, 7))

# ---------------------------------------------------------------- papelero (frente)
im, d = region("papelero", (40, 110, 70, 255))
for y in range(0, 256, 18):
    d.rectangle((0, y, 255, y + 8), fill=(30, 90, 55, 255))
d.rounded_rectangle((70, 90, 186, 150), 10, fill=(240, 240, 235, 255))
text_c(d, (70, 90, 186, 150), "BASURA", font(FC, 26), (30, 90, 55, 255))
put("papelero", grime(im, 0.2, 8))

# ---------------------------------------------------------------- franja del paradero (nombre de la parada)
im, d = region("par_head", (36, 96, 70, 255))
d.rectangle((0, 0, 1023, 127), outline=(220, 225, 220, 255), width=6)
text_c(d, (20, 0, 760, 128), "PC 1234  ·  PASAJE LOS AROMOS", font(FC, 58), (255, 255, 255, 255))
for k, (num, col) in enumerate((("405", (220, 40, 40)), ("426", (30, 90, 200)), ("I09", (240, 150, 20)))):
    x0 = 780 + k * 80
    d.rectangle((x0, 28, x0 + 70, 100), fill=col + (255,))
    text_c(d, (x0, 28, x0 + 70, 100), num, font(FC, 30), (255, 255, 255, 255))
# un rayado discreto
d.text((40, 92), "los pibes 2026", font=font(FS, 26), fill=(20, 20, 20, 190))
put("par_head", grime(im, 0.25, 9))

# ---------------------------------------------------------------- panel de afiches del paradero (capas de avisos)
im, d = region("par_ad", (200, 200, 195, 255))
rnd = random.Random(21)
avisos = [("FLETES", "Mudanzas\nchicas y grandes\n9 8765 4321", (255, 235, 70)),
          ("CLASES", "Matemáticas\ny física\nPSU / PAES", (255, 255, 255)),
          ("VIAJES", "a la playa\nsábados\nsale 8:00", (120, 200, 255)),
          ("CIRCO", "Gran Circo\nLos Hermanos\nPlaza 5", (255, 120, 120)),
          ("SE ARRIENDA", "pieza\ncon baño\nvalor conversable", (180, 240, 170)),
          ("GASFITER", "24 horas\nurgencias\nbarato", (255, 190, 90))]
for k in range(16):
    t1, t2, bg = rnd.choice(avisos)
    x0, y0 = rnd.randint(-40, 360), rnd.randint(-40, 640)
    ww, hh = rnd.randint(150, 240), rnd.randint(170, 260)
    p = Image.new("RGBA", (ww, hh), bg + (255,))
    pd = ImageDraw.Draw(p)
    text_c(pd, (0, 6, ww, 56), t1, font(FC, 34), (20, 20, 20, 255))
    for j, ln in enumerate(t2.split("\n")):
        text_c(pd, (0, 62 + j * 34, ww, 92 + j * 34), ln, font(FB, 20), (40, 40, 40, 255))
    if rnd.random() < 0.5:  # aviso rasgado
        for _ in range(4):
            rx = rnd.randint(0, ww)
            pd.polygon([(rx, hh), (rx + 30, hh - rnd.randint(20, 70)), (rx + 60, hh)], fill=(0, 0, 0, 0))
    p = p.rotate(rnd.uniform(-6, 6), expand=True)
    im.alpha_composite(p, (max(0, x0), max(0, y0)))
d.rectangle((0, 0, 511, 767), outline=(60, 70, 64, 255), width=10)
put("par_ad", grime(im, 0.2, 22))

# ---------------------------------------------------------------- mural pintado en el costado del minimarket
im, d = region("mural", (236, 222, 196, 255))
d.rectangle((0, 0, 1023, 511), fill=(244, 226, 190, 255))
d.rectangle((0, 380, 1023, 511), fill=(196, 40, 40, 255))
d.rectangle((40, 40, 984, 340), fill=(196, 40, 40, 255))
d.rectangle((54, 54, 970, 326), fill=(250, 205, 40, 255))
text_c(d, (54, 64, 970, 200), "DON LUCHO", font(FS, 120), (150, 20, 20, 255))
text_c(d, (54, 200, 970, 300), "ABARROTES · BOTILLERÍA · VERDURAS", font(FB, 44), (40, 30, 20, 255))
text_c(d, (0, 395, 1024, 500), "ABIERTO TODOS LOS DÍAS  8:00 – 23:00", font(FB, 44), (255, 246, 225, 255))
put("mural", grime(im, 0.35, 23))

# ---------------------------------------------------------------- tapa de alcantarilla (con alfa) y rejilla
im, d = region("manhole")
d.ellipse((6, 6, 250, 250), fill=(55, 55, 58, 255))
d.ellipse((20, 20, 236, 236), fill=(78, 76, 74, 255))
for k in range(-5, 6):
    d.line((128 + k * 18, 30, 128 + k * 18, 226), fill=(60, 58, 56, 255), width=5)
for k in range(-5, 6):
    d.line((30, 128 + k * 18, 226, 128 + k * 18), fill=(60, 58, 56, 255), width=5)
d.ellipse((96, 96, 160, 160), fill=(78, 76, 74, 255))
text_c(d, (96, 96, 160, 160), "AP", font(FB, 26), (50, 48, 46, 255))
put("manhole", im)
im, d = region("grate", (35, 35, 36, 255))
for x in range(8, 256, 20):
    d.rectangle((x, 8, x + 10, 120), fill=(12, 12, 12, 255))
d.rectangle((0, 0, 255, 127), outline=(80, 78, 74, 255), width=8)
put("grate", im)

# ---------------------------------------------------------------- frente del mesón
im, d = region("counter", (150, 105, 70, 255))
for y in range(0, 256, 32):
    d.line((0, y, 512, y), fill=(120, 82, 54, 255), width=3)
d.rectangle((0, 0, 511, 30), fill=(210, 210, 205, 255))
d.rectangle((150, 70, 362, 190), fill=(250, 250, 240, 255))
text_c(d, (150, 70, 362, 130), "NO SE FÍA", font(FC, 36), (200, 20, 20, 255))
text_c(d, (150, 130, 362, 190), "hoy, mañana sí", font(FB, 22), (30, 30, 30, 255))
put("counter", grime(im, 0.15, 24))


# ---------------------------------------------------------------- bloque de vivienda social: ventana con reja y puerta
im, d = region("bloque_win", (0, 0, 0, 0))
d.rectangle((40, 60, 472, 452), fill=(70, 80, 90, 255))           # vidrio oscuro
d.rectangle((40, 60, 472, 452), outline=(235, 235, 230, 255), width=14)
d.line((256, 60, 256, 452), fill=(235, 235, 230, 255), width=10)
d.rectangle((60, 80, 240, 300), fill=(180, 120, 140, 255))         # cortina
d.rectangle((272, 80, 452, 260), fill=(220, 210, 180, 255))
for x in range(40, 480, 36):                                       # protección negra
    d.line((x, 40, x, 470), fill=(20, 20, 22, 255), width=7)
d.line((30, 40, 482, 40), fill=(20, 20, 22, 255), width=9)
d.line((30, 470, 482, 470), fill=(20, 20, 22, 255), width=9)
d.line((30, 255, 482, 255), fill=(20, 20, 22, 255), width=6)
d.rectangle((24, 470, 488, 500), fill=(210, 205, 195, 255))         # alféizar
put("bloque_win", im)
im, d = region("bloque_door", (0, 0, 0, 0))
d.rectangle((20, 40, 236, 512), fill=(110, 60, 40, 255))
d.rectangle((20, 40, 236, 512), outline=(30, 30, 30, 255), width=10)
for y in range(80, 500, 40):
    d.line((20, y, 236, y), fill=(25, 25, 25, 255), width=5)
for x in range(40, 236, 32):
    d.line((x, 40, x, 512), fill=(25, 25, 25, 255), width=6)
put("bloque_door", im)

# ---------------------------------------------------------------- pizarra del caballete (tiza sobre pizarra negra)
im, d = region("pizarra", (32, 36, 34, 255))
d.rectangle((0, 0, 511, 639), outline=(150, 105, 60, 255), width=22)
text_c(d, (30, 30, 482, 120), "DON LUCHO", font(FS, 64), (250, 220, 90, 255))
items = [("Pan amasado", "$1.990 kg"), ("Hallullas", "$1.790 kg"), ("Marraqueta", "$1.690 kg"),
         ("Huevos x 30", "$6.500"), ("Bebida 3 lt", "$2.300"), ("Helados", "$600")]
for k, (a, b) in enumerate(items):
    y = 150 + k * 70
    d.text((50, y), a, font=font(FB, 34), fill=(245, 245, 240, 255))
    bb = d.textbbox((0, 0), b, font=font(FB, 34))
    d.text((462 - bb[2], y), b, font=font(FB, 34), fill=(255, 190, 200, 255))
text_c(d, (30, 570, 482, 620), "¡hay cambio!", font(FS, 34), (160, 230, 255, 255))
put("pizarra", grime(im, 0.15, 30).filter(ImageFilter.GaussianBlur(0.6)))

os.makedirs(OUT, exist_ok=True)
img.save(os.path.join(OUT, "calle_extras.png"))
print("EXTRAS_OK", os.path.join(OUT, "calle_extras.png"))

"""Texturas del escenario de EL 25 (originales, generadas por código).

Uso: python3 gen_env_textures.py <carpeta_salida>
"""
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "out")
OUT.mkdir(parents=True, exist_ok=True)
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def F(size):
    return ImageFont.truetype(BOLD, size)


def noise(w, h, amp, seed, blur):
    rnd = random.Random(seed)
    small = Image.new("L", (max(1, w // 4), max(1, h // 4)))
    small.putdata([128 + int(rnd.uniform(-amp, amp)) for _ in range(small.width * small.height)])
    big = small.resize((w, h), Image.BILINEAR).filter(ImageFilter.GaussianBlur(blur))
    fine = Image.new("L", (w, h))
    fine.putdata([128 + int(rnd.uniform(-amp * 0.5, amp * 0.5)) for _ in range(w * h)])
    return ImageChops.add(big, fine, scale=2.0, offset=0)


def shade(img, n, strength=1.0):
    """Aplica una capa de ruido L centrada en 128 a una imagen RGB."""
    base = img.convert("RGB")
    lut = [max(0, min(255, int(128 + (i - 128) * strength))) for i in range(256)]
    n = n.point(lut)
    return ImageChops.overlay(base, Image.merge("RGB", (n, n, n)))


def cracks(d, w, h, seed, n, col, width=2):
    rnd = random.Random(seed)
    for _ in range(n):
        x, y = rnd.uniform(0, w), rnd.uniform(0, h)
        a = rnd.uniform(0, math.tau)
        for _ in range(rnd.randint(6, 16)):
            a += rnd.uniform(-0.7, 0.7)
            l = rnd.uniform(8, 30)
            nx, ny = x + math.cos(a) * l, y + math.sin(a) * l
            d.line([x, y, nx, ny], fill=col, width=width)
            x, y = nx, ny


def stains(img, seed, n, col, alpha, rmin, rmax):
    rnd = random.Random(seed)
    lay = Image.new("L", img.size, 0)
    d = ImageDraw.Draw(lay)
    for _ in range(n):
        x, y = rnd.uniform(0, img.width), rnd.uniform(0, img.height)
        r = rnd.uniform(rmin, rmax)
        d.ellipse([x - r, y - r * rnd.uniform(0.5, 1), x + r, y + r * rnd.uniform(0.5, 1)], fill=alpha)
    lay = lay.filter(ImageFilter.GaussianBlur(rmin * 0.6))
    return Image.composite(Image.new("RGB", img.size, col), img, lay)


# ------------------------------------------------------------ cancha (20 x 13 m -> 1024 x 666)
def court():
    W, H = 1024, 666
    ppm = W / 20.0
    img = Image.new("RGB", (W, H), (150, 152, 150))
    img = shade(img, noise(W, H, 40, 1, 3), 0.8)
    img = stains(img, 2, 40, (110, 112, 112), 110, 10, 45)  # manchas de humedad
    img = stains(img, 3, 12, (170, 168, 160), 90, 20, 60)  # parches gastados
    d = ImageDraw.Draw(img)
    # juntas de dilatación del cemento cada 4 m
    for k in range(1, 5):
        d.line([k * 4 * ppm, 0, k * 4 * ppm, H], fill=(115, 116, 116), width=2)
    for k in range(1, 4):
        d.line([0, k * 3.25 * ppm, W, k * 3.25 * ppm], fill=(115, 116, 116), width=2)
    cracks(d, W, H, 4, 22, (88, 88, 90), 2)
    # líneas pintadas (blanco gastado) en una capa aparte para "desgastarlas"
    lines = Image.new("L", (W, H), 0)
    ld = ImageDraw.Draw(lines)
    lw = int(0.08 * ppm)
    m = int(0.4 * ppm)
    ld.rectangle([m, m, W - m, H - m], outline=255, width=lw)
    gx = W - m  # línea de fondo del arco (+X)
    cy = H / 2
    r = 4.0 * ppm  # área tipo futsal
    ld.arc([gx - r, cy - r - 0.8 * ppm, gx + r, cy + r - 0.8 * ppm], 90, 180, fill=255, width=lw)
    ld.arc([gx - r, cy - r + 0.8 * ppm, gx + r, cy + r + 0.8 * ppm], 180, 270, fill=255, width=lw)
    ld.line([gx - r, cy - 0.8 * ppm, gx - r, cy + 0.8 * ppm], fill=255, width=lw)
    s = 6.0 * ppm
    ld.ellipse([gx - s - 6, cy - 6, gx - s + 6, cy + 6], fill=255)  # punto penal
    # media cancha (el resto de la cancha "continúa" bajo la reja del fondo)
    ld.line([m, 0, m, H], fill=255, width=lw)
    ld.arc([m - 3 * ppm, cy - 3 * ppm, m + 3 * ppm, cy + 3 * ppm], 270, 90, fill=255, width=lw)
    wear = noise(W, H, 90, 5, 1.2).point(lambda v: 255 if v > 112 else 70)
    lines = ImageChops.multiply(lines, wear)
    img = Image.composite(Image.new("RGB", (W, H), (226, 224, 214)), img, lines)
    # marcas de pelotazos
    rnd = random.Random(6)
    d = ImageDraw.Draw(img)
    for _ in range(30):
        x, y = rnd.uniform(W * 0.55, W), rnd.uniform(0, H)
        d.ellipse([x - 5, y - 5, x + 5, y + 5], outline=(120, 120, 118), width=2)
    img.save(OUT / "court.png")


def asphalt():
    W = H = 512
    img = Image.new("RGB", (W, H), (70, 70, 74))
    img = shade(img, noise(W, H, 60, 11, 0.6), 1.0)
    img = stains(img, 12, 25, (52, 52, 56), 120, 8, 40)
    d = ImageDraw.Draw(img)
    cracks(d, W, H, 13, 10, (40, 40, 42), 2)
    img.save(OUT / "asphalt.png")


def brick(name, base, mortar, seed):
    W, H = 512, 512
    img = Image.new("RGB", (W, H), mortar)
    d = ImageDraw.Draw(img)
    rnd = random.Random(seed)
    bw, bh = 64, 24
    for row in range(H // bh + 1):
        off = (row % 2) * bw // 2
        for col in range(-1, W // bw + 1):
            x, y = col * bw + off, row * bh
            v = rnd.randint(-22, 22)
            c = tuple(max(0, min(255, a + v)) for a in base)
            d.rectangle([x + 2, y + 2, x + bw - 2, y + bh - 2], fill=c)
    img = shade(img, noise(W, H, 40, seed + 1, 1), 0.7)
    img = stains(img, seed + 2, 10, (60, 60, 55), 80, 30, 90)
    img.save(OUT / f"{name}.png")


def plaster(name, base, seed):
    W, H = 512, 512
    img = Image.new("RGB", (W, H), base)
    img = shade(img, noise(W, H, 45, seed, 2), 0.7)
    img = stains(img, seed + 1, 8, tuple(int(c * 0.7) for c in base), 120, 30, 100)
    # revoque caído que deja ver ladrillo
    rnd = random.Random(seed + 2)
    d = ImageDraw.Draw(img)
    for _ in range(4):
        x, y = rnd.uniform(0, W), rnd.uniform(0, H)
        pts = [(x + math.cos(a) * rnd.uniform(15, 45), y + math.sin(a) * rnd.uniform(10, 30))
               for a in [k / 9 * math.tau for k in range(9)]]
        d.polygon(pts, fill=(150, 80, 60))
    # chorreado de suciedad desde arriba
    for _ in range(40):
        x = rnd.uniform(0, W)
        d.line([x, 0, x + rnd.uniform(-3, 3), rnd.uniform(40, 180)], fill=tuple(int(c * 0.8) for c in base), width=2)
    img = img.filter(ImageFilter.GaussianBlur(0.5))
    img.save(OUT / f"{name}.png")


def chainlink():
    W = H = 128
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = (170, 172, 168, 255)
    step = 32
    for k in range(-H, W + H, step):
        d.line([k, 0, k + H, H], fill=c, width=3)
        d.line([k, H, k + H, 0], fill=c, width=3)
    img.save(OUT / "chainlink.png")


def net():
    W = H = 128
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = (235, 235, 230, 255)
    for k in range(0, W, 16):
        d.line([k, 0, k, H], fill=c, width=2)
        d.line([0, k, W, k], fill=c, width=2)
    img.save(OUT / "net.png")


def facade(name, wall, window, frame, seed, floors=4, cols=5, shop=True):
    W, H = 512, 512
    img = Image.new("RGB", (W, H), wall)
    img = shade(img, noise(W, H, 40, seed, 2), 0.6)
    img = stains(img, seed + 1, 8, tuple(int(c * 0.72) for c in wall), 110, 20, 70)
    d = ImageDraw.Draw(img)
    rnd = random.Random(seed)
    fh = H / floors
    cw = W / cols
    for f in range(floors):
        y0 = f * fh
        if shop and f == floors - 1:
            # planta baja: cortina metálica de un almacén
            d.rectangle([cw * 0.4, y0 + fh * 0.25, W - cw * 0.4, H], fill=(120, 124, 128))
            for yy in range(int(y0 + fh * 0.25), H, 6):
                d.line([cw * 0.4, yy, W - cw * 0.4, yy], fill=(95, 98, 102), width=2)
            d.rectangle([cw * 0.4, y0 + fh * 0.05, W - cw * 0.4, y0 + fh * 0.22], fill=frame)
            d.text((W / 2, y0 + fh * 0.135), "ALMACÉN LA ESQUINA", font=F(22), fill=(250, 240, 210), anchor="mm")
            continue
        for c in range(cols):
            x0 = c * cw
            lit = rnd.random() < 0.35
            wc = (250, 210, 130) if lit else window
            d.rectangle([x0 + cw * 0.22, y0 + fh * 0.2, x0 + cw * 0.78, y0 + fh * 0.75], fill=frame)
            d.rectangle([x0 + cw * 0.27, y0 + fh * 0.25, x0 + cw * 0.73, y0 + fh * 0.70], fill=wc)
            d.line([x0 + cw * 0.5, y0 + fh * 0.25, x0 + cw * 0.5, y0 + fh * 0.70], fill=frame, width=3)
            if rnd.random() < 0.3:  # reja de protección
                for xx in range(int(x0 + cw * 0.27), int(x0 + cw * 0.73), 7):
                    d.line([xx, y0 + fh * 0.25, xx, y0 + fh * 0.70], fill=(40, 40, 40), width=2)
            if rnd.random() < 0.25:  # ropa colgada
                d.line([x0 + cw * 0.15, y0 + fh * 0.85, x0 + cw * 0.85, y0 + fh * 0.85], fill=(30, 30, 30), width=1)
                for k in range(3):
                    cx = x0 + cw * (0.25 + 0.22 * k)
                    col = rnd.choice([(200, 40, 40), (40, 90, 200), (240, 240, 240), (240, 200, 40)])
                    d.rectangle([cx - 8, y0 + fh * 0.85, cx + 8, y0 + fh * 0.97], fill=col)
            if rnd.random() < 0.3:  # aire acondicionado
                d.rectangle([x0 + cw * 0.3, y0 + fh * 0.76, x0 + cw * 0.6, y0 + fh * 0.9], fill=(215, 215, 210))
    img.save(OUT / f"{name}.png")


# ------------------------------------------------------------ grafitis (RGBA)
def bubble_text(txt, size, fill_top, fill_bot, outline, glow, seed, w, h):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    f = F(size)
    mask = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mask)
    # letras un poco inclinadas y desordenadas (estilo bombing)
    rnd = random.Random(seed)
    x = w * 0.06
    letters = []
    for ch in txt:
        bb = md.textbbox((0, 0), ch, font=f)
        lw = bb[2] - bb[0]
        y = h / 2 - (bb[3] - bb[1]) / 2 - bb[1] + rnd.uniform(-size * 0.08, size * 0.08)
        letters.append((ch, x, y))
        x += lw * 0.86
    big = Image.new("L", (w, h), 0)
    bd = ImageDraw.Draw(big)
    for ch, lx, ly in letters:
        bd.text((lx, ly), ch, font=f, fill=255, stroke_width=int(size * 0.14), stroke_fill=255)
    for ch, lx, ly in letters:
        md.text((lx, ly), ch, font=f, fill=255, stroke_width=int(size * 0.06), stroke_fill=255)
    # degradado de relleno
    grad = Image.new("RGBA", (w, h))
    gd = ImageDraw.Draw(grad)
    for yy in range(h):
        t = yy / h
        c = tuple(int(a + (b - a) * t) for a, b in zip(fill_top, fill_bot))
        gd.line([0, yy, w, yy], fill=c + (255,))
    # contorno exterior grueso, sombra 3D desplazada y brillo
    shadow = big.transform(big.size, Image.AFFINE, (1, 0, -size * 0.07, 0, 1, -size * 0.07))
    img.paste(Image.new("RGBA", (w, h), (20, 20, 25, 255)), (0, 0), shadow)
    img.paste(Image.new("RGBA", (w, h), outline + (255,)), (0, 0), big)
    img.paste(grad, (0, 0), mask)
    hl = Image.new("L", (w, h), 0)
    hd = ImageDraw.Draw(hl)
    for ch, lx, ly in letters:
        hd.text((lx + size * 0.03, ly - size * 0.04), ch, font=F(int(size * 0.94)), fill=0)
    # puntos de brillo
    d = ImageDraw.Draw(img)
    for ch, lx, ly in letters:
        d.ellipse([lx + size * 0.12, ly + size * 0.25, lx + size * 0.2, ly + size * 0.33], fill=(255, 255, 255, 230))
    # chorreados de pintura
    for _ in range(int(len(txt) * 2.5)):
        xx = rnd.uniform(w * 0.1, x)
        yy0 = h / 2 + size * 0.35
        d.line([xx, yy0, xx, yy0 + rnd.uniform(10, size * 0.6)], fill=fill_bot + (255,), width=rnd.randint(3, 6))
    # resplandor de fondo
    if glow:
        g = big.filter(ImageFilter.GaussianBlur(size * 0.18)).point(lambda v: int(v * 0.7))
        back = Image.new("RGBA", (w, h), glow + (0,))
        back.putalpha(g)
        img = Image.alpha_composite(back, img)
    return img


def tags(seed, w, h):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rnd = random.Random(seed)
    words = ["KRU", "NEO", "VILLA", "LOKO", "ZETA", "PIBE", "RAYO", "MOSKA"]
    for _ in range(9):
        wd = rnd.choice(words)
        x, y = rnd.uniform(0, w * 0.8), rnd.uniform(0, h * 0.8)
        col = rnd.choice([(20, 20, 20), (230, 40, 40), (40, 90, 220), (250, 250, 250), (30, 170, 80)])
        sz = rnd.randint(30, 60)
        layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        ImageDraw.Draw(layer).text((x, y), wd, font=F(sz), fill=col + (255,))
        layer = layer.transform(layer.size, Image.AFFINE, (1, rnd.uniform(-0.4, 0.4), 0, 0, 1, 0))
        img = Image.alpha_composite(img, layer)
        d = ImageDraw.Draw(img)
        d.line([x, y + sz * 1.2, x + sz * len(wd) * 0.6, y + sz * 1.1], fill=col + (255,), width=3)
    return img


def sun_mural(w, h):
    """Mural original: un sol de 25 rayos con una pelota al centro."""
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = w / 2, h / 2
    d.ellipse([cx - h * 0.48, cy - h * 0.48, cx + h * 0.48, cy + h * 0.48], fill=(30, 40, 110, 255))
    for k in range(25):
        a = k / 25 * math.tau
        r0, r1 = h * 0.18, h * 0.44
        col = (250, 200, 40, 255) if k % 2 == 0 else (240, 110, 30, 255)
        d.polygon([(cx + math.cos(a - 0.07) * r0, cy + math.sin(a - 0.07) * r0),
                   (cx + math.cos(a) * r1, cy + math.sin(a) * r1),
                   (cx + math.cos(a + 0.07) * r0, cy + math.sin(a + 0.07) * r0)], fill=col)
    d.ellipse([cx - h * 0.17, cy - h * 0.17, cx + h * 0.17, cy + h * 0.17], fill=(250, 250, 245, 255),
              outline=(20, 20, 20, 255), width=5)
    for k in range(5):  # parches de la pelota
        a = k / 5 * math.tau - math.pi / 2
        px, py = cx + math.cos(a) * h * 0.1, cy + math.sin(a) * h * 0.1
        d.regular_polygon((px, py, h * 0.035), 5, fill=(20, 20, 20, 255))
    d.regular_polygon((cx, cy, h * 0.045), 5, rotation=36, fill=(20, 20, 20, 255))
    return img


court()
asphalt()
brick("brick_red", (150, 70, 52), (120, 112, 100), 20)
brick("brick_dark", (96, 64, 56), (90, 86, 80), 21)
plaster("plaster_yellow", (222, 186, 90), 30)
plaster("plaster_teal", (70, 150, 150), 31)
plaster("plaster_pink", (210, 120, 130), 32)
chainlink()
net()
facade("facade_a", (200, 120, 70), (40, 52, 66), (235, 230, 220), 40)
facade("facade_b", (90, 140, 190), (38, 46, 58), (240, 240, 235), 41, floors=5, cols=4)
facade("facade_c", (230, 210, 170), (45, 50, 60), (120, 60, 40), 42, floors=3, cols=4)
bubble_text("EL25", 190, (255, 220, 40), (240, 60, 30), (20, 20, 20), (60, 200, 255), 1, 1024, 400).save(OUT / "graffiti_el25.png")
bubble_text("BARRIO", 150, (90, 230, 120), (20, 120, 200), (250, 250, 250), (250, 60, 160), 2, 1024, 320).save(OUT / "graffiti_barrio.png")
tags(3, 512, 256).save(OUT / "graffiti_tags.png")
sun_mural(512, 512).save(OUT / "mural_sun.png")
print("ok", len(list(OUT.iterdir())))

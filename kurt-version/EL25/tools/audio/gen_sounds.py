"""EL 25 — Sonidos del juego, sintetizados por código (v0.16.2, primera pasada de sonido).

Uso:  python3 tools/audio/gen_sounds.py assets/audio

Todo se arma con numpy/scipy a partir de ruido y ondas (no hay grabaciones de terceros): pelota, rejas, red,
pito, bocina, autos, aplausos, menú y los ambientes de cada cancha (barrio, noche, calle, Valparaíso: mar,
gaviotas, campana y motor del ascensor, sirena de barco). Son de calidad "prueba": cada archivo se puede
reemplazar más adelante por una grabación real con el MISMO nombre y el juego la usa sin tocar código.
Los ambientes (*_loop.wav) se cortan para repetirse sin salto (fundido entre el final y el comienzo).
"""
import os
import sys
import wave

import numpy as np
from scipy import signal

SR = 44100
rng = np.random.default_rng(25)
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"
os.makedirs(OUT, exist_ok=True)


def t_(dur):
    return np.arange(int(dur * SR)) / SR


def noise(dur):
    return rng.standard_normal(int(dur * SR))


def bp(x, lo, hi, order=2):
    sos = signal.butter(order, [lo, hi], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def lp(x, f, order=2):
    sos = signal.butter(order, f, btype="low", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def hp(x, f, order=2):
    sos = signal.butter(order, f, btype="high", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def env_exp(n, tau, attack=0.002):
    tt = np.arange(n) / SR
    a = np.clip(tt / max(attack, 1e-4), 0, 1)
    return a * np.exp(-tt / tau)


def sweep_sine(f0, f1, dur, tau_f):
    tt = t_(dur)
    f = f1 + (f0 - f1) * np.exp(-tt / tau_f)
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def room(x, amount=0.18, size=0.08):
    """Eco corto de patio/cancha (unos rebotes en muros), para que nada suene "seco" de estudio."""
    y = x.copy()
    for k, (d, g) in enumerate([(0.023, 0.5), (0.041, 0.38), (0.067, 0.28), (0.097, 0.2), (0.131, 0.13)]):
        dd = int(d * SR * size / 0.08)
        z = np.zeros_like(x)
        z[dd:] = x[:-dd] if dd > 0 else x
        y += amount * g * lp(z, 4000 - 500 * k)
    return y


def norm(x, peak=0.9):
    m = np.max(np.abs(x)) + 1e-9
    return x / m * peak


def fade(x, fin=0.003, fout=0.02):
    n = len(x)
    a, b = int(fin * SR), int(fout * SR)
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[n - b:] *= np.linspace(1, 0, b)
    return x


def save(name, x, peak=0.9):
    x = norm(x, peak)
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("SONIDO", name, "%.2f s" % (len(x) / SR))


def loopable(x, xf=1.5):
    """Funde el final con el comienzo: al repetirse no se nota el corte."""
    n = int(xf * SR)
    head, tail = x[:n], x[-n:]
    w = np.linspace(0, 1, n)
    mid = x[n:-n]
    blend = tail * (1 - w) + head * w
    return np.concatenate([mid, blend])


# ------------------------------------------------------------------ pelota
def kick(strength=1.0, dur=0.32):
    n = int(dur * SR)
    body = sweep_sine(170 * (0.9 + 0.2 * strength), 58, dur, 0.035) * env_exp(n, 0.07 + 0.03 * strength)
    pop = bp(noise(dur), 700, 2600) * env_exp(n, 0.012)
    click = hp(noise(dur), 3000) * env_exp(n, 0.003)
    leather = bp(noise(dur), 250, 900) * env_exp(n, 0.03)
    return fade(room(1.0 * body + 0.55 * pop + 0.25 * click + 0.4 * leather, 0.15))


save("patada", kick(1.0))
save("patada_fuerte", kick(1.6, 0.4))
save("pase", kick(0.6, 0.26), 0.7)
x = sweep_sine(130, 60, 0.25, 0.03) * env_exp(int(0.25 * SR), 0.06) + 0.35 * bp(noise(0.25), 300, 1200) * env_exp(int(0.25 * SR), 0.02)
save("cabezazo", fade(room(x)), 0.75)
n = int(0.22 * SR)
x = sweep_sine(260, 95, 0.22, 0.02) * env_exp(n, 0.045) + 0.6 * bp(noise(0.22), 900, 3500) * env_exp(n, 0.008)
save("bote", fade(room(x, 0.2)), 0.7)
n = int(0.45 * SR)
x = sweep_sine(120, 55, 0.45, 0.04) * env_exp(n, 0.09) + 0.7 * bp(noise(0.45), 400, 2200) * env_exp(n, 0.018)
save("muro", fade(room(x, 0.35, 0.12)), 0.85)
# reja de alambre: muchos "clics" metálicos que se apagan + el tubo que vibra
dur = 0.9
n = int(dur * SR)
x = np.zeros(n)
for k in range(90):
    t0 = rng.exponential(0.12)
    if t0 >= dur - 0.05:
        continue
    i = int(t0 * SR)
    m = int(0.012 * SR)
    x[i:i + m] += rng.uniform(0.3, 1.0) * np.exp(-t0 / 0.2) * bp(noise(0.012), 2500, 7000)[:m] * np.exp(-np.arange(m) / (0.002 * SR))
tt = t_(dur)
ring = sum(np.sin(2 * np.pi * f * tt + rng.uniform(0, 6)) * np.exp(-tt / d) * a
           for f, d, a in [(431, 0.35, 0.5), (1187, 0.22, 0.35), (1893, 0.15, 0.25), (2711, 0.1, 0.2)])
thud = sweep_sine(110, 60, dur, 0.03) * env_exp(n, 0.05)
save("reja", fade(1.0 * x + 0.35 * ring + 0.6 * thud), 0.8)
# red del arco
dur = 0.8
n = int(dur * SR)
sw = bp(noise(dur), 900, 5000) * env_exp(n, 0.22, 0.03)
rope = bp(noise(dur), 200, 700) * env_exp(n, 0.12, 0.01)
save("red", fade(sw + 0.6 * rope + 0.3 * kick(0.6, dur)[:n]), 0.8)
# atajada (guantes) y golpe a una persona (paredón)
n = int(0.2 * SR)
x = bp(noise(0.2), 700, 3200) * env_exp(n, 0.02) + 0.7 * sweep_sine(150, 70, 0.2, 0.02) * env_exp(n, 0.05)
save("atajada", fade(room(x)), 0.8)
n = int(0.3 * SR)
x = sweep_sine(110, 50, 0.3, 0.03) * env_exp(n, 0.08) + 0.5 * bp(noise(0.3), 300, 1500) * env_exp(n, 0.02)
save("golpe", fade(room(x)), 0.85)


# ------------------------------------------------------------------ pito, bocina, autos, aplausos
def whistle(dur):
    tt = t_(dur)
    f = 2850 + 60 * np.sin(2 * np.pi * 5 * tt)
    ph = 2 * np.pi * np.cumsum(f) / SR
    trill = 0.55 + 0.45 * np.sign(np.sin(2 * np.pi * 34 * tt)) * 0.8   # la bolita del pito
    tone = (np.sin(ph) + 0.25 * np.sin(2 * ph) + 0.08 * np.sin(3 * ph)) * trill
    air = bp(noise(dur), 2500, 6000) * 0.12
    e = np.clip(tt / 0.02, 0, 1) * np.clip((dur - tt) / 0.05, 0, 1)
    return (tone + air) * e


save("pito", fade(room(whistle(0.45), 0.25, 0.15)), 0.6)
gap = np.zeros(int(0.12 * SR))
save("pito_final", fade(room(np.concatenate([whistle(0.35), gap, whistle(0.35), gap, whistle(1.0)]), 0.25, 0.15)), 0.6)


def horn(dur):
    tt = t_(dur)
    x = signal.square(2 * np.pi * 415 * tt, 0.4) + 0.8 * signal.square(2 * np.pi * 523 * tt, 0.4)
    x = lp(x, 2200, 4)
    return x * np.clip(tt / 0.01, 0, 1) * np.clip((dur - tt) / 0.02, 0, 1)


save("bocina", fade(room(np.concatenate([horn(0.22), np.zeros(int(0.08 * SR)), horn(0.6)]), 0.2, 0.2)), 0.7)
# auto que pasa: motor (diente de sierra con armónicos) que se acerca y se aleja (efecto Doppler)
dur = 3.4
tt = t_(dur)
c = tt - dur * 0.5
dop = 1.0 - 0.12 * np.tanh(c * 2.2)
f = 62 * dop * (1 + 0.04 * np.sin(2 * np.pi * 0.7 * tt))
ph = 2 * np.pi * np.cumsum(f) / SR
eng = signal.sawtooth(ph) + 0.5 * signal.sawtooth(2 * ph) + 0.3 * np.sin(3.5 * ph)
eng = lp(eng, 900, 2) + 0.25 * bp(noise(dur), 200, 1500)
tyres = bp(noise(dur), 500, 3000) * 0.35
amp = 1.0 / (1.0 + (c * 2.4) ** 2)
save("auto_pasa", fade((eng + tyres) * amp, 0.05, 0.3), 0.85)
# aplausos y gritos lejanos del barrio (muchas palmas)
dur = 2.8
n = int(dur * SR)
x = np.zeros(n)
for k in range(520):
    t0 = rng.uniform(0, dur - 0.03)
    dens = np.exp(-t0 / 1.1)
    if rng.random() > dens:
        continue
    i = int(t0 * SR)
    m = int(0.02 * SR)
    x[i:i + m] += rng.uniform(0.3, 1) * bp(noise(0.02), rng.uniform(900, 1400), rng.uniform(2500, 5000))[:m] * np.exp(-np.arange(m) / (0.004 * SR))
cheer = bp(noise(dur), 300, 1100) * env_exp(n, 0.9, 0.15) * 0.5
save("aplausos", fade(room(x + cheer, 0.3, 0.2), 0.01, 0.4), 0.7)

# ------------------------------------------------------------------ menú
n = int(0.05 * SR)
save("ui_mover", fade(np.sin(2 * np.pi * 1450 * t_(0.05)) * env_exp(n, 0.012)), 0.35)
x = np.concatenate([np.sin(2 * np.pi * 880 * t_(0.06)) * env_exp(int(0.06 * SR), 0.03),
                    np.sin(2 * np.pi * 1320 * t_(0.12)) * env_exp(int(0.12 * SR), 0.05)])
save("ui_ok", fade(x), 0.45)


# ------------------------------------------------------------------ ambientes (loops)
def brown(dur):
    w = noise(dur)
    b = np.cumsum(w)
    b = hp(b, 20)
    return b / (np.max(np.abs(b)) + 1e-9)


# mar: olas que suben y revientan, más el siseo de la espuma
dur = 26.0
n = int(dur * SR)
tt = t_(dur)
sea = 0.6 * lp(brown(dur), 400)
swell = np.zeros(n)
t0 = 0.0
while t0 < dur:
    per = rng.uniform(5.0, 8.0)
    i = int(t0 * SR)
    m = int(per * SR)
    k = np.arange(min(m, n - i)) / SR
    e = (np.clip(k / (per * 0.55), 0, 1) ** 2) * np.exp(-np.clip(k - per * 0.55, 0, None) / 0.9)
    swell[i:i + len(k)] += e
    t0 += per
foam = bp(noise(dur), 700, 6000) * swell * 0.9
rumble = lp(noise(dur), 220) * (0.4 + swell) * 0.8
save("mar_loop", loopable(sea + foam + rumble, 2.0), 0.6)
# ciudad lejana (zumbido del plan) — también sirve para el barrio y la calle
dur = 20.0
x = 0.8 * lp(brown(dur), 250) + 0.15 * bp(noise(dur), 300, 1200) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.05 * t_(dur)))
save("ciudad_loop", loopable(x, 2.0), 0.5)
# grillos (noche)
dur = 12.0
n = int(dur * SR)
tt = t_(dur)
x = np.zeros(n)
for k in range(5):
    f = rng.uniform(4200, 5200)
    rate = rng.uniform(2.2, 3.4)
    gate = (np.sin(2 * np.pi * rate * tt + rng.uniform(0, 6)) > 0.55).astype(float)
    puls = (np.sin(2 * np.pi * 42 * tt) > 0).astype(float)
    x += np.sin(2 * np.pi * f * tt) * lp(gate * puls, 300) * rng.uniform(0.3, 1.0)
x += 0.25 * lp(brown(dur), 200)
save("grillos_loop", loopable(x, 1.5), 0.45)
# motor y cables del ascensor (mientras se mueve)
dur = 6.0
tt = t_(dur)
x = 0.7 * signal.sawtooth(2 * np.pi * 50 * tt) * 0.3 + 0.6 * np.sin(2 * np.pi * 100 * tt) * 0.4
x = lp(x, 500) + 0.3 * bp(noise(dur), 150, 900) * (0.7 + 0.3 * np.sin(2 * np.pi * 1.3 * tt))
clack = np.zeros(len(tt))
for k in range(int(dur / 0.75)):
    i = int((k * 0.75 + 0.1) * SR)
    m = int(0.05 * SR)
    clack[i:i + m] += bp(noise(0.05), 600, 3000)[:m] * np.exp(-np.arange(m) / (0.008 * SR))
save("ascensor_loop", loopable(x + 0.5 * clack, 0.6), 0.6)

# ------------------------------------------------------------------ sueltos del paisaje
# campana del ascensor (sale / llega)
dur = 2.2
tt = t_(dur)
bell = sum(a * np.sin(2 * np.pi * f * tt) * np.exp(-tt / d) for f, a, d in
           [(1046, 1.0, 0.9), (2093, 0.45, 0.5), (2637, 0.3, 0.35), (3520, 0.2, 0.2), (523, 0.3, 1.2)])
save("campana", fade(np.concatenate([bell[:int(0.35 * SR)] * 0.8, bell]), 0.002, 0.2), 0.55)


# gaviota: un grito que sube y baja, áspero, repetido 2-4 veces
def gull(seed):
    r = np.random.default_rng(seed)
    parts = []
    for k in range(r.integers(2, 5)):
        dur = r.uniform(0.25, 0.42)
        tt = t_(dur)
        u = tt / dur
        f = 900 + 1500 * np.sin(np.pi * u ** 0.7) * r.uniform(0.8, 1.1)
        ph = 2 * np.pi * np.cumsum(f) / SR
        mod = 1 + 0.6 * np.sin(2 * np.pi * 75 * tt)
        x = (np.sin(ph) + 0.6 * np.sin(2 * ph) + 0.35 * np.sin(3 * ph) + 0.2 * np.sin(4 * ph)) * mod
        x = bp(x, 700, 6000) + 0.08 * bp(noise(dur), 1500, 5000)
        e = np.sin(np.pi * u) ** 0.6
        parts += [x * e, np.zeros(int(r.uniform(0.05, 0.16) * SR))]
    return room(np.concatenate(parts), 0.25, 0.3)


save("gaviota1", fade(gull(1)), 0.5)
save("gaviota2", fade(gull(7)), 0.5)
save("gaviota3", fade(gull(13)), 0.5)
# sirena de barco (lejos)
dur = 3.6
tt = t_(dur)
x = signal.sawtooth(2 * np.pi * 98 * tt) + 0.6 * signal.sawtooth(2 * np.pi * 147 * tt)
x = lp(x, 700, 3) * np.clip(tt / 0.3, 0, 1) * np.clip((dur - tt) / 0.6, 0, 1)
save("sirena_barco", room(x, 0.5, 0.6), 0.6)
# pajaritos (de día, barrio)
parts = []
for k in range(4):
    dur = rng.uniform(0.06, 0.12)
    tt = t_(dur)
    f = rng.uniform(3000, 4200) + rng.uniform(-900, 900) * tt / dur
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * tt / dur)
    parts += [x, np.zeros(int(rng.uniform(0.05, 0.2) * SR))]
save("pajaros", fade(room(np.concatenate(parts), 0.2, 0.2)), 0.35)
# perro lejano (dos ladridos cortos)
parts = []
for k in range(2):
    dur = 0.18
    tt = t_(dur)
    f = 420 - 160 * tt / dur
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = signal.sawtooth(ph) * np.sin(np.pi * tt / dur) ** 0.5
    x = bp(x, 300, 2500) + 0.3 * bp(noise(dur), 500, 2000) * np.sin(np.pi * tt / dur)
    parts += [x, np.zeros(int(0.22 * SR))]
save("perro", fade(lp(room(np.concatenate(parts), 0.4, 0.5), 2500)), 0.4)
print("SONIDOS_OK", OUT)

# motor de auto parejo (va pegado al auto de la Calle; la distancia hace el resto)
dur = 4.0
tt = t_(dur)
f = 68 * (1 + 0.03 * np.sin(2 * np.pi * 0.5 * tt))
ph = 2 * np.pi * np.cumsum(f) / SR
eng = signal.sawtooth(ph) + 0.5 * signal.sawtooth(2 * ph) + 0.3 * np.sin(3.5 * ph)
x = lp(eng, 900, 2) + 0.3 * bp(noise(dur), 200, 1500) + 0.3 * bp(noise(dur), 500, 3000)
save("motor_loop", loopable(x, 0.5), 0.7)
print("SONIDOS_OK", OUT)

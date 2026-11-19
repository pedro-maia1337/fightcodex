"""Gera as folhas de efeito dos golpes do Cartógrafo (pixel art).

Uso (a partir de Codigo/Game):
    python -I tools/grafos/gen_fx.py

Escreve em ``assets/phases/grafos/effects/`` (uma linha de frames por
arquivo, fundo transparente; o jogo desenha com filtro "nearest"):

* ``ink_geyser.png``      — 8 frames de 48x128: a tinta borbulha no chão e
  sobe numa coluna (Mancha de Grau, Pulso em Largura).
* ``ink_splash.png``      — 6 frames de 64x64: respingo radial.
* ``shock_ring.png``      — 6 frames de 128x48: anel de choque no chão.
* ``lightning_pillar.png``— 6 frames de 40x160: pilar de raio (Serpente de
  Custo).
* ``parry_spark.png``     — 6 frames de 72x72: espada cortando o ciclone,
  rebatendo a serpente ou partindo a corrente.
* ``ink_wave.png``        — 6 frames de 48x40: onda de tinta rolando no chão
  (Pulso em Largura, Mancha de Grau).
* ``wind_tornado.png``    — 6 frames de 72x128: Ciclone em Profundidade.
* ``spark_serpent.png``   — 4 frames de 40x40: cabeça da Serpente de Custo.
* ``ink_hook.png``        — 4 frames de 40x40: gancho da Ilha à Deriva.

Determinístico (seed fixa).
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path("assets/phases/grafos/effects")
rng = np.random.default_rng(99)

INK_DARK = (26, 15, 46, 255)
INK_MID = (91, 42, 134, 255)
INK_LIGHT = (176, 140, 255, 255)
INK_SPARK = (232, 222, 255, 255)
BOLT_CORE = (255, 255, 255, 255)
BOLT_MID = (255, 243, 168, 255)
BOLT_GLOW = (255, 220, 120, 110)
RING = (95, 227, 255, 255)
RING_SOFT = (95, 227, 255, 120)


def canvas(w, h):
    return np.zeros((h, w, 4), dtype=np.uint8)


def put(img, x, y, color):
    h, w = img.shape[:2]
    x, y = int(round(x)), int(round(y))
    if 0 <= x < w and 0 <= y < h:
        if color[3] >= img[y, x, 3]:
            img[y, x] = color


def disc(img, cx, cy, r, color):
    h, w = img.shape[:2]
    y0, y1 = max(0, int(cy - r - 1)), min(h, int(cy + r + 2))
    x0, x1 = max(0, int(cx - r - 1)), min(w, int(cx + r + 2))
    for y in range(y0, y1):
        for x in range(x0, x1):
            if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r:
                put(img, x, y, color)


def sheet(frames):
    h, w = frames[0].shape[:2]
    out = np.zeros((h, w * len(frames), 4), dtype=np.uint8)
    for i, f in enumerate(frames):
        out[:, i * w:(i + 1) * w] = f
    return Image.fromarray(out, "RGBA")


def ink_geyser():
    w, h = 48, 128
    frames = []
    # Altura da coluna e largura por frame.
    heights = [6, 14, 60, 112, 124, 110, 70, 30]
    widths = [10, 14, 12, 14, 13, 11, 8, 5]
    for i, (top, half) in enumerate(zip(heights, widths)):
        img = canvas(w, h)
        cx = w / 2
        base = h - 4
        if i <= 1:
            # Bolhas no chão.
            for _ in range(6 + 4 * i):
                disc(img, cx + rng.uniform(-half, half), base - rng.uniform(0, top),
                     rng.uniform(1.5, 3.5), INK_MID)
            disc(img, cx, base, half * 0.9, INK_DARK)
        else:
            fade = i >= 5
            for y in range(int(base - top), base + 1):
                k = (base - y) / max(1, top)
                wob = np.sin(y * 0.35 + i) * 2
                width = half * (1 - 0.45 * k) + (2 if k < 0.1 else 0)
                for x in range(int(cx - width + wob), int(cx + width + wob) + 1):
                    edge = abs(x - cx - wob) / max(1, width)
                    color = INK_DARK if edge > 0.55 else INK_MID
                    if edge < 0.2 and (y + i) % 5 < 2:
                        color = INK_LIGHT
                    if fade and rng.random() < (i - 4) * 0.22:
                        continue
                    put(img, x, y, color)
            # Coroa no topo e gotas soltas.
            crown_y = base - top
            for _ in range(8 + 2 * i):
                a = rng.uniform(np.pi, 2 * np.pi)
                r = rng.uniform(2, 8 + i * 1.5)
                disc(img, cx + np.cos(a) * r, crown_y + np.sin(a) * r * 0.6,
                     rng.uniform(1, 2.6), INK_MID if rng.random() < 0.6 else INK_LIGHT)
            for _ in range(4):
                put(img, cx + rng.uniform(-half, half), crown_y + rng.uniform(-4, 30), INK_SPARK)
            disc(img, cx, base, half * 1.1, INK_DARK)
        frames.append(img)
    return sheet(frames)


def ink_splash():
    s = 64
    frames = []
    drops = [(rng.uniform(0, 2 * np.pi), rng.uniform(0.6, 1.0), rng.uniform(1.5, 3.5))
             for _ in range(16)]
    for i in range(6):
        img = canvas(s, s)
        t = (i + 1) / 6
        cx = cy = s / 2
        if i < 3:
            disc(img, cx, cy, 10 * (1 - t * 0.5), INK_DARK)
            disc(img, cx - 2, cy - 2, 4 * (1 - t), INK_LIGHT)
        for a, speed, size in drops:
            r = 6 + 24 * t * speed
            size_now = size * (1.2 - t)
            if size_now <= 0.4:
                continue
            color = INK_MID if (a * 10) % 2 < 1 else INK_DARK
            disc(img, cx + np.cos(a) * r, cy + np.sin(a) * r, size_now, color)
            if i < 4:
                put(img, cx + np.cos(a) * (r - 3), cy + np.sin(a) * (r - 3), INK_LIGHT)
        frames.append(img)
    return sheet(frames)


def shock_ring():
    w, h = 128, 48
    frames = []
    for i in range(6):
        img = canvas(w, h)
        t = (i + 1) / 6
        rx, ry = 10 + 52 * t, 4 + 18 * t
        thickness = 3.2 * (1 - t) + 1
        for y in range(h):
            for x in range(w):
                dx, dy = (x + 0.5 - w / 2) / rx, (y + 0.5 - h / 2) / ry
                d = np.sqrt(dx * dx + dy * dy)
                band = abs(d - 1) * min(rx, ry)
                if band < thickness:
                    img[y, x] = RING if band < thickness * 0.45 else RING_SOFT
        frames.append(img)
    return sheet(frames)


def lightning_pillar():
    w, h = 40, 160
    frames = []
    for i in range(6):
        img = canvas(w, h)
        cx = w / 2
        strength = [0.5, 1.0, 1.0, 0.85, 0.55, 0.25][i]
        x = cx
        points = []
        for y in range(0, h, 8):
            x = np.clip(x + rng.uniform(-5, 5), 8, w - 8)
            points.append((x, y))
        points.append((cx, h - 1))
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            for k in range(9):
                f = k / 8
                px, py = x0 + (x1 - x0) * f, y0 + (y1 - y0) * f
                if strength > 0.4:
                    disc(img, px, py, 4.5 * strength, BOLT_GLOW)
                disc(img, px, py, 1.8 * strength + 0.5, BOLT_MID)
                put(img, px, py, BOLT_CORE)
        # Clarão no chão.
        if i in (1, 2, 3):
            disc(img, cx, h - 4, 9 * strength, BOLT_MID)
            disc(img, cx, h - 4, 4 * strength, BOLT_CORE)
        frames.append(img)
    return sheet(frames)


def parry_spark():
    """Choque da espada (ciclone cortado, serpente rebatida, corrente
    partida): estrela dourada e faíscas de tinta (6 frames de 72x72)."""
    s = 72
    gold = (255, 224, 102, 255)
    white = (255, 255, 255, 255)
    frames = []
    rays = [(a, rng.uniform(0.7, 1.0)) for a in np.linspace(0, 2 * np.pi, 10, endpoint=False)]
    for i in range(6):
        img = canvas(s, s)
        t = (i + 1) / 6
        cx = cy = s / 2
        for a, length in rays:
            reach = (6 + 28 * t) * length
            start = reach * 0.35 if i > 1 else 0
            for k in range(int(start), int(reach)):
                x, y = cx + np.cos(a) * k, cy + np.sin(a) * k
                put(img, x, y, white if k < reach * 0.6 and i < 3 else gold)
        if i < 3:
            disc(img, cx, cy, 9 - 2.5 * i, white)
            disc(img, cx, cy, 5 - 1.5 * i, gold)
        for a, _ in rays[::2]:
            r = 10 + 26 * t
            disc(img, cx + np.cos(a + 0.3) * r, cy + np.sin(a + 0.3) * r,
                 2.4 * (1.1 - t), INK_MID)
        frames.append(img)
    return sheet(frames)


def ring(img, cx, cy, r, width, color):
    h, w = img.shape[:2]
    for y in range(max(0, int(cy - r - 2)), min(h, int(cy + r + 3))):
        for x in range(max(0, int(cx - r - 2)), min(w, int(cx + r + 3))):
            d = np.hypot(x + 0.5 - cx, y + 0.5 - cy)
            if abs(d - r) <= width / 2:
                put(img, x, y, color)


GOLD = (255, 224, 102, 255)
WHITE = (255, 255, 255, 255)



def ink_shard():
    """Estilhaço de tinta: estrela de quatro pontas girando, com brilho
    violeta (4 frames de 32x32, loop de um quarto de volta). É o projétil
    do Leque em Largura, da Mancha de Grau e dos pousos do mergulho."""
    s = 32
    glow = (176, 140, 255, 90)
    frames = []
    for i in range(4):
        img = canvas(s, s)
        cx = cy = s / 2
        disc(img, cx, cy, 11, glow)
        base = i * np.pi / 8
        for k in range(4):
            a = base + k * np.pi / 2
            for r in range(0, 14):
                width = 3.2 * (1 - r / 14) + 0.4
                x, y = cx + np.cos(a) * r, cy + np.sin(a) * r
                disc(img, x, y, width, INK_DARK if r > 4 else INK_MID)
                if 2 < r < 11:
                    put(img, cx + np.cos(a + 0.12) * r, cy + np.sin(a + 0.12) * r, INK_LIGHT)
        disc(img, cx, cy, 4, INK_MID)
        disc(img, cx - 1, cy - 1, 2, INK_SPARK)
        frames.append(img)
    return sheet(frames)


def storm_bomb():
    """Bomba de tempestade do Bombardeio de Custo: nuvem escura redonda com
    raios crepitando em volta (4 frames de 40x40, loop)."""
    s = 40
    cloud = (42, 36, 64, 255)
    cloud_light = (88, 78, 120, 255)
    frames = []
    for i in range(4):
        img = canvas(s, s)
        cx = cy = s / 2
        disc(img, cx, cy, 15, BOLT_GLOW)
        for k in range(7):
            a = k / 7 * 2 * np.pi + i * 0.3
            disc(img, cx + np.cos(a) * 7, cy + np.sin(a) * 6, 7.5, cloud)
        disc(img, cx, cy, 9, cloud)
        for k in range(4):
            a = k / 4 * 2 * np.pi + i * 0.5
            disc(img, cx + np.cos(a) * 5 - 2, cy + np.sin(a) * 4 - 3, 3, cloud_light)
        # Raios saindo da nuvem.
        for k in range(3):
            a = rng.uniform(0, 2 * np.pi)
            x, y = cx + np.cos(a) * 9, cy + np.sin(a) * 9
            for _ in range(4):
                nx = x + np.cos(a) * 3 + rng.uniform(-2, 2)
                ny = y + np.sin(a) * 3 + rng.uniform(-2, 2)
                for f in np.linspace(0, 1, 5):
                    put(img, x + (nx - x) * f, y + (ny - y) * f, BOLT_CORE if f > 0.5 else BOLT_MID)
                x, y = nx, ny
        frames.append(img)
    return sheet(frames)


def dive_impact():
    """Pouso do mergulho: duas meias-luas de tinta e poeira abrindo para os
    lados a partir do chão (6 frames de 160x64; a base é a linha de baixo)."""
    w, h = 160, 64
    base = h - 3
    dust = (214, 196, 170, 255)
    dust_soft = (214, 196, 170, 140)
    frames = []
    drops = [(rng.uniform(0.15, 1.0), rng.uniform(0.3, 1.0), rng.choice([-1, 1]))
             for _ in range(18)]
    for i in range(6):
        img = canvas(w, h)
        t = (i + 1) / 6
        cx = w / 2
        # Meias-luas: um arco de tinta subindo de cada lado.
        for side in (-1, 1):
            reach = 14 + 62 * t
            height = 34 * np.sin(np.pi * min(1, t * 1.3)) + 4
            for k in range(40):
                f = k / 39
                x = cx + side * (6 + reach * f)
                y = base - np.sin(f * np.pi) * height
                size = (6.0 - 3.5 * f) * (1.2 - t)
                if size > 0.4:
                    disc(img, x, y, size, INK_MID if f < 0.7 else INK_DARK)
                    if k % 4 == 0:
                        put(img, x, y - size, INK_LIGHT)
        # Poeira rolando no chão.
        for k in range(10):
            x = cx + (k - 4.5) * 9 * (0.4 + t)
            r = (7 - abs(k - 4.5) * 0.5) * (1.25 - t) + 1.5
            if r > 0.6:
                disc(img, x, base - r * 0.6, r, dust if i < 3 else dust_soft)
        # Gotas voando.
        for speed, up, side in drops:
            x = cx + side * speed * 70 * t
            y = base - up * 40 * np.sin(np.pi * t) - 2
            if i < 5:
                disc(img, x, y, 1.6 * (1.1 - t) + 0.5, INK_MID)
        # Clarão no centro.
        if i < 2:
            disc(img, cx, base - 4, 10 - 4 * i, INK_SPARK)
            disc(img, cx, base - 4, 5 - 2 * i, (255, 255, 255, 255))
        frames.append(img)
    return sheet(frames)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, make in [
        ("ink_geyser", ink_geyser),
        ("ink_splash", ink_splash),
        ("shock_ring", shock_ring),
        ("lightning_pillar", lightning_pillar),
        ("parry_spark", parry_spark),
        ("ink_shard", ink_shard),
        ("storm_bomb", storm_bomb),
        ("dive_impact", dive_impact),
    ]:
        make().save(OUT / f"{name}.png", optimize=True)
        print("fx:", name)


if __name__ == "__main__":
    main()

"""Gera as folhas de efeito dos golpes do Cartógrafo (pixel art).

Uso (a partir de Codigo/Game):
    python -I tools/grafos/gen_fx.py

Escreve em ``assets/phases/grafos/effects/`` (uma linha de frames por
arquivo, fundo transparente; o jogo desenha com filtro "nearest"):

* ``ink_geyser.png``      — 8 frames de 48x128: a tinta borbulha no chão e
  sobe numa coluna (Onda em Largura / Mergulho).
* ``ink_splash.png``      — 6 frames de 64x64: respingo radial.
* ``shock_ring.png``      — 6 frames de 128x48: anel de choque no chão.
* ``lightning_pillar.png``— 6 frames de 40x160: pilar de raio (Onda de
  Custo, Tempestade Final).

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


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, make in [
        ("ink_geyser", ink_geyser),
        ("ink_splash", ink_splash),
        ("shock_ring", shock_ring),
        ("lightning_pillar", lightning_pillar),
    ]:
        make().save(OUT / f"{name}.png", optimize=True)
        print("fx:", name)


if __name__ == "__main__":
    main()

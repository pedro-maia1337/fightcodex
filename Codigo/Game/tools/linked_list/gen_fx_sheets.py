"""Gera os spritesheets de efeito da fase linked_list (Vagoneiro).

Uso: python -I tools/linked_list/gen_fx_sheets.py <pasta assets/phases/linked_list/effects>

Pixel art desenhada direto na resolução nativa (sem anti-aliasing), na
paleta da fase. Os spritesheets de partícula têm 6 quadros numa linha só,
o formato que `ParticleSheets.animation` espera.
"""
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw

random.seed(7)

OUTLINE = (26, 18, 32, 255)
IRON_D = (52, 44, 62, 255)
IRON = (92, 82, 104, 255)
IRON_L = (150, 140, 160, 255)
LAVA_D = (150, 32, 18, 255)
LAVA = (255, 90, 31, 255)
LAVA_L = (255, 160, 60, 255)
LAVA_W = (255, 236, 160, 255)
SPARK = (255, 214, 102, 255)
TICK = (242, 162, 58, 255)
STEAM = (236, 228, 240, 255)
STEAM_S = (184, 172, 200, 255)
BRASS_D = (110, 72, 30, 255)
BRASS = (196, 140, 58, 255)
BRASS_L = (242, 200, 110, 255)
RUST_D = (60, 40, 40, 255)
RUST = (104, 72, 64, 255)
RUST_L = (150, 110, 96, 255)

BAYER4 = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def dither_keep(x, y, alpha):
    """Dissolve com dither ordenado: mantém o pixel se alpha > limiar."""
    return alpha * 16 > BAYER4[y % 4][x % 4] + 0.5


def disc(img, cx, cy, r, color, alpha=1.0):
    px = img.load()
    w, h = img.size
    for y in range(int(cy - r - 1), int(cy + r + 2)):
        for x in range(int(cx - r - 1), int(cx + r + 2)):
            if 0 <= x < w and 0 <= y < h and (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                if alpha >= 1 or dither_keep(x, y, alpha):
                    px[x, y] = color


def ring(img, cx, cy, r, thick, color, alpha=1.0):
    px = img.load()
    w, h = img.size
    for y in range(int(cy - r - 2), int(cy + r + 3)):
        for x in range(int(cx - r - 2), int(cx + r + 3)):
            if 0 <= x < w and 0 <= y < h:
                d = math.hypot(x - cx, y - cy)
                if r - thick <= d <= r and (alpha >= 1 or dither_keep(x, y, alpha)):
                    px[x, y] = color


def line(img, x0, y0, x1, y1, color, alpha=1.0):
    px = img.load()
    w, h = img.size
    n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
    for i in range(n + 1):
        t = i / max(n, 1)
        x = round(x0 + (x1 - x0) * t)
        y = round(y0 + (y1 - y0) * t)
        if 0 <= x < w and 0 <= y < h and (alpha >= 1 or dither_keep(x, y, alpha)):
            px[x, y] = color


def blob(img, cx, cy, r, alpha=1.0, hot=True):
    """Gota de lava com contorno, corpo e brilho."""
    disc(img, cx, cy, r + 1, LAVA_D, alpha)
    disc(img, cx, cy, r, LAVA, alpha)
    if r >= 2:
        disc(img, cx - r * 0.3, cy - r * 0.3, r * 0.55, LAVA_L if hot else LAVA, alpha)
    if r >= 3 and hot:
        disc(img, cx - r * 0.4, cy - r * 0.45, max(1, r * 0.22), LAVA_W, alpha)


def sheet(frames):
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.paste(f, (i * w, 0))
    return out


# ---------------------------------------------------------------------------
# 1. Respingo de lava — 6 x 64x64, base alinhada embaixo
# ---------------------------------------------------------------------------

def lava_splash():
    frames = []
    drops = [(random.uniform(-1, 1), random.uniform(0.6, 1.0), random.uniform(1.5, 3)) for _ in range(9)]
    column_h = [8, 26, 34, 24, 12, 4]
    for k in range(6):
        img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        base = 62
        fade = 1.0 if k < 4 else (0.65 if k == 4 else 0.35)
        # Coroa na superfície.
        crown_w = [10, 16, 20, 22, 22, 18][k]
        for i in range(-crown_w, crown_w + 1, 3):
            hgt = (crown_w - abs(i)) * 0.35 * (1 if k < 3 else 0.6)
            blob(img, 32 + i, base - 2 - hgt * 0.5, 2.2, fade, hot=k < 3)
        # Coluna central.
        hc = column_h[k]
        for j in range(0, hc, 4):
            r = 4.5 - j / max(hc, 1) * 2.5
            blob(img, 32 + math.sin(j * 0.4) * 1.2, base - 4 - j, r, fade, hot=k < 4)
        # Gotas em arco balístico.
        tt = (k + 1) / 6
        for dx, sp, r in drops:
            x = 32 + dx * 26 * tt
            y = base - 6 - (sp * 70 * tt - 85 * tt * tt)
            if y < base - 2:
                blob(img, x, y, r * (1 - 0.15 * k), fade, hot=k < 4)
        # Brasas.
        for _ in range(4 + k):
            x = random.randint(14, 50)
            y = random.randint(int(base - 40), base - 4)
            if dither_keep(x, y, fade):
                img.putpixel((x, y), SPARK)
        frames.append(img)
    return sheet(frames)


# ---------------------------------------------------------------------------
# 2. Elo estilhaçado — 6 x 48x48, centralizado
# ---------------------------------------------------------------------------

def half_link(img, cx, cy, angle, alpha):
    """Meio elo: arco em U de ferro com contorno."""
    pts = []
    for i in range(0, 181, 12):
        a = math.radians(i) + angle
        pts.append((cx + math.cos(a) * 7, cy + math.sin(a) * 5))
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        for ox in (-1, 0, 1, 2):
            for oy in (-1, 0, 1, 2):
                line(img, x0 + ox, y0 + oy, x1 + ox, y1 + oy, OUTLINE, alpha)
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        for ox, oy in ((0, 0), (1, 0), (0, 1), (1, 1)):
            line(img, x0 + ox, y0 + oy, x1 + ox, y1 + oy, IRON_L if oy == 0 else IRON, alpha)
    x0, y0 = pts[len(pts) // 3]
    img_px = img.load()
    if 0 <= int(x0) < 48 and 0 <= int(y0) < 48:
        img_px[int(x0), int(y0)] = IRON_L


def chain_shatter():
    frames = []
    for k in range(6):
        img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
        t = k / 5
        alpha = 1.0 if k < 4 else (0.6 if k == 4 else 0.3)
        spread = 3 + 15 * t
        drop = 10 * t * t
        half_link(img, 24 - spread, 24 + drop, math.pi * 0.5 + 2.2 * t, alpha)
        half_link(img, 24 + spread, 24 + drop * 1.2, -math.pi * 0.5 - 2.6 * t, alpha)
        # Flash do rompimento.
        if k == 0:
            disc(img, 24, 24, 5, LAVA_W)
            disc(img, 24, 24, 3, (255, 255, 255, 255))
        elif k == 1:
            ring(img, 24, 24, 9, 2, SPARK)
        # Faíscas radiais.
        for i in range(8):
            a = i * math.pi / 4 + 0.3
            r0 = 4 + 18 * t
            r1 = r0 + (5 if k < 3 else 2)
            line(img, 24 + math.cos(a) * r0, 24 + math.sin(a) * r0 + drop,
                 24 + math.cos(a) * r1, 24 + math.sin(a) * r1 + drop, SPARK, alpha)
        frames.append(img)
    return sheet(frames)


# ---------------------------------------------------------------------------
# 3. Onda do apito — 6 x 64x64, centralizado
# ---------------------------------------------------------------------------

def whistle_ring():
    frames = []
    for k in range(6):
        img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        t = (k + 1) / 6
        alpha = 1.0 if k < 3 else [0.75, 0.5, 0.25][k - 3]
        r = 6 + 24 * t
        ring(img, 32, 32, r + 1, 3, OUTLINE, alpha)
        ring(img, 32, 32, r, 2, STEAM, alpha)
        if k >= 1:
            ring(img, 32, 32, r * 0.62, 1, STEAM_S, alpha * 0.8)
        # Traços de "barulho" no estilo da arte do boss (apito).
        for i in range(7):
            a = -math.pi / 2 + (i - 3) * 0.42
            r0 = r + 3
            r1 = r0 + 6 - k * 0.5
            line(img, 32 + math.cos(a) * r0, 32 + math.sin(a) * r0,
                 32 + math.cos(a) * r1, 32 + math.sin(a) * r1, TICK, alpha)
            line(img, 32 + math.cos(a) * r0 + 1, 32 + math.sin(a) * r0,
                 32 + math.cos(a) * r1 + 1, 32 + math.sin(a) * r1, TICK, alpha)
        frames.append(img)
    return sheet(frames)


# ---------------------------------------------------------------------------
# 4. Estrela de impacto (golpe no boss) — 6 x 48x48, centralizado
# ---------------------------------------------------------------------------

def impact_star():
    frames = []
    sizes = [10, 18, 22, 18, 12, 6]
    for k in range(6):
        img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
        s = sizes[k]
        alpha = 1.0 if k < 4 else [0.6, 0.3][k - 4]
        for i in range(8):
            a = i * math.pi / 4 + (0.2 if k % 2 else 0)
            ln = s if i % 2 == 0 else s * 0.55
            for w in (-1, 0, 1):
                line(img, 24 + w * math.sin(a), 24 - w * math.cos(a),
                     24 + math.cos(a) * ln, 24 + math.sin(a) * ln,
                     LAVA_L if w else LAVA_W, alpha)
        disc(img, 24, 24, max(2, s * 0.32), LAVA_W, alpha)
        if k < 2:
            disc(img, 24, 24, max(1, s * 0.18), (255, 255, 255, 255))
        if k >= 2:
            ring(img, 24, 24, s + 2, 1, SPARK, alpha * 0.8)
        frames.append(img)
    return sheet(frames)


# ---------------------------------------------------------------------------
# 5. Baforada de vapor (caldeira superaquecida) — 6 x 48x48, base embaixo
# ---------------------------------------------------------------------------

def steam_puff():
    """Vapor com alfa **real** no esmaecimento, não dither: ampliado ao
    lado do boss, o pontilhado ordenado lia como um xadrez."""
    frames = []
    puffs = [(random.uniform(-6, 6), random.uniform(0, 4), random.uniform(4, 7)) for _ in range(5)]
    for k in range(6):
        img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
        t = k / 5
        fade = [1.0, 1.0, 0.85, 0.65, 0.4, 0.2][k]
        for dx, dy, r in puffs:
            x = 24 + dx * (1 + t)
            y = 42 - dy - 26 * t
            rr = r * (0.6 + 0.9 * t)
            disc(img, x, y, rr + 1, STEAM_S)
            disc(img, x - 1, y - 1, rr, STEAM)
        alpha = img.getchannel("A").point(lambda v: int(v * fade))
        img.putalpha(alpha)
        frames.append(img)
    return sheet(frames)


# ---------------------------------------------------------------------------
# 6. Placas HEAD / NULL — 2 x 64x40 (corrente + placa)
# ---------------------------------------------------------------------------

FONT = {
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
}


def plaque(word, dark, mid, light, cracked):
    img = Image.new("RGBA", (64, 40), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Correntinhas de pendurar.
    for cx in (16, 47):
        for y in range(0, 14, 4):
            d.rectangle([cx - 1, y, cx + 1, y + 2], outline=OUTLINE, fill=IRON)
    # Placa.
    d.rectangle([2, 13, 61, 37], fill=OUTLINE)
    d.rectangle([3, 14, 60, 36], fill=mid)
    d.line([4, 15, 59, 15], fill=light)
    d.line([4, 35, 59, 35], fill=dark)
    d.line([59, 16, 59, 35], fill=dark)
    for rx, ry in ((6, 18), (57, 18), (6, 33), (57, 33)):
        img.putpixel((rx, ry), light)
        img.putpixel((rx + 1, ry + 1), dark)
    # Letras 5x7 em relevo (sombra + face).
    total = len(word) * 6 - 1
    x0 = 32 - total // 2
    y0 = 22
    for i, ch in enumerate(word):
        for row, bits in enumerate(FONT[ch]):
            for col, b in enumerate(bits):
                if b == "1":
                    x = x0 + i * 6 + col
                    y = y0 + row
                    # Gravado: letra escura com brilho na borda de baixo.
                    img.putpixel((x, y + 1), light)
                    img.putpixel((x, y), OUTLINE)
    if cracked:
        for x, y in ((44, 14), (45, 15), (45, 16), (46, 17), (46, 18), (47, 19)):
            img.putpixel((x, y), OUTLINE)
    return img


def list_plaques():
    head = plaque("HEAD", BRASS_D, BRASS, BRASS_L, cracked=False)
    null = plaque("NULL", RUST_D, RUST, RUST_L, cracked=True)
    out = Image.new("RGBA", (128, 40), (0, 0, 0, 0))
    out.paste(head, (0, 0))
    out.paste(null, (64, 0))
    return out


def main():
    root = Path(sys.argv[1])
    particles = root / "particles"
    particles.mkdir(parents=True, exist_ok=True)
    outputs = {
        particles / "lava-splash.png": lava_splash(),
        particles / "chain-shatter.png": chain_shatter(),
        particles / "whistle-ring.png": whistle_ring(),
        particles / "impact-star.png": impact_star(),
        particles / "steam-puff.png": steam_puff(),
        root / "list-plaques.png": list_plaques(),
    }
    for path, img in outputs.items():
        img.save(path)
        print("wrote", path, img.size)


if __name__ == "__main__":
    main()

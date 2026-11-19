"""Converte a arte do mergulho do Cartógrafo em folha de sprites do jogo.

Uso (a partir de Codigo/Game):
    python -I tools/grafos/process_dive.py

Entrada: ``assets/phases/grafos/source/boss_mergulho.png`` — 4 poses numa
linha, fundo branco, pixel art reamostrada (cada pixel de arte virou um
bloco de ~6,75 px, com bordas borradas).

Saída: ``assets/phases/grafos/boss/mergulho.png`` — 4 frames numa linha,
fundo transparente, virados para a direita.

O que o script faz:

1. acha a grade (período e fase) que deixa os pontos de amostragem longe
   das bordas dos blocos e lê a cor do centro de cada bloco — volta a ser
   pixel art limpa;
2. amplia com "nearest" por ``SCALE``: nessa arte os olhos ficam a ~3
   pixels um do outro, no idle.png a 5, então 1 pixel dela vale ~1,7 do
   idle — assim o boss não muda de tamanho ao trocar de animação;
3. monta todos os frames no mesmo quadro: olhos no centro horizontal (como
   idle/ataque) e a mesma faixa vertical do original, para os pés dos
   frames de agachar e pousar ficarem na linha de baixo.

Imprime o tamanho do frame e a linha dos pés, que vão para
``cartographer_boss.dart``.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

SRC = Path("assets/phases/grafos/source/boss_mergulho.png")
OUT = Path("assets/phases/grafos/boss/mergulho.png")

# Escala final em relação à grade da arte (olhos: 5 px no idle / ~3 aqui).
SCALE = 1.7
WHITE = 232


def frame_ranges(fg):
    """Colunas de cada pose (grupos separados por colunas vazias largas)."""
    cols = fg.sum(axis=0) > 0
    ranges, start, gap = [], None, 0
    for x, on in enumerate(cols):
        if on:
            if start is None:
                start = x
            gap = 0
        elif start is not None:
            gap += 1
            if gap > 40:
                ranges.append((start, x - gap + 1))
                start, gap = None, 0
    if start is not None:
        ranges.append((start, len(cols)))
    return [r for r in ranges if r[1] - r[0] > 60]


def best_grid(gray):
    """Período e fase da grade: menor gradiente nos pontos de amostragem."""
    gx = np.abs(np.diff(gray, axis=1, append=gray[:, -1:]))
    gy = np.abs(np.diff(gray, axis=0, append=gray[-1:, :]))
    grad = gx + gy
    best = None
    for period in np.arange(6.55, 6.95, 0.02):
        for phase in np.arange(0, period, 0.25):
            xs = np.arange(phase + period / 2, gray.shape[1] - 1, period)
            ys = np.arange(phase + period / 2, gray.shape[0] - 1, period)
            score = grad[np.ix_(ys.astype(int), xs.astype(int))].mean()
            if best is None or score < best[0]:
                best = (score, period, phase)
    return best[1], best[2]


def eyes_x(rgb):
    """Centro horizontal do par de olhos (as duas manchas amarelas mais
    altas de tamanho de olho)."""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    yellow = (r > 190) & (g > 140) & (b < 80) & (r - b > 130)
    labels, _ = ndimage.label(yellow)
    blobs = []
    for i, sl in enumerate(ndimage.find_objects(labels)):
        area = (labels[sl] == i + 1).sum()
        if area >= 40:
            ys, xs = sl
            blobs.append(((ys.start + ys.stop) / 2, (xs.start + xs.stop) / 2))
    blobs.sort()
    top = blobs[:2]
    return sum(x for _, x in top) / len(top)


def main():
    rgb = np.array(Image.open(SRC).convert("RGB")).astype(np.int32)
    fg = rgb.min(axis=2) <= WHITE
    ranges = frame_ranges(fg)
    assert len(ranges) == 4, ranges
    gray = rgb.mean(axis=2)
    period, phase = best_grid(gray)
    print(f"grade: {period:.2f} px, fase {phase:.2f}")

    rows = np.nonzero(fg.any(axis=1))[0]
    top, bottom = rows.min(), rows.max() + 1

    # Pontos de amostragem (centros dos blocos) nas linhas comuns.
    ys = np.arange(phase + period / 2, rgb.shape[0] - 1, period)
    ys = ys[(ys >= top - period) & (ys < bottom + period)]

    pieces = []
    for a, b in ranges:
        eye = eyes_x(rgb[:, a:b]) + a
        xs = np.arange(phase + period / 2, rgb.shape[1] - 1, period)
        xs = xs[(xs >= a - period) & (xs < b + period)]
        block = rgb[np.ix_(ys.astype(int), xs.astype(int))]
        alpha = (block.min(axis=2) <= WHITE).astype(np.uint8) * 255
        rgba = np.dstack([block.astype(np.uint8), alpha])
        # Olho em coordenadas de bloco.
        eye_block = (eye - xs[0]) / period
        pieces.append((rgba, eye_block))

    # Amplia e alinha pelos olhos num quadro comum.
    scaled = []
    for rgba, eye_block in pieces:
        h, w = rgba.shape[:2]
        img = Image.fromarray(rgba, "RGBA").resize(
            (round(w * SCALE), round(h * SCALE)), Image.NEAREST
        )
        scaled.append((img, eye_block * SCALE))
    half = max(max(e, img.width - e) for img, e in scaled)
    width = int(np.ceil(half * 2)) + 2
    height = max(img.height for img, _ in scaled)
    sheet = Image.new("RGBA", (width * len(scaled), height), (0, 0, 0, 0))
    for i, (img, eye) in enumerate(scaled):
        left = round(width / 2 - eye)
        sheet.paste(img, (i * width + left, 0), img)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT, optimize=True)

    # Linha dos pés: a mais baixa do primeiro frame (agachado).
    first = np.array(sheet.crop((0, 0, width, height)))[..., 3]
    feet = np.nonzero(first.any(axis=1))[0].max() + 1
    print(f"frames: 4 x {width}x{height}, pés na linha {feet}")


if __name__ == "__main__":
    main()

"""Converte a arte da ilha em órbita (laje rasa) no sprite do jogo.

Uso (a partir de Codigo/Game):
    python -I tools/grafos/process_island.py

Entrada: ``assets/phases/grafos/source/ilha_laje.png`` — uma ilha no meio de
um fundo magenta, pixel art reamostrada (cada pixel de arte virou um bloco
de ~6,7 px).

Saída: ``assets/phases/grafos/islands/ilha.png`` — fundo transparente.

O que o script faz:

1. tira o fundo por chroma key (distância ao magenta, e blocos rosados da
   borda borrada) e recorta a ilha;
2. acha a grade (período e fase em cada eixo) que deixa os pontos de
   amostragem longe das bordas dos blocos e lê a cor do centro de cada
   bloco — volta a ser pixel art limpa;
3. amplia com "nearest" até ``TARGET_WIDTH`` px, a largura da ilha antiga,
   para o chão continuar do mesmo tamanho (e o grafo com o mesmo alcance).

Imprime o tamanho, a linha do chão (``ground``) e a linha do medalhão
(``badgeY``), que vão para ``level/grafos_config.json``.
"""
from pathlib import Path

import numpy as np
from PIL import Image

SRC = Path("assets/phases/grafos/source/ilha_laje.png")
OUT = Path("assets/phases/grafos/islands/ilha.png")

MAGENTA = np.array([250, 5, 248])
KEY_DISTANCE = 120
TARGET_WIDTH = 180


def best_axis_grid(grad_1d, length):
    """Período e fase de um eixo: menor gradiente nos pontos de amostragem."""
    best = None
    for period in np.arange(6.4, 7.0, 0.01):
        for phase in np.arange(0, period, 0.1):
            pts = np.arange(phase + period / 2, length - 1, period).astype(int)
            score = grad_1d[pts].mean()
            if best is None or score < best[0]:
                best = (score, period, phase)
    return best[1], best[2]


def main():
    rgb = np.asarray(Image.open(SRC).convert("RGB")).astype(int)
    fg = np.abs(rgb - MAGENTA).sum(-1) > KEY_DISTANCE
    ys, xs = np.nonzero(fg)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    crop = rgb[y0:y1, x0:x1]
    mask = fg[y0:y1, x0:x1]

    gray = crop.mean(-1)
    gx = np.abs(np.diff(gray, axis=1, append=gray[:, -1:])).mean(0)
    gy = np.abs(np.diff(gray, axis=0, append=gray[-1:, :])).mean(1)
    px, fx = best_axis_grid(gx, crop.shape[1])
    py, fy = best_axis_grid(gy, crop.shape[0])
    cols = np.arange(fx + px / 2, crop.shape[1] - 1, px).astype(int)
    rows = np.arange(fy + py / 2, crop.shape[0] - 1, py).astype(int)

    # Bloco é opaco se a maior parte dele é ilha (bordas borradas).
    rgba = np.zeros((len(rows), len(cols), 4), dtype=np.uint8)
    for j, r in enumerate(rows):
        for i, c in enumerate(cols):
            ra, rb = int(r - py / 3), int(r + py / 3) + 1
            ca, cb = int(c - px / 3), int(c + px / 3) + 1
            block = mask[max(ra, 0):rb, max(ca, 0):cb]
            red, green, blue = crop[r, c]
            fringe = red > 120 and blue > 120 and green < red - 50
            if block.mean() >= 0.5 and not fringe:
                rgba[j, i, :3] = crop[r, c]
                rgba[j, i, 3] = 255
    art = Image.fromarray(rgba, "RGBA")
    bbox = art.getbbox()
    art = art.crop(bbox)

    factor = TARGET_WIDTH / art.width
    out = art.resize(
        (TARGET_WIDTH, round(art.height * factor)), Image.NEAREST
    )
    OUT.parent.mkdir(parents=True, exist_ok=True)
    out.save(OUT)

    alpha = np.asarray(out)[..., 3] > 0
    top = int(np.nonzero(alpha.any(1))[0][0])
    top_cols = np.nonzero(alpha[top + 1])[0]
    print(f"grade: {px:.2f} x {py:.2f} px, arte {art.width}x{art.height}")
    print(f"saida: {out.width}x{out.height} -> {OUT}")
    # A primeira linha é o contorno escuro; o chão é a de baixo dela.
    print(f"ground: y={top + 1} left={top_cols[0]} right={top_cols[-1]}")
    # O medalhão fica a ~54% da altura (medido na arte).
    print(f"badgeY (centro do medalhão): {out.height * 0.54:.0f}")


if __name__ == "__main__":
    main()

"""Converte as artes de efeito da fase de Lógica nas folhas do jogo.

Uso (a partir de Codigo/Game):
    python -I tools/logica/process_fx_sheets.py

Entradas em ``assets/phases/logica/source/`` (fundo preto: o brilho vira
transparência) e saídas em ``assets/phases/logica/effects/``. Cada quadro é
colado no centro de uma célula comum: com ``base``, a base de todos fica na
última linha (o efeito nasce no chão); sem, o centro de todos fica no
centro da célula.

O gerador não seguiu "4 quadros numa linha" nestas artes (conferido
abrindo cada uma), então cada entrada diz a grade de quadros:

=====================  ==========================  ======================
fonte                  como veio                   saída
=====================  ==========================  ======================
for_orb.png            2 linhas x 4                for_orb.png, 2 linhas:
                                                   apagado (ciano) e aceso
                                                   (laranja)
orb_pillar.png         2048², 2 linhas x 4         orb_pillar.png, 8
hammer_shockwave.png   2048², 3 linhas x 2         hammer_shockwave.png, 6
while_bolt.png         linha 1: 4 (projétil),      while_bolt.png, 4;
                       linha 2: 6 (impacto)        while_bolt_impact.png, 6
shield_dome.png        2048², linha 1: 4 (domo),   shield_dome.png, 4;
                       linha 2: 6 (estilhaços)     shield_shatter.png, 6
glitch_loop.png        2 linhas x 3                glitch_loop.png, 6
=====================  ==========================  ======================

As de 2048x2048 vieram em RGBA com o halo semitransparente: são compostas
sobre preto antes (``sheet_tools.load_rgb``). O projétil do ``while_bolt``
voa para a ESQUERDA na arte (a cabeça fica à esquerda); o jogo espelha.

Imprime o tamanho de cada quadro (vai para ``fx/logica_clips.dart``).
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from sheet_tools import black_key, box_resize, load_rgb, runs, save, split_rows, valley_columns  # noqa: E402

# (fonte, [(saída, linhas da arte, quadros por linha, base?)], grade)
# Uma saída pode juntar várias linhas da arte (em sequência) ou manter as
# linhas (``keep_rows``).
FX = [
    ("for_orb.png", [("for_orb.png", [0, 1], 4, False, True)], 10.0),
    ("orb_pillar.png", [("orb_pillar.png", [0, 1], 4, True, False)], 4.0),
    ("hammer_shockwave.png", [("hammer_shockwave.png", [0, 1, 2], 2, True, False)], 4.0),
    (
        "while_bolt.png",
        [
            ("while_bolt.png", [0], 4, False, False),
            ("while_bolt_impact.png", [1], 6, False, False),
        ],
        6.2,
    ),
    (
        "shield_dome.png",
        [
            ("shield_dome.png", [0], 4, True, False),
            ("shield_shatter.png", [1], 6, False, False),
        ],
        4.0,
    ),
    ("glitch_loop.png", [("glitch_loop.png", [0, 1], 3, False, False)], 11.0),
]

# Limiar do desenho (o resto é halo).
THRESHOLD = {
    "orb_pillar.png": 110,
    "hammer_shockwave.png": 110,
    "shield_dome.png": 110,
}

# Artes numa grade regular (as de 2048x2048).
EVEN = {"hammer_shockwave.png", "orb_pillar.png"}

ROWS = {
    "for_orb.png": 2,
    "orb_pillar.png": 2,
    "hammer_shockwave.png": 3,
    "while_bolt.png": 2,
    "shield_dome.png": 2,
    "glitch_loop.png": 2,
}


def boxes_of(rgb, rows, per_row, threshold, even=False):
    """Caixas (y0, y1, x0, x1) de todos os quadros, linha a linha. O
    limiar separa o desenho do halo (nas artes de 2048 o halo laranja passa
    de 40 e encostaria os quadros)."""
    lum = rgb.max(-1)
    content = lum > threshold
    bands = split_rows(content, rows)
    out = []
    for y0, y1 in bands:
        sub = content[y0:y1]
        line = []
        count = per_row[len(out)]
        # Buracos limpos entre os quadros: as faixas de colunas; senão (o
        # halo ou a onda encosta no vizinho), os vales do perfil.
        bands_x = runs(sub.sum(0) > 3, 20)
        if even:
            # Grade regular: cada quadro ocupa 1/count da largura (a onda
            # do martelo se parte em dois montes no fim, e o vale mais
            # fundo cairia entre eles).
            step = sub.shape[1] / count
            bands_x = [(round(i * step), round((i + 1) * step)) for i in range(count)]
        elif len(bands_x) != count:
            bands_x = valley_columns(sub, count)
        for x0, x1 in bands_x:
            ys = np.nonzero(sub[:, x0:x1].any(1))[0]
            xs = np.nonzero(sub[:, x0:x1].any(0))[0]
            line.append((y0 + ys[0], y0 + ys[-1] + 1, x0 + xs[0], x0 + xs[-1] + 1))
        out.append(line)
    return out


def cells(rgb, boxes, base):
    """Os quadros numa célula comum (px da arte)."""
    w = max(x1 - x0 for _, _, x0, x1 in boxes) + 8
    if base:
        h = max(y1 - y0 for y0, y1, _, _ in boxes) + 4
    else:
        h = max(y1 - y0 for y0, y1, _, _ in boxes) + 8
    frames = []
    for y0, y1, x0, x1 in boxes:
        cell = np.zeros((h, w, 3), np.float32)
        sub = rgb[y0:y1, x0:x1]
        ox = (w - (x1 - x0)) // 2
        oy = h - (y1 - y0) - 2 if base else (h - (y1 - y0)) // 2
        cell[oy:oy + sub.shape[0], ox:ox + sub.shape[1]] = sub
        frames.append(cell)
    return frames


def main():
    for name, outputs, grid in FX:
        rgb = load_rgb(name)
        per_row = {}
        for _, rows, count, _, _ in outputs:
            for r in rows:
                per_row[r] = count
        all_boxes = boxes_of(rgb, ROWS[name], [per_row[r] for r in range(ROWS[name])], THRESHOLD.get(name, 40), name in EVEN)
        for out, rows, count, base, keep_rows in outputs:
            boxes = [b for r in rows for b in all_boxes[r]]
            frames = cells(rgb, boxes, base)
            h, w = frames[0].shape[:2]
            cw, ch = max(1, round(w / grid)), max(1, round(h / grid))
            small = [box_resize(black_key(f), cw, ch) for f in frames]
            if keep_rows:
                lines = [np.concatenate(small[i * count:(i + 1) * count], 1) for i in range(len(rows))]
                arr = np.concatenate(lines, 0)
                print(f"effects/{out}: {len(rows)} linhas x {count} x {cw}x{ch}")
            else:
                arr = np.concatenate(small, 1)
                print(f"effects/{out}: {len(small)} x {cw}x{ch}")
            save(arr, f"effects/{out}")


if __name__ == "__main__":
    main()

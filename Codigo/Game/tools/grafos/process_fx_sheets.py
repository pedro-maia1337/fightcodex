"""Converte as artes geradas dos efeitos e do cenário nas folhas do jogo.

Uso (a partir de Codigo/Game):
    python -I tools/grafos/process_fx_sheets.py

Entradas em ``assets/phases/grafos/source/``:

- ``fx_*.png``: uma folha de efeito em fundo preto, quadros lado a lado
  (o brilho de faísca vem em duas linhas de 4). Os quadros são achados
  pelas colunas vazias, e cada um é colado no centro de uma célula comum
  (a mesma faixa vertical do original, então a base fica no lugar).
  O preto vira transparente (alfa = canal mais forte, cor
  despré-multiplicada) e a folha é reduzida por média de área até a
  altura (ou largura) em ``SIZE`` — o dobro do tamanho de exibição do
  clipe (``GrafosClip``), para a arte ficar perto de 1:1 na tela.
- ``fx_ink_river_head.png``: a cabeça do rio de tinta, violeta. A saída
  tem 3 linhas, uma por busca (BFS ciano, DFS laranja, Dijkstra roxo),
  com o matiz girado.
- ``ilha_c_e_aresta.png``: a faixa de luz de baixo vira a textura das
  arestas (``effects/edge_bridge.png``); a ilha de cima não é usada.

A moldura de primeiro plano (``moldura_e_ilha_b.png``) foi tirada do
jogo: cobria os cantos e a vida do player. As duas ilhas geradas não
entram no jogo: são lajes bem mais finas que a
``ilha.png`` (o medalhão do vértice não cabe nelas) e de outra pedra.
Imprime o tamanho de cada folha (vai para ``grafos_clips.dart``).
"""
import colorsys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path("assets/phases/grafos")
SRC = ROOT / "source"

# (fonte, saída, quadros, eixo da medida, medida em px da célula, base?)
# base=True: o efeito nasce no chão (a célula corta logo abaixo dele).
FX = [
    ("fx_ink_geyser.png", "effects/ink_geyser.png", 12, "h", 256, True),
    ("fx_ink_splash.png", "effects/ink_splash.png", 10, "w", 144, False),
    ("fx_shock_ring.png", "effects/shock_ring.png", 12, "w", 256, False),
    ("fx_lightning_pillar.png", "effects/lightning_pillar.png", 9, "h", 320, True),
    ("fx_parry_spark.png", "effects/parry_spark.png", 8, "w", 144, False),
    ("fx_dive_impact.png", "effects/dive_impact.png", 10, "w", 320, True),
]

HEAD = ("fx_ink_river_head.png", "effects/ink_river_head.png", 8, "w", 96)
# Cor de cada busca (grafos_fx_config.dart): BFS, DFS, Dijkstra.
SEARCH_COLORS = [(0x5F, 0xE3, 0xFF), (0xFF, 0x9F, 0x45), (0xC0, 0x8C, 0xFF)]



def runs(mask_1d, min_gap):
    """Trechos [a, b) em que mask_1d é verdadeiro, juntando buracos menores
    que min_gap."""
    idx = np.nonzero(mask_1d)[0]
    if idx.size == 0:
        return []
    out = [[idx[0], idx[0] + 1]]
    for i in idx[1:]:
        if i - out[-1][1] < min_gap:
            out[-1][1] = i + 1
        else:
            out.append([i, i + 1])
    return [tuple(r) for r in out]


def split_frames(lum, count):
    """Caixas (y0, y1, x0, x1) dos quadros: por linhas e depois colunas.
    Aumenta o buraco mínimo até achar ``count`` quadros (faíscas soltas
    viram quadros falsos com buraco pequeno)."""
    content = lum > 40
    row_bands = runs(content.any(1), 25)
    # Faixas com pouca coisa (faíscas soltas) não são linhas de quadros.
    row_bands = [r for r in row_bands if content[r[0]:r[1]].sum() > 2000]
    per_row = count // len(row_bands)
    boxes = []
    for y0, y1 in row_bands:
        # Os quadros encostam uns nos outros (o anel cresce até o vizinho):
        # corta nos vales do perfil de colunas, os mais fundos primeiro,
        # longe das bordas e dos outros cortes.
        profile = np.convolve(content[y0:y1].sum(0), np.ones(9) / 9, "same")
        cols = np.nonzero(profile > 0)[0]
        left, right = cols[0], cols[-1] + 1
        min_sep = 0.45 * (right - left) / per_row
        minima = [
            x for x in range(left + 1, right - 1)
            if profile[x] <= profile[x - 1] and profile[x] <= profile[x + 1]
        ]
        cuts = []
        for x in sorted(minima, key=lambda x: profile[x]):
            if min(x - left, right - x) < min_sep * 0.6:
                continue
            if all(abs(x - c) >= min_sep for c in cuts):
                cuts.append(x)
            if len(cuts) == per_row - 1:
                break
        bounds = [left, *sorted(cuts), right]
        for x0, x1 in zip(bounds, bounds[1:]):
            xs = np.nonzero(content[y0:y1, x0:x1].any(0))[0]
            boxes.append((y0, y1, x0 + xs[0], x0 + xs[-1] + 1))
    if len(boxes) != count:
        raise SystemExit(f"não achei {count} quadros")
    return boxes


def to_rgba(rgb):
    """Fundo preto -> transparente: alfa é o canal mais forte e a cor é
    despré-multiplicada (fica com o brilho cheio)."""
    a = rgb.max(-1)
    a = np.where(a < 18, 0, a)  # ruído do preto
    color = np.where(a[..., None] > 0, rgb * 255 / np.maximum(a[..., None], 1), 0)
    return np.dstack([np.clip(color, 0, 255), a]).astype(np.float32)


def box_resize(rgba, w, h):
    """Média de área com alfa pré-multiplicado."""
    pre = rgba.copy()
    pre[..., :3] *= pre[..., 3:4] / 255
    small = np.stack(
        [np.asarray(Image.fromarray(pre[..., c]).resize((w, h), Image.BOX)) for c in range(4)],
        -1,
    )
    alpha = small[..., 3:4]
    color = np.where(alpha > 0, small[..., :3] * 255 / np.maximum(alpha, 1), 0)
    return np.dstack([np.clip(color, 0, 255), np.clip(alpha, 0, 255)]).astype(np.uint8)


def cells(name, count, base):
    """Os quadros num quadro comum (cada um centrado na sua coluna)."""
    rgb = np.asarray(Image.open(SRC / name).convert("RGB")).astype(np.float32)
    lum = rgb.max(-1)
    boxes = split_frames(lum, count)
    w = max(x1 - x0 for _, _, x0, x1 in boxes) + 8
    tops, bottoms = [], []
    for y0, y1, x0, x1 in boxes:
        ys = np.nonzero((lum[y0:y1, x0:x1] > 40).any(1))[0]
        tops.append(y0 + ys[0])
        bottoms.append(y0 + ys[-1] + 1)
    # Altura comum: a maior entre o topo e a base de cada quadro, medida
    # da base (efeito no chão) ou do centro da faixa (efeito no centro).
    frames = []
    if base:
        h = max(b - t for t, b in zip(tops, bottoms)) + 4
        for (y0, y1, x0, x1), b in zip(boxes, bottoms):
            cell = np.zeros((h, w, 3), np.float32)
            cx = (x0 + x1) // 2
            xa = cx - w // 2
            sub = rgb[max(b - h, 0):b, max(xa, 0):xa + w].copy()
            # Só o quadro da vez (a célula pode pegar a ponta do vizinho).
            xs = np.arange(max(xa, 0), max(xa, 0) + sub.shape[1])
            sub[:, (xs < x0) | (xs >= x1)] = 0
            ox = max(-xa, 0)
            cell[h - sub.shape[0]:, ox:ox + sub.shape[1]] = sub
            frames.append(cell)
    else:
        half = max(max(c - t, b - c) for t, b, c in (
            (t, b, (y0 + y1) / 2) for (y0, y1, _, _), t, b in zip(boxes, tops, bottoms)
        ))
        h = int(np.ceil(half * 2)) + 4
        for y0, y1, x0, x1 in boxes:
            cy, cx = (y0 + y1) // 2, (x0 + x1) // 2
            cell = np.zeros((h, w, 3), np.float32)
            ya, xa = cy - h // 2, cx - w // 2
            sub = rgb[max(ya, 0):ya + h, max(xa, 0):xa + w]
            cell[max(-ya, 0):max(-ya, 0) + sub.shape[0], max(-xa, 0):max(-xa, 0) + sub.shape[1]] = sub
            # Só o quadro da vez (a célula pode pegar a ponta do vizinho).
            mask = np.zeros(lum.shape, bool)
            mask[y0:y1, x0:x1] = True
            msub = mask[max(ya, 0):ya + h, max(xa, 0):xa + w]
            keep = np.zeros((h, w), bool)
            keep[max(-ya, 0):max(-ya, 0) + msub.shape[0], max(-xa, 0):max(-xa, 0) + msub.shape[1]] = msub
            cell[~keep] = 0
            frames.append(cell)
    return frames


def sheet(frames, axis, measure):
    h, w = frames[0].shape[:2]
    k = measure / (h if axis == "h" else w)
    cw, ch = round(w * k), round(h * k)
    out = [box_resize(to_rgba(f), cw, ch) for f in frames]
    return np.concatenate(out, 1), cw, ch


def tint(rgba, color):
    """Gira o matiz do violeta para a cor da busca (mantém o brilho)."""
    target_h, target_s, _ = colorsys.rgb_to_hsv(*(c / 255 for c in color))
    rgb = rgba[..., :3].astype(np.float32) / 255
    out = rgba.copy()
    flat = rgb.reshape(-1, 3)
    res = np.empty_like(flat)
    for i, (r, g, b) in enumerate(flat):
        h, s, v = colorsys.rgb_to_hsv(r, g, b)
        # Branco e quase branco ficam; o resto vai para o matiz da busca.
        res[i] = colorsys.hsv_to_rgb(target_h, min(s, max(target_s, 0.35)) if s > 0.15 else s, v)
    out[..., :3] = (res.reshape(rgb.shape) * 255).astype(np.uint8)
    return out


def save(arr, path):
    p = ROOT / path
    p.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(arr, "RGBA").save(p, optimize=True)


def effects():
    for name, out, count, axis, measure, base in FX:
        frames = cells(name, count, base)
        arr, cw, ch = sheet(frames, axis, measure)
        save(arr, out)
        print(f"{out}: {count} x {cw}x{ch}")
    name, out, count, axis, measure = HEAD
    arr, cw, ch = sheet(cells(name, count, False), axis, measure)
    rows = [tint(arr, c) for c in SEARCH_COLORS]
    save(np.concatenate(rows, 0), out)
    print(f"{out}: {count} x {cw}x{ch}, 3 linhas (BFS, DFS, Dijkstra)")


def scenery():
    # A faixa da aresta (a ilha de cima é ignorada).
    rgb = np.asarray(Image.open(SRC / "ilha_c_e_aresta.png").convert("RGB")).astype(int)
    h, w = rgb.shape[:2]
    # A faixa: o retângulo escuro de baixo (fundo preto, luz ciano).
    dark = (rgb.max(-1) < 60) | ((rgb[..., 2] > 120) & (rgb[..., 0] < 150))
    band_rows = np.nonzero(dark[int(h * 0.7):].mean(1) > 0.8)[0] + int(h * 0.7)
    y0, y1 = band_rows[0] + 3, band_rows[-1] - 2
    band_cols = np.nonzero(dark[y0:y1].mean(0) > 0.9)[0]
    x0, x1 = band_cols[0] + 3, band_cols[-1] - 2
    strip = to_rgba(rgb[y0:y1, x0:x1].astype(np.float32))
    k = 32 / strip.shape[0]
    small = box_resize(strip, round(strip.shape[1] * k), 32)
    # Emenda: as pontas se misturam para repetir sem costura.
    blend = 24
    left, right = small[:, :blend].astype(np.float32), small[:, -blend:].astype(np.float32)
    t = np.linspace(0, 1, blend)[None, :, None]
    small[:, :blend] = (left * t + right * (1 - t)).astype(np.uint8)
    small = small[:, : small.shape[1] - blend]
    save(small, "effects/edge_bridge.png")
    print(f"effects/edge_bridge.png: {small.shape[1]}x{small.shape[0]}")


if __name__ == "__main__":
    effects()
    scenery()

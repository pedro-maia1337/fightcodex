"""Funções comuns dos scripts de arte da fase de Lógica.

Não roda sozinho (a não ser com ``--grid``, para medir a grade de uma arte):
os scripts ``process_*.py`` importam daqui.

    python -I tools/logica/sheet_tools.py --grid assets/phases/logica/source/idle.png

Convenção das artes geradas (``assets/phases/logica/source/``):

- personagem e objetos em fundo magenta (#FF00FF, chroma key). O gerador
  não entrega o magenta puro (vem 233..244, 11..17, 237..242) e as bordas
  misturam o magenta com o contorno escuro, então o fundo é tudo o que tem
  vermelho e azul bem acima do verde e parecidos entre si;
- efeitos em fundo preto: o brilho vira transparência (alfa = canal mais
  forte, cor despré-multiplicada);
- a pixel art não tem grade exata (é "pintada" num tamanho grande). A
  redução é por média de área até a grade medida, que vira 1 px da folha;
  o jogo desenha com ``FilterQuality.none``.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path("assets/phases/logica")
SRC = ROOT / "source"


# ---------------------------------------------------------------------------
# Leitura e fundo
# ---------------------------------------------------------------------------


def load_rgb(name):
    """A arte como float32 RGB. Arte com alfa é composta sobre preto (os
    efeitos 2048x2048 vieram em RGBA com o halo semitransparente)."""
    im = Image.open(SRC / name)
    if im.mode == "RGBA":
        a = np.asarray(im).astype(np.float32)
        return a[..., :3] * (a[..., 3:4] / 255)
    return np.asarray(im.convert("RGB")).astype(np.float32)


def magenta_mask(rgb):
    """Verdadeiro no fundo magenta (e na franja magenta das bordas)."""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    return (r - g > 70) & (b - g > 70) & (np.abs(r - b) < 80)


def chroma_key(rgb):
    """RGBA float32: fundo magenta transparente, sem pontos soltos."""
    fg = ~magenta_mask(rgb)
    fg = ndimage.binary_opening(fg, iterations=1)
    return np.dstack([rgb, fg * 255.0]).astype(np.float32)


def black_key(rgb, floor=18):
    """RGBA float32: o preto vira transparente e o brilho, alfa."""
    a = rgb.max(-1)
    a = np.where(a < floor, 0, a)
    color = np.where(a[..., None] > 0, rgb * 255 / np.maximum(a[..., None], 1), 0)
    return np.dstack([np.clip(color, 0, 255), a]).astype(np.float32)


# ---------------------------------------------------------------------------
# Quadros
# ---------------------------------------------------------------------------


def runs(mask_1d, min_gap):
    """Trechos [a, b) verdadeiros, juntando buracos menores que min_gap."""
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


def split_columns(mask, count, min_gap=1):
    """``count`` faixas de colunas [x0, x1) com conteúdo. Pedaços pequenos
    (pedras, faíscas soltas entre as poses) entram no vizinho mais perto.
    Se sobrar faixa demais, aumenta o buraco mínimo."""
    cols = mask.sum(0)
    for gap in range(min_gap, 200, 2):
        bands = runs(cols > 0, gap)
        mass = [cols[a:b].sum() for a, b in bands]
        big = max(mass)
        while len(bands) > count:
            small = [i for i, m in enumerate(mass) if m < 0.08 * big]
            if not small:
                break
            i = min(small, key=lambda j: mass[j])
            a, b = bands[i]
            # O vizinho mais perto (à esquerda ou à direita).
            left = a - bands[i - 1][1] if i > 0 else 1e9
            right = bands[i + 1][0] - b if i + 1 < len(bands) else 1e9
            j = i - 1 if left <= right else i + 1
            lo, hi = min(bands[i][0], bands[j][0]), max(bands[i][1], bands[j][1])
            bands[min(i, j)] = (lo, hi)
            mass[min(i, j)] += mass[i] if j < i else mass[j]
            del bands[max(i, j)], mass[max(i, j)]
        if len(bands) == count:
            return bands
    raise SystemExit(f"não achei {count} quadros (achei {len(bands)})")


def split_components(mask, count):
    """Máscaras dos ``count`` quadros, da esquerda para a direita, por
    manchas: as ``count`` maiores são os corpos e cada mancha menor (pedra,
    faísca, o martelo erguido que invade a coluna do vizinho) vai para o
    corpo com o centro mais perto. Serve quando as poses se encostam."""
    labels, n = ndimage.label(mask, structure=np.ones((3, 3)))
    if n < count:
        raise SystemExit(f"só {n} manchas para {count} quadros")
    sizes = ndimage.sum(mask, labels, range(1, n + 1))
    centers = ndimage.center_of_mass(mask, labels, range(1, n + 1))
    order = np.argsort(sizes)[::-1]
    seeds = sorted(order[:count], key=lambda i: centers[i][1])
    owner = {}
    for i in range(n):
        cx = centers[i][1]
        owner[i] = min(range(count), key=lambda s: abs(centers[seeds[s]][1] - cx))
    out = []
    for s in range(count):
        ids = [i + 1 for i in range(n) if owner[i] == s]
        out.append(np.isin(labels, ids))
    return out


def split_rows(mask, rows):
    """Faixas de linhas [y0, y1) das ``rows`` linhas de quadros (pelas
    linhas mais vazias entre elas)."""
    if rows == 1:
        ys = np.nonzero(mask.any(1))[0]
        return [(ys[0], ys[-1] + 1)]
    profile = np.convolve(mask.sum(1).astype(float), np.ones(15) / 15, "same")
    h = mask.shape[0]
    cuts = []
    for k in range(1, rows):
        c = h * k // rows
        lo, hi = c - h // (rows * 3), c + h // (rows * 3)
        cuts.append(lo + int(np.argmin(profile[lo:hi])))
    bounds = [0, *cuts, h]
    out = []
    for y0, y1 in zip(bounds, bounds[1:]):
        ys = np.nonzero(mask[y0:y1].any(1))[0]
        out.append((y0 + ys[0], y0 + ys[-1] + 1))
    return out


def valley_columns(mask, count):
    """Como ``split_columns``, para quadros que se encostam (efeitos):
    corta nos vales mais fundos do perfil de colunas."""
    profile = np.convolve(mask.sum(0).astype(float), np.ones(9) / 9, "same")
    cols = np.nonzero(profile > 0)[0]
    left, right = cols[0], cols[-1] + 1
    min_sep = 0.45 * (right - left) / count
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
        if len(cuts) == count - 1:
            break
    if len(cuts) != count - 1:
        raise SystemExit(f"não achei {count} quadros pelos vales")
    bounds = [left, *sorted(cuts), right]
    return list(zip(bounds, bounds[1:]))


# ---------------------------------------------------------------------------
# Redução
# ---------------------------------------------------------------------------


def box_resize(rgba, w, h, cut=None):
    """Média de área com alfa pré-multiplicado. Com ``cut``, o alfa vira
    0/255 (personagem e objetos: contorno duro de pixel art)."""
    pre = rgba.astype(np.float32).copy()
    pre[..., :3] *= pre[..., 3:4] / 255
    small = np.stack(
        [np.asarray(Image.fromarray(pre[..., c]).resize((w, h), Image.BOX)) for c in range(4)],
        -1,
    )
    alpha = small[..., 3:4]
    color = np.where(alpha > 0, small[..., :3] * 255 / np.maximum(alpha, 1), 0)
    if cut is not None:
        alpha = (alpha >= cut) * 255.0
    return np.dstack([np.clip(color, 0, 255), np.clip(alpha, 0, 255)]).astype(np.uint8)


def reduce(rgba, k, cut=None):
    """Reduz por ``k`` (px da arte por px da folha)."""
    h, w = rgba.shape[:2]
    return box_resize(rgba, max(1, round(w / k)), max(1, round(h / k)), cut)


def save(arr, rel):
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(arr, "RGBA").save(path, optimize=True)
    return path


# ---------------------------------------------------------------------------
# Grade
# ---------------------------------------------------------------------------


def measure_grid(rgb, lo=3.0, hi=14.0):
    """Período (px) mais forte das bordas da arte nos dois eixos: o tamanho
    de um "pixel" da pixel art. É uma estimativa (o gerador não segue uma
    grade exata, e os harmônicos 2x aparecem): os scripts guardam o valor
    conferido à mão ao lado de cada arte."""
    out = []
    for axis in (1, 0):
        d = np.abs(np.diff(rgb, axis=axis)).sum(-1)
        prof = d.mean(axis=1 - axis)
        prof = prof - prof.mean()
        n = np.arange(len(prof))
        best = max(
            (abs((prof * np.exp(2j * np.pi * n / p)).sum()), p)
            for p in np.arange(lo, hi, 0.05)
        )
        out.append(round(best[1], 2))
    return tuple(out)


if __name__ == "__main__":
    if len(sys.argv) >= 3 and sys.argv[1] == "--grid":
        for name in sys.argv[2:]:
            rgb = np.asarray(Image.open(name).convert("RGB")).astype(np.float32)
            print(name, "grade x/y:", measure_grid(rgb))
    else:
        print(__doc__)

"""Converte as artes de plataformas, objetos, interface e cenário da fase
de Lógica.

Uso (a partir de Codigo/Game):
    python -I tools/logica/process_world_sheets.py

Entradas em ``assets/phases/logica/source/`` (objetos em fundo magenta) e
saídas em ``assets/phases/logica/``:

======================  ===============================  ==================
fonte                   saída                            o quê
======================  ===============================  ==================
bridge_upper.png        platforms/bridge_upper.png       ponte da rota alta
bridge_lower.png        platforms/bridge_lower.png       ponte da rota baixa
bridge_numbers.png      platforms/bridge_numbers.png     placas 0..4 (Ato II)
crystal_cyan.png        world/crystal_cyan.png           apagado, aceso,
crystal_orange.png      world/crystal_orange.png         golpeado, aceso 2
code_runes.png          world/code_runes.png             runa: parada,
                                                         golpeada, resolvida
terminal_panel.png      ui/terminal_panel.png            moldura (9 partes)
temple-sky-act3.png     background/temple-sky-act3.png   céu do Ato III
conquista_ls.png        ../../achievements/conquista_lg.png  emblema
======================  ===============================  ==================

A moldura de primeiro plano (``source/temple-foreground.png``) saiu do
design da arena e não é mais processada; o original fica em ``source/``.

O que o gerador entregou diferente do pedido (conferido abrindo cada arte):

- os cristais vieram com 4 quadros (apagado, aceso, golpeado e um
  segundo aceso, mais calmo): o jogo alterna os dois acesos;
- as runas vieram sem texto (o operador ``=``/``==`` e o ``x = x + 1`` são
  escritos pelo jogo) e com 3 quadros;
- cada folha veio numa escala: os cristais são igualados pela largura do
  pedestal (``PEDESTAL``);
- o emblema da conquista veio em RGBA com fundo transparente, 1254x1254:
  é só recortado na borda e copiado.

A redução é pela grade medida de cada arte (``GRID``: px da arte por px
da folha, conferidos com ``sheet_tools.py --grid`` e ampliando a arte).
Imprime tamanhos e as medidas que vão para ``logica_assets.dart``.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from sheet_tools import (  # noqa: E402
    ROOT,
    box_resize,
    chroma_key,
    load_rgb,
    reduce,
    save,
    split_components,
)

GRID = {
    "bridge_upper.png": 5.5,
    "bridge_lower.png": 5.5,
    "bridge_numbers.png": 6.0,
    "code_runes.png": 9.1,
    "terminal_panel.png": 8.0,
    "temple-sky-act3.png": 6.7,
}

# Largura do pedestal dos cristais na folha (px).
PEDESTAL = 60


def single(name, out):
    """Um objeto só: tira o magenta, recorta e reduz pela grade."""
    rgba = chroma_key(load_rgb(name))
    ys = np.nonzero((rgba[..., 3] > 0).any(1))[0]
    xs = np.nonzero((rgba[..., 3] > 0).any(0))[0]
    crop = rgba[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1]
    small = reduce(crop, GRID[name], cut=110)
    save(small, out)
    return small


def deck_of(img):
    """Linhas do tabuleiro de uma ponte: do topo até onde a largura cheia
    acaba (abaixo ficam só os apoios)."""
    a = img[..., 3] > 0
    width = a.sum(1)
    full = np.nonzero(width >= 0.8 * width.max())[0]
    return int(full[0]), int(full[-1]) + 1


def bridges():
    for name in ("bridge_upper.png", "bridge_lower.png"):
        img = single(name, f"platforms/{name}")
        top, bottom = deck_of(img)
        # Os apoios: colunas com corpo bem abaixo do tabuleiro.
        a = img[..., 3] > 0
        below = a[bottom + 8:].any(0)
        cols = np.nonzero(below)[0]
        runs_ = np.split(cols, np.nonzero(np.diff(cols) > 1)[0] + 1)
        supports = [(int(r[0]), int(r[-1]) + 1) for r in runs_ if len(r) > 4]
        print(
            f"platforms/{name}: {img.shape[1]}x{img.shape[0]}, tabuleiro y {top}..{bottom}, "
            f"apoios x {supports}"
        )


def frames(name, count, out, k, align="center"):
    """Folha de ``count`` quadros, todos no mesmo quadro: centrados (ou
    pelo pedestal) e com a base na mesma linha."""
    rgba = chroma_key(load_rgb(name))
    masks = split_components(rgba[..., 3] > 0, count)
    pieces = []
    for m in masks:
        ys = np.nonzero(m.any(1))[0]
        xs = np.nonzero(m.any(0))[0]
        crop = rgba[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1].copy()
        crop[..., 3] *= m[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1]
        img = box_resize(crop, max(1, round(crop.shape[1] / k)), max(1, round(crop.shape[0] / k)), cut=110)
        a = img[..., 3] > 0
        if align == "pedestal":
            # Centro do pedestal: as linhas de baixo (sem os estilhaços).
            rows = a[int(a.shape[0] * 0.7):]
            cols = np.nonzero(rows.any(0))[0]
            center = (cols[0] + cols[-1] + 1) / 2
        else:
            center = img.shape[1] / 2
        pieces.append((img, center))
    half = int(np.ceil(max(max(c, p.shape[1] - c) for p, c in pieces))) + 1
    w, h = half * 2, max(p.shape[0] for p, _ in pieces) + 1
    sheet = Image.new("RGBA", (w * count, h), (0, 0, 0, 0))
    for i, (p, c) in enumerate(pieces):
        tile = Image.fromarray(p, "RGBA")
        sheet.paste(tile, (i * w + round(half - c), h - 1 - p.shape[0]), tile)
    save(np.asarray(sheet), out)
    print(f"{out}: {count} x {w}x{h}")


def crystals():
    for name in ("crystal_cyan.png", "crystal_orange.png"):
        rgba = chroma_key(load_rgb(name))
        masks = split_components(rgba[..., 3] > 0, 4)
        # Largura do pedestal no quadro apagado (o de baixo da arte).
        m = masks[0]
        ys = np.nonzero(m.any(1))[0]
        base = m[ys[0] + int((ys[-1] - ys[0]) * 0.7):ys[-1] + 1]
        cols = np.nonzero(base.any(0))[0]
        k = (cols[-1] + 1 - cols[0]) / PEDESTAL
        frames(name, 4, f"world/{name}", k, align="pedestal")


def panel():
    img = single("terminal_panel.png", "ui/terminal_panel.png")
    a = img[..., 3] > 0
    # A parte de dentro: o retângulo escuro do centro.
    cy, cx = img.shape[0] // 2, img.shape[1] // 2
    dark = img[..., :3].max(-1) < 60
    row = dark[cy]
    col = dark[:, cx]
    left = cx - np.argmin(row[:cx][::-1])
    right = cx + np.argmin(row[cx:])
    top = cy - np.argmin(col[:cy][::-1])
    bottom = cy + np.argmin(col[cy:])
    print(
        f"ui/terminal_panel.png: {img.shape[1]}x{img.shape[0]}, "
        f"centro escuro x {left}..{right}, y {top}..{bottom} (opaco {a.mean():.2f})"
    )


def sky():
    name = "temple-sky-act3.png"
    rgb = load_rgb(name)
    rgba = np.dstack([rgb, np.full(rgb.shape[:2], 255.0)]).astype(np.float32)
    small = reduce(rgba, GRID[name])
    save(small, f"background/{name}")
    print(f"background/{name}: {small.shape[1]}x{small.shape[0]}")


def badge():
    im = Image.open(ROOT / "source" / "conquista_ls.png").convert("RGBA")
    im = im.crop(im.getbbox())
    out = Path("assets/achievements/conquista_lg.png")
    im.save(out, optimize=True)
    print(f"{out}: {im.width}x{im.height}")


def main():
    bridges()
    frames("bridge_numbers.png", 5, "platforms/bridge_numbers.png", GRID["bridge_numbers.png"])
    crystals()
    frames("code_runes.png", 3, "world/code_runes.png", GRID["code_runes.png"])
    panel()
    sky()
    badge()


if __name__ == "__main__":
    main()

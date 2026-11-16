"""Spritesheets dos projéteis do Vagoneiro (Brasa da Locomotiva e Ponteiro Solto).

Uso (a partir de Codigo/Game):
    python -I tools/linked_list/gen_projectile_sprites.py

Substitui as tiras de 6 quadros pintadas à mão (brasa.png, brasa-scorch.png,
ponteiro-solto.png), cujos quadros não eram o mesmo objeto de um quadro para
o outro — a pedra mudava de forma, o elo trocava de desenho, e a animação
"pulava". Agora os efeitos derivam de arte que já anima bem no jogo:

  * **brasa-cometa.png** — o *ember wisp* da Árvore Binária (16 quadros,
    116x54, cabeça à direita) com as cores remapeadas do violeta da árvore
    para o fogo da caldeira. O núcleo escuro do wisp vira o carvão da brasa.
    O código gira o sprite na direção do voo, como o `EmberWisp` faz.
  * **brasa-coluna.png** — a coluna de fogo da Fúria da Árvore (31 quadros,
    320x180, base embaixo) no mesmo remapeamento: é a labareda que sobe
    quando a brasa explode no teto do vagão.
  * **ponteiro-solto.png** / **ponteiro-solto-rebatido.png** — o elo
    partido da própria corrente da fase (`chains-v2.png`, coluna 4: laranja
    em brasa e, na linha de baixo, azul elétrico). Um único desenho, 6
    quadros que só variam o brilho das pontas partidas e das fagulhas; o
    giro é feito no código (rotação contínua, sem salto entre quadros).

O remapeamento de cor é um *gradient map* por luminância: cada pixel vira a
cor da rampa de fogo na mesma luminância, mantendo o alpha. Como a arte da
árvore é pixel art com sombreamento por faixas, as faixas sobrevivem.
"""
from pathlib import Path

from PIL import Image

ROOT = Path("assets")
TREE = ROOT / "phases" / "binary_tree" / "fury"
LL = ROOT / "phases" / "linked_list"
DST = LL / "effects" / "particles"

# Rampa do fogo da locomotiva: (luminância 0-255, cor).
FIRE_RAMP = [
    (0, (26, 6, 6)),
    (40, (70, 14, 10)),
    (75, (150, 32, 12)),
    (110, (214, 70, 18)),
    (150, (250, 128, 32)),
    (190, (255, 186, 70)),
    (225, (255, 228, 140)),
    (255, (255, 252, 228)),
]


def _lut(ramp):
    lut = []
    for v in range(256):
        for (l0, c0), (l1, c1) in zip(ramp, ramp[1:]):
            if l0 <= v <= l1:
                t = (v - l0) / (l1 - l0) if l1 > l0 else 0
                lut.append(tuple(round(a + (b - a) * t) for a, b in zip(c0, c1)))
                break
    return lut


def gradient_map(img: Image.Image, ramp, gain: float = 1.0) -> Image.Image:
    img = img.convert("RGBA")
    lut = _lut(ramp)
    lum = img.convert("L").point(lambda v: min(255, round(v * gain)))
    r = lum.point([c[0] for c in lut])
    g = lum.point([c[1] for c in lut])
    b = lum.point([c[2] for c in lut])
    return Image.merge("RGBA", (r, g, b, img.getchannel("A")))


def recolor_sheet(src: Path, dst: Path, gain: float):
    out = gradient_map(Image.open(src), FIRE_RAMP, gain)
    out.save(dst, optimize=True)
    print(f"{src.name} -> {dst.name} {out.size}")


# --- Ponteiro Solto -------------------------------------------------------

CHAIN_CELL = 416
PONTEIRO_CELL = 128
PONTEIRO_FRAMES = 6


def _hot_mask(px):
    """Pixels quentes (pontas partidas, fagulhas): saturados e claros."""
    r, g, b, a = px
    if a == 0:
        return 0.0
    hi, lo = max(r, g, b), min(r, g, b)
    sat = (hi - lo) / hi if hi else 0
    return max(0.0, min(1.0, (hi - 120) / 120)) * max(0.0, min(1.0, (sat - 0.35) / 0.4))


def _largest_component(img: Image.Image) -> Image.Image:
    """Mantém só a maior mancha opaca (o meio-elo), sem os cacos soltos."""
    w, h = img.size
    a = img.getchannel("A").load()
    seen = [[False] * h for _ in range(w)]
    best = []
    for sx in range(w):
        for sy in range(h):
            if seen[sx][sy] or a[sx, sy] <= 160:
                continue
            stack, comp = [(sx, sy)], []
            seen[sx][sy] = True
            while stack:
                x, y = stack.pop()
                comp.append((x, y))
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= nx < w and 0 <= ny < h and not seen[nx][ny] and a[nx, ny] > 160:
                        seen[nx][ny] = True
                        stack.append((nx, ny))
            if len(comp) > len(best):
                best = comp
    keep = Image.new("L", (w, h), 0)
    kp = keep.load()
    for x, y in best:
        kp[x, y] = 255
    # Devolve a franja semitransparente em volta da mancha.
    from PIL import ImageFilter

    keep = keep.filter(ImageFilter.MaxFilter(5))
    out = img.copy()
    alpha = Image.composite(img.getchannel("A"), Image.new("L", (w, h), 0), keep)
    out.putalpha(alpha)
    return out


def ponteiro(row: int, name: str):
    sheet = Image.open(LL / "wagons" / "spritesheets" / "chains-v2.png").convert("RGBA")
    cell = sheet.crop((3 * CHAIN_CELL, row * CHAIN_CELL, 4 * CHAIN_CELL, (row + 1) * CHAIN_CELL))
    # Só a metade esquerda: um gancho de elo partido com a ponta em brasa —
    # o "ponteiro" que ficou solto. Girando, lê como uma foice de metal.
    cell = _largest_component(cell.crop((0, 0, 230, CHAIN_CELL)))
    box = cell.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    left, top, right, bottom = box
    # Quadrado centrado no desenho, com folga para o giro não cortar nada.
    side = max(right - left, bottom - top) + 24
    cx, cy = (left + right) / 2, (top + bottom) / 2
    link = cell.crop(
        (round(cx - side / 2), round(cy - side / 2), round(cx + side / 2), round(cy + side / 2))
    )
    link = link.convert("RGBa").resize((PONTEIRO_CELL, PONTEIRO_CELL), Image.Resampling.LANCZOS).convert("RGBA")

    w, h = link.size
    src = link.load()
    hot = [[_hot_mask(src[x, y]) for y in range(h)] for x in range(w)]
    out = Image.new("RGBA", (w * PONTEIRO_FRAMES, h), (0, 0, 0, 0))
    # O brilho das pontas pulsa num ciclo fechado (sem salto no loop), cada
    # lado do elo fora de fase com o outro — o metal "respira" calor.
    import math

    for f in range(PONTEIRO_FRAMES):
        phase = f / PONTEIRO_FRAMES * 2 * math.pi
        frame = Image.new("RGBA", (w, h))
        dst = frame.load()
        for x in range(w):
            side_phase = phase + (math.pi if x > w / 2 else 0)
            k = 1.0 + 0.6 * math.sin(side_phase)
            for y in range(h):
                r, g, b, a = src[x, y]
                m = hot[x][y]
                if m > 0:
                    r = min(255, round(r * (1 + (k - 1) * m) + 30 * m * max(0, k - 1)))
                    g = min(255, round(g * (1 + (k - 1) * m)))
                    b = min(255, round(b * (1 + (k - 1) * m)))
                dst[x, y] = (r, g, b, a)
        out.paste(frame, (f * w, 0))
    out.save(DST / f"{name}.png", optimize=True)
    print(f"{name}: {out.size}")


def main():
    recolor_sheet(TREE / "ember_wisp.png", DST / "brasa-cometa.png", gain=1.15)
    recolor_sheet(TREE / "fire_column.png", DST / "brasa-coluna.png", gain=1.0)
    ponteiro(0, "ponteiro-solto")
    ponteiro(1, "ponteiro-solto-rebatido")


if __name__ == "__main__":
    main()

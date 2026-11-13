"""Tira dos projéteis do Vagoneiro (Brasa da Locomotiva e Ponteiro Solto).

Uso (a partir de Codigo/Game):
    python -I tools/linked_list/process_projectile_sprites.py

Os originais ficam em assets/phases/linked_list/new-assets/ (fora do bundle)
e não são alterados. Vieram como 6 quadros numa linha, em células de
362x724 com o desenho só na faixa do meio. Aqui cada tira é:

  1. medida: a caixa que contém o desenho de **todos** os quadros juntos;
  2. recortada com essa mesma caixa em todos os quadros (recortar cada
     quadro pelo próprio conteúdo faria a animação tremer);
  3. reduzida para a célula final, com alpha pré-multiplicado (sem franja
     escura nas bordas);
  4. salva em effects/particles/ como 6 quadros numa linha, o formato que
     `ParticleSheets.animation` corta.
"""
from pathlib import Path

from PIL import Image

ROOT = Path("assets/phases/linked_list")
SRC = ROOT / "new-assets"
DST = ROOT / "effects" / "particles"

FRAMES = 6
ALPHA_MIN = 8  # o que conta como "desenho" ao medir

# nome -> (largura da célula final, modo de recorte)
#   "centre": quadrado centrado no desenho (efeito radial, pivô no centro)
#   "base":   base do desenho na borda de baixo (efeito apoiado no teto)
SHEETS = {
    "brasa": (96, "centre"),
    "ponteiro-solto": (96, "centre"),
    "brasa-scorch": (128, "base"),
}

MARGIN = 0.06  # folga em volta do desenho, fração do lado maior


def union_bbox(sheet: Image.Image, cell_w: int):
    alpha = sheet.getchannel("A").point(lambda v: 255 if v > ALPHA_MIN else 0)
    box = None
    for i in range(FRAMES):
        bb = alpha.crop((i * cell_w, 0, (i + 1) * cell_w, sheet.height)).getbbox()
        if bb is None:
            continue
        box = bb if box is None else (
            min(box[0], bb[0]), min(box[1], bb[1]),
            max(box[2], bb[2]), max(box[3], bb[3]),
        )
    if box is None:
        raise SystemExit("tira vazia")
    return box


def crop_rect(box, mode, cell_w, cell_h):
    left, top, right, bottom = box
    w, h = right - left, bottom - top
    pad = round(max(w, h) * MARGIN)
    if mode == "centre":
        side = max(w, h) + 2 * pad
        cx, cy = (left + right) / 2, (top + bottom) / 2
        rect = (cx - side / 2, cy - side / 2, cx + side / 2, cy + side / 2)
    else:
        rect = (left - pad, top - pad, right + pad, bottom + 2)
    # Pode passar da borda da célula: o recorte é feito na célula isolada,
    # então o excesso vira transparência, nunca pixel do quadro vizinho.
    return tuple(round(v) for v in rect)


def process(name: str, out_w: int, mode: str):
    sheet = Image.open(SRC / f"{name}.png").convert("RGBA")
    if sheet.width % FRAMES:
        raise SystemExit(f"{name}: largura {sheet.width} não divide em {FRAMES}")
    cell_w, cell_h = sheet.width // FRAMES, sheet.height
    rect = crop_rect(union_bbox(sheet, cell_w), mode, cell_w, cell_h)
    rw, rh = rect[2] - rect[0], rect[3] - rect[1]
    out_h = round(out_w * rh / rw)

    out = Image.new("RGBA", (out_w * FRAMES, out_h), (0, 0, 0, 0))
    for i in range(FRAMES):
        cell = sheet.crop((i * cell_w, 0, (i + 1) * cell_w, cell_h))
        frame = cell.crop(rect)
        frame = (
            frame.convert("RGBa")
            .resize((out_w, out_h), Image.Resampling.LANCZOS)
            .convert("RGBA")
        )
        out.paste(frame, (i * out_w, 0))
    out.save(DST / f"{name}.png", optimize=True)
    print(f"{name}: {sheet.size} -> {out.size} (células {out_w}x{out_h}, "
          f"recorte {rect} da célula {cell_w}x{cell_h})")


def main():
    for name, (out_w, mode) in SHEETS.items():
        process(name, out_w, mode)


if __name__ == "__main__":
    main()

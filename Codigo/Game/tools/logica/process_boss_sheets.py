"""Converte as artes da Sentinela do Fluxo nas folhas do jogo.

Uso (a partir de Codigo/Game):
    python -I tools/logica/process_boss_sheets.py

Entradas em ``assets/phases/logica/source/`` (fundo magenta, poses numa
linha, viradas para a direita) e saídas em ``assets/phases/logica/boss/``:

=================  ======  =============================================
fonte              quadros  uso
=================  ======  =============================================
idle.png           4       respiração (loop)
act_shift.png      4       troca de ato: o cristal do peito explode em luz
ifelse.png         4       ergue o martelo, desce, impacto, apoia
for_cast.png       4       canhão do braço: mira, carrega, dispara, fumaça
while_channel.png  4       ajoelha com o martelo e ergue o escudo
stunned.png        4       exposto (o cristal fica laranja; loop)
hurt.png           4       recua com o golpe
defeat.png         6       desmorona até virar uma pilha de pedra
=================  ======  =============================================

O gerador desenhou cada folha numa escala: as de 2172x724 (idle,
stunned, hurt, defeat) e as de 1774x887 (act_shift, ifelse, for_cast,
while_channel) têm a Sentinela de tamanhos diferentes, e a defeat é menor
que as outras de 2172. Por isso a escala de cada folha vem da altura de pé
de um quadro de referência (``REF``), levada a ``BODY`` px.

O script

1. tira o magenta e separa as poses por manchas (o martelo erguido invade
   a coluna da pose vizinha, então colunas vazias não bastam);
2. reduz por média de área (a grade medida da arte fica perto de 4 px; a
   escala da referência dá ~4,2), com o contorno duro (alfa 0 ou 255);
3. alinha cada pose às pernas do idle (correlação horizontal da metade de
   baixo do corpo: as pernas mudam pouco entre as poses, o martelo e o
   braço mudam muito) e apoia os pés na mesma linha;
4. monta todas as folhas com o MESMO quadro (``FRAME_W`` x ``FRAME_H``):
   os pés na linha ``BASE`` e o cristal do peito do idle na coluna
   ``FRAME_W / 2``. O jogo usa uma âncora só para todas as animações.

Imprime o tamanho do quadro, a linha da base e a posição do cristal do
peito no idle — vão para ``logica_assets.dart``. Grava também
``build/logica_preview_boss.png`` (fora do git) com as linhas de
alinhamento, para conferir.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).parent))
from sheet_tools import box_resize, chroma_key, load_rgb, save, split_components  # noqa: E402

# Altura de pé da Sentinela (do topo do arco de runas aos pés) na folha.
BODY = 120

# (fonte, saída, quadros, referência de escala)
# Referência: (folha, quadro) cuja altura de pé vira BODY. As folhas de
# 1774x887 usam o act_shift (o quadro 0 é a pose de pé, igual ao idle).
SHEETS = [
    ("idle.png", "idle.png", 4, ("idle.png", 0)),
    ("act_shift.png", "act_shift.png", 4, ("act_shift.png", 0)),
    ("ifelse.png", "ifelse.png", 4, ("act_shift.png", 0)),
    ("for_cast.png", "for_cast.png", 4, ("act_shift.png", 0)),
    ("while_channel.png", "while_channel.png", 4, ("act_shift.png", 0)),
    ("stunned.png", "stunned.png", 4, ("stunned.png", 0)),
    ("hurt.png", "hurt.png", 4, ("hurt.png", 0)),
    ("defeat.png", "defeat.png", 6, ("defeat.png", 0)),
]

# Folga em volta dos quadros (px da folha).
PAD = 2

# Coluna do cristal do peito no quadro 0 do idle, em px da arte original
# (conferida à mão: o losango ciano do peito fica em x=292 a partir da
# borda esquerda da imagem, o quadro começa em x=25).
IDLE_CHEST_X = 292
IDLE_CHEST_Y = 277


def frames_of(name, count):
    rgb = load_rgb(name)
    rgba = chroma_key(rgb)
    masks = split_components(rgba[..., 3] > 0, count)
    out = []
    for m in masks:
        ys = np.nonzero(m.any(1))[0]
        xs = np.nonzero(m.any(0))[0]
        box = (ys[0], ys[-1] + 1, xs[0], xs[-1] + 1)
        crop = rgba[box[0]:box[1], box[2]:box[3]].copy()
        crop[..., 3] *= m[box[0]:box[1], box[2]:box[3]]
        out.append((crop, box))
    return out


def standing_height(name, index):
    (_, (y0, y1, _, _)) = frames_of(name, 4 if name != "defeat.png" else 6)[index]
    return y1 - y0


def legs_profile(img):
    """Perfil de colunas da metade de baixo do corpo (as pernas)."""
    a = img[..., 3] > 0
    ys = np.nonzero(a.any(1))[0]
    top = ys[0] + (ys[-1] - ys[0]) * 55 // 100
    return a[top:].sum(0).astype(float)


def best_shift(profile, ref, ref_center):
    """Deslocamento x (px da folha) que põe ``profile`` sobre ``ref``;
    devolve a coluna do quadro que corresponde a ``ref_center``."""
    best = None
    for s in range(-len(profile), len(ref)):
        lo, hi = max(0, s), min(len(ref), s + len(profile))
        if hi <= lo:
            continue
        score = (ref[lo:hi] * profile[lo - s:hi - s]).sum()
        if best is None or score > best[0]:
            best = (score, s)
    return ref_center - best[1]


def main():
    heights = {}
    pieces = {}
    for name, out, count, (ref_name, ref_index) in SHEETS:
        key = (ref_name, ref_index)
        if key not in heights:
            heights[key] = standing_height(ref_name, ref_index)
        k = heights[key] / BODY
        small = []
        for crop, box in frames_of(name, count):
            h, w = crop.shape[:2]
            img = box_resize(crop, max(1, round(w / k)), max(1, round(h / k)), cut=110)
            small.append((img, box, k))
        pieces[out] = small
        print(f"{name}: escala {k:.3f} (referência {ref_name}#{ref_index}, {heights[key]} px)")

    # Referência de alinhamento: o quadro 0 do idle.
    idle_img, idle_box, idle_k = pieces["idle.png"][0]
    ref = legs_profile(idle_img)
    ref_chest = (IDLE_CHEST_X - idle_box[2]) / idle_k

    placed = {}
    left = right = up = 0.0
    for out, small in pieces.items():
        rows = []
        for img, _, _ in small:
            chest = best_shift(legs_profile(img), ref, ref_chest)
            # Linha dos pés: a última linha com corpo.
            ys = np.nonzero((img[..., 3] > 0).any(1))[0]
            feet = ys[-1] + 1
            rows.append((img, chest, feet))
            left = max(left, chest)
            right = max(right, img.shape[1] - chest)
            up = max(up, feet)
        placed[out] = rows

    half = int(np.ceil(max(left, right))) + PAD
    frame_w = half * 2
    frame_h = int(np.ceil(up)) + PAD * 2
    base = frame_h - PAD
    for out, rows in placed.items():
        sheet = Image.new("RGBA", (frame_w * len(rows), frame_h), (0, 0, 0, 0))
        for i, (img, chest, feet) in enumerate(rows):
            tile = Image.fromarray(img, "RGBA")
            sheet.paste(tile, (i * frame_w + round(half - chest), base - feet), tile)
        save(np.asarray(sheet), f"boss/{out}")
        print(f"boss/{out}: {len(rows)} x {frame_w}x{frame_h}")

    chest_y = base - (idle_box[1] - IDLE_CHEST_Y) / idle_k
    print(f"quadro {frame_w}x{frame_h}, base (pés) {base}, cristal do peito ({half}, {chest_y:.0f})")
    print(f"altura de pé {BODY} px")

    # Prévia: todas as folhas empilhadas, com a base e a coluna do peito.
    sheets = [Image.open(Path("assets/phases/logica/boss") / out) for out in placed]
    width = max(s.width for s in sheets)
    preview = Image.new("RGBA", (width, frame_h * len(sheets)), (40, 30, 50, 255))
    draw = ImageDraw.Draw(preview)
    for j, s in enumerate(sheets):
        preview.paste(s, (0, j * frame_h), s)
        draw.line([(0, j * frame_h + base), (width, j * frame_h + base)], fill=(255, 80, 80, 255))
        for i in range(s.width // frame_w):
            x = i * frame_w + half
            draw.line([(x, j * frame_h), (x, (j + 1) * frame_h)], fill=(80, 255, 120, 255))
    out = Path("build/logica_preview_boss.png")
    out.parent.mkdir(exist_ok=True)
    preview.resize((preview.width * 2, preview.height * 2), Image.NEAREST).save(out)


if __name__ == "__main__":
    main()

"""Converte as artes novas do Cartógrafo (caçada) em folhas de sprites.

Uso (a partir de Codigo/Game):
    python -I tools/grafos/process_boss_sheets.py

Entradas (``assets/phases/grafos/source/``, fundo branco, 4 poses numa
linha, viradas para a direita):

- ``boss_teleporte.png`` → ``boss/teleporte.png`` (some na tinta; tocada
  ao contrário, reaparece)
- ``boss_golpe.png`` → ``boss/golpe.png`` (corte com o compasso)
- ``boss_conjurar.png`` → ``boss/conjurar.png`` (feitiço com o mapa)
- ``boss_atordoado.jpeg`` → ``boss/atordoado.png`` (tonto, em loop)

Diferente do ``boss_mergulho.png``, essas artes não têm uma grade de pixel
regular, então o script não lê a grade: ele

1. tira o fundo branco e separa as 4 poses pelas colunas de corte (``CUTS``);
2. acha os olhos (o par de manchas amarelas mais alto, lado a lado) de cada
   pose;
3. reduz por média de área até a escala do idle (o corpo de pé da 1ª pose
   com ``BODY_HEIGHT`` px, ou a escala de outra folha pela distância entre
   os olhos). Reduzir a paleta apagava as cores raras (olhos amarelos,
   mãos rosadas), então as cores ficam como saem da média;
4. monta as poses num quadro comum com os olhos no centro horizontal e a
   mesma faixa vertical do original.

Imprime, para cada folha, o tamanho do frame, a linha da base (a borda de
baixo do corpo na 1ª pose: ela fica na mesma altura que a base do idle) e
a linha dos olhos — vão para ``cartographer_boss.dart``.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

SRC = Path("assets/phases/grafos/source")
OUT = Path("assets/phases/grafos/boss")

# Altura (px de jogo) do corpo de pé no idle.png: linhas 2..88.
BODY_HEIGHT = 86
WHITE = 232

# (fonte, saída, colunas de corte entre as poses, escala)
# Escala: "body" mede o corpo da 1ª pose; ("eyes", folha) copia a escala
# da folha pela distância entre os olhos (a arte do golpe é desenhada
# menor, para caber o compasso).
SHEETS = [
    ("boss_teleporte.png", "teleporte.png", [540, 1100, 1620], "body"),
    ("boss_conjurar.png", "conjurar.png", [456, 954, 1453], "body"),
    ("boss_atordoado.jpeg", "atordoado.png", [413, 799, 1187], "body"),
    ("boss_golpe.png", "golpe.png", [445, 1035, 1765], ("eyes", "teleporte.png")),
    # Traçado (ergue o mapa e despeja o rio), fúria (troca de ato) e dano.
    ("boss_tracado.png", "tracado.png", [520, 1062, 1613], ("eyes", "teleporte.png")),
    ("boss_furia.png", "furia.png", [493, 1048, 1599], ("eyes", "teleporte.png")),
    ("boss_dano.png", "dano.png", [473, 1072, 1670], ("eyes", "teleporte.png")),
]


def eye_pair(rgb):
    """Centro (x, y) do par de olhos: o par de manchas amarelas mais alto
    com tamanhos parecidos, lado a lado."""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    yellow = (r > 180) & (g > 130) & (b < 90) & (r - b > 110)
    labels, _ = ndimage.label(yellow)
    blobs = []
    for i, sl in enumerate(ndimage.find_objects(labels)):
        area = int((labels[sl] == i + 1).sum())
        if area < 25:
            continue
        ys, xs = sl
        blobs.append(((ys.start + ys.stop) / 2, (xs.start + xs.stop) / 2, area))
    luminance = rgb.mean(axis=2)
    pairs = []
    for i, (ya, xa, aa) in enumerate(blobs):
        for yb, xb, ab in blobs[i + 1:]:
            dx = abs(xa - xb)
            if abs(ya - yb) >= 10 or not 12 <= dx <= 50:
                continue
            if max(aa, ab) >= 3 * min(aa, ab):
                continue
            # Entre os olhos fica o escuro do capuz (o compasso dourado e a
            # bússola do cinto também têm manchas amarelas, mas não isso).
            cy, cx = int((ya + yb) / 2), int((xa + xb) / 2)
            gap = luminance[cy - 3:cy + 4, cx - 2:cx + 3]
            if gap.size == 0 or gap.mean() > 70:
                continue
            pairs.append(((ya + yb) / 2, (xa + xb) / 2, dx))
    if not pairs:
        return None
    return min(pairs)  # o mais alto


def main_body(fg):
    """Caixa (top, bottom, left, right) da maior mancha (sem respingos)."""
    labels, n = ndimage.label(fg)
    if n == 0:
        return None
    sizes = ndimage.sum(fg, labels, range(1, n + 1))
    sl = ndimage.find_objects(labels)[int(np.argmax(sizes))]
    return sl[0].start, sl[0].stop, sl[1].start, sl[1].stop


def load(name):
    rgb = np.array(Image.open(SRC / name).convert("RGB")).astype(np.int32)
    fg = rgb.min(axis=2) <= WHITE
    # Tira pontos soltos do ruído do fundo.
    fg = ndimage.binary_opening(fg, iterations=1)
    return rgb, fg


def process(name, out, cuts, scale_rule, scales, eye_gaps):
    rgb, fg = load(name)
    bounds = [0, *cuts, rgb.shape[1]]
    frames = [(bounds[i], bounds[i + 1]) for i in range(4)]
    rows = np.nonzero(fg.any(axis=1))[0]
    top, bottom = rows.min(), rows.max() + 1

    eyes = [eye_pair(rgb[:, a:b]) for a, b in frames]
    # A 1ª pose com os olhos à vista (no dano eles estão fechados).
    first = next(e for e in eyes if e is not None)
    if scale_rule == "body":
        t, btm, _, _ = main_body(fg[:, frames[0][0]:frames[0][1]])
        k = BODY_HEIGHT / (btm - t)
    else:
        _, ref = scale_rule
        k = scales[ref] * eye_gaps[ref] / first[2]
    scales[out] = k
    eye_gaps[out] = first[2]

    def body_center(a, b):
        _, _, left, right = main_body(fg[top:bottom, a:b])
        return (left + right) / 2

    # Olho em relação ao centro do corpo, nas poses em que ele foi achado:
    # vale para as poses sem olhos visíveis (a poça de tinta, um olho
    # fechado).
    found = [
        eye[1] - body_center(a, b)
        for (a, b), eye in zip(frames, eyes)
        if eye is not None
    ]
    eye_offset = sum(found) / len(found)

    pieces = []
    for (a, b), eye in zip(frames, eyes):
        sub = rgb[top:bottom, a:b]
        mask = fg[top:bottom, a:b]
        eye_x = body_center(a, b) + eye_offset if eye is None else eye[1]
        rgba = np.dstack([sub, mask * 255]).astype(np.uint8)
        # Média de área com alfa pré-multiplicado.
        pre = rgba.astype(np.float32)
        pre[..., :3] *= pre[..., 3:4] / 255
        w = max(1, round(sub.shape[1] * k))
        h = max(1, round(sub.shape[0] * k))
        small = np.stack(
            [
                np.asarray(
                    Image.fromarray(pre[..., c]).resize((w, h), Image.BOX)
                )
                for c in range(4)
            ],
            axis=-1,
        )
        alpha = small[..., 3]
        color = np.where(alpha[..., None] > 0, small[..., :3] * 255 / np.maximum(alpha[..., None], 1), 0)
        opaque = alpha >= 110
        img = np.dstack([np.clip(color, 0, 255), opaque * 255]).astype(np.uint8)
        pieces.append((img, eye_x * k))

    half = max(max(e, p.shape[1] - e) for p, e in pieces)
    width = int(np.ceil(half * 2)) + 2
    height = max(p.shape[0] for p, _ in pieces)
    sheet = Image.new("RGBA", (width * 4, height), (0, 0, 0, 0))
    for i, (p, e) in enumerate(pieces):
        img = Image.fromarray(p, "RGBA")
        sheet.paste(img, (i * width + round(width / 2 - e), 0), img)
    sheet.save(OUT / out, optimize=True)

    t, btm, _, _ = main_body(fg[top:bottom, frames[0][0]:frames[0][1]])
    base = round(btm * k)
    eye_row = round((first[0] - top) * k)
    print(f"{out}: 4 x {width}x{height}, base {base}, olhos {eye_row}, escala {k:.4f}")


def main():
    scales, eye_gaps = {}, {}
    for name, out, cuts, rule in SHEETS:
        process(name, out, cuts, rule, scales, eye_gaps)


if __name__ == "__main__":
    main()

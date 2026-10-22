"""Tratamento dos assets entregues em assets/phases/linked_list/new-assets.

Uso (a partir de Codigo/Game):
    python -I tools/linked_list/process_new_assets.py

Os originais em new-assets/ não são alterados; as versões tratadas vão para
as pastas definitivas da fase. Cada etapa está documentada na função dela.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

ROOT = Path("assets/phases/linked_list")
SRC = ROOT / "new-assets"

# Calibração do sprite atual do boss (boss/sprite.png, células de 300px):
# altura opaca média do idle = 235.5px nativos; pé (base do bbox) na linha
# 266.5 da célula. Ver vagoneiro_boss.dart (bossOpaqueHeightNative,
# bossFrameBottomPadNative).
BOSS_CELL = 300
BOSS_IDLE_HEIGHT = 235.5
BOSS_FOOT_ROW = 266


# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------

def load_rgba(name):
    return np.asarray(Image.open(SRC / name).convert("RGBA")).copy()


def save(arr, rel):
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(arr.astype(np.uint8), "RGBA").save(path, optimize=True)
    print(f"wrote {path} {arr.shape[1]}x{arr.shape[0]}")


def remove_checkerboard(rgba, keep_points=(), object_mask=None):
    """Remove o xadrez claro pintado no fundo (o gerador não exportou alfa).

    Fundo = pixels quase brancos e sem saturação (os dois tons do xadrez,
    ~236 e ~252, em quadrados de ~17px). Duas etapas:

    1. tudo o que é fundo **conectado à borda** sai;
    2. bolsões fechados (o laço da corrente, os furos entre os elos, o vão
       entre a chaminé e a rocha) saem quando ao menos metade dos pixels
       é cinza puro num dos dois tons do xadrez.

    A etapa 2 não distingue sozinha um bolsão de xadrez de um branco puro
    da própria arte (luva, núcleo do fogo). Para isso:
    * ``keep_points``: pontos (x, y) dentro de áreas brancas da arte que
      devem ficar — conferidos à mão no zoom;
    * ``object_mask``: máscara do mesmo objeto numa versão com alfa real
      (a doca normal, para a superaquecida): bolsões dentro dela ficam se
      estiverem cercados de brilho.
    """
    rgb = rgba[..., :3].astype(int)
    lo, hi = rgb.min(-1), rgb.max(-1)
    tone = rgb.mean(-1)
    bg_like = (lo >= 226) & (hi - lo <= 12)
    checker_pure = (hi - lo <= 3) & (
        (np.abs(tone - 236) <= 5) | (np.abs(tone - 252) <= 4)
    )

    labels, count = ndimage.label(bg_like)
    border = set(np.unique(
        np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]])
    ).tolist()) - {0}
    background = np.isin(labels, list(border))

    protected = {labels[y, x] for x, y in keep_points} - {0}
    for idx in range(1, count + 1):
        if idx in border or idx in protected:
            continue
        comp = labels == idx
        if comp.sum() < 15 or checker_pure[comp].mean() < 0.5:
            continue
        if object_mask is not None and object_mask[comp].mean() >= 0.5:
            # Dentro do objeto, só fica o branco cercado de brilho quente
            # (núcleo do fogo, vidro da lanterna, rachaduras incandescentes);
            # branco cercado de ferro escuro é xadrez visto pelo furo do elo.
            ring = ndimage.binary_dilation(comp, iterations=2) & ~comp
            if tone[ring].mean() > 150:
                continue
        background |= comp

    # Franja: pixels claros e dessaturados encostados no fundo (a borda da
    # arte foi suavizada contra o xadrez branco e ficou com um contorno
    # claro). Duas passadas de 1px.
    for _ in range(2):
        fringe = ndimage.binary_dilation(background) & ~background
        fringe &= (lo >= 175) & (hi - lo <= 28)
        background |= fringe

    out = rgba.copy()
    out[..., 3] = np.where(background, 0, 255)
    out[background, :3] = 0
    return out


def clean_alpha(rgba, floor=14, min_island=6):
    """Zera névoa de alfa baixo e pontinhos soltos de poucos pixels."""
    out = rgba.copy()
    a = out[..., 3]
    a[a < floor] = 0
    labels, count = ndimage.label(a > 0)
    if count:
        sizes = ndimage.sum(np.ones_like(labels), labels, index=np.arange(1, count + 1))
        small = np.isin(labels, np.where(sizes < min_island)[0] + 1)
        a[small] = 0
    out[a == 0, :3] = 0
    return out


def resize_rgba(rgba, scale):
    """Redimensiona com alfa pré-multiplicado (sem halo escuro nas bordas)."""
    img = Image.fromarray(rgba, "RGBA").convert("RGBa")
    w, h = img.size
    img = img.resize((max(1, round(w * scale)), max(1, round(h * scale))), Image.LANCZOS)
    out = np.asarray(img.convert("RGBA")).copy()
    out[out[..., 3] < 8] = 0
    return out


def split_frames(rgba, expected, min_gap=12):
    """Separa quadros de uma tira por colunas vazias de alfa.

    Componentes pequenos que caem num vão (estrelas, o quepe voando) ficam
    com o quadro mais próximo, porque o corte é feito pelos vãos largos
    entre os personagens, não por componente.
    """
    cols = (rgba[..., 3] > 0).any(0)
    runs, start = [], None
    for x, filled in enumerate(cols):
        if filled and start is None:
            start = x
        elif not filled and start is not None:
            runs.append([start, x])
            start = None
    if start is not None:
        runs.append([start, len(cols)])

    # Junta trechos separados por vãos pequenos até sobrarem `expected`.
    while len(runs) > expected:
        gaps = [runs[i + 1][0] - runs[i][1] for i in range(len(runs) - 1)]
        i = int(np.argmin(gaps))
        runs[i] = [runs[i][0], runs[i + 1][1]]
        del runs[i + 1]
    if len(runs) != expected:
        raise ValueError(f"esperava {expected} quadros, achei {len(runs)}")
    return [rgba[:, a:b] for a, b in runs]


def main_component_bbox(rgba):
    """Bbox do maior componente opaco (o corpo, sem estrelas/vapor soltos)."""
    labels, count = ndimage.label(rgba[..., 3] > 40)
    sizes = ndimage.sum(np.ones_like(labels), labels, index=np.arange(1, count + 1))
    main = labels == (int(np.argmax(sizes)) + 1)
    ys, xs = np.where(main)
    return xs.min(), ys.min(), xs.max(), ys.max()


def trim(rgba):
    ys, xs = np.where(rgba[..., 3] > 0)
    return rgba[ys.min(): ys.max() + 1, xs.min(): xs.max() + 1], xs.min(), ys.min()


def _fit_detached(frame, oy):
    """Traz para dentro da célula as peças soltas que passam do topo.

    Ex.: o quepe voando no 1º quadro da derrota. Só peças **separadas** do
    corpo descem — o corpo e os pés ficam onde o registro mandou — e descem
    o mínimo para caber, com 2px de folga.
    """
    limit = -oy + 2  # primeira linha do quadro que ainda cabe na célula
    labels, count = ndimage.label(frame[..., 3] > 0)
    if count == 0:
        return frame
    sizes = ndimage.sum(np.ones_like(labels), labels, index=np.arange(1, count + 1))
    main = int(np.argmax(sizes)) + 1
    out = frame.copy()
    for idx in range(1, count + 1):
        if idx == main:
            continue
        rows, cols = np.where(labels == idx)
        if rows.min() >= limit:
            continue
        shift = limit - rows.min()
        pixels = frame[rows, cols]
        out[rows, cols] = 0
        target = rows + shift
        inside = target < frame.shape[0]
        # Desenha a peça movida por cima do que já houver ali.
        out[target[inside], cols[inside]] = pixels[inside]
    return out


def _feet_centre_x(frame):
    """Centro x dos pés: média das colunas opacas nas 24 linhas de baixo do
    corpo. Registro estável entre poses — o apito tem uma nuvem de vapor
    presa ao corpo que puxaria o centro do bbox para o lado."""
    a = frame[..., 3] > 40
    ys = np.where(a.any(1))[0]
    bottom = ys.max()
    band = a[max(0, bottom - 24): bottom + 1]
    return float(np.where(band)[1].mean())


# Centro dos pés no idle do sprite.png (média das 6 colunas: 145..149).
BOSS_FEET_X = 147


def _place_frames(frames, scale):
    """Monta uma tira de células de 300px a partir de quadros recortados:
    escala única, base do corpo na linha 266, pés em [BOSS_FEET_X].

    Se algum quadro da tira passar da borda (a nuvem do apito, a mão do
    arremesso), a tira **inteira** recua o necessário — um deslocamento
    por fileira, como as poses do próprio sprite.png já têm, em vez de
    cortar a arte ou sacudir o corpo entre quadros."""
    scaled = [resize_rgba(trim(f)[0], scale) for f in frames]
    feet = [_feet_centre_x(f) for f in scaled]
    right = max(f.shape[1] - x for f, x in zip(scaled, feet))
    left = max(feet)
    feet_x = min(BOSS_FEET_X, BOSS_CELL - 2 - right)
    feet_x = max(feet_x, left + 2)
    sheet = np.zeros((BOSS_CELL, BOSS_CELL * len(frames), 4), np.uint8)
    for i, (frame, fx) in enumerate(zip(scaled, feet)):
        _, _, _, by1 = main_component_bbox(frame)
        ox = round(feet_x - fx)
        oy = BOSS_FOOT_ROW - by1
        frame = _fit_detached(frame, oy)
        top = int(np.where(frame[..., 3] > 0)[0].min())
        frame, oy = frame[top:], oy + top
        h, w = frame.shape[:2]
        sx0, sy0 = max(0, -ox), max(0, -oy)
        dx0, dy0 = max(0, ox), max(0, oy)
        cw = min(w - sx0, BOSS_CELL - dx0)
        ch = min(h - sy0, BOSS_CELL - dy0)
        if cw < w or ch < h:
            print(f"  aviso: quadro {i + 1} cortado em {w - cw}x{h - ch}px")
        cell = sheet[:, i * BOSS_CELL:(i + 1) * BOSS_CELL]
        src = frame[sy0:sy0 + ch, sx0:sx0 + cw]
        dst = cell[dy0:dy0 + ch, dx0:dx0 + cw]
        cell[dy0:dy0 + ch, dx0:dx0 + cw] = np.where(src[..., 3:4] > 0, src, dst)
    return sheet


def soco():
    """`boss/soco.png` (entregue antes, alfa real): grade 4x4 de 376px —
    fileira 0 pose de briga, 1 apito, 2 arremesso de corrente, 3 atordoado.
    Vira `boss/soco-grid.png`, 4x4 de 300px, na escala e na linha de pé do
    `sprite.png`. A escala sai da altura do corpo na fileira 0, coluna 0
    (a pose em pé mais próxima do idle)."""
    src = np.asarray(Image.open(ROOT / "boss/soco.png").convert("RGBA")).copy()
    src = clean_alpha(src, min_island=30)
    cell = 376
    cells = [[src[r * cell:(r + 1) * cell, c * cell:(c + 1) * cell] for c in range(4)]
             for r in range(4)]
    _, y0, _, y1 = main_component_bbox(trim(cells[0][0])[0])
    scale = BOSS_IDLE_HEIGHT / (y1 - y0 + 1)
    rows = [_place_frames(row, scale) for row in cells]
    print(f"  soco: escala {scale:.4f}")
    save(np.concatenate(rows, axis=0), "boss/soco-grid.png")


def boss_sheet(name, frames_expected, reference_frame, out_rel, keep_points=()):
    """Converte uma tira do boss para a grade do sprite.png (células 300).

    * escala: a altura do corpo no quadro de referência (pose em pé) vira os
      235.5px do idle atual, e o mesmo fator vale para todos os quadros da
      tira — o tamanho relativo entre poses é preservado;
    * registro vertical: a base do corpo (pés, ou o corpo deitado) cai na
      linha 266 da célula, a mesma linha de pé do sprite.png;
    * registro horizontal: centro do corpo no centro da célula.
    """
    rgba = clean_alpha(
        remove_checkerboard(load_rgba(name), keep_points=keep_points),
        min_island=30,
    )
    frames = split_frames(rgba, frames_expected)

    x0, y0, x1, y1 = main_component_bbox(frames[reference_frame])
    scale = BOSS_IDLE_HEIGHT / (y1 - y0 + 1)

    # Se algum quadro passar do topo da célula por poucos pixels, reduz a
    # tira toda até caber (até 3%, dentro da variação do próprio idle,
    # 233-241px). Acima disso, quem resolve é `_fit_detached`.
    worst = 0
    for frame in frames:
        t, _, _ = trim(frame)
        _, _, _, by1 = main_component_bbox(t)
        worst = max(worst, (by1 + 1) * scale - (BOSS_FOOT_ROW + 1) + 2)
    if 0 < worst and worst / (BOSS_FOOT_ROW + 1) <= 0.03:
        scale *= (BOSS_FOOT_ROW + 1) / ((BOSS_FOOT_ROW + 1) + worst)

    sheet = np.zeros((BOSS_CELL, BOSS_CELL * frames_expected, 4), np.uint8)
    for i, frame in enumerate(frames):
        frame, _, _ = trim(frame)
        frame = resize_rgba(frame, scale)
        bx0, _, bx1, by1 = main_component_bbox(frame)
        cx = (bx0 + bx1) / 2
        ox = round(BOSS_CELL / 2 - cx)
        oy = BOSS_FOOT_ROW - by1
        frame = _fit_detached(frame, oy)
        top = int(np.where(frame[..., 3] > 0)[0].min())
        frame, oy = frame[top:], oy + top
        h, w = frame.shape[:2]
        # Recorte defensivo: nada pode vazar para a célula vizinha.
        sx0, sy0 = max(0, -ox), max(0, -oy)
        dx0, dy0 = max(0, ox), max(0, oy)
        cw = min(w - sx0, BOSS_CELL - dx0)
        ch = min(h - sy0, BOSS_CELL - dy0)
        if cw < w or ch < h:
            print(f"  aviso: {name} quadro {i + 1} cortado em {w - cw}x{h - ch}px")
        cell = sheet[:, i * BOSS_CELL:(i + 1) * BOSS_CELL]
        src = frame[sy0:sy0 + ch, sx0:sx0 + cw]
        dst = cell[dy0:dy0 + ch, dx0:dx0 + cw]
        mask = src[..., 3:4] > 0
        cell[dy0:dy0 + ch, dx0:dx0 + cw] = np.where(mask, src, dst)
    print(f"  {name}: escala {scale:.4f}, {frames_expected} quadros")
    save(sheet, out_rel)


# ---------------------------------------------------------------------------
# Doca
# ---------------------------------------------------------------------------

def dock():
    """Doca normal e superaquecida no mesmo canvas 1536x1024.

    A normal já veio com alfa real; só limpa a névoa. A superaquecida veio
    com o xadrez pintado, que é removido. As duas compartilham composição,
    então a troca em jogo é uma troca de sprite sem reposicionar nada.
    """
    normal = clean_alpha(load_rgba("doca-v2.png"), min_island=30)
    heated = clean_alpha(
        remove_checkerboard(
            load_rgba("doca-v2-heated.png"),
            # Sem dilatação larga: o furo dos elos é transparente na doca
            # normal e precisa continuar contando como fundo aqui.
            object_mask=ndimage.binary_dilation(normal[..., 3] > 10, iterations=1),
        ),
        min_island=30,
    )
    # Furos da doca normal (miolo dos elos das correntes): na superaquecida
    # eles vieram pintados de cinza-claro em vez de xadrez puro, e o
    # critério do xadrez não os pega. Claro e dessaturado dentro de um furo
    # da versão normal = fundo.
    solid = normal[..., 3] > 10
    holes = ndimage.binary_fill_holes(solid) & ~solid
    rgb = heated[..., :3].astype(int)
    light = (rgb.min(-1) >= 140) & (rgb.max(-1) - rgb.min(-1) <= 30)
    hole_bg = ndimage.binary_dilation(holes, iterations=1) & light
    heated[hole_bg] = 0
    print(f"  doca heated: {int(hole_bg.sum())}px de fundo removidos dos furos")

    save(normal, "boss/doca-v2.png")
    save(heated, "boss/doca-v2-heated.png")
    # Linha do tampo (para posicionar o boss): primeira linha, de cima para
    # baixo, em que a largura opaca salta — mesmo critério do Módulo 14.
    for label, img in (("normal", normal), ("heated", heated)):
        widths = (img[..., 3] > 10).sum(1)
        top = int(np.argmax(widths > 700))
        print(f"  doca {label}: tampo começa na linha {top} (largura {widths[top]}px)")


# ---------------------------------------------------------------------------
# Correntes
# ---------------------------------------------------------------------------

def chains():
    """Grade 4x2 de elos em células quadradas, cada elo centrado.

    O original é 1536x1024 com os elementos em posições livres; o
    `ChainSegment` gira cada elo em volta do centro da célula, então o
    centro do desenho precisa ser o centro da célula.
    """
    src = clean_alpha(load_rgba("chains-v2.png"), min_island=4)
    cols, rows = 4, 2
    sh = src.shape[0] // rows
    # Fatia pelos vãos reais entre os elementos: os elos horizontais têm
    # meio-elos de engate nas pontas que passam do quarto da imagem.
    grid = [[trim(p)[0] for p in split_frames(src[r * sh:(r + 1) * sh], cols)]
            for r in range(rows)]
    biggest = max(max(p.shape[:2]) for row in grid for p in row)
    cell = int(np.ceil((biggest + 16) / 32) * 32)
    print(f"  correntes: célula {cell}px (maior elemento {biggest}px)")
    out = np.zeros((cell * rows, cell * cols, 4), np.uint8)
    for r in range(rows):
        for c in range(cols):
            piece = grid[r][c]
            h, w = piece.shape[:2]
            if h > cell or w > cell:
                raise ValueError(f"elo ({r},{c}) maior que a célula: {w}x{h}")
            # Centro pelo corpo do elo (maior componente), não pelas lascas.
            bx0, by0, bx1, by1 = main_component_bbox(piece)
            ox = round(cell / 2 - (bx0 + bx1) / 2)
            oy = round(cell / 2 - (by0 + by1) / 2)
            ox = min(max(ox, 0), cell - w)
            oy = min(max(oy, 0), cell - h)
            out[r * cell + oy:r * cell + oy + h, c * cell + ox:c * cell + ox + w] = piece
    save(out, "wagons/spritesheets/chains-v2.png")


# ---------------------------------------------------------------------------
# Viga do trilho
# ---------------------------------------------------------------------------

def rail():
    """Viga tileável: recorta a faixa útil e um número inteiro de períodos.

    O período (distância entre as presilhas) é medido por autocorrelação da
    própria arte, e o corte cai no meio de um vão entre presilhas, onde a
    viga é lisa — a emenda some no tile.
    """
    src = clean_alpha(load_rgba("rail-beam.png"), min_island=10)
    ys = np.where((src[..., 3] > 0).any(1))[0]
    band = src[ys.min(): ys.max() + 1]

    # Perfil de presilhas: colunas com mais pixels opacos na faixa.
    profile = (band[..., 3] > 0).sum(0).astype(float)
    profile -= profile.mean()
    ac = np.correlate(profile, profile, "full")[len(profile) - 1:]
    period = int(np.argmax(ac[150:600]) + 150)

    # Presilhas = picos do perfil; corte no meio entre duas.
    peaks = [x for x in range(1, len(profile) - 1)
             if profile[x] > profile.max() * 0.5
             and profile[x] >= profile[x - 1] and profile[x] >= profile[x + 1]]
    first = peaks[0]
    start = first + period // 2
    n = (band.shape[1] - start) // period

    # Refina o período pela menor diferença de cor na emenda.
    best = None
    for p in range(period - 4, period + 5):
        end = start + n * p
        if end >= band.shape[1]:
            continue
        diff = np.abs(band[:, start].astype(int) - band[:, end].astype(int)).sum()
        if best is None or diff < best[0]:
            best = (diff, p)
    period = best[1]
    tile = band[:, start: start + n * period]
    print(f"  viga: período {period}px, {n} períodos, emenda delta={best[0]}")
    save(tile, "wagons/spritesheets/rail-beam.png")


# ---------------------------------------------------------------------------
# Lava
# ---------------------------------------------------------------------------

def lava():
    """`new-lava-flor.png`: 6 quadros empilhados na vertical (2172px de
    largura), com alfa real — a faixa pedida.

    * **separação**: cada quadro termina onde a lava opaca acaba (a média
      de alfa da linha despenca de ~245 para <100); o brilho do quadro
      seguinte começa logo abaixo, já em alfa ~20, então cada quadro vai da
      base do anterior até a própria base;
    * **altura comum**: todos alinhados pela base da lava numa altura única
      (a do quadro mais alto); o que sobra em cima é transparente;
    * **topo**: o brilho começava num degrau de alfa ~20 (corte do
      gerador); as primeiras linhas recebem uma rampa até zero;
    * **tile**: as últimas 32 colunas são cruzadas sobre as primeiras, para
      a faixa repetir sem emenda (mais largo que isso deixava placas de
      crosta "fantasma" sobrepostas na emenda).

    Saída: os 6 quadros empilhados (1 coluna x 6 linhas), como foram
    entregues — numa linha só seriam 12.6 mil px de largura, acima do
    limite de textura de muitas GPUs.
    """
    src = load_rgba("new-lava-flor.png").astype(float)
    row_alpha = src[..., 3].mean(1)
    # A queda pode levar 2-3 linhas (246 -> 220 -> 20): a base é a primeira
    # linha abaixo de 100 logo depois de uma linha acima de 200.
    bottoms = []
    for r in range(1, len(row_alpha)):
        if row_alpha[r] < 100 and row_alpha[max(0, r - 3):r].max() > 200:
            if not bottoms or r - bottoms[-1] > 10:
                bottoms.append(r)
    if len(bottoms) != 6:
        raise ValueError(f"esperava 6 quadros de lava, achei {len(bottoms)}")

    tops = [0] + bottoms[:-1]
    height = max(b - t for t, b in zip(tops[1:], bottoms[1:]))
    fade = 24
    xf = 32

    frames = []
    for top, bottom in zip(tops, bottoms):
        top = max(top, bottom - height)
        band = src[top:bottom].copy()
        pad = np.zeros((height - band.shape[0], band.shape[1], 4))
        band = np.concatenate([pad, band], axis=0)
        ramp = np.ones(height)
        start = height - (bottom - top)
        ramp[start:start + fade] = np.linspace(0, 1, fade)
        band[..., 3] *= ramp[:, None]

        w = band.shape[1]
        t = np.linspace(0, 1, xf)[None, :, None]
        band[:, :xf] = band[:, :xf] * t + band[:, w - xf:] * (1 - t)
        frames.append(band[:, : w - xf])

    print(f"  lava: 6 quadros de {frames[0].shape[1]}x{height}, bases {bottoms}")
    save(np.clip(np.concatenate(frames, axis=0), 0, 255), "effects/lava-floor.png")


# ---------------------------------------------------------------------------
# Fundo (parallax)
# ---------------------------------------------------------------------------

# Colunas nativas do foreground-frame.png que viram o tile: fora delas ficam
# as torres altas das pontas (passam de 40% da altura), que, repetidas pelo
# tile espelhado, cobririam os vagões ao passar na frente da câmera.
FOREGROUND_CROP_X = (150, 1990)

# Névoa sobre as torres lilás claras dentro dos arcos do layer-mid: eram os
# pixels mais claros da tela, bem atrás dos vagões. Só entram áreas frias
# (sem lava/lanternas) cujo brilho local passa de MID_FOG_LUM, e só abaixo
# da linha MID_FOG_TOP (as estalactites do topo ficam como estão).
MID_FOG_COLOR = (34, 26, 48)
MID_FOG_STRENGTH = 0.6
MID_FOG_LUM = (70, 110)
MID_FOG_TOP = (280, 330)

# Foreground como silhueta contra a luz: menos saturação e menos brilho,
# para ler como plano da frente e não como chão onde se pisa.
FOREGROUND_DESATURATE = 0.45
FOREGROUND_DARKEN = 0.7

# Cor-para-alfa do layer-mid (ver white_to_alpha): rampas de "claro"
# (mínimo dos canais) e de "pouco saturado".
WHITE_KEY_LO = (115, 165)
WHITE_KEY_SAT = (55, 85)

# Fator em que as três camadas do fundo são entregues (ver supersample).
# Precisa bater com `backdropSupersample` em linked_list_fx_config.dart.
# 1.5 deixa a maior (foreground, 1840 -> 2760) abaixo de 4096px, o
# limite de textura de muitas GPUs.
BACKDROP_SUPERSAMPLE = 1.5


def _ramp(x, lo, hi):
    return np.clip((x - lo) / (hi - lo), 0, 1)


def calm_mid_highlights(rgba):
    """Puxa para ``MID_FOG_COLOR`` as áreas claras e frias do layer-mid.

    A máscara é o brilho **local** (média gaussiana dos pixels frios), não
    o do pixel, para cobrir a torre inteira — inclusive as sombras dela —
    em vez de pontilhar só os realces; depois é suavizada para não deixar
    contorno.
    """
    rgb = rgba[..., :3].astype(float)
    opaque = rgba[..., 3] > 0
    lum = rgb @ [0.299, 0.587, 0.114]
    cool = rgb[..., 2] >= rgb[..., 0] - 4
    pale = np.where(opaque & cool, lum, 0)
    local = ndimage.gaussian_filter(pale, 6) / np.maximum(
        ndimage.gaussian_filter(opaque.astype(float), 6), 1e-3)
    rows = _ramp(np.arange(rgba.shape[0]), *MID_FOG_TOP)[:, None]
    mask = ndimage.gaussian_filter(_ramp(local, *MID_FOG_LUM) * rows, 3)
    mask *= opaque & cool
    k = (MID_FOG_STRENGTH * mask)[..., None]
    out = rgba.copy()
    out[..., :3] = np.clip(rgb * (1 - k) + np.array(MID_FOG_COLOR) * k + 0.5, 0, 255)
    print(f"  layer-mid: névoa sobre {(mask > 0.05).mean():.1%} da área")
    return out


def despeckle_edges(rgba):
    """Tira os restos claros do xadrez nas bordas dos vãos do layer-mid.

    O recorte de :func:`backdrop` pega o xadrez puro (``lo >= 200``), mas o
    contorno da arte foi suavizado contra ele e ficou com pixels de
    transição, claros e quase sem saturação (~170-220, levemente lilás), que
    em jogo apareciam como pontos brancos soltos em volta dos arcos. Duas
    etapas:

    1. pixels claros encostados num vão saem, em até 4 passadas de 1px
       (a franja tem 1-3px);
    2. pontinhos claros isolados (até 12px) a menos de 4px de um vão, que
       não encostam nele, recebem a cor média da arte escura em volta.

    O limiar (``lo >= 150``) fica acima das estalactites lilás de verdade
    (``lo`` ~130-145), que continuam.
    """
    out = rgba.copy()
    rgb = out[..., :3].astype(int)
    lo, hi = rgb.min(-1), rgb.max(-1)
    light = (lo >= 150) & (hi - lo <= 45)
    removed = 0
    for _ in range(4):
        hole = out[..., 3] == 0
        edge = light & ~hole & ndimage.binary_dilation(hole)
        if not edge.any():
            break
        out[edge] = 0
        removed += int(edge.sum())

    hole = out[..., 3] == 0
    speck = light & ~hole & ndimage.binary_dilation(hole, iterations=4)
    labels, count = ndimage.label(speck)
    if count:
        sizes = ndimage.sum(speck, labels, index=np.arange(1, count + 1))
        speck &= np.isin(labels, np.where(sizes <= 12)[0] + 1)
    dark = ~hole & ~light
    for ch in range(3):
        values = np.where(dark, rgb[..., ch], 0).astype(float)
        mean = ndimage.uniform_filter(values, 5) / np.maximum(
            ndimage.uniform_filter(dark.astype(float), 5), 1e-3)
        out[..., ch] = np.where(speck, np.clip(mean + 0.5, 0, 255), out[..., ch])
    print(f"  layer-mid: {removed}px de franja clara removidos, "
          f"{int(speck.sum())}px de pontos recoloridos")
    return out


def white_to_alpha(rgba):
    """Desfaz a mistura com o branco nas áreas claras e frias do layer-mid.

    O gerador pintou a arte por cima do xadrez branco em vez de exportar
    alfa: nas bordas suaves e nos bolsões fechados (furos da balaustrada,
    rendilhado dos arcos, estalactites desbotadas) a cor final é a da arte
    misturada com branco, e esses pixels não encostam em nenhum vão para o
    recorte pegar. Em jogo eram as manchas e pontos brancos.

    "Cor para alfa" com chave branca, o mesmo da ferramenta do GIMP: um
    pixel ``c`` é lido como ``a * arte + (1 - a) * branco``, com
    ``a = max(255 - c) / 255``; a arte recuperada é escura e o pixel fica
    translúcido, mostrando o layer-far atrás. Só vale onde o pixel é claro
    e pouco saturado e com tom frio (lava e lanternas ficam), com rampa
    suave nos limiares para não marcar contorno.
    """
    rgb = rgba[..., :3].astype(float)
    a0 = rgba[..., 3].astype(float) / 255
    lo = rgb.min(-1)
    sat = rgb.max(-1) - lo
    cool = rgb[..., 2] >= rgb[..., 0] - 10
    weight = _ramp(lo, *WHITE_KEY_LO) * (1 - _ramp(sat, *WHITE_KEY_SAT)) * cool
    weight = ndimage.gaussian_filter(weight, 0.8)
    alpha = np.clip((255 - rgb).max(-1) / 255, 1e-3, 1)
    art = np.clip(255 - (255 - rgb) / alpha[..., None], 0, 255)
    new_a = a0 * (1 - weight + weight * alpha)
    # Mistura em pré-multiplicado, para a borda não escurecer a mais.
    premult = (rgb * (1 - weight[..., None]) + art * (weight * alpha)[..., None]) * a0[..., None]
    out = rgba.copy()
    out[..., :3] = np.clip(premult / np.maximum(new_a[..., None], 1e-3) + 0.5, 0, 255)
    out[..., 3] = np.clip(new_a * 255 + 0.5, 0, 255)
    out[out[..., 3] == 0, :3] = 0
    print(f"  layer-mid: branco desfeito em {(weight > 0.05).mean():.1%} da área")
    return out


def supersample(rgba, sharpen=True):
    """Amplia por ``BACKDROP_SUPERSAMPLE`` com Lanczos (em pré-multiplicado)
    e, opcionalmente, aplica um unsharp mask leve.

    Em jogo as camadas eram ampliadas ~1.4x pelo filtro bilinear da GPU,
    que borra arte que já vem suave do gerador. Entregando a camada maior
    e já nítida, o jogo passa a *reduzir* um pouco (``parallaxScale* /
    backdropSupersample`` no Dart), o que mantém o detalhe.
    """
    img = Image.fromarray(rgba, "RGBA").convert("RGBa")
    w, h = img.size
    img = img.resize(
        (round(w * BACKDROP_SUPERSAMPLE), round(h * BACKDROP_SUPERSAMPLE)),
        Image.LANCZOS,
    )
    pm = np.asarray(img).copy()
    if sharpen:
        rgb = np.asarray(Image.fromarray(pm[..., :3], "RGB").filter(
            ImageFilter.UnsharpMask(radius=1.4, percent=70, threshold=2)))
        # Sem halo: o unsharp sozinho estoura as bordas claras (eram os
        # pontos brancos novos). Cada canal fica preso ao mínimo/máximo da
        # vizinhança 3x3 da imagem antes do realce — a borda ganha
        # contraste, mas nenhum pixel fica mais claro que os vizinhos.
        base = pm[..., :3]
        lo = ndimage.minimum_filter(base, size=(3, 3, 1))
        hi = ndimage.maximum_filter(base, size=(3, 3, 1))
        rgb = np.clip(rgb, lo, hi)
        # Em pré-multiplicado a cor nunca passa do alfa.
        pm[..., :3] = np.minimum(rgb, pm[..., 3:4])
    out = np.asarray(Image.fromarray(pm, "RGBa").convert("RGBA")).copy()
    out[out[..., 3] < 8] = 0
    return out


def lanterns():
    """Imprime o centro das lanternas pintadas no far e no mid.

    Centroide do miolo amarelo-quente (r >= 230, g >= 170, b <= 170) de
    cada mancha; os valores vão para ``layerFarLanterns`` /
    ``layerMidLanterns`` em ``linked_list_fx_config.dart``. Lista também as
    manchas pequenas — rachaduras de lava passam no mesmo critério e foram
    descartadas olhando o recorte.

    Mede nos originais de ``new-assets/``, na resolução de origem: o
    unsharp mask de :func:`supersample` parte o miolo das lanternas em
    pedaços. O Dart multiplica por ``backdropSupersample``.
    """
    for name in ("layer-far", "layer-mid"):
        img = load_rgba(f"{name}.png").astype(int)
        r, g, b, a = (img[..., i] for i in range(4))
        core = (a > 0) & (r >= 230) & (g >= 170) & (b <= 170)
        labels, count = ndimage.label(ndimage.binary_dilation(core, iterations=3))
        print(name)
        for idx in range(1, count + 1):
            ys, xs = np.where((labels == idx) & core)
            if len(ys) >= 4:
                print(f"  ({xs.mean():.0f}, {ys.mean():.0f}) {len(ys)}px "
                      f"{xs.max() - xs.min() + 1}x{ys.max() - ys.min() + 1}")


def silhouette(rgba):
    """Dessatura e escurece a camada (alfa intacto)."""
    rgb = rgba[..., :3].astype(float)
    grey = (rgb @ [0.299, 0.587, 0.114])[..., None]
    rgb = rgb + (grey - rgb) * FOREGROUND_DESATURATE
    out = rgba.copy()
    out[..., :3] = np.clip(rgb * FOREGROUND_DARKEN + 0.5, 0, 255)
    out[out[..., 3] == 0, :3] = 0
    return out


def backdrop():
    """As três camadas do fundo (2137x736 de origem), entregues ampliadas
    por ``BACKDROP_SUPERSAMPLE`` e nítidas (:func:`supersample`).

    * ``layer-far``: veio opaca (RGB); só ganha o canal alfa;
    * ``layer-mid``: veio **sem alfa**, com o xadrez pintado nos vãos dos
      arcos — mas nos tons 255/215, não nos 236/252 que
      :func:`remove_checkerboard` reconhece. Aqui o critério é mais simples,
      porque a camada não tem branco próprio (lanternas e lava são quentes,
      saturadas): todo pixel claro e sem saturação é fundo, mais uma franja
      de 2px do contorno suavizado contra o branco, e os restos claros que
      sobram nas bordas (:func:`despeckle_edges`). Depois, névoa sobre as
      torres claras dos arcos (:func:`calm_mid_highlights`);
    * ``foreground-frame``: alfa real; limpa a névoa, corta as pontas
      (ver ``FOREGROUND_CROP_X``) e vira silhueta (:func:`silhouette`).

    As três são desenhadas com tile espelhado (``ParallaxLayer``), então
    não precisam emendar sozinhas.
    """
    far = load_rgba("layer-far.png")
    far[..., 3] = 255
    save(supersample(far), "background/layer-far.png")

    mid = load_rgba("layer-mid.png")
    rgb = mid[..., :3].astype(int)
    lo, hi = rgb.min(-1), rgb.max(-1)
    background = (lo >= 200) & (hi - lo <= 14)
    for _ in range(2):
        fringe = ndimage.binary_dilation(background) & ~background
        fringe &= (lo >= 150) & (hi - lo <= 26)
        background |= fringe
    # Pontinhos de xadrez presos entre pedras (menores que um quadrado).
    background = ndimage.binary_closing(background, iterations=1) | background
    mid[..., 3] = np.where(background, 0, 255)
    mid = clean_alpha(mid, min_island=20)
    print(f"  layer-mid: {background.mean():.1%} da área virou transparente")
    # O cor-para-alfa vem por último, já na resolução final: pega tanto a
    # mistura com o branco do original quanto o que o realce de
    # `supersample` tenha clareado.
    mid = calm_mid_highlights(despeckle_edges(mid))
    save(white_to_alpha(supersample(mid)), "background/layer-mid.png")

    fg = clean_alpha(load_rgba("foreground-frame.png"), floor=20, min_island=20)
    x0, x1 = FOREGROUND_CROP_X
    # Silhuetas chapadas: sem unsharp, que criaria halo nas bordas duras.
    save(supersample(silhouette(fg[:, x0:x1]), sharpen=False),
         "background/foreground-frame.png")


def main():
    import sys
    if "--only" in sys.argv:
        only = sys.argv[sys.argv.index("--only") + 1]
        globals()[only]()
        return
    boss_sheet("derrota.png", 6, reference_frame=1, out_rel="boss/derrota.png")
    # (870, 370): palma da luva branca no 3º quadro (girando a corrente),
    # um bolsão fechado de branco puro que o critério do xadrez pegaria.
    boss_sheet(
        "provocacao.png", 4, reference_frame=3, out_rel="boss/provocacao.png",
        keep_points=[(870, 370)],
    )
    dock()
    chains()
    rail()
    lava()
    soco()


if __name__ == "__main__":
    main()

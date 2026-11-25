"""Gera public/fonts/FightCodexPixel.ttf a partir da Press Start 2P do jogo.

A Press Start 2P (OFL) tem maiúsculas acentuadas quebradas: o Á sai sem acento
e o É/Í/Ó usam o desenho da minúscula. Aqui cada maiúscula acentuada é refeita
como letra base + o acento da própria minúscula da fonte, levantado acima da
altura de caixa. Nada é desenhado do zero. A fonte modificada é renomeada,
como a OFL pede para versões alteradas.

Uso: python3 -I tools/patch-font.py <PressStart2P-Regular.ttf> <saida.ttf>
"""
import sys

from fontTools.pens.pointInsidePen import PointInsidePen
from fontTools.pens.recordingPen import RecordingPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

src, out = sys.argv[1], sys.argv[2]
font = TTFont(src)
glyf = font['glyf']
cmap = font.getBestCmap()
gs = font.getGlyphSet()


def contours(name):
    pen = RecordingPen()
    gs[name].draw(pen)
    shapes, cur = [], []
    for op, args in pen.value:
        cur.append((op, args))
        if op in ('closePath', 'endPath'):
            shapes.append(cur)
            cur = []
    return shapes


def ys(shape):
    return [pt[1] for _, args in shape for pt in args]


def bounds(name):
    g = glyf[name]
    g.recalcBounds(glyf)
    return g.yMin, g.yMax


# Altura de caixa (topo do H) e altura de x (topo do x)
cap_top = bounds(cmap[ord('H')])[1]
x_top = bounds(cmap[ord('x')])[1]
pixel = (cap_top - bounds(cmap[ord('H')])[0]) / 7  # o H tem 7 pixels de altura

pares = {
    'Á': 'á', 'À': 'à', 'Â': 'â', 'Ã': 'ã', 'Ä': 'ä',
    'É': 'é', 'È': 'è', 'Ê': 'ê', 'Ë': 'ë',
    'Í': 'í', 'Ì': 'ì', 'Î': 'î', 'Ï': 'ï',
    'Ó': 'ó', 'Ò': 'ò', 'Ô': 'ô', 'Õ': 'õ', 'Ö': 'ö',
    'Ú': 'ú', 'Ù': 'ù', 'Û': 'û', 'Ü': 'ü',
    'Ñ': 'ñ',
}
feitos = []
for maiuscula, minuscula in pares.items():
    if ord(maiuscula) not in cmap or ord(minuscula) not in cmap:
        continue
    letra = {'Á': 'A', 'À': 'A', 'Â': 'A', 'Ã': 'A', 'Ä': 'A', 'É': 'E', 'È': 'E', 'Ê': 'E', 'Ë': 'E',
             'Í': 'I', 'Ì': 'I', 'Î': 'I', 'Ï': 'I', 'Ó': 'O', 'Ò': 'O', 'Ô': 'O', 'Õ': 'O', 'Ö': 'O',
             'Ú': 'U', 'Ù': 'U', 'Û': 'U', 'Ü': 'U', 'Ñ': 'N'}[maiuscula]
    # O acento: pixels da minúscula acentuada acima da altura de x (amostrados na grade da fonte)
    nome_min = cmap[ord(minuscula)]
    acento = []
    for linha in range(int(x_top // pixel), int(x_top // pixel) + 3):
        for coluna in range(0, 8):
            cx, cy = (coluna + 0.5) * pixel, (linha + 0.5) * pixel
            pp = PointInsidePen(gs, (cx, cy))
            gs[nome_min].draw(pp)
            if pp.getResult():
                acento.append((coluna * pixel, linha * pixel))
    if not acento:
        continue
    deslocar = (cap_top + pixel) - min(y for _, y in acento)  # um pixel de ar acima da maiúscula

    pen = TTGlyphPen(gs)
    gs[cmap[ord(letra)]].draw(pen)
    for x, y in acento:
        y += deslocar
        pen.moveTo((x, y))
        pen.lineTo((x, y + pixel))
        pen.lineTo((x + pixel, y + pixel))
        pen.lineTo((x + pixel, y))
        pen.closePath()
    glyf[cmap[ord(maiuscula)]] = pen.glyph()
    feitos.append(maiuscula)

# Abre espaço vertical para os acentos (o Windows recorta acima do usWinAscent)
topo = int(cap_top + pixel * 4)
os2, hhea = font['OS/2'], font['hhea']
os2.usWinAscent = max(os2.usWinAscent, topo)
os2.sTypoAscender = max(os2.sTypoAscender, topo)
hhea.ascent = max(hhea.ascent, topo)
font['head'].yMax = max(font['head'].yMax, topo)

# Renomeia a família (exigência da OFL para versões modificadas)
for rec in font['name'].names:
    if rec.nameID in (1, 3, 4, 6, 16):
        texto = rec.toUnicode()
        texto = texto.replace('Press Start 2P', 'FightCodex Pixel').replace('PressStart2P', 'FightCodexPixel')
        rec.string = texto
font['head'].checkSumAdjustment = 0
font.save(out)
print('refeitas:', ''.join(feitos))

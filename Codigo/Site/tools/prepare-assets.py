"""Copia e otimiza a arte do jogo para public/img.

Só lê do repositório do jogo (GAME_ASSETS); nunca escreve lá.
Uso: python3 -I tools/prepare-assets.py [caminho/para/Codigo/Game/assets] [pasta de snapshots]
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

from fontTools.ttLib import TTFont
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
GAME = Path(sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser(
    '~/Documentos/plmg-cc-2026-2-ti4-plug-cc-2026-2-ti4-group-14/Codigo/Game/assets'))
SNAPS = Path(sys.argv[2]) if len(sys.argv) > 2 else None
OUT = ROOT / 'public' / 'img'


def save(src: Path, dest: str, *, width=None, lossless=False, quality=86, crop=None):
    im = Image.open(src)
    im = im.convert('RGBA') if im.mode in ('RGBA', 'LA', 'P') else im.convert('RGB')
    if crop:
        im = im.crop(crop)
    if width and im.width > width:
        h = round(im.height * width / im.width)
        im = im.resize((width, h), Image.LANCZOS)
    out = OUT / dest
    out.parent.mkdir(parents=True, exist_ok=True)
    if lossless:
        im.save(out, 'WEBP', lossless=True, method=6)
    else:
        im.save(out, 'WEBP', quality=quality, method=6, alpha_quality=90)
    print(f'{dest:44} {im.size} {out.stat().st_size // 1024} KB')


def frame(src: Path, dest: str, frames: int, index=0, **kw):
    w, h = Image.open(src).size
    fw = w // frames
    save(src, dest, crop=(fw * index, 0, fw * (index + 1), h), **kw)


def copy(src: Path, dest: str):
    out = ROOT / 'public' / dest
    out.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(src, out)
    print(f'{dest:44} copied')


g = GAME
# Tela de título (camadas de parallax)
save(g / 'menu/camada-1-fundo.png', 'menu/ceu.webp', quality=84)
save(g / 'menu/camada-2-campus.png', 'menu/campus.webp')
save(g / 'menu/camada-3-frente.png', 'menu/frente.webp')
save(g / 'menu/menu-completo.png', 'menu/completo.webp', width=1200, quality=82)

# Biomas
save(g / 'phases/logica/temple/temple-sky.png', 'mundo/templo-ceu.webp', quality=82)
save(g / 'phases/logica/temple/temple-city.png', 'mundo/templo-cidade.webp')
save(g / 'phases/logica/source/temple-sky-act3.png', 'mundo/templo-ceu-ato3.webp', quality=82)
save(g / 'phases/linked_list/background/caverna-gotica-pixelart.png', 'mundo/caverna.webp', quality=84)
save(g / 'phases/binary_tree/background/sky-far.png', 'mundo/arvore-ceu.webp', quality=82)
save(g / 'phases/binary_tree/background/castles-mid.png', 'mundo/arvore-castelos.webp')
save(g / 'phases/grafos/background/clouds_far.png', 'mundo/grafos-nuvens-longe.webp', width=1672)
save(g / 'phases/grafos/background/clouds_near.png', 'mundo/grafos-nuvens-perto.webp', width=1672)
save(g / 'phases/grafos/islands/ilha_principal.png', 'mundo/grafos-ilha.webp', lossless=True)

# Heróis: estudante e forma de combate
for sid, pid, sheet in [('thiago', 'hero', 'player'), ('arthur', 'cavaleiro', 'player_cavaleiro'),
                        ('sofia', 'guardia', 'player_guardia')]:
    save(g / f'hub/students/{sid}_portrait.png', f'herois/{sid}-estudante.webp', quality=90)
    save(g / f'shared/player/portraits/{pid}_portrait.png', f'herois/{sid}-combate.webp', quality=90)
    save(g / f'shared/{sheet}/spritesheets/attack1_east.png', f'herois/{sid}-ataque.webp', lossless=True)
    save(g / f'shared/{sheet}/spritesheets/idle_east.png', f'herois/{sid}-parado.webp', lossless=True)

# Efeitos do herói (easter eggs)
save(g / 'shared/player/effects/particles/sword-slash-arc-east.png', 'fx/corte.webp', lossless=True)
save(g / 'shared/player/effects/particles/dash-trail-east.png', 'fx/dash.webp', lossless=True)

# Chefes
save(g / 'phases/logica/boss/idle.png', 'chefes/sentinela-parada.webp', lossless=True)
save(g / 'phases/grafos/boss/idle.png', 'chefes/cartografo-parado.webp', lossless=True)
save(g / 'phases/grafos/boss/teleporte.png', 'chefes/cartografo-teleporte.webp', lossless=True)
save(g / 'phases/linked_list/boss/sprite.png', 'chefes/vagoneiro-parado.webp', crop=(0, 0, 1800, 300), width=1200, quality=90)
frame(g / 'phases/binary_tree/boss/sprite.png', 'chefes/guardiao-raiz.webp', 4, width=420, quality=90)

# Professores do hub
for slug in ['felipe_belem', 'ilo', 'max', 'silvio']:
    save(g / f'hub/npcs/{slug}/{slug}_portrait.png', f'hub/{slug.replace("_", "-")}.webp', lossless=True)

# Conquistas
for a in ['ll', 'ab', 'lg', 'periodo_1', 'periodo_2', 'periodo_3', 'periodo_4']:
    save(g / f'achievements/conquista_{a}.png', f'conquistas/{a.replace("_", "-")}.webp', width=256, quality=88)

# Interface do jogo
for name in ['ui-painel-9slice', 'ui-divisor', 'ui-moldura-avatar', 'ui-moldura-avatar-selecionada',
             'ui-painel-ornamento']:
    copy(g / f'sobre/{name}.png', f'img/ui/{name.removeprefix("ui-")}.png')

# Ícone, fonte e sons
copy(g / 'shared/app_icon.png', 'img/icone.png')
copy(g / '../web/icons/Icon-192.png', 'favicon.png')
copy(g / 'fonts/press_start_2p/PressStart2P-Regular.ttf', 'fonts/PressStart2P-Regular.ttf')
subprocess.run([sys.executable, '-I', str(ROOT / 'tools/patch-font.py'),
                str(ROOT / 'public/fonts/PressStart2P-Regular.ttf'), str(ROOT / 'public/fonts/FightCodexPixel.ttf')], check=True)
(ROOT / 'public/fonts/PressStart2P-Regular.ttf').unlink()
_fonte = TTFont(ROOT / 'public/fonts/FightCodexPixel.ttf')
_fonte.flavor = 'woff2'
_fonte.save(ROOT / 'public/fonts/FightCodexPixel.woff2')
for s in ['ui_move', 'ui_confirm', 'ui_select', 'ui_open']:
    copy(g / f'ui/audio/{s}.mp3', f'audio/{s.replace("_", "-")}.mp3')

# Quadros renderizados pelo motor do jogo (ferramenta de snapshot, rodada numa cópia)
if SNAPS and (SNAPS / 'poster.png').exists():
    save(SNAPS / 'poster.png', 'gameplay/sentinela-poster.webp', quality=84)
    save(SNAPS / 'snap_test.png', 'gameplay/sentinela-ifelse.webp', width=1280, quality=84)
    save(SNAPS / 'vag_ins_95.png', 'gameplay/vagoneiro-inserir.webp', width=1280, quality=84)
    save(SNAPS / 'vag_rem.png', 'gameplay/vagoneiro-remover.webp', width=1280, quality=84)

# Celular em pé: recortes na resolução nativa só da faixa que aparece na tela (direção de arte via <picture media>).
# Painéis em pé (fases, fechamento): 600×941 em volta do ponto focal. Campus (janela quadrada): 941×941.
RECORTES = [
    ('mundo/templo-ceu', 0.5, 'retrato'), ('mundo/templo-cidade', 0.5, 'retrato'), ('mundo/caverna', 0.5, 'retrato'),
    ('mundo/arvore-ceu', 0.16, 'retrato'), ('mundo/arvore-castelos', 0.16, 'retrato'),
    ('mundo/grafos-nuvens-longe', 0.5, 'retrato'), ('mundo/grafos-nuvens-perto', 0.5, 'retrato'),
    ('mundo/templo-ceu-ato3', 0.5, 'retrato'),
    ('menu/ceu', 0.14, 'quadrado'), ('menu/campus', 0.14, 'quadrado'), ('menu/frente', 0.14, 'quadrado'),
]
for nome, foco, forma in RECORTES:
    origem = OUT / f'{nome}.webp'
    w, h = Image.open(origem).size
    largura = 600 if forma == 'retrato' else h
    x = round(foco * (w - largura))
    save(origem, f'{nome}-{forma}.webp', crop=(x, 0, x + largura, h), quality=84)

# Miniaturas dos professores (2× o tamanho exibido: 4,5rem de altura → 144 px)
for slug in ['felipe_belem', 'ilo', 'max', 'silvio']:
    src = g / f'hub/npcs/{slug}/{slug}_portrait.png'
    w, h = Image.open(src).size
    save(src, f'hub/{slug.replace("_", "-")}-mini.webp', width=round(w * 144 / h), quality=90)
# Rosto do Felipe Belém para a caixa de diálogo (2× os 4,5rem de largura → 144 px)
save(g / 'hub/npcs/felipe_belem/felipe_belem_portrait.png', 'hub/felipe-belem-rosto.webp', crop=(0, 0, 193, 279), width=144, quality=90)

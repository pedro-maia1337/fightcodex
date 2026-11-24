"""Gera assets/phases/linked_list/level/slots_config.json (Módulo 16).

Uso (a partir de Codigo/Game):
    python -I tools/linked_list/gen_slots_config.py

O layout é derivado de poucos números (largura da arena, espaçamento,
alturas) e da geometria medida da doca nova (`boss/doca-v2.png`), para que
mexer no espaçamento não exija recalcular âncoras de corrente à mão.
"""
import json
import math
from pathlib import Path

OUT = Path("assets/phases/linked_list/level/slots_config.json")

# --- Arena -------------------------------------------------------------------

# A altura continua 941 (lava, linha de morte e câmera presa embaixo). A
# largura cresceu para o espaçamento de 340px; as camadas novas do fundo
# (2137x736) são panoramas centralizados na arena, cada uma na sua escala.
CANVAS_W = 3200
CANVAS_H = 941

SLOT_COUNT = 8
SLOT_SPACING = 340
# Alturas do chão de cada slot (cabeça -> cauda); o slot 0 é recalculado
# pela doca. O player vai da cauda (7) para a cabeça (0): sobe, sobe até o
# ponto alto no slot 4 (575, o pico da lista, ~250px acima dos vales),
# desce em dois degraus e sobe de novo antes da doca. Degraus de 85-145px,
# nenhum acima de 150: com o pulo da fase (ápice 232px) todos saem num pulo
# simples; o duplo fica de folga para corrigir.
SLOT_Y = [790, 690, 815, 700, 575, 720, 820, 735]

# --- Doca (medida em doca-v2.png, ver process_new_assets.py) -----------------

DOCK_SCALE = 0.4                 # = bossDockRenderScale no código
DOCK_DECK_TOP_NATIVE = 544       # linha onde o tampo começa
DOCK_ROCK_RIGHT_NATIVE = 1481    # borda direita da rocha
DOCK_BOSS_X_NATIVE = 467.5       # onde o boss pisa no tampo (lado esquerdo)
DOCK_CHAIN_ROWS_NATIVE = (619, 710)  # centro das duas correntes que saem à esquerda
DECK_Y = 690                     # tampo da doca = pé visível do boss

# O slot 0 fica a 150px do boss: em pé no centro do vagão da cabeça, o
# player alcança o boss com a espada (alcance de 154px) sem precisar ir até
# a borda. O vagão encosta no começo do tampo e cobre as correntes da doca
# — a doca "engata" na cabeça da lista. A altura faz as correntes baterem
# no corpo do vagão.
# Ajuste: 130px (era 150). Com 150 sobrava um vão de ~10-20px entre o teto
# do vagão da cabeça (52px à direita do centro) e o pilar frontal do tampo
# da doca (nativo x=272 -> 2716px no mundo). Agora o vagão encosta na doca;
# o player é impedido de subir no tampo por uma DockBarrier (ver
# fx/dock_barrier.dart). A trilha inteira anda 20px junto, sem mudar o
# espaçamento entre os vagões.
SLOT0_TO_BOSS = 130
# Vagão de 84px (corpo de 21 a 105px acima do chão): com o chão 100px abaixo
# do tampo, as correntes da doca (30 e 66px abaixo do tampo) batem no corpo.
SLOT0_GROUND_BELOW_DECK = 100

DEATH_Y = 905
CHAIN_ATTACH_HEIGHT = 62  # altura do engate acima do chão do slot (80 x 0.78)

# Base da viga do trilho. Acima do topo das correntes de suspensão do slot
# mais alto (575 - 174 = 401), para que até o pico pendure de algum lugar.
RAIL_BOTTOM_Y = 340


def main():
    dock_left = CANVAS_W - DOCK_ROCK_RIGHT_NATIVE * DOCK_SCALE
    boss_x = dock_left + DOCK_BOSS_X_NATIVE * DOCK_SCALE
    slot0_x = boss_x - SLOT0_TO_BOSS
    slot_y = list(SLOT_Y)
    slot_y[0] = DECK_Y + SLOT0_GROUND_BELOW_DECK

    slots = []
    for i in range(SLOT_COUNT):
        slots.append({
            "index": i,
            "x": round(slot0_x - SLOT_SPACING * i, 1),
            "y": float(slot_y[i]),
            "next": i + 1 if i + 1 < SLOT_COUNT else None,
            "prev": i - 1 if i > 0 else None,
        })

    def attach(s):
        return {"x": s["x"], "y": s["y"] - CHAIN_ATTACH_HEIGHT}

    connections = []
    for a, b in zip(slots, slots[1:]):
        fa, tb = attach(a), attach(b)
        connections.append({
            "from": a["index"],
            "to": b["index"],
            "fromAnchor": fa,
            "toAnchor": tb,
            "distance": round(math.dist((fa["x"], fa["y"]), (tb["x"], tb["y"])), 1),
        })

    tail = slots[-1]
    tip = {"x": round(tail["x"] - 150, 1), "y": tail["y"] - CHAIN_ATTACH_HEIGHT - 20}
    to_anchor = attach(tail)

    config = {
        "canvas": {"width": CANVAS_W, "height": CANVAS_H, "source": "background/layer-far.png + layer-mid.png + foreground-frame.png"},
        "track": {
            "type": "linear_path",
            "orientation": "horizontal_zigzag",
            "slotCount": SLOT_COUNT,
            "startX": slots[0]["x"],
            "endX": tail["x"],
            "note": "Gerado por tools/linked_list/gen_slots_config.py . "
                    "Slot 0 (head) encosta nas correntes da doca do boss; slot 7 e a cauda (next = null).",
        },
        "slots": slots,
        "boss": {"x": round(boss_x, 1), "y": float(DECK_Y), "anchor": "visible_foot", "facing": "left"},
        "deathZone": {
            "type": "horizontal_line",
            "y": DEATH_Y,
            "note": "Logo acima da superficie da lava (effects/lava-floor.png); abaixo dela onPlayerDeath() dispara.",
        },
        # Os halos de lanterna em coordenada de mundo foram retirados: com a
        # arena mais larga e o parallax, eles não ficavam mais sobre as
        # lanternas pintadas no fundo (e já liam como discos chapados).
        "decorativeAnchors": {},
        "chainConnections": {
            "attachHeightAboveGround": CHAIN_ATTACH_HEIGHT,
            "note": "O boss nao tem segmento proprio: as correntes desenhadas na doca chegam ao slot 0.",
            "connections": connections,
            "endAnchors": [
                {
                    "id": "track_end",
                    "sprite": "left",
                    "tip": tip,
                    "chainToSlot": tail["index"],
                    "toAnchor": to_anchor,
                    "distance": round(math.dist((tip["x"], tip["y"]), (to_anchor["x"], to_anchor["y"])), 1),
                    "note": "Placa cravada na rocha a esquerda da cauda da lista.",
                }
            ],
        },
        "overheadRail": {
            "note": "Viga de onde os vagoes pendem (wagons/spritesheets/rail-beam.png).",
            "bottomY": RAIL_BOTTOM_Y,
            "fromX": 0,
            "toX": round(dock_left + 40, 1),
        },
        "lava": {"bottomY": CANVAS_H},
    }
    OUT.write_text(json.dumps(config, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"wrote {OUT}: dock_left={dock_left:.1f} boss_x={boss_x:.1f} slot0=({slot0_x:.1f},{slot_y[0]})")


if __name__ == "__main__":
    main()

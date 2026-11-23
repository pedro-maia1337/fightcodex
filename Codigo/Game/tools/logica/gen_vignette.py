"""Gera a vinheta da fase de Lógica (cantos violeta-escuros, centro limpo).

Uso (a partir de Codigo/Game):
    python -I tools/logica/gen_vignette.py

Escreve ``assets/phases/logica/ui/vignette.png`` (RGBA 640x360; o jogo
estica para a tela inteira com ``ImageVignette``).
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path("assets/phases/logica/ui/vignette.png")
W, H = 640, 360

# Cor das bordas: a sombra violeta do templo (logicShadeTint), mais escura.
EDGE = np.array([14, 7, 26], dtype=np.float64)


def main():
    y, x = np.mgrid[0:H, 0:W].astype(np.float64)
    nx = (x / (W - 1)) * 2 - 1
    ny = (y / (H - 1)) * 2 - 1
    # Elipse do tamanho da tela: 0 no centro, 1 nos meios das bordas.
    r = np.sqrt(nx**2 + ny**2 * 1.2)
    alpha = np.clip((r - 0.6) / 0.8, 0, 1) ** 1.7
    # Mais escuro embaixo (o abismo sob as pontes) que em cima (o HUD
    # precisa de contraste, mas não de breu).
    alpha *= 0.8 + 0.2 * (ny + 1) / 2
    rgba = np.zeros((H, W, 4), dtype=np.uint8)
    rgba[..., :3] = EDGE.astype(np.uint8)
    rgba[..., 3] = np.clip(alpha * 225, 0, 255).astype(np.uint8)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(rgba, "RGBA").save(OUT, optimize=True)
    print("vinheta:", OUT)


if __name__ == "__main__":
    main()

"""Gera a vinheta da fase de grafos (cantos azul-escuros, centro limpo).

Uso (a partir de Codigo/Game):
    python -I tools/grafos/gen_vignette.py

Escreve ``assets/phases/grafos/vignette/vignette.png`` (RGBA 640x360; o
jogo estica para a tela inteira).
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path("assets/phases/grafos/vignette/vignette.png")
W, H = 640, 360

# Cor das bordas: o azul do alto do céu, bem escuro.
EDGE = np.array([6, 12, 34], dtype=np.float64)


def main():
    y, x = np.mgrid[0:H, 0:W].astype(np.float64)
    nx = (x / (W - 1)) * 2 - 1
    ny = (y / (H - 1)) * 2 - 1
    # Elipse do tamanho da tela: 0 no centro, 1 nos meios das bordas.
    r = np.sqrt(nx**2 + ny**2 * 1.15)
    alpha = np.clip((r - 0.55) / 0.85, 0, 1) ** 1.6
    # Um pouco mais escuro em cima (céu) que em baixo (vazio).
    alpha *= 0.85 + 0.15 * (1 - (ny + 1) / 2)
    rgba = np.zeros((H, W, 4), dtype=np.uint8)
    rgba[..., :3] = EDGE.astype(np.uint8)
    rgba[..., 3] = np.clip(alpha * 235, 0, 255).astype(np.uint8)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(rgba, "RGBA").save(OUT, optimize=True)
    print("vinheta:", OUT)


if __name__ == "__main__":
    main()

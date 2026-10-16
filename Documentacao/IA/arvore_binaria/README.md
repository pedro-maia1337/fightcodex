# IA do Boss: Fase da Arvore Binaria

Na fase da arvore binaria, o boss escolhe por qual caminho da arvore o **Golpe da Raiz** vai descer (E-E, E-D, D-E ou D-D). Essa escolha e feita por uma **arvore de decisao CART** treinada para estimar a chance de acerto de cada caminho a partir do estado do jogador (posicao, velocidade, se esta no chao, no ar ou em dash, etc.). O boss usa o caminho com a maior chance.

## Notebook de treino

<a href="https://colab.research.google.com/drive/1nK53aQH5aiW0Ie8cPTUUoiM2R_x2i2us?usp=sharing">
  <img src="https://colab.research.google.com/assets/colab-badge.svg" alt="Abrir no Google Colab">
</a>

## Dataset

* **`dataset_golpe_da_raiz.xlsx`** - 27.132 registros (1.016 estados do jogador x 7 comportamentos de reacao x 4 caminhos do golpe). A coluna alvo e `acerto`. A planilha tambem traz o dicionario das colunas, a metodologia e a validacao.

## Como o dataset foi gerado

Foi usado o **Claude Code** para rodar a fase da arvore binaria varias vezes e capturar os parametros da fase (fisica do jogador, plataformas, tempos do golpe, trajetoria da bola de fogo e areas de acerto). Com esses parametros, cada combinacao de estado do jogador, comportamento e caminho do golpe foi executada e o resultado (acertou ou nao) foi registrado no dataset. Para garantir que os dados representam o jogo real, 261 episodios tambem foram executados no motor do jogo e o resultado coincidiu em todos eles.

O Claude foi usado para **automatizar a coleta desses recursos**, ou seja, as execucoes da fase e o registro dos dados. O treino do modelo foi feito no notebook acima.

## Uso no jogo

* Modelo exportado: `Codigo/Game/assets/phases/binary_tree/ai/arvore_cart.json`
* Codigo que usa o modelo: `Codigo/Game/lib/phases/binary_tree/boss/ai/`

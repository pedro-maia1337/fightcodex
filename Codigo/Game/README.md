# FightCodex: Codex das Estruturas

Jogo Flutter + Flame em que cada fase ensina uma estrutura de dados (lista encadeada, pilha, fila, árvore, tabela hash, grafo…), com bioma e boss próprios, acessíveis a partir de um hub central ("O Repositório").

Fases implementadas:

| id | Estrutura | Boss |
|---|---|---|
| `logica` | Lógica de Programação | A Sentinela do Fluxo |
| `linked_list` | Lista Encadeada | O Vagoneiro |
| `binary_tree` | Árvore Binária | O Guardião da Raiz |
| `grafos` | Grafos | O Cartógrafo Perdido |

## Estrutura

- `lib/menu/` e `assets/menu/`: tela inicial, layout e arte do menu.
- `lib/hub/` e `assets/hub/`: hub central acessado pela opção **Jogar**.
- `lib/shared/` e `assets/shared/`: o que vale para todas as fases (Player, HUD, efeitos, física, debug, contrato de fase).
- `lib/phases/<id>/` e `assets/phases/<id>/`: o que é de uma fase só.
- `lib/phases/phase_registry.dart`: lista de fases.

Guia completo, incluindo o passo a passo para adicionar uma fase: **[docs/ESTRUTURA.md](docs/ESTRUTURA.md)**.
Design da fase 1: [docs/phases/linked_list/boss-vagoneiro-design.md](docs/phases/linked_list/boss-vagoneiro-design.md).

## Rodando

```
flutter pub get
flutter run -d windows        # abre o menu inicial
flutter test                  # suíte completa (test/shared + test/phases/<id>)
```

Render sem janela da fase 1:

```
flutter test test/phases/linked_list/scene_snapshot_tool.dart --dart-define=SNAPSHOT_OUT=<arquivo.png>
```

Fase de lógica, com pontes controladas por cristais ao redor da Sentinela:

No jogo completo (`flutter run -t lib/main.dart`), converse com Felipe Belém no hub.
A aula de fundamentos leva à prova existente. Com nota 6 ou mais, a revisão libera
o botão **Enfrentar a Sentinela**. Ao vencer, a fase registra progresso e concede
as moedas da primeira conclusão, como as outras fases. Derrotas reiniciam no
checkpoint atual. A aula e a prova ficam no hub, antes do combate.

O hub com professores e provas usa SQLite nas plataformas nativas. Na configuração
atual do projeto, o navegador não carrega esse banco; use a arena isolada abaixo
para testar o combate no Firefox.

Para desenvolver ou testar apenas a arena:

```sh
flutter run -d edge -t lib/phases/logica/logic_app.dart
```

Para jogar no Firefox, execute o servidor e abra o endereço informado:

```sh
flutter run -d web-server --web-port 8087 -t lib/phases/logica/logic_app.dart
```

Golpeie os cristais para alternar as rotas altas e baixas das pontes. As plataformas
piscam por 1,2 segundo antes de perder sustentação, e os refúgios dos cristais são
permanentes. Cada cristal ativado também salva um checkpoint; cair custa uma vida
e retorna ao último refúgio ativado.

A Sentinela permanece no centro e alterna três ataques. No FOR, orbes numerados
explodem nas pontes em sequência; pule ou saia da região marcada. No IF/ELSE,
a esfera lê a altura do jogador: ponte baixa gera onda de choque, ponte alta gera
tiro mirado. O cristal cyan define qual lado da bifurcação causa dano.
No WHILE, golpeie o cristal laranja com J
para interromper os disparos e derrubar o escudo. Ao concluir cada padrão, aproveite
a janela de contra-ataque indicada no HUD.

Com metade da vida, a Sentinela escolhe os ataques conforme pausas, mudanças de
altura e tempo com o cristal laranja ativo, sem repetir um ataque mais de duas
vezes seguidas. Os ataques ficam um pouco mais rápidos, e uma ponte pode ser
bloqueada temporariamente, com aviso e uma rota alternativa disponível.

O cenário, os sprites, o controlador de câmera e os efeitos de combate são os
mesmos da fase original.
Use A/D ou as setas para andar, espaço para pular (duplo salto) e J para atacar,
com as teclas padrão. Os desafios são de movimentação e combate, sem questionários.

```sh
flutter test test/phases/logica
```

# Contexto, Problema e Justificativa

---

## Contexto

Estruturas de dados e algoritmos são a base do curso de Ciência da Computação e reaparecem em quase todas as disciplinas seguintes. Ainda assim, são conteúdos abstratos: relações entre elementos, ponteiros entre nós, balanceamento de árvores e ordem de visita em buscas em grafos. Em sala de aula, esses conceitos costumam chegar como texto, diagramas estáticos e exercícios de implementação, deixando de fora justamente o que há de mais difícil de enxergar: o comportamento dessas estruturas ao longo do tempo.

O **FightCodex: Codex das Estruturas** insere-se nesse cenário como um jogo educativo de ação e plataforma desenvolvido no Trabalho Interdisciplinar (TI 4) de Ciência da Computação da PUC Minas. Nele, o jogador vivencia a graduação dentro de uma recriação em pixel art do campus da PUC Minas, assiste a aulas ilustradas em quadro-negro com professores inspirados nos docentes reais das disciplinas, realiza provas e enfrenta quatro chefes cujos ataques executam diretamente estruturas de dados e algoritmos.

---

## Problema

Quando uma estrutura de dados é vista apenas de forma estática, o estudante tende a decorar definições sem desenvolver intuição sobre o custo das operações ou sobre o que ocorre na prática quando um ponteiro é perdido, quando uma árvore cresce de forma desbalanceada ou quando uma busca percorre vértices em determinada ordem. Faltam recursos complementares de estudo que apresentem essas estruturas em movimento e forneçam retorno imediato a quem tenta prever seu comportamento.

---

## Objetivos

### Objetivo geral

Desenvolver um jogo educativo que complemente o estudo de estruturas de dados e algoritmos, transformando cada estrutura em uma mecânica de jogo que o jogador precisa compreender para vencer.

### Objetivos específicos

* Criar um hub explorável (recriação em pixel art do campus da PUC Minas) com professores, colegas, aulas em quadro-negro, provas, loja, conquistas e mini-missões, conectando o conteúdo teórico às fases.
* Projetar quatro fases com chefes cujos ataques representam, literalmente, a execução de uma estrutura ou algoritmo: Lógica de Programação (*A Sentinela do Fluxo*: `if/else`, `for` e `while`), Lista Encadeada (*O Vagoneiro*: inserção, remoção, lista dupla, nó órfão e ciclo), Árvore Binária (*O Guardião da Raiz*: caminhos da árvore guiados por IA) e Grafos (*O Cartógrafo Perdido*: BFS, DFS e Dijkstra).
* Permitir jogar sem conexão com a internet por meio de persistência local em SQLite, com sincronização opcional da conta em servidor via fila *offline-first*.
* Disponibilizar uma API REST documentada (OpenAPI/Swagger) para autenticação JWT e persistência dos dados do jogador, progresso, respostas de provas, conquistas, inventário e slots de save.
* Aplicar aprendizado de máquina (árvore de decisão CART) ao comportamento de ataque do chefe da fase de Árvore Binária, validado contra o motor real do jogo.
* Divulgar o jogo por meio de um site estático e de um trailer de gameplay gerado por código.

---

## Justificativa

Jogos fornecem retorno imediato e convidam à repetição: perder para um chefe e tentar novamente faz parte da experiência, e não é tratado como fracasso. Quando a regra que derrota o jogador é a própria regra da estrutura de dados ("sem `next`, sem acesso"; "a BFS visita quem sai da fila primeiro"; ler a condição `if/else` no terminal para prever o lado do golpe), cada tentativa se torna uma prática deliberada do conceito. Além disso, a ambientação no campus da PUC Minas e a presença de professores inspirados nos docentes reais aproximam o jogo da rotina acadêmica dos estudantes.

---

## Publico-alvo

Estudantes dos primeiros períodos de Ciência da Computação e áreas afins, especialmente das disciplinas de Fundamentos de Programação e Algoritmos e Estruturas de Dados (AEDs), bem como professores que desejem utilizar um recurso complementar interativo em sala de aula ou como atividade de apoio.

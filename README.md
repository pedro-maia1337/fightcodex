# FightCodex - Jogo educativo de estruturas de dados e algoritmos

## Alunos integrantes da equipe

* Gabriel Evangelista Massara
* Gabriel Egídio Santos Beloni
* Pedro Henrique Cardoso Maia
* Thiago Aurélio Nunes Martins
* Gabriel Ferreira Pereira

## Professores responsaveis

* Cristiano Neves Rodrigues
* Ilo Amy Saldanha Rivero
* Pedro Henrique Ramos Costa
* Rosilane Ribeiro da Mota

## Resumo

O **FightCodex: Codex das Estruturas** é um jogo educativo de ação e plataforma que ensina estruturas de dados e algoritmos. O jogador vive a graduação em Ciência da Computação dentro de uma recriação em pixel art do campus da PUC Minas: conversa com professores e colegas, assiste a aulas ilustradas em quadro-negro, faz provas e enfrenta quatro chefes construídos em torno de estruturas e algoritmos — *A Sentinela do Fluxo* (lógica de programação), *O Vagoneiro* (lista encadeada), *O Guardião da Raiz* (árvore binária com IA) e *O Cartógrafo Perdido* (grafos: BFS, DFS e Dijkstra).

Desenvolvido com Flutter e Flame, o jogo roda em Windows, Android e outras plataformas, armazena tudo localmente em SQLite e funciona sem internet. A solução inclui também uma API REST em Java com Spring Boot, PostgreSQL, Flyway e autenticação JWT com sincronização *offline-first*, um modelo de árvore de decisão (CART) embarcado em um dos chefes e um site estático de divulgação com trailer gerado por código.

## Problema

O aprendizado de estruturas de dados e algoritmos envolve conceitos abstratos — como ponteiros entre nós, balanceamento de árvores e ordem de visita em grafos — difíceis de visualizar quando apresentados apenas por textos, diagramas estáticos e exercícios de implementação.

Quando a estrutura é vista apenas parada, o estudante tende a decorar definições sem desenvolver intuição sobre seu comportamento ao longo do tempo. O projeto busca oferecer um recurso complementar de estudo que mostre essas estruturas em movimento e forneça retorno imediato a quem tenta prever sua execução.

## Solucao proposta

A solução é um jogo educativo que combina exploração vista de cima no campus da PUC Minas (hub) com combate de plataforma em visão lateral nas arenas dos chefes. A campanha acompanha quatro períodos da graduação:

* **1º Período — Fundamentos (`logica`):** aula com o Prof. Felipe Belém e combate contra *A Sentinela do Fluxo* (`if/else`, `for` e `while` executados como golpes no Terminal).
* **2º Período — Lista Encadeada (`linked_list`):** aula com o Prof. Ilo e combate contra *O Vagoneiro* (vagões como nós reais, inserção na cabeça, remoção, lista dupla, nó órfão e ciclo de Floyd).
* **3º Período — Árvore Binária (`binary_tree`):** aula com o Prof. Max e combate contra *O Guardião da Raiz* (caminhos do golpe escolhidos por uma árvore de decisão CART treinada).
* **4º Período — Grafos (`grafos`):** aula com o Prof. Silvio e combate contra *O Cartógrafo Perdido* (ilhas flutuantes dinâmicas com teleporte na ordem de BFS, DFS e Dijkstra).

Os chefes "executam código": o ataque aparece em um terminal antes de acontecer, de modo que quem entende a estrutura consegue antecipar o golpe.

## Arquitetura da solucao

A solução é organizada em componentes integrados, com funcionamento *offline-first*:

* **Jogo (`Codigo/Game`):** desenvolvido em Dart com Flutter e Flame 1.38, reúne menus, 3 slots de save, 3 heróis, hub do campus (com grafo de navegação e Dijkstra), quatro fases, áudio, loja, mochila, conquistas e controles por teclado ou toque. Segue a regra de isolamento em que `lib/shared/` nunca importa nada de `lib/phases/`.
* **Armazenamento local e sincronização:** utiliza SQLite (`sqflite` / `sqflite_common_ffi`) com 43 migrações para persistir jogador, progresso, provas, conquistas, NPCs, saves e a fila `sync_pendente`. Preferências de áudio, controles e sessão ficam em `shared_preferences`.
* **API (`Codigo/Backend`):** desenvolvida em Java 25 com Spring Boot 4.1, disponibiliza API REST com PostgreSQL 17, 31 migrações Flyway, Spring Security com JWT e BCrypt, documentação OpenAPI/Swagger UI e execução via Docker Compose.
* **IA do chefe (`Documentacao/IA/arvore_binaria`):** simulador e gerador de dataset em Python (27.132 registros) validado em 261 episódios contra o motor real do jogo; o modelo CART treinado em scikit-learn é exportado em `arvore_cart.json`.
* **Site e divulgação (`Codigo/Site` e `Divulgacao`):** landing page estática em Astro 7, Tailwind CSS 4 e GSAP, além de trailer de gameplay renderizado por código com Node.js, Playwright e FFmpeg.

## Tecnologias utilizadas

* **Linguagens:** Dart, Java 25, SQL, Python, TypeScript e JavaScript.
* **Jogo:** Flutter, Flame 1.38, Flame Audio, `sqflite`, `sqflite_common_ffi`, `shared_preferences` e `http`.
* **Backend e banco de dados:** Spring Boot 4.1, Spring Security, JPA/Hibernate, JJWT 0.12, PostgreSQL 17, SQLite, Flyway e springdoc/Swagger UI.
* **IA e dados:** Python, scikit-learn (CART), pandas, NumPy e Google Colab.
* **Site e divulgação:** Astro 7, Tailwind CSS 4, GSAP, Node.js, Playwright e FFmpeg.
* **Ferramentas:** Git, GitHub, Docker, Docker Compose, Maven e LaTeX.

## Instruções de utilização

### Pré-requisitos

* Flutter (SDK Dart `^3.12`) instalado e configurado para Windows (ou Android).
* Docker e Docker Compose para executar o backend.
* Node.js 20 ou superior (opcional, para executar o site de divulgação).

### Executar o backend

Na raiz do repositório, execute:

```bash
cd Codigo/Backend
cp .env.example .env
```

Revise as configurações do arquivo `.env` (credenciais, porta e `JWT_SECRET`) e, com o Docker aberto, inicie os serviços:

```bash
docker compose up -d --build
```

Com a porta padrão `8080`, a documentação da API estará disponível em http://localhost:8080/swagger-ui.html.

### Executar o jogo

Em outro terminal, a partir da raiz do repositório:

```bash
cd Codigo/Game
flutter pub get
flutter run -d windows
```

No menu inicial, selecione **Jogar**, escolha um slot de save e um herói. Explore o hub, converse com os professores e colegas e acesse as aulas, provas e fases. Para liberar todas as fases durante testes, utilize `--dart-define=UNLOCK_ALL=true`. O backend é opcional para jogar offline e necessário apenas para cadastro, login e sincronização da conta.

### Controles

* **WASD ou setas:** movimentar.
* **Espaço:** pular (pulo duplo).
* **J:** atacar (combo de dois golpes).
* **C:** dash.
* **E:** interagir / falar.
* **Tab:** abrir mapa do campus e traçar rotas.
* **Q:** consultar mural de conquistas.
* **Esc:** abrir configurações.

### Testes

Na pasta `Codigo/Game`, execute a suíte completa (49 arquivos e 443 casos de teste):

```bash
flutter test
```

Para encerrar o backend, execute `docker compose down` na pasta `Codigo/Backend`.

## Estrutura do repositorio

* **`/Codigo`** - Código-fonte da solução. `Game` contém o jogo Flutter/Flame, seus assets, testes, scripts auxiliares e documentação interna; `Backend` contém a API Spring Boot, migrações Flyway e Docker Compose; `Site` contém a landing page em Astro, Tailwind CSS e GSAP.
* **`/Documentacao`** - Documentação acadêmica e técnica (`01-contexto-problema-justificativa.md`, `02-escopo-requisitos.md`) e documentação/dataset da IA da fase Árvore Binária (`IA/arvore_binaria/`).
* **`/Artefatos`** - Índice e armazenamento de atas, diagramas, especificações de fases, esquema de banco de dados e experimentos.
* **`/Divulgacao`** - Materiais de divulgação do projeto, incluindo trailer de gameplay gerado por código, capturas de tela e materiais de apresentação.

## Vídeos e Demonstrações do Projeto

Os vídeos de divulgação e as demonstrações da Sprint 4 estão em [`/Divulgacao/video`](Divulgacao/video/). Eles foram comprimidos para respeitar o limite de 100 MB por arquivo do GitHub.

*  Demonstração online (YouTube): [Assistir](https://youtu.be/LV3A4KJxQVk)
*  Versões em qualidade original (Google Drive):** [Acessar pasta](https://drive.google.com/drive/folders/1vN8ohCNIPw8PahQsP9sQzB2Nh6AsRAo3?usp=drive_link)

### Versões em qualidade original
As gravações originais, sem compressão, estão disponíveis externamente:

* Google Drive (arquivo `.zip`): [Acessar pasta](https://drive.google.com/drive/folders/1vN8ohCNIPw8PahQsP9sQzB2Nh6AsRAo3?usp=drive_link)
* YouTube: [Assistir demonstração](https://youtu.be/LV3A4KJxQVk)

> Para a melhor qualidade de imagem, recomendamos as versões do Google Drive.

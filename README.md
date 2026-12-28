<div align="center">

# FightCodex: Codex das Estruturas

**O chefe imprime o ataque antes de bater. Quem lê o código desvia primeiro.**

Um jogo de ação e plataforma em pixel art em que entender estruturas de dados e algoritmos é a estratégia para vencer.

![Flutter](https://img.shields.io/badge/Flutter-Flame-02569B?logo=flutter&logoColor=white)
![Spring Boot](https://img.shields.io/badge/Spring_Boot-4.1-6DB33F?logo=springboot&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-17-4169E1?logo=postgresql&logoColor=white)
![Plataformas](https://img.shields.io/badge/Windows_%7C_Android-jogável_offline-F2B632)
![Licença](https://img.shields.io/badge/licença-CC_BY_4.0-lightgrey)

[Vídeo](Divulgacao/video/divulgacao-final.mp4) · [Como jogar](#como-jogar) · [Instalação](#instalação) · [Arquitetura](#arquitetura)

<img src="Divulgacao/imagens/capa.jpg" alt="FightCodex: a Sentinela do Fluxo mostra o próximo golpe em um terminal" width="100%">

</div>

## Por que FightCodex

Ponteiros, árvores e grafos são difíceis de enxergar em um diagrama parado. No FightCodex eles se movem, atacam e podem ser derrotados.

- **Aprender é a vantagem.** Os golpes dos chefes são algoritmos em execução. Quem entende a estrutura antecipa o próximo movimento.
- **Resposta imediata.** Errou a leitura, perdeu vida. Cada nova tentativa é prática do conceito.
- **Joga sem internet.** O progresso fica no aparelho e sincroniza com a conta quando houver conexão.
- **Uma campanha completa.** Aulas em quadro-negro, provas, missões, loja, conquistas e um campus para explorar entre as lutas.

## Quatro chefes, quatro estruturas

| | |
|:---:|:---:|
| <img src="Divulgacao/imagens/sentinela.jpg" alt="Luta contra a Sentinela do Fluxo" width="420"><br>**A Sentinela do Fluxo**<br>Lógica: `if/else`, `for` e `while` viram golpes | <img src="Divulgacao/imagens/vagoneiro.png" alt="Luta contra o Vagoneiro" width="420"><br>**O Vagoneiro**<br>Lista encadeada: cada vagão é um nó, inserido ou removido durante a luta |
| <img src="Divulgacao/imagens/guardiao.jpg" alt="Luta contra o Guardião da Raiz" width="420"><br>**O Guardião da Raiz**<br>Árvore binária: um modelo de IA treinado escolhe o caminho do golpe | <img src="Divulgacao/imagens/cartografo.jpg" alt="Luta contra o Cartógrafo Perdido" width="420"><br>**O Cartógrafo Perdido**<br>Grafos: ele se teleporta na ordem de BFS, DFS e Dijkstra |

## Para quem é

- **Estudantes** que querem praticar algoritmos fora da lista de exercícios.
- **Professores e instituições** que buscam um apoio interativo para aulas de programação e estruturas de dados.
- **Jogadores** que gostam de lutas contra chefes e querem um desafio diferente.

## Como jogar

Escolha um dos três heróis, explore o campus, assista à aula, faça a prova e enfrente o chefe do período.

<img src="Divulgacao/imagens/aula.jpg" alt="Aula ilustrada em quadro-negro sobre variáveis" width="100%">

| Tecla | Ação | Tecla | Ação |
|---|---|---|---|
| `WASD` / setas | Mover | `E` | Interagir |
| `Espaço` | Pular (pulo duplo) | `Tab` | Mapa e rotas |
| `J` | Atacar | `Q` | Conquistas |
| `C` | Dash | `Esc` | Configurações |

No celular, os controles aparecem na tela.

## Instalação

### Jogo

Requer Flutter com Dart `^3.12.2`.

```bash
cd Codigo/Game
flutter pub get
flutter run -d windows
```

Para liberar todas as fases em testes, acrescente `--dart-define=UNLOCK_ALL=true`.

### API (opcional)

Só é necessária para cadastro, login e sincronização. Requer Docker.

```bash
cd Codigo/Backend
cp .env.example .env    # troque a senha e o JWT_SECRET
docker compose up -d --build
```

A documentação interativa fica em `http://localhost:8080/swagger-ui.html`.

### Site

```bash
cd Codigo/Site
npm install
npm run dev
```

### Testes

```bash
cd Codigo/Game
flutter test
```

## Arquitetura

<img src="Divulgacao/imagens/arquitetura.png" alt="Diagrama dos componentes: jogo, API, banco, IA e site" width="100%">

| Componente | Tecnologias | Papel |
|---|---|---|
| [Jogo](Codigo/Game) | Dart, Flutter, Flame, SQLite | Campus, fases, áudio, saves e fila de sincronização |
| [API](Codigo/Backend) | Java 25, Spring Boot, PostgreSQL, Flyway, JWT | Contas, progresso, provas, conquistas e inventário |
| [IA](Documentacao/IA/arvore_binaria) | Python, scikit-learn | Árvore de decisão embarcada no Guardião da Raiz |
| [Site](Codigo/Site) | Astro, Tailwind CSS, GSAP | Página de divulgação |

Cada fase é um módulo isolado, o que permite adicionar novas estruturas sem alterar o núcleo. O passo a passo está em [ESTRUTURA.md](Codigo/Game/docs/ESTRUTURA.md).

## Equipe

Criado por [Gabriel Massara](https://github.com/GabrielMassara), [Gabriel Beloni](https://github.com/gabrielbeloni06), [Pedro Maia](https://github.com/pedro-maia1337), [Thiago Martins](https://github.com/thiagoanm) e [Gabriel Ferreira](https://github.com/Ferreira502).

Orientação: Cristiano Neves Rodrigues, Ilo Amy Saldanha Rivero, Pedro Henrique Ramos Costa e Rosilane Ribeiro da Mota.

## Licença

Distribuído sob [Creative Commons Attribution 4.0](LICENSE). Ao reutilizar, mantenha os créditos à equipe.

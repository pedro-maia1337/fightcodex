# FightCodex - Jogo educativo de estruturas de dados e algoritmos

Template para Trabalhos Interdisciplinares (TI) do curso de Ciencia da Computacao. Este repositorio deve ser clonado e preenchido conforme as orientacoes de cada disciplina.

> **Orientacao importante:** preencha corretamente o arquivo `CITATION.cff`.
> O campo `title` deve seguir o mesmo titulo usado neste README:
> `"[SIGLA/Nome] - Descricao curta do projeto (ate 80 caracteres)"`.
> Adicione ou remova autores conforme a composicao da equipe.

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

O FightCodex propõe uma forma interativa de estudar estruturas de dados e algoritmos. O jogador explora um hub central, conversa com personagens, acessa conteúdos educativos e enfrenta desafios em fases temáticas.

Desenvolvido com Flutter e Flame, o jogo reúne cenários em pixel art, movimentação de plataforma, combate, efeitos visuais e sonoros e acompanhamento de progresso. A solução também possui armazenamento local e integração com uma API para autenticação e sincronização de dados da conta.

## Problema

O aprendizado de estruturas de dados e algoritmos envolve conceitos abstratos, como relações entre elementos, organização de nós e caminhos em grafos. Esses conteúdos podem ser difíceis de visualizar quando apresentados apenas por textos, diagramas estáticos e exercícios de implementação.

O projeto busca oferecer um recurso complementar de estudo que permita explorar esses conceitos por meio de interação, desafios e retorno visual.

## Solucao proposta

A solução é um jogo educativo que integra conteúdos de Computação a uma experiência de exploração e combate.

No hub central, o jogador encontra personagens com diálogos, aulas e quizzes. As fases apresentam ambientes e chefes associados aos temas estudados, combinando o conteúdo educativo com desafios de movimentação e ação.

## Arquitetura da solucao

A solução é organizada em três componentes principais:

* **Jogo:** desenvolvido em Dart com Flutter e Flame, é responsável pela interface, cenários, movimentação, colisões, combate, áudio e atividades educativas. O código é dividido em módulos de menu, hub, fases, configurações e recursos compartilhados.
* **Armazenamento local:** utiliza SQLite para persistir dados do jogador e permitir o uso de recursos locais sem conexão com o servidor. As preferências de áudio e controles são armazenadas com `shared_preferences`.
* **Backend:** desenvolvido em Java com Spring Boot, disponibiliza uma API REST para autenticação e gerenciamento de jogadores, progresso, respostas de quizzes, conquistas e inventário. Utiliza PostgreSQL para persistência, Flyway para migrações e Spring Security com JWT para autenticação.

## Tecnologias utilizadas

* **Linguagens:** Dart, Java e SQL.
* **Frameworks/Bibliotecas:** Flutter, Flame, Flame Audio, Spring Boot, Spring Web MVC, Spring Data JPA, Spring Security, Flyway, sqflite, sqflite_common_ffi, shared_preferences e http.
* **Banco de dados:** SQLite para armazenamento local e PostgreSQL para armazenamento no servidor.
* **Ferramentas:** Git, Docker, Docker Compose, Maven e Swagger UI.

## Instrucoes de utilizacao

## Instruções de utilização

### Pré-requisitos

* Flutter instalado e configurado.
* Ambiente preparado para executar aplicativos Flutter no Windows.
* Docker e Docker Compose para executar o backend.

### Executar o backend

Na raiz do repositório, execute:

```bash
cd Codigo/Backend
cp .env.example .env
```

Revise as configurações do arquivo `.env` e, com o Docker aberto, inicie os serviços:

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

No menu inicial, selecione **Jogar**. Explore o hub, interaja com os personagens e acesse as aulas, quizzes e fases. O backend é necessário para cadastro, login e sincronização da conta.

### Controles

* **WASD ou setas:** movimentar.
* **Espaço:** pular.
* **J:** atacar.
* **C:** dash.
* **E:** interagir.
* **Tab:** abrir mapa.
* **Q:** consultar conquistas.
* **Esc:** abrir configurações.

### Testes

Na pasta `Codigo/Game`, execute:

```bash
flutter test
```

Para encerrar o backend, execute `docker compose down` na pasta `Codigo/Backend`.

## Estrutura do repositorio

* **`/Codigo`** - Código-fonte da solução. A pasta `Game` contém o jogo Flutter, seus assets, testes e documentação interna. A pasta `Backend` contém a API Spring Boot, as migrações do banco de dados e a configuração do Docker Compose.
* **`/Documentacao`** - Documentação acadêmica e técnica, incluindo contexto do problema, justificativa, escopo e requisitos.
* **`/Artefatos`** - Espaço destinado a atas, canvas, diagramas, protótipos, especificações e demais artefatos produzidos.
* **`/Divulgacao`** - Espaço destinado a apresentações, vídeos, imagens e materiais de divulgação.

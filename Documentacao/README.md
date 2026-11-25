# Documentação do Projeto — FightCodex

Este diretório concentra a documentação acadêmica e técnica produzida ao longo do desenvolvimento do **FightCodex: Codex das Estruturas**, jogo educativo de ação e plataforma voltado ao ensino de estruturas de dados e algoritmos no Trabalho Interdisciplinar (TI 4) de Ciência da Computação da PUC Minas.

## Documentação básica

* **`01-contexto-problema-justificativa.md`** - Contexto, problema, objetivo geral, objetivos específicos, justificativa e público-alvo do FightCodex.
* **`02-escopo-requisitos.md`** - Escopo da solução, itens fora do escopo, requisitos funcionais, requisitos não funcionais, restrições e critérios de sucesso.

## Outros documentos do projeto

Além da documentação básica deste diretório, o repositório organiza registros técnicos e artefatos específicos nas pastas abaixo:

* **`IA/arvore_binaria/`** - Documentação (`README.md`) e planilha (`dataset_golpe_da_raiz.xlsx`) com o dataset de 27.132 registros, dicionário de colunas, metodologia e validação da árvore de decisão CART usada pela IA do chefe *O Guardião da Raiz*.
* **`../Codigo/Game/docs/ESTRUTURA.md`** - Arquitetura interna do jogo em Flutter e Flame, regra de isolamento entre `lib/shared/` e `lib/phases/` e contrato de fase (`PhaseDefinition` / `PhaseGame`).
* **`../Codigo/Game/docs/phases/`** - Documentos de design das fases e chefes (`logica/logica-design.md`, `linked_list/boss-vagoneiro-design.md`, `grafos/grafos-design.md`).
* **`../Codigo/Game/docs/BD-GAME.png` e `../Codigo/Game/docs/schema.sql`** - Diagrama entidade-relacionamento e esquema relacional do banco de dados compartilhado entre SQLite local e PostgreSQL da API.
* **`../Codigo/Backend/README.md`** - Instruções de configuração, autenticação JWT, migrações Flyway, execução via Docker Compose e acesso à documentação OpenAPI (`/swagger-ui.html`).

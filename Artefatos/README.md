# Artefatos do Projeto — FightCodex

Este diretório concentra os artefatos de apoio produzidos ao longo do desenvolvimento do **FightCodex: Codex das Estruturas**. Abaixo estão listados os principais artefatos do projeto e suas respectivas localizações no repositório.

## Organização dos artefatos

**Artefatos de gestão e reuniões:**

* Atas de reunião, acompanhamento de sprints e divisão de papéis da equipe (GameDev, Level Designer, Game Designer e Scrum Master) mantidos neste diretório conforme as entregas da disciplina.

**Artefatos técnicos:**

* **Diagrama e esquema de banco de dados:**
  * [`../Codigo/Game/docs/BD-GAME.png`](../Codigo/Game/docs/BD-GAME.png) - Diagrama entidade-relacionamento (DER) do modelo de dados compartilhado entre SQLite e PostgreSQL.
  * [`../Codigo/Game/docs/schema.sql`](../Codigo/Game/docs/schema.sql) - Esquema SQL base das tabelas do projeto.
* **Especificações de arquitetura e design de fases:**
  * [`../Codigo/Game/docs/ESTRUTURA.md`](../Codigo/Game/docs/ESTRUTURA.md) - Arquitetura do jogo, contrato de fase (`PhaseDefinition` / `PhaseGame`) e regras de organização do código.
  * [`../Codigo/Game/docs/phases/logica/logica-design.md`](../Codigo/Game/docs/phases/logica/logica-design.md) - Especificação da Fase 1 (Lógica de Programação — *A Sentinela do Fluxo*).
  * [`../Codigo/Game/docs/phases/linked_list/boss-vagoneiro-design.md`](../Codigo/Game/docs/phases/linked_list/boss-vagoneiro-design.md) - Especificação da Fase 2 (Lista Encadeada — *O Vagoneiro*).
  * [`../Codigo/Game/docs/phases/grafos/grafos-design.md`](../Codigo/Game/docs/phases/grafos/grafos-design.md) - Especificação da Fase 4 (Grafos — *O Cartógrafo Perdido*).
* **Experimentos e dataset de Inteligência Artificial:**
  * [`../Documentacao/IA/arvore_binaria/dataset_golpe_da_raiz.xlsx`](../Documentacao/IA/arvore_binaria/dataset_golpe_da_raiz.xlsx) - Dataset com 27.132 registros (1.016 estados × 7 comportamentos × 4 caminhos), dicionário de colunas, metodologia e validação da árvore de decisão CART.
  * [`../Documentacao/IA/arvore_binaria/README.md`](../Documentacao/IA/arvore_binaria/README.md) - Registro técnico do pipeline de simulação, treino no Google Colab e validação em 261 episódios no motor real do jogo.
  * [`../Codigo/Game/assets/phases/binary_tree/ai/arvore_cart.json`](../Codigo/Game/assets/phases/binary_tree/ai/arvore_cart.json) - Modelo CART exportado em JSON e embarcado na fase Árvore Binária.
* **Contrato da API:**
  * Especificação OpenAPI gerada automaticamente pelos controladores Spring Boot e navegável em `/swagger-ui.html` ao executar `Codigo/Backend`.

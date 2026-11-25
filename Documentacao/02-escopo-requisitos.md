# Escopo e Requisitos

---

## Escopo da solucao

A solução entregue é composta por um ecossistema integrado em torno do jogo educativo **FightCodex: Codex das Estruturas**:

* **Jogo multiplataforma (`Codigo/Game`):** aplicativo desenvolvido em Dart com Flutter e motor Flame 1.38, combinando exploração vista de cima no hub (campus da PUC Minas) com combate de plataforma em visão lateral em quatro fases temáticas (*Lógica de Programação*, *Lista Encadeada*, *Árvore Binária* e *Grafos*). Inclui menus, 3 slots de save, 3 heróis jogáveis, relógio e rotina do campus, diálogos, aulas interativas em quadro-negro, provas, celular, loja, mochila, 10 conquistas, mapa com navegação por Dijkstra, áudio, controles por teclado e toque, persistência local em SQLite e sincronização *offline-first*.
* **API REST (`Codigo/Backend`):** serviço em Java 25 com Spring Boot 4.1, Spring Security (JWT e BCrypt), PostgreSQL 17, 31 migrações Flyway, documentação OpenAPI/Swagger UI e orquestração com Docker Compose.
* **IA do chefe da Árvore Binária (`Documentacao/IA/arvore_binaria` e `assets/phases/binary_tree/ai/arvore_cart.json`):** simulador e gerador de dataset em Python (27.132 registros) e modelo de árvore de decisão CART treinado em scikit-learn e embarcado em JSON no jogo.
* **Site e divulgação (`Codigo/Site` e `Divulgacao`):** landing page estática em Astro 7, Tailwind CSS 4 e GSAP para apresentação e download do jogo, além de trailer de gameplay da fase Árvore Binária gerado por código (Node.js, Playwright e FFmpeg).

---

## Fora do escopo

* Modo multijogador online ou competitivo em tempo real.
* Execução do hub completo diretamente em navegador web (o hub depende do SQLite nativo; na web apenas as arenas isoladas são suportadas).
* Fases adicionais de outras estruturas de dados (como pilha, fila e tabela hash), previstas apenas como extensão futura pelo contrato `PhaseDefinition`/`PhaseGame`.
* Coleta empírica formal de métricas de aprendizado com turmas reais de graduação (prevista como trabalho futuro).

---

## Requisitos funcionais

| ID | Requisito | Prioridade | Observacoes |
| --- | --- | --- | --- |
| RF-001 | Permitir gerenciar até 3 slots de save locais e selecionar entre 3 heróis jogáveis (Thiago, Arthur e Sofia), com forma de estudante no campus e forma de combate nas arenas. | Alta | Espelhados na API via `/v1/save-slot` quando há conta conectada. |
| RF-002 | Disponibilizar hub explorável do campus da PUC Minas com relógio de dias letivos (segunda a sexta, 07:00 às 18:00), rotina de NPCs, diálogos com professores e colegas e mini-missões. | Alta | Inclui mapa interativo com traçado de rotas usando Dijkstra sobre grafo de navegação. |
| RF-003 | Oferecer aulas interativas em quadro-negro e provas de múltipla escolha (5 perguntas por disciplina, nota mínima 6) vinculadas a cada professor e fase. | Alta | Respostas persistidas no SQLite e sincronizadas em `/v1/resposta`. |
| RF-004 | Implementar progressão sequencial de campanha em 4 períodos (Fundamentos -> Lista Encadeada -> Árvore Binária -> Grafos) com névoa, selos e cinemáticas de desbloqueio. | Alta | Validada também no backend (`422` se a fase anterior não foi concluída). |
| RF-005 | Implementar a Fase 1 (Lógica de Programação — *A Sentinela do Fluxo*) em 3 atos (`if/else`, `for` e `while`), exibindo o código em execução nos painéis Terminal e Memória antes do golpe. | Alta | Permite ao jogador antecipar o ataque lendo o código. |
| RF-006 | Implementar a Fase 2 (Lista Encadeada — *O Vagoneiro*) com vagões representando nós reais (`next`/`prev`), inserção na cabeça, remoção, lista dupla, nó órfão e ciclo com detecção de Floyd. | Alta | Nenhum vagão é reposicionado fisicamente; apenas o conteúdo dos slots muda. |
| RF-007 | Implementar a Fase 3 (Árvore Binária — *O Guardião da Raiz*) com escolha de caminho do *Golpe da Raiz* (E-E, E-D, D-E, D-D) orientada por árvore de decisão CART treinada. | Alta | Inclui mecânica de Fúria com nós em chamas e inimigos em brasa. |
| RF-008 | Implementar a Fase 4 (Grafos — *O Cartógrafo Perdido*) com ilhas flutuantes giratórias, recálculo dinâmico de arestas e teleporte do chefe na ordem de BFS, DFS e Dijkstra. | Alta | HUD exibe fila, pilha ou heap conforme o ato. |
| RF-009 | Disponibilizar celular no hub com loja de itens (poções e espadas), mochila com 12 espaços, grupos estudantis e mural com 10 conquistas desbloqueáveis. | Média | Bônus de dano e vida aplicados nas arenas. |
| RF-010 | Permitir configuração de volumes (geral, música e efeitos), remapeamento de teclas (duas teclas por ação), alternância de controles por toque e gerenciamento de conta. | Média | Persistidas via `shared_preferences`. |
| RF-011 | Disponibilizar API REST para cadastro, login JWT, consulta/atualização de jogador, fases, progresso, respostas de provas, conquistas, inventário, itens e slots de save. | Alta | Documentada via OpenAPI/Swagger UI em `/swagger-ui.html`. |
| RF-012 | Sincronizar ações gravadas localmente (vitórias, respostas, conquistas e saves) em ordem de campanha por meio de fila *offline-first* (`sync_pendente`). | Alta | Falhas de rede não interrompem o jogo. |

---

## Requisitos nao funcionais

| ID | Requisito | Prioridade | Observacoes |
| --- | --- | --- | --- |
| RNF-001 | **Funcionamento offline-first:** o jogo deve operar integralmente sem conexão com a internet, gravando primeiro no SQLite local (43 migrações) e sincronizando quando houver conta e rede. | Alta | Implementado por `LocalDatabase` e `SyncService`. |
| RNF-002 | **Isolamento arquitetural:** o módulo `lib/shared/` não pode importar nada de `lib/phases/`, garantindo extensibilidade para novas fases sem alterar o núcleo. | Alta | Verificado automaticamente por `test/shared/phase_structure_test.dart`. |
| RNF-003 | **Segurança da API:** autenticação stateless com JWT (JJWT 0.12), senhas criptografadas com BCrypt e filtragem estrita de recursos pelo jogador autenticado. | Alta | Apenas `/v1/auth/**`, `POST /v1/player` e Swagger são públicos. |
| RNF-004 | **Integridade de banco de dados:** esquema gerenciado exclusivamente por migrações versionadas (Flyway no PostgreSQL e scripts SQL no SQLite), com validação estrita pelo Hibernate (`ddl-auto: validate`) e restrições `CHECK`. | Alta | Impede saldo/mortes negativos e limita slots de 1 a 3. |
| RNF-005 | **Portabilidade e deploy simplificado:** backend executável via Docker Compose com *healthcheck* do PostgreSQL antes da subida da API; jogo compilável para Windows e Android. | Média | Credenciais e segredo JWT externalizados em `.env`. |
| RNF-006 | **Fidelidade da IA:** o simulador usado para gerar o dataset da árvore CART deve reproduzir fielmente a física do motor real do jogo. | Alta | Validado em 261 episódios com 100% de concordância (`validacao_motor_real_test.dart`). |
| RNF-007 | **Acessibilidade e usabilidade:** controles responsivos por teclado e toque no jogo; no site de divulgação, som desligado por padrão e botão para pausar animações e atalhos (WCAG 2.1, critério 2.1.4). | Média | Fonte pixel `Press Start 2P` adaptada para acentuação em português. |
| RNF-008 | **Qualidade e testabilidade:** manutenção de análise estática (`flutter_lints`, Bean Validation) e suíte automatizada cobrindo lógica compartilhada, hub, fases e banco. | Alta | 49 arquivos e 443 casos de teste no jogo. |

---

## Restricoes

* **Prazo e contexto acadêmico:** desenvolvimento conduzido ao longo do semestre letivo do Trabalho Interdisciplinar (TI 4) de Ciência da Computação da PUC Minas por uma equipe de cinco estudantes.
* **Plataforma de persistência local:** o uso de SQLite nativo (`sqflite` / `sqflite_common_ffi`) restringe a execução do hub completo a ambientes desktop/mobile (Windows e Android), limitando o navegador web às arenas isoladas.
* **Tecnologias adotadas:** Flutter (Dart `^3.12`) com Flame 1.38 para o jogo; Java 25 com Spring Boot 4.1 e PostgreSQL 17 em Docker para a API; Python/scikit-learn para geração de dataset e treino da IA; Astro 7/Tailwind CSS 4/GSAP para o site.
* **Arquitetura de loop:** cada fase estende `PhaseGame` (um `FlameGame` próprio por fase), mantendo nomes herdados da primeira fase no `Player` (`currentSlotIndex`, `shoveToSlot`) para preservar compatibilidade com a suíte de testes.

---

## Criterios de sucesso

* Todas as quatro fases, o hub do campus, o sistema de aulas/provas, a loja, as conquistas e os 3 slots de save executando sem erros na build de Windows (e compatíveis com Android).
* Suíte automatizada do jogo (`flutter test`) aprovando todos os **443 casos de teste** distribuídos em 49 arquivos, incluindo:
  * Regra de isolamento entre `lib/shared/` e `lib/phases/` e coerência de assets/layout no `pubspec.yaml`.
  * Invariante da lista encadeada (nenhum vagão reposicionado após operações de inserção, remoção ou ciclo).
  * Alcançabilidade de todos os destinos do campus no grafo de navegação (cerca de 170 mil vértices e 650 mil arestas).
  * Concordância de 100% entre o simulador Python da IA e o motor real do jogo em 261 episódios.
* API REST inicializando via `docker compose up -d --build` com todas as 31 migrações Flyway aplicadas, validação de esquema aprovada pelo Hibernate, Swagger UI acessível e sincronização *offline-first* funcional com o jogo.
* Site de divulgação gerado com sucesso (`npm run build`) e trailer de gameplay renderizado de forma determinística a 1920×1080 e 60 fps.

# Tabela Hash — inventário inicial

Esta fase está em preparação. O material recebido contém somente imagens; ainda
não há um `HashTableGame`, definição de fase ou arquivo de layout salvo no
repositório. Por isso, ela ainda não aparece em `phaseRegistry`.

## Organização

- `assets/phases/hash_table/background/`: cenário e animação da cachoeira.
- `assets/phases/hash_table/boss/`: Guardião Hash e doca.
- `assets/phases/hash_table/characters/<nome>/`: sprites agrupados por
  personagem.
- `assets/phases/hash_table/effects/`: efeitos e partículas.
- `assets/phases/hash_table/tilemaps/`: composição da colmeia.
- `assets/phases/hash_table/tilemaps/layers/`: buckets, hazards, efeitos e
  paredes em camadas separadas.
- `lib/phases/hash_table/hash_table_assets.dart`: caminhos canônicos usados
  pelo futuro código da fase.

## Próximos passos para tornar a fase jogável

1. Salvar o layout em `assets/phases/hash_table/level/`.
2. Criar um jogo que estenda `PhaseGame`.
3. Criar `hash_table_phase.dart` com a `PhaseDefinition`.
4. Adicionar a definição em `phase_registry.dart`.
5. Conectar um ponto do hub à fase.

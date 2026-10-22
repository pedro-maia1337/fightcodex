import '../../shared/phases/phase_definition.dart';
import 'linked_list_assets.dart';
import 'vagoneiro_arena_game.dart';

/// Fase 1 — Lista Encadeada (Boss: O Vagoneiro).
const PhaseDefinition linkedListPhase = PhaseDefinition(
  id: 'linked_list',
  title: 'Lista Encadeada',
  bossName: 'O Vagoneiro',
  assetRoot: linkedListAssetRoot,
  levelConfigPath: linkedListLevelConfigPath,
  createGame: VagoneiroArenaGame.new,
  faseId: '3b0f5c1e-7a2d-4e8b-9f61-2c4d8a7e1b05',
  achievementId: 'f1a957f8-5fcb-4cc0-86b4-4e0b893a6cb9',
);

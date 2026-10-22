import '../../shared/phases/phase_definition.dart';
import 'grafos_assets.dart';
import 'grafos_game.dart';

const PhaseDefinition grafosPhase = PhaseDefinition(
  id: 'grafos',
  title: 'Grafos',
  bossName: 'O Cartógrafo Perdido',
  assetRoot: grafosAssetRoot,
  levelConfigPath: grafosLevelConfigPath,
  createGame: GrafosGame.new,
  faseId: '5e8d1a3f-9c4b-4b2e-a716-0f3c6d9e2a47',
);

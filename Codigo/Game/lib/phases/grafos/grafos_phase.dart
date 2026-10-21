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
);

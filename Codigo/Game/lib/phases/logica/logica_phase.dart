import '../../shared/phases/phase_definition.dart';
import 'logica_assets.dart';
import 'logica_game.dart';

const PhaseDefinition logicaPhase = PhaseDefinition(
  id: 'logica',
  title: 'Lógica de Programação',
  bossName: 'Sentinela do Fluxo',
  assetRoot: logicaAssetRoot,
  levelConfigPath: logicaLevelConfigPath,
  createGame: LogicaGame.new,
  faseId: '42b4d01c-266f-4b78-b29e-8ea05e5dd9b8',
  // Conquista "Fluxo Encerrado" (V36 local, V24 no backend).
  achievementId: 'bbb67014-0e21-4c85-aa1f-1e97c2ca0164',
);

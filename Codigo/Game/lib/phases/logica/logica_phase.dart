import '../../shared/phases/phase_definition.dart';
import 'logica_game.dart';

const PhaseDefinition logicaPhase = PhaseDefinition(
  id: 'logica',
  title: 'Lógica de Programação',
  bossName: 'Sentinela do Fluxo',
  assetRoot: 'phases/logica/',
  levelConfigPath: 'assets/phases/logica/level/logica_config.json',
  createGame: LogicaGame.new,
  faseId: '42b4d01c-266f-4b78-b29e-8ea05e5dd9b8',
);

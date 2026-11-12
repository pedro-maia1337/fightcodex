import 'duel/logic_duel_game.dart';

/// Entrada pelo hub; o aplicativo isolado continua disponível para desenvolver a fase.
class LogicaGame extends LogicDuelGame {
  LogicaGame({super.onExit, super.checkpoint, super.onRetry})
    : super(withBridgeArena: true);
}

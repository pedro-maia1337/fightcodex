import 'dart:developer' as developer;

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;

import '../database/conquista_repository.dart';
import 'phase_definition.dart';

/// The game a phase runs. Every phase's game extends this, so the app (and,
/// later, the hub) can start any phase and ask it the same questions
/// without knowing which structure it teaches.
///
/// Today each phase is its own [FlameGame]; the shared pieces (player, HUD,
/// fx, debug) are components the phase adds to itself.
abstract class PhaseGame extends FlameGame {
  /// The declaration this game was created from.
  PhaseDefinition get definition;

  /// Where the player (re)spawns, in world coordinates. Valid once the game
  /// has loaded.
  Vector2 get spawnPoint;

  /// The phase's victory condition — for a boss phase, the boss is defeated.
  bool get isCompleted;

  /// Conquista ganha agora, na primeira vez que a fase foi concluída. A tela
  /// mostra a animação de desbloqueio enquanto não for null.
  final ValueNotifier<Conquista?> unlockedAchievement = ValueNotifier(null);

  /// A fase chama quando [isCompleted] passa a valer: registra a conquista
  /// de [PhaseDefinition.achievementId] se o jogador ainda não a tinha.
  Future<void> onPhaseCompleted() async {
    final id = definition.achievementId;
    if (id == null) return;
    try {
      final unlocked = await const ConquistaRepository().unlock(id);
      if (unlocked != null) unlockedAchievement.value = unlocked;
    } catch (e, st) {
      developer.log('Falha ao registrar a conquista', name: 'PhaseGame', error: e, stackTrace: st);
    }
  }
}

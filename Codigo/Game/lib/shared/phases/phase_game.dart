import 'dart:developer' as developer;

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;

import '../database/conquista_repository.dart';
import '../database/progresso_repository.dart';
import '../player/player.dart';
import '../progression/progression_service.dart';
import '../save/save_slot_service.dart';
import 'phase_definition.dart';

/// The game a phase runs. Every phase's game extends this, so the app (and,
/// later, the hub) can start any phase and ask it the same questions
/// without knowing which structure it teaches.
///
/// Today each phase is its own [FlameGame]; the shared pieces (player, HUD,
/// fx, debug) are components the phase adds to itself.
abstract class PhaseGame extends FlameGame {
  PhaseGame({this.onExit});

  /// The declaration this game was created from.
  PhaseDefinition get definition;

  /// Where the player (re)spawns, in world coordinates. Valid once the game
  /// has loaded.
  Vector2 get spawnPoint;

  /// The phase's victory condition — for a boss phase, the boss is defeated.
  bool get isCompleted;

  /// Jogador ativo dentro da arena do boss (usado pela mochila para curar).
  Player? get activePlayer => world.children.whereType<Player>().firstOrNull;

  /// Conquista ganha agora, na primeira vez que a fase foi concluída. A tela
  /// mostra a animação de desbloqueio enquanto não for null.
  final ValueNotifier<Conquista?> unlockedAchievement = ValueNotifier(null);

  final ValueNotifier<ResultadoFase?> resultado = ValueNotifier(null);

  final ValueNotifier<bool> aguardandoSaida = ValueNotifier(false);

  /// O jogador foi derrotado e a fase espera ele escolher entre recomeçar
  /// e voltar ao hub (ver `PhaseDefeatOverlay`).
  final ValueNotifier<bool> derrotaPendente = ValueNotifier(false);

  void Function()? _recomecar;

  final void Function()? onExit;

  int _mortes = 0;
  int get mortes => _mortes;

  bool _concluida = false;

  void registrarMorte() {
    if (!_concluida) _mortes++;
  }

  Future<void> onPhaseCompleted() async {
    if (_concluida) return;
    _concluida = true;
    var resultado = ResultadoFase(mortes: _mortes, moedas: 0);
    try {
      resultado = await const ProgressoRepository().concluir(definition.faseId, _mortes);
    } catch (e, st) {
      developer.log('Falha ao salvar o progresso', name: 'PhaseGame', error: e, stackTrace: st);
    }
    resultado = resultado.comAreaLiberada(_registrarNaCampanha());
    // A conquista do período agora é liberada somente após concluir a prova com o professor no Hub.
    await SaveSlotService.instance.syncActiveSummaryFromState();
    this.resultado.value = resultado;
  }

  String? _registrarNaCampanha() {
    final campanha = ProgressionService.instance;
    final proxima = campanha.proxima(definition.faseId);
    final estavaFechada = proxima != null && !campanha.desbloqueada(proxima);
    campanha.registrarConclusao(definition.faseId);
    return estavaFechada && campanha.desbloqueada(proxima) ? campanha.nome(proxima) : null;
  }

  /// Chamado pela fase quando a cinemática de derrota termina: em vez de
  /// recomeçar sozinha, ela guarda [recomecar] e abre a janela de derrota.
  void oferecerRecomeco(void Function() recomecar) {
    if (_concluida || derrotaPendente.value) return;
    _recomecar = recomecar;
    derrotaPendente.value = true;
  }

  /// "Recomeçar a fase": fecha a janela e reinicia a luta.
  void recomecarFase() {
    final recomecar = _recomecar;
    if (!derrotaPendente.value || recomecar == null) return;
    _recomecar = null;
    derrotaPendente.value = false;
    recomecar();
  }

  /// "Voltar ao hub": fecha a janela e sai da fase.
  void sairAposDerrota() {
    if (!derrotaPendente.value) return;
    _recomecar = null;
    derrotaPendente.value = false;
    onExit?.call();
  }

  bool handleInteract() {
    if (unlockedAchievement.value != null) {
      unlockedAchievement.value = null;
      return true;
    }
    if (aguardandoSaida.value) {
      aguardandoSaida.value = false;
      onExit?.call();
      return true;
    }
    return false;
  }
}

import 'dart:async';

import 'package:flame/components.dart';

/// Esperas medidas em **tempo de jogo** (a soma dos `dt` que o componente
/// recebe), não em relógio de parede.
///
/// `Future.delayed` continua correndo com o jogo pausado (menu de
/// configurações) e ignora slow-motion; uma espera daqui só avança quando
/// o componente é atualizado. Quando o componente sai da árvore, as esperas
/// pendentes são liberadas — quem aguardava deve conferir `isRemoved` (ou o
/// próprio token de cancelamento) depois do `await`.
mixin GameTimeWaits on Component {
  double _gameTime = 0;
  final List<_PendingWait> _pending = [];

  /// Tempo de jogo acumulado por este componente, em segundos.
  double get gameTime => _gameTime;

  /// Completa depois de [seconds] de tempo de jogo.
  Future<void> waitGameTime(double seconds) {
    if (seconds <= 0) {
      return Future<void>.value();
    }
    final wait = _PendingWait(_gameTime + seconds);
    _pending.add(wait);
    return wait.completer.future;
  }

  /// Libera todas as esperas pendentes agora.
  void releaseGameWaits() {
    final pending = List.of(_pending);
    _pending.clear();
    for (final wait in pending) {
      wait.completer.complete();
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _gameTime += dt;
    if (_pending.isEmpty) {
      return;
    }
    final due = _pending.where((w) => w.deadline <= _gameTime).toList();
    if (due.isEmpty) {
      return;
    }
    _pending.removeWhere(due.contains);
    for (final wait in due) {
      wait.completer.complete();
    }
  }

  @override
  void onRemove() {
    releaseGameWaits();
    super.onRemove();
  }
}

class _PendingWait {
  _PendingWait(this.deadline);

  final double deadline;
  final Completer<void> completer = Completer<void>();
}

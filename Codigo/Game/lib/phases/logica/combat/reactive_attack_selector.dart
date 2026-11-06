import 'package:flame/components.dart';

enum ReactiveAttack { forLoop, ifElse, whileLoop }

/// Observa movimento real, sem trocar um ataque que já deu seu aviso.
class ReactiveAttackSelector {
  static const stillThreshold = 3.0;
  static const crystalThreshold = 8.0;
  static const heightMemory = 6.0;
  Vector2? _anchor;
  bool? _high;
  double _clock = 0;
  double stillTime = 0;
  double crystalTime = 0;
  final List<double> _heightChanges = [];
  ReactiveAttack? lastAttack;
  int consecutive = 0;
  int get heightChanges => _heightChanges.length;

  void observe(
    Vector2 position, {
    required bool orangeActive,
    required double dt,
  }) {
    _clock += dt;
    crystalTime = orangeActive ? crystalTime + dt : 0;
    if (_anchor == null || _anchor!.distanceToSquared(position) > 28 * 28) {
      _anchor = position.clone();
      stillTime = 0;
    } else {
      stillTime += dt;
    }
    final high = position.y < 580
        ? true
        : position.y >= 620
        ? false
        : _high;
    if (_high != null && high != null && high != _high) {
      _heightChanges.add(_clock);
    }
    _high = high;
    _heightChanges.removeWhere((time) => _clock - time > heightMemory);
  }

  bool _allowed(ReactiveAttack attack, bool orangeActive) =>
      !(lastAttack == attack && consecutive >= 2) &&
      (attack != ReactiveAttack.whileLoop || orangeActive);

  ReactiveAttack choose({required bool orangeActive}) {
    // Uma condição laranja deixada ativa tem prioridade; depois, altura e pausa.
    if (orangeActive &&
        crystalTime >= crystalThreshold &&
        _allowed(ReactiveAttack.whileLoop, orangeActive)) {
      return ReactiveAttack.whileLoop;
    }
    if (heightChanges > 0 && _allowed(ReactiveAttack.ifElse, orangeActive)) {
      return ReactiveAttack.ifElse;
    }
    if (stillTime >= stillThreshold &&
        _allowed(ReactiveAttack.forLoop, orangeActive)) {
      return ReactiveAttack.forLoop;
    }
    final alternatives = stillTime >= 1
        ? [ReactiveAttack.forLoop, ReactiveAttack.ifElse]
        : [ReactiveAttack.ifElse, ReactiveAttack.forLoop];
    return alternatives.firstWhere((attack) => _allowed(attack, orangeActive));
  }

  void record(ReactiveAttack attack) {
    consecutive = lastAttack == attack ? consecutive + 1 : 1;
    lastAttack = attack;
  }
}

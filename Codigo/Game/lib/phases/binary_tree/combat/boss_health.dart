// Vida e atos do boss da Árvore.

import 'dart:math' as math;

import 'tree_combat_config.dart';

enum BossHitResult { damaged, deflected, ignored }

class BossHealth {
  BossHealth({
    this.maxHp = treeBossMaxHp,
    this.actFloors = treeBossActFloors,
  }) : hp = maxHp;

  final int maxHp;

  final List<int> actFloors;

  int hp;

  int _act = 0;

  int get act => _act;

  double _exposedRemaining = 0;
  double _exposedTotal = 0;

  bool get isExposed => _exposedRemaining > 0;

  double get exposedFraction =>
      _exposedTotal <= 0 ? 0 : _exposedRemaining / _exposedTotal;

  double get fraction => hp / maxHp;

  bool get isDefeated => hp <= 0;

  int floorOf(int act) => act < actFloors.length ? actFloors[act] : 0;

  bool get actBroken => hp <= floorOf(_act);

  List<double> get thresholds => [for (final f in actFloors) f / maxHp];

  void expose(double seconds) {
    if (actBroken) {
      return;
    }
    _exposedRemaining = seconds;
    _exposedTotal = seconds;
  }

  void cover() => _exposedRemaining = 0;

  void tick(double dt) {
    if (_exposedRemaining > 0) {
      _exposedRemaining = math.max(0, _exposedRemaining - dt);
    }
  }

  BossHitResult hit(int amount, {bool pierce = false}) {
    if (actBroken || amount <= 0) {
      return BossHitResult.ignored;
    }
    if (!pierce && !isExposed) {
      return BossHitResult.deflected;
    }
    hp = math.max(floorOf(_act), hp - amount);
    if (actBroken) {
      cover();
    }
    return BossHitResult.damaged;
  }

  void beginAct(int index) {
    _act = index;
    cover();
  }

  void breakAct() {
    hp = math.min(hp, floorOf(_act));
    cover();
  }

  void reset() {
    hp = maxHp;
    _act = 0;
    cover();
  }
}

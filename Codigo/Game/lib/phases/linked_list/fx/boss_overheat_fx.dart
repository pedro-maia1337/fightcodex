import 'dart:math' as math;

import 'package:flame/components.dart';

import '../boss/vagoneiro_boss.dart';
import 'boss_dock.dart';
import 'linked_list_effects.dart';

/// Intervalo entre baforadas de vapor enquanto o boss está exposto.
const double bossOverheatPuffInterval = 0.2;

/// Leitura da janela `exposed` como "caldeira superaquecida": um chiado
/// quando a janela abre e vapor escapando dos ombros enquanto ela dura.
///
/// Só observa `boss.isExposed` — não abre, estende nem fecha a janela.
class BossOverheatFx extends Component {
  BossOverheatFx({
    required this.boss,
    required this.effectsParent,
    required this.onOverheat,
    this.dock,
  });

  /// Módulo 16: the dock whose heated twin fades in during the window.
  final BossDock? dock;

  final VagoneiroBoss boss;
  final Component effectsParent;

  /// Disparado uma vez na borda de subida da janela (som do chiado).
  final void Function() onOverheat;

  final math.Random _random = math.Random();
  bool _wasExposed = false;
  double _timer = 0;

  @override
  void update(double dt) {
    super.update(dt);
    final exposed = boss.isExposed;
    if (exposed && !_wasExposed) {
      onOverheat();
      _timer = 0;
    }
    _wasExposed = exposed;
    dock?.heated = exposed;
    if (!exposed) {
      return;
    }
    _timer -= dt;
    if (_timer > 0) {
      return;
    }
    _timer = bossOverheatPuffInterval;
    _emit();
  }

  Future<void> _emit() async {
    // Ombros e quepe: a parte de cima da silhueta, alternando os lados para
    // o vapor aparecer em volta do personagem e não só atrás dele.
    final side = _random.nextBool() ? 1 : -1;
    final origin = Vector2(
      boss.position.x + side * (62 + _random.nextDouble() * 34),
      boss.visibleFootY - 95 - _random.nextDouble() * 60,
    );
    final puff = await steamPuffBurst(origin);
    if (isRemoved) {
      return;
    }
    await effectsParent.add(puff);
  }
}

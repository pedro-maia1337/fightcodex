import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/text.dart';

import '../../../shared/player/player.dart';
import '../logica_fx_config.dart';
import 'temple_platform.dart';

/// Cada banco oferece uma rota alta e uma baixa. Só o cristal muda a escolha;
/// o boss pode forçar temporariamente a alternativa, sempre com aviso.
class BridgeBank {
  BridgeBank(this.platforms, {this.selected});

  static const warningDuration = 1.2;
  final List<TemplePlatform> platforms;
  TempleRoute? selected;
  TempleRoute? _pending;
  double _warningRemaining = 0;
  double _blockRemaining = 0;
  TempleRoute? _blocked;
  bool forceSolid = false;
  bool forceWarning = false;

  bool get changing => _warningRemaining > 0;
  bool get blocked => _blockRemaining > 0;
  TempleRoute? get activeRoute => changing && _blocked != null
      ? _blocked
      : _blocked == null
      ? selected
      : _other(_blocked!);
  static TempleRoute _other(TempleRoute route) =>
      route == TempleRoute.upper ? TempleRoute.lower : TempleRoute.upper;

  void select(TempleRoute route) {
    final visibleRoute = activeRoute;
    _blockRemaining = 0;
    _blocked = null;
    selected = visibleRoute;
    if (selected == route) {
      _warningRemaining = 0;
      _pending = null;
      sync();
      return;
    }
    if (selected == null) {
      selected = route;
    } else {
      _pending = route;
      _warningRemaining = warningDuration;
    }
    sync();
  }

  bool block() {
    if (selected == null || changing || blocked) return false;
    _blocked = selected;
    _blockRemaining = warningDuration + 4;
    // A rota atual permanece sólida durante todo o aviso.
    _pending = _other(selected!);
    _warningRemaining = warningDuration;
    sync();
    return true;
  }

  void update(double dt) {
    if (changing) {
      _warningRemaining = math.max(0, _warningRemaining - dt);
      if (!changing) {
        if (_blocked == null) selected = _pending;
        _pending = null;
      }
    }
    if (blocked) {
      _blockRemaining = math.max(0, _blockRemaining - dt);
      if (!blocked) {
        // O retorno da ponte também avisa antes de retirar a alternativa.
        selected = _other(_blocked!);
        final restore = _blocked!;
        _blocked = null;
        select(restore);
      }
    }
    sync();
  }

  void stabilize() {
    selected = activeRoute ?? TempleRoute.upper;
    _blocked = null;
    _blockRemaining = _warningRemaining = 0;
    _pending = null;
    forceWarning = false;
    sync();
  }

  void sync() {
    final active = activeRoute;
    for (final platform in platforms) {
      platform.enabled =
          platform.route == active ||
          (forceSolid &&
              platform.route == TempleRoute.upper &&
              !(blocked && !changing && _blocked == TempleRoute.upper));
      platform.warning =
          (changing && platform.enabled) ||
          (forceWarning && platform.route == TempleRoute.upper);
    }
  }
}

class BridgeCrystal extends TempleCheckpoint {
  BridgeCrystal({
    required this.index,
    required this.player,
    required super.position,
    required super.active,
  });

  final int index;
  final Player player;
  @override
  Color get crystalColor => index < 2 ? logicCyan : logicAmber;
  final TextPaint _hint = TextPaint(
    style: const TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: 8,
      color: logicCyanHot,
      shadows: [
        Shadow(color: Color(0xFF1B0F2E), offset: Offset(1, 1), blurRadius: 2),
      ],
    ),
  );
  double cooldown = 0;

  @override
  Future<void> onLoad() async {
    await add(
      RectangleHitbox(
        position: Vector2(-20, -76),
        size: Vector2(40, 68),
        isSolid: true,
        collisionType: CollisionType.passive,
      ),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    cooldown = math.max(0, cooldown - dt);
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (!player.controlsLocked &&
        !player.isDefeated &&
        (player.position.x - position.x).abs() < 120 &&
        (player.position.y - position.y).abs() < 110) {
      _hint.render(
        canvas,
        'GOLPEIE PARA TROCAR',
        Vector2(0, -94),
        anchor: Anchor.center,
      );
    }
  }
}

class LogicBridgeArena extends Component {
  LogicBridgeArena({
    required this.player,
    required this.onActivated,
    this.checkpoint = 0,
  });

  static const width = 2400.0;
  static const centerX = width / 2;
  static const centerWidth = 400.0;
  static Vector2 spawnFor(int checkpoint) => Vector2(switch (checkpoint) {
    1 => 710,
    2 => 1690,
    3 => 2260,
    _ => 140,
  }, logicFloorTop);

  final Player player;
  final void Function(BridgeCrystal) onActivated;
  int checkpoint;
  final List<TemplePlatform> refuges = [];
  final List<BridgeBank> banks = [];
  final List<BridgeCrystal> crystals = [];
  double _blockCooldown = 0;
  bool stable = false;
  bool cyanActive = false;
  bool orangeActive = true;
  bool _middlePowered = false;
  double _middleGrace = 0;

  @override
  Future<void> onLoad() async {
    refuges.addAll([
      TemplePlatform(x: 0, top: 660, width: 300),
      TemplePlatform(x: 640, top: 660, width: 180),
      TemplePlatform(x: 1580, top: 660, width: 180),
      TemplePlatform(x: 2100, top: 660, width: 300),
    ]);
    banks.addAll([
      BridgeBank([
        TemplePlatform(
          x: 350,
          top: 570,
          width: 150,
          route: TempleRoute.upper,
          suspended: true,
        ),
        TemplePlatform(
          x: 530,
          top: 540,
          width: 150,
          route: TempleRoute.upper,
          suspended: true,
        ),
        TemplePlatform(x: 360, top: 700, width: 220, route: TempleRoute.lower),
      ]),
      BridgeBank([
        TemplePlatform(
          x: 860,
          top: 555,
          width: 140,
          route: TempleRoute.upper,
          suspended: true,
        ),
        TemplePlatform(x: 850, top: 720, width: 150, route: TempleRoute.lower),
      ]),
      BridgeBank([
        TemplePlatform(
          x: 1400,
          top: 555,
          width: 140,
          route: TempleRoute.upper,
          suspended: true,
        ),
        TemplePlatform(x: 1400, top: 720, width: 150, route: TempleRoute.lower),
      ], selected: TempleRoute.upper),
      BridgeBank([
        TemplePlatform(
          x: 1720,
          top: 540,
          width: 150,
          route: TempleRoute.upper,
          suspended: true,
        ),
        TemplePlatform(
          x: 1900,
          top: 570,
          width: 150,
          route: TempleRoute.upper,
          suspended: true,
        ),
        TemplePlatform(x: 1820, top: 700, width: 220, route: TempleRoute.lower),
      ]),
    ]);
    if (checkpoint > 0) {
      for (final index in controlledBanks(checkpoint)) {
        banks[index].select(TempleRoute.upper);
      }
    }
    for (final bank in banks) {
      bank.sync();
    }
    await addAll([...refuges, for (final bank in banks) ...bank.platforms]);
    for (var i = 0; i < refuges.length; i++) {
      final refuge = refuges[i];
      final index = i;
      final crystal = BridgeCrystal(
        index: index,
        player: player,
        position: Vector2(
          refuge.position.x +
              (index == 0
                  ? 220
                  : index.isEven
                  ? 80
                  : refuge.size.x - 65),
          logicFloorTop,
        ),
        active: () => index < 2 ? cyanActive : orangeActive,
      );
      crystals.add(crystal);
      await add(crystal);
    }
  }

  int primaryBank(int crystal) => switch (crystal) {
    1 => 1,
    2 => 2,
    _ => crystal,
  };
  List<int> controlledBanks(int crystal) => switch (crystal) {
    1 => [0, 1],
    2 => [2, 3],
    _ => [crystal],
  };

  bool activate(BridgeCrystal crystal) {
    if (stable ||
        player.controlsLocked ||
        player.isDefeated ||
        crystal.cooldown > 0 ||
        !crystals.contains(crystal)) {
      return false;
    }
    final controlled = controlledBanks(crystal.index);
    if (controlled.any((index) => banks[index].changing)) return false;
    final selected = banks[primaryBank(crystal.index)].activeRoute;
    final route = selected == TempleRoute.upper
        ? TempleRoute.lower
        : TempleRoute.upper;
    for (final index in controlled) {
      banks[index].select(route);
    }
    if (crystal.index < 2) {
      cyanActive = !cyanActive;
    } else {
      orangeActive = !orangeActive;
    }
    setMiddleSolid(cyanActive);
    crystal.cooldown = 0.9;
    checkpoint = crystal.index;
    onActivated(crystal);
    return true;
  }

  /// O chão consultado pelos projéteis é o mesmo que sustenta o personagem.
  double? surfaceYAt(double x) {
    if (x >= centerX - centerWidth / 2 && x <= centerX + centerWidth / 2) {
      return logicFloorTop;
    }
    double? top;
    for (final platform in [
      ...refuges,
      for (final bank in banks) ...bank.platforms,
    ]) {
      if (platform.isSolid &&
          x >= platform.position.x &&
          x <= platform.position.x + platform.size.x) {
        if (top == null || platform.platformTopY < top) {
          top = platform.platformTopY;
        }
      }
    }
    return top;
  }

  void setMiddleSolid(bool powered) {
    if (_middlePowered && !powered) _middleGrace = BridgeBank.warningDuration;
    _middlePowered = powered;
    if (powered) _middleGrace = 0;
    for (final index in [1, 2]) {
      banks[index].forceSolid = powered || _middleGrace > 0;
      banks[index].forceWarning = !powered && _middleGrace > 0;
      banks[index].sync();
    }
  }

  bool blockApproach(double playerX) {
    if (stable || _blockCooldown > 0) return false;
    final bank = banks[playerX < centerX ? 1 : 2];
    if (!bank.block()) return false;
    _blockCooldown = 10;
    return true;
  }

  void stabilize() {
    stable = true;
    for (final bank in banks) {
      bank.stabilize();
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (player.controlsLocked || stable) return;
    _blockCooldown = math.max(0, _blockCooldown - dt);
    _middleGrace = math.max(0, _middleGrace - dt);
    setMiddleSolid(_middlePowered);
    for (final bank in banks) {
      bank.update(dt);
    }
  }
}

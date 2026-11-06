import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../../shared/player/player.dart';
import '../fx/logic_fx.dart';
import '../logica_fx_config.dart';

/// Lê oito quadros na ordem de uma folha 4x2, sem as divisórias da imagem.
List<Sprite> whileAttackFrames(Image sheet) {
  final cellWidth = sheet.width / 4;
  final cellHeight = sheet.height / 2;
  const edge = 3.0;
  return List.unmodifiable(List.generate(8, (index) => Sprite(
    sheet,
    srcPosition: Vector2(
      (index % 4) * cellWidth + edge,
      (index ~/ 4) * cellHeight + edge,
    ),
    srcSize: Vector2(cellWidth - edge * 2, cellHeight - edge * 2),
  )));
}

/// Onda baixa do while: percorre a ponte e pode ser evitada com um salto.
class WhileGroundWave extends PositionComponent {
  WhileGroundWave({
    required super.position,
    required this.frames,
    required this.impactFrames,
    required this.player,
    required this.direction,
    required this.arenaWidth,
    required this.isBossDefeated,
    this.onTravel,
    this.onImpact,
    this.surfaceYAt,
  }) : super(
         size: Vector2(154, 82),
         anchor: Anchor.bottomCenter,
         priority: logicPriorityProjectile,
       );

  static const speed = 390.0;
  static const frameDuration = 0.065;
  final List<Sprite> frames;
  final List<Sprite> impactFrames;
  final Player player;
  final int direction;
  final double arenaWidth;
  final double? Function(double x)? surfaceYAt;
  final bool Function() isBossDefeated;
  final void Function(double x)? onTravel;
  final void Function(Vector2 at)? onImpact;
  double _age = 0;
  double _sprayClock = 0;
  bool _hit = false;
  final Paint _glowPaint = Paint()..blendMode = BlendMode.plus;
  int get frameIndex => (_age / frameDuration).floor() % frames.length;

  @override
  void update(double dt) {
    super.update(dt);
    if (isBossDefeated() || player.isDefeated) {
      removeFromParent();
      return;
    }
    _age += dt;
    position.x += direction * speed * dt;
    if (surfaceYAt != null) {
      final surface = surfaceYAt!(position.x);
      if (surface == null) {
        removeFromParent();
        return;
      }
      position.y = surface;
    }
    onTravel?.call(position.x);

    // Respingos de energia saltando da crista.
    _sprayClock -= dt;
    if (_sprayClock <= 0) {
      _sprayClock = 0.07;
      parent?.add(SparkBurst(
        position: Vector2(position.x - direction * 20, position.y - 30),
        color: logicCyan,
        hotColor: logicCyanHot,
        count: 2,
        speed: 160,
        spread: 0.9,
        angle: -math.pi / 2 - direction * 0.5,
        gravity: 700,
        life: 0.4,
        priority: logicPriorityProjectile - 1,
      ));
    }

    final nearPlayer = (position.x - player.position.x).abs() < 39;
    final nearGround = player.position.y >= position.y - 60 &&
        (surfaceYAt == null || player.position.y <= position.y + 70);
    if (!_hit && nearPlayer && nearGround) {
      _hit = true;
      if (player.takeCombatDamage(1, reason: 'onda do while')) {
        player.stagger(direction: direction.toDouble());
      }
      parent?.add(WhileGroundImpact(
        position: position.clone(),
        frames: impactFrames,
        direction: direction,
      ));
      onImpact?.call(position.clone());
      removeFromParent();
      return;
    }
    if (_age > 3.2 || position.x < -70 || position.x > arenaWidth + 70) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final base = Offset(size.x / 2, size.y - 4);
    final pulse = 0.8 + 0.2 * math.sin(_age * 30);
    _glowPaint.shader = Gradient.radial(base, 110, [
      logicCyan.withValues(alpha: 0.5 * pulse),
      logicCyan.withValues(alpha: 0.15),
      logicCyan.withValues(alpha: 0),
    ], const [0, 0.4, 1]);
    canvas
      ..save()
      ..translate(base.dx, base.dy)
      ..scale(1, 0.45)
      ..translate(-base.dx, -base.dy)
      ..drawCircle(base, 110, _glowPaint)
      ..restore();
    canvas.drawOval(
      Rect.fromCenter(center: Offset(size.x / 2, size.y - 3), width: 105, height: 8),
      Paint()..color = const Color(0x8878FFFF),
    );
    canvas.save();
    canvas.translate(size.x / 2, size.y);
    if (direction > 0) canvas.scale(-1, 1);
    frames[frameIndex].render(
      canvas,
      position: Vector2(-size.x / 2, -size.y),
      size: size,
      overridePaint: Paint()..filterQuality = FilterQuality.none,
    );
    canvas.restore();
  }
}

/// A bomba toca o piso e se abre em agua energizada antes da primeira onda.
class WhileGroundBurst extends PositionComponent {
  WhileGroundBurst({required super.position, required this.frames})
      : super(size: Vector2(190, 132), anchor: Anchor.bottomCenter, priority: logicPriorityImpactFx);

  static const frameDuration = 0.07;
  final List<Sprite> frames;
  double _age = 0;
  int get frameIndex => (_age / frameDuration).floor().clamp(0, frames.length - 1);

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= frameDuration * frames.length) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    frames[frameIndex].render(
      canvas,
      position: Vector2.zero(),
      size: size,
      overridePaint: Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false,
    );
  }
}

/// A crista se abre em fragmentos ao encontrar o jogador.
class WhileGroundImpact extends PositionComponent {
  WhileGroundImpact({
    required super.position,
    required this.frames,
    required this.direction,
  }) : super(size: Vector2(160, 100), anchor: Anchor.bottomCenter, priority: logicPriorityImpactFx);

  static const frameDuration = 0.075;
  final List<Sprite> frames;
  final int direction;
  double _age = 0;
  int get frameIndex => (_age / frameDuration).floor().clamp(0, frames.length - 1);

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= frameDuration * frames.length) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(size.x / 2, size.y);
    if (direction > 0) canvas.scale(-1, 1);
    frames[frameIndex].render(
      canvas,
      position: Vector2(-size.x / 2, -size.y),
      size: size,
      overridePaint: Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false,
    );
    canvas.restore();
  }
}

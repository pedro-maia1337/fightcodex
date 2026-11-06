import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../../shared/player/player.dart';
import '../fx/logic_fx.dart';
import '../logica_fx_config.dart';

/// Divide a folha 4x2 em oito quadros e ignora as linhas nas divisorias.
List<Sprite> forAttackFrames(Image sheet) {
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

/// Um projétil do ataque for. Cada disparo segue a direção escolhida quando
/// a sequência começou; a colisão é independente da animação da Sentinela.
class ForFireball extends PositionComponent {
  ForFireball({
    required super.position,
    required this.velocity,
    required this.frames,
    required this.flameTrailFrames,
    required this.emberTrailFrames,
    required this.impactFrames,
    required this.player,
    required this.isBossDefeated,
    required this.arenaWidth,
    required this.groundY,
    required this.direction,
    this.onImpact,
    this.surfaceYAt,
  }) : super(
         size: Vector2(90, 60),
         anchor: Anchor.center,
         priority: logicPriorityProjectile,
       );

  final Vector2 velocity;
  final List<Sprite> frames;
  final List<Sprite> flameTrailFrames;
  final List<Sprite> emberTrailFrames;
  final List<Sprite> impactFrames;
  final Player player;
  final bool Function() isBossDefeated;
  final double arenaWidth;
  final double groundY;
  final int direction;
  final double? Function(double x)? surfaceYAt;

  /// Onde a bola explodiu (no jogador ou no chão).
  final void Function(Vector2 at)? onImpact;
  double _age = 0;
  double _emberClock = 0;
  bool _consumed = false;
  final Paint _haloPaint = Paint()..blendMode = BlendMode.plus;

  @override
  void update(double dt) {
    super.update(dt);
    if (_consumed) return;
    if (isBossDefeated() || player.isDefeated) {
      removeFromParent();
      return;
    }

    _age += dt;
    final previousY = position.y;
    position.x += velocity.x * dt;
    position.y += velocity.y * dt;

    // Brasas soltas ficam para trás no caminho da bola.
    _emberClock -= dt;
    if (_emberClock <= 0) {
      _emberClock = 0.05;
      parent?.add(SparkBurst(
        position: position.clone(),
        color: logicMagma,
        hotColor: logicAmberHot,
        count: 2,
        speed: 70,
        spread: math.pi * 2,
        gravity: -60,
        drag: 3,
        life: 0.4,
        priority: logicPriorityProjectile - 1,
      ));
    }

    // O jogador é medido pelo corpo acima da posição dos pés.
    final playerCenterY = player.position.y - 48;
    if ((position.x - player.position.x).abs() < 35 &&
        (position.y - playerCenterY).abs() < 49) {
      if (player.takeCombatDamage(1, reason: 'bolas de fogo do for')) {
        player.stagger(direction: direction.toDouble());
      }
      parent?.add(ForFireballImpact(
        position: position.clone(), frames: impactFrames,
      ));
      onImpact?.call(position.clone());
      _consumed = true;
      removeFromParent();
      return;
    }

    final surface = surfaceYAt == null ? groundY : surfaceYAt!(position.x);
    final hitGround = surface != null && (surfaceYAt == null
        ? position.y > surface + 15
        : velocity.y >= 0 && previousY <= surface && position.y >= surface);
    if (hitGround) {
      final impactY = surface;
      parent?.add(ForFireballImpact(
        position: Vector2(position.x, impactY - 22),
        frames: impactFrames,
      ));
      parent?.add(ScorchMark(position: Vector2(position.x, impactY + 4)));
      onImpact?.call(Vector2(position.x, impactY - 10));
      _consumed = true;
      removeFromParent();
      return;
    }
    if (_age > 4 ||
        position.x < -70 ||
        position.x > arenaWidth + 70) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    if (_consumed) return;
    // Halo aditivo: a bola ilumina o que está em volta.
    final flicker = 0.85 + 0.15 * math.sin(_age * 40);
    final center = Offset(size.x / 2, size.y / 2);
    _haloPaint.shader = Gradient.radial(center, 70 * flicker, [
      logicAmber.withValues(alpha: 0.55),
      logicMagma.withValues(alpha: 0.2),
      logicMagma.withValues(alpha: 0),
    ], const [0, 0.4, 1]);
    canvas.drawCircle(center, 70 * flicker, _haloPaint);
    // Os dois rastros apontam para tras do vetor de voo. Cada folha tem oito
    // quadros e roda em um tempo proprio para as brasas nao repetirem a chama.
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2);
    canvas.rotate(math.atan2(-velocity.y, -velocity.x));
    final flameFrame = (_age / 0.065).floor() % flameTrailFrames.length;
    flameTrailFrames[flameFrame].render(
      canvas,
      position: Vector2(-14, -54),
      size: Vector2(178, 108),
      overridePaint: Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false,
    );
    final emberFrame = ((_age + 0.12) / 0.09).floor() % emberTrailFrames.length;
    emberTrailFrames[emberFrame].render(
      canvas,
      position: Vector2(-14, -54),
      size: Vector2(178, 108),
      overridePaint: Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false
        ..color = const Color.fromARGB(205, 255, 255, 255),
    );
    canvas.restore();

    final pulse = 1 + math.sin(_age * 30) * 0.085;
    final flutter = math.sin(_age * 22) * 0.075;
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2);
    canvas.rotate(flutter);
    canvas.scale(direction > 0 ? -pulse : pulse, 2 - pulse);
    frames[(_age / 0.075).floor() % frames.length].render(
      canvas,
      position: Vector2(-size.x / 2, -size.y / 2),
      size: size,
      overridePaint: Paint()..filterQuality = FilterQuality.none,
    );
    canvas.restore();
  }
}

/// Expande o clarão enquanto o projétil deixa o canhão.
class ForFireballRelease extends PositionComponent {
  ForFireballRelease({required super.position, required this.frames})
      : super(
          size: Vector2(132, 96),
          anchor: Anchor.center,
          priority: logicPriorityImpactFx,
        );

  final List<Sprite> frames;
  double _age = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= 0.22) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final progress = (_age / 0.22).clamp(0.0, 1.0);
    final scale = 0.35 + 0.9 * math.sin(progress * math.pi * 0.8);
    final alpha = (255 * (1 - progress * progress)).round();
    final center = Offset(size.x / 2, size.y / 2);
    canvas.drawCircle(
      center,
      11 + 25 * progress,
      Paint()
        ..color = Color.fromARGB((170 * (1 - progress)).round(), 255, 78, 30)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * (1 - progress) + 1,
    );
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(progress * 0.36);
    canvas.scale(scale);
    frames[math.min((_age / 0.075).floor(), frames.length - 1)].render(
      canvas,
      position: Vector2(-size.x / 2, -size.y / 2),
      size: size,
      overridePaint: Paint()
        ..filterQuality = FilterQuality.none
        ..color = Color.fromARGB(alpha, 255, 255, 255),
    );
    canvas.restore();
  }
}

/// Os seis quadros mostram contato, expansão, pico, fragmentação e extinção.
class ForFireballImpact extends PositionComponent {
  ForFireballImpact({required super.position, required this.frames})
      : super(
          size: Vector2(156, 112),
          anchor: Anchor.center,
          priority: logicPriorityImpactFx,
        );

  static const frameDuration = 0.075;
  final List<Sprite> frames;
  double _age = 0;
  int get frameIndex {
    final index = (_age / frameDuration).floor();
    return index < frames.length ? index : frames.length - 1;
  }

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
      overridePaint: Paint()..filterQuality = FilterQuality.none,
    );
  }
}

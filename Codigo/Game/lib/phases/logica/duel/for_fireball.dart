import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../shared/player/player.dart';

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
  }) : super(size: Vector2(90, 60), anchor: Anchor.center);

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
  double _age = 0;
  bool _consumed = false;

  @override
  void update(double dt) {
    super.update(dt);
    if (_consumed) return;
    if (isBossDefeated() || player.isDefeated) {
      removeFromParent();
      return;
    }

    _age += dt;
    position.x += velocity.x * dt;
    position.y += velocity.y * dt;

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
      _consumed = true;
      removeFromParent();
      return;
    }

    if (position.y > groundY + 15) {
      parent?.add(ForFireballImpact(
        position: Vector2(position.x, groundY - 22),
        frames: impactFrames,
      ));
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
      : super(size: Vector2(132, 96), anchor: Anchor.center);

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
      : super(size: Vector2(156, 112), anchor: Anchor.center);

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

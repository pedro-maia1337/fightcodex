// O Cartógrafo Perdido: figura encapuzada com um mapa (boss/idle.png e
// boss/ataque.png).

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';

import '../grafos_assets.dart';
import '../grafos_fx_config.dart';

enum CartographerPose { hidden, hovering, blinking, exposed, defeated }

/// `boss/idle.png` e `boss/ataque.png`: uma linha de 4 frames de 81×92 cada
/// (virados para a direita). As duas folhas usam o mesmo quadro, com os
/// olhos no centro horizontal, então trocar de animação não desloca o
/// boss. O corpo ocupa as colunas 20..61 e as linhas 2..88 de cada frame.
const int cartographerIdleFrames = 4;
const int cartographerAttackFrames = 4;
const double cartographerFrameWidth = 81;
const double cartographerFrameHeight = 92;
const double cartographerBodyLeftNative = 20;
const double cartographerBodyRightNative = 61;
const double cartographerBodyTopNative = 2;
const double cartographerBodyBottomNative = 88;

/// Ataque: duração de cada frame, o frame em que a tinta sai e a ponta da
/// mão nesse frame (px nativos, virado para a direita).
const double cartographerAttackStep = 0.12;
const int cartographerAttackReleaseFrame = 3;
const double cartographerHandXNative = 67;
const double cartographerHandYNative = 38;

/// Tempo do início do ataque até a tinta sair.
const double cartographerAttackReleaseDelay =
    cartographerAttackReleaseFrame * cartographerAttackStep;

/// `boss/derrotado.png`: 4 frames de 113×87 (ele perde a força, cai e vira
/// uma pilha de capa). Quadro próprio, mais largo que o do idle: o cinto
/// fica no centro horizontal e a base de todos os frames é a linha de
/// baixo, então ele é desenhado com o pé do quadro no chão da ilha.
const int cartographerDefeatFrames = 4;
const double cartographerDefeatWidth = 113;
const double cartographerDefeatHeight = 87;
const double cartographerDefeatStep = 0.22;

/// Linha (px nativos) do frame da derrota que encosta no chão da ilha: a
/// borda de baixo da capa na pilha. Bolsa, cinto e pingente ficam abaixo
/// dela e caem sobre a frente da pedra.
const double cartographerDefeatGroundRow = 81;

/// Um pixel da arte vira um px de mundo: ~90 px de altura, cerca de 1,6×
/// o player.
const double cartographerDisplayScale = 1;

/// Duração de cada frame do idle; exposto (tonto) ele anima mais rápido.
const double cartographerIdleStep = 0.3;
const double cartographerExposedSpeed = 1.5;

/// Idle, ataque e derrota vêm das spritesheets; flutuar, balançar tonto e
/// piscar ao levar dano são feitos aqui, por transformação do frame.
class CartographerBoss extends PositionComponent {
  CartographerBoss({required Vector2 position})
    : super(
        position: position,
        size: Vector2(
          cartographerFrameWidth * cartographerDisplayScale,
          cartographerFrameHeight * cartographerDisplayScale,
        ),
        anchor: Anchor.bottomCenter,
        priority: grafosPriorityBoss,
      );

  CartographerPose pose = CartographerPose.hidden;

  /// Escudo da bússola: some quando ele está exposto.
  bool get shielded => pose == CartographerPose.hovering;

  bool get canBeHit => pose == CartographerPose.exposed;

  /// Rota perfeita: o próximo golpe é crítico (brilho dourado).
  bool critical = false;

  double _clock = 0;
  double _hitFlash = 0;
  double _deflectFlash = 0;
  double _opacity = 0;
  double _targetOpacity = 0;
  double _facing = 1;

  /// Onde ele quer estar; [position] persegue esse ponto.
  final Vector2 anchorPoint = Vector2.zero();

  /// Quão rápido [position] alcança [anchorPoint].
  double followRate = 6;

  late final SpriteAnimationTicker _idle;
  late final SpriteAnimationTicker _attack;
  late final SpriteAnimationTicker _defeat;
  final Vector2 _defeatSize = Vector2(
    cartographerDefeatWidth * cartographerDisplayScale,
    cartographerDefeatHeight * cartographerDisplayScale,
  );

  /// A animação de derrota já chegou à pilha no chão.
  bool get collapsed => pose == CartographerPose.defeated && _defeat.done();

  /// Ataque em andamento e o que fazer quando a mão chega à frente.
  bool _attacking = false;
  void Function()? _onRelease;

  bool get isAttacking => _attacking;
  final Paint _spritePaint = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;
  final Paint _layerPaint = Paint();
  final Paint _flashPaint = Paint()
    ..color = const Color(0xD9FFFFFF)
    ..blendMode = BlendMode.srcATop;
  final Paint _shieldPaint = Paint()..style = PaintingStyle.stroke;
  final Paint _fxPaint = Paint();
  final Paint _glowPaint = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);

  Vector2 get bodyCenter => position - Vector2(0, size.y / 2);

  @override
  Future<void> onLoad() async {
    anchorPoint.setFrom(position);
    final frame = Vector2(cartographerFrameWidth, cartographerFrameHeight);
    _idle =
        SpriteSheet(
              image: await Flame.images.load(grafosBossIdleAssetPath),
              srcSize: frame,
            )
            .createAnimation(
              row: 0,
              stepTime: cartographerIdleStep,
              to: cartographerIdleFrames,
            )
            .createTicker();
    _attack =
        SpriteSheet(
              image: await Flame.images.load(grafosBossAttackAssetPath),
              srcSize: frame,
            )
            .createAnimation(
              row: 0,
              stepTime: cartographerAttackStep,
              to: cartographerAttackFrames,
              loop: false,
            )
            .createTicker();
    _defeat =
        SpriteSheet(
              image: await Flame.images.load(grafosBossDefeatAssetPath),
              srcSize: Vector2(
                cartographerDefeatWidth,
                cartographerDefeatHeight,
              ),
            )
            .createAnimation(
              row: 0,
              stepTime: cartographerDefeatStep,
              to: cartographerDefeatFrames,
              loop: false,
            )
            .createTicker();
    const s = cartographerDisplayScale;
    await add(
      RectangleHitbox(
        position: Vector2(
          cartographerBodyLeftNative * s,
          cartographerBodyTopNative * s,
        ),
        size: Vector2(
          (cartographerBodyRightNative - cartographerBodyLeftNative) * s,
          (cartographerBodyBottomNative - cartographerBodyTopNative) * s,
        ),
        collisionType: CollisionType.passive,
      ),
    );
  }

  /// Reaparece em [at] sem deslizar até lá (some e volta com fade).
  void teleportTo(Vector2 at) {
    anchorPoint.setFrom(at);
    position.setFrom(at);
    _opacity = 0;
  }

  /// Fica exatamente em [at], sem a suavização de [anchorPoint] (preso a
  /// uma ilha que se move).
  void pinTo(Vector2 at) {
    anchorPoint.setFrom(at);
    position.setFrom(at);
  }

  void show(CartographerPose next) {
    if (next == CartographerPose.defeated && pose != next) _defeat.reset();
    pose = next;
    _targetOpacity = next == CartographerPose.hidden ? 0 : 1;
    if (next == CartographerPose.blinking) _targetOpacity = 0;
  }

  /// Vira para o lado de [x]. Derrotado, ele fica caído para o lado em que
  /// estava quando caiu.
  void faceTowards(double x) {
    if (pose == CartographerPose.defeated) return;
    if ((x - position.x).abs() > 8) _facing = x < position.x ? -1 : 1;
  }

  /// Quanto ele está visível (0 sumido, 1 inteiro): some no teleporte.
  double get visibility => _opacity.clamp(0.0, 1.0);

  /// -1 virado para a esquerda, 1 para a direita.
  double get facing => _facing;

  /// Toca o ataque (puxa o braço, gira sobre a cabeça e lança). [onRelease]
  /// roda uma vez, no frame em que a mão estica para a frente: é a hora de
  /// soltar a tinta, de [handPosition]. Um ataque novo substitui o atual.
  void attack({required void Function() onRelease}) {
    _attacking = true;
    _onRelease = onRelease;
    _attack.reset();
  }

  /// Interrompe o ataque sem soltar a tinta (fuga, derrota, vitória).
  void cancelAttack() {
    _attacking = false;
    _onRelease = null;
  }

  /// Ponta da mão no frame do lançamento, em coordenadas de mundo.
  Vector2 get handPosition {
    const s = cartographerDisplayScale;
    final local = _facing > 0
        ? cartographerHandXNative * s
        : size.x - cartographerHandXNative * s;
    return Vector2(
      position.x - size.x / 2 + local,
      position.y - size.y + cartographerHandYNative * s,
    );
  }

  void flashHit() => _hitFlash = 0.12;

  void flashDeflect() => _deflectFlash = 0.25;

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    if (_attacking) {
      _attack.update(dt);
      if (_onRelease != null &&
          _attack.currentIndex >= cartographerAttackReleaseFrame) {
        final release = _onRelease!;
        _onRelease = null;
        release();
      }
      if (_attack.done()) _attacking = false;
    }
    // Derrotado ele cai uma vez e fica na pilha; tonto, o manto se agita
    // mais.
    if (pose == CartographerPose.defeated) {
      _defeat.update(dt);
    } else {
      _idle.update(
        pose == CartographerPose.exposed ? dt * cartographerExposedSpeed : dt,
      );
    }
    _hitFlash = math.max(0, _hitFlash - dt);
    _deflectFlash = math.max(0, _deflectFlash - dt);
    final fadeRate = pose == CartographerPose.blinking ? 10.0 : 5.0;
    _opacity += (_targetOpacity - _opacity) * (1 - math.exp(-fadeRate * dt));
    final t = 1 - math.exp(-followRate * dt);
    position.add((anchorPoint - position)..scale(t));
  }

  @override
  void render(Canvas canvas) {
    if (_opacity < 0.02) return;
    final exposed = pose == CartographerPose.exposed;
    final defeated = pose == CartographerPose.defeated;

    // A derrota tem quadro próprio: centrado e com o pé no mesmo chão.
    final frame = defeated ? _defeatSize : size;
    final ticker = defeated
        ? _defeat
        : _attacking
        ? _attack
        : _idle;

    canvas.save();
    // Flutua; exposto ele balança tonto.
    final bob = exposed || defeated ? 0.0 : math.sin(_clock * 2.4) * 4;
    canvas.translate(size.x / 2, size.y + bob);
    if (exposed) canvas.rotate(math.sin(_clock * 5) * 0.12);
    canvas.scale(_facing, 1);
    // Na derrota, [position] é o chão da ilha e a borda da capa encosta nele.
    canvas.translate(
      -frame.x / 2,
      defeated
          ? -cartographerDefeatGroundRow * cartographerDisplayScale
          : -frame.y,
    );

    _layerPaint.color = Color.fromRGBO(255, 255, 255, _opacity);
    canvas.saveLayer(
      Rect.fromLTWH(-4, -4, frame.x + 8, frame.y + 8),
      _layerPaint,
    );
    ticker.getSprite().render(canvas, size: frame, overridePaint: _spritePaint);
    if (_hitFlash > 0) {
      canvas.drawRect(Rect.fromLTWH(0, 0, frame.x, frame.y), _flashPaint);
    }
    canvas.restore();
    canvas.restore();

    if (pose == CartographerPose.hovering) _renderShield(canvas);
    if (exposed) _renderDizzy(canvas);
  }

  /// Anel da bússola girando em volta dele: o escudo.
  void _renderShield(Canvas canvas) {
    final center = Offset(size.x / 2, size.y / 2);
    final radius = size.y * 0.62;
    final hit = _deflectFlash > 0;
    final color = hit ? const Color(0xFFFFFFFF) : grafosEdgeBfs;
    // Brilho suave atrás do anel.
    _glowPaint.color = color.withValues(
      alpha: (hit ? 0.35 : 0.12 + 0.05 * math.sin(_clock * 3)) * _opacity,
    );
    canvas.drawCircle(center, radius + 6, _glowPaint);
    _shieldPaint
      ..strokeWidth = 2
      ..color = color.withValues(alpha: (hit ? 0.9 : 0.35) * _opacity);
    canvas.drawCircle(center, radius, _shieldPaint);
    _shieldPaint
      ..strokeWidth = 3
      ..color = color.withValues(alpha: 0.7 * _opacity);
    const ticks = 8;
    for (var i = 0; i < ticks; i++) {
      final a = _clock * 0.8 + i * 2 * math.pi / ticks;
      final from = Offset(
        center.dx + math.cos(a) * (radius - 5),
        center.dy + math.sin(a) * (radius - 5),
      );
      final to = Offset(
        center.dx + math.cos(a) * (radius + 5),
        center.dy + math.sin(a) * (radius + 5),
      );
      canvas.drawLine(from, to, _shieldPaint);
    }
  }

  /// Pontos de interrogação girando: ele se perdeu. Com golpe crítico
  /// pronto, um brilho dourado em volta dele.
  void _renderDizzy(Canvas canvas) {
    if (critical) {
      _glowPaint.color = grafosEdgePath.withValues(
        alpha: (0.25 + 0.15 * math.sin(_clock * 8)) * _opacity,
      );
      canvas.drawCircle(Offset(size.x / 2, size.y / 2), size.y * 0.55, _glowPaint);
    }
    for (var i = 0; i < 3; i++) {
      final a = _clock * 3 + i * 2 * math.pi / 3;
      final at = Offset(size.x / 2 + math.cos(a) * 22, -6 + math.sin(a) * 6);
      _fxPaint.color = grafosEdgePath.withValues(alpha: _opacity);
      _drawQuestion(canvas, at, 2.5);
    }
  }

  void _drawQuestion(Canvas canvas, Offset at, double px) {
    const glyph = ['.##.', '#..#', '..#.', '.#..', '....', '.#..'];
    for (var r = 0; r < glyph.length; r++) {
      for (var c = 0; c < glyph[r].length; c++) {
        if (glyph[r][c] != '#') continue;
        canvas.drawRect(
          Rect.fromLTWH(at.dx + (c - 2) * px, at.dy + (r - 3) * px, px, px),
          _fxPaint,
        );
      }
    }
  }
}

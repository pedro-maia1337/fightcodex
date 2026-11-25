// A Sentinela do Fluxo: um golem de pedra e bronze parado no centro da
// arena das pontes. Ela não decide nada — o diretor e os ataques escolhem
// a pose; aqui ficam as animações (uma folha por pose, todas com o mesmo
// quadro), a hitbox, o brilho do cristal do peito e a reação aos golpes.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';

import '../logica_assets.dart';
import '../logica_fx_config.dart';
import 'sentinel_config.dart';

class SentinelBoss extends PositionComponent {
  SentinelBoss({required super.position})
    : super(
        size: Vector2(sentinelFrameWidth, sentinelFrameHeight) * sentinelScale,
        anchor: Anchor(0.5, sentinelFrameBase / sentinelFrameHeight),
        priority: logicPriorityBoss,
      );

  final Map<SentinelSheet, List<Sprite>> _frames = {};

  SentinelSheet _sheet = SentinelSheet.idle;
  SentinelSheet get sheet => _sheet;
  int _frame = 0;
  int get frame => _frame;
  double _frameClock = 0;
  double _step = 0.16;
  bool _loop = true;

  /// Quadro fixo (null: a animação corre).
  int? _held;

  /// Para onde ela olha (as folhas olham para a direita).
  int facing = -1;

  double _time = 0;
  double _flash = 0;
  double _deflect = 0;
  double _recoil = 0;
  double _recoilDirection = 0;

  /// Brilho do cristal do peito: carrega enquanto um golpe se prepara.
  double charge = 0;

  /// Aura mais forte e quente na fúria final.
  bool enraged = false;

  /// O escudo do `while` está de pé (a espada bate nele).
  bool shielded = false;

  /// 0..1: escurece a Sentinela (derrota).
  double fade = 0;

  bool _loaded = false;

  @override
  Future<void> onLoad() async {
    for (final sheet in SentinelSheet.values) {
      final image = await Flame.images.load(sheet.assetPath);
      final grid = SpriteSheet(
        image: image,
        srcSize: Vector2(sentinelFrameWidth, sentinelFrameHeight),
      );
      _frames[sheet] = [
        for (var i = 0; i < sheet.frames; i++) grid.getSprite(0, i),
      ];
    }
    _loaded = true;
    await add(
      RectangleHitbox(
        position: Vector2(
          size.x / 2 - sentinelHurtWidth / 2,
          sentinelFrameBase * sentinelScale - sentinelHurtHeight,
        ),
        size: Vector2(sentinelHurtWidth, sentinelHurtHeight),
        collisionType: CollisionType.passive,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Poses
  // ---------------------------------------------------------------------------

  /// Toca [sheet] do começo. Sem [loop], para no último quadro.
  void play(SentinelSheet sheet, {double step = 0.14, bool loop = false}) {
    _sheet = sheet;
    _frame = 0;
    _frameClock = 0;
    _step = step;
    _loop = loop;
    _held = null;
    // Uma pose nova cancela a volta ao "stunned" de um golpe antigo (senão
    // o próximo `hurt` do fim de ato terminaria preso no stunned).
    _returnToStun = false;
  }

  /// Respira (idle em loop).
  void rest() {
    if (_sheet == SentinelSheet.idle && _held == null && _loop) return;
    play(SentinelSheet.idle, step: 0.2, loop: true);
  }

  /// Exposta: o cristal do peito fica laranja (stunned em loop).
  void stun() {
    if (_sheet == SentinelSheet.stunned && _loop) return;
    play(SentinelSheet.stunned, step: 0.16, loop: true);
  }

  /// Fixa o quadro [index] de [sheet].
  void hold(SentinelSheet sheet, int index) {
    _returnToStun = false;
    _sheet = sheet;
    _frame = index.clamp(0, sheet.frames - 1);
    _held = _frame;
    _loop = false;
  }

  bool get finished =>
      !_loop && _held == null && _frame == _sheet.frames - 1 && _frameClock >= _step;

  void faceTowards(double x) {
    if ((x - position.x).abs() > 8) facing = x < position.x ? -1 : 1;
  }

  // ---------------------------------------------------------------------------
  // Golpes recebidos
  // ---------------------------------------------------------------------------

  /// A espada acertou: pisca, recua e toca o "hurt" por cima da pose
  /// exposta (volta ao stunned depois).
  void hurt({required double direction, bool heavy = false}) {
    _flash = 0.14;
    _recoil = heavy ? 0.22 : 0.14;
    _recoilDirection = direction * (heavy ? 12 : 7);
    play(SentinelSheet.hurt, step: 0.07);
    _returnToStun = true;
  }

  bool _returnToStun = false;

  /// A espada bateu no escudo ou fora da janela.
  void deflect() => _deflect = 0.2;

  // ---------------------------------------------------------------------------
  // Pontos
  // ---------------------------------------------------------------------------

  /// O cristal do peito, em coordenadas do mundo.
  Vector2 get corePosition => Vector2(
    position.x + (sentinelChestX - sentinelFrameWidth / 2) * sentinelScale * facing,
    position.y - (sentinelFrameBase - sentinelChestY) * sentinelScale,
  );

  /// Centro do corpo (para efeitos e a câmera).
  Vector2 get bodyCenter =>
      Vector2(position.x, position.y - sentinelHurtHeight / 2);

  /// A boca do canhão do braço (o `for_cast` aponta para a frente e para
  /// cima).
  Vector2 get cannonPosition => Vector2(
    position.x + 58 * sentinelScale * facing,
    position.y - 108 * sentinelScale,
  );

  /// Onde o martelo bate (o `ifelse` desce o martelo atrás do corpo).
  Vector2 get hammerPosition =>
      Vector2(position.x - 40 * sentinelScale * facing, position.y);

  Rect get hurtbox => Rect.fromCenter(
    center: Offset(bodyCenter.x, bodyCenter.y),
    width: sentinelHurtWidth,
    height: sentinelHurtHeight,
  );

  // ---------------------------------------------------------------------------

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    _flash = math.max(0, _flash - dt);
    _deflect = math.max(0, _deflect - dt);
    _recoil = math.max(0, _recoil - dt);
    if (_held != null) return;
    _frameClock += dt;
    while (_frameClock >= _step) {
      if (_frame < _sheet.frames - 1) {
        _frameClock -= _step;
        _frame++;
      } else if (_loop) {
        _frameClock -= _step;
        _frame = 0;
      } else {
        _frameClock = _step;
        if (_returnToStun && _sheet == SentinelSheet.hurt) {
          _returnToStun = false;
          stun();
        }
        break;
      }
    }
  }

  final Paint _spritePaint = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;
  final Paint _glowPaint = Paint()..blendMode = BlendMode.plus;

  void _glow(Canvas canvas, Offset at, double radius, Color color, double alpha) {
    if (alpha <= 0.005 || radius <= 0) return;
    _glowPaint.shader = Gradient.radial(at, radius, [
      color.withValues(alpha: alpha.clamp(0.0, 1.0)),
      color.withValues(alpha: (alpha * 0.3).clamp(0.0, 1.0)),
      color.withValues(alpha: 0),
    ], const [0, 0.4, 1]);
    canvas.drawCircle(at, radius, _glowPaint);
  }

  @override
  void render(Canvas canvas) {
    if (!_loaded) return;
    final s = sentinelScale;
    final chest = Offset(
      (facing > 0 ? sentinelChestX : sentinelFrameWidth - sentinelChestX) * s,
      sentinelChestY * s,
    );
    // Aura atrás do corpo: âmbar, magma na fúria.
    if (fade < 1 && _sheet != SentinelSheet.defeat) {
      final breathe = 0.5 + 0.5 * math.sin(_time * (enraged ? 4.2 : 1.6));
      _glow(
        canvas,
        chest + Offset(0, 10 * s),
        (70 + 8 * breathe) * s,
        enraged ? logicMagma : logicAmber,
        (enraged ? 0.3 : 0.14) + 0.08 * breathe,
      );
    }

    if (_flash > 0) {
      _spritePaint.colorFilter = const ColorFilter.mode(
        Color(0x99CCFCFF),
        BlendMode.srcATop,
      );
    } else if (_deflect > 0) {
      _spritePaint.colorFilter = ColorFilter.mode(
        logicAmber.withValues(alpha: 0.45 * _deflect / 0.2),
        BlendMode.srcATop,
      );
    } else if (charge > 0) {
      final heat = (0.1 + 0.12 * math.sin(_time * 18).abs()) * charge;
      _spritePaint.colorFilter = ColorFilter.mode(
        logicAmber.withValues(alpha: heat),
        BlendMode.srcATop,
      );
    } else {
      _spritePaint.colorFilter = null;
    }
    _spritePaint.color = Color.fromRGBO(255, 255, 255, 1 - fade * 0.6);

    canvas.save();
    if (_recoil > 0) {
      final k = _recoil / 0.22;
      canvas.translate(_recoilDirection * k * k, 0);
    }
    if (facing < 0) {
      canvas
        ..translate(size.x, 0)
        ..scale(-1, 1);
    }
    _frames[_sheet]![_frame].render(
      canvas,
      size: size,
      overridePaint: _spritePaint,
    );
    canvas.restore();

    // O cristal do peito pulsa e carrega antes dos golpes.
    if (_sheet != SentinelSheet.defeat && fade < 1) {
      final pulse = 0.5 + 0.5 * math.sin(_time * (enraged ? 7 : 3.4));
      final exposed = _sheet == SentinelSheet.stunned;
      _glow(
        canvas,
        chest,
        (16 + 5 * pulse + 18 * charge) * s,
        exposed ? logicAmber : (enraged ? logicCyanHot : logicCyan),
        0.16 + 0.1 * pulse + 0.35 * charge,
      );
    }
  }
}

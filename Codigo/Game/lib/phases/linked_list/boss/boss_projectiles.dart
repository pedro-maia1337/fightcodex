/// Os dois projéteis que acompanham as primitivas do Vagoneiro:
///
///  * [BrasaWarning] + [BrasaShot] + [BrasaScorch] — a **Brasa da
///    Locomotiva**: durante o apito do InserirNo o teto dos vagões perto da
///    cabeça começa a esquentar ([BrasaWarning], o alerta), a chaminé cospe
///    um cometa de carvão em brasa ([BrasaShot]) e ele explode numa coluna
///    de fogo que depois assenta num leito de chamas ([BrasaScorch]).
///  * [PonteiroSolto] — o **Ponteiro Solto**: o meio-elo que o RemoverNo
///    arrebenta treme, mostra o caminho, sai girando pelo trilho, fica um
///    instante suspenso no ápice e volta para a mão do boss procurando o
///    player. A espada rebate; rebatido, ele vira azul e volta contra o boss.
///
/// Não são um terceiro ataque ([BossAttack] continua com dois nomes): quem
/// decide *quando* eles saem é o `AttackDirector`, dentro de `inserirNo` e
/// `removerNo`. Aqui só mora o voo, o desenho e o teste de contato — o dano
/// em si é um callback, para continuar passando por `takeCombatDamage` /
/// `boss.takeDamage` como todo o resto da luta.
///
/// Arte: `brasa-cometa.png` e `brasa-coluna.png` são o wisp e a coluna de
/// fogo da Fúria da Árvore Binária recoloridos para o fogo da caldeira;
/// `ponteiro-solto*.png` é o elo partido da corrente da fase (ver
/// `tools/linked_list/gen_projectile_sprites.py`). Brilhos, rastros,
/// brasinhas e o alerta são procedurais, no mesmo espírito da Fúria.
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/sprite.dart';

import '../../../shared/fx/game_curves.dart';
import '../../../shared/fx/sprite_burst.dart';
import '../../../shared/player/player.dart';
import '../fx/linked_list_effects.dart';
import '../fx/texture_smoothing.dart';
import '../wagon/vagao.dart';

/// Caixa do corpo do player para o contato com projéteis: o collider real
/// do player é só a faixa dos pés (50x10), então o corpo é medido aqui a
/// partir do ponto do pé (âncora `bottomCenter`), contra os 110px
/// calibrados — um pouco menor que o desenho, para o acerto ser justo.
const double projectileBodyHalfWidth = 20;
const double projectileBodyHeight = 92;

Rect playerBodyRect(Player player) => Rect.fromLTRB(
      player.position.x - projectileBodyHalfWidth,
      player.position.y - projectileBodyHeight,
      player.position.x + projectileBodyHalfWidth,
      player.position.y,
    );

// --- Paleta do fogo da caldeira ----------------------------------------------

const Color _fireDeep = Color(0xFFB8280C);
const Color _fireHot = Color(0xFFFF6A1E);
const Color _fireLight = Color(0xFFFF9A3A);
const Color _fireCore = Color(0xFFFFE6A0);
const Color _danger = Color(0xFFFF3A2A);
const Color _deflectCold = Color(0xFF7FC4FF);
const Color _deflectCore = Color(0xFFEAF6FF);

Paint _spritePaint() => Paint()..filterQuality = linkedListTextureQuality;

bool _circleHitsRect(Offset c, double r, Rect rect) {
  final dx = c.dx - c.dx.clamp(rect.left, rect.right);
  final dy = c.dy - c.dy.clamp(rect.top, rect.bottom);
  return dx * dx + dy * dy <= r * r;
}

final Paint _glowPaint = Paint()..blendMode = BlendMode.plus;

/// Brilho radial aditivo, achatado por [squash] — o `drawFuryGlow` da
/// Árvore, nas cores da caldeira.
void _glow(
  Canvas canvas,
  Offset centre,
  double radius,
  Color color,
  double alpha, {
  double squash = 1,
}) {
  if (alpha <= 0 || radius <= 0) {
    return;
  }
  _glowPaint.shader = Gradient.radial(Offset.zero, radius, [
    color.withValues(alpha: alpha.clamp(0.0, 1.0)),
    color.withValues(alpha: 0),
  ]);
  canvas
    ..save()
    ..translate(centre.dx, centre.dy)
    ..scale(1, squash)
    ..drawCircle(Offset.zero, radius, _glowPaint)
    ..restore();
}

/// Brasinhas quadradas subindo e balançando (o `EmberField` da Fúria).
class _Sparks {
  final math.Random _random = math.Random();
  final List<_Spark> _items = [];
  final Paint _paint = Paint()..blendMode = BlendMode.plus;

  bool get isEmpty => _items.isEmpty;

  void emit({
    required double x,
    required double y,
    double spreadX = 0,
    double spreadY = 0,
    double speed = 40,
    double drift = 0,
    double life = 0.8,
    int count = 1,
    List<Color> palette = const [_fireHot, _fireLight, _fireCore],
  }) {
    for (var i = 0; i < count; i++) {
      _items.add(
        _Spark(
          x + (_random.nextDouble() * 2 - 1) * spreadX,
          y + (_random.nextDouble() * 2 - 1) * spreadY,
          drift + (_random.nextDouble() * 2 - 1) * speed * 0.35,
          -speed * (0.6 + _random.nextDouble() * 0.8),
          life * (0.6 + _random.nextDouble() * 0.6),
          _random.nextBool() ? 2 : 3,
          palette[_random.nextInt(palette.length)],
          _random.nextDouble() * 6,
        ),
      );
    }
  }

  void update(double dt) {
    for (final s in _items) {
      s.age += dt;
      s.x += (s.vx + math.sin(s.age * 6 + s.seed) * 10) * dt;
      s.y += s.vy * dt;
    }
    _items.removeWhere((s) => s.age >= s.life);
  }

  void render(Canvas canvas) {
    for (final s in _items) {
      final k = math.min(s.age * 8, 1 - s.age / s.life).clamp(0.0, 1.0);
      _paint.color = s.color.withValues(alpha: k);
      canvas.drawRect(Rect.fromLTWH(s.x, s.y, s.size, s.size), _paint);
    }
  }
}

class _Spark {
  _Spark(
    this.x,
    this.y,
    this.vx,
    this.vy,
    this.life,
    this.size,
    this.color,
    this.seed,
  );

  double x;
  double y;
  final double vx;
  final double vy;
  final double life;
  final double size;
  final Color color;
  final double seed;
  double age = 0;
}

// ---------------------------------------------------------------------------
// Brasa da Locomotiva — o alerta
// ---------------------------------------------------------------------------

/// O alerta de onde uma brasa vai cair: o teto de [vagao] em [at] esquenta
/// durante [leadTime] segundos até o impacto.
///
/// Lê em camadas, de longe para perto: um feixe de luz descendo do alto
/// (vem algo de cima), um anel que se fecha sobre o ponto com quatro
/// setas, a rachadura incandescente abrindo no teto, o brilho de perigo
/// pulsando cada vez mais rápido e brasinhas subindo do metal. No último
/// quarto tudo pisca em branco-quente — é a hora de sair.
///
/// Só desenho: o perigo de verdade é o [BrasaScorch] que nasce no impacto.
class BrasaWarning extends Component {
  BrasaWarning({
    required this.vagao,
    required this.at,
    required this.leadTime,
    required this.isCancelled,
    this.radius = 30,
    super.priority = fxPriorityPhaseEffects,
  });

  final Vagao vagao;
  final Vector2 at;
  final double leadTime;
  final bool Function() isCancelled;
  final double radius;

  /// Quanto o alerta dura depois do impacto (o clarão final).
  static const double flashOut = 0.18;

  double _age = 0;
  double _emitClock = 0;
  final _Sparks _sparks = _Sparks();
  final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..blendMode = BlendMode.plus;
  final Paint _fill = Paint()..blendMode = BlendMode.plus;

  /// 0 quando aparece, 1 no impacto.
  double get progress => (_age / leadTime).clamp(0.0, 1.0);

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    _sparks.update(dt);
    if (isCancelled() || vagao.isRemoved || !vagao.isSolid) {
      removeFromParent();
      return;
    }
    if (_age >= leadTime + flashOut) {
      removeFromParent();
      return;
    }
    if (_age < leadTime) {
      final k = progress;
      _emitClock += dt;
      if (_emitClock > 0.07 - 0.05 * k) {
        _emitClock = 0;
        _sparks.emit(
          x: at.x,
          y: at.y - 2,
          spreadX: radius * (0.4 + 0.6 * k),
          speed: 40 + 110 * k,
          life: 0.7,
          count: 1 + (k * 2).round(),
          palette: const [_danger, _fireHot, _fireLight],
        );
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final c = at.toOffset();
    if (_age >= leadTime) {
      // O clarão do impacto apagando o alerta.
      final f = 1 - ((_age - leadTime) / flashOut).clamp(0.0, 1.0);
      _glow(canvas, c, radius * 3, _fireCore, 0.6 * f, squash: 0.4);
      _sparks.render(canvas);
      return;
    }

    final k = progress;
    final urgent = k > 0.75;
    final pulse = 0.5 + 0.5 * math.sin(_age * (9 + 26 * k));
    final blink = urgent && math.sin(_age * 60) > 0;

    // 1. Feixe descendo do alto — a brasa vem de cima.
    final shaftH = 260 * GameCurves.softOutAt(k);
    final shaftW = radius * (1.3 - 0.6 * k);
    _fill.shader = Gradient.linear(
      Offset(c.dx, c.dy - shaftH),
      c,
      [
        _danger.withValues(alpha: 0),
        _danger.withValues(alpha: 0.16 + 0.34 * k),
      ],
    );
    canvas.drawRect(
      Rect.fromLTRB(c.dx - shaftW, c.dy - shaftH, c.dx + shaftW, c.dy),
      _fill,
    );
    _fill.shader = null;

    // 2. O brilho de perigo no teto, pulsando cada vez mais rápido.
    _glow(
      canvas,
      c,
      radius * (1.6 + 0.6 * k),
      blink ? _fireCore : _danger,
      (0.25 + 0.5 * k) * (0.55 + 0.45 * pulse),
      squash: 0.4,
    );

    // 3. A rachadura incandescente abrindo do centro para as bordas.
    final crackW = radius * 1.2 * GameCurves.softOutAt(k);
    _fill.color = (blink ? _fireCore : _fireHot)
        .withValues(alpha: (0.45 + 0.55 * k) * (0.6 + 0.4 * pulse));
    canvas.drawRect(
      Rect.fromLTRB(c.dx - crackW, c.dy - 2, c.dx + crackW, c.dy + 1),
      _fill,
    );
    _fill.color = _fireCore.withValues(alpha: 0.5 * k);
    canvas.drawRect(
      Rect.fromLTRB(c.dx - crackW * 0.5, c.dy - 1, c.dx + crackW * 0.5, c.dy),
      _fill,
    );

    // 4. O anel que se fecha sobre o ponto, achatado na perspectiva do teto.
    final ringR = radius * (3.2 - 2.0 * GameCurves.softOutAt(k));
    final ringColor = blink ? _fireCore : _danger;
    _stroke
      ..strokeWidth = 1.5 + 2.5 * k
      ..color = ringColor.withValues(alpha: 0.35 + 0.6 * k);
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..scale(1, 0.35);
    canvas.drawCircle(Offset.zero, ringR, _stroke);
    // Quatro setas apontando para dentro, girando devagar.
    final spin = _age * 1.5;
    for (var i = 0; i < 4; i++) {
      final a = spin + i * math.pi / 2;
      final dir = Offset(math.cos(a), math.sin(a));
      final tip = dir * (ringR + 4);
      final back = dir * (ringR + 16);
      final side = Offset(-dir.dy, dir.dx) * 7;
      canvas.drawPath(
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(back.dx + side.dx, back.dy + side.dy)
          ..lineTo(back.dx - side.dx, back.dy - side.dy)
          ..close(),
        _fill..color = ringColor.withValues(alpha: 0.3 + 0.6 * k),
      );
    }
    canvas.restore();

    _sparks.render(canvas);
  }
}

// ---------------------------------------------------------------------------
// Brasa da Locomotiva — o cometa
// ---------------------------------------------------------------------------

/// Uma brasa cuspida pela chaminé: um cometa de carvão em brasa que voa em
/// parábola de [from] até [to] (o teto de um vagão) em [flightTime],
/// girado na direção do voo, com rastro de fogo e brasinhas, e chama
/// [onLand] ao tocar.
///
/// Não fere em voo — o perigo é o que ela acende ([BrasaScorch]). O aviso
/// de onde ela cai é um [BrasaWarning] separado, que nasce antes dela.
class BrasaShot extends Component {
  BrasaShot({
    required this.from,
    required this.to,
    required this.flightTime,
    required this.isCancelled,
    this.arcHeight = 300,
    this.onLand,
    super.priority = fxPriorityPhaseEffects,
  });

  final Vector2 from;
  final Vector2 to;
  final double flightTime;
  final double arcHeight;
  final bool Function() isCancelled;
  final void Function(Vector2 at)? onLand;

  double _age = 0;
  double _emitClock = 0;
  final List<Offset> _trail = [];
  final _Sparks _sparks = _Sparks();
  final Paint _ribbon = Paint()
    ..blendMode = BlendMode.plus
    ..strokeCap = StrokeCap.round;
  final Paint _sprite = _spritePaint();
  SpriteAnimationTicker? _ticker;

  @override
  Future<void> onLoad() async {
    final animation = await GridSheets.animation(
      fxBrasaCometaAssetPath,
      frame: Vector2(brasaCometaFrameWidth, brasaCometaFrameHeight),
      count: brasaCometaFrames,
      stepTime: brasaCometaStepTime,
    );
    _ticker = animation.createTicker()
      ..currentIndex = math.Random().nextInt(brasaCometaFrames);
  }

  Vector2 positionAt(double t) {
    final k = t.clamp(0.0, 1.0);
    return Vector2(
      from.x + (to.x - from.x) * k,
      from.y + (to.y - from.y) * k - arcHeight * 4 * k * (1 - k),
    );
  }

  /// Direção do voo em [t] (derivada da parábola).
  double headingAt(double t) {
    final k = t.clamp(0.0, 1.0);
    final dx = to.x - from.x;
    final dy = (to.y - from.y) - arcHeight * 4 * (1 - 2 * k);
    return math.atan2(dy, dx);
  }

  Vector2 get position => positionAt(_age / flightTime);

  @override
  void update(double dt) {
    super.update(dt);
    if (isCancelled()) {
      removeFromParent();
      return;
    }
    _age += dt;
    _ticker?.update(dt);
    _sparks.update(dt);
    final p = position;
    _trail.insert(0, p.toOffset());
    if (_trail.length > 12) {
      _trail.removeLast();
    }
    _emitClock += dt;
    if (_emitClock > 0.02) {
      _emitClock = 0;
      _sparks.emit(
        x: p.x,
        y: p.y,
        spreadX: 5,
        spreadY: 5,
        speed: 35,
        life: 0.45,
        count: 2,
      );
    }
    if (_age >= flightTime) {
      onLand?.call(to.clone());
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final k = (_age / flightTime).clamp(0.0, 1.0);
    _sparks.render(canvas);

    // Rastro: uma fita de fogo afinando para trás.
    for (var i = 0; i < _trail.length - 1; i++) {
      final fade = 1 - i / _trail.length;
      _ribbon
        ..strokeWidth = 16 * fade
        ..color = Color.lerp(_fireDeep, _fireLight, fade)!
            .withValues(alpha: 0.45 * fade);
      canvas.drawLine(_trail[i], _trail[i + 1], _ribbon);
    }

    final p = position.toOffset();
    final flicker = 0.85 + 0.15 * math.sin(_age * 42);
    _glow(canvas, p, 46 * flicker, _fireHot, 0.55);
    _glow(canvas, p, 18, _fireCore, 0.6);

    final ticker = _ticker;
    if (ticker == null) {
      return;
    }
    // Sai pequena da chaminé e cresce; esticada na descida, pela velocidade.
    final grow = 0.55 + 0.45 * GameCurves.softOutAt((k / 0.3).clamp(0.0, 1.0));
    final stretch = 1 + 0.25 * k * k;
    const w = brasaCometaWidth;
    const h = w * brasaCometaFrameHeight / brasaCometaFrameWidth;
    canvas
      ..save()
      ..translate(p.dx, p.dy)
      ..rotate(headingAt(k))
      ..scale(grow * stretch, grow);
    ticker.getSprite().render(
          canvas,
          position: Vector2(-w * brasaCometaHeadX, -h * brasaCometaHeadY),
          size: Vector2(w, h),
          overridePaint: _sprite,
        );
    canvas.restore();
  }
}

// ---------------------------------------------------------------------------
// Brasa da Locomotiva — a explosão e o fogo no teto
// ---------------------------------------------------------------------------

/// A brasa explodindo no teto de [vagao], em [at].
///
/// Dois tempos, como a erupção das raízes da Árvore:
///  1. **Coluna** ([eruptTime]): a labareda sobe acima da cabeça de quem
///     está ali — nesse instante queima o corpo inteiro, no chão ou pulando
///     baixo por cima.
///  2. **Leito** (até [duration]): o fogo assenta em chamas baixas que só
///     queimam quem pisar nelas.
///
/// Se o player for atingido, chama [onTouch] (o dano e a imunidade pós-
/// golpe ficam com o player). Apaga sozinha se o vagão deixar de ser chão
/// — caiu, foi removido ou trocado pelo empurrão.
class BrasaScorch extends Component {
  BrasaScorch({
    required this.vagao,
    required this.at,
    required this.player,
    required this.onTouch,
    required this.isCancelled,
    this.duration = 1.1,
    this.radius = 30,
    super.priority = fxPriorityPhaseEffects,
  });

  final Vagao vagao;
  final Vector2 at;
  final Player player;
  final void Function() onTouch;
  final bool Function() isCancelled;
  final double duration;

  /// Meia largura da área que queima, em px de mundo.
  final double radius;

  /// Quanto acima do teto o pé ainda conta como "pisando" no leito.
  static const double footTolerance = 16;

  /// Quanto dura a coluna alta da explosão.
  static const double eruptTime = 0.32;

  /// Altura da coluna que fere durante a explosão.
  static const double eruptHitHeight = brasaColunaHeight * 0.85;

  /// Tempo de fade no fim, quando ela já não queima.
  static const double fadeOut = 0.35;

  /// Altura do leito em relação à coluna cheia.
  static const double bedScale = 0.72;

  double _age = 0;
  double _emitClock = 0;
  final _Sparks _sparks = _Sparks();
  final Paint _paint = Paint()..blendMode = BlendMode.plus;
  final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..blendMode = BlendMode.plus;
  final Paint _sprite = _spritePaint();
  final List<SpriteAnimationTicker> _plumes = [];

  bool get burning => _age < duration;
  bool get erupting => _age < eruptTime;

  @override
  Future<void> onLoad() async {
    final animation = await GridSheets.animation(
      fxBrasaColunaAssetPath,
      frame: Vector2(brasaColunaFrameWidth, brasaColunaFrameHeight),
      count: brasaColunaFrames,
      stepTime: brasaColunaStepTime,
    );
    final start = math.Random().nextInt(brasaColunaFrames);
    for (var i = 0; i < 2; i++) {
      _plumes.add(
        animation.createTicker()
          ..currentIndex = (start + i * 13) % brasaColunaFrames,
      );
    }
    _sparks.emit(
      x: at.x,
      y: at.y - 6,
      spreadX: radius,
      speed: 260,
      life: 0.9,
      count: 26,
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    _sparks.update(dt);
    for (final p in _plumes) {
      p.update(dt);
    }
    final gone = isCancelled() ||
        vagao.isRemoved ||
        !vagao.isSolid ||
        _age >= duration + fadeOut;
    if (gone) {
      removeFromParent();
      return;
    }
    _emitClock += dt;
    if (burning && _emitClock > 0.04) {
      _emitClock = 0;
      _sparks.emit(
        x: at.x,
        y: at.y - 20,
        spreadX: radius * 0.9,
        spreadY: 14,
        speed: 90,
        life: 0.9,
        count: 2,
      );
    }
    if (burning && touchesPlayer) {
      onTouch();
    }
  }

  /// Se o fogo está pegando no player agora: o corpo inteiro durante a
  /// coluna, só o pé durante o leito.
  bool get touchesPlayer {
    if (player.isDefeated || player.isRespawning) {
      return false;
    }
    if (erupting) {
      final column = Rect.fromLTRB(
        at.x - radius,
        at.y - eruptHitHeight,
        at.x + radius,
        at.y + footTolerance,
      );
      return column.overlaps(playerBodyRect(player));
    }
    final dx = (player.position.x - at.x).abs();
    final dy = at.y - player.position.y;
    return dx <= radius + projectileBodyHalfWidth * 0.5 &&
        dy >= -footTolerance &&
        dy <= footTolerance;
  }

  /// Altura da labareda, de 0 a ~1.3: sobe de estalo passando do ponto,
  /// assenta no leito e encolhe no fim.
  double get _height {
    if (_age < 0.08) {
      return 1.3 * GameCurves.softOutAt(_age / 0.08);
    }
    if (_age < eruptTime + 0.15) {
      final t = ((_age - 0.08) / (eruptTime + 0.07)).clamp(0.0, 1.0);
      return 1.3 + (bedScale - 1.3) * GameCurves.softOutAt(t);
    }
    final flicker = 1 + math.sin(_age * 23) * 0.05;
    if (burning) {
      return bedScale * flicker;
    }
    final k = 1 - ((_age - duration) / fadeOut).clamp(0.0, 1.0);
    return bedScale * (0.5 + 0.5 * k) * flicker;
  }

  double get _life => burning
      ? 1.0
      : (1 - (_age - duration) / fadeOut).clamp(0.0, 1.0);

  @override
  void render(Canvas canvas) {
    final c = at.toOffset();
    final life = _life;
    final h = _height;

    // Luz do fogo no cenário em volta.
    _glow(
      canvas,
      c.translate(0, -40 * h),
      radius * 3.2,
      _fireHot,
      (0.35 + 0.35 * (h - bedScale).clamp(0.0, 1.0)) * life,
      squash: 0.8,
    );
    // Onda de choque do impacto, rente ao teto.
    if (_age < 0.3) {
      final k = _age / 0.3;
      _ring
        ..strokeWidth = 3 * (1 - k)
        ..color = _fireLight.withValues(alpha: 0.6 * (1 - k));
      canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..scale(1, 0.3)
        ..drawCircle(Offset.zero, radius * (1 + 3 * GameCurves.softOutAt(k)), _ring)
        ..restore();
    }
    // A mancha incandescente no metal.
    canvas.drawOval(
      Rect.fromCenter(center: c, width: radius * 2.6, height: 12),
      _paint..color = _fireHot.withValues(alpha: 0.5 * life),
    );
    canvas.drawOval(
      Rect.fromCenter(center: c, width: radius * 1.4, height: 5),
      _paint..color = _fireCore.withValues(alpha: 0.8 * life),
    );

    // As duas labaredas, espelhadas como nos nós da Árvore.
    if (_plumes.isNotEmpty && life > 0 && h > 0) {
      _sprite.color = const Color(0xFFFFFFFF).withValues(alpha: life);
      final widen = 0.62 + 0.18 * h.clamp(0.0, 1.0);
      for (var i = 0; i < _plumes.length; i++) {
        final side = i == 0 ? -1.0 : 1.0;
        canvas
          ..save()
          ..translate(c.dx + side * radius * 0.4, c.dy + 4)
          ..scale(side * widen, h);
        _plumes[i].getSprite().render(
              canvas,
              position: Vector2(-brasaColunaWidth / 2, -brasaColunaHeight),
              size: Vector2(brasaColunaWidth, brasaColunaHeight),
              overridePaint: _sprite,
            );
        canvas.restore();
      }
    }

    // O clarão branco do primeiro instante.
    if (_age < 0.14) {
      _glow(canvas, c.translate(0, -20), radius * 2.2, _fireCore, 0.45 * (1 - _age / 0.14));
    }
    _sparks.render(canvas);
  }
}

// ---------------------------------------------------------------------------
// Ponteiro Solto
// ---------------------------------------------------------------------------

/// Os tempos do voo do [PonteiroSolto].
enum PonteiroStage { windUp, outbound, hang, returning, deflected }

/// O meio-elo que o RemoverNo arrebentou, voando como bumerangue.
///
///  1. **Arma** ([windUp]): aparece em [start] tremendo, com as pontas em
///     brasa, e uma linha tracejada mostra até onde ele vai. Ainda não fere.
///  2. **Ida**: sai na direção [direction] (+1 / -1 em x) a [speed] e freia
///     até parar depois de [reach] px. A altura acompanha [flightY] — o
///     peito de quem está no trilho naquele x —, então percorre o ziguezague
///     da lista e dá para pular por cima.
///  3. **Ápice** ([hangTime]): fica suspenso girando no lugar — o momento
///     mais fácil de rebater.
///  4. **Volta**: acelera de volta para [returnTo] (a mão do boss) e puxa
///     a altura até [homing] px na direção do peito do player — a volta
///     persegue quem só ficou parado esperando ela passar por cima.
///
/// Fere o player uma vez no voo inteiro ([onHitPlayer]).
///
/// Se a espada acertar o elo ([Player.swordHitbox] vivo) — em qualquer
/// momento, inclusive enquanto arma —, ele é **rebatido**: vira azul, deixa
/// de ferir o player, dispara de volta para o boss em linha reta e, ao
/// chegar, chama [onReturnDeflected] — quem decide se isso dá dano é o
/// diretor.
class PonteiroSolto extends Component {
  PonteiroSolto({
    required Vector2 start,
    required this.direction,
    required this.speed,
    required this.reach,
    required this.flightY,
    required this.returnTo,
    required this.player,
    required this.isCancelled,
    this.onHitPlayer,
    this.onDeflected,
    this.onReturnDeflected,
    this.onCaught,
    this.radius = 20,
    this.windUp = 0.3,
    this.hangTime = 0.22,
    this.homing = 46,
    this.maxLife = 7,
    super.priority = fxPriorityPhaseEffects,
  })  : _start = start.clone(),
        _position = start.clone();

  final double direction;
  final double speed;
  final double reach;
  final double Function(double x) flightY;
  final Vector2 Function() returnTo;
  final Player player;
  final bool Function() isCancelled;
  final void Function(Vector2 at)? onHitPlayer;
  final void Function(Vector2 at)? onDeflected;
  final void Function(Vector2 at)? onReturnDeflected;
  final void Function(Vector2 at)? onCaught;

  /// Raio de contato com o corpo, em px de mundo.
  final double radius;

  /// Quanto tempo ele treme no lugar mostrando o caminho antes de sair.
  final double windUp;

  /// Quanto tempo fica suspenso no ápice.
  final double hangTime;

  /// Quanto a volta pode desviar da linha do trilho para ir atrás do
  /// peito do player.
  final double homing;

  /// Segurança: some depois disso, aconteça o que acontecer.
  final double maxLife;

  /// Velocidade da volta depois de rebatido.
  static const double deflectSpeed = 1150;

  /// Folga extra da espada: rebater tem de ser generoso.
  static const double swordSlack = 14;

  /// Altura do peito acima do pé, para a perseguição da volta.
  static const double chestHeight = 58;

  final Vector2 _start;
  final Vector2 _position;
  Vector2 get position => _position.clone();

  double _vx = 0;
  late final double _decel = speed * speed / (2 * reach);
  PonteiroStage _stage = PonteiroStage.windUp;
  bool _hitPlayer = false;
  double _age = 0;
  double _stageAge = 0;
  double _spin = 0;
  double _emitClock = 0;
  final List<(Offset, double)> _trail = [];
  final _Sparks _sparks = _Sparks();

  PonteiroStage get stage => _stage;
  bool get isReturning => _stage == PonteiroStage.returning;
  bool get isDeflected => _stage == PonteiroStage.deflected;
  bool get hasHitPlayer => _hitPlayer;

  /// Onde ele para antes de voltar (o fim da linha tracejada).
  double get apexX => _start.x + direction * reach;

  SpriteAnimationTicker? _ticker;
  SpriteAnimationTicker? _coldTicker;
  final Paint _sprite = _spritePaint();
  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..blendMode = BlendMode.plus;

  @override
  Future<void> onLoad() async {
    _ticker = (await ParticleSheets.animation(
      fxPonteiroSoltoAssetPath,
      stepTime: ponteiroSoltoStepTime,
      loop: true,
    ))
        .createTicker();
    _coldTicker = (await ParticleSheets.animation(
      fxPonteiroRebatidoAssetPath,
      stepTime: ponteiroSoltoStepTime,
      loop: true,
    ))
        .createTicker();
  }

  void _enter(PonteiroStage stage) {
    _stage = stage;
    _stageAge = 0;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (isCancelled()) {
      removeFromParent();
      return;
    }
    _age += dt;
    _stageAge += dt;
    _sparks.update(dt);
    if (_age >= maxLife) {
      removeFromParent();
      return;
    }
    _ticker?.update(dt);
    _coldTicker?.update(dt);

    final home = returnTo();
    switch (_stage) {
      case PonteiroStage.windUp:
        _spin += dt * (2 + 18 * (_stageAge / windUp).clamp(0.0, 1.0));
        _checkContacts(canHurt: false);
        if (_stage == PonteiroStage.windUp && _stageAge >= windUp) {
          _vx = direction * speed;
          _enter(PonteiroStage.outbound);
        }
      case PonteiroStage.outbound:
        final before = _vx;
        _vx -= direction * _decel * dt;
        if (before.sign != _vx.sign || _vx == 0) {
          _vx = 0;
          _enter(PonteiroStage.hang);
        }
        _position.x += _vx * dt;
        _followRail(dt, home, chase: false);
        _spin += dt * (14 + _vx.abs() / 30);
        _checkContacts(canHurt: true);
      case PonteiroStage.hang:
        _spin += dt * 26;
        _followRail(dt, home, chase: false);
        _checkContacts(canHurt: true);
        if (_stage == PonteiroStage.hang && _stageAge >= hangTime) {
          _enter(PonteiroStage.returning);
        }
      case PonteiroStage.returning:
        final homeSign = (home.x - _position.x).sign;
        _vx += homeSign * _decel * 1.15 * dt;
        _vx = _vx.clamp(-speed * 1.15, speed * 1.15);
        _position.x += _vx * dt;
        _followRail(dt, home, chase: true);
        _spin += dt * (14 + _vx.abs() / 30);
        if ((home.x - _position.x).sign != homeSign) {
          // Passou da mão: o boss pegou de volta.
          onCaught?.call(home.clone());
          removeFromParent();
          return;
        }
        _checkContacts(canHurt: true);
      case PonteiroStage.deflected:
        _spin += dt * 34;
        final to = home - _position;
        final step = deflectSpeed * dt;
        if (to.length <= step + radius) {
          _position.setFrom(home);
          onReturnDeflected?.call(home.clone());
          removeFromParent();
          return;
        }
        _position.addScaled(to.normalized(), step);
    }

    _trail.insert(0, (_position.toOffset(), _spin));
    if (_trail.length > 6) {
      _trail.removeLast();
    }
    _emitClock += dt;
    if (_stage != PonteiroStage.windUp && _emitClock > 0.03) {
      _emitClock = 0;
      _sparks.emit(
        x: _position.x,
        y: _position.y,
        spreadX: 6,
        spreadY: 6,
        speed: 30,
        drift: -_vx * 0.1,
        life: 0.4,
        palette: isDeflected
            ? const [_deflectCold, _deflectCore]
            : const [_fireHot, _fireLight, _fireCore],
      );
    }
  }

  /// Assenta na altura de voo e ondula. Perto da mão, sobe/desce para ela;
  /// no resto, segue o trilho — e, na volta, puxa para o peito do player.
  void _followRail(double dt, Vector2 home, {required bool chase}) {
    final nearHome = (home.x - _position.x).abs() < 120;
    var targetY = flightY(_position.x);
    if (chase && !player.isDefeated && !player.isRespawning) {
      final chest = player.position.y - chestHeight;
      targetY += (chest - targetY).clamp(-homing, homing);
    }
    if (nearHome && _stage == PonteiroStage.returning) {
      targetY = home.y;
    }
    targetY += math.sin(_age * 7) * 8;
    _position.y += (targetY - _position.y) * math.min(1, dt * 6);
  }

  void _checkContacts({required bool canHurt}) {
    if (player.isDefeated || player.isRespawning) {
      return;
    }
    final c = _position.toOffset();
    final sword = player.swordHitbox;
    if (sword.isLoaded &&
        sword.isLive &&
        _circleHitsRect(c, radius + swordSlack, sword.hitbox.toAbsoluteRect())) {
      _enter(PonteiroStage.deflected);
      _trail.clear();
      _sparks.emit(
        x: c.dx,
        y: c.dy,
        spreadX: 8,
        spreadY: 8,
        speed: 220,
        life: 0.5,
        count: 18,
        palette: const [_deflectCold, _deflectCore],
      );
      onDeflected?.call(_position.clone());
      return;
    }
    if (canHurt &&
        !_hitPlayer &&
        _circleHitsRect(c, radius, playerBodyRect(player))) {
      _hitPlayer = true;
      onHitPlayer?.call(_position.clone());
    }
  }

  @override
  void render(Canvas canvas) {
    final cold = isDeflected;
    final hot = cold ? _deflectCold : _fireHot;
    final p = _position.toOffset();

    if (_stage == PonteiroStage.windUp) {
      _renderPathPreview(canvas);
    }
    _sparks.render(canvas);

    // Rastro: uma fita na cor do elo e, por cima, os fantasmas do giro.
    for (var i = 0; i < _trail.length - 1; i++) {
      final fade = 1 - i / _trail.length;
      _line
        ..strokeWidth = (cold ? 14 : 10) * fade
        ..color = hot.withValues(alpha: 0.35 * fade);
      canvas.drawLine(_trail[i].$1, _trail[i + 1].$1, _line);
    }

    final glowPulse = 0.85 + 0.15 * math.sin(_age * 30);
    final windK = _stage == PonteiroStage.windUp
        ? (_stageAge / windUp).clamp(0.0, 1.0)
        : 1.0;
    final hangBoost = _stage == PonteiroStage.hang ? 1.35 : 1.0;
    _glow(
      canvas,
      p,
      radius * 2.8 * hangBoost * glowPulse,
      hot,
      (cold ? 0.75 : 0.65) * windK,
    );
    _glow(canvas, p, radius * 1.1, cold ? _deflectCore : _fireCore,
        0.35 * windK * glowPulse);

    final ticker = cold ? _coldTicker : _ticker;
    if (ticker == null) {
      return;
    }
    // O ferro em brasa: o desenho puxado para a cor do brilho.
    _sprite.colorFilter = ColorFilter.mode(
      hot.withValues(alpha: 0.28 + 0.12 * glowPulse),
      BlendMode.srcATop,
    );
    final sprite = ticker.getSprite();
    const size = ponteiroSoltoSpriteWidth;
    // Fantasmas do giro (borrão de movimento).
    for (var i = _trail.length - 1; i >= 1; i--) {
      final fade = 1 - i / _trail.length;
      _drawLink(canvas, sprite, _trail[i].$1, _trail[i].$2, size,
          alpha: 0.28 * fade * windK);
    }
    // Arma tremendo: um chacoalhão que aumenta até soltar.
    var at = p;
    if (_stage == PonteiroStage.windUp) {
      final shake = 1.5 + 3.5 * windK;
      at = p.translate(
        math.sin(_age * 71) * shake,
        math.cos(_age * 53) * shake,
      );
    }
    final scale = _stage == PonteiroStage.windUp
        ? 0.6 + 0.4 * GameCurves.softOutAt(windK)
        : 1.0;
    _drawLink(canvas, sprite, at, _spin, size * scale, alpha: 1);
  }

  void _drawLink(
    Canvas canvas,
    Sprite sprite,
    Offset at,
    double angle,
    double size, {
    required double alpha,
  }) {
    if (alpha <= 0) {
      return;
    }
    _sprite.color = const Color(0xFFFFFFFF).withValues(alpha: alpha.clamp(0, 1));
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(angle);
    sprite.render(
      canvas,
      position: Vector2(-size / 2, -size / 2),
      size: Vector2.all(size),
      overridePaint: _sprite,
    );
    canvas.restore();
  }

  /// A linha tracejada da ida, andando para o ápice, e a marca de onde ele
  /// vai dar a volta.
  void _renderPathPreview(Canvas canvas) {
    final k = (_stageAge / windUp).clamp(0.0, 1.0);
    final alpha = 0.2 + 0.6 * k;
    final end = apexX;
    final total = (end - _start.x).abs();
    if (total < 1) {
      return;
    }
    const dash = 14.0;
    const gap = 10.0;
    final march = (_age * 120) % (dash + gap);
    _line
      ..strokeWidth = 3
      ..color = _danger.withValues(alpha: alpha);
    for (var d = march - (dash + gap); d < total * k; d += dash + gap) {
      final a = math.max(0.0, d);
      final b = math.min(total * k, d + dash);
      if (b <= a) continue;
      final xa = _start.x + direction * a;
      final xb = _start.x + direction * b;
      canvas.drawLine(
        Offset(xa, flightY(xa)),
        Offset(xb, flightY(xb)),
        _line,
      );
    }
    // Marca do ápice: um gancho de seta voltando.
    final apex = Offset(end, flightY(end));
    _line
      ..strokeWidth = 3
      ..color = _danger.withValues(alpha: alpha * k);
    canvas.drawCircle(apex, 10 + 6 * (1 - k), _line);
    final back = -direction;
    canvas
      ..drawLine(apex, apex.translate(back * 14, -8), _line)
      ..drawLine(apex, apex.translate(back * 14, 8), _line);
  }
}

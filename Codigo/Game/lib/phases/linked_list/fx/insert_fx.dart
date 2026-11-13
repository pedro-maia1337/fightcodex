/// Animações do InserirNo (e o corte da espada no boss).
///
/// Antes, com o trem cheio, o insert não mostrava nó novo nenhum: o slot 0
/// continuava ocupado e só o tranco e as faíscas diziam que algo tinha
/// acontecido. Estas peças contam a operação inteira:
///
///  1. [ChargeGather] — o boss junta pressão na caldeira durante o apito;
///  2. [IncomingWagon] — o vagão novo desce acorrentado sobre o slot 0,
///     balança no telegraph e é cravado no trilho no instante do empurrão;
///  3. [ImpactFlare] + [ShoveStreaks] — o clarão do engate e as linhas de
///     velocidade correndo pelo trem, vagão a vagão, na onda do tranco;
///  4. [PointerRelink] — a seta `novo.next = head` e a placa HEAD saltando
///     para o nó novo, que é a lição da operação.
///
/// Só apresentação, como o resto de `fx/`: nenhuma destas peças toca slot,
/// colisor ou player. O [AttackDirector] decide quando cada uma toca.
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter/painting.dart'
    show TextPainter, TextSpan, TextStyle, TextDirection, FontWeight, Shadow;

import '../../../shared/fx/game_curves.dart';
import '../wagon/vagao.dart';
import 'linked_list_effects.dart';
import 'texture_smoothing.dart';

/// Cor quente das peças do insert (a mesma família do telegraph amarelo).
const Color insertFxGold = Color(0xFFFFC24A);
const Color insertFxHot = Color(0xFFFFF1C2);

TextPainter _label(String text, double size, Color color) => TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'PressStart2P',
          fontSize: size,
          color: color,
          fontWeight: FontWeight.w400,
          shadows: const [
            Shadow(color: Color(0xCC000000), offset: Offset(2, 2)),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

// ---------------------------------------------------------------------------
// 1. Pressão na caldeira
// ---------------------------------------------------------------------------

/// Brasas espiralando para dentro de [centre] por [duration] segundos, com
/// um núcleo que esquenta até estourar num clarão — o boss carregando o
/// empurrão enquanto apita.
class ChargeGather extends Component {
  ChargeGather({
    required this.centre,
    required this.duration,
    this.radius = 170,
    this.count = 16,
    this.isCancelled,
    super.priority = fxPriorityPhaseEffects,
  }) {
    for (var i = 0; i < count; i++) {
      _motes.add(_Mote(
        angle: _rng.nextDouble() * math.pi * 2,
        phase: _rng.nextDouble(),
        speed: 0.9 + _rng.nextDouble() * 0.8,
      ));
    }
  }

  final Vector2 centre;
  final double duration;
  final double radius;
  final int count;
  final bool Function()? isCancelled;

  static const double _burst = 0.22;

  final math.Random _rng = math.Random();
  final List<_Mote> _motes = [];
  double _age = 0;
  final Paint _paint = Paint()
    ..blendMode = BlendMode.plus
    ..strokeCap = StrokeCap.round;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= duration + _burst || (isCancelled?.call() ?? false)) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final k = (_age / duration).clamp(0.0, 1.0);
    final c = centre.toOffset();
    if (_age < duration) {
      for (final m in _motes) {
        // Each mote loops inward; the loop speeds up as the charge grows.
        final t = (m.phase + _age * m.speed * (0.8 + 1.6 * k)) % 1.0;
        final r = radius * (1 - t) * (1 - t);
        final a = m.angle + t * 2.4;
        final p = c + Offset(math.cos(a), math.sin(a)) * r;
        final tail = c +
            Offset(math.cos(a - 0.25), math.sin(a - 0.25)) * (r + 22 * (1 - t));
        final life = math.sin(t * math.pi);
        _paint
          ..strokeWidth = 3.5
          ..color = insertFxGold.withValues(alpha: 0.75 * life);
        canvas.drawLine(tail, p, _paint);
      }
      // The core heats up and throbs faster.
      final throb = 0.75 + 0.25 * math.sin(_age * (8 + 20 * k));
      _paint.color = insertFxGold.withValues(alpha: 0.18 + 0.32 * k * throb);
      canvas.drawCircle(c, 18 + 30 * k * throb, _paint);
      _paint.color = insertFxHot.withValues(alpha: 0.25 + 0.5 * k);
      canvas.drawCircle(c, 6 + 10 * k, _paint);
    } else {
      final b = ((_age - duration) / _burst).clamp(0.0, 1.0);
      _paint.color = insertFxHot.withValues(alpha: 0.8 * (1 - b));
      canvas.drawCircle(c, 30 + 90 * GameCurves.softOutAt(b), _paint);
    }
  }
}

class _Mote {
  _Mote({required this.angle, required this.phase, required this.speed});
  final double angle;
  final double phase;
  final double speed;
}

// ---------------------------------------------------------------------------
// 2. O vagão novo
// ---------------------------------------------------------------------------

/// O nó novo chegando: desce por uma corrente até pairar sobre o slot 0,
/// balança brilhando durante o telegraph e, nos últimos [slamTime]s, é
/// cravado no trilho. Ao tocar o trilho estoura num clarão branco e some —
/// o vagão real do slot 0 assume dali (ver `Vagao.flash`).
///
/// O tempo é todo derivado de [telegraph], que é o mesmo número que o
/// diretor espera, então a cravada cai exatamente no frame do empurrão.
class IncomingWagon extends Component {
  IncomingWagon({
    required this.ground,
    required this.telegraph,
    this.hoverHeight = 175,
    this.isCancelled,
    super.priority = fxPriorityPhaseEffects,
  });

  /// Onde o vagão encosta no trilho (o ponto de chão do slot 0).
  final Vector2 ground;
  final double telegraph;
  final double hoverHeight;
  final bool Function()? isCancelled;

  static const double slamTime = 0.12;
  static const double _flashTime = 0.2;
  static const double _dropHeight = 620;

  Sprite? _sprite;
  double _scale = 1;
  double _age = 0;
  late final TextPainter _tag = _label('NOVO', 14, insertFxHot);

  double get _dropIn => math.min(0.45, telegraph * 0.35);

  @override
  Future<void> onLoad() async {
    final image = await Flame.images.load(vagaoIdleAssetPath);
    _sprite = Sprite(image);
    _scale = vagaoDisplayWidth / image.width;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= telegraph + _flashTime || (isCancelled?.call() ?? false)) {
      removeFromParent();
    }
  }

  /// Altura acima do chão (px) no tempo atual.
  double get _lift {
    final slamStart = telegraph - slamTime;
    if (_age < _dropIn) {
      final k = GameCurves.impactOut.transform((_age / _dropIn).clamp(0.0, 1.0));
      return _dropHeight + (hoverHeight - _dropHeight) * k;
    }
    if (_age < slamStart) {
      // Bobbing on the chain while it hangs.
      return hoverHeight + 6 * math.sin((_age - _dropIn) * 5);
    }
    if (_age < telegraph) {
      final k = ((_age - slamStart) / slamTime).clamp(0.0, 1.0);
      return hoverHeight * (1 - k * k);
    }
    return 0;
  }

  @override
  void render(Canvas canvas) {
    final sprite = _sprite;
    if (sprite == null) return;
    final landed = _age >= telegraph;
    final flash =
        landed ? ((_age - telegraph) / _flashTime).clamp(0.0, 1.0) : 0.0;
    final hanging = _age < telegraph - slamTime;
    final k = (_age / telegraph).clamp(0.0, 1.0);
    final lift = _lift;
    final w = sprite.srcSize.x * _scale;
    final h = sprite.srcSize.y * _scale;
    final sway = hanging ? 0.05 * math.sin(_age * 3.2) * (1 - k) : 0.0;
    final bottom = Offset(ground.x, ground.y - lift);

    // The chain it hangs from, up off the top of the screen.
    if (!landed) {
      final top = Offset(bottom.dx, bottom.dy - h - 900);
      final hook = Offset(
        bottom.dx + math.sin(sway) * h * 0.6,
        bottom.dy - h * 0.82,
      );
      _drawChain(canvas, top, hook, taut: !hanging);
    }

    canvas
      ..save()
      ..translate(bottom.dx, bottom.dy)
      ..rotate(sway);

    // Squash on landing, stretch while it is being slammed down.
    final sx = landed ? 1 + 0.18 * (1 - flash) : (hanging ? 1.0 : 0.92);
    final sy = landed ? 1 - 0.22 * (1 - flash) : (hanging ? 1.0 : 1.1);
    canvas.scale(sx, sy);

    final rect = Rect.fromLTWH(-w / 2, -h, w, h);
    final pulse = 0.55 + 0.45 * math.sin(_age * (6 + 14 * k));

    // Hot outline: the sprite blown up a touch, tinted gold, additive.
    final glow = Paint()
      ..filterQuality = linkedListTextureQuality
      ..blendMode = BlendMode.plus
      ..colorFilter = ColorFilter.mode(
        insertFxGold.withValues(alpha: landed ? 1 - flash : 0.35 + 0.4 * pulse),
        BlendMode.srcIn,
      );
    final grow = rect.inflate(6 + 4 * pulse);
    sprite.renderRect(canvas, grow, overridePaint: glow);

    final body = Paint()
      ..filterQuality = linkedListTextureQuality
      ..color = Color.fromRGBO(255, 255, 255, landed ? 1 - flash : 0.92);
    sprite.renderRect(canvas, rect, overridePaint: body);
    if (landed) {
      sprite.renderRect(
        canvas,
        rect,
        overridePaint: Paint()
          ..filterQuality = linkedListTextureQuality
          ..colorFilter = ColorFilter.mode(
            insertFxHot.withValues(alpha: 1 - flash),
            BlendMode.srcATop,
          ),
      );
    }
    canvas.restore();

    if (hanging && _age > _dropIn * 0.6) {
      _tag.paint(
        canvas,
        Offset(bottom.dx - _tag.width / 2, bottom.dy - h - 46 - 4 * pulse),
      );
    }
  }

  void _drawChain(Canvas canvas, Offset from, Offset to, {required bool taut}) {
    const linkLength = 22.0;
    final delta = to - from;
    final length = delta.distance;
    if (length <= 0) return;
    final dir = delta / length;
    final links = (length / linkLength).floor();
    final dark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = const Color(0xFF2A2420);
    final lit = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = taut ? insertFxHot : const Color(0xFF8A7A66);
    for (var i = 0; i < links; i++) {
      final centre = from + dir * (i * linkLength + linkLength / 2);
      final along = i.isEven;
      final rect = Rect.fromCenter(
        center: centre,
        width: along ? 10 : 6,
        height: linkLength + 4,
      );
      final rr = RRect.fromRectAndRadius(rect, const Radius.circular(5));
      canvas
        ..drawRRect(rr, dark)
        ..drawRRect(rr, lit);
    }
  }
}

// ---------------------------------------------------------------------------
// 3. O impacto
// ---------------------------------------------------------------------------

/// Clarão alongado no ponto do engate: uma elipse horizontal que estica e
/// some, com uma cruz de luz — o "TUM" do empurrão.
class ImpactFlare extends Component {
  ImpactFlare({
    required this.centre,
    this.size = 260,
    this.duration = 0.24,
    this.color = insertFxHot,
    super.priority = fxPriorityPhaseEffects,
  });

  final Vector2 centre;
  final double size;
  final double duration;
  final Color color;
  double _age = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= duration) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final k = (_age / duration).clamp(0.0, 1.0);
    final grow = GameCurves.softOutAt(k);
    final fade = 1 - k;
    final c = centre.toOffset();
    final paint = Paint()..blendMode = BlendMode.plus;
    paint.color = color.withValues(alpha: 0.85 * fade);
    canvas.drawOval(
      Rect.fromCenter(
        center: c,
        width: size * (0.3 + 1.0 * grow),
        height: 34 * (1 - 0.6 * k),
      ),
      paint,
    );
    paint.color = insertFxGold.withValues(alpha: 0.6 * fade);
    canvas.drawOval(
      Rect.fromCenter(
        center: c,
        width: 26 * (1 - 0.5 * k),
        height: size * 0.55 * (0.4 + 0.6 * grow),
      ),
      paint,
    );
    paint.color = insertFxHot.withValues(alpha: fade);
    canvas.drawCircle(c, 14 * fade + 4, paint);
  }
}

/// Linhas de velocidade correndo pelo trem, uma rajada por vagão, cada uma
/// atrasada como a onda do tranco — o empurrão viajando pela lista.
class ShoveStreaks extends Component {
  ShoveStreaks({
    required List<(Vector2 point, double delay)> cars,
    this.direction = -1,
    this.perCar = 5,
    super.priority = fxPriorityPhaseEffects,
  }) {
    for (final (point, delay) in cars) {
      for (var i = 0; i < perCar; i++) {
        _streaks.add(_Streak(
          origin: Vector2(
            point.x - direction * (20 + _rng.nextDouble() * 50),
            point.y - 18 - _rng.nextDouble() * 80,
          ),
          delay: delay + _rng.nextDouble() * 0.05,
          length: 60 + _rng.nextDouble() * 70,
          travel: 110 + _rng.nextDouble() * 90,
        ));
      }
      _end = math.max(_end, delay + _life + 0.06);
    }
  }

  final double direction;
  final int perCar;

  static const double _life = 0.28;
  final math.Random _rng = math.Random();
  final List<_Streak> _streaks = [];
  double _end = 0;
  double _age = 0;
  final Paint _paint = Paint()
    ..blendMode = BlendMode.plus
    ..strokeCap = StrokeCap.round;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= _end) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    for (final s in _streaks) {
      final t = (_age - s.delay) / _life;
      if (t < 0 || t > 1) continue;
      final head = s.origin.x + direction * s.travel * GameCurves.softOutAt(t);
      final tail = head - direction * s.length * (1 - t);
      final alpha = math.sin(t * math.pi);
      _paint
        ..strokeWidth = 4
        ..color = insertFxGold.withValues(alpha: 0.45 * alpha);
      canvas.drawLine(Offset(tail, s.origin.y), Offset(head, s.origin.y), _paint);
      _paint
        ..strokeWidth = 1.6
        ..color = insertFxHot.withValues(alpha: 0.9 * alpha);
      canvas.drawLine(Offset(tail, s.origin.y), Offset(head, s.origin.y), _paint);
    }
  }
}

class _Streak {
  _Streak({
    required this.origin,
    required this.delay,
    required this.length,
    required this.travel,
  });
  final Vector2 origin;
  final double delay;
  final double length;
  final double travel;
}

// ---------------------------------------------------------------------------
// 4. O ponteiro
// ---------------------------------------------------------------------------

/// A lição do insert desenhada no cenário: uma seta em arco nasce no nó
/// novo e aponta para o antigo head (`novo.next = head`), e então a placa
/// HEAD salta para cima do nó novo (`head = novo`).
class PointerRelink extends Component {
  PointerRelink({
    required this.from,
    required this.to,
    this.delay = 0.12,
    this.drawTime = 0.32,
    this.hold = 0.9,
    this.fadeTime = 0.3,
    super.priority = fxPriorityPhaseEffects + 1,
  });

  /// Topo do nó novo e topo do antigo head.
  final Vector2 from;
  final Vector2 to;
  final double delay;
  final double drawTime;
  final double hold;
  final double fadeTime;

  double _age = 0;
  late final TextPainter _next = _label('novo.next = head', 11, insertFxHot);
  late final TextPainter _head = _label('HEAD', 16, const Color(0xFF1A1208));

  double get _total => delay + drawTime + hold + fadeTime;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= _total) removeFromParent();
  }

  Offset _bezier(Offset a, Offset c, Offset b, double t) {
    final u = 1 - t;
    return a * (u * u) + c * (2 * u * t) + b * (t * t);
  }

  @override
  void render(Canvas canvas) {
    final t = _age - delay;
    if (t < 0) return;
    final drawK = (t / drawTime).clamp(0.0, 1.0);
    final fadeStart = drawTime + hold;
    final alpha =
        t < fadeStart ? 1.0 : 1 - ((t - fadeStart) / fadeTime).clamp(0.0, 1.0);

    final a = from.toOffset() + const Offset(0, -16);
    final b = to.toOffset() + const Offset(0, -16);
    final control = Offset((a.dx + b.dx) / 2, math.min(a.dy, b.dy) - 120);

    // The arc, drawn progressively from the new node.
    final path = Path()..moveTo(a.dx, a.dy);
    const steps = 24;
    final end = (steps * GameCurves.softOutAt(drawK)).round();
    Offset tip = a;
    Offset prev = a;
    for (var i = 1; i <= end; i++) {
      prev = tip;
      tip = _bezier(a, control, b, i / steps);
      path.lineTo(tip.dx, tip.dy);
    }
    canvas
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF1A1208).withValues(alpha: 0.7 * alpha),
      )
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = insertFxGold.withValues(alpha: alpha),
      );

    // Arrowhead along the last segment.
    if (end > 0) {
      final d = tip - prev;
      final angle = math.atan2(d.dy, d.dx);
      const len = 18.0;
      final head = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(
          tip.dx - len * math.cos(angle - 0.5),
          tip.dy - len * math.sin(angle - 0.5),
        )
        ..lineTo(
          tip.dx - len * math.cos(angle + 0.5),
          tip.dy - len * math.sin(angle + 0.5),
        )
        ..close();
      canvas.drawPath(
        head,
        Paint()..color = insertFxHot.withValues(alpha: alpha),
      );
    }

    // The label rides the apex once the arrow is half drawn.
    if (drawK > 0.5) {
      final apex = _bezier(a, control, b, 0.5);
      canvas.saveLayer(
        null,
        Paint()..color = Color.fromRGBO(0, 0, 0, alpha),
      );
      _next.paint(
        canvas,
        Offset(apex.dx - _next.width / 2, apex.dy - _next.height - 10),
      );
      canvas.restore();
    }

    // HEAD plaque pops onto the new node when the arrow lands.
    if (drawK >= 1) {
      final popK = ((t - drawTime) / 0.22).clamp(0.0, 1.0);
      final scale = GameCurves.impactOut.transform(popK);
      final centre = a + Offset(0, -64 - 10 * (1 - popK));
      canvas
        ..save()
        ..translate(centre.dx, centre.dy)
        ..scale(scale);
      final plate = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset.zero,
          width: _head.width + 22,
          height: _head.height + 16,
        ),
        const Radius.circular(6),
      );
      canvas
        ..drawRRect(
          plate,
          Paint()..color = insertFxGold.withValues(alpha: alpha),
        )
        ..drawRRect(
          plate,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = insertFxHot.withValues(alpha: alpha),
        );
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, alpha));
      _head.paint(canvas, Offset(-_head.width / 2, -_head.height / 2));
      canvas
        ..restore()
        ..restore();
    }
  }
}

// ---------------------------------------------------------------------------
// Golpe da espada no boss
// ---------------------------------------------------------------------------

/// O rastro do corte no boss: um arco de lâmina na direção do golpe (dois,
/// cruzados, no finalizador).
class SlashMark extends Component {
  SlashMark({
    required this.centre,
    required this.direction,
    this.heavy = false,
    this.duration = 0.22,
    super.priority = fxPriorityPhaseEffects + 1,
  });

  final Vector2 centre;

  /// +1 = golpe da esquerda para a direita.
  final double direction;
  final bool heavy;
  final double duration;
  double _age = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= duration) removeFromParent();
  }

  void _arc(Canvas canvas, double tilt, double k, double size) {
    final sweep = math.pi * 0.75;
    final drawn = sweep * GameCurves.softOutAt(math.min(1, k * 2.2));
    final fade = 1 - k;
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: size * 2,
      height: size * 0.9,
    );
    canvas
      ..save()
      ..rotate(tilt);
    final start = direction > 0 ? math.pi * 1.15 : -math.pi * 0.15 - drawn;
    canvas
      ..drawArc(
        rect,
        start,
        drawn,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..blendMode = BlendMode.plus
          ..strokeWidth = (heavy ? 18 : 12) * fade
          ..color = insertFxGold.withValues(alpha: 0.55 * fade),
      )
      ..drawArc(
        rect,
        start,
        drawn,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..blendMode = BlendMode.plus
          ..strokeWidth = (heavy ? 6 : 4) * fade
          ..color = const Color(0xFFFFFFFF).withValues(alpha: fade),
      )
      ..restore();
  }

  @override
  void render(Canvas canvas) {
    final k = (_age / duration).clamp(0.0, 1.0);
    canvas
      ..save()
      ..translate(centre.x, centre.y);
    _arc(canvas, direction * -0.35, k, heavy ? 95 : 75);
    if (heavy) {
      _arc(canvas, direction * 0.55, math.max(0, k - 0.12), 95);
    }
    canvas.restore();
  }
}

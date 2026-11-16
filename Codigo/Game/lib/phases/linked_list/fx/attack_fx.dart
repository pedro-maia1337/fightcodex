/// Animated pieces of the boss's attacks and of the hits on him: the
/// reticle that locks onto a wagon, the chain he lashes at it, sparks,
/// shockwaves, and the wagon plunging into the lava.
///
/// Presentation only, like the rest of `fx/`: the [AttackDirector] decides
/// when each one plays, and none of them touches a slot, a collider or the
/// player.
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../../shared/fx/game_curves.dart';
import '../wagon/chain_segment.dart';
import '../wagon/vagao.dart';
import 'ambient_light.dart';
import 'linked_list_effects.dart';
import 'texture_smoothing.dart';

// ---------------------------------------------------------------------------
// Sparks
// ---------------------------------------------------------------------------

/// A spray of short, hot streaks thrown from [origin] around [angle]
/// (radians, 0 = right, y down), falling under gravity and cooling as they
/// go. Additive, so it reads as light.
class SparkSpray extends Component {
  SparkSpray({
    required Vector2 origin,
    required double angle,
    this.spread = math.pi / 3,
    int count = 14,
    double minSpeed = 220,
    double maxSpeed = 520,
    this.gravity = 900,
    this.lifetime = 0.45,
    this.color = const Color(0xFFFFB45A),
    this.coreColor = const Color(0xFFFFF0C8),
    this.width = 2.2,
    int? seed,
    super.priority = fxPriorityPhaseEffects,
  }) {
    final rng = math.Random(seed);
    for (var i = 0; i < count; i++) {
      final a = angle + (rng.nextDouble() - 0.5) * spread;
      final v = minSpeed + rng.nextDouble() * (maxSpeed - minSpeed);
      _sparks.add(
        _Spark(
          origin.clone(),
          Vector2(math.cos(a), math.sin(a)) * v,
          0.6 + rng.nextDouble() * 0.4,
        ),
      );
    }
  }

  final double spread;
  final double gravity;
  final double lifetime;
  final Color color;
  final Color coreColor;
  final double width;

  final List<_Spark> _sparks = [];
  double _age = 0;
  final Paint _paint = Paint()
    ..blendMode = BlendMode.plus
    ..strokeCap = StrokeCap.round;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= lifetime) {
      removeFromParent();
      return;
    }
    for (final s in _sparks) {
      s.velocity.y += gravity * dt;
      s.velocity.scale(math.pow(0.06, dt).toDouble());
      s.position.addScaled(s.velocity, dt);
    }
  }

  @override
  void render(Canvas canvas) {
    for (final s in _sparks) {
      final life = 1 - _age / (lifetime * s.life);
      if (life <= 0) {
        continue;
      }
      // Streak length follows speed: fast sparks smear, slow ones are dots.
      final tail = s.position - s.velocity * 0.03;
      _paint
        ..strokeWidth = width * (0.5 + 0.5 * life) * 2.2
        ..color = color.withValues(alpha: 0.45 * life);
      canvas.drawLine(tail.toOffset(), s.position.toOffset(), _paint);
      _paint
        ..strokeWidth = width * (0.5 + 0.5 * life)
        ..color = coreColor.withValues(alpha: life);
      canvas.drawLine(tail.toOffset(), s.position.toOffset(), _paint);
    }
  }
}

class _Spark {
  _Spark(this.position, this.velocity, this.life);
  final Vector2 position;
  final Vector2 velocity;

  /// Share of the spray's lifetime this spark lives.
  final double life;
}

// ---------------------------------------------------------------------------
// Shockwave
// ---------------------------------------------------------------------------

/// An expanding ring, flattened into an ellipse ([squash] < 1) so it reads
/// as travelling along the ground/rail rather than as a bubble.
class Shockwave extends Component {
  Shockwave({
    required this.centre,
    this.radius = 120,
    this.squash = 0.35,
    this.duration = 0.4,
    this.thickness = 6,
    this.color = const Color(0xFFFFD08A),
    super.priority = fxPriorityPhaseEffects,
  });

  final Vector2 centre;
  final double radius;
  final double squash;
  final double duration;
  final double thickness;
  final Color color;
  double _age = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final k = (_age / duration).clamp(0.0, 1.0);
    final r = radius * GameCurves.softOutAt(k);
    final fade = 1 - k;
    canvas
      ..save()
      ..translate(centre.x, centre.y)
      ..scale(1, squash);
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness * fade / squash.clamp(0.3, 1.0)
        ..blendMode = BlendMode.plus
        ..color = color.withValues(alpha: 0.8 * fade),
    );
    canvas.restore();
  }
}

// ---------------------------------------------------------------------------
// Target reticle
// ---------------------------------------------------------------------------

/// Four corner brackets that close in on [target] over [duration] while
/// turning square, pulsing faster as the moment approaches, and snap shut
/// with a flash at the end — the boss locking onto a node.
class TargetReticle extends PositionComponent {
  TargetReticle({
    required Vector2 target,
    required this.duration,
    required this.color,
    this.startSize = 230,
    this.endSize = 108,
    super.priority = fxPriorityPhaseEffects,
  }) : super(position: target);

  final double duration;
  final Color color;
  final double startSize;
  final double endSize;

  /// How long the closing flash lasts after [duration].
  static const double lockFlash = 0.18;

  double _age = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= duration + lockFlash) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final k = (_age / duration).clamp(0.0, 1.0);
    final close = GameCurves.softOutAt(k);
    final half = (startSize + (endSize - startSize) * close) / 2;
    final locked = _age >= duration;
    // Pulse rate climbs from 3 to 14 Hz as the lock approaches.
    final pulse = locked
        ? 1.0
        : 0.6 + 0.4 * math.sin(_age * (6 + 22 * k * k) * math.pi);
    final flash =
        locked ? 1 - ((_age - duration) / lockFlash).clamp(0.0, 1.0) : 0.0;

    canvas
      ..save()
      ..rotate((1 - close) * math.pi / 4);
    final arm = half * 0.42;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = locked ? 5 : 3.5
      ..strokeCap = StrokeCap.square
      ..color = color.withValues(alpha: locked ? flash : 0.9 * pulse);
    for (final (sx, sy) in const [(-1, -1), (1, -1), (1, 1), (-1, 1)]) {
      final corner = Offset(sx * half, sy * half);
      canvas
        ..drawLine(corner, corner + Offset(-sx * arm, 0), paint)
        ..drawLine(corner, corner + Offset(0, -sy * arm), paint);
    }
    // Centre pip, and a burst of light on lock.
    canvas.drawCircle(
      Offset.zero,
      3,
      Paint()..color = color.withValues(alpha: 0.8 * pulse * (1 - flash)),
    );
    if (locked) {
      canvas.drawCircle(
        Offset.zero,
        half * (1 + 0.6 * (1 - flash)),
        Paint()
          ..blendMode = BlendMode.plus
          ..color = color.withValues(alpha: 0.35 * flash),
      );
    }
    canvas.restore();
  }
}

// ---------------------------------------------------------------------------
// Removal telegraph
// ---------------------------------------------------------------------------

/// O aviso do RemoverNo, por cima do retículo: mostra **de onde** vem o
/// golpe e **o que** vai arrebentar.
///
///  * a trajetória da corrente — um arco tracejado da mão do boss até o
///    engate do vagão, com os traços correndo para o alvo e engrossando;
///  * o engate esquentando — brilho vermelho crescendo e rachaduras
///    incandescentes se abrindo no ponto onde a corrente vai morder;
///  * no último quarto, tudo pisca em branco-quente: é a hora de sair.
///
/// Só desenho, como o resto de `fx/`.
class RemovalTelegraph extends Component {
  RemovalTelegraph({
    required this.from,
    required this.vagao,
    required this.duration,
    this.color = const Color(0xFFFF4A3D),
    this.hookHeight = 70,
    super.priority = fxPriorityPhaseEffects,
  });

  /// A mão do boss (lida a cada frame: ele muda de pose no wind-up).
  final Vector2 Function() from;
  final Vagao vagao;
  final double duration;
  final Color color;
  final double hookHeight;

  double _age = 0;
  final math.Random _random = math.Random(7);
  late final List<(double, List<Offset>)> _cracks = [
    for (var i = 0; i < 6; i++) _crack(i),
  ];
  final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..blendMode = BlendMode.plus;
  final Paint _glow = Paint()..blendMode = BlendMode.plus;

  /// Uma rachadura em zigue-zague saindo do engate, em [angle].
  (double, List<Offset>) _crack(int i) {
    final angle = i / 6 * math.pi * 2 + _random.nextDouble() * 0.6;
    final points = <Offset>[Offset.zero];
    var p = Offset.zero;
    for (var s = 0; s < 4; s++) {
      final a = angle + (_random.nextDouble() - 0.5) * 1.1;
      p += Offset(math.cos(a), math.sin(a)) * (5 + _random.nextDouble() * 6);
      points.add(p);
    }
    return (0.15 + _random.nextDouble() * 0.5, points);
  }

  Vector2 get _hook => Vector2(
        vagao.position.x + vagao.landingOffset.x,
        vagao.position.y + vagao.landingOffset.y - hookHeight,
      );

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= duration || vagao.isRemoved) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final k = (_age / duration).clamp(0.0, 1.0);
    final urgent = k > 0.75;
    final blink = urgent && math.sin(_age * 55) > 0;
    final tint = blink ? const Color(0xFFFFF0D8) : color;
    final hand = from();
    final hook = _hook;

    // 1. A trajetória: o mesmo arco que a corrente vai fazer.
    final line = hook - hand;
    final length = line.length;
    if (length > 1) {
      final arc = chainThrowArc(length);
      Offset at(double t) => Offset(
            hand.x + line.x * t,
            hand.y + line.y * t - arc * math.sin(t * math.pi),
          );
      const dash = 0.035;
      const gap = 0.025;
      final march = (_age * 0.5) % (dash + gap);
      _stroke
        ..strokeWidth = 1.5 + 2.5 * k
        ..color = tint.withValues(alpha: 0.2 + 0.55 * k);
      // A linha só "chega" ao alvo ao longo da primeira metade do aviso.
      final reach = GameCurves.softOutAt((k / 0.5).clamp(0.0, 1.0));
      for (var t = march - dash; t < reach; t += dash + gap) {
        final a = math.max(0.0, t);
        final b = math.min(reach, t + dash);
        if (b > a) {
          canvas.drawLine(at(a), at(b), _stroke);
        }
      }
    }

    // 2. O engate esquentando.
    final c = hook.toOffset();
    final pulse = 0.5 + 0.5 * math.sin(_age * (8 + 24 * k));
    _glow.shader = Gradient.radial(c, 34 + 20 * k, [
      tint.withValues(alpha: (0.25 + 0.5 * k) * (0.6 + 0.4 * pulse)),
      tint.withValues(alpha: 0),
    ]);
    canvas.drawCircle(c, 34 + 20 * k, _glow);
    _glow.shader = null;
    _stroke
      ..strokeWidth = 2
      ..color = (blink ? const Color(0xFFFFF0D8) : const Color(0xFFFFB050))
          .withValues(alpha: 0.4 + 0.6 * k);
    for (final (start, points) in _cracks) {
      // Cada rachadura começa a abrir num momento e cresce até o fim.
      final grow = ((k - start) / (1 - start)).clamp(0.0, 1.0);
      if (grow <= 0) continue;
      final n = 1 + ((points.length - 1) * grow).floor();
      final path = Path()..moveTo(c.dx, c.dy);
      for (var i = 1; i <= n && i < points.length; i++) {
        path.lineTo(c.dx + points[i].dx, c.dy + points[i].dy);
      }
      canvas.drawPath(path, _stroke);
    }
  }
}

// ---------------------------------------------------------------------------
// Chain lash
// ---------------------------------------------------------------------------

/// Altura do arco do arremesso: fração da distância mão → engate, com
/// teto — um arremesso de ponta a ponta da arena não sobe até o teto.
const double chainThrowArcRatio = 0.22;
const double chainThrowArcMax = 150;

double chainThrowArc(double length) =>
    math.min(length * chainThrowArcRatio, chainThrowArcMax);

/// A física da corrente e do vagão puxado.
const double chainGravity = 1500;
const double chainDamping = 0.997;
const int chainIterations = 12;

/// Folga com que a corrente morde e quanto cada puxão encurta a corda, em
/// px. Fixos, não proporcionais: a corrente pode atravessar a arena
/// inteira, e uma folga proporcional a deixaria pendurada lava adentro.
const double chainHookSlack = 18;
const double chainYankStep = 34;

/// Rigidez da corrente esticada puxando o vagão (aceleração por px de
/// esticamento) e amortecimento do pêndulo do vagão.
const double chainPullStiffness = 14;
const double cartSwingDamping = 2.6;
const double cartSwingGravity = 1500;

/// O maior ângulo que o vagão balança enquanto ainda é chão — o collider
/// não se mexe, então a arte não pode fugir do pé do player.
const double cartSwingMaxAngle = 0.1;

/// Quanto o vagão sai voando quando o elo arrebenta: velocidade na direção
/// da mão e o pulo para cima (px/s).
const double cartSnapSpeed = 420;
const double cartSnapLift = 260;

/// The boss's chain, simulated as a rope (Verlet): it is **thrown** in an
/// arc from [from] (his hand) and pays out behind its tip, bites into the
/// wagon's roof, and the boss **reels it in** in yanks ([yankTimes]). The
/// taut chain pulls the cart, which swings on its hangers like a pendulum
/// toward him. When the wagon breaks loose the cart is flung his way
/// ([Vagao.tugVelocity]) and the chain whips back to his hand, slack.
///
/// Drawn from the same link sprites as the track's chains, alternating
/// flat and edge-on links, so the weapon is visibly the structure itself.
class ChainLash extends Component {
  ChainLash({
    required this.from,
    required this.vagao,
    this.hookHeight = 70,
    this.extendTime = 0.24,
    this.recoilTime = 0.5,
    this.maxHold = 2.4,
    this.pivotLength = 300,
    this.yankTimes = const [0.2, 0.55, 0.9],
    this.onHook,
    this.onYank,
    super.priority = fxPriorityPhaseEffects - 1,
  });

  final Vector2 from;
  final Vagao vagao;

  /// Height of the hook point above the wagon's ground point.
  final double hookHeight;
  final double extendTime;
  final double recoilTime;
  final double maxHold;

  /// Comprimento do pêndulo do vagão: do trilho de cima até o vagão.
  final double pivotLength;

  /// Segundos depois da mordida em que o boss dá cada puxão.
  final List<double> yankTimes;

  /// Called once, on the frame the chain reaches the wagon.
  final void Function(Vector2 at)? onHook;

  /// Called on each yank, at the hook point.
  final void Function(Vector2 at)? onYank;

  Sprite? _link;
  double _age = 0;
  bool _hooked = false;
  double? _recoilStart;
  int _yanks = 0;
  final Paint _paint = Paint()..filterQuality = linkedListTextureQuality;
  final Paint _heat = Paint()..blendMode = BlendMode.plus;

  final List<Vector2> _p = [];
  final List<Vector2> _prev = [];
  double _ropeLength = 0;
  double _initialDistance = 1;

  /// O pêndulo do vagão: ângulo (positivo = arte para +x) e velocidade.
  double _theta = 0;
  double _omega = 0;

  /// Esticamento atual da corrente (px além do comprimento), para o brilho.
  double _stretch = 0;

  bool get isHooked => _hooked && _recoilStart == null;
  bool get isRecoiling => _recoilStart != null;
  double get swingAngle => _theta;

  Vector2 get _to => Vector2(
        vagao.position.x + vagao.landingOffset.x,
        vagao.position.y + vagao.landingOffset.y - hookHeight,
      );

  @override
  Future<void> onLoad() async {
    final sheet = await ChainLinkSheet.load();
    _link = sheet.getSprite(
      ChainLinkKind.intact.row,
      ChainLinkKind.intact.column,
    );
    _paint.colorFilter = ambientCoolTintFilter();
    _initialDistance = math.max(1, (_to - from).length);
    final count = (_initialDistance * 1.2 / chainLinkWorldPitch)
        .ceil()
        .clamp(8, 48);
    for (var i = 0; i < count; i++) {
      _p.add(from.clone());
      _prev.add(from.clone());
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_p.isEmpty) {
      return;
    }
    _age += dt;
    final hookAge = _age - extendTime;

    if (!_hooked && _age >= extendTime) {
      _hooked = true;
      _ropeLength = (_to - from).length + chainHookSlack;
      onHook?.call(_to);
    }
    final released = vagao.isRemoved ||
        vagao.state == VagaoState.falling ||
        vagao.state == VagaoState.removed ||
        _age >= extendTime + maxHold;
    if (_hooked && released && _recoilStart == null) {
      _snap();
    }

    if (isHooked) {
      while (_yanks < yankTimes.length && hookAge >= yankTimes[_yanks]) {
        _ropeLength -= chainYankStep;
        // O tranco: um empurrão no balanço, além da tensão maior.
        _omega += _towardHandSign() * 0.9;
        _yanks++;
        onYank?.call(_to);
      }
    }

    // Passos menores deixam a corda e o pêndulo estáveis em qualquer dt.
    final steps = math.max(1, (dt / (1 / 120)).ceil());
    final h = dt / steps;
    for (var s = 0; s < steps; s++) {
      _step(h);
    }

    final start = _recoilStart;
    if (start != null &&
        (_age - start >= recoilTime || _ropeLength <= chainLinkWorldPitch)) {
      removeFromParent();
    }
  }

  double _towardHandSign() => from.x >= vagao.position.x ? 1.0 : -1.0;

  /// O elo arrebentou: o vagão sai voando com a energia do pêndulo e do
  /// puxão; a corrente perde o alvo e volta chicoteando para a mão.
  void _snap() {
    _recoilStart = _age;
    final sign = _towardHandSign();
    final swingSpeed = _omega * pivotLength;
    vagao.tugVelocity.setValues(
      sign * cartSnapSpeed + swingSpeed * math.cos(_theta),
      -cartSnapLift,
    );
    // A ponta solta dispara de volta para a mão.
    final tip = _p.last;
    final back = (from - tip)..normalize();
    _prev.last.setFrom(tip - back * (900 / 60));
  }

  void _step(double h) {
    final n = _p.length;
    final recoil = _recoilStart != null;

    // Comprimento da corda: no arremesso ela vai sendo solta atrás da
    // ponta; no recuo é recolhida depressa para a mão.
    Vector2? tipPin;
    if (!_hooked) {
      final t = GameCurves.softOutAt((_age / extendTime).clamp(0.0, 1.0));
      final line = _to - from;
      tipPin = from +
          line * t -
          Vector2(0, chainThrowArc(line.length) * math.sin(t * math.pi));
      _ropeLength = (tipPin - from).length + chainHookSlack;
    } else if (!recoil) {
      tipPin = _to;
    } else {
      _ropeLength = math.max(0, _ropeLength * math.exp(-7 * h) - 900 * h);
    }

    if (!_hooked) {
      // O arremesso é desenhado, não simulado: os elos seguem o arco até
      // a ponta, com uma onda que morre conforme a corrente estica. A
      // simulação começa da forma exata em que ela morde, parada — sem o
      // laço que a inércia dos elos arrastados fazia passar do alvo.
      _layThrow(tipPin!);
      _stepCart(h);
      return;
    }

    // Verlet.
    final g = Vector2(0, chainGravity * h * h);
    for (var i = 1; i < n; i++) {
      final v = (_p[i] - _prev[i])..scale(chainDamping);
      _prev[i].setFrom(_p[i]);
      _p[i]
        ..add(v)
        ..add(g);
    }
    _p[0].setFrom(from);
    if (tipPin != null) {
      _p[n - 1].setFrom(tipPin);
    }

    // Corrente: não estica além do comprimento de cada trecho.
    final seg = _ropeLength / (n - 1);
    for (var it = 0; it < chainIterations; it++) {
      for (var i = 0; i < n - 1; i++) {
        final a = _p[i];
        final b = _p[i + 1];
        final delta = b - a;
        final d = delta.length;
        if (d <= seg || d == 0) continue;
        final pinA = i == 0;
        final pinB = i + 1 == n - 1 && tipPin != null;
        final corr = delta * ((d - seg) / d);
        if (pinA && pinB) continue;
        if (pinA) {
          b.sub(corr);
        } else if (pinB) {
          a.add(corr);
        } else {
          a.add(corr * 0.5);
          b.sub(corr * 0.5);
        }
      }
    }

    _stepCart(h);
  }

  void _layThrow(Vector2 tip) {
    final n = _p.length;
    final line = _to - from;
    final length = line.length;
    final reach = length == 0 ? 0.0 : (tip - from).length / length;
    final dir = length == 0 ? Vector2(1, 0) : line / length;
    final normal = Vector2(-dir.y, dir.x);
    final arc = chainThrowArc(length);
    final settle = (_age / extendTime).clamp(0.0, 1.0);
    for (var i = 0; i < n; i++) {
      final u = i / (n - 1);
      final t = u * reach;
      final wave = math.sin(u * math.pi * 3 - _age * 30) *
          math.sin(u * math.pi) *
          22 *
          (1 - settle);
      final p = from +
          line * t +
          normal * wave -
          Vector2(0, arc * math.sin(t * math.pi));
      _p[i].setFrom(p);
      _prev[i].setFrom(p);
    }
  }

  /// O vagão como pêndulo pendurado no trilho, puxado pela corrente
  /// esticada na direção da mão do boss.
  void _stepCart(double h) {
    if (vagao.isRemoved || !vagao.isSolid) {
      return;
    }
    var accel = -(cartSwingGravity / pivotLength) * math.sin(_theta) -
        cartSwingDamping * _omega;
    _stretch = 0;
    if (isHooked) {
      final hook = _to;
      final toHand = from - hook;
      final distance = toHand.length;
      _stretch = math.max(0, distance - _ropeLength);
      if (_stretch > 0 && distance > 0) {
        final force = toHand * (chainPullStiffness * _stretch / distance);
        // Componente tangente ao arco do pêndulo (tangente = cosθ, -sinθ).
        final tangential =
            force.x * math.cos(_theta) - force.y * math.sin(_theta);
        accel += tangential / pivotLength;
      }
    }
    _omega += accel * h;
    _theta += _omega * h;
    if (_theta.abs() > cartSwingMaxAngle) {
      _theta = _theta.sign * cartSwingMaxAngle;
      _omega *= -0.25;
    }
    vagao.setTug(
      Vector2(
        pivotLength * math.sin(_theta),
        -pivotLength * (1 - math.cos(_theta)),
      ),
      angle: _theta * 0.55,
    );
  }

  @override
  void onRemove() {
    // Se a corrente sumir com o vagão ainda inteiro (luta reiniciada), a
    // arte volta para o lugar.
    if (!vagao.isRemoved && vagao.isSolid) {
      vagao.setTug(Vector2.zero());
    }
    super.onRemove();
  }

  @override
  void render(Canvas canvas) {
    final link = _link;
    if (link == null || _p.length < 2) {
      return;
    }
    final size = link.srcSize * chainLinkRenderScale;
    final pitch = chainLinkWorldPitch;

    // A corrente da caldeira: um fio de brasa por baixo dos elos, para ela
    // ler contra a caverna escura. Esquenta com a tensão.
    final hot = isHooked ? (0.25 + 0.5 * (_stretch / 60).clamp(0.0, 1.0)) : 0.25;
    final path = Path()..moveTo(_p.first.x, _p.first.y);
    for (final p in _p.skip(1)) {
      path.lineTo(p.x, p.y);
    }
    canvas.drawPath(
      path,
      _heat
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFFF6A28).withValues(alpha: hot * 0.6),
    );
    _heat.style = PaintingStyle.fill;

    // Um elo a cada `pitch` ao longo da corda: recolhida, os elos não se
    // amontoam — somem para dentro da mão.
    var carry = pitch * 0.5;
    var index = 0;
    for (var i = 0; i < _p.length - 1; i++) {
      final a = _p[i];
      final b = _p[i + 1];
      final d = (b - a).length;
      if (d < 1e-3) continue;
      final angle = math.atan2(b.y - a.y, b.x - a.x);
      var along = carry;
      while (along <= d) {
        final p = a + (b - a) * (along / d);
        // Elos alternados: um deitado, o seguinte de lado.
        final edge = index.isOdd;
        canvas
          ..save()
          ..translate(p.x, p.y)
          ..rotate(angle)
          ..scale(1, edge ? 0.45 : 1);
        link.render(
          canvas,
          position: -size / 2,
          size: size,
          overridePaint: _paint,
        );
        canvas.restore();
        index++;
        along += pitch;
      }
      carry = along - d;
    }

    // Esticada, a corrente brilha de tensão no engate.
    if (isHooked && _stretch > 0) {
      final c = _p.last.toOffset();
      final k = (_stretch / 60).clamp(0.0, 1.0);
      _heat.shader = Gradient.radial(c, 30, [
        const Color(0xFFFF7A2E).withValues(alpha: 0.55 * k),
        const Color(0x00FF7A2E),
      ]);
      canvas.drawCircle(c, 30, _heat);
      _heat.shader = null;
    }
  }
}

// ---------------------------------------------------------------------------
// Wagon plunge
// ---------------------------------------------------------------------------

/// Drops a falling wagon's art into the lava: from the moment its link
/// lets go it flies off with the speed the chain left it
/// ([Vagao.tugVelocity] — flung towards the boss after a RemoverNo, still
/// for a cart that just drops off the end), arcs under gravity tipping over
/// the way it was thrown, sinks below [surfaceY] fading out, and calls
/// [onSplash] once as it touches the surface.
///
/// The wagon's own falling frames keep playing on top of the motion; only
/// the drawn sprite moves (see [Vagao.setPlunge]).
class WagonPlunge extends Component {
  WagonPlunge({
    required this.vagao,
    required this.surfaceY,
    this.delay = 0.3,
    this.initialSpeed = 150,
    this.gravity = 2800,
    this.spin = 1.4,
    this.onSplash,
  });

  final Vagao vagao;
  final double surfaceY;

  /// Seconds before the drop starts (the "link letting go" frames). A cart
  /// flung by the chain does not wait: it is already moving.
  final double delay;
  final double initialSpeed;
  final double gravity;

  /// Radians per second the cart tips over while falling; the sign follows
  /// the way it was thrown.
  final double spin;
  final void Function(Vector2 at)? onSplash;

  double _age = 0;
  bool _splashed = false;
  final Vector2 _launch = Vector2.zero();
  double? _launchedAt;

  @override
  void update(double dt) {
    super.update(dt);
    if (vagao.isRemoved) {
      removeFromParent();
      return;
    }
    _age += dt;
    // A corrente pode registrar o arremesso um frame depois de a queda
    // começar (ordem de update): até a hora de cair, fica de olho nela.
    if (_launchedAt == null && vagao.tugVelocity.length2 > 0) {
      _launch.setFrom(vagao.tugVelocity);
      _launchedAt = _age;
    }
    final flung = _launchedAt != null;
    final launch = _launch;
    final t = _age - (_launchedAt ?? delay);
    if (t <= 0) {
      return;
    }
    final vy0 = flung ? launch.y : initialSpeed;
    final drop = vy0 * t + 0.5 * gravity * t * t;
    // Sideways speed bleeds off a little, like a heavy cart through smoke.
    final dx = launch.x * (1 - math.exp(-2.2 * t)) / 2.2;
    // The art's visual bottom is the wagon's ground point plus the drop.
    final bottom = vagao.position.y + drop;
    final sunk = bottom - surfaceY;
    final opacity = sunk <= 0 ? 1.0 : (1 - sunk / 70).clamp(0.0, 1.0);
    final turn = flung ? launch.x.sign * 1.6 : 1.0;
    vagao.setPlunge(drop, dx: dx, angle: spin * turn * t, opacity: opacity);
    if (!_splashed && sunk >= 0) {
      _splashed = true;
      onSplash?.call(Vector2(vagao.position.x + dx, surfaceY));
    }
  }
}

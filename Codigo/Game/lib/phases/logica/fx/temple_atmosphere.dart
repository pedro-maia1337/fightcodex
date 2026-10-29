// Atmosfera do templo: feixes de luz, lanternas acesas, partículas de código
// flutuando e a gradação de cor da tela.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../../shared/fx/scene_parallax_layer.dart';
import '../logica_fx_config.dart';

/// Feixes de luz diagonais que descem do alto do templo. Ficam entre a
/// cidade e os arcos e andam com um parallax próprio.
class LightShafts extends Component {
  LightShafts({
    required this.camera,
    required this.arenaWidth,
    required this.floorTop,
    this.parallax = 0.3,
  }) : super(priority: logicPriorityShafts);

  final CameraComponent camera;
  final double arenaWidth;
  final double floorTop;
  final double parallax;

  static const _shafts = <(double x, double width, double phase)>[
    (0.10, 120, 0.0),
    (0.27, 70, 1.7),
    (0.46, 150, 3.1),
    (0.63, 90, 4.4),
    (0.82, 130, 2.3),
  ];

  final Paint _paint = Paint()..blendMode = BlendMode.plus;
  double _time = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    final view = camera.visibleWorldRect;
    final center = camera.viewfinder.position.x;
    final top = view.top - 40;
    final bottom = floorTop + 40;
    for (final (fx, width, phase) in _shafts) {
      final anchor = fx * arenaWidth;
      final x = anchor + (center - arenaWidth / 2) * (1 - parallax);
      final alpha = 0.075 + 0.04 * math.sin(_time * 0.7 + phase);
      final slant = 160.0;
      final path = Path()
        ..moveTo(x - width / 2, top)
        ..lineTo(x + width / 2, top)
        ..lineTo(x + width / 2 + slant + width * 0.6, bottom)
        ..lineTo(x - width / 2 + slant - width * 0.6, bottom)
        ..close();
      _paint.shader = Gradient.linear(
        Offset(x, top),
        Offset(x + slant, bottom),
        [
          logicAmberHot.withValues(alpha: alpha),
          logicAmber.withValues(alpha: alpha * 0.45),
          logicAmber.withValues(alpha: 0),
        ],
        const [0, 0.55, 1],
      );
      canvas.drawPath(path, _paint);
    }
  }
}

/// Halo aditivo nas lanternas pintadas na camada dos arcos. Segue o mesmo
/// deslocamento de parallax da camada, então a luz fica colada na arte.
class LanternGlows extends Component {
  LanternGlows({required this.layer, required this.camera})
    : super(priority: logicPriorityLanterns);

  final SceneParallaxLayer layer;
  final CameraComponent camera;

  /// Lanternas em `temple-arches.png` (1672x941), em pixels da imagem.
  static const _lanterns = <(double, double)>[
    (40, 318),
    (142, 352),
    (1530, 388),
    (1630, 318),
  ];

  /// Os cristais ciano no topo dos pilares.
  static const _crystals = <(double, double)>[(571, 30), (1100, 30)];

  final Paint _paint = Paint()..blendMode = BlendMode.plus;
  double _time = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    final shift =
        (camera.viewfinder.position - layer.referencePosition) *
        (1 - layer.parallaxFactor);
    final origin = layer.position + shift;
    final sx = layer.size.x / 1672;
    final sy = layer.size.y / 941;
    var i = 0;
    for (final (x, y) in _lanterns) {
      final flicker =
          0.55 +
          0.12 * math.sin(_time * 7.3 + i * 1.9) +
          0.06 * math.sin(_time * 17.1 + i);
      _glow(
        canvas,
        Offset(origin.x + x * sx, origin.y + y * sy),
        70,
        logicAmber,
        flicker,
      );
      i++;
    }
    for (final (x, y) in _crystals) {
      final pulse = 0.45 + 0.2 * math.sin(_time * 2.1 + x);
      _glow(
        canvas,
        Offset(origin.x + x * sx, origin.y + y * sy),
        46,
        logicCyan,
        pulse,
      );
    }
  }

  void _glow(Canvas canvas, Offset at, double r, Color color, double a) {
    _paint.shader = Gradient.radial(at, r, [
      color.withValues(alpha: a),
      color.withValues(alpha: a * 0.3),
      color.withValues(alpha: 0),
    ], const [0, 0.35, 1]);
    canvas.drawCircle(at, r, _paint);
  }
}

class _Mote {
  _Mote(this.x, this.y, this.speed, this.size, this.phase, this.glyph);

  double x;
  double y;
  final double speed;
  final double size;
  final double phase;
  final int glyph;
}

/// Partículas de "código" subindo devagar: quadradinhos ciano e brasas
/// âmbar. Uma instância atrás do cenário e outra na frente do jogador.
class CodeMotes extends Component {
  CodeMotes({
    required this.camera,
    required this.floorTop,
    this.count = 34,
    this.front = false,
  }) : super(priority: front ? logicPriorityMotesFront : logicPriorityMotesBack);

  final CameraComponent camera;
  final double floorTop;
  final int count;
  final bool front;

  final math.Random _random = math.Random();
  final List<_Mote> _motes = [];
  final Paint _paint = Paint()
    ..blendMode = BlendMode.plus
    ..isAntiAlias = false;
  double _time = 0;

  _Mote _spawn(Rect view, {bool anywhere = false}) => _Mote(
    view.left + _random.nextDouble() * view.width,
    anywhere
        ? view.top + _random.nextDouble() * view.height
        : view.bottom + _random.nextDouble() * 40,
    (front ? 28 : 14) + _random.nextDouble() * 22,
    (front ? 2.5 : 1.5) + _random.nextDouble() * (front ? 2.5 : 1.5),
    _random.nextDouble() * math.pi * 2,
    _random.nextInt(4),
  );

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    final view = camera.visibleWorldRect;
    if (_motes.isEmpty) {
      for (var i = 0; i < count; i++) {
        _motes.add(_spawn(view, anywhere: true));
      }
    }
    for (var i = 0; i < _motes.length; i++) {
      final m = _motes[i];
      m.y -= m.speed * dt;
      m.x += math.sin(_time * 0.9 + m.phase) * 9 * dt;
      final outside =
          m.y < view.top - 20 ||
          m.x < view.left - 60 ||
          m.x > view.right + 60;
      if (outside) {
        _motes[i] = _spawn(view);
      }
    }
  }

  @override
  void render(Canvas canvas) {
    for (final m in _motes) {
      final twinkle = 0.5 + 0.5 * math.sin(_time * 3 + m.phase * 3);
      final alpha = (front ? 0.55 : 0.35) * (0.4 + 0.6 * twinkle);
      final color = m.glyph == 0 ? logicAmber : logicCyan;
      _paint.color = color.withValues(alpha: alpha);
      final s = m.size;
      switch (m.glyph) {
        case 1:
          // Um "bit": quadrado vazado.
          _paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1;
          canvas.drawRect(Rect.fromCenter(center: Offset(m.x, m.y), width: s * 2, height: s * 2), _paint);
          _paint.style = PaintingStyle.fill;
        case 2:
          // Um traço de cursor piscando.
          canvas.drawRect(Rect.fromLTWH(m.x, m.y, s * 0.6, s * 2.4), _paint);
        default:
          canvas.drawRect(Rect.fromCenter(center: Offset(m.x, m.y), width: s, height: s), _paint);
      }
      _paint.color = color.withValues(alpha: alpha * 0.25);
      canvas.drawCircle(Offset(m.x, m.y), s * 3, _paint);
    }
  }
}

/// Runas ciano incrustadas na borda do piso que respiram devagar e
/// acendem forte quando uma onda do while passa por cima.
class FloorRunes extends Component {
  FloorRunes({required this.arenaWidth, required this.floorTop})
    : super(priority: logicPriorityGroundFx);

  final double arenaWidth;
  final double floorTop;

  static const double spacing = 150;

  final Paint _paint = Paint()..blendMode = BlendMode.plus;
  final List<double> _heat = [];
  double _time = 0;

  /// Acende as runas perto de [x].
  void energize(double x, {double strength = 1}) {
    final i = (x / spacing).round();
    for (var d = -1; d <= 1; d++) {
      final j = i + d;
      if (j >= 0 && j < _heat.length) {
        _heat[j] = math.max(_heat[j], strength * (d == 0 ? 1 : 0.5));
      }
    }
  }

  @override
  Future<void> onLoad() async {
    _heat.addAll(List.filled((arenaWidth / spacing).ceil() + 1, 0));
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    for (var i = 0; i < _heat.length; i++) {
      _heat[i] = math.max(0, _heat[i] - dt * 1.8);
    }
  }

  @override
  void render(Canvas canvas) {
    for (var i = 0; i < _heat.length; i++) {
      final x = i * spacing + spacing / 2;
      final idle = 0.16 + 0.1 * math.sin(_time * 1.6 + i * 0.8);
      final a = (idle + _heat[i] * 0.8).clamp(0.0, 1.0);
      final at = Offset(x, floorTop + 9);
      _paint
        ..shader = null
        ..color = logicCyan.withValues(alpha: a);
      canvas.drawRect(Rect.fromCenter(center: at, width: 14, height: 3), _paint);
      canvas.drawRect(Rect.fromCenter(center: at, width: 3, height: 7), _paint);
      _paint.shader = Gradient.radial(at, 34 + 30 * _heat[i], [
        logicCyan.withValues(alpha: a * 0.45),
        logicCyan.withValues(alpha: 0),
      ]);
      canvas.drawOval(
        Rect.fromCenter(center: at, width: 70 + 60 * _heat[i], height: 22),
        _paint,
      );
    }
  }
}

/// Gradação de cor na tela: vinheta violeta, sombra no topo, um calor
/// âmbar subindo do chão e o pulso vermelho de pouca vida.
class ScreenGrade extends Component {
  ScreenGrade({required this.camera, required this.lowHealth})
    : super(priority: logicPriorityVignette);

  final CameraComponent camera;
  final bool Function() lowHealth;

  final Paint _paint = Paint();
  double _time = 0;
  double _danger = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    final target = lowHealth() ? 1.0 : 0.0;
    _danger += (target - _danger) * (1 - math.exp(-4 * dt));
  }

  @override
  void render(Canvas canvas) {
    final size = camera.viewport.size;
    if (size.x <= 0 || size.y <= 0) return;
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    final center = Offset(size.x / 2, size.y * 0.55);
    final radius = size.length * 0.62;

    _paint.shader = Gradient.linear(Offset.zero, Offset(0, size.y), [
      logicShadeTint.withValues(alpha: 0.38),
      logicShadeTint.withValues(alpha: 0),
      logicAmber.withValues(alpha: 0),
      logicAmber.withValues(alpha: 0.06),
    ], const [0, 0.3, 0.75, 1]);
    canvas.drawRect(rect, _paint);

    _paint.shader = Gradient.radial(center, radius, [
      const Color(0x00000000),
      const Color(0x00000000),
      logicShadeTint.withValues(alpha: 0.55),
    ], const [0, 0.55, 1]);
    canvas.drawRect(rect, _paint);

    if (_danger > 0.01) {
      final pulse = 0.55 + 0.45 * math.sin(_time * 5);
      _paint.shader = Gradient.radial(center, radius, [
        const Color(0x00000000),
        const Color(0x00000000),
        logicDanger.withValues(alpha: 0.35 * _danger * pulse),
      ], const [0, 0.62, 1]);
      canvas.drawRect(rect, _paint);
    }
    _paint.shader = null;
  }
}

/// A moldura de pilares em primeiro plano, presa à tela. Ela escorrega um
/// pouco no sentido contrário ao da câmera, então lê como a camada mais
/// próxima sem nunca sair do enquadramento.
class ForegroundFrame extends Component {
  ForegroundFrame({
    required this.camera,
    required this.sprite,
    required this.reference,
    this.sway = 0.05,
    this.overscan = 1.08,
  }) : super(priority: logicPriorityForegroundFrame);

  final CameraComponent camera;
  final Sprite sprite;
  final Vector2 reference;
  final double sway;
  final double overscan;

  final Paint _paint = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;

  @override
  void render(Canvas canvas) {
    final screen = camera.viewport.size;
    if (screen.x <= 0 || screen.y <= 0) return;
    final size = screen * overscan;
    final slack = (size - screen) / 2;
    final delta = (camera.viewfinder.position - reference) * sway;
    final offset = Vector2(
      (-slack.x - delta.x).clamp(-slack.x * 2, 0),
      (-slack.y - delta.y).clamp(-slack.y * 2, 0),
    );
    sprite.render(canvas, position: offset, size: size, overridePaint: _paint);
  }
}

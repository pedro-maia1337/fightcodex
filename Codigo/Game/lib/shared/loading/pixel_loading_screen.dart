// Tela de carregamento em pixel art: céu estrelado e uma lista encadeada como barra de progresso.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/cache.dart';
import 'package:flutter/material.dart';

import '../settings/game_settings.dart';

class LoadingClock extends ChangeNotifier {
  double time = 0;
  double progress = 0;
  bool walking = false;

  void tick(double time, double progress, {required bool walking}) {
    this.time = time;
    this.progress = progress;
    this.walking = walking;
    notifyListeners();
  }
}

abstract final class _C {
  static const text = Color(0xFFE6EEF8);
  static const accent = Color(0xFF35E0F0);
  static const muted = Color(0xFF7F95BA);
  static const shadow = Color(0xFF071321);
  static const nodeEmpty = Color(0xFF0F3067);
  static const nodeEdge = Color(0xFF2754A0);
  static const nodeFill = Color(0xFF1B6C93);
  static const nodeLit = Color(0xFF9CF6FF);
  static const star = Color(0xFFE6EEF8);
  static const starDim = Color(0xFF2754A0);
}

const List<String> kLoadingTips = [
  'Numa lista encadeada, cada nó guarda um valor e aponta para o próximo.',
  'Numa árvore binária de busca, o menor vai para a esquerda e o maior para a direita.',
  'Uma tabela hash usa uma função para descobrir onde guardar cada chave.',
  'O último nó de uma lista encadeada aponta para NULL.',
  'Esc abre as configurações durante o jogo.',
  'Encoste em um NPC no hub para conversar com ele.',
  'As teclas de movimento, dash e ataque podem ser trocadas nas configurações.',
];

const List<String> kMobileLoadingTips = [
  'Numa lista encadeada, cada nó guarda um valor e aponta para o próximo.',
  'Numa árvore binária de busca, o menor vai para a esquerda e o maior para a direita.',
  'Uma tabela hash usa uma função para descobrir onde guardar cada chave.',
  'O último nó de uma lista encadeada aponta para NULL.',
  'Toque na engrenagem no canto superior para abrir as configurações.',
  'Aproxime-se de um NPC no hub e toque para conversar com ele.',
  'Você pode abrir a mochila durante as lutas para usar poções e equipar espadas.',
  'Nos bosses: use o botão PULAR (2 toques para pulo duplo) e deslize o dedo para o lado para dar dash.',
];

const List<List<int>> _kDigits = [
  [7, 5, 5, 5, 7],
  [2, 6, 2, 2, 7],
  [7, 1, 7, 4, 7],
  [7, 1, 7, 1, 7],
  [5, 5, 7, 1, 1],
  [7, 4, 7, 1, 7],
  [7, 4, 7, 5, 7],
  [7, 1, 1, 2, 2],
  [7, 5, 7, 5, 7],
  [7, 5, 7, 1, 7],
];

void _glyph(Path path, int digit, double x, double y, double u) {
  final rows = _kDigits[digit];
  for (var r = 0; r < 5; r++) {
    for (var c = 0; c < 3; c++) {
      if (rows[r] & (4 >> c) != 0) path.addRect(Rect.fromLTWH((x + c) * u, (y + r) * u, u, u));
    }
  }
}

class PixelLoadingScreen extends StatefulWidget {
  const PixelLoadingScreen({super.key, required this.label, required this.clock});

  final String label;
  final LoadingClock clock;

  @override
  State<PixelLoadingScreen> createState() => _PixelLoadingScreenState();
}

class _PixelLoadingScreenState extends State<PixelLoadingScreen> {
  static final Images _images = Images(prefix: 'assets/hub/assetsPuc/player/walk/');

  ui.Image? _walk;
  late int _tip = math.Random().nextInt(kLoadingTips.length);
  Timer? _tipTimer;

  @override
  void initState() {
    super.initState();
    _images.load('right.png').then((img) {
      if (mounted) setState(() => _walk = img);
    });
    _tipTimer = Timer.periodic(const Duration(milliseconds: 4200), (_) {
      setState(() => _tip = (_tip + 1) % kLoadingTips.length);
    });
  }

  @override
  void dispose() {
    _tipTimer?.cancel();
    super.dispose();
  }

  TextStyle _style(double size, Color color, double u) => TextStyle(
        fontFamily: 'PressStart2P',
        fontSize: size,
        height: 1.5,
        color: color,
        decoration: TextDecoration.none,
        shadows: [Shadow(color: _C.shadow, offset: Offset(u / 2, u * 0.75))],
      );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final u = math.max(2.0, math.min(h / 190, w / 190).floorToDouble());
        final tipSize = math.max(9.0, 3 * u);
        final clock = widget.clock;
        return ColoredBox(
          color: const Color(0xFF03060E),
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(child: CustomPaint(painter: _SkyPainter(u))),
              CustomPaint(painter: _AmbientPainter(u, clock)),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.95,
                    colors: [Color(0x00000000), Color(0x00000000), Color(0x99000000)],
                    stops: [0, 0.6, 1],
                  ),
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListenableBuilder(
                      listenable: clock,
                      builder: (context, _) {
                        final dots = (clock.time * 2.5).floor() % 4;
                        final style = _style(8 * u, _C.text, u);
                        return Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: 'CARREGANDO', style: style),
                              TextSpan(text: '.' * dots, style: style),
                              TextSpan(
                                text: '.' * (3 - dots),
                                style: style.copyWith(color: Colors.transparent, shadows: const []),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    SizedBox(height: 3 * u),
                    Text('> ${widget.label.toUpperCase()}', style: _style(4 * u, _C.accent, u)),
                    SizedBox(height: 8 * u),
                    CustomPaint(
                      size: Size(_TrackPainter.widthUnits * u, _TrackPainter.heightUnits * u),
                      painter: _TrackPainter(u, clock, walk: _walk),
                    ),
                    SizedBox(height: 5 * u),
                    ListenableBuilder(
                      listenable: clock,
                      builder: (context, _) => Text(
                        '${(clock.progress * 100).floor().clamp(0, 100)}%',
                        style: _style(5 * u, _C.text, u),
                      ),
                    ),
                    SizedBox(height: 7 * u),
                    SizedBox(
                      width: math.min(w * 0.86, 210 * u),
                      height: tipSize * 1.8 * 2 + u,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 450),
                        child: Text(
                          (GameSettings.instance.touchControlsVisible ? kMobileLoadingTips : kLoadingTips)[_tip],
                          key: ValueKey(_tip),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: _style(tipSize, _C.muted, u).copyWith(height: 1.8),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _ScanlinePainter(u)))),
            ],
          ),
        );
      },
    );
  }
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.u);

  final double u;

  static const List<Color> _bands = [
    Color(0xFF03060E),
    Color(0xFF050B18),
    Color(0xFF071326),
    Color(0xFF0A1C36),
    Color(0xFF0D2647),
    Color(0xFF113159),
  ];

  Rect _px(num x, num y, [num w = 1, num h = 1]) => Rect.fromLTWH(x * u, y * u, w * u, h * u);

  @override
  void paint(Canvas canvas, Size size) {
    final cols = (size.width / u).ceil();
    final rows = (size.height / u).ceil();
    final bandH = (rows / _bands.length).ceil();

    for (var i = 0; i < _bands.length; i++) {
      canvas.drawRect(_px(0, i * bandH, cols, bandH), Paint()..color = _bands[i]);
    }
    for (var i = 1; i < _bands.length; i++) {
      final b = i * bandH;
      final dither = Path();
      for (var c = 0; c < cols; c++) {
        if ((c + b) % 2 == 0) dither.addRect(_px(c, b - 1));
        if (c % 4 == ((b ~/ 2) % 2) * 2) dither.addRect(_px(c, b - 2));
      }
      canvas.drawPath(dither, Paint()..color = _bands[i]);
    }

    _moon(canvas, (cols * 0.8).floor(), (rows * 0.17).floor());
  }

  void _moon(Canvas canvas, int cx, int cy) {
    const r = 9;
    final light = Path();
    final shade = Path();
    final crater = Path();
    for (var dy = -r; dy <= r; dy++) {
      for (var dx = -r; dx <= r; dx++) {
        if (dx * dx + dy * dy > r * r) continue;
        final shadow = (dx - 4) * (dx - 4) + (dy + 3) * (dy + 3) > (r + 1) * (r + 1);
        (shadow ? shade : light).addRect(_px(cx + dx, cy + dy));
      }
    }
    for (final (x, y, s) in const [(-3, -2, 2), (2, 3, 3), (-4, 4, 1), (3, -5, 1)]) {
      crater.addRect(_px(cx + x, cy + y, s, s));
    }
    canvas.drawCircle(Offset(cx * u, cy * u), (r + 6) * u, Paint()..color = const Color(0x1435E0F0));
    canvas.drawPath(light, Paint()..color = const Color(0xFFD9E8F5));
    canvas.drawPath(shade, Paint()..color = const Color(0xFF8FA9C9));
    canvas.drawPath(crater, Paint()..color = const Color(0xFFA9C0DA));
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.u != u;
}

class _Star {
  const _Star(this.x, this.y, this.phase, this.speed, {required this.big});

  final double x;
  final double y;
  final double phase;
  final double speed;
  final bool big;
}

class _Bit {
  const _Bit(this.x, this.offset, this.speed, this.seed);

  final double x;
  final double offset;
  final double speed;
  final int seed;
}

class _AmbientPainter extends CustomPainter {
  _AmbientPainter(this.u, this.clock) : super(repaint: clock);

  final double u;
  final LoadingClock clock;

  static final List<_Star> _stars = () {
    final rng = math.Random(7);
    return [
      for (var i = 0; i < 120; i++)
        _Star(rng.nextDouble(), rng.nextDouble(), rng.nextDouble() * math.pi * 2, 0.8 + rng.nextDouble() * 2.2,
            big: i % 11 == 0),
    ];
  }();

  static final List<_Bit> _bits = () {
    final rng = math.Random(11);
    return [
      for (var i = 0; i < 22; i++) _Bit(rng.nextDouble(), rng.nextDouble(), 3 + rng.nextDouble() * 5, rng.nextInt(1000)),
    ];
  }();

  Rect _px(num x, num y, [num w = 1, num h = 1]) => Rect.fromLTWH(x * u, y * u, w * u, h * u);

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.time;
    final cols = (size.width / u).ceil();
    final rows = (size.height / u).ceil();

    final bits = Path();
    final span = rows + 10.0;
    for (final b in _bits) {
      final y = (b.offset * span - t * b.speed) % span - 5;
      final digit = ((t * 0.6).floor() + b.seed) % 2;
      _glyph(bits, digit, (b.x * cols).floorToDouble(), y.floorToDouble(), u);
    }
    canvas.drawPath(bits, Paint()..color = const Color(0x332754A0));

    for (final s in _stars) {
      final x = (s.x * cols).floor();
      final y = (s.y * rows).floor();
      final b = 0.5 + 0.5 * math.sin(t * s.speed + s.phase);
      final color = Color.lerp(_C.starDim, _C.star, b)!;
      final paint = Paint()..color = color;
      canvas.drawRect(_px(x, y), paint);
      if (s.big && b > 0.75) {
        final arm = Paint()..color = color.withValues(alpha: (b - 0.75) * 4 * 0.8);
        canvas.drawRect(_px(x - 1, y), arm);
        canvas.drawRect(_px(x + 1, y), arm);
        canvas.drawRect(_px(x, y - 1), arm);
        canvas.drawRect(_px(x, y + 1), arm);
      }
    }
  }

  @override
  bool shouldRepaint(_AmbientPainter old) => old.u != u || old.clock != clock;
}

class _TrackPainter extends CustomPainter {
  _TrackPainter(this.u, this.clock, {required this.walk}) : super(repaint: clock);

  final double u;
  final LoadingClock clock;
  final ui.Image? walk;

  static const int nodes = 7;
  static const int nodeW = 16;
  static const int nodeH = 10;
  static const int link = 6;
  static const int playerH = 30;
  static const List<int> values = [3, 7, 1, 9, 4, 8, 2];
  static const double widthUnits = nodes * (nodeW + link) + 6.0;
  static const double heightUnits = playerH + nodeH + 3.0;

  static const double _frameSize = 92;
  static const int _frames = 8;
  static const double _stepTime = 0.09;
  static const Rect _crop = Rect.fromLTWH(14, 12, 60, 66);

  Rect _px(num x, num y, [num w = 1, num h = 1]) => Rect.fromLTWH(x * u, y * u, w * u, h * u);

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.time;
    final p = clock.progress.clamp(0.0, 1.0);
    const top = playerH + 1;
    final pulse = 0.5 + 0.5 * math.sin(t * 6);

    canvas.drawRect(_px(0, top + nodeH + 1, widthUnits, 1), Paint()..color = const Color(0x552754A0));

    for (var i = 0; i < nodes; i++) {
      final x = i * (nodeW + link);
      final f = (p * nodes - i).clamp(0.0, 1.0);
      final full = f >= 1;
      final active = f > 0 && !full;
      final edge = full ? _C.accent : (active ? Color.lerp(_C.nodeEdge, _C.accent, pulse)! : _C.nodeEdge);

      canvas.drawRect(_px(x, top, nodeW, nodeH), Paint()..color = edge);
      canvas.drawRect(_px(x + 1, top + 1, nodeW - 2, nodeH - 2), Paint()..color = _C.nodeEmpty);
      final fillW = (9 * f).floor();
      if (fillW > 0) canvas.drawRect(_px(x + 1, top + 1, fillW, nodeH - 2), Paint()..color = _C.nodeFill);
      canvas.drawRect(_px(x + 10, top + 1, 1, nodeH - 2), Paint()..color = edge);

      final digit = Path();
      _glyph(digit, values[i], x + 4.0, top + 2.0, u);
      canvas.drawPath(digit, Paint()..color = full ? _C.nodeLit : _C.nodeEdge);

      canvas.drawRect(_px(x + 12, top + 4, 2, 2), Paint()..color = full ? _C.accent : _C.nodeEdge);

      final arrow = Paint()..color = full ? _C.accent : _C.nodeEdge;
      final ax = x + nodeW;
      canvas.drawRect(_px(ax, top + 4, link - 2, 2), arrow);
      canvas.drawRect(_px(ax + link - 2, top + 3, 1, 4), arrow);
      canvas.drawRect(_px(ax + link - 1, top + 4, 1, 2), arrow);
    }

    final nullX = nodes * (nodeW + link);
    final ground = Paint()..color = p >= 1 ? _C.accent : _C.nodeEdge;
    canvas.drawRect(_px(nullX, top + 1, 1, 8), ground);
    canvas.drawRect(_px(nullX + 2, top + 2, 1, 6), ground);
    canvas.drawRect(_px(nullX + 4, top + 3, 1, 4), ground);

    _player(canvas, p, top.toDouble());
  }

  void _player(Canvas canvas, double p, double feetY) {
    final image = walk;
    if (image == null) return;
    final walking = clock.walking && p < 1;
    final frame = walking ? (clock.time / _stepTime).floor() % _frames : 0;
    final scale = playerH * u / _crop.height;
    final w = _crop.width * scale;
    final h = _crop.height * scale;
    const start = nodeW / 2;
    const end = (nodes - 1) * (nodeW + link) + nodeW / 2;
    final cx = (start + (end - start) * p) * u;
    canvas.drawImageRect(
      image,
      _crop.shift(Offset(frame * _frameSize, 0)),
      Rect.fromLTWH(cx - w / 2, feetY * u - h, w, h),
      Paint()..filterQuality = FilterQuality.none,
    );
  }

  @override
  bool shouldRepaint(_TrackPainter old) => old.u != u || old.walk != walk || old.clock != clock;
}

class _ScanlinePainter extends CustomPainter {
  _ScanlinePainter(this.u);

  final double u;

  @override
  void paint(Canvas canvas, Size size) {
    final lines = Path();
    final thickness = math.max(1.0, u / 3);
    for (var y = 0.0; y < size.height; y += u * 2) {
      lines.addRect(Rect.fromLTWH(0, y, size.width, thickness));
    }
    canvas.drawPath(lines, Paint()..color = const Color(0x12000000));
  }

  @override
  bool shouldRepaint(_ScanlinePainter old) => old.u != u;
}

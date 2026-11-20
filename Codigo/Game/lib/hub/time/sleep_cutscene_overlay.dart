// Cutscene de anoitecer/dormir às 18:00: escurece a tela, anima a lua com Zzz
// e avança o campus para as 07:00 do próximo dia letivo.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../hub_game.dart';

class SleepCutsceneOverlay extends StatefulWidget {
  const SleepCutsceneOverlay({super.key, required this.game});

  final HubGame game;

  @override
  State<SleepCutsceneOverlay> createState() => _SleepCutsceneOverlayState();
}

class _SleepCutsceneOverlayState extends State<SleepCutsceneOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4400),
  );

  bool _advanced = false;
  String? _nextDay;

  @override
  void initState() {
    super.initState();
    widget.game.sleeping.addListener(_onSleepChanged);
    _controller.addListener(_onTick);
    _controller.addStatusListener(_onStatus);
    _onSleepChanged();
  }

  @override
  void dispose() {
    widget.game.sleeping.removeListener(_onSleepChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onSleepChanged() {
    final nextDay = widget.game.sleeping.value;
    if (nextDay == null) return;
    _nextDay = nextDay;
    _advanced = false;
    _controller.forward(from: 0);
  }

  void _onTick() {
    // No meio da tela totalmente escura, avança o relógio para 07:00 e reseta os NPCs.
    if (!_advanced && _controller.value >= 0.56) {
      _advanced = true;
      widget.game.onSleepMidpoint();
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      widget.game.finishSleepCutscene();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: widget.game.sleeping,
      builder: (context, nextDay, _) {
        if (nextDay == null) return const SizedBox.shrink();
        return AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value;
            // 0.00..0.22: escurece até preto total
            // 0.22..0.78: noite/dormindo + aviso do novo dia
            // 0.78..1.00: clareia revelando a manhã das 07:00
            final bgAlpha = t < 0.22
                ? Curves.easeIn.transform(t / 0.22)
                : t > 0.78
                    ? 1.0 - Curves.easeOut.transform((t - 0.78) / 0.22)
                    : 1.0;

            final nightPhase = t >= 0.18 && t < 0.56;
            final morningPhase = t >= 0.56 && t <= 0.84;
            final textAlpha = nightPhase
                ? ((t - 0.18) / 0.12).clamp(0.0, 1.0) * (t > 0.48 ? ((0.56 - t) / 0.08).clamp(0.0, 1.0) : 1.0)
                : morningPhase
                    ? ((t - 0.56) / 0.1).clamp(0.0, 1.0) * (t > 0.76 ? ((0.84 - t) / 0.08).clamp(0.0, 1.0) : 1.0)
                    : 0.0;

            final size = MediaQuery.sizeOf(context);
            final s = math.min(size.width / 1280, size.height / 720).clamp(0.65, 1.2);

            return AbsorbPointer(
              child: ColoredBox(
                color: const Color(0xFF040814).withValues(alpha: bgAlpha.clamp(0.0, 1.0)),
                child: Center(
                  child: Opacity(
                    opacity: textAlpha.clamp(0.0, 1.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CustomPaint(
                          size: Size.square(64 * s),
                          painter: _SleepIconPainter(morning: morningPhase, phase: t * 8),
                        ),
                        SizedBox(height: 24 * s),
                        if (nightPhase) ...[
                          Text(
                            'ANOITECEU NO CAMPUS',
                            textAlign: TextAlign.center,
                            style: pixelText(20 * s, SettingsColors.text, height: 1.4),
                          ),
                          SizedBox(height: 12 * s),
                          Text(
                            'O CAMPUS FECHOU ÀS 18:00 • DESCANSANDO...',
                            textAlign: TextAlign.center,
                            style: pixelText(11 * s, SettingsColors.muted, height: 1.5),
                          ),
                          SizedBox(height: 16 * s),
                          Text(
                            _zzzText(t),
                            style: pixelText(16 * s, SettingsColors.accent),
                          ),
                        ] else if (morningPhase) ...[
                          Text(
                            'UM NOVO DIA COMEÇA',
                            textAlign: TextAlign.center,
                            style: pixelText(20 * s, SettingsColors.accent, height: 1.4),
                          ),
                          SizedBox(height: 12 * s),
                          Text(
                            '${_nextDay ?? nextDay} • 07:00',
                            textAlign: TextAlign.center,
                            style: pixelText(14 * s, SettingsColors.text, height: 1.4),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _zzzText(double t) {
    final step = ((t * 14).floor()) % 4;
    return switch (step) {
      0 => 'Z',
      1 => 'Z z',
      2 => 'Z z z',
      _ => 'Z z z .',
    };
  }
}

class _SleepIconPainter extends CustomPainter {
  const _SleepIconPainter({required this.morning, required this.phase});

  final bool morning;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final px = size.width / 12;
    final paint = Paint()..isAntiAlias = false;
    void block(double x, double y, double w, double h, Color c) {
      paint.color = c;
      canvas.drawRect(Rect.fromLTWH(x * px, y * px, w * px, h * px), paint);
    }

    if (morning) {
      // Sol nascendo em pixel art
      block(4, 4, 4, 4, const Color(0xFFFFD54F));
      block(5, 1, 2, 2, const Color(0xFFFFB300));
      block(5, 9, 2, 2, const Color(0xFFFFB300));
      block(1, 5, 2, 2, const Color(0xFFFFB300));
      block(9, 5, 2, 2, const Color(0xFFFFB300));
      block(2, 2, 1.5, 1.5, const Color(0xFFFFE082));
      block(8.5, 2, 1.5, 1.5, const Color(0xFFFFE082));
      block(2, 8.5, 1.5, 1.5, const Color(0xFFFFE082));
      block(8.5, 8.5, 1.5, 1.5, const Color(0xFFFFE082));
    } else {
      // Lua crescente com estrelinhas piscando
      block(2, 2, 5, 8, const Color(0xFF81D4FA));
      block(5, 3, 4, 6, const Color(0xFF040814));
      final twinkle = (math.sin(phase) * 0.5 + 0.5);
      block(8.5, 2, 1.5, 1.5, const Color(0xFFFFF9C4).withValues(alpha: 0.4 + 0.6 * twinkle));
      block(9.5, 7, 1, 1, const Color(0xFFFFF9C4).withValues(alpha: 1.0 - 0.5 * twinkle));
      block(7, 9, 1, 1, const Color(0xFF9CF6FF).withValues(alpha: 0.5 + 0.5 * twinkle));
    }
  }

  @override
  bool shouldRepaint(_SleepIconPainter old) => old.morning != morning || old.phase != phase;
}

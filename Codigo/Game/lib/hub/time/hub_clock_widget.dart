// Relógio do hub no canto da tela: ícone do período, dia da semana e hora.

import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../../sobre/sobre_assets.dart';
import 'hub_time.dart';

class HubClockWidget extends StatelessWidget {
  const HubClockWidget({super.key, required this.clock});

  final HubClock clock;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<HubTime>(
      valueListenable: clock,
      builder: (context, time, _) => Semantics(
        label: '${time.dayLabel} ${time.label}, ${time.period.label}',
        child: SizedBox(
          height: 48,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Positioned.fill(
                child: PixelNineSlice(
                  image: SobreAssets.avatarFrame,
                  centerSlice: Rect.fromLTWH(16, 16, 64, 64),
                  spriteScale: 0.5,
                  fill: SettingsColors.capFill,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomPaint(size: const Size.square(20), painter: _PeriodIcon(time.period)),
                    const SizedBox(width: 10),
                    Text(time.dayLabel, style: pixelText(11, SettingsColors.accent)),
                    const SizedBox(width: 8),
                    Text(time.label, key: const Key('hub-clock'), style: pixelText(14, SettingsColors.text)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sol, sol da tarde, pôr do sol ou lua, desenhados em blocos de pixel.
class _PeriodIcon extends CustomPainter {
  const _PeriodIcon(this.period);

  final HubPeriod period;

  @override
  void paint(Canvas canvas, Size size) {
    final px = size.width / 10;
    final paint = Paint()..isAntiAlias = false;
    void block(double x, double y, double w, double h, Color color) {
      paint.color = color;
      canvas.drawRect(Rect.fromLTWH(x * px, y * px, w * px, h * px), paint);
    }

    switch (period) {
      case HubPeriod.morning || HubPeriod.lunch:
        block(3, 3, 4, 4, const Color(0xFFFFD54F));
        block(4, 0, 2, 2, const Color(0xFFFFB300));
        block(4, 8, 2, 2, const Color(0xFFFFB300));
        block(0, 4, 2, 2, const Color(0xFFFFB300));
        block(8, 4, 2, 2, const Color(0xFFFFB300));
      case HubPeriod.afternoon:
        block(3, 3, 4, 4, const Color(0xFFFFB74D));
        block(4, 0, 2, 2, const Color(0xFFFFA726));
        block(4, 8, 2, 2, const Color(0xFFFFA726));
      case HubPeriod.sunset:
        block(2, 2, 6, 4, const Color(0xFFFF7043));
        block(0, 6, 10, 2, const Color(0xFFD84315));
        block(2, 8, 6, 1, const Color(0xFFBF360C));
      case HubPeriod.night:
        block(2, 1, 4, 8, const Color(0xFF81D4FA));
        block(4, 2, 3, 6, const Color(0xFF0A1736));
        block(7, 2, 2, 2, const Color(0xFFFFF9C4));
        block(7, 7, 1, 1, const Color(0xFFFFF9C4));
    }
  }

  @override
  bool shouldRepaint(_PeriodIcon oldDelegate) => oldDelegate.period != period;
}

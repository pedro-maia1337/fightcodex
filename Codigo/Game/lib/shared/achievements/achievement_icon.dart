// Ícone de uma conquista e o troféu em pixel art usado nos botões.

import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../database/conquista_repository.dart';

/// Ícone da conquista. Bloqueada, aparece apagada e com um cadeado.
class AchievementIcon extends StatelessWidget {
  const AchievementIcon({super.key, required this.conquista, required this.size});

  final Conquista conquista;
  final double size;

  // Tons de cinza escurecidos.
  static const _locked = ColorFilter.matrix([
    0.12, 0.24, 0.04, 0, 0, //
    0.12, 0.24, 0.04, 0, 0, //
    0.14, 0.28, 0.05, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final logo = conquista.logo;
    Widget icon = logo == null
        ? _fallback()
        : Image.asset(
            logo,
            width: size,
            height: size,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, _, _) => _fallback(),
          );
    if (conquista.desbloqueada) return icon;
    icon = ColorFiltered(colorFilter: _locked, child: icon);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          icon,
          PixelLockIcon(size: size * 0.36, color: SettingsColors.muted),
        ],
      ),
    );
  }

  Widget _fallback() => SizedBox.square(
        dimension: size,
        child: Center(child: PixelTrophyIcon(size: size * 0.6, color: SettingsColors.accent)),
      );
}

class PixelTrophyIcon extends StatelessWidget {
  const PixelTrophyIcon({super.key, required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _PixelPainter(color, const [
          'XXXXXXXXXXXX',
          'XXXXXXXXXXXX',
          'X.XXXXXXXX.X',
          'X.XXXXXXXX.X',
          '.XXXXXXXXXX.',
          '..XXXXXXXX..',
          '...XXXXXX...',
          '....XXXX....',
          '.....XX.....',
          '.....XX.....',
          '...XXXXXX...',
          '..XXXXXXXX..',
        ]),
      );
}

class PixelLockIcon extends StatelessWidget {
  const PixelLockIcon({super.key, required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _PixelPainter(color, const [
          '....XXXX....',
          '...XX..XX...',
          '..XX....XX..',
          '..X......X..',
          '..X......X..',
          '.XXXXXXXXXX.',
          '.XXXXXXXXXX.',
          '.XXXX..XXXX.',
          '.XXXX..XXXX.',
          '.XXXXX.XXXX.',
          '.XXXXXXXXXX.',
          '.XXXXXXXXXX.',
        ]),
      );
}

class _PixelPainter extends CustomPainter {
  _PixelPainter(this.color, this.rows);

  final Color color;
  final List<String> rows;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / rows.length;
    final shadow = Paint()
      ..color = SettingsColors.shadow
      ..isAntiAlias = false;
    final fill = Paint()
      ..color = color
      ..isAntiAlias = false;
    for (final (paint, offset) in [(shadow, Offset(cell / 2, cell / 2)), (fill, Offset.zero)]) {
      for (var y = 0; y < rows.length; y++) {
        for (var x = 0; x < rows[y].length; x++) {
          if (rows[y][x] != 'X') continue;
          canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell).shift(offset), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PixelPainter old) => old.color != color || old.rows != rows;
}

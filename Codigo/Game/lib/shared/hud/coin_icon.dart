import 'package:flutter/material.dart';

class PixelCoinIcon extends StatelessWidget {
  const PixelCoinIcon({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: const _CoinPainter());
}

class _CoinPainter extends CustomPainter {
  const _CoinPainter();

  static const _rows = [
    '...DDDDDD...',
    '..DGGGGGGD..',
    '.DGHHGGGGGD.',
    'DGHGGOOGGGOD',
    'DGHGOGGOGGOD',
    'DGGGOGGGGGOD',
    'DGGGOGGGGGOD',
    'DGGGOGGOGGOD',
    'DGGGGOOGGOOD',
    '.DGGGGGGGOD.',
    '..DOOOOOOD..',
    '...DDDDDD...',
  ];

  static const _colors = {
    'D': Color(0xFF6B3D0A),
    'G': Color(0xFFF2C230),
    'H': Color(0xFFFFF3A6),
    'O': Color(0xFFC07F12),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _rows.first.length;
    final paint = Paint();
    for (var y = 0; y < _rows.length; y++) {
      for (var x = 0; x < _rows[y].length; x++) {
        final color = _colors[_rows[y][x]];
        if (color == null) continue;
        paint.color = color;
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell + 0.5, cell + 0.5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_CoinPainter oldDelegate) => false;
}

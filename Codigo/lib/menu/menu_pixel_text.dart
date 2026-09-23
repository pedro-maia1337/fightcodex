import 'package:flutter/material.dart';

/// Bundled arcade font, rendered at its natural proportions.
class MenuPixelText extends StatelessWidget {
  const MenuPixelText(
    this.text, {
    super.key,
    required this.width,
    required this.height,
    this.color = const Color(0xFFF4F7FA),
  });

  final String text;
  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            fontFamily: 'PressStart2P',
            fontSize: height >= 58 ? 56 : 28,
            height: 1,
            color: color,
            shadows: const [
              Shadow(color: Color(0xFF071321), offset: Offset(2, 3)),
            ],
          ),
        ),
      ),
    );
  }
}

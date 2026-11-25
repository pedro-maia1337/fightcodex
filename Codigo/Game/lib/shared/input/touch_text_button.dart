// Botão de texto com área de toque grande quando o controle na tela está ativo.

import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../settings/game_settings.dart';

class TouchTextButton extends StatelessWidget {
  const TouchTextButton({
    super.key,
    required this.label,
    required this.style,
    required this.onTap,
    this.touchLabel,
    this.color,
  });

  final String label;
  final String? touchLabel;
  final TextStyle style;
  final Color? color;
  final VoidCallback onTap;

  static const double minTouchSize = 48;

  @override
  Widget build(BuildContext context) {
    final touch = GameSettings.instance.touchControlsVisible;
    final tint = color ?? style.color ?? SettingsColors.text;
    if (!touch) {
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Text(label, style: style.copyWith(color: tint)),
        ),
      );
    }
    final fontSize = (style.fontSize ?? 9) < 12 ? 12.0 : style.fontSize!;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: minTouchSize, minWidth: minTouchSize * 2),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xDD0A1426),
            border: Border.all(color: tint, width: 2),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            touchLabel ?? label,
            style: style.copyWith(color: tint, fontSize: fontSize, height: 1),
          ),
        ),
      ),
    );
  }
}

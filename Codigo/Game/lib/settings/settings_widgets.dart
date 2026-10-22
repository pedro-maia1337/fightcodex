// Peças em pixel art da tela de configurações

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../shared/audio/ui_sounds.dart';
import '../sobre/sobre_assets.dart';
import '../sobre/sobre_panel.dart';

abstract final class SettingsColors {
  static const text = SobreColors.text;
  static const accent = SobreColors.accent;
  static const shadow = SobreColors.shadow;
  static const muted = Color(0xFF7F95BA);
  static const warning = Color(0xFFF2A93B);
  static const capFill = Color(0xE60A1736);
  static const blockEmpty = Color(0xFF0F3067);
  static const blockEdge = Color(0xFF2754A0);
  static const blockLit = Color(0xFF9CF6FF);
  static const dim = Color(0xB3050B18);
}

TextStyle pixelText(double size, Color color, {double height = 1}) {
  return TextStyle(
    fontFamily: 'PressStart2P',
    fontSize: size,
    height: height,
    color: color,
    shadows: const [Shadow(color: SettingsColors.shadow, offset: Offset(1, 2))],
  );
}

class PixelNineSlice extends StatelessWidget {
  const PixelNineSlice({
    super.key,
    required this.image,
    required this.centerSlice,
    required this.spriteScale,
    this.minSourceSize = 0,
    this.fill,
  });

  final String image;
  final Rect centerSlice;
  final double spriteScale;

  final double minSourceSize;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        if (!box.hasBoundedWidth || !box.hasBoundedHeight) {
          return const SizedBox.shrink();
        }
        final scale = math.min(
          spriteScale,
          math.min(box.maxWidth, box.maxHeight) / math.max(minSourceSize, 1),
        );
        if (scale <= 0) return const SizedBox.shrink();
        final frame = FittedBox(
          fit: BoxFit.fill,
          child: SizedBox(
            width: box.maxWidth / scale,
            height: box.maxHeight / scale,
            child: Image.asset(
              image,
              centerSlice: centerSlice,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.none,
            ),
          ),
        );
        if (fill == null) return frame;
        final inset = 4 * scale;
        return Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: EdgeInsets.all(inset),
              child: ColoredBox(color: fill!),
            ),
            frame,
          ],
        );
      },
    );
  }
}

class PixelButton extends StatefulWidget {
  const PixelButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.builder,
    this.focusNode,
    this.selected,
    this.tapSound = UiSound.select,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget Function(BuildContext context, bool highlighted) builder;
  final FocusNode? focusNode;
  final bool? selected;

  final UiSound? tapSound;

  @override
  State<PixelButton> createState() => _PixelButtonState();
}

class _PixelButtonState extends State<PixelButton> {
  bool _hovered = false;
  bool _focused = false;
  FocusNode? _ownFocus;

  FocusNode get _focus =>
      widget.focusNode ?? (_ownFocus ??= FocusNode(debugLabel: widget.label));

  @override
  void dispose() {
    _ownFocus?.dispose();
    super.dispose();
  }

  void _tap() {
    final sound = widget.tapSound;
    if (sound != null) UiSounds.instance.play(sound);
    _focus.requestFocus();
    widget.onTap?.call();
  }

  void _highlight({bool? hovered, bool? focused}) {
    final before = _hovered || _focused;
    setState(() {
      _hovered = hovered ?? _hovered;
      _focused = focused ?? _focused;
    });
    if (!before && (_hovered || _focused)) UiSounds.instance.play(UiSound.move);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap == null ? null : _tap,
          focusNode: _focus,
          onHover: (value) => _highlight(hovered: value),
          onFocusChange: (value) => _highlight(focused: value),
          mouseCursor: SystemMouseCursors.click,
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          child: ExcludeSemantics(
            child: widget.builder(context, _hovered || _focused),
          ),
        ),
      ),
    );
  }
}

/// Barra de volume em blocos, como uma barra de vida de fliperama.
class PixelVolumeBar extends StatelessWidget {
  const PixelVolumeBar({
    super.key,
    required this.value,
    required this.highlighted,
    required this.onChanged,
    this.blocks = 10,
  });

  final double value;
  final bool highlighted;
  final ValueChanged<double> onChanged;
  final int blocks;

  void _setFrom(Offset local, double width) {
    if (width <= 0) return;
    // Clicar no meio de um bloco liga até ele; na borda esquerda, zera.
    final fraction = (local.dx / width).clamp(0.0, 1.0);
    onChanged((fraction * blocks).ceil() / blocks);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _setFrom(d.localPosition, box.maxWidth),
          onHorizontalDragUpdate: (d) =>
              _setFrom(d.localPosition, box.maxWidth),
          child: CustomPaint(
            size: Size(box.maxWidth, box.maxHeight),
            painter: _VolumeBarPainter(
              lit: (value * blocks).round(),
              blocks: blocks,
              highlighted: highlighted,
            ),
          ),
        );
      },
    );
  }
}

class _VolumeBarPainter extends CustomPainter {
  _VolumeBarPainter({
    required this.lit,
    required this.blocks,
    required this.highlighted,
  });

  final int lit;
  final int blocks;
  final bool highlighted;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = false;
    final gap = (size.width * 0.02).floorToDouble().clamp(2.0, 6.0);
    final blockWidth = ((size.width - gap * (blocks - 1)) / blocks)
        .floorToDouble();
    final height = size.height.floorToDouble();
    final edge = math.max(2.0, (height / 10).floorToDouble());
    final left0 =
        ((size.width - (blockWidth * blocks + gap * (blocks - 1))) / 2)
            .floorToDouble();
    for (var i = 0; i < blocks; i++) {
      final on = i < lit;
      final rect = Rect.fromLTWH(
        left0 + i * (blockWidth + gap),
        0,
        blockWidth,
        height,
      );
      paint.color = on
          ? SettingsColors.accent
          : (highlighted
                ? SettingsColors.blockEdge
                : SettingsColors.blockEmpty);
      canvas.drawRect(rect, paint);
      paint.color = on ? SettingsColors.blockLit : SettingsColors.capFill;
      if (on) {
        // Brilho no topo do bloco aceso.
        canvas.drawRect(
          Rect.fromLTWH(
            rect.left + edge,
            rect.top + edge,
            rect.width - 2 * edge,
            edge,
          ),
          paint,
        );
      } else {
        canvas.drawRect(rect.deflate(edge), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_VolumeBarPainter old) =>
      old.lit != lit || old.blocks != blocks || old.highlighted != highlighted;
}

/// Engrenagem desenhada pixel a pixel
class PixelGearIcon extends StatelessWidget {
  const PixelGearIcon({super.key, required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size.square(size), painter: _GearPainter(color));
  }
}

class _GearPainter extends CustomPainter {
  _GearPainter(this.color);

  final Color color;

  static const _rows = [
    '....XXXX....',
    '.XX.XXXX.XX.',
    '.XXXXXXXXXX.',
    '..XXXXXXXX..',
    'XXXXX..XXXXX',
    'XXXX....XXXX',
    'XXXX....XXXX',
    'XXXXX..XXXXX',
    '..XXXXXXXX..',
    '.XXXXXXXXXX.',
    '.XX.XXXX.XX.',
    '....XXXX....',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _rows.length;
    final shadow = Paint()
      ..color = SettingsColors.shadow
      ..isAntiAlias = false;
    final fill = Paint()
      ..color = color
      ..isAntiAlias = false;
    for (var y = 0; y < _rows.length; y++) {
      for (var x = 0; x < _rows[y].length; x++) {
        if (_rows[y][x] != 'X') continue;
        final rect = Rect.fromLTWH(x * cell, y * cell, cell, cell);
        canvas.drawRect(rect.shift(Offset(cell / 2, cell / 2)), shadow);
      }
    }
    for (var y = 0; y < _rows.length; y++) {
      for (var x = 0; x < _rows[y].length; x++) {
        if (_rows[y][x] != 'X') continue;
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), fill);
      }
    }
  }

  @override
  bool shouldRepaint(_GearPainter old) => old.color != color;
}

class PixelOptionCap extends StatelessWidget {
  const PixelOptionCap({
    super.key,
    required this.scale,
    required this.semantics,
    required this.text,
    required this.selected,
    this.onTap,
  });

  final double scale;
  final String semantics;
  final String text;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return PixelButton(
      label: semantics,
      selected: selected,
      onTap: onTap,
      builder: (context, highlighted) {
        final Color color;
        if (selected) {
          color = SettingsColors.accent;
        } else {
          color = highlighted ? SettingsColors.text : SettingsColors.muted;
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            PixelNineSlice(
              image: selected || highlighted
                  ? SobreAssets.avatarFrameSelected
                  : SobreAssets.avatarFrame,
              centerSlice: const Rect.fromLTWH(16, 16, 64, 64),
              spriteScale: 0.75 * s,
              minSourceSize: 34,
              fill: SettingsColors.capFill,
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 14 * s),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text,
                    style: pixelText(math.max(13 * s, 9), color),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

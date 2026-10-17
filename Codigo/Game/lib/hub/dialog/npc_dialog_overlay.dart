// Tela de conversa no estilo visual novel.

import 'dart:math' as math;

import 'package:flame/cache.dart' show Images;
import 'package:flame/components.dart' show Vector2;
import 'package:flame/sprite.dart';
import 'package:flame/widgets.dart';
import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../../shared/settings/game_settings.dart';
import '../../shared/settings/key_labels.dart';
import '../../sobre/sobre_assets.dart';
import 'npc_dialog.dart';

class NpcDialogOverlay extends StatefulWidget {
  const NpcDialogOverlay({super.key, required this.controller, required this.onClose});

  final NpcDialogController controller;
  final VoidCallback onClose;

  @override
  State<NpcDialogOverlay> createState() => _NpcDialogOverlayState();
}

class _NpcDialogOverlayState extends State<NpcDialogOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  )..forward();

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final h = box.maxHeight;
        final s = math.min(w / 1280, h / 720);
        final margin = 24 * s;
        final boxH = 196 * s;
        final portraitBottom = margin + boxH * 0.42;
        final playerTarget = h * 0.5;
        final figureH = _PlayerIdlePortrait.heightFor(playerTarget);

        return AnimatedBuilder(
          animation: _entry,
          builder: (context, _) {
            final t = Curves.easeOutCubic.transform(_entry.value);
            return Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: controller.skip,
                    child: Opacity(
                      opacity: t,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x55050B18), Color(0xE6050B18)],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: margin + 56 * s - (1 - t) * 240 * s,
                  bottom: portraitBottom,
                  child: Opacity(
                    opacity: t,
                    child: ListenableBuilder(
                      listenable: controller,
                      builder: (context, _) => _Dimmed(
                        dim: controller.typing,
                        child: _PlayerIdlePortrait(height: playerTarget),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: margin + 40 * s - (1 - t) * 240 * s,
                  bottom: portraitBottom,
                  height: figureH,
                  child: Opacity(
                    opacity: t,
                    child: Image.asset(
                      controller.script.portrait,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                ),
                Positioned(
                  left: margin,
                  right: margin,
                  bottom: margin + boxH + 18 * s,
                  child: ListenableBuilder(
                    listenable: controller,
                    builder: (context, _) => AnimatedOpacity(
                      opacity: controller.typing ? 0 : 1,
                      duration: const Duration(milliseconds: 180),
                      child: IgnorePointer(
                        ignoring: controller.typing,
                        child: Center(child: _Options(controller: controller, s: s)),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: margin,
                  right: margin,
                  bottom: margin - (1 - t) * (boxH + margin),
                  height: boxH,
                  child: _TextBox(controller: controller, s: s, onClose: widget.onClose),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _Dimmed extends StatelessWidget {
  const _Dimmed({required this.dim, required this.child});

  final bool dim;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: dim ? 1 : 0),
      duration: const Duration(milliseconds: 220),
      builder: (context, v, child) => ColorFiltered(
        colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: 0.5 * v), BlendMode.srcATop),
        child: child,
      ),
      child: child,
    );
  }
}

class _TextBox extends StatelessWidget {
  const _TextBox({required this.controller, required this.s, required this.onClose});

  final NpcDialogController controller;
  final double s;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final script = controller.script;
    final textSize = math.max(15 * s, 9.0);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: controller.skip,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: PixelNineSlice(
              image: SobreAssets.panel,
              centerSlice: const Rect.fromLTWH(32, 32, 128, 128),
              spriteScale: 1.25 * s,
            ),
          ),
          Positioned(
            right: 56 * s,
            top: -22 * s,
            height: 44 * s,
            child: Stack(
              children: [
                Positioned.fill(
                  child: PixelNineSlice(
                    image: SobreAssets.avatarFrameSelected,
                    centerSlice: const Rect.fromLTWH(16, 16, 64, 64),
                    spriteScale: 0.5 * s,
                    minSourceSize: 34,
                    fill: SettingsColors.capFill,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20 * s),
                  child: Center(
                    widthFactor: 1,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: script.speaker, style: pixelText(math.max(15 * s, 9), SettingsColors.accent)),
                          if (script.role.isNotEmpty)
                            TextSpan(text: '  ${script.role}', style: pixelText(math.max(10 * s, 7), SettingsColors.muted)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(40 * s, 40 * s, 40 * s, 30 * s),
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                final shown = controller.visibleChars;
                final style = pixelText(textSize, SettingsColors.text, height: 1.75);
                return Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: script.text.substring(0, shown), style: style),
                      TextSpan(
                        text: script.text.substring(shown),
                        style: style.copyWith(color: Colors.transparent, shadows: const []),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Positioned(
            right: 32 * s,
            bottom: 18 * s,
            child: ListenableBuilder(
              listenable: Listenable.merge([controller, GameSettings.instance]),
              builder: (context, _) => _Hints(controller: controller, s: s, onClose: onClose),
            ),
          ),
        ],
      ),
    );
  }
}

class _Hints extends StatelessWidget {
  const _Hints({required this.controller, required this.s, required this.onClose});

  final NpcDialogController controller;
  final double s;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final settings = GameSettings.instance;
    String first(GameAction action) => keyLabel(settings.keysFor(action).firstOrNull);
    final style = pixelText(math.max(9 * s, 7), SettingsColors.muted);
    final interact = first(GameAction.interact);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          controller.typing
              ? '$interact PULAR'
              : '${first(GameAction.moveUp)} ${first(GameAction.moveDown)} ESCOLHER   $interact CONFIRMAR',
          style: style,
        ),
        SizedBox(width: 24 * s),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onClose,
            child: Text('ESC SAIR', style: style.copyWith(color: SettingsColors.text)),
          ),
        ),
      ],
    );
  }
}

class _Options extends StatelessWidget {
  const _Options({required this.controller, required this.s});

  final NpcDialogController controller;
  final double s;

  @override
  Widget build(BuildContext context) {
    final options = controller.script.options;
    return SizedBox(
      width: 640 * s,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) SizedBox(height: 10 * s),
            _OptionRow(
              index: i,
              option: options[i],
              selected: controller.selected == i,
              s: s,
              onHover: () => controller.highlight(i),
              onTap: () => controller.confirm(i),
            ),
          ],
        ],
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.index,
    required this.option,
    required this.selected,
    required this.s,
    required this.onHover,
    required this.onTap,
  });

  final int index;
  final DialogOption option;
  final bool selected;
  final double s;
  final VoidCallback onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color color;
    if (!option.enabled) {
      color = SettingsColors.muted;
    } else {
      color = selected ? SettingsColors.accent : SettingsColors.text;
    }
    final size = math.max(12 * s, 8.0);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => onHover(),
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          height: 54 * s,
          child: Stack(
            fit: StackFit.expand,
            children: [
              PixelNineSlice(
                image: selected ? SobreAssets.avatarFrameSelected : SobreAssets.avatarFrame,
                centerSlice: const Rect.fromLTWH(16, 16, 64, 64),
                spriteScale: 0.5 * s,
                minSourceSize: 34,
                fill: SettingsColors.capFill,
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 22 * s),
                child: Row(
                  children: [
                    SizedBox(
                      width: 34 * s,
                      child: Text(selected ? '→' : '${index + 1}', style: pixelText(size, color)),
                    ),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(option.label, style: pixelText(size, color)),
                      ),
                    ),
                    if (!option.enabled) ...[
                      SizedBox(width: 12 * s),
                      Text('EM BREVE', style: pixelText(math.max(9 * s, 7), SettingsColors.warning)),
                    ],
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

class _PlayerIdlePortrait extends StatefulWidget {
  const _PlayerIdlePortrait({required this.height});

  final double height;

  static double scaleFor(double height) =>
      math.max(1, (height / _PlayerIdlePortraitState._cropSize.y).floor()).toDouble();

  static double heightFor(double height) => scaleFor(height) * _PlayerIdlePortraitState._cropSize.y;

  @override
  State<_PlayerIdlePortrait> createState() => _PlayerIdlePortraitState();
}

class _PlayerIdlePortraitState extends State<_PlayerIdlePortrait> {
  static final Images _images = Images(prefix: 'assets/shared/player/spritesheets/');

  static const double _frameStride = 256;
  static final Vector2 _cropPos = Vector2(98, 107);
  static final Vector2 _cropSize = Vector2(60, 93);
  static const int _frames = 6;
  static const double _stepTime = 0.14;

  SpriteAnimation? _animation;
  SpriteAnimationTicker? _ticker;

  @override
  void initState() {
    super.initState();
    _images.load('idle_east.png').then((image) {
      if (!mounted) return;
      final animation = SpriteAnimation.spriteList(
        [
          for (var i = 0; i < _frames; i++)
            Sprite(
              image,
              srcPosition: _cropPos + Vector2(i * _frameStride, 0),
              srcSize: _cropSize,
            ),
        ],
        stepTime: _stepTime,
      );
      setState(() {
        _animation = animation;
        _ticker = animation.createTicker();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final scale = _PlayerIdlePortrait.scaleFor(widget.height);
    final size = Size(_cropSize.x * scale, _cropSize.y * scale);
    final animation = _animation;
    if (animation == null) return SizedBox.fromSize(size: size);
    return SizedBox.fromSize(
      size: size,
      child: SpriteAnimationWidget(
        animation: animation,
        animationTicker: _ticker!,
        paint: Paint()..filterQuality = FilterQuality.none,
      ),
    );
  }
}

// Tela de conversa no estilo visual novel.

import 'dart:math' as math;

import 'package:flame/cache.dart' show Images;
import 'package:flame/components.dart' show Vector2;
import 'package:flame/sprite.dart';
import 'package:flame/widgets.dart';
import 'package:flutter/material.dart';

import '../../shared/player/playable_character.dart';
import '../../shared/settings/game_settings.dart';
import 'npc_dialog.dart';
import 'speech_widgets.dart';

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
                      builder: (context, _) {
                        final selectedPortrait = SelectedCharacterService.instance.current.portraitAsset;
                        return Dimmed(
                          dim: controller.typing,
                          child: selectedPortrait != null
                              ? SizedBox(
                                  height: figureH,
                                  child: Image.asset(
                                    selectedPortrait,
                                    fit: BoxFit.contain,
                                    filterQuality: FilterQuality.medium,
                                  ),
                                )
                              : _PlayerIdlePortrait(height: playerTarget),
                        );
                      },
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
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (controller.script.itemIcon != null) ...[
                        _QuestItemBadge(
                          iconPath: controller.script.itemIcon!,
                          label: controller.script.itemLabel ?? '',
                          s: s,
                        ),
                        SizedBox(height: 12 * s),
                      ],
                      ListenableBuilder(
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
                    ],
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

class _TextBox extends StatelessWidget {
  const _TextBox({required this.controller, required this.s, required this.onClose});

  final NpcDialogController controller;
  final double s;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([controller, GameSettings.instance]),
      builder: (context, _) => SpeechBox(
        speaker: controller.script.speaker,
        role: controller.script.role,
        text: controller.script.text,
        visibleChars: controller.visibleChars,
        s: s,
        onTap: controller.skip,
        hints: SpeechHints(
          s: s,
          onClose: onClose,
          touchHint: controller.typing ? 'TOQUE NA TELA PARA PULAR' : 'TOQUE EM UMA OPÇÃO',
          labels: controller.typing
              ? [(SpeechHints.keyFor(GameAction.interact), 'PULAR')]
              : [
                  ('${SpeechHints.keyFor(GameAction.moveUp)} ${SpeechHints.keyFor(GameAction.moveDown)}', 'ESCOLHER'),
                  (SpeechHints.keyFor(GameAction.interact), 'CONFIRMAR'),
                ],
        ),
      ),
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
            ChoiceTile(
              index: i,
              label: options[i].label,
              enabled: options[i].enabled,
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

class _QuestItemBadge extends StatelessWidget {
  const _QuestItemBadge({
    required this.iconPath,
    required this.label,
    required this.s,
  });

  final String iconPath;
  final String label;
  final double s;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16 * s, vertical: 10 * s),
      decoration: BoxDecoration(
        color: const Color(0xEB0A1426),
        border: Border.all(color: const Color(0xFFFFD54F), width: 2 * s),
        boxShadow: [
          BoxShadow(
            color: const Color(0x88000000),
            blurRadius: 12 * s,
            offset: Offset(0, 4 * s),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48 * s,
            height: 48 * s,
            padding: EdgeInsets.all(4 * s),
            decoration: BoxDecoration(
              color: const Color(0xFF050B18),
              border: Border.all(color: const Color(0xFF3E5A82), width: 1.5 * s),
            ),
            child: Image.asset(
              iconPath,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.none,
            ),
          ),
          if (label.isNotEmpty) ...[
            SizedBox(width: 12 * s),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'PressStart2P',
                fontSize: 11 * s,
                color: const Color(0xFFFFD54F),
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

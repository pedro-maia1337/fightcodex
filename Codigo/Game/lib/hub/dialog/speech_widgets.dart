// Peças da conversa com os professores: caixa de fala e opções de resposta.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../../shared/settings/game_settings.dart';
import '../../shared/settings/key_labels.dart';
import '../../sobre/sobre_assets.dart';

/// Caixa de fala do rodapé, com o nome do professor na aba de cima.
class SpeechBox extends StatelessWidget {
  const SpeechBox({
    super.key,
    required this.speaker,
    this.role = '',
    required this.text,
    required this.visibleChars,
    required this.s,
    required this.onTap,
    required this.hints,
    this.side,
    this.sideWidth = 0,
  });

  final String speaker;
  final String role;
  final String text;
  final int visibleChars;
  final double s;
  final VoidCallback onTap;
  final Widget hints;

  /// Coluna à direita do texto (as opções de resposta da aula).
  final Widget? side;
  final double sideWidth;

  @override
  Widget build(BuildContext context) {
    final side = this.side;
    final textRight = side == null ? 40 * s : 40 * s + sideWidth + 24 * s;
    final textSize = math.max(15 * s, 9.0);
    final style = pixelText(textSize, SettingsColors.text, height: 1.75);
    final shown = visibleChars.clamp(0, text.length);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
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
                          TextSpan(text: speaker, style: pixelText(math.max(15 * s, 9), SettingsColors.accent)),
                          if (role.isNotEmpty)
                            TextSpan(text: '  $role', style: pixelText(math.max(10 * s, 7), SettingsColors.muted)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(40 * s, 40 * s, textRight, 30 * s),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: text.substring(0, shown), style: style),
                  TextSpan(
                    text: text.substring(shown),
                    style: style.copyWith(color: Colors.transparent, shadows: const []),
                  ),
                ],
              ),
            ),
          ),
          if (side != null) Positioned(right: 32 * s, top: 30 * s, bottom: 38 * s, width: sideWidth, child: side),
          Positioned(right: 32 * s, bottom: 18 * s, child: hints),
        ],
      ),
    );
  }
}

/// Linha de atalhos no canto da caixa de fala. [labels] são pares
/// (tecla, ação); o ESC SAIR no fim também é clicável.
class SpeechHints extends StatelessWidget {
  const SpeechHints({
    super.key,
    required this.labels,
    required this.s,
    required this.onClose,
    this.touchHint,
    this.touchCloseLabel = 'SAIR',
  });

  final List<(String, String)> labels;
  final double s;
  final VoidCallback onClose;
  final String? touchHint;
  final String touchCloseLabel;

  /// Rótulo da primeira tecla ligada à [action].
  static String keyFor(GameAction action) => keyLabel(GameSettings.instance.keysFor(action).firstOrNull);

  @override
  Widget build(BuildContext context) {
    final touch = GameSettings.instance.touchControlsVisible;
    final style = pixelText(math.max(9 * s, 7), SettingsColors.muted);
    final hintText = touch
        ? (touchHint ?? 'TOQUE NA TELA')
        : labels.map((l) => '${l.$1} ${l.$2}').join('   ');
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hintText.isNotEmpty) Text(hintText, style: style),
        SizedBox(width: 24 * s),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onClose,
            child: Text(
              touch ? touchCloseLabel : 'ESC SAIR',
              style: style.copyWith(color: SettingsColors.text),
            ),
          ),
        ),
      ],
    );
  }
}

/// Estado visual de uma opção depois de escolhida.
enum ChoiceMark { none, right, wrong }

class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.index,
    required this.label,
    required this.selected,
    required this.s,
    required this.onHover,
    required this.onTap,
    this.enabled = true,
    this.mark = ChoiceMark.none,
    this.height = 54,
  });

  final int index;
  final String label;
  final bool selected;
  final bool enabled;
  final ChoiceMark mark;
  final double s;
  final double height;
  final VoidCallback onHover;
  final VoidCallback onTap;

  static const Color _right = Color(0xFF7BE07B);
  static const Color _wrong = Color(0xFFF26B6B);

  @override
  Widget build(BuildContext context) {
    final Color color = switch (mark) {
      ChoiceMark.right => _right,
      ChoiceMark.wrong => _wrong,
      ChoiceMark.none when !enabled => SettingsColors.muted,
      ChoiceMark.none => selected ? SettingsColors.accent : SettingsColors.text,
    };
    final size = math.max(12 * s, 8.0);
    final trailing = switch (mark) {
      ChoiceMark.right => 'CERTO!',
      ChoiceMark.wrong => 'NÃO É ESSA',
      ChoiceMark.none when !enabled => 'EM BREVE',
      ChoiceMark.none => null,
    };
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => onHover(),
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          height: height * s,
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
                        child: Text(label, style: pixelText(size, color)),
                      ),
                    ),
                    if (trailing != null) ...[
                      SizedBox(width: 12 * s),
                      Text(
                        trailing,
                        style: pixelText(math.max(9 * s, 7), mark == ChoiceMark.none ? SettingsColors.warning : color),
                      ),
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

/// Escurece o filho, como quem não está falando na cena.
class Dimmed extends StatelessWidget {
  const Dimmed({super.key, required this.dim, required this.child});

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

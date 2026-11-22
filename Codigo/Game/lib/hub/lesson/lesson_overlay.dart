// Tela da aula: quadro-negro animado, o professor falando e as perguntas
// rápidas no meio da explicação.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../settings/settings_widgets.dart';
import '../../shared/settings/game_settings.dart';
import '../dialog/speech_widgets.dart';
import 'chalkboard.dart';
import 'lesson_controller.dart';

class LessonOverlay extends StatefulWidget {
  const LessonOverlay({super.key, required this.controller, required this.onClose});

  final LessonController controller;
  final VoidCallback onClose;

  @override
  State<LessonOverlay> createState() => _LessonOverlayState();
}

class _LessonOverlayState extends State<LessonOverlay> with TickerProviderStateMixin {
  late final AnimationController _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  )..forward();

  /// Segundos desde que a tela abriu; move o giz e o percurso no quadro.
  final ValueNotifier<double> _clock = ValueNotifier(0);
  late final Ticker _ticker;

  int _boardStep = -1;
  double _boardShownAt = 0;

  LessonController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) => _clock.value = elapsed.inMicroseconds / 1e6)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final h = box.maxHeight;
        final s = math.min(w / 1280, h / 720);
        final margin = 24 * s;
        final boxH = 196 * s;
        final boardW = math.min(860 * s, w - margin * 2);
        final boardH = math.min(460 * s, h - boxH - margin * 2 - 40 * s);
        final boardLeft = margin + 16 * s;
        final boardTop = 28 * s;
        final optionsW = 470 * s;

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
                            colors: [Color(0xCC050B18), Color(0xF0050B18)],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: margin + 24 * s + (1 - t) * 240 * s,
                  bottom: margin + boxH * 0.42,
                  height: h * 0.5,
                  child: Opacity(
                    opacity: t,
                    child: ListenableBuilder(
                      listenable: Listenable.merge([controller, _clock]),
                      builder: (context, child) {
                        final bob = controller.typing ? (math.sin(_clock.value * 18) * 2 * s).abs() : 0.0;
                        return Transform.translate(offset: Offset(0, -bob), child: child);
                      },
                      child: Image.asset(
                        controller.teacher.portrait,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: boardLeft,
                  top: boardTop - (1 - t) * 60 * s,
                  width: boardW,
                  height: boardH,
                  child: Opacity(
                    opacity: t,
                    child: ListenableBuilder(
                      listenable: controller,
                      builder: (context, _) {
                        if (controller.boardStep != _boardStep) {
                          _boardStep = controller.boardStep;
                          _boardShownAt = _clock.value;
                        }
                        return CustomPaint(
                          painter: ChalkboardPainter(
                            board: controller.board,
                            title: controller.lesson.title,
                            step: controller.step,
                            steps: controller.lesson.steps.length,
                            clock: _clock,
                            shownAt: _boardShownAt,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                Positioned(
                  left: boardLeft + boardW - 210 * s,
                  top: boardTop + 40 * s,
                  width: 190 * s,
                  height: 80 * s,
                  child: IgnorePointer(child: _Stamp(controller: controller, s: s)),
                ),
                Positioned(
                  left: margin,
                  right: margin,
                  bottom: margin - (1 - t) * (boxH + margin),
                  height: boxH,
                  child: ListenableBuilder(
                    listenable: Listenable.merge([controller, GameSettings.instance]),
                    builder: (context, _) => SpeechBox(
                      speaker: controller.teacher.speaker,
                      role: controller.teacher.role,
                      text: controller.text,
                      visibleChars: controller.visibleChars,
                      s: s,
                      onTap: controller.advance,
                      hints: SpeechHints(
                        s: s,
                        onClose: widget.onClose,
                        touchHint: controller.typing
                            ? 'TOQUE NA TELA PARA PULAR'
                            : (controller.options.isNotEmpty
                                ? 'TOQUE NA RESPOSTA'
                                : 'TOQUE NA TELA PARA CONTINUAR'),
                        labels: _hints(),
                      ),
                      sideWidth: optionsW,
                      side: !controller.asking
                          ? null
                          : controller.options.isEmpty
                              ? const SizedBox.shrink()
                              : _Options(controller: controller, s: s),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  List<(String, String)> _hints() {
    final interact = SpeechHints.keyFor(GameAction.interact);
    if (controller.typing) return [(interact, 'PULAR')];
    final back = SpeechHints.keyFor(GameAction.moveLeft);
    final moves = '${SpeechHints.keyFor(GameAction.moveUp)} ${SpeechHints.keyFor(GameAction.moveDown)}';
    return [
      if (controller.options.isNotEmpty) (moves, 'ESCOLHER'),
      if (controller.step > 0) (back, 'VOLTAR'),
      (interact, controller.options.isNotEmpty ? 'RESPONDER' : 'CONTINUAR'),
    ];
  }
}

/// Opções da pergunta rápida (ou do fim da aula), dentro da caixa de fala.
class _Options extends StatelessWidget {
  const _Options({required this.controller, required this.s});

  final LessonController controller;
  final double s;

  @override
  Widget build(BuildContext context) {
    final options = controller.options;
    return TweenAnimationBuilder<double>(
      key: ValueKey((controller.step, controller.feedbackSerial)),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 200),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset((1 - t) * 30 * s, 0), child: child),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) SizedBox(height: 6 * s),
            ChoiceTile(
              index: i,
              label: options[i],
              selected: !GameSettings.instance.touchControlsVisible && controller.selected == i,
              mark: controller.markOf(i),
              height: 36,
              s: s,
              onHover: () => controller.highlight(i),
              onTap: () => controller.choose(i),
            ),
          ],
        ],
      ),
    );
  }
}

/// Carimbo de giz que pula no quadro quando o jogador responde.
class _Stamp extends StatelessWidget {
  const _Stamp({required this.controller, required this.s});

  final LessonController controller;
  final double s;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.feedbackSerial == 0) return const SizedBox.shrink();
        final right = controller.lastAnswerRight;
        final color = right ? const Color(0xFF9BF08F) : const Color(0xFFF59AB4);
        return TweenAnimationBuilder<double>(
          key: ValueKey(controller.feedbackSerial),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1600),
          builder: (context, v, _) {
            final pop = Curves.elasticOut.transform((v * 3).clamp(0.0, 1.0));
            final fade = v < 0.75 ? 1.0 : 1 - (v - 0.75) / 0.25;
            return Opacity(
              opacity: fade,
              child: Transform.rotate(
                angle: -0.12,
                child: Transform.scale(
                  scale: 0.4 + 0.6 * pop,
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(border: Border.all(color: color, width: 4 * s)),
                    child: Text(right ? 'CERTO!' : 'QUASE!', style: pixelText(22 * s, color)),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// Letreiro cinematográfico no Hub ao derrotar um boss e passar de período
// (estilo intro de boss: zoom na câmera + barras pretas + título gigante),
// sincronizado exatamente com os 4,8s da fanfarra de vitória.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../hub_game.dart';

/// Duração exata do letreiro e da fanfarra de vitória (`period_victory_fanfare.mp3`).
const Duration kPeriodBannerDuration = Duration(milliseconds: 4800);

class PeriodCompletionInfo {
  const PeriodCompletionInfo({
    required this.period,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.achievementId,
  });

  final int period;
  final String eyebrow;
  final String title;
  final String subtitle;
  final Color accent;
  final String achievementId;
}

const Map<int, PeriodCompletionInfo> kPeriodCompletionByNumber = {
  1: PeriodCompletionInfo(
    period: 1,
    eyebrow: 'PROF. FELIPE BELÉM · FUNDAMENTOS DOMINADOS',
    title: 'VOCÊ PASSOU DO 1º PERÍODO!',
    subtitle: 'NOVOS COLEGAS CHEGARAM AO CAMPUS',
    accent: Color(0xFF38BDF8),
    achievementId: 'bbb67014-0e21-4c85-aa1f-1e97c2ca0164',
  ),
  2: PeriodCompletionInfo(
    period: 2,
    eyebrow: 'PROF. ILO · LISTAS ENCADEADAS DOMINADAS',
    title: 'VOCÊ PASSOU DO 2º PERÍODO!',
    subtitle: 'NOVOS COLEGAS CHEGARAM AO CAMPUS',
    accent: Color(0xFF4ADE80),
    achievementId: 'f1a957f8-5fcb-4cc0-86b4-4e0b893a6cb9',
  ),
  3: PeriodCompletionInfo(
    period: 3,
    eyebrow: 'PROF. MAX · ÁRVORES BINÁRIAS DOMINADAS',
    title: 'VOCÊ PASSOU DO 3º PERÍODO!',
    subtitle: 'TURMA COMPLETA REUNIDA NO CAMPUS!',
    accent: Color(0xFFFACC15),
    achievementId: '79e72daa-af8b-4a95-b558-2e3d29a1f3fe',
  ),
  4: PeriodCompletionInfo(
    period: 4,
    eyebrow: 'PROF. SILVIO · GRAFOS DOMINADOS',
    title: 'VOCÊ PASSOU DO 4º PERÍODO!',
    subtitle: 'TODOS OS PERÍODOS CONCLUÍDOS · RUMO À FORMATURA!',
    accent: Color(0xFFC084FC),
    achievementId: 'c1000004-7d3b-4e91-8a52-6c0f9e2b4d04',
  ),
};

class PeriodPassedOverlay extends StatefulWidget {
  const PeriodPassedOverlay({super.key, required this.game});

  final HubGame game;

  @override
  State<PeriodPassedOverlay> createState() => _PeriodPassedOverlayState();
}

class _PeriodPassedOverlayState extends State<PeriodPassedOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: kPeriodBannerDuration,
  );

  @override
  void initState() {
    super.initState();
    widget.game.periodBanner.addListener(_onBannerChanged);
    _controller.addListener(_onTick);
    _controller.addStatusListener(_onStatus);
    _onBannerChanged();
  }

  @override
  void dispose() {
    widget.game.periodBanner.removeListener(_onBannerChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onBannerChanged() {
    if (widget.game.periodBanner.value == null) return;
    _controller.forward(from: 0);
  }

  void _onTick() {
    // Atualiza o zoom suave na câmera do Hub (entra em 0..0.16, segura, volta em 0.84..1.0).
    final t = _controller.value;
    final zoomFactor = t < 0.16
        ? Curves.easeOutCubic.transform(t / 0.16)
        : t > 0.84
            ? 1.0 - Curves.easeInCubic.transform((t - 0.84) / 0.16)
            : 1.0;
    widget.game.setPeriodBannerZoom(zoomFactor);
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      widget.game.finishPeriodBanner();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PeriodCompletionInfo?>(
      valueListenable: widget.game.periodBanner,
      builder: (context, info, _) {
        if (info == null) return const SizedBox.shrink();
        return AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value;
            final barT = t < 0.14
                ? Curves.easeOutCubic.transform(t / 0.14)
                : t > 0.86
                    ? 1.0 - Curves.easeInCubic.transform((t - 0.86) / 0.14)
                    : 1.0;
            final titleIn = t < 0.10
                ? 0.0
                : t < 0.24
                    ? Curves.easeOutBack.transform(((t - 0.10) / 0.14).clamp(0.0, 1.0))
                    : 1.0;
            final titleOut = t > 0.84 ? 1.0 - ((t - 0.84) / 0.16).clamp(0.0, 1.0) : 1.0;
            final alpha = (titleIn.clamp(0.0, 1.0) * titleOut).clamp(0.0, 1.0);
            final lineW = t < 0.16
                ? 0.0
                : Curves.easeOutCubic.transform(((t - 0.16) / 0.20).clamp(0.0, 1.0)) * titleOut;

            return LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth;
                final h = box.maxHeight;
                final s = math.min(w / 1280, h / 720).clamp(0.55, 1.25);
                final barH = h * 0.11 * barT;

                return AbsorbPointer(
                  child: Stack(
                    children: [
                      // Vinheta escura cinematográfica
                      Positioned.fill(
                        child: IgnorePointer(
                          child: ColoredBox(
                            color: Color(0xFF040814).withValues(alpha: 0.42 * barT),
                          ),
                        ),
                      ),
                      // Barra letterbox superior
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: barH,
                        child: const ColoredBox(color: Color(0xFF03060E)),
                      ),
                      // Barra letterbox inferior
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        height: barH,
                        child: const ColoredBox(color: Color(0xFF03060E)),
                      ),
                      // Letreiro gigante central estilo boss intro
                      Center(
                        child: Opacity(
                          opacity: alpha,
                          child: Transform.scale(
                            scale: 0.72 + 0.28 * titleIn,
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 28 * s),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    info.eyebrow,
                                    textAlign: TextAlign.center,
                                    style: pixelText(math.max(10 * s, 7.5), info.accent, height: 1.4),
                                  ),
                                  SizedBox(height: 14 * s),
                                  Container(
                                    width: math.min(w * 0.72, 760 * s) * lineW,
                                    height: 3 * s,
                                    decoration: BoxDecoration(
                                      color: info.accent,
                                      boxShadow: [
                                        BoxShadow(color: info.accent.withValues(alpha: 0.75), blurRadius: 12 * s),
                                      ],
                                    ),
                                  ),
                                  SizedBox(height: 18 * s),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      info.title,
                                      textAlign: TextAlign.center,
                                      style: pixelText(
                                        math.max(26 * s, 16),
                                        Colors.white,
                                        height: 1.25,
                                      ).copyWith(
                                        shadows: [
                                          Shadow(color: const Color(0xFF03060E), offset: Offset(3 * s, 4 * s)),
                                          Shadow(color: info.accent.withValues(alpha: 0.85), blurRadius: 16 * s),
                                        ],
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: 16 * s),
                                  Text(
                                    info.subtitle,
                                    textAlign: TextAlign.center,
                                    style: pixelText(math.max(11 * s, 8), const Color(0xFFFFD54F), height: 1.5),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

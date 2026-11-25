// Cutscene cinematográfica de apresentação dos novos colegas na saída do campus
// (após conversar com o Felipe Belém e após derrotar cada boss), combinando o
// estilo do letreiro de passagem de período com os raios/brilhos de conquista.

import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../../shared/audio/ui_sounds.dart';
import '../../shared/settings/game_settings.dart';
import '../dialog/npc_dialog.dart';
import '../hub_game.dart';

/// Duração total da apresentação dos novos colegas na saída do campus.
const Duration kNpcArrivalDuration = Duration(milliseconds: 6400);

/// Fração mínima da animação antes de permitir pular.
const double kNpcArrivalSkipAfter = 0.18;

class NpcArrivalMember {
  const NpcArrivalMember({
    required this.name,
    this.portrait,
  });

  final String name;
  final String? portrait;

  String get firstName {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty ? name : parts.first;
  }
}

class NpcArrivalInfo {
  const NpcArrivalInfo({
    required this.tier,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.members,
    required this.exitWorldPos,
  });

  final int tier;
  final String eyebrow;
  final String title;
  final String subtitle;
  final Color accent;
  final List<NpcArrivalMember> members;
  final Vector2 exitWorldPos;
}

NpcArrivalInfo? buildNpcArrivalInfo(
  int tier,
  List<String> names,
  Vector2 exitWorldPos,
) {
  if (names.isEmpty) return null;
  final members = [
    for (final name in names)
      NpcArrivalMember(
        name: name,
        portrait: kNpcDialogs[name]?.portrait,
      ),
  ];
  return switch (tier) {
    0 => NpcArrivalInfo(
        tier: 0,
        eyebrow: 'PROF. FELIPE BELÉM · BEM-VINDO À PUC MINAS',
        title: 'NOVOS COLEGAS CHEGARAM!',
        subtitle: 'A TURMA DO 1º PERÍODO SE REUNIU NA SAÍDA DO CAMPUS',
        accent: const Color(0xFF38BDF8),
        members: members,
        exitWorldPos: exitWorldPos,
      ),
    1 => NpcArrivalInfo(
        tier: 1,
        eyebrow: '1º PERÍODO CONCLUÍDO · PROVA APROVADA',
        title: 'MAIS COLEGAS NO CAMPUS!',
        subtitle: 'NOVOS ALUNOS CHEGARAM JUNTOS NA SAÍDA DO CAMPUS',
        accent: const Color(0xFF4ADE80),
        members: members,
        exitWorldPos: exitWorldPos,
      ),
    2 => NpcArrivalInfo(
        tier: 2,
        eyebrow: '2º PERÍODO CONCLUÍDO · PROVA APROVADA',
        title: 'MAIS COLEGAS NO CAMPUS!',
        subtitle: 'MAIS COLEGAS SE REUNIRAM NA SAÍDA DO CAMPUS',
        accent: const Color(0xFFFACC15),
        members: members,
        exitWorldPos: exitWorldPos,
      ),
    3 => NpcArrivalInfo(
        tier: 3,
        eyebrow: '3º PERÍODO CONCLUÍDO · TURMA COMPLETA',
        title: 'TURMA COMPLETA NO CAMPUS!',
        subtitle: 'TODOS OS COLEGAS CHEGARAM PELA SAÍDA DO CAMPUS',
        accent: const Color(0xFFC084FC),
        members: members,
        exitWorldPos: exitWorldPos,
      ),
    _ => null,
  };
}

class NpcArrivalOverlay extends StatefulWidget {
  const NpcArrivalOverlay({super.key, required this.game});

  final HubGame game;

  @override
  State<NpcArrivalOverlay> createState() => _NpcArrivalOverlayState();
}

class _NpcArrivalOverlayState extends State<NpcArrivalOverlay> with TickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: kNpcArrivalDuration,
  );
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  )..repeat();

  @override
  void initState() {
    super.initState();
    widget.game.npcArrival.addListener(_onArrivalChanged);
    _controller.addListener(_onTick);
    _controller.addStatusListener(_onStatus);
    _onArrivalChanged();
  }

  @override
  void dispose() {
    widget.game.npcArrival.removeListener(_onArrivalChanged);
    _controller.dispose();
    _spin.dispose();
    super.dispose();
  }

  void _onArrivalChanged() {
    if (widget.game.npcArrival.value == null) {
      _controller.stop();
      return;
    }
    UiSounds.instance.play(UiSound.confirm);
    _controller.forward(from: 0);
  }

  void _onTick() {
    final info = widget.game.npcArrival.value;
    if (info == null) return;
    widget.game.updateNpcArrivalCamera(_controller.value, info.exitWorldPos);
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      widget.game.finishNpcArrival();
    }
  }

  void _trySkip() {
    if (_controller.value < kNpcArrivalSkipAfter) return;
    widget.game.finishNpcArrival();
  }

  double _at(double begin, double end, [Curve curve = Curves.linear]) =>
      curve.transform(((_controller.value - begin) / (end - begin)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<NpcArrivalInfo?>(
      valueListenable: widget.game.npcArrival,
      builder: (context, info, _) {
        if (info == null) return const SizedBox.shrink();
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _trySkip,
          child: AnimatedBuilder(
            animation: Listenable.merge([_controller, _spin]),
            builder: (context, _) {
              final t = _controller.value;
              final barT = t < 0.12
                  ? Curves.easeOutCubic.transform(t / 0.12)
                  : t > 0.86
                      ? 1.0 - Curves.easeInCubic.transform((t - 0.86) / 0.14)
                      : 1.0;
              final titleIn = _at(0.10, 0.24, Curves.easeOutBack);
              final titleOut = t > 0.84 ? 1.0 - ((t - 0.84) / 0.16).clamp(0.0, 1.0) : 1.0;
              final alpha = (titleIn.clamp(0.0, 1.0) * titleOut).clamp(0.0, 1.0);
              final lineW = _at(0.14, 0.30, Curves.easeOutCubic) * titleOut;
              final burst = _at(0.12, 0.28, Curves.easeOut);
              final raysOpacity = _at(0.10, 0.24) * titleOut;

              return LayoutBuilder(
                builder: (context, box) {
                  final w = box.maxWidth;
                  final h = box.maxHeight;
                  final s = math.min(w / 1280, h / 720).clamp(0.55, 1.25);
                  final barH = h * 0.08 * barT;

                  return Stack(
                    children: [
                      // Vinheta radial suave preservando a visão da saída do campus no centro
                      Positioned.fill(
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                radius: 0.95,
                                colors: [
                                  Colors.transparent,
                                  const Color(0xFF040814).withValues(alpha: 0.52 * barT),
                                ],
                              ),
                            ),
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
                      // Banner superior estilo "passou de período" + raios/brilhos de conquista
                      Positioned(
                        top: barH + 10 * s,
                        left: 18 * s,
                        right: 18 * s,
                        child: Opacity(
                          opacity: alpha,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              IgnorePointer(
                                child: SizedBox(
                                  width: math.min(w * 0.72, 560 * s),
                                  height: 150 * s,
                                  child: CustomPaint(
                                    painter: _ArrivalRaysPainter(
                                      turn: _spin.value,
                                      opacity: raysOpacity,
                                      sparkle: t,
                                      accent: info.accent,
                                    ),
                                  ),
                                ),
                              ),
                              if (burst > 0 && burst < 1)
                                IgnorePointer(
                                  child: Container(
                                    width: 110 * s * (0.6 + 1.8 * burst),
                                    height: 110 * s * (0.6 + 1.8 * burst),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: info.accent.withValues(alpha: (1 - burst) * 0.85),
                                        width: 5 * s * (1 - burst) + 1,
                                      ),
                                    ),
                                  ),
                                ),
                              Transform.scale(
                                scale: 0.78 + 0.22 * titleIn,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      info.eyebrow,
                                      textAlign: TextAlign.center,
                                      style: pixelText(math.max(9.5 * s, 7), info.accent, height: 1.35),
                                    ),
                                    SizedBox(height: 8 * s),
                                    Container(
                                      width: math.min(w * 0.68, 660 * s) * lineW,
                                      height: 3 * s,
                                      decoration: BoxDecoration(
                                        color: info.accent,
                                        boxShadow: [
                                          BoxShadow(
                                            color: info.accent.withValues(alpha: 0.8),
                                            blurRadius: 12 * s,
                                          ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(height: 10 * s),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        info.title,
                                        textAlign: TextAlign.center,
                                        style: pixelText(
                                          math.max(24 * s, 15),
                                          Colors.white,
                                          height: 1.2,
                                        ).copyWith(
                                          shadows: [
                                            Shadow(
                                              color: const Color(0xFF03060E),
                                              offset: Offset(3 * s, 4 * s),
                                            ),
                                            Shadow(
                                              color: info.accent.withValues(alpha: 0.85),
                                              blurRadius: 16 * s,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    SizedBox(height: 8 * s),
                                    Text(
                                      info.subtitle,
                                      textAlign: TextAlign.center,
                                      style: pixelText(
                                        math.max(9.5 * s, 7),
                                        const Color(0xFFFFD54F),
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Faixa inferior com retratos dos novos colegas entrando em onda
                      Positioned(
                        left: 16 * s,
                        right: 16 * s,
                        bottom: barH + 10 * s,
                        child: Opacity(
                          opacity: titleOut,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 7 * s,
                                runSpacing: 6 * s,
                                children: [
                                  for (var i = 0; i < info.members.length; i++)
                                    _MemberBadge(
                                      member: info.members[i],
                                      accent: info.accent,
                                      pop: _at(
                                        0.18 + (i * 0.028).clamp(0.0, 0.30),
                                        0.32 + (i * 0.028).clamp(0.0, 0.30),
                                        Curves.easeOutBack,
                                      ),
                                      s: s,
                                    ),
                                ],
                              ),
                              if (t >= kNpcArrivalSkipAfter) ...[
                                SizedBox(height: 8 * s),
                                Text(
                                  GameSettings.instance.touchControlsVisible
                                      ? 'TOQUE NA TELA PARA PULAR'
                                      : 'ESPAÇO / ESC PULAR',
                                  style: pixelText(math.max(8 * s, 6.5), const Color(0xFFCBD5E1)),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}

class _MemberBadge extends StatelessWidget {
  const _MemberBadge({
    required this.member,
    required this.accent,
    required this.pop,
    required this.s,
  });

  final NpcArrivalMember member;
  final Color accent;
  final double pop;
  final double s;

  @override
  Widget build(BuildContext context) {
    final p = pop.clamp(0.0, 1.0);
    if (p <= 0) return const SizedBox.shrink();
    final avatarSize = math.max(30 * s, 22.0);
    return Opacity(
      opacity: p,
      child: Transform.translate(
        offset: Offset(0, 14 * s * (1 - p)),
        child: Transform.scale(
          scale: 0.75 + 0.25 * p,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 6 * s, vertical: 4 * s),
            decoration: BoxDecoration(
              color: const Color(0xDD0A1426),
              border: Border.all(color: accent.withValues(alpha: 0.9), width: 1.5),
              boxShadow: const [
                BoxShadow(color: Color(0x99000000), offset: Offset(0, 2)),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (member.portrait != null) ...[
                  Container(
                    width: avatarSize,
                    height: avatarSize,
                    decoration: BoxDecoration(
                      color: const Color(0xFF13223D),
                      border: Border.all(color: const Color(0xFFFFD54F), width: 1),
                    ),
                    clipBehavior: Clip.hardEdge,
                    child: Image.asset(
                      member.portrait!,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      filterQuality: FilterQuality.none,
                      errorBuilder: (_, _, _) => Center(
                        child: Text(
                          member.firstName.isNotEmpty ? member.firstName[0].toUpperCase() : '?',
                          style: pixelText(math.max(9 * s, 7), accent),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 5 * s),
                ],
                Text(
                  member.firstName.toUpperCase(),
                  style: pixelText(math.max(7.5 * s, 6), Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Raios giratórios e estrelas em pixel art (inspirado no banner de conquista).
class _ArrivalRaysPainter extends CustomPainter {
  const _ArrivalRaysPainter({
    required this.turn,
    required this.opacity,
    required this.sparkle,
    required this.accent,
  });

  final double turn;
  final double opacity;
  final double sparkle;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final center = size.center(Offset.zero);
    final radius = size.width * 0.45;

    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          accent.withValues(alpha: 0.34 * opacity),
          const Color(0xFFFFD54F).withValues(alpha: 0.14 * opacity),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, glow);

    final rayPaint = Paint()..color = accent.withValues(alpha: 0.18 * opacity);
    const rays = 12;
    for (var i = 0; i < rays; i++) {
      final a = (i / rays + turn) * math.pi * 2;
      final spread = 0.08;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(center.dx + math.cos(a - spread) * radius, center.dy + math.sin(a - spread) * radius * 0.55)
        ..lineTo(center.dx + math.cos(a + spread) * radius, center.dy + math.sin(a + spread) * radius * 0.55)
        ..close();
      canvas.drawPath(path, rayPaint);
    }

    final starPaint = Paint()..color = const Color(0xFFFFD54F).withValues(alpha: 0.85 * opacity);
    for (var i = 0; i < 10; i++) {
      final a = i * 0.628 + turn * 2.2;
      final dist = radius * (0.45 + 0.42 * ((i * 37 % 10) / 10));
      final pulse = 0.5 + 0.5 * math.sin(sparkle * 18 + i * 1.7);
      final p = Offset(center.dx + math.cos(a) * dist, center.dy + math.sin(a) * dist * 0.48);
      final sz = 2.0 + 3.0 * pulse;
      canvas.drawRect(Rect.fromCenter(center: p, width: sz * 2.2, height: sz * 0.7), starPaint);
      canvas.drawRect(Rect.fromCenter(center: p, width: sz * 0.7, height: sz * 2.2), starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ArrivalRaysPainter old) =>
      old.turn != turn || old.opacity != opacity || old.sparkle != sparkle || old.accent != accent;
}

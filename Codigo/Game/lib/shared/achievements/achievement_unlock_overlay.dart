// Animação de conquista desbloqueada, mostrada por cima da fase quando o
// jogador a conclui pela primeira vez.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../audio/ui_sounds.dart';
import '../database/conquista_repository.dart';
import '../settings/game_settings.dart';
import '../settings/key_labels.dart';
import 'achievement_icon.dart';

/// Espera antes de entrar, para o card de vitória da fase aparecer primeiro.
const Duration kAchievementUnlockDelay = Duration(milliseconds: 1000);
const Duration kAchievementUnlockDuration = Duration(milliseconds: 6500);

const Color _kViolet = Color(0xFFB45CFF);

class AchievementUnlockOverlay extends StatelessWidget {
  const AchievementUnlockOverlay({super.key, required this.unlocked});

  /// Conquista a mostrar (`PhaseGame.unlockedAchievement`); volta a null
  /// quando a animação termina.
  final ValueNotifier<Conquista?> unlocked;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Conquista?>(
      valueListenable: unlocked,
      builder: (context, conquista, _) => conquista == null
          ? const SizedBox.shrink()
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (unlocked.value == conquista) unlocked.value = null;
              },
              child: _UnlockBanner(
                key: ObjectKey(conquista),
                conquista: conquista,
                onDone: () {
                  if (unlocked.value == conquista) unlocked.value = null;
                },
              ),
            ),
    );
  }
}

class _UnlockBanner extends StatefulWidget {
  const _UnlockBanner({super.key, required this.conquista, required this.onDone});

  final Conquista conquista;
  final VoidCallback onDone;

  @override
  State<_UnlockBanner> createState() => _UnlockBannerState();
}

class _UnlockBannerState extends State<_UnlockBanner> with TickerProviderStateMixin {
  late final AnimationController _show = AnimationController(vsync: this, duration: kAchievementUnlockDuration)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onDone();
    });
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 9))
    ..repeat();
  Timer? _start;

  @override
  void initState() {
    super.initState();
    _start = Timer(kAchievementUnlockDelay, () {
      UiSounds.instance.play(UiSound.confirm);
      _show.forward();
    });
  }

  @override
  void dispose() {
    _start?.cancel();
    _show.dispose();
    _spin.dispose();
    super.dispose();
  }

  /// Progresso de [_show] dentro de [begin, end], com [curve].
  double _at(double begin, double end, [Curve curve = Curves.linear]) =>
      curve.transform(((_show.value - begin) / (end - begin)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final s = math.min(box.maxWidth / 1280, box.maxHeight / 720);
        final iconSize = math.max(220 * s, 120.0);
        return AnimatedBuilder(
          animation: Listenable.merge([_show, _spin]),
          builder: (context, _) {
            if (_show.value == 0) return const SizedBox.shrink();
            final fade = 1 - _at(0.9, 1, Curves.easeIn);
            final pop = _at(0.03, 0.26, Curves.elasticOut);
            final burst = _at(0.04, 0.16, Curves.easeOut);
            final text = _at(0.16, 0.28, Curves.easeOutCubic);
            final shine = _at(0.3, 0.46, Curves.easeInOut);
            return Opacity(
              opacity: fade,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Opacity(
                      opacity: _at(0, 0.06),
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(radius: 0.9, colors: [Color(0x99120A2A), Color(0xE6050B18)]),
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform.translate(
                          offset: Offset(0, -30 * s * (1 - _at(0, 0.08, Curves.easeOutBack))),
                          child: Opacity(
                            opacity: _at(0, 0.08),
                            child: Text(
                              'CONQUISTA DESBLOQUEADA',
                              style: pixelText(math.max(20 * s, 12), SettingsColors.accent),
                            ),
                          ),
                        ),
                        SizedBox(height: 18 * s),
                        SizedBox.square(
                          dimension: iconSize * 1.9,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CustomPaint(
                                size: Size.square(iconSize * 1.9),
                                painter: _RaysPainter(
                                  turn: _spin.value,
                                  opacity: _at(0.08, 0.22) * (1 - _at(0.8, 0.95)),
                                  sparkle: _show.value,
                                ),
                              ),
                              if (burst > 0 && burst < 1)
                                Container(
                                  width: iconSize * (0.6 + 1.2 * burst),
                                  height: iconSize * (0.6 + 1.2 * burst),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 1 - burst),
                                      width: 6 * s * (1 - burst) + 1,
                                    ),
                                  ),
                                ),
                              Opacity(
                                opacity: _at(0.03, 0.07),
                                child: Transform.scale(
                                  scale: 0.2 + 0.8 * pop,
                                  child: _ShinyIcon(conquista: widget.conquista, size: iconSize, shine: shine),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 10 * s),
                        Transform.translate(
                          offset: Offset(0, 20 * s * (1 - text)),
                          child: Opacity(opacity: text, child: _caption(s)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _caption(double s) {
    final conquista = widget.conquista;
    final key = keyLabel(GameSettings.instance.keysFor(GameAction.interact).firstOrNull);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: math.max(720 * s, 280)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            conquista.nome.toUpperCase(),
            textAlign: TextAlign.center,
            style: pixelText(math.max(26 * s, 14), SettingsColors.text),
          ),
          if (conquista.descricao case final descricao?) ...[
            SizedBox(height: 14 * s),
            Text(
              descricao.toUpperCase(),
              textAlign: TextAlign.center,
              style: pixelText(math.max(11 * s, 8), SettingsColors.muted, height: 1.6),
            ),
          ],
          SizedBox(height: 22 * s),
          Text(
            GameSettings.instance.touchControlsVisible
                ? 'TOQUE NA TELA PARA CONTINUAR'
                : '$key CONTINUAR',
            style: pixelText(math.max(9 * s, 7), SettingsColors.muted),
          ),
        ],
      ),
    );
  }
}

/// Ícone com uma faixa de luz que passa por cima.
class _ShinyIcon extends StatelessWidget {
  const _ShinyIcon({required this.conquista, required this.size, required this.shine});

  final Conquista conquista;
  final double size;
  final double shine;

  @override
  Widget build(BuildContext context) {
    final icon = AchievementIcon(conquista: conquista, size: size);
    return shine <= 0 || shine >= 1
        ? icon
        : ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (rect) {
              final x = -0.6 + 2.2 * shine;
              return LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.transparent, Colors.white.withValues(alpha: 0.75), Colors.transparent],
                stops: [(x - 0.15).clamp(0.0, 1.0), x.clamp(0.0, 1.0), (x + 0.15).clamp(0.0, 1.0)],
              ).createShader(rect);
            },
            child: icon,
          );
  }
}

/// Brilho e raios girando atrás do ícone, e estrelinhas piscando em volta.
class _RaysPainter extends CustomPainter {
  _RaysPainter({required this.turn, required this.opacity, required this.sparkle});

  final double turn;
  final double opacity;
  final double sparkle;

  static const int _rays = 14;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final rays = Paint()
      ..shader = RadialGradient(
        colors: [
          _kViolet.withValues(alpha: 0.55 * opacity),
          SettingsColors.accent.withValues(alpha: 0.2 * opacity),
          Colors.transparent,
        ],
        stops: const [0.2, 0.6, 1],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    const half = math.pi / _rays / 2.4;
    for (var i = 0; i < _rays; i++) {
      final a = turn * 2 * math.pi + i * 2 * math.pi / _rays;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + r * math.cos(a - half), c.dy + r * math.sin(a - half))
        ..lineTo(c.dx + r * math.cos(a + half), c.dy + r * math.sin(a + half))
        ..close();
      canvas.drawPath(path, rays);
    }
    canvas.drawCircle(
      c,
      r * 0.6,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _kViolet.withValues(alpha: 0.7 * opacity),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r * 0.6)),
    );

    final star = Paint()..isAntiAlias = false;
    for (var i = 0; i < 10; i++) {
      final a = i * 2.39996 + 0.7;
      final d = r * (0.62 + 0.3 * ((i * 37) % 10) / 10);
      final blink = 0.5 + 0.5 * math.sin(sparkle * 60 + i * 1.7);
      final p = Offset(c.dx + d * math.cos(a), c.dy + d * math.sin(a));
      final k = r * 0.018 * (0.6 + blink);
      star.color = (i.isEven ? Colors.white : SettingsColors.accent).withValues(alpha: opacity * blink);
      canvas.drawRect(Rect.fromCenter(center: p, width: k * 2, height: k * 6), star);
      canvas.drawRect(Rect.fromCenter(center: p, width: k * 6, height: k * 2), star);
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.turn != turn || old.opacity != opacity || old.sparkle != sparkle;
}

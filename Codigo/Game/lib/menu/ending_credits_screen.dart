// Créditos finais estilo filme ao zerar o FightCodex:
// sobe o nome dos autores e um agradecimento com todos os personagens,
// toca música inédita de encerramento, apaga tudo, exibe
// "OBRIGADO POR JOGAR O FIGHTCODEX" e retorna ao menu inicial.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../hub/npc_component.dart';
import '../settings/settings_widgets.dart';
import '../shared/audio/game_audio.dart';
import '../shared/audio/menu_music.dart';
import '../sobre/sobre_data.dart';
import 'menu_screen.dart';

enum _CreditsStage { scrolling, blackout, thankYou, exitFade }

const List<(String, String)> kCreditsProfessors = [
  ('Felipe Belém', 'Professor de Fundamentos'),
  ('Ilo', 'Professor de Listas Encadeadas'),
  ('Max', 'Professor de Árvore Binária'),
  ('Silvio', 'Professor de Grafos'),
];

List<String> get kCreditsStudents => List<String>.unmodifiable(
      kNpcUnlockTier.keys.toList()..sort(),
    );

class EndingCreditsScreen extends StatefulWidget {
  const EndingCreditsScreen({
    super.key,
    this.onComplete,
    this.scrollSpeed = 62.0,
    this.blackoutDuration = const Duration(milliseconds: 950),
    this.thankYouDuration = const Duration(milliseconds: 3800),
    this.exitFadeDuration = const Duration(milliseconds: 950),
  });

  /// Callback opcional para testes; quando omitido, retorna ao [MenuScreen].
  final VoidCallback? onComplete;
  final double scrollSpeed;
  final Duration blackoutDuration;
  final Duration thankYouDuration;
  final Duration exitFadeDuration;

  @override
  State<EndingCreditsScreen> createState() => _EndingCreditsScreenState();
}

class _EndingCreditsScreenState extends State<EndingCreditsScreen>
    with SingleTickerProviderStateMixin {
  static const String _musicFile = 'ending_credits_theme.wav';

  final GameAudio _audio = GameAudio(prefix: 'assets/hub/audio/');
  final GlobalKey _contentKey = GlobalKey();
  final FocusNode _focusNode = FocusNode(debugLabel: 'ending-credits');

  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  _CreditsStage _stage = _CreditsStage.scrolling;
  double _scrollOffset = 0;
  double _contentHeight = 0;
  double _viewportHeight = 720;
  double _stageElapsed = 0;
  double _starPhase = 0;
  bool _fastForward = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    MenuMusic.instance.stop(fadeOut: 0.4);
    unawaited(_startMusic());
    _ticker = createTicker(_onTick)..start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _measureContent();
      _focusNode.requestFocus();
    });
  }

  Future<void> _startMusic() async {
    if (!_audio.isEnabled) return;
    await _audio.load(sfx: const {}, streams: const [_musicFile]);
    if (!mounted || _finished) return;
    await _audio.crossfadeMusic(_musicFile, volume: 0.58, fadeIn: 1.5);
  }

  void _measureContent() {
    final box = _contentKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      _contentHeight = box.size.height;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _focusNode.dispose();
    _audio.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? 0.0
        : (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    if (dt <= 0 || _finished) return;

    _starPhase += dt;

    switch (_stage) {
      case _CreditsStage.scrolling:
        if (_contentHeight <= 0) _measureContent();
        final speed = widget.scrollSpeed * (_fastForward ? 2.8 : 1.0);
        _scrollOffset += speed * dt;
        final totalTravel = _viewportHeight + _contentHeight + 80;
        if (_contentHeight > 0 && _scrollOffset >= totalTravel) {
          _enterStage(_CreditsStage.blackout);
        }
      case _CreditsStage.blackout:
        _stageElapsed += dt;
        if (_stageElapsed >= widget.blackoutDuration.inMilliseconds / 1000) {
          _enterStage(_CreditsStage.thankYou);
        }
      case _CreditsStage.thankYou:
        _stageElapsed += dt;
        if (_stageElapsed >= widget.thankYouDuration.inMilliseconds / 1000) {
          _audio.stopMusic(fadeOut: 1.0);
          _enterStage(_CreditsStage.exitFade);
        }
      case _CreditsStage.exitFade:
        _stageElapsed += dt;
        if (_stageElapsed >= widget.exitFadeDuration.inMilliseconds / 1000) {
          _finishAndExit();
        }
    }

    if (mounted) setState(() {});
  }

  void _enterStage(_CreditsStage next) {
    _stage = next;
    _stageElapsed = 0;
  }

  void _skipToThankYou() {
    if (_stage == _CreditsStage.scrolling) {
      _enterStage(_CreditsStage.blackout);
      if (mounted) setState(() {});
    }
  }

  void _finishAndExit() {
    if (_finished) return;
    _finished = true;
    _ticker.stop();
    _audio.stopMusic(fadeOut: 0.3);
    final onComplete = widget.onComplete;
    if (onComplete != null) {
      onComplete();
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const MenuScreen()),
      (_) => false,
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.arrowDown) {
      if (event is KeyDownEvent) {
        _fastForward = true;
      } else if (event is KeyUpEvent) {
        _fastForward = false;
      }
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.enter)) {
      _skipToThankYou();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _onKey,
        child: LayoutBuilder(
          builder: (context, constraints) {
            _viewportHeight = constraints.maxHeight;
            final s = math.min(
              constraints.maxWidth / 1280,
              constraints.maxHeight / 720,
            ).clamp(0.55, 1.35);

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => _fastForward = true,
              onTapUp: (_) => _fastForward = false,
              onTapCancel: () => _fastForward = false,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Fundo de cinema estrelado durante a rolagem dos créditos;
                  // apaga totalmente para preto puro ao terminar os nomes.
                  if (_stage == _CreditsStage.scrolling)
                    DecoratedBox(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0xFF040711),
                            Color(0xFF091224),
                            Color(0xFF040711),
                          ],
                        ),
                      ),
                      child: CustomPaint(
                        painter: _StarfieldPainter(phase: _starPhase),
                      ),
                    )
                  else
                    const ColoredBox(color: Colors.black),

                  // Coluna de créditos rolando de baixo para cima como em um filme.
                  if (_stage == _CreditsStage.scrolling)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: _viewportHeight - _scrollOffset,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: 780 * s),
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 28 * s),
                            child: _CreditsColumn(key: _contentKey, scale: s),
                          ),
                        ),
                      ),
                    ),

                  // Vinheta superior/inferior suave na rolagem.
                  if (_stage == _CreditsStage.scrolling)
                    IgnorePointer(
                      child: Column(
                        children: [
                          Container(
                            height: 70 * s,
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.black, Colors.transparent],
                              ),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            height: 70 * s,
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [Colors.black, Colors.transparent],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Dica discreta + botão pular durante a rolagem.
                  if (_stage == _CreditsStage.scrolling)
                    Positioned(
                      right: 20,
                      bottom: 18,
                      child: SafeArea(
                        child: GestureDetector(
                          onTap: _skipToThankYou,
                          child: Container(
                            key: const Key('credits-skip'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xAA0A1426),
                              border: Border.all(
                                color: const Color(0x88FFD54F),
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              'PULAR',
                              style: pixelText(8.5, const Color(0xCCFFD54F)),
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Mensagem final após apagar tudo: "OBRIGADO POR JOGAR O FIGHTCODEX".
                  if (_stage == _CreditsStage.thankYou ||
                      _stage == _CreditsStage.exitFade)
                    Center(
                      child: Opacity(
                        opacity: _thankYouOpacity(),
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 32 * s),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'OBRIGADO POR JOGAR O',
                                textAlign: TextAlign.center,
                                style: pixelText(
                                  16 * s,
                                  const Color(0xFFEAF4FF),
                                  height: 1.8,
                                ),
                              ),
                              SizedBox(height: 14 * s),
                              Text(
                                'FIGHTCODEX',
                                textAlign: TextAlign.center,
                                style: pixelText(
                                  30 * s,
                                  const Color(0xFFFFD54F),
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  double _thankYouOpacity() {
    if (_stage == _CreditsStage.thankYou) {
      return (_stageElapsed / 1.0).clamp(0.0, 1.0);
    }
    if (_stage == _CreditsStage.exitFade) {
      final total = widget.exitFadeDuration.inMilliseconds / 1000;
      if (total <= 0) return 0;
      return (1.0 - _stageElapsed / total).clamp(0.0, 1.0);
    }
    return 0;
  }
}

class _CreditsColumn extends StatelessWidget {
  const _CreditsColumn({super.key, required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final students = kCreditsStudents;
    final sortedDevs = [...integrantes]
      ..sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'FIGHTCODEX',
          textAlign: TextAlign.center,
          style: pixelText(30 * s, const Color(0xFFFFD54F), height: 1.4),
        ),
        SizedBox(height: 10 * s),
        Text(
          'CODEX DAS ESTRUTURAS',
          textAlign: TextAlign.center,
          style: pixelText(12 * s, const Color(0xFF9CF6FF), height: 1.5),
        ),
        SizedBox(height: 56 * s),

        _SectionHeader(title: 'AUTORES & DESENVOLVIMENTO', scale: s),
        SizedBox(height: 22 * s),
        for (final member in sortedDevs) ...[
          _CreditLine(
            name: member.nome.toUpperCase(),
            role: member.papel,
            scale: s,
          ),
          SizedBox(height: 16 * s),
        ],

        SizedBox(height: 48 * s),
        _SectionHeader(title: 'AGRADECIMENTO ESPECIAL', scale: s),
        SizedBox(height: 14 * s),
        Text(
          'A TODOS OS PERSONAGENS QUE FIZERAM PARTE DESTA JORNADA',
          textAlign: TextAlign.center,
          style: pixelText(9.5 * s, const Color(0xFFD0E2FF), height: 1.8),
        ),

        SizedBox(height: 36 * s),
        _SubHeader(title: 'PROFESSORES DA PUC MINAS', scale: s),
        SizedBox(height: 16 * s),
        for (final (name, role) in kCreditsProfessors) ...[
          _CreditLine(name: name.toUpperCase(), role: role, scale: s),
          SizedBox(height: 12 * s),
        ],

        SizedBox(height: 36 * s),
        _SubHeader(title: 'COLEGAS DO CAMPUS', scale: s),
        SizedBox(height: 16 * s),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 28 * s,
          runSpacing: 14 * s,
          children: [
            for (final student in students)
              Text(
                student.toUpperCase(),
                textAlign: TextAlign.center,
                style: pixelText(11 * s, const Color(0xFFF4F8FF), height: 1.4),
              ),
          ],
        ),

        SizedBox(height: 54 * s),
        _SectionHeader(title: 'REALIZAÇÃO', scale: s),
        SizedBox(height: 16 * s),
        Text(
          'PUC MINAS • CORAÇÃO EUCARÍSTICO\nTRABALHO INTERDISCIPLINAR IV',
          textAlign: TextAlign.center,
          style: pixelText(10 * s, const Color(0xFFBBD0F0), height: 2.0),
        ),
        SizedBox(height: 40 * s),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.scale});

  final String title;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: pixelText(14 * scale, const Color(0xFFFFD54F), height: 1.5),
        ),
        SizedBox(height: 8 * scale),
        Container(
          width: 180 * scale,
          height: 2,
          color: const Color(0x88FFD54F),
        ),
      ],
    );
  }
}

class _SubHeader extends StatelessWidget {
  const _SubHeader({required this.title, required this.scale});

  final String title;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      textAlign: TextAlign.center,
      style: pixelText(11.5 * scale, const Color(0xFF9CF6FF), height: 1.5),
    );
  }
}

class _CreditLine extends StatelessWidget {
  const _CreditLine({
    required this.name,
    required this.role,
    required this.scale,
  });

  final String name;
  final String role;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          name,
          textAlign: TextAlign.center,
          style: pixelText(12.5 * scale, const Color(0xFFFFFFFF), height: 1.4),
        ),
        SizedBox(height: 4 * scale),
        Text(
          role.toUpperCase(),
          textAlign: TextAlign.center,
          style: pixelText(8.5 * scale, const Color(0xFFAEC4E8), height: 1.4),
        ),
      ],
    );
  }
}

class _StarfieldPainter extends CustomPainter {
  const _StarfieldPainter({required this.phase});

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = false;
    for (var i = 0; i < 42; i++) {
      final seed = i * 97 + 13;
      final x = ((seed * 137) % 1000) / 1000.0 * size.width;
      final y = (((seed * 263) % 1000) / 1000.0 * size.height - phase * (6 + (i % 5) * 2)) %
          size.height;
      final twinkle = 0.25 + 0.55 * (0.5 + 0.5 * math.sin(phase * 1.8 + i));
      paint.color = (i % 4 == 0
              ? const Color(0xFFFFD54F)
              : const Color(0xFF9CF6FF))
          .withValues(alpha: twinkle);
      final s = i % 5 == 0 ? 3.0 : 2.0;
      canvas.drawRect(Rect.fromLTWH(x, y < 0 ? y + size.height : y, s, s), paint);
    }
  }

  @override
  bool shouldRepaint(_StarfieldPainter old) => old.phase != phase;
}

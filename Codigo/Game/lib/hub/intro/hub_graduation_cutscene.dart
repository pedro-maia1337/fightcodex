// Cutscene final de formatura no Teatro da PUC ao zerar o FightCodex:
// o personagem escolhido recebe o diploma, todos os professores parabenizam
// e, ao concluir, o jogo retorna ao menu inicial.

import 'dart:math' as math;

import 'package:flame/cache.dart' show Images;
import 'package:flame/components.dart' show Vector2;
import 'package:flame/widgets.dart';
import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../../shared/audio/ui_sounds.dart';
import '../../shared/player/playable_character.dart';
import '../../shared/settings/game_settings.dart';
import '../dialog/speech_widgets.dart';
import '../dialog/typewriter.dart';
import '../hub_game.dart';

enum GraduationStageMode {
  soloArrival,
  professorCongrats,
  diplomaAward,
  allProfessorsFinale,
}

class GraduationSlide {
  const GraduationSlide({
    required this.mode,
    required this.speaker,
    required this.role,
    required this.text,
    this.professorPortrait,
    this.showDiploma = false,
  });

  final GraduationStageMode mode;
  final String speaker;
  final String role;
  final String text;
  final String? professorPortrait;
  final bool showDiploma;
}

const List<String> _kAllProfessorPortraits = [
  'assets/hub/npcs/felipe_belem/felipe_belem_portrait.png',
  'assets/hub/npcs/ilo/ilo_portrait.png',
  'assets/hub/npcs/max/max_portrait.png',
  'assets/hub/npcs/silvio/silvio_portrait.png',
];

List<GraduationSlide> buildGraduationSlides(PlayableCharacter character) {
  final firstName = character.name.split(' ').first;
  return [
    GraduationSlide(
      mode: GraduationStageMode.soloArrival,
      speaker: 'NARRADOR',
      role: 'TEATRO DA PUC MINAS',
      text:
          'As luzes do Teatro da PUC Minas se acendem. Depois de vencer todas as matérias e '
          'derrotar todos os chefes do campus, chegou o grande dia da formatura de $firstName!',
    ),
    GraduationSlide(
      mode: GraduationStageMode.professorCongrats,
      speaker: 'FELIPE BELÉM',
      role: 'PROFESSOR DE FUNDAMENTOS',
      professorPortrait: 'assets/hub/npcs/felipe_belem/felipe_belem_portrait.png',
      text:
          'Parabéns, $firstName! Você dominou a lógica e os fundamentos desde o primeiro dia. '
          'É uma honra ver você no palco do teatro se formando!',
    ),
    GraduationSlide(
      mode: GraduationStageMode.professorCongrats,
      speaker: 'ILO',
      role: 'PROFESSOR DE LISTAS',
      professorPortrait: 'assets/hub/npcs/ilo/ilo_portrait.png',
      text:
          'Nenhum ponteiro perdido, nenhum nó fora do lugar! Você venceu o Vagoneiro e '
          'mostrou que está pronto para qualquer desafio. Parabéns!',
    ),
    GraduationSlide(
      mode: GraduationStageMode.professorCongrats,
      speaker: 'MAX',
      role: 'PROFESSOR DE AEDS II',
      professorPortrait: 'assets/hub/npcs/max/max_portrait.png',
      text:
          'Você equilibrou até a Árvore Binária mais difícil do laboratório! '
          'Tenho muito orgulho da sua jornada aqui na PUC, $firstName!',
    ),
    GraduationSlide(
      mode: GraduationStageMode.diplomaAward,
      speaker: 'SILVIO',
      role: 'PROFESSOR DE GRAFOS',
      professorPortrait: 'assets/hub/npcs/silvio/silvio_portrait.png',
      showDiploma: true,
      text:
          'E por fim, você traçou o menor caminho até a vitória nos Grafos! '
          'Em nome de toda a faculdade, receba o seu diploma de Ciência da Computação!',
    ),
    GraduationSlide(
      mode: GraduationStageMode.allProfessorsFinale,
      speaker: 'PROFESSORES DA PUC',
      role: 'FORMATURA CONCLUÍDA',
      showDiploma: true,
      text:
          'PARABÉNS, ${firstName.toUpperCase()}! VOCÊ SE FORMOU E TERMINOU O FIGHTCODEX! '
          'Obrigado por jogar — o campus da PUC Minas sempre será sua casa!',
    ),
  ];
}

class HubGraduationController extends ChangeNotifier {
  HubGraduationController({
    required this.character,
    required this.onFinish,
  }) : slides = buildGraduationSlides(character) {
    _typewriter = Typewriter(slides.first.text);
  }

  final PlayableCharacter character;
  final VoidCallback onFinish;
  final List<GraduationSlide> slides;

  int _index = 0;
  late Typewriter _typewriter;
  bool _done = false;

  int get index => _index;
  GraduationSlide get current => slides[_index];
  int get visibleChars => _typewriter.visibleChars;
  bool get typing => _typewriter.typing;
  bool get isLast => _index == slides.length - 1;

  void tick(double dt) {
    if (_done) return;
    if (_typewriter.tick(dt)) notifyListeners();
  }

  void advance() {
    if (_done) return;
    if (_typewriter.typing) {
      _typewriter.skip();
      notifyListeners();
      return;
    }
    if (_index + 1 < slides.length) {
      _index++;
      _typewriter = Typewriter(current.text);
      UiSounds.instance.play(UiSound.confirm);
      notifyListeners();
      return;
    }
    finish();
  }

  void finish() {
    if (_done) return;
    _done = true;
    UiSounds.instance.play(UiSound.confirm);
    onFinish();
  }
}

class HubGraduationCutsceneOverlay extends StatelessWidget {
  const HubGraduationCutsceneOverlay({super.key, required this.game});

  final HubGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<HubGraduationController?>(
      valueListenable: game.graduationCutscene,
      builder: (context, controller, _) =>
          controller == null ? const SizedBox.shrink() : _GraduationView(controller: controller),
    );
  }
}

class _GraduationView extends StatefulWidget {
  const _GraduationView({required this.controller});

  final HubGraduationController controller;

  @override
  State<_GraduationView> createState() => _GraduationViewState();
}

class _GraduationViewState extends State<_GraduationView> with SingleTickerProviderStateMixin {
  late final AnimationController _confetti = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final slide = controller.current;

        return LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth;
            final h = box.maxHeight;
            final s = math.min(w / 1280, h / 720);
            final margin = 24 * s;
            final boxH = 192 * s;
            final barH = 40 * s;
            final portraitBottom = margin + boxH * 0.42;
            final figureH = h * 0.46;

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: controller.advance,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Palco do Teatro de Formatura em pixel art
                  Image.asset(
                    'assets/hub/items/teatro_formatura.png',
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.none,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x33050B18), Color(0x55050B18), Color(0xCC050B18)],
                      ),
                    ),
                  ),
                  // Confetes dourados e coloridos caindo no teatro
                  IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _confetti,
                      builder: (context, _) => CustomPaint(
                        painter: _ConfettiPainter(progress: _confetti.value),
                      ),
                    ),
                  ),
                  // Barra cinematográfica superior
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: barH,
                    child: Container(
                      color: const Color(0xF0030712),
                      padding: EdgeInsets.symmetric(horizontal: 24 * s),
                      child: Row(
                        children: [
                          Text(
                            'FORMATURA PUC MINAS • CIÊNCIA DA COMPUTAÇÃO',
                            style: pixelText(math.max(9.5 * s, 7), const Color(0xFFFFD54F)),
                          ),
                          const Spacer(),
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: controller.finish,
                              child: Text(
                                GameSettings.instance.touchControlsVisible
                                    ? 'MENU INICIAL >>'
                                    : 'ESC MENU INICIAL >>',
                                style: pixelText(math.max(8.5 * s, 7), SettingsColors.accent),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Personagem escolhido no palco
                  Positioned(
                    left: slide.mode == GraduationStageMode.soloArrival
                        ? (w * 0.5 - figureH * 0.36)
                        : (margin + 54 * s),
                    bottom: portraitBottom,
                    height: figureH,
                    child: _GradPlayerFigure(character: controller.character, height: figureH),
                  ),
                  // Professor individual parabenizando à direita
                  if (slide.professorPortrait != null)
                    Positioned(
                      right: margin + 54 * s,
                      bottom: portraitBottom,
                      height: figureH,
                      child: Image.asset(
                        slide.professorPortrait!,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                  // Todos os 4 professores juntos no palco no grand finale
                  if (slide.mode == GraduationStageMode.allProfessorsFinale)
                    Positioned(
                      right: margin + 24 * s,
                      bottom: portraitBottom,
                      height: figureH * 0.88,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final path in _kAllProfessorPortraits) ...[
                            Image.asset(path, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                            SizedBox(width: 4 * s),
                          ],
                        ],
                      ),
                    ),
                  // Diploma dourado em destaque no centro do palco
                  if (slide.showDiploma)
                    Positioned(
                      top: barH + 22 * s,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 20 * s, vertical: 12 * s),
                          decoration: BoxDecoration(
                            color: const Color(0xEB0A1426),
                            border: Border.all(color: const Color(0xFFFFD54F), width: 2.5 * s),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0x88FFD54F),
                                blurRadius: 18 * s,
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Image.asset(
                                'assets/hub/items/diploma.png',
                                width: 52 * s,
                                height: 52 * s,
                                filterQuality: FilterQuality.none,
                              ),
                              SizedBox(width: 14 * s),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'DIPLOMA CONQUISTADO!',
                                    style: pixelText(math.max(11 * s, 8), const Color(0xFFFFD54F)),
                                  ),
                                  SizedBox(height: 5 * s),
                                  Text(
                                    '${controller.character.name.toUpperCase()} • BACHAREL EM CC',
                                    style: pixelText(math.max(8 * s, 6.5), SettingsColors.accent),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  // Caixa de fala
                  Positioned(
                    left: margin,
                    right: margin,
                    bottom: margin,
                    height: boxH,
                    child: SpeechBox(
                      speaker: slide.speaker,
                      role: slide.role,
                      text: slide.text,
                      visibleChars: controller.visibleChars,
                      s: s,
                      onTap: controller.advance,
                      hints: SpeechHints(
                        s: s,
                        onClose: controller.finish,
                        touchCloseLabel: 'MENU',
                        touchHint: controller.typing
                            ? 'TOQUE NA TELA PARA COMPLETAR'
                            : (controller.isLast
                                ? 'TOQUE NA TELA PARA VOLTAR AO MENU'
                                : 'TOQUE NA TELA PARA CONTINUAR'),
                        labels: [
                          (
                            'CLIQUE / ENTER',
                            controller.typing
                                ? 'COMPLETAR'
                                : (controller.isLast ? 'VOLTAR AO MENU INICIAL' : 'CONTINUAR'),
                          ),
                        ],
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
  }
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({required this.progress});

  final double progress;

  static const _colors = [
    Color(0xFFFFD54F),
    Color(0xFF73EFF7),
    Color(0xFFE43B44),
    Color(0xFFA7F070),
    Color(0xFFFFFFFF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = false;
    for (var i = 0; i < 36; i++) {
      final seed = i * 73.17;
      final x = ((seed * 19.3) % size.width) + math.sin((progress * 2 * math.pi) + seed) * 18;
      final speed = 0.65 + (i % 5) * 0.14;
      final y = (((seed * 11.7) + progress * size.height * speed) % (size.height + 20)) - 10;
      paint.color = _colors[i % _colors.length].withValues(alpha: 0.85);
      canvas.drawRect(Rect.fromLTWH(x, y, 5, 5), paint);
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.progress != progress;
}

class _GradPlayerFigure extends StatelessWidget {
  const _GradPlayerFigure({required this.character, required this.height});

  final PlayableCharacter character;
  final double height;

  @override
  Widget build(BuildContext context) {
    final asset = character.portraitAsset;
    if (asset != null) {
      return Image.asset(asset, height: height, fit: BoxFit.contain, filterQuality: FilterQuality.medium);
    }
    return _HeroGradFigure(
      spritesheetDir: character.combatSpritesheetDir,
      height: height,
    );
  }
}

class _HeroGradFigure extends StatefulWidget {
  const _HeroGradFigure({
    required this.spritesheetDir,
    required this.height,
  });

  final String spritesheetDir;
  final double height;

  @override
  State<_HeroGradFigure> createState() => _HeroGradFigureState();
}

class _HeroGradFigureState extends State<_HeroGradFigure> {
  static final Images _images = Images(prefix: 'assets/');
  Sprite? _sprite;

  @override
  void initState() {
    super.initState();
    _images.load('${widget.spritesheetDir}/idle_east.png').then((img) {
      if (!mounted) return;
      setState(() {
        _sprite = Sprite(img, srcPosition: Vector2(92, 107), srcSize: Vector2(68, 93));
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final sprite = _sprite;
    if (sprite == null) return SizedBox(height: widget.height);
    return SizedBox(
      height: widget.height,
      width: widget.height * (68 / 93),
      child: SpriteWidget(
        sprite: sprite,
        paint: Paint()..filterQuality = FilterQuality.none,
      ),
    );
  }
}

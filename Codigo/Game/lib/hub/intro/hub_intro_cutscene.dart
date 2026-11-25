// Cutscene de abertura após o carregamento do Hub:
// Ato 1: Professor Felipe Belém apresenta o jogo ao personagem escolhido.
// Ato 2: Cena cinematográfica do personagem entrando no campus da PUC.

import 'dart:math' as math;

import 'package:flame/cache.dart' show Images;
import 'package:flame/components.dart' show Vector2;
import 'package:flame/widgets.dart';
import 'package:flutter/material.dart';

import '../../menu/menu_assets.dart';
import '../../settings/settings_widgets.dart';
import '../../shared/audio/ui_sounds.dart';
import '../../shared/player/playable_character.dart';
import '../../shared/settings/game_settings.dart';
import '../dialog/speech_widgets.dart';
import '../dialog/typewriter.dart';
import '../hub_game.dart';

enum IntroSceneKind { felipe_belemBriefing, campusArrival }

class IntroSlide {
  const IntroSlide({
    required this.scene,
    required this.speaker,
    required this.role,
    required this.text,
    required this.playerSpeaking,
    this.bannerTitle,
  });

  final IntroSceneKind scene;
  final String speaker;
  final String role;
  final String text;
  final bool playerSpeaking;
  final String? bannerTitle;
}

List<IntroSlide> buildIntroSlides(PlayableCharacter character, {bool? isTouch}) {
  final touch = isTouch ?? GameSettings.instance.touchControlsVisible;
  final firstName = character.name.split(' ').first;
  return [
    IntroSlide(
      scene: IntroSceneKind.felipe_belemBriefing,
      speaker: 'FELIPE BELÉM',
      role: 'PROFESSOR DE FUNDAMENTOS',
      text:
          'Bem-vindo à PUC Minas, $firstName! Eu sou o professor Felipe Belém. '
          'Aqui no FightCodex, cada matéria da Ciência da Computação ganha vida em desafios reais pelo campus.',
      playerSpeaking: false,
      bannerTitle: 'ORIENTAÇÃO DE BOAS-VINDAS',
    ),
    const IntroSlide(
      scene: IntroSceneKind.felipe_belemBriefing,
      speaker: 'FELIPE BELÉM',
      role: 'PROFESSOR DE FUNDAMENTOS',
      text:
          'Você vai assistir aulas, fazer provas e enfrentar chefes épicos: '
          'comece comigo em Fundamentos, depois siga para Listas com o Ilo, Árvores com o Max e Grafos com o Silvio!',
      playerSpeaking: false,
      bannerTitle: 'ORIENTAÇÃO DE BOAS-VINDAS',
    ),
    IntroSlide(
      scene: IntroSceneKind.felipe_belemBriefing,
      speaker: 'FELIPE BELÉM',
      role: 'PROFESSOR DE FUNDAMENTOS',
      text: touch
          ? 'Converse com os colegas pelo campus para cumprir mini-missões e ganhar moedas. '
              'Toque no botão CELULAR para acessar a loja e o mapa, e em MOCHILA para equipar espadas e poções!'
          : 'Converse com os colegas pelo campus para cumprir mini-missões e ganhar moedas. '
              'Use o celular (E) para acessar a loja e o mapa, e a mochila (I) para equipar espadas e poções!',
      playerSpeaking: false,
      bannerTitle: 'ORIENTAÇÃO DE BOAS-VINDAS',
    ),
    IntroSlide(
      scene: IntroSceneKind.campusArrival,
      speaker: 'NARRADOR',
      role: 'CAMPUS PUC MINAS',
      text:
          'Com a mochila nas costas e o celular FightCodex no bolso, '
          '$firstName atravessa os portões da faculdade sob o sol da manhã...',
      playerSpeaking: false,
      bannerTitle: 'CAMPUS PUC MINAS • PRIMEIRO DIA',
    ),
    IntroSlide(
      scene: IntroSceneKind.campusArrival,
      speaker: character.name.toUpperCase(),
      role: character.role,
      text:
          'Cheguei! Hora de explorar a faculdade, conhecer a turma e procurar o professor Felipe Belém '
          'para começar o primeiro desafio!',
      playerSpeaking: true,
      bannerTitle: 'CAMPUS PUC MINAS • PRIMEIRO DIA',
    ),
  ];
}

class HubIntroCutsceneController extends ChangeNotifier {
  HubIntroCutsceneController({
    required this.character,
    required this.onFinish,
  }) : slides = buildIntroSlides(character) {
    _typewriter = Typewriter(slides.first.text);
  }

  final PlayableCharacter character;
  final VoidCallback onFinish;
  final List<IntroSlide> slides;

  int _index = 0;
  late Typewriter _typewriter;
  bool _done = false;

  int get index => _index;
  IntroSlide get current => slides[_index];
  int get visibleChars => _typewriter.visibleChars;
  bool get typing => _typewriter.typing;
  bool get isLast => _index == slides.length - 1;

  void tick(double dt) {
    if (_done) return;
    if (_typewriter.tick(dt)) notifyListeners();
  }

  /// Avança: se ainda estiver digitando, completa a fala; senão vai para a próxima.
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
      UiSounds.instance.play(UiSound.select);
      notifyListeners();
      return;
    }
    skipAll();
  }

  void skipAll() {
    if (_done) return;
    _done = true;
    UiSounds.instance.play(UiSound.confirm);
    onFinish();
  }
}

class HubIntroCutsceneOverlay extends StatelessWidget {
  const HubIntroCutsceneOverlay({super.key, required this.game});

  final HubGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<HubIntroCutsceneController?>(
      valueListenable: game.introCutscene,
      builder: (context, controller, _) =>
          controller == null ? const SizedBox.shrink() : _IntroSceneView(controller: controller),
    );
  }
}

class _IntroSceneView extends StatefulWidget {
  const _IntroSceneView({required this.controller});

  final HubIntroCutsceneController controller;

  @override
  State<_IntroSceneView> createState() => _IntroSceneViewState();
}

class _IntroSceneViewState extends State<_IntroSceneView> with SingleTickerProviderStateMixin {
  late final AnimationController _kenBurns = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _kenBurns.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final slide = controller.current;
        final isArrival = slide.scene == IntroSceneKind.campusArrival;

        return LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth;
            final h = box.maxHeight;
            final s = math.min(w / 1280, h / 720);
            final margin = 24 * s;
            final boxH = 192 * s;
            final barH = 38 * s;
            final portraitBottom = margin + boxH * 0.42;
            final figureH = h * 0.48;

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: controller.advance,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Fundo cinematográfico da cena
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 550),
                    child: isArrival
                        ? _CampusArrivalBackdrop(key: const ValueKey('arrival'), anim: _kenBurns)
                        : const _BriefingBackdrop(key: ValueKey('briefing')),
                  ),
                  // Barras pretas cinematográficas (letterbox) no topo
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
                            slide.bannerTitle ?? '',
                            style: pixelText(math.max(9.5 * s, 7), const Color(0xFFFFD54F)),
                          ),
                          const Spacer(),
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: controller.skipAll,
                              child: Text(
                                GameSettings.instance.touchControlsVisible ? 'PULAR  >>' : 'ESC PULAR  >>',
                                style: pixelText(math.max(9 * s, 7), SettingsColors.accent),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Retrato do personagem selecionado à esquerda
                  Positioned(
                    left: isArrival ? (w * 0.5 - figureH * 0.38) : (margin + 60 * s),
                    bottom: portraitBottom,
                    height: figureH,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 260),
                      opacity: (!isArrival && !slide.playerSpeaking) ? 0.65 : 1.0,
                      child: _SelectedPlayerFigure(character: controller.character, height: figureH),
                    ),
                  ),
                  // Retrato do Professor Felipe Belém à direita durante o ato 1
                  if (!isArrival)
                    Positioned(
                      right: margin + 50 * s,
                      bottom: portraitBottom,
                      height: figureH,
                      child: Image.asset(
                        'assets/hub/npcs/felipe_belem/felipe_belem_portrait.png',
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.none,
                      ),
                    ),
                  // Caixa de diálogo estilo visual novel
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
                        onClose: controller.skipAll,
                        touchCloseLabel: 'PULAR',
                        touchHint: controller.typing
                            ? 'TOQUE NA TELA PARA COMPLETAR'
                            : (controller.isLast
                                ? 'TOQUE NA TELA PARA ENTRAR NO CAMPUS'
                                : 'TOQUE NA TELA PARA CONTINUAR'),
                        labels: [
                          ('CLIQUE / ENTER', controller.typing ? 'COMPLETAR' : (controller.isLast ? 'ENTRAR NO CAMPUS' : 'CONTINUAR')),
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

class _BriefingBackdrop extends StatelessWidget {
  const _BriefingBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final layer in MenuAssets.layers)
          Image.asset(layer, fit: BoxFit.cover, filterQuality: FilterQuality.none),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xB8050B18), Color(0xE8050B18)],
            ),
          ),
        ),
      ],
    );
  }
}

class _CampusArrivalBackdrop extends StatelessWidget {
  const _CampusArrivalBackdrop({super.key, required this.anim});

  final Animation<double> anim;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: anim,
      builder: (context, child) {
        final scale = 1.04 + 0.08 * anim.value;
        return Transform.scale(scale: scale, child: child);
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/menu/camada-1-fundo.png', fit: BoxFit.cover, filterQuality: FilterQuality.none),
          Image.asset('assets/menu/camada-2-campus.png', fit: BoxFit.cover, filterQuality: FilterQuality.none),
          Image.asset('assets/menu/camada-3-frente.png', fit: BoxFit.cover, filterQuality: FilterQuality.none),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x33050B18), Color(0x88050B18), Color(0xE0050B18)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectedPlayerFigure extends StatelessWidget {
  const _SelectedPlayerFigure({required this.character, required this.height});

  final PlayableCharacter character;
  final double height;

  @override
  Widget build(BuildContext context) {
    final asset = character.portraitAsset;
    if (asset != null) {
      return Image.asset(asset, height: height, fit: BoxFit.contain, filterQuality: FilterQuality.medium);
    }
    return _HeroCutsceneFigure(
      spritesheetDir: character.combatSpritesheetDir,
      height: height,
    );
  }
}

class _HeroCutsceneFigure extends StatefulWidget {
  const _HeroCutsceneFigure({
    required this.spritesheetDir,
    required this.height,
  });

  final String spritesheetDir;
  final double height;

  @override
  State<_HeroCutsceneFigure> createState() => _HeroCutsceneFigureState();
}

class _HeroCutsceneFigureState extends State<_HeroCutsceneFigure> {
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

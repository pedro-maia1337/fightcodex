// Os parametros locais usam portugues; os metodos herdados mantem os nomes da biblioteca.
// ignore_for_file: avoid_renaming_method_parameters

// Arena de exploracao da hash: movimento, pulo e cenario animado, sem combate.
import 'dart:math' as matematica;
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;
import 'flat_ground.dart';
import 'hash_scenery.dart';
import 'fx/camera_director.dart';
import 'fx/fx_config.dart';
import 'fx/parallax_backdrop.dart';
import 'fx/purple_waterfalls.dart';

class JogoExploracaoHash extends FlameGame with KeyboardEvents {
  JogoExploracaoHash({this.aoSair});
  
  final void Function()? aoSair;

  static const larguraArena = 1672.0;
  static const alturaArena = 941.0;
  static const alturaChao = 760.0;
  final Set<LogicalKeyboardKey> _teclas = {};
  late final SpriteAnimationComponent personagem;
  late final SpriteComponent chefe;
  late final CamadaParallax fundo;
  late final CascatasRoxas cascatas;
  late final SpriteAnimation _animacaoDireita;
  late final SpriteAnimation _animacaoEsquerda;
  double _velocidadeVertical = 0;
  int _pulos = 0;

  @override
  Future<void> onLoad() async {
    images.prefix = 'assets/phases/hash/';
    camera.viewfinder.visibleGameSize = Vector2(
      larguraArena / fatorAmpliacaoCamera,
      alturaArena / fatorAmpliacaoCamera,
    );
    camera.viewfinder.position = Vector2(larguraArena / 2, alturaArena / 2);
    camera.viewfinder.anchor = Anchor.center;
    await world.add(
      PreenchimentoCeu(camera: camera, cor: const Color(0xFF1B082D)),
    );
    fundo = await CamadaParallax.carregar(
      imagens: images,
      camera: camera,
      caminhoImagem: 'background/hash-hive-purple.png',
      fatorParallax: fatorParallaxDistante,
      baseY: alturaArena,
      referenciaX: larguraArena / 2,
      alturaDegradeSuperior: 0,
      prioridade: prioridadeCamadaDistante,
    );
    await world.add(fundo);
    cascatas = CascatasRoxas(fundo: fundo);
    await world.add(cascatas);
    await world.add(ParticulasColmeia(camera: camera));
    await world.add(ChaoPlano(larguraChao: larguraArena, topo: alturaChao));
    const escala = 110 / 230;
    final dadosAnimacao = SpriteAnimationData.sequenced(
      amount: 8,
      stepTime: 0.1,
      textureSize: Vector2.all(256),
    );
    _animacaoDireita = SpriteAnimation.fromFrameData(
      await images.load('player/East.png'),
      dadosAnimacao,
    );
    _animacaoEsquerda = SpriteAnimation.fromFrameData(
      await images.load('player/West.png'),
      dadosAnimacao,
    );
    personagem = SpriteAnimationComponent(
      animation: _animacaoDireita,
      position: Vector2(larguraArena / 2, alturaChao + 9 * escala),
      size: Vector2.all(256 * escala),
      anchor: Anchor.bottomCenter,
      priority: 2,
      playing: false,
    );
    await world.add(personagem);
    chefe = SpriteComponent(
      sprite: Sprite(await images.load('boss/hash-guardian.png')),
      position: Vector2(1190, alturaChao),
      size: Vector2(300, 200),
      anchor: Anchor.bottomCenter,
      priority: 1,
    );
    await world.add(chefe);
    await add(
      ControladorCamera(
        camera: camera,
        alvo: personagem,
        larguraMundo: larguraArena,
        alturaMundo: alturaArena,
      ),
    );
  }

  /// Evita movimento continuo quando a janela perde o foco.
  void limparTeclas() => _teclas.clear();

  @override
  KeyEventResult onKeyEvent(
    KeyEvent evento,
    Set<LogicalKeyboardKey> teclasPressionadas,
  ) {
    if (evento is KeyDownEvent &&
        evento.logicalKey == LogicalKeyboardKey.keyE &&
        aoSair != null) {
      _teclas.clear();
      aoSair!();
      return KeyEventResult.handled;
    }
    _teclas
      ..clear()
      ..addAll(teclasPressionadas);
    if (isLoaded &&
        evento is KeyDownEvent &&
        (evento.logicalKey == LogicalKeyboardKey.space ||
            evento.logicalKey == LogicalKeyboardKey.keyW ||
            evento.logicalKey == LogicalKeyboardKey.arrowUp) &&
        _pulos < 2) {
      _velocidadeVertical = -580;
      _pulos++;
    }
    return KeyEventResult.handled;
  }

  @override
  void update(double intervalo) {
    intervalo = matematica.min(intervalo, 0.05);
    super.update(intervalo);
    if (!isLoaded) return;
    final esquerda =
        _teclas.contains(LogicalKeyboardKey.keyA) ||
        _teclas.contains(LogicalKeyboardKey.arrowLeft);
    final direita =
        _teclas.contains(LogicalKeyboardKey.keyD) ||
        _teclas.contains(LogicalKeyboardKey.arrowRight);
    final direcao = (direita ? 1 : 0) - (esquerda ? 1 : 0);
    personagem.position.x = (personagem.position.x + direcao * 220 * intervalo)
        .clamp(45.0, larguraArena - 45);
    if (direcao != 0) {
      // Alterna os quadros de caminhada conforme a direcao do personagem.
      final animacao = direcao > 0 ? _animacaoDireita : _animacaoEsquerda;
      if (personagem.animation != animacao) personagem.animation = animacao;
    }
    personagem.playing = direcao != 0 && _pulos == 0;
    if (!personagem.playing) personagem.animationTicker?.reset();
    _velocidadeVertical += 1160 * intervalo;
    personagem.position.y += _velocidadeVertical * intervalo;
    const alturaRepouso = alturaChao + 9 * (110 / 230);
    if (personagem.position.y >= alturaRepouso) {
      personagem.position.y = alturaRepouso;
      _velocidadeVertical = 0;
      _pulos = 0;
    }
  }
}

// Arena de exploracao da hash: movimento, pulo e cenario animado.
import 'dart:math' as matematica;
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;
import '../../shared/fx/sprite_burst.dart';
import '../../shared/input/touch_input.dart';
import '../../shared/physics/arena_wall.dart';
import '../../shared/physics/static_platform.dart';
import '../../shared/player/player.dart';
import '../../shared/settings/game_settings.dart';
import 'flat_ground.dart';
import 'hash_scenery.dart';
import 'fx/camera_director.dart';
import 'fx/fx_config.dart';
import 'fx/parallax_backdrop.dart';
import 'fx/purple_waterfalls.dart';

class JogoExploracaoHash extends FlameGame
    with KeyboardEvents, HasCollisionDetection
    implements TouchActionTarget {
  JogoExploracaoHash({this.aoSair});
  
  final void Function()? aoSair;

  static const larguraArena = 1672.0;
  static const alturaArena = 941.0;
  static const alturaChao = 760.0;
  final Set<LogicalKeyboardKey> _teclas = {};
  late final Player personagem;
  late final SpriteComponent chefe;
  late final CamadaParallax fundo;
  late final CascatasRoxas cascatas;

  @override
  Future<void> onLoad() async {
    images.prefix = 'assets/';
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
      caminhoImagem: 'phases/hash/background/hash-hive-purple.png',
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
    final pontoInicial = Vector2(larguraArena / 2, alturaChao);
    // Mesmo personagem da fase de arvore binaria: o jogador compartilhado.
    personagem = Player(
      position: pontoInicial.clone(),
      getPressedKeys: () => _teclas,
      deathZoneY: alturaArena + 200,
      respawnPosition: pontoInicial.clone(),
      onLanded: (posicaoPes, _) => _criarPoeiraPouso(posicaoPes),
    );
    await world.add(personagem);
    await world.add(
      StaticPlatform(
        position: Vector2(0, alturaChao),
        size: Vector2(larguraArena, 60),
      ),
    );
    const espessuraParede = 80.0;
    await world.add(
      ArenaWall(
        left: -espessuraParede,
        top: 0,
        height: alturaArena,
        thickness: espessuraParede,
      ),
    );
    await world.add(
      ArenaWall(
        left: larguraArena,
        top: 0,
        height: alturaArena,
        thickness: espessuraParede,
      ),
    );
    chefe = SpriteComponent(
      sprite: Sprite(await images.load('phases/hash/boss/hash-guardian.png')),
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

  Future<void> _criarPoeiraPouso(Vector2 posicaoPes) async {
    await world.add(await SpriteBurst.dustPoof(posicaoPes));
  }

  /// Evita movimento continuo quando a janela perde o foco.
  void limparTeclas() => _teclas.clear();

  bool _interagir() {
    final sair = aoSair;
    if (sair == null) return false;
    _teclas.clear();
    sair();
    return true;
  }

  @override
  void onTouchAction(GameAction acao) {
    if (acao == GameAction.interact) _interagir();
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent evento,
    Set<LogicalKeyboardKey> teclasPressionadas,
  ) {
    if (evento is KeyDownEvent &&
        GameSettings.instance.matches(
          GameAction.interact,
          evento.logicalKey,
        ) &&
        _interagir()) {
      return KeyEventResult.handled;
    }
    _teclas
      ..clear()
      ..addAll(teclasPressionadas);
    return KeyEventResult.handled;
  }

  @override
  void update(double intervalo) {
    super.update(matematica.min(intervalo, 0.05));
  }
}

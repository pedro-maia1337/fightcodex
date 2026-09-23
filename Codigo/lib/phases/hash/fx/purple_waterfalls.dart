// Os parametros locais usam portugues; os metodos herdados mantem os nomes da biblioteca.
// ignore_for_file: avoid_renaming_method_parameters

// Cascatas animadas em oito quadros, alinhadas ao deslocamento do fundo.
import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame/sprite.dart';
import 'parallax_backdrop.dart';

class CascatasRoxas extends Component with HasGameReference<FlameGame> {
  CascatasRoxas({required this.fundo}) : super(priority: fundo.priority + 1);
  final CamadaParallax fundo;
  static const caminhoImagem = 'background/purple-waterfall-8frames.png';
  static const colunas = 4;
  static const linhas = 2;
  static const duracaoQuadro = 0.1;
  static const _quedas = <Rect>[
    Rect.fromLTWH(234, 650, 119, 166),
    Rect.fromLTWH(1348, 650, 126, 170),
    Rect.fromLTWH(97, 32, 30, 134),
    Rect.fromLTWH(488, 37, 28, 139),
    Rect.fromLTWH(1202, 67, 34, 174),
  ];
  final List<SpriteAnimationTicker> _controladoresAnimacao = [];
  final Paint _pincel = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;
  List<int> get indicesQuadros => List.unmodifiable(
    _controladoresAnimacao.map((controlador) => controlador.currentIndex),
  );

  /// Retorna a area de uma queda na copia atual do cenario.
  Rect limitesQueda(int queda, {int bloco = 0}) {
    final topo = fundo.baseY - fundo.imagemSprite.srcSize.y;
    return _quedas[queda].shift(
      Offset(
        fundo.deslocamentoHorizontal + bloco * fundo.imagemSprite.srcSize.x,
        topo,
      ),
    );
  }

  @override
  Future<void> onLoad() async {
    final imagem = await game.images.load(caminhoImagem);
    final animacao = SpriteAnimation.fromFrameData(
      imagem,
      SpriteAnimationData.sequenced(
        amount: colunas * linhas,
        amountPerRow: colunas,
        stepTime: duracaoQuadro,
        loop: true,
        textureSize: Vector2(imagem.width / colunas, imagem.height / linhas),
      ),
    );
    for (var indice = 0; indice < _quedas.length; indice++) {
      final controlador = animacao.createTicker();
      controlador.update(indice * 0.13);
      _controladoresAnimacao.add(controlador);
    }
  }

  @override
  void update(double intervalo) {
    super.update(intervalo);
    for (final controlador in _controladoresAnimacao) {
      controlador.update(intervalo);
    }
  }

  @override
  void render(Canvas telaDesenho) {
    final areaVisivel = fundo.camera.visibleWorldRect;
    final largura = fundo.imagemSprite.srcSize.x;
    final primeiroBloco =
        ((areaVisivel.left - fundo.deslocamentoHorizontal) / largura).floor();
    final ultimoBloco =
        ((areaVisivel.right - fundo.deslocamentoHorizontal) / largura).ceil();
    for (var bloco = primeiroBloco; bloco <= ultimoBloco; bloco++) {
      for (var queda = 0; queda < _quedas.length; queda++) {
        final limites = limitesQueda(queda, bloco: bloco);
        if (!limites.overlaps(areaVisivel)) continue;
        _pincel.color = Color.fromRGBO(255, 255, 255, queda < 2 ? 0.78 : 0.5);
        _controladoresAnimacao[queda].getSprite().render(
          telaDesenho,
          position: Vector2(limites.left, limites.top),
          size: Vector2(limites.width, limites.height),
          overridePaint: _pincel,
        );
      }
    }
  }
}

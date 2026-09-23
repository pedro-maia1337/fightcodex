// Os parametros locais usam portugues; os metodos herdados mantem os nomes da biblioteca.
// ignore_for_file: avoid_renaming_method_parameters

// Camadas de fundo que acompanham uma fracao do movimento da camera.
import 'dart:math' as matematica;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/cache.dart';

import 'fx_config.dart';

class PreenchimentoCeu extends Component {
  final CameraComponent camera;
  final Paint _pincel;

  PreenchimentoCeu({required this.camera, Color cor = corPreenchimentoCeu})
    : _pincel = Paint()..color = cor,
      super(priority: prioridadePreenchimentoCeu);

  @override
  void render(Canvas telaDesenho) {
    telaDesenho.drawRect(camera.visibleWorldRect.inflate(2), _pincel);
  }
}

class CamadaParallax extends Component {
  final CameraComponent camera;
  final Sprite imagemSprite;
  final double fatorParallax;
  final double baseY;
  final double referenciaX;
  final double alturaDegradeSuperior;

  final Paint _pincel = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;

  CamadaParallax({
    required this.camera,
    required this.imagemSprite,
    required this.fatorParallax,
    required this.baseY,
    required this.referenciaX,
    required this.alturaDegradeSuperior,
    required int prioridade,
  }) : super(priority: prioridade);
  static Future<CamadaParallax> carregar({
    required Images imagens,
    required CameraComponent camera,
    required String caminhoImagem,
    required double fatorParallax,
    required double baseY,
    required double referenciaX,
    required double alturaDegradeSuperior,
    required int prioridade,
  }) async {
    final imagem = await imagens.load(caminhoImagem);
    return CamadaParallax(
      camera: camera,
      imagemSprite: Sprite(imagem),
      fatorParallax: fatorParallax,
      baseY: baseY,
      referenciaX: referenciaX,
      alturaDegradeSuperior: alturaDegradeSuperior,
      prioridade: prioridade,
    );
  }

  /// Compensa a camera para dar profundidade ao cenario.
  double get deslocamentoHorizontal =>
      (1 - fatorParallax) * (camera.viewfinder.position.x - referenciaX);

  @override
  void render(Canvas telaDesenho) {
    final areaVisivel = camera.visibleWorldRect;
    final larguraBloco = imagemSprite.srcSize.x;
    final alturaBloco = imagemSprite.srcSize.y;
    if (larguraBloco <= 0) {
      return;
    }

    final deslocamento = deslocamentoHorizontal;
    final topo = baseY - alturaBloco;

    final primeiroIndice = ((areaVisivel.left - deslocamento) / larguraBloco)
        .floor();
    final ultimoIndice = ((areaVisivel.right - deslocamento) / larguraBloco)
        .ceil();

    final tamanho = Vector2(larguraBloco, alturaBloco);
    for (var indice = primeiroIndice; indice <= ultimoIndice; indice++) {
      imagemSprite.render(
        telaDesenho,
        position: Vector2(deslocamento + indice * larguraBloco, topo),
        size: tamanho,
        overridePaint: _pincel,
        bleed: 0.5,
      );
    }

    _desenharDegradeSuperior(telaDesenho, areaVisivel, topo);
  }

  void _desenharDegradeSuperior(
    Canvas telaDesenho,
    Rect areaVisivel,
    double topo,
  ) {
    if (alturaDegradeSuperior <= 0 || topo >= areaVisivel.bottom) {
      return;
    }
    final topoDegrade = topo - 2;
    final retanguloDegrade = Rect.fromLTRB(
      areaVisivel.left - 2,
      topoDegrade,
      areaVisivel.right + 2,
      topo + alturaDegradeSuperior,
    );
    if (!retanguloDegrade.overlaps(areaVisivel)) {
      return;
    }
    telaDesenho.drawRect(
      retanguloDegrade,
      Paint()
        ..shader = Gradient.linear(
          Offset(retanguloDegrade.left, retanguloDegrade.top),
          Offset(retanguloDegrade.left, retanguloDegrade.bottom),
          const <Color>[corPreenchimentoCeu, Color(0x00988C98)],
        ),
    );
  }
}

class Vinheta extends Component {
  final CameraComponent camera;

  Vinheta({required this.camera}) : super(priority: prioridadeVinheta);

  Rect? _retanguloArmazenado;
  Paint? _pincelArmazenado;

  @override
  void render(Canvas telaDesenho) {
    final tamanho = camera.viewport.size;
    if (tamanho.x <= 0 || tamanho.y <= 0) {
      return;
    }
    final retangulo = Rect.fromLTWH(0, 0, tamanho.x, tamanho.y);
    if (_retanguloArmazenado != retangulo || _pincelArmazenado == null) {
      _retanguloArmazenado = retangulo;
      final meiaLargura = retangulo.width / 2;
      final meiaAltura = retangulo.height / 2;
      _pincelArmazenado = Paint()
        ..shader = Gradient.radial(
          retangulo.center,
          matematica.sqrt(meiaLargura * meiaLargura + meiaAltura * meiaAltura),
          <Color>[
            const Color(0x00000000),
            const Color(0x00000000),
            const Color.fromRGBO(0, 0, 0, opacidadeCantosVinheta),
          ],
          const <double>[0, inicioInternoVinheta, 1],
        );
    }

    telaDesenho.drawRect(retangulo, _pincelArmazenado!);
  }
}

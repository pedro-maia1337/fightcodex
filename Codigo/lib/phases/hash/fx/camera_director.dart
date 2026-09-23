// Os parametros locais usam portugues; os metodos herdados mantem os nomes da biblioteca.
// ignore_for_file: avoid_renaming_method_parameters

// Acompanhamento suave da camera, limitado a arena, com suporte a tremor.
import 'dart:math' as matematica;

import 'package:flame/components.dart';

import 'fx_config.dart';

class ControladorCamera extends Component {
  final CameraComponent camera;
  final PositionComponent alvo;
  final double larguraMundo;
  final double alturaMundo;

  final matematica.Random _aleatorio = matematica.Random();
  late Vector2 _posicaoSuavizada;
  bool _inicializado = false;

  double _tempoRestanteTremor = 0;
  double _duracaoTremor = 0;
  double _amplitudeTremor = 0;

  ControladorCamera({
    required this.camera,
    required this.alvo,
    required this.larguraMundo,
    required this.alturaMundo,
  });

  /// Aplica um tremor que diminui ate retornar a posicao suavizada.
  void tremer({
    double amplitude = amplitudeTremorQuedaVagao,
    double duracao = duracaoTremorQuedaVagao,
  }) {
    if (amplitude <= _amplitudeTremor && _tempoRestanteTremor > 0) {
      _tempoRestanteTremor = matematica.max(_tempoRestanteTremor, duracao);
      return;
    }
    _amplitudeTremor = amplitude;
    _duracaoTremor = duracao;
    _tempoRestanteTremor = duracao;
  }

  @override
  void update(double intervalo) {
    super.update(intervalo);

    final posicaoDesejada = _alvoLimitado();

    if (!_inicializado) {
      _posicaoSuavizada = posicaoDesejada.clone();
      _inicializado = true;
    } else {
      // Suavizacao exponencial independente da taxa de quadros.
      final fator =
          1 - matematica.exp(-intensidadeAcompanhamentoCamera * intervalo);
      _posicaoSuavizada += (posicaoDesejada - _posicaoSuavizada) * fator;
    }

    var deslocamentoX = 0.0;
    var deslocamentoY = 0.0;
    if (_tempoRestanteTremor > 0) {
      _tempoRestanteTremor = matematica.max(
        0,
        _tempoRestanteTremor - intervalo,
      );
      final reducao = _duracaoTremor <= 0
          ? 0.0
          : _tempoRestanteTremor / _duracaoTremor;
      final intensidade = _amplitudeTremor * reducao;
      deslocamentoX = (_aleatorio.nextDouble() * 2 - 1) * intensidade;
      deslocamentoY = (_aleatorio.nextDouble() * 2 - 1) * intensidade;
      if (_tempoRestanteTremor == 0) {
        _amplitudeTremor = 0;
      }
    }

    camera.viewfinder.position = Vector2(
      _posicaoSuavizada.x + deslocamentoX,
      _posicaoSuavizada.y + deslocamentoY,
    );
  }

  /// Mantem a camera dentro da arena e evita acompanhar os pulos na vertical.
  Vector2 _alvoLimitado() {
    final areaVisivel = camera.visibleWorldRect;
    final metadeLargura = areaVisivel.width / 2;
    final metadeAltura = areaVisivel.height / 2;

    return Vector2(
      _limitarEixo(alvo.position.x, metadeLargura, larguraMundo),
      _limitarEixo(alturaMundo - metadeAltura, metadeAltura, alturaMundo),
    );
  }

  static double _limitarEixo(double centro, double metade, double extensao) {
    if (metade * 2 >= extensao) {
      return extensao / 2;
    }
    return centro.clamp(metade, extensao - metade);
  }
}

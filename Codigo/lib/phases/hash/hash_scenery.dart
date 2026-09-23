// Os parametros locais usam portugues; os metodos herdados mantem os nomes da biblioteca.
// ignore_for_file: avoid_renaming_method_parameters

// Particulas roxas e azuis que flutuam sobre a colmeia.
import 'dart:math' as matematica;
import 'dart:ui';
import 'package:flame/components.dart';

class ParticulasColmeia extends Component {
  ParticulasColmeia({required this.camera}) : super(priority: -5);
  final CameraComponent camera;
  double _tempo = 0;
  @override
  void update(double intervalo) {
    super.update(intervalo);
    _tempo += intervalo;
  }

  @override
  void render(Canvas telaDesenho) {
    final retangulo = camera.visibleWorldRect;
    for (var indice = 0; indice < 35; indice++) {
      final x =
          ((indice * 173.0 + _tempo * 6) % 1800) -
          camera.viewfinder.position.x * 0.12;
      final y =
          130 + (indice * 97.0) % 650 + matematica.sin(_tempo + indice) * 12;
      if (!retangulo.inflate(30).contains(Offset(x, y))) continue;
      telaDesenho.drawRect(
        Rect.fromLTWH(x, y, indice % 3 == 0 ? 4 : 2, 2),
        Paint()
          ..color =
              (indice % 4 == 0
                      ? const Color(0xFF78EDFF)
                      : const Color(0xFFD587FF))
                  .withValues(
                    alpha: 0.35 + 0.2 * matematica.sin(_tempo * 1.5 + indice),
                  ),
      );
    }
  }
}

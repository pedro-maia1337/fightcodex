// Os parametros locais usam portugues; os metodos herdados mantem os nomes da biblioteca.
// ignore_for_file: avoid_renaming_method_parameters

// Chao permanente da arena, desenhado com pedras hexagonais e cristais.
import 'dart:ui';
import 'dart:math' as matematica;
import 'package:flame/components.dart';

class ChaoPlano extends PositionComponent {
  ChaoPlano({required this.larguraChao, required double topo})
    : super(position: Vector2(larguraChao / 2, topo));
  final double larguraChao;
  Picture? _superficie;

  @override
  void render(Canvas telaDesenho) {
    // Reutiliza o desenho para nao reconstruir as pedras a cada quadro.
    _superficie ??= _desenharSuperficie();
    telaDesenho.drawPicture(_superficie!);
  }

  Picture _desenharSuperficie() {
    final gravador = PictureRecorder();
    final telaDesenho = Canvas(gravador);
    final esquerda = -larguraChao / 2;
    final direita = larguraChao / 2;
    telaDesenho.clipRect(Rect.fromLTWH(esquerda, 0, larguraChao, 220));
    telaDesenho.drawRect(
      Rect.fromLTWH(esquerda, 0, larguraChao, 220),
      Paint()
        ..shader = Gradient.linear(
          const Offset(0, 0),
          const Offset(0, 220),
          const [Color(0xFF533162), Color(0xFF291832), Color(0xFF100B1B)],
          const [0, 0.45, 1],
        ),
    );
    // Desenha as celulas hexagonais e seus detalhes de iluminacao.
    const raio = 27.0;
    final passoY = matematica.sqrt(3) * raio;
    for (var coluna = 0; coluna * raio * 1.5 < larguraChao + 80; coluna++) {
      for (var linha = 0; linha < 5; linha++) {
        final x = esquerda - 20 + coluna * raio * 1.5;
        final y = 53 + linha * passoY + (coluna.isOdd ? passoY / 2 : 0);
        final vertices = List.generate(
          6,
          (indice) => Offset(
            x + matematica.cos(indice * matematica.pi / 3) * (raio - 2),
            y + matematica.sin(indice * matematica.pi / 3) * (raio - 2),
          ),
        );
        final hexagono = Path()..addPolygon(vertices, true);
        final tom = (coluna * 7 + linha * 13) % 5;
        telaDesenho.drawPath(
          hexagono,
          Paint()
            ..color = Color.fromARGB(
              255,
              43 + tom * 3,
              26 + tom * 2,
              58 + tom * 4,
            ),
        );
        telaDesenho.drawPath(
          hexagono,
          Paint()
            ..color = const Color(0xFF1C1029)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
        telaDesenho.drawLine(
          vertices[3],
          vertices[4],
          Paint()
            ..color = const Color(0xFF704784)
            ..strokeWidth = 1,
        );
        telaDesenho.drawLine(
          vertices[4],
          vertices[5],
          Paint()
            ..color = const Color(0xFF704784)
            ..strokeWidth = 1,
        );
        if ((coluna + linha * 3) % 9 == 0) {
          final cristal = Path()
            ..addPolygon([
              Offset(x, y - 7),
              Offset(x + 5, y),
              Offset(x, y + 7),
              Offset(x - 5, y),
            ], true);
          telaDesenho.drawPath(
            cristal,
            Paint()..color = const Color(0xFF8155A3),
          );
          telaDesenho.drawLine(
            Offset(x, y - 5),
            Offset(x - 3, y),
            Paint()
              ..color = const Color(0xFFC39BE7)
              ..strokeWidth = 1.5,
          );
        }
        if ((coluna * 11 + linha * 7) % 17 == 0 && linha < 2) {
          final veio = Path()
            ..moveTo(x - 13, y - 8)
            ..lineTo(x - 4, y - 8)
            ..lineTo(x + 2, y + 2)
            ..lineTo(x + 12, y + 2);
          telaDesenho.drawPath(
            veio,
            Paint()
              ..color = const Color(0x3361DAD9)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 6,
          );
          telaDesenho.drawPath(
            veio,
            Paint()
              ..color = const Color(0xFF60AEBB)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5,
          );
        }
      }
    }
    telaDesenho.drawRect(
      Rect.fromLTWH(esquerda, 0, larguraChao, 25),
      Paint()
        ..shader = Gradient.linear(
          const Offset(0, 0),
          const Offset(0, 25),
          const [Color(0xFFBA91D5), Color(0xFF76528F), Color(0xFF3C254B)],
          const [0, 0.3, 1],
        ),
    );
    for (var indice = 0; esquerda + indice * 96 < direita; indice++) {
      final x = esquerda + indice * 96;
      final facePedra = Path()
        ..moveTo(x + 3, 5)
        ..lineTo(x + 91, 5)
        ..lineTo(x + 82, 13)
        ..lineTo(x + 11, 13)
        ..close();
      telaDesenho.drawPath(facePedra, Paint()..color = const Color(0x447E5E9B));
      final junta = Path()
        ..moveTo(x, 1)
        ..lineTo(x + 5, 10)
        ..lineTo(x + 5, 24);
      telaDesenho.drawPath(
        junta,
        Paint()
          ..color = const Color(0xFF34213F)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      telaDesenho.drawLine(
        Offset(x + 8, 2),
        Offset(x + 87, 2),
        Paint()
          ..color = const Color(0xFFD4B4E9)
          ..strokeWidth = 2,
      );
      for (var lasca = 0; lasca < 5; lasca++) {
        final posicaoXLasca = x + 16 + ((indice * 19 + lasca * 17) % 67);
        final posicaoYLasca = 6.0 + ((indice + lasca * 3) % 10);
        telaDesenho.drawRect(
          Rect.fromLTWH(posicaoXLasca, posicaoYLasca, 3, 1),
          Paint()..color = const Color(0xFF573767),
        );
      }
    }
    telaDesenho.drawRect(
      Rect.fromLTWH(esquerda, 24, larguraChao, 5),
      Paint()..color = const Color(0xAA180E23),
    );
    telaDesenho.drawRect(
      Rect.fromLTWH(esquerda, 95, larguraChao, 125),
      Paint()
        ..shader = Gradient.linear(
          const Offset(0, 95),
          const Offset(0, 220),
          const [Color(0x00100B1B), Color(0xF0100B1B)],
        ),
    );
    return gravador.endRecording();
  }

  @override
  void onRemove() {
    _superficie?.dispose();
    _superficie = null;
    super.onRemove();
  }
}

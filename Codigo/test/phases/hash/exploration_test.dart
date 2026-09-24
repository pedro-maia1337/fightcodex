import 'package:flame/components.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/hash/hash_exploration_game.dart';
import 'package:linked_list_first_phase/shared/player/player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'hash carrega a arte, permite andar e pular, anima o cenario e mantem o chefe imovel',
    () async {
      final jogo = JogoExploracaoHash();
      jogo.onGameResize(Vector2(1672, 941));
      // ignore: invalid_use_of_internal_member
      await jogo.load();
      // ignore: invalid_use_of_internal_member
      jogo.mount();
      await jogo.ready();
      jogo.update(0);
      final posicaoInicial = jogo.personagem.position.clone();
      final posicaoChefe = jogo.chefe.position.clone();
      final deslocamentoInicial = jogo.fundo.deslocamentoHorizontal;
      final quadrosIniciais = jogo.cascatas.indicesQuadros;
      expect(jogo.personagem, isA<Player>());
      expect(jogo.chefe.sprite!.srcSize.x, greaterThan(0));
      expect(jogo.camera.viewport.children, isEmpty);

      jogo.onKeyEvent(
        const KeyDownEvent(
          timeStamp: Duration.zero,
          logicalKey: LogicalKeyboardKey.keyD,
          physicalKey: PhysicalKeyboardKey.keyD,
        ),
        {LogicalKeyboardKey.keyD},
      );
      for (var indice = 0; indice < 27; indice++) {
        jogo.update(0.05);
      }
      expect(jogo.personagem.position.x, greaterThan(posicaoInicial.x));
      expect(jogo.fundo.deslocamentoHorizontal, isNot(deslocamentoInicial));
      expect(jogo.cascatas.indicesQuadros, isNot(equals(quadrosIniciais)));
      expect(jogo.chefe.position, posicaoChefe);

      jogo.onKeyEvent(
        const KeyDownEvent(
          timeStamp: Duration.zero,
          logicalKey: LogicalKeyboardKey.space,
          physicalKey: PhysicalKeyboardKey.space,
        ),
        {LogicalKeyboardKey.space},
      );
      jogo.update(0.05);
      expect(jogo.personagem.position.y, lessThan(posicaoInicial.y));
      jogo.limparTeclas();
      for (var indice = 0; indice < 40; indice++) {
        jogo.update(0.05);
      }
      expect(jogo.personagem.position.y, closeTo(posicaoInicial.y, 0.5));
      expect(jogo.chefe.position, posicaoChefe);
      jogo.onRemove();
    },
  );
}

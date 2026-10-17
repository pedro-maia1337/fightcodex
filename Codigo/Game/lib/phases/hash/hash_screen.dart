// Tela que mantem a instancia da fase hash e limpa as teclas ao perder o foco.
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import '../../shared/loading/game_loading_cover.dart';
import 'hash_exploration_game.dart';

class TelaHash extends StatefulWidget {
  const TelaHash({super.key, this.aoSair});

  final VoidCallback? aoSair;

  @override
  State<TelaHash> createState() => _EstadoTelaHash();
}

class _EstadoTelaHash extends State<TelaHash> {
  late final _jogo = JogoExploracaoHash(aoSair: widget.aoSair);

  @override
  Widget build(BuildContext contexto) => Scaffold(
    backgroundColor: Colors.black,
    body: Focus(
      onFocusChange: (comFoco) {
        if (!comFoco) _jogo.limparTeclas();
      },
      child: GameLoadingCover(
        game: _jogo,
        label: 'Hash',
        child: GameWidget(game: _jogo),
      ),
    ),
  );
}

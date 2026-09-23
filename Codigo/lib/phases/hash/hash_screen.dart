// Tela que mantem a instancia da fase hash e limpa as teclas ao perder o foco.
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'hash_exploration_game.dart';

class TelaHash extends StatefulWidget {
  const TelaHash({super.key});

  @override
  State<TelaHash> createState() => _EstadoTelaHash();
}

class _EstadoTelaHash extends State<TelaHash> {
  final _jogo = JogoExploracaoHash();

  @override
  Widget build(BuildContext contexto) => Scaffold(
    backgroundColor: Colors.black,
    body: Focus(
      onFocusChange: (comFoco) {
        if (!comFoco) _jogo.limparTeclas();
      },
      child: GameWidget(game: _jogo),
    ),
  );
}

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../phases/binary_tree/binary_tree_game.dart';
import '../phases/hash/hash_screen.dart';
import 'hub_game.dart';

/// Simple sequence: hub -> binary tree -> hash.
class HubScreen extends StatefulWidget {
  const HubScreen({super.key});

  static const routeName = '/hub';

  @override
  State<HubScreen> createState() => _HubScreenState();
}

class _HubScreenState extends State<HubScreen> {
  late FlameGame _game = HubGame(onNextPhase: _openTree);
  int _phase = 0;

  void _openTree() {
    if (_phase != 0) return;
    _game.pauseEngine();
    setState(() {
      _phase = 1;
      _game = BinaryTreeGame(onNextPhase: _openHash);
    });
  }

  void _openHash() {
    if (_phase != 1) return;
    _game.pauseEngine();
    setState(() => _phase = 2);
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == 2) return const TelaHash();
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: GameWidget(key: ObjectKey(_game), game: _game),
          ),
          Positioned(
            top: 16,
            right: 16,
            child: SafeArea(
              child: IgnorePointer(
                child: Text(
                  _phase == 0 ? 'E — Árvore binária' : 'E — Hash',
                  style: const TextStyle(
                    color: Colors.white,
                    backgroundColor: Colors.black87,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

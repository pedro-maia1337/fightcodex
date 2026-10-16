import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../phases/binary_tree/binary_tree_game.dart';
import '../settings/settings_overlay.dart';
import '../settings/settings_widgets.dart';
import '../shared/settings/game_settings.dart';
import '../shared/settings/key_labels.dart';
import '../phases/hash/hash_screen.dart';
import '../phases/linked_list/vagoneiro_arena_game.dart';
import 'hub_game.dart';

/// Simple sequence: hub -> linked list -> binary tree -> hash -> hub.
class HubScreen extends StatefulWidget {
  const HubScreen({super.key});

  static const routeName = '/hub';

  @override
  State<HubScreen> createState() => _HubScreenState();
}

class _HubScreenState extends State<HubScreen> {
  late FlameGame _game = HubGame(onNextPhase: _openLinkedList);
  int _phase = 0;

  void _openLinkedList() {
    if (_phase != 0) return;
    _game.pauseEngine();
    setState(() {
      _phase = 1;
      _game = VagoneiroArenaGame(onNextPhase: _openTree);
    });
  }

  void _openTree() {
    if (_phase != 1) return;
    _game.pauseEngine();
    setState(() {
      _phase = 2;
      _game = BinaryTreeGame(onNextPhase: _openHash);
    });
  }

  void _openHash() {
    if (_phase != 2) return;
    _game.pauseEngine();
    setState(() => _phase = 3);
  }

  void _backToHub() {
    if (_phase != 3) return;
    setState(() {
      _phase = 0;
      _game = HubGame(onNextPhase: _openLinkedList);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == 3) return TelaHash(aoSair: _backToHub);
    return Scaffold(
      backgroundColor: Colors.black,
      body: GameSettingsHost(
        key: ObjectKey(_game),
        game: _game,
        children: [
          Positioned(
            top: 28,
            right: 76,
            child: SafeArea(
              child: IgnorePointer(
                child: ListenableBuilder(
                  listenable: GameSettings.instance,
                  builder: (context, _) {
                    final key = keysLabel(
                      GameSettings.instance.keysFor(GameAction.interact),
                    );
                    return Text(
                      switch (_phase) {
                        0 => '$key - LISTA ENCADEADA',
                        1 => '$key - ÁRVORE BINÁRIA',
                        _ => '$key - HASH',
                      },
                      style: pixelText(
                        12,
                        SettingsColors.text,
                      ).copyWith(backgroundColor: Colors.black87),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

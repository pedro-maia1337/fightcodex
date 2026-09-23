import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import 'hub_game.dart';

/// Flutter page that owns the Flame hub instance.
class HubScreen extends StatefulWidget {
  const HubScreen({super.key});

  static const routeName = '/hub';

  @override
  State<HubScreen> createState() => _HubScreenState();
}

class _HubScreenState extends State<HubScreen> {
  late final HubGame _game = HubGame();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GameWidget(game: _game),
    );
  }
}

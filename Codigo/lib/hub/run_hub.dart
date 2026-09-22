import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import 'hub_game.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HubApp());
}

class HubApp extends StatelessWidget {
  const HubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.black,
        body: GameWidget(game: HubGame()),
      ),
    );
  }
}

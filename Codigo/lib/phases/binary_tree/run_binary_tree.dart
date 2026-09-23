import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import 'binary_tree_game.dart';

/// Starts the binary tree phase directly for development.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      title: 'FightCodex - Árvore Binária',
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.black,
        body: GameWidget<BinaryTreeGame>.controlled(
          gameFactory: BinaryTreeGame.new,
        ),
      ),
    ),
  );
}

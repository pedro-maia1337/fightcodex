import 'package:flutter/material.dart';

import '../../settings/settings_overlay.dart';
import '../../shared/achievements/achievement_unlock_overlay.dart';
import '../../shared/settings/game_settings.dart';
import 'binary_tree_game.dart';

/// Starts the binary tree phase directly for development.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GameSettings.instance.load();
  final game = BinaryTreeGame();
  runApp(
    MaterialApp(
      title: 'FightCodex - Árvore Binária',
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.black,
        body: GameSettingsHost(
          game: game,
          children: [Positioned.fill(child: AchievementUnlockOverlay(unlocked: game.unlockedAchievement))],
        ),
      ),
    ),
  );
}

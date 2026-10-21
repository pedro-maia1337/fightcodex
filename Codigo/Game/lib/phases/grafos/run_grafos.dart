import 'package:flutter/material.dart';

import '../../settings/settings_overlay.dart';
import '../../shared/achievements/achievement_unlock_overlay.dart';
import '../../shared/settings/game_settings.dart';
import 'grafos_game.dart';

/// Starts the grafos phase directly for development.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GameSettings.instance.load();
  final game = GrafosGame();
  runApp(
    MaterialApp(
      title: 'FightCodex - Grafos',
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.black,
        body: GameSettingsHost(
          game: game,
          children: [
            Positioned.fill(
              child: AchievementUnlockOverlay(
                unlocked: game.unlockedAchievement,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

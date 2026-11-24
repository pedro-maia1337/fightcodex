import 'package:flutter/material.dart';

import '../../settings/settings_overlay.dart';
import '../../shared/achievements/achievement_unlock_overlay.dart';
import '../../shared/input/touch_controls.dart';
import '../../shared/settings/game_settings.dart';
import 'logica_game.dart';

/// Abre só a fase de Lógica, para desenvolver:
/// `flutter run -t lib/phases/logica/run_logica.dart`.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GameSettings.instance.load();
  final game = LogicaGame();
  runApp(
    MaterialApp(
      title: 'FightCodex - Logica',
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.black,
        body: GameSettingsHost(
          game: game,
          touchLayout: TouchLayout.reaper,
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

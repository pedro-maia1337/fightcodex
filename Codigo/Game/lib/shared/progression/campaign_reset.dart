// Reinicia o save local do dispositivo para uma nova campanha após zerar o jogo
// (zera moedas, progresso de fases, provas, mochila, missões e relógio do campus).

import 'package:shared_preferences/shared_preferences.dart';

import '../../hub/inventory/hub_inventory.dart';
import '../../hub/quests/hub_quests.dart';
import '../../hub/time/hub_time.dart';
import '../database/local_database.dart';
import '../database/quiz_repository.dart';
import 'progression_service.dart';

class CampaignReset {
  CampaignReset._();

  static Future<void> resetForNewGame({
    HubQuestService? quests,
    HubClock? clock,
  }) async {
    try {
      final db = await LocalDatabase.instance.database;
      if (db != null) {
        await db.transaction((txn) async {
          await txn.rawUpdate('UPDATE perfil SET saldo = 0');
          await txn.delete('progresso');
          await txn.delete('resposta');
        });
      }
    } catch (_) {}

    await HubInventoryService.instance.clearAll();
    if (quests != null) {
      await quests.clearAll();
    }
    if (clock != null) {
      await clock.resetToStart();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('progressao.reveladas');
      await prefs.remove('hub.intro.seen');
      await prefs.remove('hub.player.x');
      await prefs.remove('hub.player.y');
    } catch (_) {}

    PerfilRepository.saldoAtualizado.value++;
    await ProgressionService.instance.recarregar();
  }
}

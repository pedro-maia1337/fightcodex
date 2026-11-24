// Reinicia o slot ativo do dispositivo após zerar o jogo
// (apaga o banco SQLite e todas as preferências do slot concluído).

import '../../hub/quests/hub_quests.dart';
import '../../hub/time/hub_time.dart';
import '../save/save_slot_service.dart';

class CampaignReset {
  CampaignReset._();

  static Future<void> resetForNewGame({
    HubQuestService? quests,
    HubClock? clock,
  }) async {
    if (quests != null) {
      await quests.clearAll();
    }
    if (clock != null) {
      await clock.resetToStart();
    }
    await SaveSlotService.instance.deleteSlot(SaveSlotService.instance.activeSlot);
  }
}

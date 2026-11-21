import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/dialog/npc_dialog.dart';
import 'package:linked_list_first_phase/hub/dialog/npc_pair_chat.dart';
import 'package:linked_list_first_phase/hub/quests/hub_quests.dart';
import 'package:linked_list_first_phase/hub/time/npc_schedule.dart';
import 'package:linked_list_first_phase/shared/database/local_database.dart';
import 'package:linked_list_first_phase/shared/database/quiz_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  group('resolvePairChat', () {
    test('retorna conversa própria para pares conhecidos na ordem correta', () {
      final (kaikyLine, kaykyLine) = resolvePairChat('Kaiky', 'Kayky', turn: 0);
      expect(kaikyLine, contains('Max'));
      expect(kaykyLine, contains('Calma'));

      // Invertendo a ordem dos argumentos mantém cada fala no personagem certo.
      final (kaykyFirst, kaikySecond) = resolvePairChat('Kayky', 'Kaiky', turn: 0);
      expect(kaykyFirst, kaykyLine);
      expect(kaikySecond, kaikyLine);
    });

    test('usa falas genéricas quando o par não tem roteiro exclusivo', () {
      final (a, b) = resolvePairChat('Marcos', 'Guilherme', turn: 0);
      expect(a, isNotEmpty);
      expect(b, isNotEmpty);
    });
  });

  group('HubQuestService', () {
    test('aceita missão, entrega para o alvo e credita moedas no banco', () async {
      SharedPreferences.setMockInitialValues({});
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: kMigrations.length,
          onCreate: (db, v) => LocalDatabase.migrate(db, 0, v),
        ),
      );
      addTearDown(db.close);
      final perfil = PerfilRepository(LocalDatabase.withDatabase(db));
      final before = await perfil.saldo();

      final service = HubQuestService(perfilRepository: perfil, persist: true);
      final offer = service.offerFor('Pedro Augusto');
      expect(offer, isNotNull);
      expect(offer!.pickupNpc, 'Silvio');
      expect(offer.target, 'Pedro Italo');

      // 1) Aceita missão com Pedro Augusto: precisa buscar a lista com o Silvio
      service.accept(offer);
      expect(service.active, offer);
      expect(service.hasItem, isFalse);
      expect(service.notice?.icon, offer.itemIcon);
      expect(service.notice?.isReward, isFalse);
      expect(service.offerFor('Bruno'), isNull); // só 1 ativa por vez
      expect(service.pickupFor('Silvio'), offer);
      expect(service.deliveryFor('Pedro Italo'), isNull); // ainda não pegou o item

      // 2) Coleta o item com o professor Silvio
      service.collectActiveItem();
      expect(service.hasItem, isTrue);
      expect(service.pickupFor('Silvio'), isNull);
      expect(service.deliveryFor('Pedro Italo'), offer);

      // 3) Entrega no Pedro Italo e recebe moedas (e desbloqueia a 2ª missão do Pedro Augusto)
      final reward = await service.completeActive();
      expect(reward, offer.reward);
      expect(service.active, isNull);
      expect(service.hasItem, isFalse);
      expect(service.notice?.isReward, isTrue);
      expect(service.completed, contains(offer.id));
      final secondOffer = service.offerFor('Pedro Augusto');
      expect(secondOffer, isNotNull);
      expect(secondOffer!.id, isNot(offer.id));
      expect(await perfil.saldo(), before + offer.reward);

      // Recarrega do SharedPreferences e mantém concluída
      final reloaded = HubQuestService(perfilRepository: perfil, persist: true);
      await reloaded.load();
      expect(reloaded.completed, contains(offer.id));
    });

    test('todo giver, coleta, target, prêmio reduzido e sprite de item das missões existe', () {
      final ids = <String>{};
      for (final q in kHubQuests) {
        expect(ids.add(q.id), isTrue, reason: 'ID duplicado: ${q.id}');
        expect(q.reward, inInclusiveRange(3, 8), reason: q.id);
        expect(kNpcDialogs[q.giver], isNotNull, reason: q.giver);
        expect(kNpcDialogs[q.target], isNotNull, reason: q.target);
        if (q.pickupNpc != null) {
          expect(kNpcDialogs[q.pickupNpc], isNotNull, reason: q.pickupNpc);
        } else {
          expect(placeNamed(q.pickupPlace), isNotNull, reason: q.pickupPlace);
        }
        expect(q.itemName, isNotEmpty, reason: q.id);
        expect(File(q.itemIcon).existsSync(), isTrue, reason: q.itemIcon);
      }
    });
  });
}

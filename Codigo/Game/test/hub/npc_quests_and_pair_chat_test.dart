import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/dialog/npc_dialog.dart';
import 'package:linked_list_first_phase/hub/dialog/npc_pair_chat.dart';
import 'package:linked_list_first_phase/hub/inventory/hub_inventory.dart';
import 'package:linked_list_first_phase/hub/npc_component.dart';
import 'package:linked_list_first_phase/hub/phone/hub_shop.dart';
import 'package:linked_list_first_phase/hub/quests/hub_quests.dart';
import 'package:linked_list_first_phase/hub/time/npc_schedule.dart';
import 'package:linked_list_first_phase/shared/player/playable_character.dart';
import 'package:linked_list_first_phase/shared/database/local_database.dart';
import 'package:linked_list_first_phase/shared/database/quiz_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  group('resolvePairChat', () {
    test('retorna conversa própria para pares conhecidos na ordem correta', () {
      final (kaikyLine, kaykyLine) = resolvePairChat('Kaiky França', 'Kayky Marques', turn: 0);
      expect(kaikyLine, contains('Max'));
      expect(kaykyLine, contains('Calma'));

      // Invertendo a ordem dos argumentos mantém cada fala no personagem certo.
      final (kaykyFirst, kaikySecond) = resolvePairChat('Kayky Marques', 'Kaiky França', turn: 0);
      expect(kaykyFirst, kaykyLine);
      expect(kaikySecond, kaikyLine);
    });

    test('usa falas genéricas quando o par não tem roteiro exclusivo', () {
      final (a, b) = resolvePairChat('Marcos Paulo', 'Guilherme Zuim', turn: 0);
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
      expect(service.offerFor('Bruno Mesquita'), isNull); // só 1 ativa por vez
      expect(service.pickupFor('Silvio'), offer);
      expect(service.deliveryFor('Pedro Italo'), isNull); // ainda não pegou o item

      // 2) Coleta o item com o professor Silvio
      service.collectActiveItem();
      expect(service.hasItem, isTrue);
      expect(service.collectedCounts[offer.itemIcon], 1);
      expect(service.pickupFor('Silvio'), isNull);
      expect(service.deliveryFor('Pedro Italo'), offer);

      // 3) Entrega no Pedro Italo e recebe moedas (não repete tarefa no mesmo período;
      // só libera a 2ª missão do Pedro Augusto após derrotar outro boss)
      final reward = await service.completeActive(unlockedTier: 3);
      expect(reward, offer.reward);
      expect(service.active, isNull);
      expect(service.hasItem, isFalse);
      expect(service.collectedCounts[offer.itemIcon], 1);
      expect(service.notice?.isReward, isTrue);
      expect(service.completed, contains(offer.id));
      expect(service.offerFor('Pedro Augusto', unlockedTier: 3), isNull);
      final secondOffer = service.offerFor('Pedro Augusto', unlockedTier: 4);
      expect(secondOffer, isNotNull);
      expect(secondOffer!.id, isNot(offer.id));
      expect(await perfil.saldo(), before + offer.reward);

      // Recarrega do SharedPreferences e mantém concluída
      final reloaded = HubQuestService(perfilRepository: perfil, persist: true);
      await reloaded.load();
      expect(reloaded.completed, contains(offer.id));
    });

    test('todo giver, coleta, target, prêmio reduzido e sprite de item das missões existe', () {
      const professorTier = {'Felipe Belém': 0, 'Ilo': 1, 'Max': 2, 'Silvio': 3};
      int effectiveTier(String name) => professorTier[name] ?? npcUnlockTier(name);

      final ids = <String>{};
      for (final q in kHubQuests) {
        expect(ids.add(q.id), isTrue, reason: 'ID duplicado: ${q.id}');
        expect(q.reward, inInclusiveRange(3, 8), reason: q.id);
        expect(kNpcDialogs[q.giver], isNotNull, reason: q.giver);
        expect(kNpcDialogs[q.target], isNotNull, reason: q.target);
        expect(
          effectiveTier(q.target),
          lessThanOrEqualTo(effectiveTier(q.giver)),
          reason: '${q.id}: target ${q.target} desbloqueia depois de ${q.giver}',
        );
        if (q.pickupNpc != null) {
          expect(kNpcDialogs[q.pickupNpc], isNotNull, reason: q.pickupNpc);
          expect(
            effectiveTier(q.pickupNpc!),
            lessThanOrEqualTo(effectiveTier(q.giver)),
            reason: '${q.id}: pickupNpc ${q.pickupNpc} desbloqueia depois de ${q.giver}',
          );
        } else {
          expect(placeNamed(q.pickupPlace), isNotNull, reason: q.pickupPlace);
        }
        expect(q.itemName, isNotEmpty, reason: q.id);
        expect(File(q.itemIcon).existsSync(), isTrue, reason: q.itemIcon);
      }
    });
  });

  group('HubInventoryService', () {
    test('guarda, empilha, remove e persiste itens na mochila', () async {
      SharedPreferences.setMockInitialValues({});
      final inv = HubInventoryService(persist: true);
      expect(inv.items, isEmpty);

      const cafe = InventoryItem(
        id: 'shop_cafe',
        name: 'Café Expresso',
        icon: 'assets/hub/items/cafe.png',
        description: 'Energia extra no campus.',
      );
      expect(inv.addItem(cafe), isTrue);
      expect(inv.addItem(cafe), isTrue);
      expect(inv.items.single.quantity, 2);

      // Recarrega do SharedPreferences mantendo os itens na mochila
      final reloaded = HubInventoryService(persist: true);
      await reloaded.load();
      expect(reloaded.items.single.id, 'shop_cafe');
      expect(reloaded.items.single.quantity, 2);

      // Remove 1 unidade e depois a última
      expect(reloaded.removeItem('shop_cafe'), isTrue);
      expect(reloaded.items.single.quantity, 1);
      expect(reloaded.removeItem('shop_cafe'), isTrue);
      expect(reloaded.items, isEmpty);
    });

    test('itens da loja só aplicam bônus ao equipar espada ou usar poção na mochila', () async {
      SharedPreferences.setMockInitialValues({});
      PlayerCombatBonuses.instance.reset();
      addTearDown(PlayerCombatBonuses.instance.reset);
      final inv = HubInventoryService(persist: true);

      for (final item in kShopCatalog) {
        expect(File(item.icon).existsSync(), isTrue, reason: item.icon);
      }

      inv.addItem(kShopCatalog.firstWhere((i) => i.id == 'shop_pocao_vida').toInventoryItem());
      inv.addItem(kShopCatalog.firstWhere((i) => i.id == 'shop_espada_grafos').toInventoryItem());
      // Só comprar não aplica bônus ainda: precisa usar/equipar na mochila.
      expect(PlayerCombatBonuses.instance.bonusHp, 0);
      expect(PlayerCombatBonuses.instance.bonusDamage, 0);

      // Equipa a espada na mochila
      final (eqOk, _) = inv.useOrEquip('shop_espada_grafos');
      expect(eqOk, isTrue);
      expect(inv.isEquipped('shop_espada_grafos'), isTrue);
      expect(PlayerCombatBonuses.instance.bonusDamage, 2);

      // No hub (allowPotions: false), poções não podem ser usadas nem consumidas
      final (hubPotionOk, hubPotionMsg) = inv.useOrEquip('shop_pocao_vida');
      expect(hubPotionOk, isFalse);
      expect(hubPotionMsg, contains('COMBATE'));
      expect(inv.items.any((e) => e.id == 'shop_pocao_vida'), isTrue);
      expect(PlayerCombatBonuses.instance.bonusHp, 0);

      // Em combate (allowPotions: true), usa a poção na mochila (consome 1 e aplica +1 vida)
      final (useOk, _) = inv.useOrEquip('shop_pocao_vida', allowPotions: true);
      expect(useOk, isTrue);
      expect(inv.items.any((e) => e.id == 'shop_pocao_vida'), isFalse);
      expect(PlayerCombatBonuses.instance.bonusHp, 1);

      // Recarrega do SharedPreferences mantendo espada equipada e vida extra
      await Future<void>.delayed(Duration.zero);
      PlayerCombatBonuses.instance.reset();
      final reloaded = HubInventoryService(persist: true);
      await reloaded.load();
      expect(reloaded.isEquipped('shop_espada_grafos'), isTrue);
      expect(PlayerCombatBonuses.instance.bonusDamage, 2);
      expect(PlayerCombatBonuses.instance.bonusHp, 1);

      // Uso de poção durante uma luta contra boss cura a vida atual imediatamente
      reloaded.addItem(kShopCatalog.firstWhere((i) => i.id == 'shop_elixir_vida').toInventoryItem());
      var battleHp = 3;
      const battleMaxHp = 6;
      final (healedOk, _) = reloaded.useOrEquip(
        'shop_elixir_vida',
        onHealInBattle: (amount) {
          final before = battleHp;
          battleHp = (battleHp + amount).clamp(0, battleMaxHp);
          return battleHp - before;
        },
      );
      expect(healedOk, isTrue);
      expect(battleHp, 5);
      expect(reloaded.items.any((e) => e.id == 'shop_elixir_vida'), isFalse);
    });
  });

  group('SelectedCharacterService', () {
    test('todos os personagens jogáveis têm retratos válidos e seleção persiste', () async {
      SharedPreferences.setMockInitialValues({});
      SelectedCharacterService.instance.reset();
      addTearDown(SelectedCharacterService.instance.reset);

      expect(kPlayableCharacters.length, 3);
      for (final c in kPlayableCharacters) {
        expect(c.portraitAsset, isNotNull);
        expect(File(c.portraitAsset!).existsSync(), isTrue, reason: c.portraitAsset);
        expect(c.hubStudentSheetPath, isNotNull);
        expect(
          File('assets/hub/${c.hubStudentSheetPath!}').existsSync(),
          isTrue,
          reason: '${c.id} student sheet',
        );
        expect(
          File('assets/${c.combatSpritesheetDir}/idle_east.png').existsSync(),
          isTrue,
          reason: '${c.id} idle_east.png',
        );
      }

      final guardia = kPlayableCharacters.firstWhere((c) => c.id == 'guardia');
      SelectedCharacterService.instance.select(guardia);
      await Future<void>.delayed(Duration.zero);

      SelectedCharacterService.instance.reset();
      await SelectedCharacterService.instance.load();
      expect(SelectedCharacterService.instance.current.id, 'guardia');
    });
  });
}

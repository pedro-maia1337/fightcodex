import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:linked_list_first_phase/hub/inventory/hub_inventory.dart';
import 'package:linked_list_first_phase/hub/time/hub_time.dart';
import 'package:linked_list_first_phase/shared/database/conquista_repository.dart';
import 'package:linked_list_first_phase/shared/database/local_database.dart';
import 'package:linked_list_first_phase/shared/player/playable_character.dart';
import 'package:linked_list_first_phase/shared/save/save_slot_service.dart';
import 'package:linked_list_first_phase/shared/sync/fightcodex_api.dart';
import 'package:linked_list_first_phase/shared/sync/sync_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SaveSlotService.instance.setActiveSlotSync(1);
    await HubInventoryService.instance.clearAll();
    SelectedCharacterService.instance.reset();
  });

  test('starts with 3 empty slots', () async {
    final slots = await SaveSlotService.instance.loadSummaries();
    expect(slots.length, 3);
    expect(slots.every((s) => !s.occupied), isTrue);
  });

  test('isolates character, inventory, clock and summary across slots', () async {
    final arthur = kPlayableCharacters[1];
    final sofia = kPlayableCharacters[2];

    await SaveSlotService.instance.startNewGameInSlot(1, arthur);
    HubInventoryService.instance.addItem(
      const InventoryItem(
        id: 'espada_ferro',
        name: 'Espada de Ferro',
        icon: 'assets/hub/items/espada_ferro.png',
        description: 'Teste',
      ),
    );
    final clock1 = HubClock()..set(day: 2, hour: 14, minute: 30);
    await clock1.save();
    await SaveSlotService.instance.saveActiveSummary(
      coins: 42,
      beatenPhases: 2,
      dayLabel: 'QUA 14:30',
    );

    await SaveSlotService.instance.startNewGameInSlot(2, sofia);
    expect(SelectedCharacterService.instance.current.id, sofia.id);
    expect(HubInventoryService.instance.items, isEmpty);

    final clock2 = HubClock();
    await clock2.load();
    expect(clock2.value.day, 0);
    expect(clock2.value.hour, 8);

    final summaries = await SaveSlotService.instance.loadSummaries();
    expect(summaries[0].occupied, isTrue);
    expect(summaries[0].characterId, arthur.id);
    expect(summaries[0].coins, 42);
    expect(summaries[0].beatenPhases, 2);
    expect(summaries[1].occupied, isTrue);
    expect(summaries[1].characterId, sofia.id);
    expect(summaries[1].coins, 0);
    expect(summaries[2].occupied, isFalse);

    await SaveSlotService.instance.selectAndLoadSlot(1);
    expect(SelectedCharacterService.instance.current.id, arthur.id);
    expect(HubInventoryService.instance.items.map((e) => e.id), ['espada_ferro']);

    await SaveSlotService.instance.deleteSlot(1);
    final afterDelete = await SaveSlotService.instance.loadSummaries();
    expect(afterDelete[0].occupied, isFalse);
    expect(afterDelete[1].occupied, isTrue);
    expect(afterDelete[1].characterId, sofia.id);
  });

  test('syncs save slots and unlocked achievements (period + quest) to Backend API', () async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: kMigrations.length,
        singleInstance: false,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) => LocalDatabase.migrate(db, 0, version),
      ),
    );
    addTearDown(() => db.close());
    final local = LocalDatabase.withDatabase(db);

    final remoteSlots = <int, Map<String, dynamic>>{};
    final remoteConquistas = <String>{};

    final mockClient = MockClient((request) async {
      final path = request.url.path;
      final method = request.method;
      final body = request.body.isEmpty ? null : jsonDecode(request.body) as Map<String, dynamic>;

      http.Response jsonResp(Object? v, [int status = 200]) => http.Response(
            jsonEncode(v),
            status,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );

      if (method == 'POST' && path == '/v1/auth/login') {
        return jsonResp({'token': 'jwt-1'});
      }
      if (method == 'GET' && path == '/v1/player/me') {
        return jsonResp({'id': 'p1', 'nome': 'Gabriel', 'email': 'g@puc.br', 'saldo': 25});
      }
      if (method == 'GET' && path == '/v1/fase') {
        return jsonResp([]);
      }
      if (method == 'POST' && path == '/v1/player-conquista') {
        final id = body!['idConquista'] as String;
        remoteConquistas.add(id);
        return jsonResp({'idConquista': id}, 201);
      }
      if (method == 'GET' && path == '/v1/save-slot') {
        return jsonResp(remoteSlots.values.toList());
      }
      if (method == 'PUT' && path.startsWith('/v1/save-slot/')) {
        final slot = int.parse(path.split('/').last);
        for (final c in (body!['conquistasDesbloqueadas'] as List? ?? const [])) {
          remoteConquistas.add(c.toString());
        }
        final saved = {
          'slot': slot,
          ...body,
          'atualizadoEm': DateTime.now().toUtc().toIso8601String(),
        };
        remoteSlots[slot] = saved;
        return jsonResp(saved);
      }
      if (method == 'DELETE' && path.startsWith('/v1/save-slot/')) {
        final slot = int.parse(path.split('/').last);
        remoteSlots.remove(slot);
        return http.Response('', 204);
      }
      return http.Response('', 404);
    });

    final sync = SyncService(
      api: FightCodexApi(baseUrl: 'http://api', client: mockClient),
      db: local,
    );

    const period1Ach = 'bbb67014-0e21-4c85-aa1f-1e97c2ca0164';
    const quest1Ach = 'c2000001-7d3b-4e91-8a52-6c0f9e2b4d01';

    await SaveSlotService.instance.startNewGameInSlot(2, kPlayableCharacters[2]);
    await db.update('perfil', {'saldo': 25});
    expect((await ConquistaRepository(local).unlock(period1Ach))?.desbloqueada, isTrue);
    expect((await ConquistaRepository(local).unlock(quest1Ach))?.desbloqueada, isTrue);
    await SaveSlotService.instance.saveActiveSummary(coins: 25, beatenPhases: 1);

    await sync.entrar('g@puc.br', '12345678');
    await sync.sincronizar();

    expect(sync.estado, SyncEstado.sincronizado);
    expect(remoteConquistas, containsAll([period1Ach, quest1Ach]));
    expect(remoteSlots.containsKey(2), isTrue);
    expect(remoteSlots[2]!['personagemId'], 'guardia');
    expect(remoteSlots[2]!['saldo'], 25);
    expect(remoteSlots[2]!['fasesVencidas'], 1);

    // Simula apagar o slot 2 e sincronizar a exclusão no Backend.
    await SaveSlotService.instance.deleteSlot(2);
    await sync.sincronizar();
    expect(remoteSlots.containsKey(2), isFalse);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/hub_game.dart';
import 'package:linked_list_first_phase/hub/indoor/hub_buildings.dart';
import 'package:linked_list_first_phase/phases/logica/logica_phase.dart';
import 'package:linked_list_first_phase/shared/database/conquista_repository.dart';
import 'package:linked_list_first_phase/shared/database/local_database.dart';
import 'package:linked_list_first_phase/shared/database/npc_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A V36 registra a conquista da Lógica. Bancos em que a branch antiga da
/// fase rodou já têm essa conquista (mesmo id): a migração não pode falhar
/// neles, porque um banco que não abre deixa o hub sem NPCs nem progresso.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test('a V36 sobe um banco que já tem a conquista da Lógica', () async {
    final v36 = kMigrations.indexOf('V36__insert_conquista_logica.sql');
    expect(v36, greaterThan(0));
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        singleInstance: false,
        version: v36,
        onCreate: (db, _) => LocalDatabase.migrate(db, 0, v36),
      ),
    );
    addTearDown(db.close);
    await db.insert('conquista', {
      'id': logicaPhase.achievementId,
      'nome': 'Fluxo Encerrado',
      'descricao': 'da branch antiga',
      'logo': 'assets/achievements/conquista_lg.png',
    });

    await LocalDatabase.migrate(db, v36, kMigrations.length);

    final rows = await db.query(
      'conquista',
      where: 'id = ?',
      whereArgs: [logicaPhase.achievementId],
    );
    expect(rows, hasLength(1));
    final npcs = await NpcRepository(LocalDatabase.withDatabase(db)).findAll();
    expect(npcs, isNotEmpty);
  });

  test('num banco novo a V36 cria a conquista', () async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        singleInstance: false,
        version: kMigrations.length,
        onCreate: (db, _) => LocalDatabase.migrate(db, 0, kMigrations.length),
      ),
    );
    addTearDown(db.close);
    final rows = await db.query(
      'conquista',
      where: 'id = ?',
      whereArgs: [logicaPhase.achievementId],
    );
    expect(rows.single['nome'], 'Fluxo Encerrado');

    final repo = ConquistaRepository(LocalDatabase.withDatabase(db));
    final beforeUnlock = await repo.findAll();
    for (final secretId in kSecretEasterEggAchievementIds) {
      expect(
        beforeUnlock.any((c) => c.id == secretId),
        isFalse,
        reason: 'Easter egg secreto $secretId não deve aparecer listado antes de ser desbloqueado',
      );
    }
    expect(
      beforeUnlock.any((c) => c.id == kAllEasterEggsAchievementId && !c.desbloqueada),
      isTrue,
      reason: 'A conquista 5 deve aparecer listada como bloqueada no mural',
    );

    final game = HubGame(conquistaRepository: repo);
    final buildingIds = ['biblioteca', 'espo', 'dce', 'predio_84'];
    for (var i = 0; i < buildingIds.length; i++) {
      final bId = buildingIds[i];
      game.currentIndoorBuilding.value = kHubBuildings.firstWhere((b) => b.id == bId);
      await game.triggerIndoorEasterEgg();

      final expectedId = kIndoorEasterEggAchievementByBuildingId[bId]!;
      expect(game.unlockedAchievement.value?.id, expectedId);

      if (i < buildingIds.length - 1) {
        // Conclui a animação da conquista atual; ainda não deve disparar a conquista 5.
        game.unlockedAchievement.value = null;
        await Future<void>.delayed(Duration.zero);
        expect(game.unlockedAchievement.value, isNull);
      } else {
        // No 4º (último) easter egg, a animação atual ainda é a do 4º;
        // somente quando ela termina (volta a null) a animação da conquista 5 entra.
        expect(game.unlockedAchievement.value?.id, kSistemasEasterEggAchievementId);
        expect(game.unlockedAchievement.value?.logo, 'assets/achievements/conquista_easter4.png');
        game.unlockedAchievement.value = null;
        await Future<void>.delayed(Duration.zero);
        expect(game.unlockedAchievement.value?.id, kAllEasterEggsAchievementId);
        expect(game.unlockedAchievement.value?.logo, 'assets/achievements/conquista_easter_5.png');
      }
    }

    final afterUnlock = await repo.findAll();
    for (final secretId in kSecretEasterEggAchievementIds) {
      expect(
        afterUnlock.any((c) => c.id == secretId && c.desbloqueada),
        isTrue,
        reason: 'Easter egg $secretId deve aparecer listado após desbloqueado',
      );
    }
    expect(
      afterUnlock.any((c) => c.id == kAllEasterEggsAchievementId && c.desbloqueada),
      isTrue,
      reason: 'A conquista 5 deve estar desbloqueada após encontrar todos os 4 easter eggs',
    );
  });
}

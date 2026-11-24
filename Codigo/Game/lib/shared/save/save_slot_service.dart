// Sistema de 3 slots de save isolados (SQLite + SharedPreferences por slot)
// com serialização completa para sincronização com o Backend (/v1/save-slot).

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../hub/inventory/hub_inventory.dart';
import '../../hub/time/hub_time.dart';
import '../database/local_database.dart';
import '../database/quiz_repository.dart';
import '../database/sync_pendente_repository.dart';
import '../player/playable_character.dart';
import '../progression/progression_service.dart';

const int kSaveSlotCount = 3;

@immutable
class SaveSlotInfo {
  const SaveSlotInfo({
    required this.slot,
    required this.occupied,
    this.characterId = 'hero',
    this.coins = 0,
    this.beatenPhases = 0,
    this.dayLabel = 'SEG 08:00',
    this.completed = false,
    this.updatedAtMs,
  });

  final int slot;
  final bool occupied;
  final String characterId;
  final int coins;
  final int beatenPhases;
  final String dayLabel;
  final bool completed;
  final int? updatedAtMs;

  PlayableCharacter get character {
    for (final c in kPlayableCharacters) {
      if (c.id == characterId) return c;
    }
    return kPlayableCharacters.first;
  }

  String get periodLabel {
    if (completed || beatenPhases >= 4) return 'FORMADO (4/4)';
    final currentPeriod = (beatenPhases + 1).clamp(1, 4);
    return '$currentPeriodº PERÍODO ($beatenPhases/4)';
  }
}

class SaveSlotService extends ChangeNotifier {
  SaveSlotService._();

  static final SaveSlotService instance = SaveSlotService._();

  static const String _activeSlotKey = 'save.active_slot';

  static const String _metaOccupied = 'meta.occupied';
  static const String _metaCharacterId = 'meta.character_id';
  static const String _metaCoins = 'meta.coins';
  static const String _metaBeaten = 'meta.beaten';
  static const String _metaDayLabel = 'meta.day_label';
  static const String _metaCompleted = 'meta.completed';
  static const String _metaUpdatedAt = 'meta.updated_at';
  static const String _metaDirty = 'meta.dirty';
  static const String _metaPendingDelete = 'meta.pending_delete';
  static const String _metaCachedStateJson = 'meta.cached_state_json';

  int _activeSlot = 1;

  int get activeSlot => _activeSlot;

  /// Prefixa uma chave de SharedPreferences com o slot ativo.
  String key(String base) => keyFor(_activeSlot, base);

  /// Prefixa uma chave de SharedPreferences com um slot específico.
  String keyFor(int slot, String base) => 'slot${slot.clamp(1, kSaveSlotCount)}.$base';

  void setActiveSlotSync(int slot) {
    final clamped = slot.clamp(1, kSaveSlotCount);
    if (_activeSlot == clamped) return;
    _activeSlot = clamped;
    notifyListeners();
  }

  /// Inicializa o serviço no arranque do app apontando o SQLite para o último slot usado.
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _activeSlot = (prefs.getInt(_activeSlotKey) ?? 1).clamp(1, kSaveSlotCount);
    } catch (_) {
      _activeSlot = 1;
    }
    await LocalDatabase.instance.useDatabase(LocalDatabase.databaseNameForSlot(_activeSlot));
  }

  /// Lê o resumo dos 3 slots para exibição na tela de seleção de save.
  Future<List<SaveSlotInfo>> loadSummaries() async {
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {}
    final list = <SaveSlotInfo>[];
    for (var slot = 1; slot <= kSaveSlotCount; slot++) {
      final occupied = prefs?.getBool(keyFor(slot, _metaOccupied)) ?? false;
      if (!occupied) {
        list.add(SaveSlotInfo(slot: slot, occupied: false));
      } else {
        list.add(
          SaveSlotInfo(
            slot: slot,
            occupied: true,
            characterId: prefs?.getString(keyFor(slot, _metaCharacterId)) ??
                kPlayableCharacters.first.id,
            coins: prefs?.getInt(keyFor(slot, _metaCoins)) ?? 0,
            beatenPhases: (prefs?.getInt(keyFor(slot, _metaBeaten)) ?? 0).clamp(0, 4),
            dayLabel: prefs?.getString(keyFor(slot, _metaDayLabel)) ?? 'SEG 08:00',
            completed: prefs?.getBool(keyFor(slot, _metaCompleted)) ?? false,
            updatedAtMs: prefs?.getInt(keyFor(slot, _metaUpdatedAt)),
          ),
        );
      }
    }
    return list;
  }

  /// Ativa um slot existente, troca o banco SQLite, aplica cache remoto pendente (se houver)
  /// e recarrega todos os serviços em memória.
  Future<void> selectAndLoadSlot(int slot) async {
    final target = slot.clamp(1, kSaveSlotCount);
    _activeSlot = target;
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_activeSlotKey, target);
    } catch (_) {}
    await LocalDatabase.instance.useDatabase(LocalDatabase.databaseNameForSlot(target));

    final cachedJson = prefs?.getString(keyFor(target, _metaCachedStateJson));
    if (cachedJson != null && cachedJson.isNotEmpty) {
      await _hydrateActiveSlotFromStateJson(
        target,
        cachedJson,
        coins: prefs?.getInt(keyFor(target, _metaCoins)) ?? 0,
      );
      await prefs?.remove(keyFor(target, _metaCachedStateJson));
    }

    await SelectedCharacterService.instance.load();
    await HubInventoryService.instance.load();
    await ProgressionService.instance.resetSession();
    PerfilRepository.saldoAtualizado.value++;
    notifyListeners();
  }

  /// Inicia uma nova campanha limpa no [slot] escolhido com o [character] selecionado.
  Future<void> startNewGameInSlot(int slot, PlayableCharacter character) async {
    final target = slot.clamp(1, kSaveSlotCount);
    await deleteSlot(target, markRemoteDelete: false);
    _activeSlot = target;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_activeSlotKey, target);
      await prefs.remove(keyFor(target, _metaPendingDelete));
    } catch (_) {}
    await LocalDatabase.instance.useDatabase(LocalDatabase.databaseNameForSlot(target));
    await SelectedCharacterService.instance.selectAndSave(character);
    await saveActiveSummary(
      characterId: character.id,
      coins: 0,
      beatenPhases: 0,
      dayLabel: 'SEG 08:00',
      completed: false,
      markDirty: true,
    );
    await HubInventoryService.instance.load();
    await ProgressionService.instance.resetSession();
    PerfilRepository.saldoAtualizado.value++;
    notifyListeners();
    SyncPendenteRepository.avisar();
  }

  /// Apaga completamente um slot (banco SQLite + chaves SharedPreferences + marca exclusão no Backend).
  Future<void> deleteSlot(int slot, {bool markRemoteDelete = true}) async {
    final target = slot.clamp(1, kSaveSlotCount);
    await LocalDatabase.instance.deleteDatabaseFile(LocalDatabase.databaseNameForSlot(target));
    try {
      final prefs = await SharedPreferences.getInstance();
      final prefix = 'slot$target.';
      final keysToRemove = prefs.getKeys().where((k) => k.startsWith(prefix)).toList();
      for (final k in keysToRemove) {
        await prefs.remove(k);
      }
      if (markRemoteDelete) {
        await prefs.setBool(keyFor(target, _metaPendingDelete), true);
      }
    } catch (_) {}

    if (target == _activeSlot) {
      await HubInventoryService.instance.clearAll();
      SelectedCharacterService.instance.reset();
      await ProgressionService.instance.resetSession();
      PerfilRepository.saldoAtualizado.value++;
    }
    notifyListeners();
    if (markRemoteDelete) {
      SyncPendenteRepository.avisar();
    }
  }

  /// Limpa todos os 3 slots locais sem marcar deleção remota (usado ao trocar de conta).
  Future<void> clearAllLocalSlots() async {
    for (var s = 1; s <= kSaveSlotCount; s++) {
      await deleteSlot(s, markRemoteDelete: false);
    }
  }

  /// Atualiza os metadados do slot ativo (usado para o resumo na tela de slots e sync).
  Future<void> saveActiveSummary({
    String? characterId,
    int? coins,
    int? beatenPhases,
    String? dayLabel,
    bool? completed,
    bool markDirty = true,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key(_metaOccupied), true);
      await prefs.remove(key(_metaPendingDelete));
      if (characterId != null) {
        await prefs.setString(key(_metaCharacterId), characterId);
      }
      if (coins != null) {
        await prefs.setInt(key(_metaCoins), coins);
      }
      if (beatenPhases != null) {
        await prefs.setInt(key(_metaBeaten), beatenPhases.clamp(0, 4));
      }
      if (dayLabel != null) {
        await prefs.setString(key(_metaDayLabel), dayLabel);
      }
      if (completed != null) {
        await prefs.setBool(key(_metaCompleted), completed);
      }
      await prefs.setInt(key(_metaUpdatedAt), DateTime.now().millisecondsSinceEpoch);
      if (markDirty) {
        await prefs.setBool(key(_metaDirty), true);
      }
    } catch (_) {}
    if (markDirty) {
      SyncPendenteRepository.avisar();
    }
  }

  /// Sincroniza o resumo do slot ativo a partir do estado atual do jogo.
  Future<void> syncActiveSummaryFromState({
    HubClock? clock,
    bool? completed,
    bool markDirty = true,
  }) async {
    final coins = await const PerfilRepository().saldo();
    final prog = ProgressionService.instance;
    final beaten = prog.ordem.where(prog.concluida).length;
    final dayLabel = clock == null ? null : '${clock.value.dayLabel} ${clock.value.label}';
    await saveActiveSummary(
      characterId: SelectedCharacterService.instance.current.id,
      coins: coins,
      beatenPhases: beaten,
      dayLabel: dayLabel,
      completed: completed ?? (beaten >= 4),
      markDirty: markDirty,
    );
  }

  Future<bool> isSlotPendingDelete(int slot) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(keyFor(slot, _metaPendingDelete)) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> clearSlotPendingDelete(int slot) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(keyFor(slot, _metaPendingDelete));
    } catch (_) {}
  }

  Future<bool> isSlotDirty(int slot) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getBool(keyFor(slot, _metaOccupied)) ?? false) &&
          (prefs.getBool(keyFor(slot, _metaDirty)) ?? false);
    } catch (_) {
      return false;
    }
  }

  Future<void> clearSlotDirty(int slot, {int? remoteUpdatedAtMs}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(keyFor(slot, _metaDirty), false);
      if (remoteUpdatedAtMs != null) {
        await prefs.setInt(keyFor(slot, _metaUpdatedAt), remoteUpdatedAtMs);
      }
    } catch (_) {}
  }

  /// Monta o DTO completo para `PUT /v1/save-slot/{slot}` a partir do slot ativo.
  Future<Map<String, dynamic>?> buildUpsertDtoForActiveSlot({LocalDatabase? dbOverride}) async {
    final slot = _activeSlot;
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {}
    final occupied = prefs?.getBool(keyFor(slot, _metaOccupied)) ?? false;
    if (!occupied) return null;

    final db = await (dbOverride ?? LocalDatabase.instance).database;
    var coins = prefs?.getInt(keyFor(slot, _metaCoins)) ?? 0;
    final progressos = <Map<String, dynamic>>[];
    final conquistasMap = <String, String?>{};
    final respostasMap = <String, String>{};

    if (db != null) {
      final perfilRows = await db.query('perfil', columns: ['saldo'], limit: 1);
      if (perfilRows.isNotEmpty) {
        coins = (perfilRows.first['saldo'] as num?)?.toInt() ?? coins;
      }
      for (final row in await db.query('progresso')) {
        progressos.add({
          'idFase': row['id_fase'] as String,
          'data': row['data'] as String?,
          'quantidadeMortes': (row['quantidade_mortes'] as num?)?.toInt() ?? 0,
        });
      }
      for (final row in await db.query('player_conquista')) {
        conquistasMap[row['id_conquista'] as String] = row['data'] as String?;
      }
      for (final row in await db.query('resposta')) {
        respostasMap[row['id_pergunta'] as String] = row['id_alternativa'] as String;
      }
    }

    final characterId = prefs?.getString(keyFor(slot, 'player.character.id')) ??
        prefs?.getString(keyFor(slot, _metaCharacterId)) ??
        SelectedCharacterService.instance.current.id;
    final beaten = progressos.isNotEmpty
        ? progressos.length
        : (prefs?.getInt(keyFor(slot, _metaBeaten)) ?? 0);
    final dayLabel = prefs?.getString(keyFor(slot, _metaDayLabel)) ?? 'SEG 08:00';
    final completed = (prefs?.getBool(keyFor(slot, _metaCompleted)) ?? false) || beaten >= 4;

    final stateMap = <String, dynamic>{
      'characterId': characterId,
      'coins': coins,
      'progressos': progressos,
      'conquistas': conquistasMap,
      'respostas': respostasMap,
      'inventoryItems': prefs?.getString(keyFor(slot, 'hub.inventory.items')),
      'equippedSword': prefs?.getString(keyFor(slot, 'hub.inventory.equipped_sword')),
      'consumedHp': prefs?.getInt(keyFor(slot, 'hub.inventory.consumed_hp')) ?? 0,
      'questsCompleted': prefs?.getStringList(keyFor(slot, 'hub.quests.completed')) ?? const <String>[],
      'questActive': prefs?.getString(keyFor(slot, 'hub.quests.active')),
      'questHasItem': prefs?.getBool(keyFor(slot, 'hub.quests.has_item')) ?? false,
      'questGiverTiers': prefs?.getStringList(keyFor(slot, 'hub.quests.giver_tiers')) ?? const <String>[],
      'clockDay': prefs?.getInt(keyFor(slot, 'hub.clock.day')),
      'clockMinutes': prefs?.getDouble(keyFor(slot, 'hub.clock.minutes')),
      'playerX': prefs?.getDouble(keyFor(slot, 'hub.player.x')),
      'playerY': prefs?.getDouble(keyFor(slot, 'hub.player.y')),
      'introSeen': prefs?.getBool(keyFor(slot, 'hub.intro.seen')) ?? false,
      'lessonsSeen': prefs?.getStringList(keyFor(slot, 'hub.lessons.seen')) ?? const <String>[],
      'reveladas': prefs?.getStringList(keyFor(slot, 'progressao.reveladas')) ?? const <String>[],
    };

    return {
      'personagemId': characterId,
      'saldo': coins < 0 ? 0 : coins,
      'fasesVencidas': beaten,
      'diaLabel': dayLabel,
      'concluido': completed,
      'estadoJson': jsonEncode(stateMap),
      'conquistasDesbloqueadas': conquistasMap.keys.toList(),
    };
  }

  /// Aplica a lista de slots vindos de `GET /v1/save-slot` no aparelho.
  Future<void> applyRemoteSlots(List<Map<String, dynamic>> remoteSlots) async {
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {}
    if (prefs == null) return;

    final remoteBySlot = <int, Map<String, dynamic>>{};
    for (final r in remoteSlots) {
      final s = (r['slot'] as num?)?.toInt();
      if (s != null && s >= 1 && s <= kSaveSlotCount) {
        remoteBySlot[s] = r;
      }
    }

    for (var slot = 1; slot <= kSaveSlotCount; slot++) {
      final pendingDelete = prefs.getBool(keyFor(slot, _metaPendingDelete)) ?? false;
      final dirty = prefs.getBool(keyFor(slot, _metaDirty)) ?? false;
      if (pendingDelete || dirty) continue;

      final remote = remoteBySlot[slot];
      if (remote == null) continue;

      final remoteTs = DateTime.tryParse(remote['atualizadoEm'] as String? ?? '')
              ?.millisecondsSinceEpoch ??
          DateTime.now().millisecondsSinceEpoch;
      final localOccupied = prefs.getBool(keyFor(slot, _metaOccupied)) ?? false;
      final localTs = prefs.getInt(keyFor(slot, _metaUpdatedAt)) ?? 0;

      if (localOccupied && localTs >= remoteTs) continue;

      final characterId = (remote['personagemId'] as String?) ?? 'hero';
      final coins = (remote['saldo'] as num?)?.toInt() ?? 0;
      final beaten = (remote['fasesVencidas'] as num?)?.toInt() ?? 0;
      final dayLabel = (remote['diaLabel'] as String?) ?? 'SEG 08:00';
      final completed = (remote['concluido'] as bool?) ?? false;
      final estadoJson = (remote['estadoJson'] as String?) ?? '{}';

      await prefs.setBool(keyFor(slot, _metaOccupied), true);
      await prefs.setString(keyFor(slot, _metaCharacterId), characterId);
      await prefs.setString(keyFor(slot, 'player.character.id'), characterId);
      await prefs.setInt(keyFor(slot, _metaCoins), coins);
      await prefs.setInt(keyFor(slot, _metaBeaten), beaten);
      await prefs.setString(keyFor(slot, _metaDayLabel), dayLabel);
      await prefs.setBool(keyFor(slot, _metaCompleted), completed);
      await prefs.setInt(keyFor(slot, _metaUpdatedAt), remoteTs);
      await prefs.setBool(keyFor(slot, _metaDirty), false);

      await _writeSlotPrefsFromStateJson(prefs, slot, estadoJson);

      if (slot == _activeSlot) {
        await _hydrateActiveSlotFromStateJson(slot, estadoJson, coins: coins);
        await SelectedCharacterService.instance.load();
        await HubInventoryService.instance.load();
        await ProgressionService.instance.resetSession();
        PerfilRepository.saldoAtualizado.value++;
      } else {
        await prefs.setString(keyFor(slot, _metaCachedStateJson), estadoJson);
      }
    }
    notifyListeners();
  }

  Future<void> _writeSlotPrefsFromStateJson(
    SharedPreferences prefs,
    int slot,
    String estadoJson,
  ) async {
    try {
      final decoded = jsonDecode(estadoJson);
      if (decoded is! Map) return;

      Future<void> setOrRemoveString(String base, Object? v) async {
        if (v is String && v.isNotEmpty) {
          await prefs.setString(keyFor(slot, base), v);
        } else {
          await prefs.remove(keyFor(slot, base));
        }
      }

      await setOrRemoveString('hub.inventory.items', decoded['inventoryItems']);
      await setOrRemoveString('hub.inventory.equipped_sword', decoded['equippedSword']);
      await prefs.setInt(
        keyFor(slot, 'hub.inventory.consumed_hp'),
        (decoded['consumedHp'] as num?)?.toInt() ?? 0,
      );

      final questsCompleted = (decoded['questsCompleted'] as List?)?.whereType<String>().toList() ?? const <String>[];
      await prefs.setStringList(keyFor(slot, 'hub.quests.completed'), questsCompleted);
      await setOrRemoveString('hub.quests.active', decoded['questActive']);
      await prefs.setBool(keyFor(slot, 'hub.quests.has_item'), decoded['questHasItem'] == true);
      final giverTiers = (decoded['questGiverTiers'] as List?)?.whereType<String>().toList() ?? const <String>[];
      await prefs.setStringList(keyFor(slot, 'hub.quests.giver_tiers'), giverTiers);

      if (decoded['clockDay'] case final num d) {
        await prefs.setInt(keyFor(slot, 'hub.clock.day'), d.toInt());
      }
      if (decoded['clockMinutes'] case final num m) {
        await prefs.setDouble(keyFor(slot, 'hub.clock.minutes'), m.toDouble());
      }
      if (decoded['playerX'] case final num px) {
        await prefs.setDouble(keyFor(slot, 'hub.player.x'), px.toDouble());
      } else {
        await prefs.remove(keyFor(slot, 'hub.player.x'));
      }
      if (decoded['playerY'] case final num py) {
        await prefs.setDouble(keyFor(slot, 'hub.player.y'), py.toDouble());
      } else {
        await prefs.remove(keyFor(slot, 'hub.player.y'));
      }
      await prefs.setBool(keyFor(slot, 'hub.intro.seen'), decoded['introSeen'] == true);
      final lessonsSeen = (decoded['lessonsSeen'] as List?)?.whereType<String>().toList() ?? const <String>[];
      await prefs.setStringList(keyFor(slot, 'hub.lessons.seen'), lessonsSeen);
      final reveladas = (decoded['reveladas'] as List?)?.whereType<String>().toList() ?? const <String>[];
      await prefs.setStringList(keyFor(slot, 'progressao.reveladas'), reveladas);
    } catch (_) {}
  }

  Future<void> _hydrateActiveSlotFromStateJson(
    int slot,
    String estadoJson, {
    required int coins,
  }) async {
    final db = await LocalDatabase.instance.database;
    if (db == null) return;
    try {
      final decoded = jsonDecode(estadoJson);
      if (decoded is! Map) return;

      await db.transaction((txn) async {
        await txn.update('perfil', {'saldo': coins < 0 ? 0 : coins});
        await txn.delete('progresso');
        await txn.delete('player_conquista');
        await txn.delete('resposta');

        if (decoded['progressos'] case final List progressos) {
          for (final item in progressos) {
            if (item is! Map) continue;
            final idFase = item['idFase'] as String?;
            if (idFase == null) continue;
            final data = (item['data'] as String?) ?? DateTime.now().toUtc().toIso8601String();
            final mortes = (item['quantidadeMortes'] as num?)?.toInt() ?? 0;
            await txn.rawInsert(
              'INSERT OR REPLACE INTO progresso (id_fase, data, quantidade_mortes) '
              'SELECT id, ?, ? FROM fase WHERE id = ?',
              [data, mortes, idFase],
            );
          }
        }

        if (decoded['conquistas'] case final Map conquistas) {
          for (final entry in conquistas.entries) {
            final idConquista = entry.key.toString();
            final data = (entry.value as String?) ?? DateTime.now().toUtc().toIso8601String();
            await txn.rawInsert(
              'INSERT OR REPLACE INTO player_conquista (id_conquista, data) '
              'SELECT id, ? FROM conquista WHERE id = ?',
              [data, idConquista],
            );
          }
        }

        if (decoded['respostas'] case final Map respostas) {
          for (final entry in respostas.entries) {
            final idPergunta = entry.key.toString();
            final idAlternativa = entry.value?.toString();
            if (idAlternativa == null) continue;
            await txn.rawInsert(
              'INSERT OR REPLACE INTO resposta (id_pergunta, id_alternativa) '
              'SELECT id_pergunta, id FROM alternativa WHERE id = ? AND id_pergunta = ?',
              [idAlternativa, idPergunta],
            );
          }
        }
      });
    } catch (_) {}
  }
}

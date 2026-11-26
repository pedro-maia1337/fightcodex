import 'local_database.dart';
import 'sync_pendente_repository.dart';

const String kClaudeEasterEggAchievementId = 'c3000001-7d3b-4e91-8a52-6c0f9e2b4d01';
const String kHeroEasterEggAchievementId = 'c3000002-7d3b-4e91-8a52-6c0f9e2b4d02';
const String kSinucaEasterEggAchievementId = 'c3000003-7d3b-4e91-8a52-6c0f9e2b4d03';
const String kSistemasEasterEggAchievementId = 'c3000004-7d3b-4e91-8a52-6c0f9e2b4d04';
const String kAllEasterEggsAchievementId = 'c3000005-7d3b-4e91-8a52-6c0f9e2b4d05';

/// Mapa de `HubBuilding.id` para a conquista secreta (`type="egg"`) daquela interna.
const Map<String, String> kIndoorEasterEggAchievementByBuildingId = {
  'biblioteca': kClaudeEasterEggAchievementId,
  'espo': kHeroEasterEggAchievementId,
  'dce': kSinucaEasterEggAchievementId,
  'predio_84': kSistemasEasterEggAchievementId,
};

const Set<String> kSecretEasterEggAchievementIds = {
  kClaudeEasterEggAchievementId,
  kHeroEasterEggAchievementId,
  kSinucaEasterEggAchievementId,
  kSistemasEasterEggAchievementId,
};

const Set<String> kSecretEasterEggLogos = {
  'assets/achievements/conquista_easter.png',
  'assets/achievements/conquista_easter_2.png',
  'assets/achievements/conquista_easter_3.png',
  'assets/achievements/conquista_easter4.png',
};

class Conquista {
  const Conquista({
    required this.id,
    required this.nome,
    this.descricao,
    this.logo,
    this.data,
  });

  factory Conquista.fromRow(Map<String, Object?> row) => Conquista(
        id: row['id']! as String,
        nome: row['nome']! as String,
        descricao: row['descricao'] as String?,
        logo: row['logo'] as String?,
        data: DateTime.tryParse(row['data'] as String? ?? '')?.toLocal(),
      );

  final String id;
  final String nome;
  final String? descricao;

  /// Caminho do ícone no asset bundle.
  final String? logo;

  /// Quando o jogador ganhou a conquista; null enquanto bloqueada.
  final DateTime? data;

  bool get desbloqueada => data != null;

  /// Conquista secreta (easter egg individual): não aparece listada antes de ser desbloqueada.
  /// A conquista 5 ([kAllEasterEggsAchievementId]) aparece listada normalmente como bloqueada.
  bool get isSecretEasterEgg =>
      kSecretEasterEggAchievementIds.contains(id) ||
      (logo != null && kSecretEasterEggLogos.contains(logo));
}

class ConquistaRepository {
  const ConquistaRepository([this._db]);

  final LocalDatabase? _db;

  static const String _select = '''
    SELECT c.id, c.nome, c.descricao, c.logo, pc.data
    FROM conquista c
    LEFT JOIN player_conquista pc ON pc.id_conquista = c.id''';

  Future<List<Conquista>> findAll({bool includeLockedSecrets = false}) async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return const [];
    final rows = await db.rawQuery('$_select ORDER BY c.nome');
    final all = rows.map(Conquista.fromRow);
    if (includeLockedSecrets) return all.toList();
    return all.where((c) => !c.isSecretEasterEgg || c.desbloqueada).toList();
  }

  /// Registra que o jogador ganhou a conquista [id]. Devolve a conquista só
  /// se ela foi ganha agora; null se já era dele (ou não existe).
  Future<Conquista?> unlock(String id) async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return null;
    final unlocked = await db.transaction((txn) async {
      final before = await txn.rawQuery('$_select WHERE c.id = ?', [id]);
      if (before.isEmpty || before.first['data'] != null) return null;
      await txn.insert('player_conquista', {'id_conquista': id});
      await SyncPendenteRepository.marcar(txn, TipoPendente.conquista, id);
      final after = await txn.rawQuery('$_select WHERE c.id = ?', [id]);
      return Conquista.fromRow(after.first);
    });
    if (unlocked != null) SyncPendenteRepository.avisar();
    return unlocked;
  }
}

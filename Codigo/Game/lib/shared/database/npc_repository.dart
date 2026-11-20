import 'local_database.dart';

class Npc {
  const Npc({required this.id, required this.nome, required this.x, required this.y});

  factory Npc.fromRow(Map<String, Object?> row) => Npc(
        id: row['id']! as String,
        nome: row['nome']! as String,
        x: (row['x']! as num).toDouble(),
        y: (row['y']! as num).toDouble(),
      );

  final String id;
  final String nome;
  final double x;
  final double y;
}

class NpcRepository {
  const NpcRepository([this._db]);

  final LocalDatabase? _db;

  Future<List<Npc>> findAll() async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return const [];
    final rows = await db.query('npc', orderBy: 'nome');
    final seen = <String>{};
    final result = <Npc>[];
    for (final row in rows) {
      final npc = Npc.fromRow(row);
      if (seen.add(npc.nome.trim().toLowerCase())) {
        result.add(npc);
      }
    }
    return result;
  }
}

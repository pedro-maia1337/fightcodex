import 'package:flutter/foundation.dart' show ValueNotifier;

import 'local_database.dart';
import 'sync_pendente_repository.dart';

class Alternativa {
  const Alternativa({required this.id, required this.texto, required this.correta});

  factory Alternativa.fromRow(Map<String, Object?> row) => Alternativa(
        id: row['id']! as String,
        texto: row['texto']! as String,
        correta: row['correta'] == 1,
      );

  final String id;
  final String texto;
  final bool correta;
}

class Pergunta {
  const Pergunta({
    required this.id,
    required this.conteudo,
    required this.alternativas,
    this.explicacao,
  });

  final String id;
  final String conteudo;

  /// Comentário do professor mostrado na correção.
  final String? explicacao;
  final List<Alternativa> alternativas;
}

class Quiz {
  const Quiz({required this.id, required this.nome, required this.perguntas});

  final String id;
  final String nome;
  final List<Pergunta> perguntas;
}

class QuizRepository {
  const QuizRepository([this._db]);

  final LocalDatabase? _db;

  /// Prova do professor [npcId], com perguntas e alternativas na ordem em
  /// que foram cadastradas. Null se o professor não tem prova.
  Future<Quiz?> findByNpc(String npcId) async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return null;
    final quizzes = await db.query('quiz', where: 'id_npc = ?', whereArgs: [npcId], orderBy: 'rowid', limit: 1);
    if (quizzes.isEmpty) return null;
    final quiz = quizzes.first;
    final quizId = quiz['id']! as String;
    final perguntas = await db.query('pergunta', where: 'id_quiz = ?', whereArgs: [quizId], orderBy: 'rowid');
    final alternativas = await db.rawQuery(
      '''
      SELECT a.id, a.id_pergunta, a.texto, a.correta
      FROM alternativa a
      JOIN pergunta p ON p.id = a.id_pergunta
      WHERE p.id_quiz = ?
      ORDER BY a.rowid''',
      [quizId],
    );
    final porPergunta = <String, List<Alternativa>>{};
    for (final row in alternativas) {
      porPergunta.putIfAbsent(row['id_pergunta']! as String, () => []).add(Alternativa.fromRow(row));
    }
    return Quiz(
      id: quizId,
      nome: quiz['nome']! as String,
      perguntas: [
        for (final row in perguntas)
          Pergunta(
            id: row['id']! as String,
            conteudo: row['conteudo']! as String,
            explicacao: row['explicacao'] as String?,
            alternativas: porPergunta[row['id']] ?? const [],
          ),
      ],
    );
  }

  /// Guarda a última tentativa: [respostas] liga cada pergunta à alternativa
  /// marcada. Perguntas em branco ficam sem resposta.
  Future<void> saveAnswers(Quiz quiz, Map<String, String> respostas) async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return;
    await db.transaction((txn) async {
      for (final pergunta in quiz.perguntas) {
        final alternativa = respostas[pergunta.id];
        if (alternativa == null) {
          await txn.delete('resposta', where: 'id_pergunta = ?', whereArgs: [pergunta.id]);
        } else {
          await txn.rawInsert(
            'INSERT OR REPLACE INTO resposta (id_pergunta, id_alternativa) VALUES (?, ?)',
            [pergunta.id, alternativa],
          );
        }
        await SyncPendenteRepository.marcar(txn, TipoPendente.resposta, pergunta.id);
      }
    });
    SyncPendenteRepository.avisar();
  }

  /// Acertos da última tentativa salva, ou null se o jogador nunca entregou.
  Future<int?> lastScore(String quizId) async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return null;
    final rows = await db.rawQuery(
      '''
      SELECT COUNT(*) AS respondidas, COALESCE(SUM(a.correta), 0) AS acertos
      FROM resposta r
      JOIN pergunta p ON p.id = r.id_pergunta
      JOIN alternativa a ON a.id = r.id_alternativa
      WHERE p.id_quiz = ?''',
      [quizId],
    );
    final row = rows.first;
    if (row['respondidas'] == 0) return null;
    return (row['acertos']! as num).toInt();
  }

  /// Nomes dos professores cuja prova já foi aprovada (nota >= [passingGrade] de 10).
  Future<Set<String>> passedProfessorNames({int passingGrade = 6}) async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return const {};
    final rows = await db.rawQuery('''
      SELECT n.nome AS nome,
             COUNT(DISTINCT p.id) AS total,
             COALESCE(SUM(CASE WHEN a.correta = 1 THEN 1 ELSE 0 END), 0) AS acertos
      FROM quiz q
      JOIN npc n ON n.id = q.id_npc
      JOIN pergunta p ON p.id_quiz = q.id
      LEFT JOIN resposta r ON r.id_pergunta = p.id
      LEFT JOIN alternativa a ON a.id = r.id_alternativa
      GROUP BY q.id, n.nome
    ''');
    final passed = <String>{};
    for (final row in rows) {
      final total = (row['total'] as num?)?.toInt() ?? 0;
      final acertos = (row['acertos'] as num?)?.toInt() ?? 0;
      if (total > 0 && acertos * 10 >= total * passingGrade) {
        final nome = row['nome'] as String?;
        if (nome != null) passed.add(nome);
      }
    }
    return passed;
  }
}

class PerfilRepository {
  const PerfilRepository([this._db]);

  /// Notifica o HUD de moedas sempre que o saldo local é alterado (ex.: mini-missões).
  static final ValueNotifier<int> saldoAtualizado = ValueNotifier(0);

  final LocalDatabase? _db;

  Future<String?> nome() async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return null;
    final rows = await db.query('perfil', columns: ['nome'], limit: 1);
    return rows.isEmpty ? null : rows.first['nome'] as String?;
  }

  Future<int> saldo() async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return 0;
    final rows = await db.query('perfil', columns: ['saldo'], limit: 1);
    return rows.isEmpty ? 0 : (rows.first['saldo'] as int? ?? 0);
  }

  Future<int> adicionarSaldo(int valor) async {
    if (valor <= 0) return saldo();
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return 0;
    await db.rawUpdate('UPDATE perfil SET saldo = saldo + ?', [valor]);
    saldoAtualizado.value++;
    return saldo();
  }

  Future<bool> gastarSaldo(int valor) async {
    if (valor <= 0) return false;
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return false;
    final atual = await saldo();
    if (atual < valor) return false;
    await db.rawUpdate('UPDATE perfil SET saldo = MAX(0, saldo - ?)', [valor]);
    saldoAtualizado.value++;
    return true;
  }
}

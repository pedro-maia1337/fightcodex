import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:linked_list_first_phase/shared/database/conquista_repository.dart';
import 'package:linked_list_first_phase/shared/database/local_database.dart';
import 'package:linked_list_first_phase/shared/database/quiz_repository.dart';
import 'package:linked_list_first_phase/shared/database/sync_pendente_repository.dart';
import 'package:linked_list_first_phase/shared/sync/fightcodex_api.dart';
import 'package:linked_list_first_phase/shared/sync/sync_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _conquista = '79e72daa-af8b-4a95-b558-2e3d29a1f3fe';
const _quizArvore = '059b7ee0-44b3-418a-bcd2-596082d8bfc9';
const _npcMax = '6d1f3c2a-8b4e-4f7a-9c5d-2e8b7a1f4c30';
const _pergunta = 'c11cfc48-548f-445b-80a1-6550669d7e22';
const _certa = '15effc82-4672-409b-a286-a164ee9483bb';
const _errada = 'fb5309f6-d25f-450b-b86c-ca5b77b37406';

class _FakeApi {
  bool online = true;
  String conta = 'conta-1';
  final conquistas = <String, String>{};
  final respostas = <String, String>{};
  final pedidos = <String>[];

  late final client = MockClient(_handle);

  Future<http.Response> _handle(http.Request request) async {
    if (!online) throw http.ClientException('sem rede', request.url);
    final path = request.url.path;
    final pedido = '${request.method} $path';
    pedidos.add(pedido);
    final body = request.body.isEmpty ? null : jsonDecode(request.body) as Map<String, dynamic>;
    http.Response json(Object? value, [int status = 200]) => http.Response(
      jsonEncode(value),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    http.Response texto(String value, int status) =>
        http.Response.bytes(utf8.encode(value), status, headers: {'content-type': 'text/plain;charset=UTF-8'});
    http.Response page(List<Object> content) => json({
      'content': content,
      'page': {'size': 100, 'number': 0, 'totalElements': content.length, 'totalPages': 1},
    });

    if (pedido == 'POST /v1/auth/login') {
      return body!['senha'] == 'senha123' ? json({'token': 'jwt-$conta'}) : texto('E-mail ou senha inválidos', 401);
    }
    if (request.headers['Authorization'] != 'Bearer jwt-$conta') return http.Response('', 401);
    switch (pedido) {
      case 'GET /v1/player/me':
        return json({'id': conta, 'nome': 'Ana', 'email': 'ana@puc.br', 'saldo': 30});
      case 'GET /v1/player-conquista':
        return page([
          for (final e in conquistas.entries) {'idConquista': e.key, 'data': e.value},
        ]);
      case 'POST /v1/player-conquista':
        final id = body!['idConquista'] as String;
        if (id != _conquista) return texto('Conquista não encontrada', 404);
        if (conquistas.containsKey(id)) return texto('Esta conquista já foi desbloqueada.', 409);
        conquistas[id] = '2026-10-21T10:00:00-03:00';
        return json({'idConquista': id}, 201);
      case 'GET /v1/resposta':
        return page([
          for (final e in respostas.entries) {'idPergunta': e.key, 'idAlternativa': e.value},
        ]);
      case 'POST /v1/resposta':
        final id = body!['idPergunta'] as String;
        if (respostas.containsKey(id)) return texto('Esta pergunta já foi respondida.', 409);
        respostas[id] = body['idAlternativa'] as String;
        return json(body, 201);
      case 'GET /v1/progresso':
        return page([
          {'idFase': 'a7c2e9d4-1f6b-4c3a-8e57-9d0b2f4a6c18', 'nomeFase': 'Árvore Binária', 'data': '2026-10-20T12:00:00Z', 'quantidadeMortes': 3},
        ]);
      case 'GET /v1/inventario':
        return page([]);
    }
    if (request.method == 'PUT' && path.startsWith('/v1/resposta/')) {
      respostas[path.split('/').last] = body!['idAlternativa'] as String;
      return json(body);
    }
    return http.Response('', 404);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Database db;
  late LocalDatabase local;
  late _FakeApi api;
  late SyncService sync;

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: kMigrations.length,
        singleInstance: false,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) => LocalDatabase.migrate(db, 0, version),
      ),
    );
    local = LocalDatabase.withDatabase(db);
    api = _FakeApi();
    sync = SyncService(api: FightCodexApi(baseUrl: 'http://api', client: api.client), db: local);
  });

  tearDown(() => db.close());

  Future<void> responder(String alternativa) async {
    final quiz = (await QuizRepository(local).findByNpc(_npcMax))!;
    expect(quiz.id, _quizArvore);
    await QuizRepository(local).saveAnswers(quiz, {_pergunta: alternativa});
  }

  Future<String?> respostaLocal() async {
    final rows = await db.query('resposta', where: 'id_pergunta = ?', whereArgs: [_pergunta]);
    return rows.isEmpty ? null : rows.first['id_alternativa'] as String;
  }

  test('sem conta o jogo grava local e não chama a API', () async {
    await ConquistaRepository(local).unlock(_conquista);
    await sync.sincronizar();

    expect(sync.estado, SyncEstado.semConta);
    expect(api.pedidos, isEmpty);
    expect(await SyncPendenteRepository(local).count(), 1);
  });

  test('sem internet o login falha e o save local continua igual', () async {
    await ConquistaRepository(local).unlock(_conquista);
    api.online = false;

    await expectLater(sync.entrar('ana@puc.br', 'senha123'), throwsA(isA<ApiOffline>()));

    expect(sync.conectado, isFalse);
    final conquistas = await ConquistaRepository(local).findAll();
    expect(conquistas.single.desbloqueada, isTrue);
  });

  test('primeiro login envia o que foi jogado sem conta e traz o save', () async {
    await ConquistaRepository(local).unlock(_conquista);
    await responder(_certa);

    await sync.entrar('ana@puc.br', 'senha123');
    await sync.sincronizar();

    expect(sync.estado, SyncEstado.sincronizado);
    expect(api.conquistas.keys, [_conquista]);
    expect(api.respostas, {_pergunta: _certa});
    expect(await SyncPendenteRepository(local).count(), 0);
    final perfil = await db.query('perfil');
    expect(perfil.single['nome'], 'Ana');
    expect(perfil.single['saldo'], 30);
    final progresso = await db.query('progresso');
    expect(progresso.single['quantidade_mortes'], 3);
  });

  test('sem internet no meio do jogo a mudança espera na fila', () async {
    await sync.entrar('ana@puc.br', 'senha123');
    await sync.sincronizar();
    api.online = false;

    await ConquistaRepository(local).unlock(_conquista);
    await sync.sincronizar();

    expect(sync.estado, SyncEstado.falhou);
    expect(await SyncPendenteRepository(local).count(), 1);

    api.online = true;
    await sync.sincronizar();

    expect(sync.estado, SyncEstado.sincronizado);
    expect(api.conquistas.keys, [_conquista]);
    expect(await SyncPendenteRepository(local).count(), 0);
  });

  test('resposta já existente na API é atualizada', () async {
    await sync.entrar('ana@puc.br', 'senha123');
    await sync.sincronizar();
    api.respostas[_pergunta] = _errada;

    await responder(_certa);
    await sync.sincronizar();

    expect(api.pedidos, contains('PUT /v1/resposta/$_pergunta'));
    expect(api.respostas[_pergunta], _certa);
    expect(await respostaLocal(), _certa);
  });

  test('save de outro aparelho chega ao jogo', () async {
    api.conquistas[_conquista] = '2026-10-20T09:00:00-03:00';
    api.respostas[_pergunta] = _errada;

    await sync.entrar('ana@puc.br', 'senha123');
    await sync.sincronizar();

    final conquista = (await ConquistaRepository(local).findAll()).single;
    expect(conquista.desbloqueada, isTrue);
    expect(await respostaLocal(), _errada);
    expect(await QuizRepository(local).lastScore(_quizArvore), 0);
  });

  test('outra conta no mesmo aparelho não herda o save local', () async {
    await sync.entrar('ana@puc.br', 'senha123');
    await sync.sincronizar();
    await ConquistaRepository(local).unlock(_conquista);
    await sync.sair();
    expect(api.conquistas.keys, [_conquista]);

    api
      ..conta = 'conta-2'
      ..conquistas.clear();
    await sync.entrar('bia@puc.br', 'senha123');
    await sync.sincronizar();

    expect((await ConquistaRepository(local).findAll()).single.desbloqueada, isFalse);
    expect(api.conquistas, isEmpty);
  });

  test('registro recusado pela API continua na fila sem travar os outros', () async {
    await sync.entrar('ana@puc.br', 'senha123');
    await sync.sincronizar();
    await db.insert('conquista', {'id': 'conquista-so-do-aparelho', 'nome': 'Nova'});

    await ConquistaRepository(local).unlock('conquista-so-do-aparelho');
    await responder(_certa);
    await sync.sincronizar();

    expect(sync.estado, SyncEstado.sincronizado);
    expect(api.respostas, {_pergunta: _certa});
    final fila = await SyncPendenteRepository(local).findAll();
    expect(fila.map((p) => p.chave), ['conquista-so-do-aparelho']);
    expect((await ConquistaRepository(local).findAll()).firstWhere((c) => c.nome == 'Nova').desbloqueada, isTrue);
  });

  test('token vencido pede login de novo sem perder a fila', () async {
    await sync.entrar('ana@puc.br', 'senha123');
    await sync.sincronizar();
    api.conta = 'conta-renovada';

    await ConquistaRepository(local).unlock(_conquista);
    await sync.sincronizar();

    expect(sync.estado, SyncEstado.sessaoExpirada);
    expect(sync.conectado, isFalse);
    expect(await SyncPendenteRepository(local).count(), 1);
  });
}

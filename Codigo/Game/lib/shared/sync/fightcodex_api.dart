// Cliente da API do FightCodex (Backend/fightcodex).

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

const String _apiUrl = String.fromEnvironment('API_URL');

String get apiBaseUrl {
  if (_apiUrl.isNotEmpty) return _apiUrl;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:8080';
  return 'http://localhost:8080';
}

class ApiOffline implements Exception {
  const ApiOffline(this.causa);

  final Object causa;

  @override
  String toString() => 'ApiOffline($causa)';
}

class ApiErro implements Exception {
  const ApiErro(this.status, this.mensagem);

  final int status;
  final String mensagem;

  @override
  String toString() => 'ApiErro($status, $mensagem)';
}

typedef Json = Map<String, dynamic>;

class FightCodexApi {
  FightCodexApi({String? baseUrl, http.Client? client, this.timeout = const Duration(seconds: 8)})
      : baseUrl = baseUrl ?? apiBaseUrl,
        _client = client ?? http.Client();

  final String baseUrl;
  final Duration timeout;
  final http.Client _client;

  String? token;

  Future<String> login(String email, String senha) async {
    final body = await _send('POST', '/v1/auth/login', body: {'email': email, 'senha': senha});
    return (body as Json)['token'] as String;
  }

  Future<void> criarConta(String nome, String email, String senha) =>
      _send('POST', '/v1/player', body: {'nome': nome, 'email': email, 'senha': senha});

  Future<Json> me() async => await _send('GET', '/v1/player/me') as Json;

  Future<List<Json>> conquistas() => _listarTudo('/v1/player-conquista');

  Future<void> desbloquearConquista(String idConquista) =>
      _send('POST', '/v1/player-conquista', body: {'idConquista': idConquista});

  Future<void> removerConquista(String idConquista) => _send('DELETE', '/v1/player-conquista/$idConquista');

  Future<List<Json>> respostas() => _listarTudo('/v1/resposta');

  Future<void> criarResposta(String idPergunta, String idAlternativa) =>
      _send('POST', '/v1/resposta', body: {'idPergunta': idPergunta, 'idAlternativa': idAlternativa});

  Future<void> atualizarResposta(String idPergunta, String idAlternativa) =>
      _send('PUT', '/v1/resposta/$idPergunta', body: {'idAlternativa': idAlternativa});

  Future<void> apagarResposta(String idPergunta) => _send('DELETE', '/v1/resposta/$idPergunta');

  Future<List<Json>> progressos() => _listarTudo('/v1/progresso');

  Future<void> criarProgresso(String idFase, int quantidadeMortes) =>
      _send('POST', '/v1/progresso', body: {'idFase': idFase, 'quantidadeMortes': quantidadeMortes});

  Future<void> atualizarProgresso(String idFase, int quantidadeMortes) =>
      _send('PUT', '/v1/progresso/$idFase', body: {'quantidadeMortes': quantidadeMortes});

  Future<List<Json>> inventario() => _listarTudo('/v1/inventario');

  Future<List<Json>> fases() async => ((await _send('GET', '/v1/fase') as List?) ?? const []).cast<Json>();

  Future<List<Json>> listarSaveSlots() async =>
      ((await _send('GET', '/v1/save-slot') as List?) ?? const []).cast<Json>();

  Future<Json> buscarSaveSlot(int slot) async =>
      await _send('GET', '/v1/save-slot/$slot') as Json;

  Future<Json> salvarSaveSlot(int slot, Json body) async =>
      await _send('PUT', '/v1/save-slot/$slot', body: body) as Json;

  Future<void> apagarSaveSlot(int slot) => _send('DELETE', '/v1/save-slot/$slot');

  Future<List<Json>> _listarTudo(String path) async {
    final itens = <Json>[];
    for (var pagina = 0;; pagina++) {
      final page = await _send('GET', '$path?page=$pagina&size=100') as Json;
      itens.addAll((page['content'] as List).cast<Json>());
      final info = page['page'] as Json? ?? page;
      final totalPaginas = (info['totalPages'] as num?)?.toInt() ?? 1;
      if (pagina + 1 >= totalPaginas) return itens;
    }
  }

  Future<Object?> _send(String method, String path, {Object? body}) async {
    final request = http.Request(method, Uri.parse('$baseUrl$path'))..headers['Accept'] = 'application/json';
    if (token case final token?) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final http.Response response;
    try {
      response = await _client.send(request).then(http.Response.fromStream).timeout(timeout);
    } on TimeoutException catch (e) {
      throw ApiOffline(e);
    } on http.ClientException catch (e) {
      throw ApiOffline(e);
    }
    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode >= 400) throw ApiErro(response.statusCode, _mensagem(text));
    return text.isEmpty ? null : jsonDecode(text);
  }

  static String _mensagem(String text) {
    try {
      final json = jsonDecode(text);
      if (json is Json) {
        if (json['erros'] case final Map erros when erros.isNotEmpty) {
          return erros.entries.map((e) => '${e.key} ${e.value}').join(', ');
        }
        return (json['detail'] ?? json['error'] ?? text).toString();
      }
    } on FormatException {
      return text;
    }
    return text;
  }
}

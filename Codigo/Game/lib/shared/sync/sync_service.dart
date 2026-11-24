// Sincroniza o save local (SQLite) com o save da conta na API, sem nunca bloquear o jogo.

import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/local_database.dart';
import '../database/save_repository.dart';
import '../database/sync_pendente_repository.dart';
import '../save/save_slot_service.dart';
import 'fightcodex_api.dart';

enum SyncEstado {
  semConta,
  sincronizando,
  sincronizado,

  falhou,

  sessaoExpirada,
}

class SyncService extends ChangeNotifier {
  SyncService({FightCodexApi? api, LocalDatabase? db})
      : _api = api ?? FightCodexApi(),
        _customDb = db,
        _pendentes = SyncPendenteRepository(db),
        _save = SaveRepository(db);

  static final SyncService instance = SyncService();

  static const Duration intervalo = Duration(seconds: 45);

  static const Duration _juntarMudancas = Duration(seconds: 2);

  static const String _tokenKey = 'sync.token';
  static const String _contaKey = 'sync.conta';
  static const String _nomeKey = 'sync.nome';
  static const String _emailKey = 'sync.email';

  final FightCodexApi _api;
  final LocalDatabase? _customDb;
  final SyncPendenteRepository _pendentes;
  final SaveRepository _save;

  SharedPreferences? _prefs;
  Timer? _timer;
  Timer? _espera;
  AppLifecycleListener? _ciclo;
  Future<void>? _rodando;
  bool _repetir = false;

  SyncEstado _estado = SyncEstado.semConta;
  String? _erro;
  DateTime? _ultimaSincronizacao;
  int _naFila = 0;

  String? _conta;
  String? _nome;
  String? _email;

  SyncEstado get estado => _estado;

  String? get erro => _erro;
  DateTime? get ultimaSincronizacao => _ultimaSincronizacao;

  int get naFila => _naFila;

  bool get conectado => _api.token != null;
  String? get nome => _nome;
  String? get email => _email;

  Future<void> start() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (error) {
      developer.log('sessão não carregada: $error', name: 'Sync');
    }
    final prefs = _prefs;
    if (prefs != null) {
      _api.token = prefs.getString(_tokenKey);
      _conta = prefs.getString(_contaKey);
      _nome = prefs.getString(_nomeKey);
      _email = prefs.getString(_emailKey);
    }
    SyncPendenteRepository.mudancas.addListener(_onMudancaLocal);
    _timer = Timer.periodic(intervalo, (_) => sincronizar());
    _ciclo = AppLifecycleListener(onResume: sincronizar);
    unawaited(sincronizar());
  }

  @override
  void dispose() {
    SyncPendenteRepository.mudancas.removeListener(_onMudancaLocal);
    _timer?.cancel();
    _espera?.cancel();
    _ciclo?.dispose();
    super.dispose();
  }

  void _onMudancaLocal() {
    unawaited(_contarFila());
    _espera?.cancel();
    _espera = Timer(_juntarMudancas, sincronizar);
  }

  Future<void> sincronizar() {
    if (_rodando case final rodando?) {
      _repetir = true;
      return rodando;
    }
    return _rodando = _rodadas().whenComplete(() => _rodando = null);
  }

  Future<void> _rodadas() async {
    do {
      _repetir = false;
      await _rodada();
    } while (_repetir && conectado);
  }

  Future<void> _rodada() async {
    await _contarFila();
    if (!conectado) {
      if (_estado != SyncEstado.sessaoExpirada) _mudar(SyncEstado.semConta);
      return;
    }
    _mudar(SyncEstado.sincronizando);
    try {
      await _enviarFila();
      final usouSlots = await _sincronizarSaveSlots();
      if (!usouSlots) {
        await _baixarSave();
      }
      _ultimaSincronizacao = DateTime.now();
      _mudar(SyncEstado.sincronizado);
    } on ApiOffline catch (e) {
      developer.log('sem conexão com a API: $e', name: 'Sync');
      _mudar(SyncEstado.falhou, erro: 'SEM CONEXÃO COM O SERVIDOR');
    } on ApiErro catch (e) {
      if (e.status == 401) {
        await _encerrarSessao();
        _mudar(SyncEstado.sessaoExpirada, erro: 'SESSÃO EXPIRADA. ENTRE DE NOVO.');
      } else {
        developer.log('API recusou a sincronização: $e', name: 'Sync');
        _mudar(SyncEstado.falhou, erro: 'O SERVIDOR RESPONDEU ${e.status}');
      }
    } catch (e, st) {
      developer.log('falha ao sincronizar', name: 'Sync', error: e, stackTrace: st);
      _mudar(SyncEstado.falhou, erro: 'ERRO AO SINCRONIZAR');
    }
    await _contarFila();
  }

  Future<List<Pendente>> _filaEmOrdem() async {
    final fila = await _pendentes.findAll();
    if (!fila.any((p) => p.tipo == TipoPendente.progresso)) return fila;
    final ordem = await _save.ordemDasFases();
    final progressos = fila.where((p) => p.tipo == TipoPendente.progresso).toList();
    final ordenados = [...progressos]
      ..sort((a, b) => (ordem[a.chave] ?? 1 << 20).compareTo(ordem[b.chave] ?? 1 << 20));
    var i = 0;
    return [
      for (final p in fila)
        if (p.tipo == TipoPendente.progresso) ordenados[i++] else p,
    ];
  }

  Future<void> _enviarFila() async {
    for (final pendente in await _filaEmOrdem()) {
      try {
        switch (pendente.tipo) {
          case TipoPendente.conquista:
            await _enviarConquista(pendente.chave);
          case TipoPendente.resposta:
            await _enviarResposta(pendente.chave);
          case TipoPendente.progresso:
            await _enviarProgresso(pendente.chave);
        }
      } on ApiErro catch (e) {
        if (e.status == 401 || e.status >= 500) rethrow;
        developer.log('${pendente.tipo.name} ${pendente.chave} recusado: $e', name: 'Sync');
        continue;
      }
      await _pendentes.concluir(pendente);
    }
  }

  Future<void> _enviarConquista(String id) async {
    if (await _save.conquistaDesbloqueada(id)) {
      await _ignorando(409, () => _api.desbloquearConquista(id));
    } else {
      await _ignorando(404, () => _api.removerConquista(id));
    }
  }

  Future<void> _enviarProgresso(String idFase) async {
    final mortes = await _save.mortesNaFase(idFase);
    if (mortes == null) return;
    try {
      await _api.criarProgresso(idFase, mortes);
    } on ApiErro catch (e) {
      if (e.status != 409) rethrow;
      await _api.atualizarProgresso(idFase, mortes);
    }
  }

  Future<void> _enviarResposta(String idPergunta) async {
    final alternativa = await _save.alternativaRespondida(idPergunta);
    if (alternativa == null) {
      await _ignorando(404, () => _api.apagarResposta(idPergunta));
      return;
    }
    try {
      await _api.criarResposta(idPergunta, alternativa);
    } on ApiErro catch (e) {
      if (e.status != 409) rethrow;
      await _api.atualizarResposta(idPergunta, alternativa);
    }
  }

  static Future<void> _ignorando(int status, Future<void> Function() chamada) async {
    try {
      await chamada();
    } on ApiErro catch (e) {
      if (e.status != status) rethrow;
    }
  }

  Future<void> _baixarCampanha() async {
    final List<Json> fases;
    try {
      fases = await _api.fases();
    } on ApiErro catch (e) {
      if (e.status == 401 || e.status >= 500) rethrow;
      developer.log('API sem a ordem das fases: $e', name: 'Sync');
      return;
    }
    await _save.aplicarCampanha([
      for (final f in fases)
        if (f['ordem'] case final num ordem)
          (id: f['id'] as String, nome: f['nome'] as String? ?? '', ordem: ordem.toInt()),
    ]);
  }

  Future<bool> _sincronizarSaveSlots() async {
    // Em testes isolados com LocalDatabase injetado, mantém o fluxo clássico se /v1/save-slot não existir.
    List<Json> remotos;
    try {
      remotos = await _api.listarSaveSlots();
    } on ApiErro catch (e) {
      if (e.status == 404) return false;
      rethrow;
    }

    await _baixarCampanha();
    final me = await _api.me();
    await _lembrarConta(me);

    final slots = SaveSlotService.instance;

    // 1) Processa deleções pendentes de slots no Backend.
    for (var s = 1; s <= kSaveSlotCount; s++) {
      if (await slots.isSlotPendingDelete(s)) {
        await _ignorando(404, () => _api.apagarSaveSlot(s));
        await slots.clearSlotPendingDelete(s);
      }
    }

    // 2) Envia o slot ativo caso tenha alterações locais pendentes.
    final active = slots.activeSlot;
    if (await slots.isSlotDirty(active)) {
      final dto = await slots.buildUpsertDtoForActiveSlot(dbOverride: _customDb);
      if (dto != null) {
        final saved = await _api.salvarSaveSlot(active, dto);
        final remoteTs = DateTime.tryParse(saved['atualizadoEm'] as String? ?? '')
            ?.millisecondsSinceEpoch;
        await slots.clearSlotDirty(active, remoteUpdatedAtMs: remoteTs);
      }
    }

    // 3) Recarrega os slots do servidor e aplica quaisquer saves mais recentes nos 3 slots.
    remotos = await _api.listarSaveSlots();
    if (remotos.isEmpty && _customDb != null) {
      return false;
    }
    await slots.applyRemoteSlots(remotos);
    return true;
  }

  Future<void> _baixarSave() async {
    await _baixarCampanha();
    final me = await _api.me();
    final conquistas = await _api.conquistas();
    final respostas = await _api.respostas();
    final progressos = await _api.progressos();
    final inventario = await _api.inventario();
    await _save.aplicar(
      SaveRemoto(
        nome: me['nome'] as String,
        saldo: (me['saldo'] as num?)?.toInt() ?? 0,
        conquistas: {for (final c in conquistas) c['idConquista'] as String: c['data'] as String?},
        respostas: {for (final r in respostas) r['idPergunta'] as String: r['idAlternativa'] as String},
        progressos: [
          for (final p in progressos)
            (
              idFase: p['idFase'] as String,
              nomeFase: p['nomeFase'] as String? ?? '',
              data: p['data'] as String?,
              quantidadeMortes: (p['quantidadeMortes'] as num?)?.toInt() ?? 0,
            ),
        ],
        inventario: [
          for (final i in inventario)
            (
              idItem: i['idItem'] as String,
              nome: i['nome'] as String? ?? '',
              tipo: i['tipo'] as String? ?? '',
              valor: (i['valor'] as num?)?.toInt() ?? 0,
              dataCompra: i['dataCompra'] as String?,
            ),
        ],
      ),
    );
    await _lembrarConta(me);
  }

  Future<void> entrar(String email, String senha) async {
    final anterior = _api.token;
    final Json me;
    try {
      _api.token = null;
      _api.token = await _api.login(email.trim(), senha);
      me = await _api.me();
    } catch (_) {
      _api.token = anterior;
      rethrow;
    }
    final conta = me['id'] as String;
    if (_conta == null) {
      await _save.marcarTudoParaEnvio();
    } else if (_conta != conta) {
      await _save.limpar();
      if (_customDb == null) {
        await SaveSlotService.instance.clearAllLocalSlots();
      }
    }
    await _prefs?.setString(_tokenKey, _api.token!);
    await _lembrarConta(me);
    _erro = null;
    _estado = SyncEstado.semConta;
    notifyListeners();
    unawaited(sincronizar());
  }

  Future<void> criarConta(String nome, String email, String senha) async {
    await _api.criarConta(nome.trim(), email.trim(), senha);
    await entrar(email, senha);
  }

  Future<void> sair() async {
    await sincronizar();
    await _encerrarSessao();
    _mudar(SyncEstado.semConta);
  }

  Future<void> _lembrarConta(Json me) async {
    _conta = me['id'] as String;
    _nome = me['nome'] as String?;
    _email = me['email'] as String?;
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.setString(_contaKey, _conta!);
    if (_nome case final nome?) await prefs.setString(_nomeKey, nome);
    if (_email case final email?) await prefs.setString(_emailKey, email);
  }

  Future<void> _encerrarSessao() async {
    _api.token = null;
    await _prefs?.remove(_tokenKey);
  }

  Future<void> _contarFila() async {
    try {
      final total = await _pendentes.count();
      if (total != _naFila) {
        _naFila = total;
        notifyListeners();
      }
    } catch (e) {
      developer.log('fila não lida: $e', name: 'Sync');
    }
  }

  void _mudar(SyncEstado estado, {String? erro}) {
    _estado = estado;
    _erro = erro;
    notifyListeners();
  }
}

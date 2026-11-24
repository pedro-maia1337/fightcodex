// Ordem da campanha e fases liberadas: lê o save local, aceita o que a sincronização traz e funciona sem banco.

import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/local_database.dart';
import '../database/progresso_repository.dart';
import '../database/save_repository.dart';
import '../save/save_slot_service.dart';

class ProgressionService extends ChangeNotifier {
  ProgressionService({LocalDatabase? db, this.lembrarNoAparelho = true}) : _repo = ProgressoRepository(db);

  static final ProgressionService instance = ProgressionService();

  static const bool desbloquearTudo = bool.fromEnvironment('UNLOCK_ALL');

  static const String _reveladasKey = 'progressao.reveladas';

  final ProgressoRepository _repo;
  final bool lembrarNoAparelho;

  List<String> _ordemPadrao = const [];
  Map<String, String> _nomesPadrao = const {};
  List<String> _ordem = const [];
  final Map<String, String> _nomes = {};
  final Set<String> _concluidas = {};
  final Set<String> _sessao = {};
  Set<String>? _reveladas;
  Future<void>? _lendo;
  bool _repetir = false;
  bool _ouvindo = false;
  bool _carregado = false;

  bool get carregado => _carregado;

  List<String> get ordem => _ordem;

  void configurar(List<({String id, String nome})> padrao) {
    _ordemPadrao = List.unmodifiable([for (final f in padrao) f.id]);
    _nomesPadrao = {for (final f in padrao) f.id: f.nome};
    if (_ordem.isEmpty) _ordem = _ordemPadrao;
  }

  Future<void> start(List<({String id, String nome})> padrao) {
    configurar(padrao);
    if (!_ouvindo) {
      _ouvindo = true;
      SaveRepository.aplicado.addListener(_onSaveAplicado);
    }
    return recarregar();
  }

  void _onSaveAplicado() => unawaited(recarregar());

  @override
  void dispose() {
    if (_ouvindo) SaveRepository.aplicado.removeListener(_onSaveAplicado);
    super.dispose();
  }

  String nome(String idFase) => _nomes[idFase] ?? _nomesPadrao[idFase] ?? 'Fase';

  bool concluida(String idFase) => _concluidas.contains(idFase);

  String? anterior(String idFase) {
    final i = _ordem.indexOf(idFase);
    return i <= 0 ? null : _ordem[i - 1];
  }

  String? proxima(String idFase) {
    final i = _ordem.indexOf(idFase);
    return i < 0 || i + 1 >= _ordem.length ? null : _ordem[i + 1];
  }

  bool desbloqueada(String idFase) {
    if (desbloquearTudo) return true;
    final antes = anterior(idFase);
    return antes == null || _concluidas.contains(antes);
  }

  Set<String> get desbloqueadas => {
        for (final id in _ordem)
          if (desbloqueada(id)) id,
      };

  Future<void> recarregar() {
    if (_lendo case final lendo?) {
      _repetir = true;
      return lendo;
    }
    return _lendo = _lerAteFicarEmDia().whenComplete(() => _lendo = null);
  }

  Future<void> _lerAteFicarEmDia() async {
    do {
      _repetir = false;
      await _ler();
    } while (_repetir);
  }

  Future<void> _ler() async {
    final antes = (_ordem, {..._concluidas});
    try {
      final campanha = await _repo.campanha();
      if (campanha == null) {
        _ordem = _ordemPadrao;
        _concluidas
          ..clear()
          ..addAll(_sessao);
      } else {
        _ordem = campanha.isEmpty ? _ordemPadrao : [for (final f in campanha) f.id];
        for (final f in campanha) {
          _nomes[f.id] = f.nome;
        }
        _concluidas
          ..clear()
          ..addAll([
            for (final f in campanha)
              if (f.concluida) f.id,
          ])
          ..addAll(_sessao);
      }
    } catch (e, st) {
      developer.log('progressão não lida', name: 'Progression', error: e, stackTrace: st);
    }
    final mudou = !_carregado || !listEquals(antes.$1, _ordem) || !setEquals(antes.$2, _concluidas);
    _carregado = true;
    if (mudou) notifyListeners();
  }

  void registrarConclusao(String idFase) {
    _sessao.add(idFase);
    if (_concluidas.add(idFase)) notifyListeners();
  }

  /// Limpa o cache em memória (fases concluídas na sessão e áreas reveladas) e
  /// recarrega tudo a partir do banco do slot atual.
  Future<void> resetSession() async {
    _sessao.clear();
    _concluidas.clear();
    _reveladas = null;
    _carregado = false;
    await recarregar();
  }

  Future<Set<String>> reveladas() async {
    final memoria = _reveladas;
    if (memoria != null) return {...memoria};
    var lidas = <String>{};
    if (lembrarNoAparelho) {
      try {
        final prefs = await SharedPreferences.getInstance();
        lidas = {...?prefs.getStringList(SaveSlotService.instance.key(_reveladasKey))};
      } catch (e) {
        developer.log('áreas reveladas não lidas: $e', name: 'Progression');
      }
    }
    _reveladas = lidas;
    return {...lidas};
  }

  Future<void> marcarReveladas(Set<String> ids) async {
    _reveladas = {...ids};
    if (!lembrarNoAparelho) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(SaveSlotService.instance.key(_reveladasKey), ids.toList()..sort());
    } catch (e) {
      developer.log('áreas reveladas não gravadas: $e', name: 'Progression');
    }
  }
}

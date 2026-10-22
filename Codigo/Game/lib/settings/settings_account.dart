// Aba CONTA das configurações: entrar, criar conta e ver a sincronização.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../shared/audio/ui_sounds.dart';
import '../shared/sync/fightcodex_api.dart';
import '../shared/sync/sync_service.dart';
import '../sobre/sobre_assets.dart';
import 'settings_widgets.dart';

typedef StatusCallback = void Function(String? message, {bool warning});

class SettingsAccountTab extends StatefulWidget {
  const SettingsAccountTab({
    super.key,
    required this.scale,
    required this.onStatus,
    this.sync,
  });

  final double scale;

  final StatusCallback onStatus;
  final SyncService? sync;

  @override
  State<SettingsAccountTab> createState() => _SettingsAccountTabState();
}

class _SettingsAccountTabState extends State<SettingsAccountTab> {
  late final SyncService _sync = widget.sync ?? SyncService.instance;
  final _nome = TextEditingController();
  late final _email = TextEditingController(text: _sync.email);
  final _senha = TextEditingController();

  bool _criando = false;
  bool _ocupado = false;

  double get _s => widget.scale;

  @override
  void initState() {
    super.initState();
    _sync.addListener(_onSync);
  }

  @override
  void dispose() {
    _sync.removeListener(_onSync);
    _nome.dispose();
    _email.dispose();
    _senha.dispose();
    super.dispose();
  }

  void _onSync() {
    if (mounted) setState(() {});
  }

  double _font(double size, double min) => math.max(min, size * _s);

  Future<void> _ocupar(String aviso, Future<String> Function() acao) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    widget.onStatus(aviso);
    try {
      final message = await acao();
      UiSounds.instance.play(UiSound.confirm);
      widget.onStatus(message);
    } on ApiOffline {
      UiSounds.instance.play(UiSound.error);
      widget.onStatus('SEM CONEXÃO COM O SERVIDOR. TENTE MAIS TARDE.', warning: true);
    } on ApiErro catch (e) {
      UiSounds.instance.play(UiSound.error);
      widget.onStatus(_mensagem(e), warning: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  static String _mensagem(ApiErro erro) => switch (erro.status) {
    401 => 'E-MAIL OU SENHA INVÁLIDOS.',
    409 => 'JÁ EXISTE UMA CONTA COM ESTE E-MAIL.',
    400 => erro.mensagem.toUpperCase(),
    _ => 'O SERVIDOR RESPONDEU ${erro.status}. TENTE MAIS TARDE.',
  };

  void _confirmar() {
    final nome = _nome.text.trim();
    final email = _email.text.trim();
    final senha = _senha.text;
    String? falta;
    if (_criando && nome.isEmpty) {
      falta = 'DIGITE SEU NOME.';
    } else if (email.isEmpty) {
      falta = 'DIGITE SEU E-MAIL.';
    } else if (senha.isEmpty) {
      falta = 'DIGITE SUA SENHA.';
    } else if (_criando && senha.length < 8) {
      falta = 'A SENHA PRECISA DE PELO MENOS 8 CARACTERES.';
    }
    if (falta != null) {
      UiSounds.instance.play(UiSound.error);
      widget.onStatus(falta, warning: true);
      return;
    }
    unawaited(
      _ocupar(_criando ? 'CRIANDO A CONTA...' : 'ENTRANDO...', () async {
        if (_criando) {
          await _sync.criarConta(nome, email, senha);
        } else {
          await _sync.entrar(email, senha);
        }
        _senha.clear();
        return 'CONECTADO! SINCRONIZANDO O SAVE.';
      }),
    );
  }

  void _sincronizar() {
    unawaited(
      _ocupar('SINCRONIZANDO...', () async {
        await _sync.sincronizar();
        return switch (_sync.estado) {
          SyncEstado.sincronizado => 'SAVE SINCRONIZADO.',
          _ => _sync.erro ?? 'NÃO FOI POSSÍVEL SINCRONIZAR.',
        };
      }),
    );
  }

  void _sair() {
    unawaited(
      _ocupar('SAINDO...', () async {
        await _sync.sair();
        return 'VOCÊ SAIU. O SAVE CONTINUA NESTE APARELHO.';
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _sync.conectado ? _conectado() : _formulario();
  }

  Widget _conectado() {
    final s = _s;
    final small = pixelText(_font(10, 8), SettingsColors.muted, height: 1.6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 10 * s),
        _infoRow('JOGADOR', _sync.nome ?? '-'),
        SizedBox(height: 10 * s),
        _infoRow('E-MAIL', _sync.email ?? '-'),
        SizedBox(height: 10 * s),
        _infoRow('SAVE', _estado(), key: const Key('settings-account-state')),
        SizedBox(height: 14 * s),
        _row('', [
          PixelOptionCap(
            key: const Key('settings-account-sync'),
            scale: s,
            semantics: 'Sincronizar agora',
            text: 'SINCRONIZAR',
            selected: false,
            onTap: _ocupado ? null : _sincronizar,
          ),
          PixelOptionCap(
            key: const Key('settings-account-logout'),
            scale: s,
            semantics: 'Sair da conta',
            text: 'SAIR',
            selected: false,
            onTap: _ocupado ? null : _sair,
          ),
        ]),
        SizedBox(height: 14 * s),
        Text(
          'O JOGO SALVA NO APARELHO E ENVIA PARA A CONTA QUANDO HÁ INTERNET.',
          style: small,
        ),
      ],
    );
  }

  String _estado() {
    final fila = _sync.naFila;
    final pendente = fila == 0 ? '' : ' ($fila A ENVIAR)';
    return switch (_sync.estado) {
      SyncEstado.sincronizando => 'SINCRONIZANDO...',
      SyncEstado.sincronizado => 'SINCRONIZADO ${_hora(_sync.ultimaSincronizacao)}$pendente',
      SyncEstado.falhou => 'NÃO SINCRONIZADO$pendente',
      SyncEstado.semConta || SyncEstado.sessaoExpirada => 'AGUARDANDO$pendente',
    };
  }

  static String _hora(DateTime? data) {
    if (data == null) return '';
    String dois(int n) => n.toString().padLeft(2, '0');
    return 'ÀS ${dois(data.hour)}:${dois(data.minute)}';
  }

  Widget _formulario() {
    final s = _s;
    final small = pixelText(_font(10, 8), SettingsColors.muted, height: 1.6);
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 10 * s),
          _row('CONTA', [
            PixelOptionCap(
              key: const Key('settings-account-mode-login'),
              scale: s,
              semantics: 'Já tenho conta',
              text: 'ENTRAR',
              selected: !_criando,
              onTap: () => setState(() => _criando = false),
            ),
            PixelOptionCap(
              key: const Key('settings-account-mode-register'),
              scale: s,
              semantics: 'Criar conta',
              text: 'CRIAR',
              selected: _criando,
              onTap: () => setState(() => _criando = true),
            ),
          ]),
          SizedBox(height: 10 * s),
          if (_criando) ...[
            _field(
              'NOME',
              _nome,
              key: const Key('settings-account-name'),
              autofill: AutofillHints.name,
            ),
            SizedBox(height: 10 * s),
          ],
          _field(
            'E-MAIL',
            _email,
            key: const Key('settings-account-email'),
            keyboard: TextInputType.emailAddress,
            autofill: AutofillHints.email,
          ),
          SizedBox(height: 10 * s),
          _field(
            'SENHA',
            _senha,
            key: const Key('settings-account-password'),
            obscure: true,
            autofill: _criando ? AutofillHints.newPassword : AutofillHints.password,
            onSubmitted: _confirmar,
          ),
          SizedBox(height: 14 * s),
          _row('', [
            PixelOptionCap(
              key: const Key('settings-account-submit'),
              scale: s,
              semantics: _criando ? 'Criar conta' : 'Entrar',
              text: _ocupado ? '...' : (_criando ? 'CRIAR CONTA' : 'ENTRAR'),
              selected: true,
              onTap: _ocupado ? null : _confirmar,
            ),
          ]),
          SizedBox(height: 14 * s),
          Text(
            _sync.estado == SyncEstado.sessaoExpirada
                ? 'SUA SESSÃO EXPIROU. ENTRE DE NOVO PARA SINCRONIZAR.'
                : 'SEM CONTA O JOGO SALVA SÓ NESTE APARELHO. '
                      'AO ENTRAR, O QUE VOCÊ JÁ JOGOU VAI PARA A CONTA.',
            style: small,
          ),
        ],
      ),
    );
  }

  Widget _row(String label, List<Widget> children) {
    final s = _s;
    return SizedBox(
      height: math.max(48 * s, 32.0),
      child: Row(
        children: [
          _label(label),
          for (var i = 0; i < 2; i++) ...[
            if (i > 0) SizedBox(width: 14 * s),
            Expanded(child: i < children.length ? children[i] : const SizedBox()),
          ],
        ],
      ),
    );
  }

  Widget _label(String text) {
    return SizedBox(
      width: 190 * _s,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(text, style: pixelText(_font(13, 9), SettingsColors.text)),
      ),
    );
  }

  Widget _infoRow(String label, String value, {Key? key}) {
    return SizedBox(
      height: math.max(32 * _s, 24.0),
      child: Row(
        children: [
          _label(label),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                key: key,
                style: pixelText(_font(12, 8), SettingsColors.accent),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    required Key key,
    TextInputType? keyboard,
    String? autofill,
    bool obscure = false,
    VoidCallback? onSubmitted,
  }) {
    final s = _s;
    return SizedBox(
      height: math.max(48 * s, 32.0),
      child: Row(
        children: [
          _label(label),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                PixelNineSlice(
                  image: SobreAssets.avatarFrame,
                  centerSlice: const Rect.fromLTWH(16, 16, 64, 64),
                  spriteScale: 0.75 * s,
                  minSourceSize: 34,
                  fill: SettingsColors.capFill,
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14 * s),
                  child: Center(
                    child: TextField(
                      key: key,
                      controller: controller,
                      enabled: !_ocupado,
                      obscureText: obscure,
                      keyboardType: keyboard,
                      autocorrect: false,
                      enableSuggestions: !obscure,
                      autofillHints: autofill == null ? null : [autofill],
                      textInputAction: onSubmitted == null ? TextInputAction.next : TextInputAction.done,
                      onSubmitted: onSubmitted == null ? null : (_) => onSubmitted(),
                      cursorColor: SettingsColors.accent,
                      style: pixelText(_font(12, 9), SettingsColors.text),
                      decoration: const InputDecoration.collapsed(hintText: ''),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

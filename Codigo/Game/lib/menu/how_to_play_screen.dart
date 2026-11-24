// Tela "Como Jogar" no padrão pixel-art do FightCodex, explicando a
// dinâmica do jogo de forma universal para PC e celular.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../settings/settings_widgets.dart';
import '../shared/audio/ui_sounds.dart';
import '../shared/settings/game_settings.dart';
import '../sobre/sobre_assets.dart';
import 'menu_assets.dart';

class HowToPlayScreen extends StatefulWidget {
  const HowToPlayScreen({super.key});

  static Route<void> route() {
    return PageRouteBuilder<void>(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 180),
      reverseTransitionDuration: const Duration(milliseconds: 140),
      pageBuilder: (_, _, _) => const HowToPlayScreen(),
      transitionsBuilder: (_, anim, _, child) => FadeTransition(opacity: anim, child: child),
    );
  }

  @override
  State<HowToPlayScreen> createState() => _HowToPlayScreenState();
}

class _HowToPlayScreenState extends State<HowToPlayScreen> {
  static const List<String> _tabs = ['OBJETIVO', 'OS 4 PERÍODOS', 'CAMPUS & ITENS'];

  final FocusNode _focus = FocusNode(debugLabel: 'how-to-play');
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    final clamped = index.clamp(0, _tabs.length - 1);
    if (clamped == _tabIndex) return;
    UiSounds.instance.play(UiSound.move);
    setState(() => _tabIndex = clamped);
  }

  void _close() {
    UiSounds.instance.play(UiSound.close);
    Navigator.of(context).pop();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent) _close();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.keyD) {
      _selectTab((_tabIndex + 1) % _tabs.length);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.keyA) {
      _selectTab((_tabIndex - 1 + _tabs.length) % _tabs.length);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        backgroundColor: const Color(0xFF071A2F),
        body: Stack(
          fit: StackFit.expand,
          children: [
            for (final layer in MenuAssets.layers)
              Image.asset(layer, fit: BoxFit.cover, filterQuality: FilterQuality.none),
            const ColoredBox(color: Color(0xCC050B18)),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, box) {
                  final s = math.min(box.maxWidth / 1280, box.maxHeight / 720).clamp(0.65, 1.15);
                  return Center(
                    child: SizedBox(
                      width: math.min(box.maxWidth * 0.94, 1120 * s),
                      height: math.min(box.maxHeight * 0.92, 640 * s),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: PixelNineSlice(
                              image: SobreAssets.panel,
                              centerSlice: const Rect.fromLTWH(32, 32, 128, 128),
                              spriteScale: 1.05 * s,
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(32 * s, 26 * s, 32 * s, 22 * s),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _header(s),
                                SizedBox(height: 14 * s),
                                _tabBar(s),
                                SizedBox(height: 14 * s),
                                Expanded(
                                  child: Container(
                                    padding: EdgeInsets.all(18 * s),
                                    decoration: BoxDecoration(
                                      color: const Color(0xCC060D1E),
                                      border: Border.all(color: SettingsColors.blockEdge, width: 2),
                                    ),
                                    child: SingleChildScrollView(
                                      physics: const BouncingScrollPhysics(),
                                      child: switch (_tabIndex) {
                                        0 => _GoalTab(s: s),
                                        1 => _JourneyTab(s: s),
                                        _ => _CampusTab(s: s),
                                      },
                                    ),
                                  ),
                                ),
                                SizedBox(height: 12 * s),
                                _footer(s),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(double s) {
    final touch = GameSettings.instance.touchControlsVisible;
    return Row(
      children: [
        Text(
          'COMO JOGAR',
          style: pixelText(math.max(17 * s, 11), SettingsColors.accent),
        ),
        const Spacer(),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: _close,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12 * s, vertical: 7 * s),
              decoration: BoxDecoration(
                color: SettingsColors.capFill,
                border: Border.all(color: SettingsColors.blockEdge, width: 2),
              ),
              child: Text(
                touch ? 'VOLTAR' : 'ESC VOLTAR',
                style: pixelText(math.max(9 * s, 7), SettingsColors.text),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _tabBar(double s) {
    return Row(
      children: [
        for (var i = 0; i < _tabs.length; i++) ...[
          if (i > 0) SizedBox(width: 10 * s),
          Expanded(
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => _selectTab(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: EdgeInsets.symmetric(vertical: 10 * s, horizontal: 8 * s),
                  decoration: BoxDecoration(
                    color: _tabIndex == i ? const Color(0xFF152749) : SettingsColors.capFill,
                    border: Border.all(
                      color: _tabIndex == i ? const Color(0xFFFFD54F) : SettingsColors.blockEdge,
                      width: 2,
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _tabs[i],
                      textAlign: TextAlign.center,
                      style: pixelText(
                        math.max(9.5 * s, 7),
                        _tabIndex == i ? const Color(0xFFFFD54F) : SettingsColors.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _footer(double s) {
    final style = pixelText(math.max(8.5 * s, 7), SettingsColors.muted);
    return Row(
      children: [
        Expanded(
          child: Text(
            'GUIA DO FIGHTCODEX • CIÊNCIA DA COMPUTAÇÃO PUC MINAS',
            style: style,
          ),
        ),
        Text(
          '${_tabIndex + 1} / ${_tabs.length}',
          style: style.copyWith(color: SettingsColors.accent),
        ),
      ],
    );
  }
}

class _GoalTab extends StatelessWidget {
  const _GoalTab({required this.s});

  final double s;

  static const _steps = [
    (
      '1. EXPLORE O CAMPUS',
      'Escolha seu personagem entre os 3 heróis e caminhe livremente pelo campus da PUC Minas para encontrar professores, colegas e pontos de interesse.',
      Color(0xFF73EFF7),
    ),
    (
      '2. ASSISTA AULAS E FAÇA PROVAS',
      'Fale com o professor do seu período atual para assistir à aula e responder à prova da disciplina. Cada acerto rende moedas e libera o portal do chefe.',
      Color(0xFFA7F070),
    ),
    (
      '3. DERROTE OS CHEFES',
      'Entre nas arenas de combate e use pulos, esquivas rápidas e golpes de espada para vencer os 4 chefes inspirados em algoritmos e estruturas de dados.',
      Color(0xFFFF6B6B),
    ),
    (
      '4. PASSE DE PERÍODO ATÉ A FORMATURA',
      'Cada chefe derrotado desbloqueia o próximo período, conquistas especiais e novos colegas no campus — até a grande formatura no Teatro da PUC!',
      Color(0xFFFFD54F),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'COMO FUNCIONA O FIGHTCODEX',
          style: pixelText(math.max(10.5 * s, 8), const Color(0xFFFFD54F)),
        ),
        SizedBox(height: 12 * s),
        for (var i = 0; i < _steps.length; i++) ...[
          _InfoCard(
            title: _steps[i].$1,
            body: _steps[i].$2,
            accent: _steps[i].$3,
            s: s,
          ),
          if (i + 1 < _steps.length) SizedBox(height: 10 * s),
        ],
      ],
    );
  }
}

class _JourneyTab extends StatelessWidget {
  const _JourneyTab({required this.s});

  final double s;

  static const _periods = [
    (
      '1º PERÍODO • FUNDAMENTOS',
      'PROF. FELIPE BELÉM • DUELO DA LÓGICA',
      'Assista à aula de Fundamentos, passe na prova e vença o Duelo da Lógica para avançar ao 2º período e liberar mais colegas pelo campus.',
      Color(0xFF73EFF7),
    ),
    (
      '2º PERÍODO • LISTAS ENCADEADAS',
      'PROF. ILO • O VAGONEIRO',
      'Salte entre vagões em movimento, desvie dos ataques de ponteiros e derrote o Vagoneiro para seguir na graduação.',
      Color(0xFFA7F070),
    ),
    (
      '3º PERÍODO • ÁRVORE BINÁRIA',
      'PROF. MAX • GUARDIÃO DA ÁRVORE',
      'Domine o equilíbrio dos nós da Árvore Binária e vença o chefe da disciplina de AEDS II.',
      Color(0xFFFFD54F),
    ),
    (
      '4º PERÍODO • GRAFOS (FINAL)',
      'PROF. SILVIO • MESTRE DOS GRAFOS',
      'Enfrente o desafio final nas ilhas de Grafos, receba seu diploma no Teatro da PUC e desbloqueie todas as conquistas!',
      Color(0xFFFF6B6B),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'OS 4 PERÍODOS DA GRADUAÇÃO',
          style: pixelText(math.max(10.5 * s, 8), const Color(0xFFFFD54F)),
        ),
        SizedBox(height: 12 * s),
        for (var i = 0; i < _periods.length; i++) ...[
          _InfoCard(
            title: _periods[i].$1,
            subtitle: _periods[i].$2,
            body: _periods[i].$3,
            accent: _periods[i].$4,
            s: s,
          ),
          if (i + 1 < _periods.length) SizedBox(height: 10 * s),
        ],
      ],
    );
  }
}

class _CampusTab extends StatelessWidget {
  const _CampusTab({required this.s});

  final double s;

  static const _tips = [
    (
      'COLEGAS & MINI-MISSÕES',
      'A cada período vencido, novos alunos chegam ao campus! Converse com eles para aceitar mini-missões rápidas e ganhar moedas extras.',
      Color(0xFF73EFF7),
    ),
    (
      'CELULAR & LOJA',
      'Pelo celular do jogo você consulta o mapa do campus, visita os grupos COMP e ELAS++, acompanha troféus e compra equipamentos na loja.',
      Color(0xFFA7F070),
    ),
    (
      'MOCHILA, ESPADAS & POÇÕES',
      'Equipe espadas mais poderosas e use poções de Vida, Velocidade, Pulo, Fúria e Escudo — tanto no campus quanto no meio das batalhas contra chefes!',
      Color(0xFFFFD54F),
    ),
    (
      'SAVE AUTOMÁTICO OFFLINE',
      'Seu progresso (moedas, períodos, itens e conquistas) é salvo localmente no aparelho sem precisar de internet. Ao concluir a formatura, uma nova campanha começa mantendo seus troféus.',
      Color(0xFFC084FC),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'SISTEMAS DO CAMPUS & PROGRESSÃO',
          style: pixelText(math.max(10.5 * s, 8), const Color(0xFFFFD54F)),
        ),
        SizedBox(height: 12 * s),
        for (var i = 0; i < _tips.length; i++) ...[
          _InfoCard(
            title: _tips[i].$1,
            body: _tips[i].$2,
            accent: _tips[i].$3,
            s: s,
          ),
          if (i + 1 < _tips.length) SizedBox(height: 10 * s),
        ],
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.title,
    required this.body,
    required this.accent,
    required this.s,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final String body;
  final Color accent;
  final double s;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(13 * s),
      decoration: BoxDecoration(
        color: SettingsColors.capFill,
        border: Border.all(color: accent.withValues(alpha: 0.65), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: pixelText(math.max(9 * s, 7), accent),
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: pixelText(math.max(7.5 * s, 6), SettingsColors.muted),
                ),
            ],
          ),
          SizedBox(height: 8 * s),
          Text(
            body,
            style: pixelText(math.max(7.5 * s, 6.5), SettingsColors.text, height: 1.55),
          ),
        ],
      ),
    );
  }
}

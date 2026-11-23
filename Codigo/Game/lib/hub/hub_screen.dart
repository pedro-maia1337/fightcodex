import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../menu/menu_screen.dart';
import '../settings/settings_widgets.dart';
import '../shared/audio/menu_music.dart';
import '../shared/audio/ui_sounds.dart';
import '../shared/settings/game_settings.dart';
import '../phases/binary_tree/binary_tree_game.dart';
import '../phases/binary_tree/binary_tree_phase.dart';
import '../phases/grafos/grafos_game.dart';
import '../phases/grafos/grafos_phase.dart';
import '../phases/linked_list/linked_list_phase.dart';
import '../phases/linked_list/vagoneiro_arena_game.dart';
import '../phases/logica/logica_phase.dart';
import '../phases/logica/logica_game.dart';
import '../settings/settings_overlay.dart';
import '../shared/achievements/achievement_unlock_overlay.dart';
import '../shared/input/touch_controls.dart';
import '../shared/input/touch_input.dart';
import '../shared/phases/phase_complete_overlay.dart';
import '../shared/phases/phase_game.dart';
import '../shared/progression/progression_service.dart';
import '../shared/sync/sync_service.dart';
import '../shared/phases/phase_definition.dart';
import 'achievements/achievement_wall.dart';
import 'dev/dev_phase_picker.dart';
import 'dialog/npc_dialog.dart';
import 'dialog/npc_dialog_overlay.dart';
import 'hub_coins.dart';
import 'hub_game.dart';
import 'indoor/hub_buildings.dart';
import 'intro/hub_graduation_cutscene.dart';
import 'intro/hub_intro_cutscene.dart';
import 'inventory/hub_inventory_overlay.dart';
import 'phone/hub_phone_overlay.dart';
import 'phone/hub_shop.dart';
import 'lesson/lesson_controller.dart';
import 'lesson/lesson_overlay.dart';
import 'map/map_overlay.dart';
import 'map/minimap.dart';
import 'progression/period_passed_overlay.dart';
import 'progression/zone_unlock_overlay.dart';
import 'quests/hub_quest_hud.dart';
import 'quiz/quiz_controller.dart';
import 'quiz/quiz_overlay.dart';
import 'time/hub_clock_widget.dart';
import 'time/sleep_cutscene_overlay.dart';

class HubScreen extends StatefulWidget {
  const HubScreen({super.key});

  static const routeName = '/hub';

  @override
  State<HubScreen> createState() => _HubScreenState();
}

class _HubScreenState extends State<HubScreen> with WidgetsBindingObserver {
  late FlameGame _game = _newHub(playIntro: true);
  final ValueNotifier<bool> _phaseInventoryOpen = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    MenuMusic.instance.stop();
    HardwareKeyboard.instance.addHandler(_onPhaseKey);
    unawaited(SyncService.instance.sincronizar());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_onPhaseKey);
    _phaseInventoryOpen.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      if (_game case final HubGame hub) {
        unawaited(hub.savePlayerPosition());
        unawaited(hub.time.save());
      }
    }
  }

  bool _onPhaseKey(KeyEvent event) {
    if (event is! KeyDownEvent || _game is! PhaseGame) return false;
    final phase = _game as PhaseGame;
    if (phase.resultado.value != null || phase.unlockedAchievement.value != null) return false;
    if (event.logicalKey == LogicalKeyboardKey.keyI) {
      if (_phaseInventoryOpen.value) {
        _closePhaseInventory();
      } else {
        _openPhaseInventory();
      }
      return true;
    }
    if (_phaseInventoryOpen.value && event.logicalKey == LogicalKeyboardKey.escape) {
      _closePhaseInventory();
      return true;
    }
    return false;
  }

  void _openPhaseInventory() {
    if (_game is! PhaseGame || _phaseInventoryOpen.value) return;
    _game.pauseEngine();
    TouchInput.instance.releaseAll();
    UiSounds.instance.play(UiSound.open);
    _phaseInventoryOpen.value = true;
  }

  void _closePhaseInventory() {
    if (!_phaseInventoryOpen.value) return;
    _phaseInventoryOpen.value = false;
    UiSounds.instance.play(UiSound.close);
    if (_game is PhaseGame) _game.resumeEngine();
  }

  HubGame _newHub({
    bool playIntro = false,
    bool playGraduation = false,
    int? completedPeriod,
  }) =>
      HubGame(
        onDialogAction: _onDialogAction,
        onReturnToMenu: _returnToMenu,
        playIntroCutscene: playIntro,
        playGraduationCutscene: playGraduation,
        completedPeriod: completedPeriod,
      );

  void _returnToMenu() {
    if (!mounted) return;
    _game.pauseEngine();
    TouchInput.instance.releaseAll();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const MenuScreen()),
      (_) => false,
    );
  }

  void _onDialogAction(DialogAction action) {
    final campanha = ProgressionService.instance;
    switch (action) {
      case DialogAction.fightBinaryTreeBoss:
        if (campanha.desbloqueada(binaryTreePhase.faseId)) _openPhase(() => BinaryTreeGame(onExit: _backToHub));
      case DialogAction.fightLinkedListBoss:
        if (campanha.desbloqueada(linkedListPhase.faseId)) _openPhase(() => VagoneiroArenaGame(onExit: _backToHub));
      case DialogAction.fightGraphsBoss:
        if (campanha.desbloqueada(grafosPhase.faseId)) _openPhase(() => GrafosGame(onExit: _backToHub));
      case DialogAction.fightLogicBoss:
        _openPhase(() => _newLogic());
      case DialogAction.learn:
      case DialogAction.quiz:
      case DialogAction.acceptQuest:
      case DialogAction.collectQuestItem:
      case DialogAction.completeQuest:
      case DialogAction.close:
        break;
    }
  }

  void _openPhaseForDev(PhaseDefinition phase) {
    final id = phase.faseId;
    if (id == logicaPhase.faseId) {
      _openPhase(() => _newLogic());
    } else if (id == linkedListPhase.faseId) {
      _openPhase(() => VagoneiroArenaGame(onExit: _backToHub));
    } else if (id == binaryTreePhase.faseId) {
      _openPhase(() => BinaryTreeGame(onExit: _backToHub));
    } else if (id == grafosPhase.faseId) {
      _openPhase(() => GrafosGame(onExit: _backToHub));
    } else if (_game case final HubGame hub) {
      hub.resumeEngine();
    }
  }

  void _openPhase(PhaseGame Function() create) {
    if (_game is! HubGame) return;
    _game.pauseEngine();
    setState(() => _game = create());
  }

  LogicaGame _newLogic({int checkpoint = 0, int deaths = 0}) {
    final game = LogicaGame(
      onExit: _backToHub,
      checkpoint: checkpoint,
      onRetry: (checkpoint, deaths) {
        if (!mounted || _game is! LogicaGame) return;
        _game.pauseEngine();
        TouchInput.instance.releaseAll();
        setState(() => _game = _newLogic(checkpoint: checkpoint, deaths: deaths));
      },
    );
    for (var i = 0; i < deaths; i++) {
      game.registrarMorte();
    }
    return game;
  }

  int? _periodForPhase(PhaseGame phase) {
    if (!phase.isCompleted) return null;
    final id = phase.definition.faseId;
    if (id == logicaPhase.faseId) return 1;
    if (id == linkedListPhase.faseId) return 2;
    if (id == binaryTreePhase.faseId) return 3;
    if (id == grafosPhase.faseId) return 4;
    return null;
  }

  void _backToHub() {
    if (_game is HubGame) return;
    _phaseInventoryOpen.value = false;
    final completedPeriod = _game is PhaseGame ? _periodForPhase(_game as PhaseGame) : null;
    final beatFinalBoss = completedPeriod == 4;
    _game.pauseEngine();
    TouchInput.instance.releaseAll();
    setState(() => _game = _newHub(playGraduation: beatFinalBoss, completedPeriod: completedPeriod));
    unawaited(SyncService.instance.sincronizar());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GameSettingsHost(
        key: ObjectKey(_game),
        game: _game,
        touchLayout: _game is HubGame ? TouchLayout.hub : TouchLayout.platformer,
        touchHidden: _game is HubGame ? (_game as HubGame).touchLocked : null,
        loadingLabel: switch (_game) {
          PhaseGame(:final definition) => definition.title,
          _ => 'Hub',
        },
        onExitToHub: _game is PhaseGame ? _backToHub : null,
        children: [
          if (_game case final HubGame hub)
            Positioned(
              top: 12,
              left: 12,
              child: SafeArea(
                child: _hideDuringCinematic(
                  hub,
                  ValueListenableBuilder<HubBuilding?>(
                    valueListenable: hub.currentIndoorBuilding,
                    builder: (context, indoor, _) => indoor == null
                        ? HubMinimap(game: hub)
                        : Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: const Color(0xDD0A1426),
                              border: Border.all(color: const Color(0xFFFFD54F), width: 2),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.apartment, size: 15, color: Color(0xFFFFD54F)),
                                const SizedBox(width: 6),
                                Text(
                                  'INTERIOR: ${indoor.label}',
                                  style: pixelText(7.5, const Color(0xFFFFD54F)),
                                ),
                              ],
                            ),
                          ),
                  ),
                ),
              ),
            ),
          if (_game case final HubGame hub)
            Positioned(
              bottom: 24,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Center(
                  child: _hideDuringOverlay(hub, _HubDoorButton(game: hub)),
                ),
              ),
            ),
          if (_game case final HubGame hub)
            Positioned(
              top: 12,
              right: 68,
              child: SafeArea(
                child: ListenableBuilder(
                  listenable: Listenable.merge([
                    hub.mapView,
                    hub.achievementsOpen,
                    hub.inventoryOpen,
                    hub.introCutscene,
                    hub.graduationCutscene,
                    hub.cinematic,
                  ]),
                  builder: (context, child) =>
                      hub.mapView.value != null ||
                              hub.achievementsOpen.value ||
                              hub.inventoryOpen.value ||
                              hub.introCutscene.value != null ||
                              hub.graduationCutscene.value != null ||
                              hub.cinematic.value != null
                          ? const SizedBox.shrink()
                          : child!,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      HubClockWidget(clock: hub.time),
                      const SizedBox(width: 8),
                      const HubCoins(),
                    ],
                  ),
                ),
              ),
            ),
          if (_game case final HubGame hub)
            Positioned.fill(
              child: ValueListenableBuilder<NpcDialogController?>(
                valueListenable: hub.dialog,
                builder: (context, dialog, _) => dialog == null
                    ? const SizedBox.shrink()
                    : NpcDialogOverlay(
                        key: ObjectKey(dialog),
                        controller: dialog,
                        onClose: hub.closeDialog,
                      ),
              ),
            ),
          if (_game case final HubGame hub) Positioned.fill(child: HubMapOverlay(game: hub)),
          if (_game case final HubGame hub)
            Positioned(
              top: 68,
              right: 12,
              child: SafeArea(
                child: _hideDuringOverlay(
                  hub,
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      HubAchievementButton(game: hub),
                      const SizedBox(height: 8),
                      _HubQuickButton(
                        label: 'MOCHILA',
                        icon: Icons.backpack_outlined,
                        accent: const Color(0xFFFFD54F),
                        onTap: hub.openInventory,
                      ),
                      const SizedBox(height: 8),
                      _HubQuickButton(
                        label: 'CELULAR',
                        icon: Icons.smartphone,
                        accent: const Color(0xFF73EFF7),
                        onTap: hub.openPhone,
                      ),
                      const SizedBox(height: 8),
                      DevPhaseButton(game: hub, onPick: _openPhaseForDev),
                    ],
                  ),
                ),
              ),
            ),
          if (_game case final HubGame hub)
            Positioned(
              top: 16,
              left: 0,
              right: 0,
              child: SafeArea(child: Center(child: SealNoticeToast(game: hub))),
            ),
          if (_game case final HubGame hub) Positioned.fill(child: HubAchievementWall(game: hub)),
          if (_game case final HubGame hub) Positioned.fill(child: HubInventoryOverlay(game: hub)),
          if (_game case final HubGame hub) Positioned.fill(child: HubPhoneOverlay(game: hub)),
          if (_game case final HubGame hub)
            Positioned.fill(
              child: ValueListenableBuilder<LessonController?>(
                valueListenable: hub.lesson,
                builder: (context, lesson, _) => lesson == null
                    ? const SizedBox.shrink()
                    : LessonOverlay(key: ObjectKey(lesson), controller: lesson, onClose: hub.closeLesson),
              ),
            ),
          if (_game case final HubGame hub)
            Positioned.fill(
              child: ValueListenableBuilder<QuizController?>(
                valueListenable: hub.quiz,
                builder: (context, quiz, _) =>
                    quiz == null ? const SizedBox.shrink() : QuizOverlay(key: ObjectKey(quiz), controller: quiz),
              ),
            ),
          if (_game case final HubGame hub)
            ListenableBuilder(
              listenable: GameSettings.instance,
              builder: (context, _) {
                final touch = GameSettings.instance.touchControlsVisible;
                return Positioned(
                  top: touch ? 12 : null,
                  bottom: touch ? null : 16,
                  left: touch ? 0 : 16,
                  right: touch ? 0 : null,
                  child: SafeArea(
                    child: touch ? Center(child: HubQuestHud(game: hub)) : HubQuestHud(game: hub),
                  ),
                );
              },
            ),
          if (_game case final HubGame hub) Positioned.fill(child: ZoneUnlockOverlay(game: hub)),
          if (_game case final HubGame hub) Positioned.fill(child: SleepCutsceneOverlay(game: hub)),
          if (_game case final HubGame hub) Positioned.fill(child: HubIntroCutsceneOverlay(game: hub)),
          if (_game case final HubGame hub) Positioned.fill(child: HubGraduationCutsceneOverlay(game: hub)),
          if (_game case final HubGame hub) Positioned.fill(child: PeriodPassedOverlay(game: hub)),
          if (_game case final HubGame hub)
            Positioned.fill(child: AchievementUnlockOverlay(unlocked: hub.unlockedAchievement)),
          if (_game is PhaseGame)
            Positioned(
              top: 68,
              right: 12,
              child: SafeArea(
                child: ValueListenableBuilder<bool>(
                  valueListenable: _phaseInventoryOpen,
                  builder: (context, open, _) => open
                      ? const SizedBox.shrink()
                      : MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: _openPhaseInventory,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                              decoration: BoxDecoration(
                                color: const Color(0xDD0A1426),
                                border: Border.all(color: const Color(0xFFFFD54F), width: 2),
                              ),
                              child: Text(
                                GameSettings.instance.touchControlsVisible ? 'MOCHILA' : 'I  MOCHILA',
                                style: pixelText(8.5, const Color(0xFFFFD54F)),
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            ),
          if (_game case final PhaseGame phase)
            Positioned.fill(
              child: PhaseInventoryOverlay(
                phase: phase,
                open: _phaseInventoryOpen,
                onClose: _closePhaseInventory,
              ),
            ),
          if (_game case final PhaseGame phase) Positioned.fill(child: AchievementUnlockOverlay(unlocked: phase.unlockedAchievement)),
          if (_game case final PhaseGame phase) Positioned.fill(child: PhaseCompleteOverlay(game: phase)),
          Positioned(
            top: _game is HubGame ? 68 : 12,
            left: 0,
            right: 0,
            child: const SafeArea(
              child: IgnorePointer(
                child: Center(child: _ActiveBuffsBar()),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hideDuringCinematic(HubGame hub, Widget child) => ListenableBuilder(
        listenable: Listenable.merge([
          hub.cinematic,
          hub.introCutscene,
          hub.graduationCutscene,
          hub.periodBanner,
        ]),
        builder: (context, child) => hub.cinematic.value == null &&
                hub.introCutscene.value == null &&
                hub.graduationCutscene.value == null &&
                hub.periodBanner.value == null
            ? child!
            : const SizedBox.shrink(),
        child: child,
      );

  Widget _hideDuringOverlay(HubGame hub, Widget child) => ListenableBuilder(
        listenable: Listenable.merge([
          hub.dialog,
          hub.lesson,
          hub.quiz,
          hub.mapView,
          hub.achievementsOpen,
          hub.inventoryOpen,
          hub.phoneOpen,
          hub.cinematic,
          hub.introCutscene,
          hub.graduationCutscene,
          hub.periodBanner,
          hub.sleeping,
        ]),
        builder: (context, child) => hub.dialog.value == null &&
                hub.lesson.value == null &&
                hub.quiz.value == null &&
                hub.mapView.value == null &&
                !hub.achievementsOpen.value &&
                !hub.inventoryOpen.value &&
                !hub.phoneOpen.value &&
                hub.cinematic.value == null &&
                hub.introCutscene.value == null &&
                hub.graduationCutscene.value == null &&
                hub.periodBanner.value == null &&
                hub.sleeping.value == null
            ? child!
            : const SizedBox.shrink(),
        child: child,
      );
}

class _HubDoorButton extends StatelessWidget {
  const _HubDoorButton({required this.game});

  final HubGame game;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        game.nearBuilding,
        game.currentIndoorBuilding,
        game.atIndoorExit,
      ]),
      builder: (context, _) {
        final indoor = game.currentIndoorBuilding.value;
        if (indoor != null) {
          if (!game.atIndoorExit.value) return const SizedBox.shrink();
          return _DoorActionCard(
            icon: Icons.meeting_room_outlined,
            actionLabel: 'SAIR DO PRÉDIO',
            buildingLabel: indoor.label,
            accent: const Color(0xFF73EFF7),
            onTap: game.exitIndoorBuilding,
          );
        }
        final near = game.nearBuilding.value;
        if (near == null) return const SizedBox.shrink();
        return _DoorActionCard(
          icon: Icons.door_front_door_outlined,
          actionLabel: 'ENTRAR',
          buildingLabel: near.label,
          accent: const Color(0xFFFFD54F),
          onTap: game.enterNearBuilding,
        );
      },
    );
  }
}

class _DoorActionCard extends StatelessWidget {
  const _DoorActionCard({
    required this.icon,
    required this.actionLabel,
    required this.buildingLabel,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String actionLabel;
  final String buildingLabel;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xEE0A1426),
            border: Border.all(color: accent, width: 2.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0x99000000),
                offset: Offset(0, 4),
                blurRadius: 6,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: accent),
              const SizedBox(width: 10),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(actionLabel, style: pixelText(7.0, Colors.white70)),
                  const SizedBox(height: 3),
                  Text(buildingLabel, style: pixelText(9.5, accent)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HubQuickButton extends StatelessWidget {
  const _HubQuickButton({
    required this.label,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0xDD0A1426),
            border: Border.all(color: accent, width: 2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: accent),
              const SizedBox(width: 5),
              Text(label, style: pixelText(7.5, accent)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveBuffsBar extends StatelessWidget {
  const _ActiveBuffsBar();

  @override
  Widget build(BuildContext context) {
    final bonuses = PlayerCombatBonuses.instance;
    return ListenableBuilder(
      listenable: bonuses,
      builder: (context, _) {
        if (!bonuses.hasAnyTimedBuff) return const SizedBox.shrink();
        final pills = <Widget>[
          if (bonuses.speedRemainingSeconds > 0)
            _BuffPill(
              icon: 'assets/hub/items/pocao_velocidade.png',
              label: 'VEL ${bonuses.speedRemainingSeconds}s',
              color: const Color(0xFF40D2FF),
            ),
          if (bonuses.jumpRemainingSeconds > 0)
            _BuffPill(
              icon: 'assets/hub/items/pocao_pulo.png',
              label: 'PULO ${bonuses.jumpRemainingSeconds}s',
              color: const Color(0xFF57E87A),
            ),
          if (bonuses.furyRemainingSeconds > 0)
            _BuffPill(
              icon: 'assets/hub/items/pocao_furia.png',
              label: '+2 DANO ${bonuses.furyRemainingSeconds}s',
              color: const Color(0xFFFF6B57),
            ),
          if (bonuses.shieldCharges > 0)
            _BuffPill(
              icon: 'assets/hub/items/pocao_escudo.png',
              label: 'ESCUDO x${bonuses.shieldCharges} (${bonuses.shieldRemainingSeconds}s)',
              color: const Color(0xFFFFD54F),
            ),
        ];
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: pills,
        );
      },
    );
  }
}

class _BuffPill extends StatelessWidget {
  const _BuffPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final String icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xDD0A1426),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(icon, width: 14, height: 14, filterQuality: FilterQuality.none),
          const SizedBox(width: 5),
          Text(label, style: pixelText(7.5, color)),
        ],
      ),
    );
  }
}

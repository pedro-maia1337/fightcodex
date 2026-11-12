import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../phases/binary_tree/binary_tree_game.dart';
import '../phases/grafos/grafos_game.dart';
import '../phases/linked_list/vagoneiro_arena_game.dart';
import '../phases/logica/logica_game.dart';
import '../settings/settings_overlay.dart';
import '../shared/achievements/achievement_unlock_overlay.dart';
import '../shared/input/touch_controls.dart';
import '../shared/input/touch_input.dart';
import '../shared/phases/phase_complete_overlay.dart';
import '../shared/phases/phase_game.dart';
import '../shared/sync/sync_service.dart';
import 'achievements/achievement_wall.dart';
import 'dialog/npc_dialog.dart';
import 'dialog/npc_dialog_overlay.dart';
import 'hub_coins.dart';
import 'hub_game.dart';
import 'lesson/lesson_controller.dart';
import 'lesson/lesson_overlay.dart';
import 'map/map_overlay.dart';
import 'map/minimap.dart';
import 'quiz/quiz_controller.dart';
import 'quiz/quiz_overlay.dart';

class HubScreen extends StatefulWidget {
  const HubScreen({super.key});

  static const routeName = '/hub';

  @override
  State<HubScreen> createState() => _HubScreenState();
}

class _HubScreenState extends State<HubScreen> {
  late FlameGame _game = _newHub();

  @override
  void initState() {
    super.initState();
    unawaited(SyncService.instance.sincronizar());
  }

  HubGame _newHub() => HubGame(onDialogAction: _onDialogAction);

  void _onDialogAction(DialogAction action) {
    switch (action) {
      case DialogAction.fightBinaryTreeBoss:
        _openPhase(() => BinaryTreeGame(onExit: _backToHub));
      case DialogAction.fightLinkedListBoss:
        _openPhase(() => VagoneiroArenaGame(onExit: _backToHub));
      case DialogAction.fightGraphsBoss:
        _openPhase(() => GrafosGame(onExit: _backToHub));
      case DialogAction.fightLogicBoss:
        _openPhase(() => _newLogic());
      case DialogAction.learn:
      case DialogAction.quiz:
        break;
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

  void _backToHub() {
    if (_game is HubGame) return;
    _game.pauseEngine();
    TouchInput.instance.releaseAll();
    setState(() => _game = _newHub());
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
              child: SafeArea(child: HubMinimap(game: hub)),
            ),
          if (_game case final HubGame hub)
            Positioned(
              top: 12,
              right: 68,
              child: SafeArea(
                child: ListenableBuilder(
                  listenable: Listenable.merge([hub.mapView, hub.achievementsOpen]),
                  builder: (context, child) =>
                      hub.mapView.value != null || hub.achievementsOpen.value ? const SizedBox.shrink() : child!,
                  child: const HubCoins(),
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
              child: SafeArea(child: HubAchievementButton(game: hub)),
            ),
          if (_game case final HubGame hub) Positioned.fill(child: HubAchievementWall(game: hub)),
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
          if (_game case final PhaseGame phase) Positioned.fill(child: AchievementUnlockOverlay(unlocked: phase.unlockedAchievement)),
          if (_game case final PhaseGame phase) Positioned.fill(child: PhaseCompleteOverlay(game: phase)),
        ],
      ),
    );
  }
}

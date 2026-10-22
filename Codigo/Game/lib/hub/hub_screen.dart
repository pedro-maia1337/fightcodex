import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../phases/binary_tree/binary_tree_game.dart';
import '../phases/grafos/grafos_game.dart';
import '../settings/settings_overlay.dart';
import '../settings/settings_widgets.dart';
import '../shared/achievements/achievement_unlock_overlay.dart';
import '../shared/input/touch_controls.dart';
import '../shared/phases/phase_game.dart';
import '../shared/settings/game_settings.dart';
import '../shared/settings/key_labels.dart';
import '../shared/sync/sync_service.dart';
import '../phases/hash/hash_screen.dart';
import '../phases/linked_list/vagoneiro_arena_game.dart';
import 'achievements/achievement_wall.dart';
import 'dialog/npc_dialog.dart';
import 'dialog/npc_dialog_overlay.dart';
import 'hub_game.dart';
import 'lesson/lesson_controller.dart';
import 'lesson/lesson_overlay.dart';
import 'map/map_overlay.dart';
import 'map/minimap.dart';
import 'quiz/quiz_controller.dart';
import 'quiz/quiz_overlay.dart';

/// Simple sequence: hub -> linked list -> binary tree -> hash -> grafos -> hub.
class HubScreen extends StatefulWidget {
  const HubScreen({super.key});

  static const routeName = '/hub';

  @override
  State<HubScreen> createState() => _HubScreenState();
}

class _HubScreenState extends State<HubScreen> {
  late FlameGame _game = _newHub();
  int _phase = 0;

  @override
  void initState() {
    super.initState();
    unawaited(SyncService.instance.sincronizar());
  }

  HubGame _newHub() => HubGame(onNextPhase: _openLinkedList, onDialogAction: _onDialogAction);

  void _onDialogAction(DialogAction action) {
    switch (action) {
      case DialogAction.fightBinaryTreeBoss:
        _openTree();
      case DialogAction.fightLinkedListBoss:
        _openLinkedList();
      case DialogAction.fightGraphsBoss:
        _openGrafos();
      case DialogAction.learn:
      case DialogAction.quiz:
        break;
    }
  }

  void _openLinkedList() {
    if (_phase != 0) return;
    _game.pauseEngine();
    setState(() {
      _phase = 1;
      _game = VagoneiroArenaGame(onNextPhase: _openTree);
    });
  }

  void _openTree() {
    if (_phase > 1) return;
    _game.pauseEngine();
    setState(() {
      _phase = 2;
      _game = BinaryTreeGame(onNextPhase: _openHash);
    });
  }

  void _openHash() {
    if (_phase != 2) return;
    _game.pauseEngine();
    setState(() => _phase = 3);
  }

  void _openGrafos() {
    if (_phase != 0 && _phase != 3) return;
    _game.pauseEngine();
    setState(() {
      _phase = 4;
      _game = GrafosGame(onNextPhase: _backToHub);
    });
  }

  void _backToHub() {
    if (_phase != 4) return;
    _game.pauseEngine();
    setState(() {
      _phase = 0;
      _game = _newHub();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == 3) return TelaHash(aoSair: _openGrafos);
    return Scaffold(
      backgroundColor: Colors.black,
      body: GameSettingsHost(
        key: ObjectKey(_game),
        game: _game,
        touchLayout: _game is HubGame ? TouchLayout.hub : TouchLayout.platformer,
        touchHidden: _game is HubGame ? (_game as HubGame).touchLocked : null,
        loadingLabel: switch (_phase) {
          0 => 'Hub',
          1 => 'Lista encadeada',
          2 => 'Árvore binária',
          _ => 'Grafos',
        },
        children: [
          if (_game case final HubGame hub)
            Positioned(
              top: 12,
              left: 12,
              child: SafeArea(child: HubMinimap(game: hub)),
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
          Positioned(
            top: 28,
            right: 76,
            child: SafeArea(
              child: IgnorePointer(
                child: ListenableBuilder(
                  listenable: Listenable.merge([
                    GameSettings.instance,
                    if (_game case final HubGame hub) hub.mapView,
                    if (_game case final HubGame hub) hub.achievementsOpen,
                    if (_game case final HubGame hub) hub.lesson,
                    if (_game case final HubGame hub) hub.quiz,
                  ]),
                  builder: (context, _) {
                    if (_game case HubGame(:final mapView, :final achievementsOpen, :final lesson, :final quiz)
                        when mapView.value != null ||
                            achievementsOpen.value ||
                            lesson.value != null ||
                            quiz.value != null) {
                      return const SizedBox.shrink();
                    }
                    final settings = GameSettings.instance;
                    final key = settings.touchControlsVisible
                        ? touchLabel(GameAction.interact)
                        : keysLabel(settings.keysFor(GameAction.interact));
                    return Text(
                      switch (_phase) {
                        0 => '$key - LISTA ENCADEADA',
                        1 => '$key - ÁRVORE BINÁRIA',
                        2 => '$key - HASH',
                        _ => '$key - HUB',
                      },
                      style: pixelText(
                        12,
                        SettingsColors.text,
                      ).copyWith(backgroundColor: Colors.black87),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

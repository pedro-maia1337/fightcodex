import 'dart:math' show cos, min, pi, sin;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flame/sprite.dart';
import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, ValueNotifier, defaultTargetPlatform, kDebugMode;
import 'package:flutter/material.dart' show Colors, Curves;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;
import 'package:shared_preferences/shared_preferences.dart';

import '../phases/logica/logica_phase.dart';
import '../shared/audio/game_audio.dart';
import '../shared/audio/ui_sounds.dart';
import '../shared/database/conquista_repository.dart';
import '../shared/database/npc_repository.dart';
import '../shared/database/quiz_repository.dart';
import '../shared/input/touch_input.dart';
import '../shared/player/playable_character.dart';
import '../shared/progression/campaign_reset.dart';
import '../shared/progression/progression_service.dart';
import '../shared/save/save_slot_service.dart';
import '../shared/settings/game_settings.dart';
import '../shared/settings/held_keys.dart';
import 'collision_map.dart';
import 'indoor/hub_buildings.dart';
import 'dialog/npc_context_dialog.dart';
import 'dialog/npc_dialog.dart';
import 'dialog/npc_pair_chat.dart';
import 'intro/hub_graduation_cutscene.dart';
import 'intro/hub_intro_cutscene.dart';
import 'layer_renderer.dart';
import 'lesson/lesson_controller.dart';
import 'lesson/lessons.dart';
import 'map/hub_map.dart';
import 'map/hub_navigator.dart';
import 'map/route_trail.dart';
import 'map_data.dart';
import 'npc_component.dart';
import 'phone/hub_shop.dart';
import 'playable_fog.dart';
import 'progression/hub_seals.dart';
import 'progression/hub_zones.dart';
import 'progression/npc_arrival_cutscene.dart';
import 'progression/period_passed_overlay.dart';
import 'time/ambient_lighting.dart';
import 'time/hub_time.dart';
import 'time/npc_schedule.dart';
import 'progression/zone_unlock_cinematic.dart';
import 'quests/hub_quests.dart';
import 'quests/quest_pickup_component.dart';
import 'quests/university_task_overlay.dart';
import 'inventory/hub_inventory.dart';
import 'quiz/quiz_controller.dart';

const double kZoom = 2.5;

const double kMapScale = 0.3;
const double kPlayerSpeed = 80;
const double kPlayerW = 16;
const double kPlayerH = 16;
const double kFootW = 7;
const double kFootH = 4;
const double kStartTileX = 15;
const double kStartTileY = -9;
const int kPlayerPriority = 100;

const int kMapMinTileX = -121;
const int kMapMaxTileX = 238;
const int kMapMinTileY = -101;
const int kMapMaxTileY = 142;

const double kRevealDelay = 0.9;
const double kSealNoticeSeconds = 2.8;

class HubGame extends FlameGame
    with KeyboardEvents
    implements HeldKeysOwner, TouchActionTarget {
  HubGame({
    this.onDialogAction,
    this.onReturnToMenu,
    this.onEndingCredits,
    this.quizRepository = const QuizRepository(),
    this.perfilRepository = const PerfilRepository(),
    this.conquistaRepository = const ConquistaRepository(),
    ProgressionService? progression,
    this.playIntroCutscene = false,
    this.playGraduationCutscene = false,
    this.completedPeriod,
  }) : progression = progression ?? ProgressionService.instance {
    unlockedAchievement.addListener(_onUnlockedAchievementChanged);
  }

  final void Function(DialogAction action)? onDialogAction;
  final VoidCallback? onReturnToMenu;
  final VoidCallback? onEndingCredits;
  final QuizRepository quizRepository;
  final PerfilRepository perfilRepository;
  final ConquistaRepository conquistaRepository;
  final ProgressionService progression;
  final bool playIntroCutscene;
  final bool playGraduationCutscene;
  final int? completedPeriod;
  late final PlayerComponent player;
  final Set<LogicalKeyboardKey> keysPressed = {};
  final List<NpcComponent> npcs = [];

  final ValueNotifier<NpcDialogController?> dialog = ValueNotifier(null);

  /// Aula aberta com um professor.
  final ValueNotifier<LessonController?> lesson = ValueNotifier(null);

  /// Prova aberta com um professor.
  final ValueNotifier<QuizController?> quiz = ValueNotifier(null);

  bool _quizLoading = false;

  final ValueNotifier<HubMap?> hubMap = ValueNotifier(null);

  final ValueNotifier<HubMapController?> mapView = ValueNotifier(null);

  /// Mural de conquistas aberto.
  final ValueNotifier<bool> achievementsOpen = ValueNotifier(false);

  /// Inventário de itens coletados aberto (tecla I).
  final ValueNotifier<bool> inventoryOpen = ValueNotifier(false);

  /// Celular interativo estilo GTA V aberto no canto inferior direito (tecla E).
  final ValueNotifier<bool> phoneOpen = ValueNotifier(false);

  /// Cutscene de abertura (briefing com o Felipe Belém + entrada na faculdade).
  final ValueNotifier<HubIntroCutsceneController?> introCutscene = ValueNotifier(null);

  /// Cutscene final de formatura no teatro após zerar o FightCodex.
  final ValueNotifier<HubGraduationController?> graduationCutscene = ValueNotifier(null);

  /// Letreiro cinematográfico de passagem de período ao voltar de um boss vencido.
  final ValueNotifier<PeriodCompletionInfo?> periodBanner = ValueNotifier(null);

  /// Cutscene de apresentação dos novos colegas reunidos na saída do campus.
  final ValueNotifier<NpcArrivalInfo?> npcArrival = ValueNotifier(null);

  /// Conquista de período desbloqueada ao concluir um boss.
  final ValueNotifier<Conquista?> unlockedAchievement = ValueNotifier(null);

  /// Tempo de jogo em segundos. O mapa e o minimapa redesenham quando muda.
  final ValueNotifier<double> clock = ValueNotifier(0);

  /// Horário do campus. Para enquanto o jogador está em diálogo, aula, prova ou mapa.
  final HubClock time = HubClock();

  /// Mini-missões dos alunos com recompensa em moedas.
  late final HubQuestService quests = HubQuestService(perfilRepository: perfilRepository);

  /// Monitoria obrigatória em pixel art (quadro-negro ou caderno) dentro de um prédio.
  final ValueNotifier<TutoringMission?> activeTutoring = ValueNotifier(null);

  /// Mochila de itens atualmente carregados (compartilhada com as lutas contra bosses).
  HubInventoryService get inventory => HubInventoryService.instance;

  /// Sprite do item de missão flutuando no campus quando a coleta é num local.
  final QuestPickupComponent questPickup = QuestPickupComponent();

  final ValueNotifier<bool> touchLocked = ValueNotifier(false);

  final ValueNotifier<ZoneUnlockCinematic?> cinematic = ValueNotifier(null);

  /// Quando não nulo, exibe a cutscene de anoitecer/dormir (guarda o rótulo do próximo dia).
  final ValueNotifier<String?> sleeping = ValueNotifier(null);

  final ValueNotifier<HubZone?> sealNotice = ValueNotifier(null);

  /// Prédio do Hub em que o jogador está encostando no momento (habilita o botão de porta para entrar).
  final ValueNotifier<HubBuilding?> nearBuilding = ValueNotifier(null);

  /// NPC próximo do jogador (habilita o botão/tecla de conversar).
  final ValueNotifier<NpcComponent?> nearNpc = ValueNotifier(null);

  /// Prédio cuja interna (.tmx) está aberta atualmente, ou `null` quando no campus externo.
  final ValueNotifier<HubBuilding?> currentIndoorBuilding = ValueNotifier(null);

  /// Verdadeiro quando o jogador está na zona `entrada` dentro de uma interna (habilita o botão de porta para sair).
  final ValueNotifier<bool> atIndoorExit = ValueNotifier(false);

  /// Task interna (`type="task"`) próxima ao jogador dentro de um prédio (habilita o botão de coleta).
  final ValueNotifier<HubQuest?> nearIndoorTask = ValueNotifier(null);

  /// Verdadeiro quando o jogador está próximo a um objeto `type="egg"` ainda não desbloqueado na interna atual.
  final ValueNotifier<bool> nearIndoorEgg = ValueNotifier(false);

  final Set<String> _unlockedEasterEggIds = {};
  final List<Conquista> _pendingUnlockedAchievements = [];

  final List<IndoorTaskSpot> _indoorTaskSpots = [];

  bool get isIndoor => currentIndoorBuilding.value != null;

  MapData? _outdoorMapData;
  CollisionMap? _outdoorCollision;
  Vector2? _savedOutdoorPosition;
  Offset _indoorBackdropShift = Offset.zero;
  final List<TileLayerComponent> _outdoorLayers = [];
  final List<TileLayerComponent> _indoorLayers = [];
  _IndoorHubBackdropComponent? _indoorBackdrop;
  PlayableFogComponent? _fogComponent;
  AmbientLightingComponent? _lightingComponent;
  RouteTrailComponent? _routeTrailComponent;
  bool _indoorTransitioning = false;

  HubSeals? seals;

  final List<HubZone> _revealQueue = [];
  double _sinceLoad = 0;
  double _noticeTimer = 0;
  double _bumpCooldown = 0;
  GameAudio? _audio;

  final Map<String, int> _dialogTurns = {};
  final Map<String, int> _pairChatTurns = {};
  double _pairChatCheckTimer = 1.5;
  double _rewardNoticeTimer = 0;

  MapData? mapData;
  CollisionMap? collision;
  int? _playerNavComponent;

  /// Projeta [worldPos] para o ponto livre mais próximo na mesma área
  /// alcançável pelo jogador, impedindo NPCs presos dentro de canteiros fechados.
  Vector2 snapToReachable(Vector2 worldPos) {
    final nav = hubMap.value?.nav;
    final comp = _playerNavComponent;
    if (nav == null || comp == null) return worldPos;
    final v = nav.nearestVertex(worldPos.toOffset(), inComponent: comp, maxRing: 400);
    if (v == null) return worldPos;
    final p = nav.positionOf(v);
    return Vector2(p.dx, p.dy);
  }

  /// Diálogo, aula, prova, mapa ou mural aberto: o jogador não anda.
  bool get inputLocked =>
      introCutscene.value != null ||
      graduationCutscene.value != null ||
      periodBanner.value != null ||
      npcArrival.value != null ||
      dialog.value != null ||
      lesson.value != null ||
      quiz.value != null ||
      _quizLoading ||
      mapView.value != null ||
      achievementsOpen.value ||
      inventoryOpen.value ||
      phoneOpen.value ||
      activeTutoring.value != null ||
      cinematic.value != null ||
      sleeping.value != null;

  /// Quantidade de fases de boss já concluídas.
  int get beatenPhaseCount =>
      progression.ordem.where(progression.concluida).length;

  /// Quantidade de períodos 100% concluídos (boss vencido E prova aprovada),
  /// usada para liberar e apresentar os novos grupos de colegas na saída.
  int get completedPeriodCount {
    const profs = ['Felipe Belém', 'Ilo', 'Max', 'Silvio'];
    var count = 0;
    for (final prof in profs) {
      if (_isBossBeatenForProfessor(prof) && _passedQuizProfessors.contains(prof)) {
        count++;
      }
    }
    return count;
  }

  final List<Npc> _allDbNpcs = [];
  final Set<String> _spawnedNpcNames = {};
  final Set<String> _passedQuizProfessors = {};
  Set<String> get passedQuizProfessors => _passedQuizProfessors;
  final Set<String> _seenLessonProfessors = {};
  final Set<String> _completedTutoringIds = {};
  final Set<int> _presentedNpcTiers = {};
  final List<int> _npcIntroQueue = [];
  final List<NpcComponent> _stagedArrivalNpcs = [];
  bool _introCompletedForNpcs = true;
  Vector2? _npcArrivalStartCam;
  double _posSaveTimer = 0;
  double? _lastSavedX;
  double? _lastSavedY;
  bool _skipSaveOnRemove = false;
  bool _graduateAfterPeriodBanner = false;
  bool _completingPeriod = false;

  static const String _kIntroSeenKey = 'hub.intro.seen';
  static const String _kPresentedNpcTiersKey = 'hub.npc_intro.presented_tiers';

  String get _scopedPresentedNpcTiersKey => SaveSlotService.instance.key(_kPresentedNpcTiersKey);
  static const String _kLessonsSeenKey = 'hub.lessons.seen';
  static const String _kTutoringDoneKey = 'hub.tutoring.done';
  static const String _kPlayerPosXKey = 'hub.player.x';
  static const String _kPlayerPosYKey = 'hub.player.y';

  String get _scopedIntroSeenKey => SaveSlotService.instance.key(_kIntroSeenKey);
  String get _scopedLessonsSeenKey => SaveSlotService.instance.key(_kLessonsSeenKey);
  String get _scopedTutoringDoneKey => SaveSlotService.instance.key(_kTutoringDoneKey);
  String get _scopedPlayerPosXKey => SaveSlotService.instance.key(_kPlayerPosXKey);
  String get _scopedPlayerPosYKey => SaveSlotService.instance.key(_kPlayerPosYKey);

  bool isTutoringDoneForProfessor(String professorName) {
    if (ProgressionService.desbloquearTudo) return true;
    final mission = tutoringMissionForProfessor(professorName);
    if (mission == null) return true;
    return _completedTutoringIds.contains(mission.id);
  }

  /// Missão de ajuda (monitoria) pendente do período atual, liberada assim que
  /// o jogador completa a aula OU derrota o boss do respectivo professor.
  TutoringMission? get currentPendingTutoringMission {
    for (final m in kTutoringMissions) {
      if (_completedTutoringIds.contains(m.id)) continue;
      final profNpc = _allDbNpcs.where((n) => n.nome == m.professorName).firstOrNull;
      if (profNpc != null && lockedZoneForNpc(profNpc) != null) continue;
      final unlockedByLessonOrBoss =
          _seenLessonProfessors.contains(m.professorName) ||
          _isBossBeatenForProfessor(m.professorName);
      if (!unlockedByLessonOrBoss) continue;
      return m;
    }
    return null;
  }

  /// Verdadeiro quando o NPC está aguardando a missão de ajuda (monitoria) dentro de um prédio.
  bool isNpcWaitingForTutoringIndoors(String npcName) {
    final m = currentPendingTutoringMission;
    return m != null && m.studentName == npcName;
  }

  /// Retorna o rótulo (em maiúsculas, ex.: `'BIBLIOTECA'`) do prédio em que [npcName]
  /// está **dentro** neste momento (seja por missão de ajuda ou pela rotina do horário),
  /// ou `null` se estiver circulando do lado de fora.
  String? currentIndoorBuildingLabelForNpc(String npcName) {
    final m = currentPendingTutoringMission;
    if (m != null && m.studentName == npcName) {
      return m.buildingLabel.toUpperCase();
    }
    final comp = _npcNamed(npcName);
    if (comp != null && !comp.isInsideScheduledBuilding) return null;
    return scheduledIndoorBuildingFor(npcName, time.value.minutes);
  }

  /// Verdadeiro quando o NPC está dentro de um prédio agora e não deve aparecer duplicado na rua.
  bool isNpcHiddenOutdoors(NpcComponent comp) =>
      isNpcWaitingForTutoringIndoors(comp.npc.nome) || comp.isInsideScheduledBuilding;

  /// Atualiza rota/sinalização de missão caso um NPC entre ou saia de um prédio pela rotina.
  void onNpcIndoorStateChanged(String npcName) {
    final active = quests.active;
    if (active == null) return;
    if (active.target == npcName || active.pickupNpc == npcName) {
      _trackActiveQuestRoute();
    }
  }

  /// Retorna a monitoria pendente se o jogador estiver dentro do prédio certo com [npcName].
  TutoringMission? pendingIndoorTutoringFor(String npcName) {
    if (!isIndoor) return null;
    final m = currentPendingTutoringMission;
    final indoorLabel = currentIndoorBuilding.value?.label.toUpperCase();
    if (m != null &&
        indoorLabel == m.buildingLabel.toUpperCase() &&
        m.studentName == npcName) {
      return m;
    }
    return null;
  }

  /// Marcador no mapa indicando o prédio onde há um colega dentro precisando de ajuda.
  ({Offset position, String label, TutoringMission mission})? get tutoringMapObjective {
    final mission = currentPendingTutoringMission;
    if (mission == null) return null;
    final spot = _placeWorldOffset(mission.buildingLabel);
    if (spot == null) return null;
    final firstName = mission.studentName.trim().split(' ').first.toUpperCase();
    return (
      position: spot,
      label: 'AJUDA: $firstName (${mission.buildingLabel})',
      mission: mission,
    );
  }

  Future<void> _markTutoringDone(String id) async {
    if (!_completedTutoringIds.add(id)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_scopedTutoringDoneKey, _completedTutoringIds.toList());
    } catch (_) {}
  }

  Future<void> savePlayerPosition() async {
    if (!isLoaded || isIndoor || _skipSaveOnRemove) return;
    final px = player.position.x;
    final py = player.position.y;
    if (_lastSavedX != null &&
        _lastSavedY != null &&
        (px - _lastSavedX!).abs() < 1 &&
        (py - _lastSavedY!).abs() < 1) {
      return;
    }
    _lastSavedX = px;
    _lastSavedY = py;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_scopedPlayerPosXKey, px);
      await prefs.setDouble(_scopedPlayerPosYKey, py);
    } catch (_) {}
  }

  /// Centro dos pés do jogador, o ponto que a rota usa.
  Offset get playerFeet => Offset(
        player.position.x + kPlayerW / 2,
        player.position.y + kPlayerH - kFootH / 2,
      );

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    images.prefix = 'assets/hub/';

    final npcsFuture = const NpcRepository().findAll();
    await time.load();
    await quests.load();
    await inventory.load();
    try {
      final prefs = await SharedPreferences.getInstance();
      _completedTutoringIds
        ..clear()
        ..addAll(prefs.getStringList(_scopedTutoringDoneKey) ?? const []);
    } catch (_) {}
    final data = await MapData.load('assets/hub/map_data.json', images);
    mapData = data;
    collision = await CollisionMap.build(data);
    _outdoorMapData = data;
    _outdoorCollision = collision;

    if (data.failedImages.isNotEmpty) {
      print('AVISO: nao carregou ${data.failedImages.length} imagem(ns): ${data.failedImages}');
    }

    final defaultStart = Vector2(
      kStartTileX * data.tileWidth * kMapScale - kPlayerW / 2,
      kStartTileY * data.tileHeight * kMapScale - kPlayerH,
    );
    var startPos = defaultStart;
    bool introAlreadySeen = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      introAlreadySeen = prefs.getBool(_scopedIntroSeenKey) ?? false;
      _seenLessonProfessors
        ..clear()
        ..addAll(prefs.getStringList(_scopedLessonsSeenKey) ?? const []);
      final savedX = prefs.getDouble(_scopedPlayerPosXKey);
      final savedY = prefs.getDouble(_scopedPlayerPosYKey);
      if (savedX != null && savedY != null) {
        final candidate = Vector2(savedX, savedY);
        final footRect = Rect.fromLTWH(
          candidate.x + (kPlayerW - kFootW) / 2,
          candidate.y + kPlayerH - kFootH,
          kFootW,
          kFootH,
        );
        final blocked = collision?.blocksRect(
              footRect.left / kMapScale,
              footRect.top / kMapScale,
              footRect.right / kMapScale,
              footRect.bottom / kMapScale,
            ) ??
            false;
        if (!blocked) {
          startPos = candidate;
          _lastSavedX = savedX;
          _lastSavedY = savedY;
        }
      }
    } catch (_) {}

    player = PlayerComponent()..position = startPos;

    final groundLayer = data.layers.firstWhere((l) => l.id == '1');
    final groundComp = TileLayerComponent(layer: groundLayer, mapData: data)..priority = 0;
    _outdoorLayers.add(groundComp);
    world.add(groundComp);

    world.add(player..priority = kPlayerPriority);

    // Carrega o progresso e provas já aprovadas antes de instanciar os NPCs.
    await progression.recarregar();
    _passedQuizProfessors
      ..clear()
      ..addAll(await quizRepository.passedProfessorNames());
    await _loadNpcPresentationState();

    _allDbNpcs
      ..clear()
      ..addAll(await npcsFuture);
    _syncUnlockedNpcs();

    var p = 2;
    for (final layer in data.layers.where((l) => l.id != '1')) {
      final comp = TileLayerComponent(layer: layer, mapData: data)..priority = p++;
      _outdoorLayers.add(comp);
      world.add(comp);
    }

    _indoorBackdrop = _IndoorHubBackdropComponent()..priority = -10;
    world.add(_indoorBackdrop!);

    _fogComponent = PlayableFogComponent(area: data.playable, tileSize: data.tileWidth * kMapScale)..priority = 1000;
    world.add(_fogComponent!);
    _lightingComponent = AmbientLightingComponent();
    world.add(_lightingComponent!);

    progression.addListener(_onProgression);
    unlockedAchievement
      ..removeListener(_onUnlockedAchievementChanged)
      ..addListener(_onUnlockedAchievementChanged);
    _audio = GameAudio(prefix: 'assets/hub/audio/');
    final periodInfo = completedPeriod == null ? null : kPeriodCompletionByNumber[completedPeriod];
    final bgm = playGraduationCutscene ? _kGraduationMusic : _kHubMusic;
    unawaited(
      _audio!.load(
        sfx: const {kSealRumble: 1, kSealBurst: 1, kAreaFanfare: 1, kAreaFound: 1},
        streams: [bgm, _kAchievementFanfare, if (periodInfo != null) _kPeriodFanfare],
      ).then((_) {
        if (periodInfo != null) {
          _playCelebrationMusic(_kPeriodFanfare, volume: 0.72);
        } else {
          _audio?.crossfadeMusic(bgm, volume: playGraduationCutscene ? 0.56 : 0.50, fadeIn: 1.6);
        }
      }),
    );

    camera.viewfinder.zoom = kZoom;
    camera.follow(player);

    final map = await HubMap.build(this, onArrive: _onArrive);
    _routeTrailComponent = RouteTrailComponent()..priority = 1;
    world.add(_routeTrailComponent!);
    world.add(questPickup);
    hubMap.value = map;
    final startV = map.nav.nearestVertex(playerFeet);
    _playerNavComponent = startV == null ? null : map.nav.component[startV];
    for (final npc in npcs) {
      npc.ensureReachable();
    }
    _trackActiveQuestRoute();
    await _reconcileEarnedAchievements(skipPeriod: completedPeriod);
    if (periodInfo != null) {
      // Desbloqueia e persiste no banco imediatamente ao concluir o período.
      _pendingPeriodAchievement = await const ConquistaRepository().unlock(periodInfo.achievementId);
      periodBanner.value = periodInfo;
    } else if (playGraduationCutscene) {
      _startGraduationCutscene();
    } else if (playIntroCutscene && !introAlreadySeen) {
      unawaited(() async {
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool(_scopedIntroSeenKey, true);
        } catch (_) {}
      }());
      introCutscene.value = HubIntroCutsceneController(
        character: SelectedCharacterService.instance.current,
        onFinish: () {
          introCutscene.value = null;
          _onIntroCutsceneFinished();
        },
      );
    }
    unawaited(SaveSlotService.instance.syncActiveSummaryFromState(clock: time));
  }

  Conquista? _pendingPeriodAchievement;

  static const String _kHubMusic = 'hub_medieval_theme.mp3';
  static const String _kGraduationMusic = 'graduation_theme.mp3';
  static const String _kPeriodFanfare = 'period_victory_fanfare.mp3';
  static const String _kNpcArrivalFanfare = 'npc_arrival_fanfare.wav';
  static const String _kAchievementFanfare = 'area_fanfare.mp3';
  static const String _kCelebrationChannel = '_celebration';

  bool get _hasActiveCelebration =>
      periodBanner.value != null ||
      unlockedAchievement.value != null ||
      _pendingUnlockedAchievements.isNotEmpty ||
      npcArrival.value != null;

  void _enqueueUnlockedAchievement(Conquista conquista) {
    if (unlockedAchievement.value == null) {
      unlockedAchievement.value = conquista;
    } else {
      _pendingUnlockedAchievements.add(conquista);
    }
  }

  void _playCelebrationMusic(String file, {double volume = 0.72}) {
    final audio = _audio;
    if (audio == null) return;
    audio.stopMusic(fadeOut: 0.12);
    audio.stopChannel(_kCelebrationChannel, fadeOut: 0);
    unawaited(
      audio.load(sfx: const {}, streams: [file]).then((_) {
        if (_hasActiveCelebration || _completingPeriod) {
          audio.playChannel(_kCelebrationChannel, file, volume: volume, music: true);
        }
      }),
    );
  }

  void _restoreBackgroundMusicIfIdle() {
    _audio?.stopChannel(_kCelebrationChannel, fadeOut: 0.15);
    if (_hasActiveCelebration || _completingPeriod || _pendingPeriodAchievement != null) return;
    if (_npcIntroQueue.isNotEmpty && !isIndoor) return;
    final bgm = graduationCutscene.value != null ? _kGraduationMusic : _kHubMusic;
    final vol = graduationCutscene.value != null ? 0.56 : 0.50;
    unawaited(_audio?.crossfadeMusic(bgm, volume: vol, fadeIn: 1.2));
  }

  void _onUnlockedAchievementChanged() {
    if (unlockedAchievement.value != null) {
      _playCelebrationMusic(_kAchievementFanfare, volume: 0.72);
    } else if (_pendingUnlockedAchievements.isNotEmpty) {
      final next = _pendingUnlockedAchievements.removeAt(0);
      scheduleMicrotask(() {
        if (unlockedAchievement.value == null) {
          unlockedAchievement.value = next;
        }
      });
    } else {
      _restoreBackgroundMusicIfIdle();
    }
  }

  Future<void> _reconcileEarnedAchievements({int? skipPeriod}) async {
    const repo = ConquistaRepository();
    const profByPeriod = {1: 'Felipe Belém', 2: 'Ilo', 3: 'Max', 4: 'Silvio'};
    for (final entry in profByPeriod.entries) {
      final period = entry.key;
      final prof = entry.value;
      if (period == skipPeriod) continue;
      if (_isBossBeatenForProfessor(prof) && _passedQuizProfessors.contains(prof)) {
        final info = kPeriodCompletionByNumber[period];
        if (info != null) {
          await repo.unlock(info.achievementId);
        }
      }
    }
    final completedQuests = quests.completed.length;
    if (completedQuests >= 1) await repo.unlock('c2000001-7d3b-4e91-8a52-6c0f9e2b4d01');
    if (completedQuests >= 5) await repo.unlock('c2000002-7d3b-4e91-8a52-6c0f9e2b4d02');
    if (completedQuests >= 10) await repo.unlock('c2000003-7d3b-4e91-8a52-6c0f9e2b4d03');
    final all = await repo.findAll(includeLockedSecrets: true);
    _unlockedEasterEggIds
      ..clear()
      ..addAll(
        all
            .where((c) => kSecretEasterEggAchievementIds.contains(c.id) && c.desbloqueada)
            .map((c) => c.id),
      );
    if (_unlockedEasterEggIds.containsAll(kSecretEasterEggAchievementIds)) {
      await repo.unlock(kAllEasterEggsAchievementId);
    }
  }

  static String? _phaseIdForProfessor(String npcName) => switch (npcName) {
        'Felipe Belém' => logicaPhase.faseId,
        _ => hubZoneForNpc(npcName)?.faseId,
      };

  static int? _periodForProfessor(String npcName) => switch (npcName) {
        'Felipe Belém' => 1,
        'Ilo' => 2,
        'Max' => 3,
        'Silvio' => 4,
        _ => null,
      };

  static String? _previousProfessorFor(String npcName) => switch (npcName) {
        'Ilo' => 'Felipe Belém',
        'Max' => 'Ilo',
        'Silvio' => 'Max',
        _ => null,
      };

  static DialogAction? _bossActionForProfessor(String npcName) => switch (npcName) {
        'Felipe Belém' => DialogAction.fightLogicBoss,
        'Ilo' => DialogAction.fightLinkedListBoss,
        'Max' => DialogAction.fightBinaryTreeBoss,
        'Silvio' => DialogAction.fightGraphsBoss,
        _ => null,
      };

  bool _isBossBeatenForProfessor(String npcName) {
    final id = _phaseIdForProfessor(npcName);
    return id != null && progression.concluida(id);
  }

  Future<void> _markLessonSeen(String npcName) async {
    if (!_seenLessonProfessors.add(npcName)) return;
    _syncUnlockedNpcs();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_scopedLessonsSeenKey, _seenLessonProfessors.toList()..sort());
    } catch (_) {}
    await SaveSlotService.instance.syncActiveSummaryFromState(clock: time);
  }

  Future<void> _completeProfessorPeriod(String npcName) async {
    _completingPeriod = true;
    try {
      _passedQuizProfessors.add(npcName);
      final period = _periodForProfessor(npcName);
      if (period == null) {
        _syncUnlockedNpcs();
        return;
      }
      final info = kPeriodCompletionByNumber[period];
      if (info == null) {
        _syncUnlockedNpcs();
        return;
      }
      _pendingPeriodAchievement = await const ConquistaRepository().unlock(info.achievementId);
      _graduateAfterPeriodBanner = period == 4;
      await SaveSlotService.instance.syncActiveSummaryFromState(
        clock: time,
        completed: period == 4 ? true : null,
      );
      // Abre o banner de período ANTES de enfileirar a apresentação dos novos NPCs,
      // garantindo ordem estrita: Período -> Conquista -> Apresentação dos NPCs.
      periodBanner.value = info;
      _playCelebrationMusic(_kPeriodFanfare, volume: 0.72);
      if (period == 4) {
        unawaited(_audio?.load(sfx: const {}, streams: const [_kGraduationMusic]));
      }
      _syncUnlockedNpcs();
    } finally {
      _completingPeriod = false;
    }
  }

  void setPeriodBannerZoom(double factor) {
    camera.viewfinder.zoom = kZoom * (1.0 + 0.42 * factor.clamp(0.0, 1.0));
  }

  void finishPeriodBanner() {
    final finished = periodBanner.value;
    camera.viewfinder.zoom = kZoom;
    periodBanner.value = null;
    _audio?.stopChannel(_kCelebrationChannel, fadeOut: 0.12);
    if (_pendingPeriodAchievement != null) {
      unlockedAchievement.value = _pendingPeriodAchievement;
      _pendingPeriodAchievement = null;
      unawaited(SaveSlotService.instance.syncActiveSummaryFromState(clock: time));
    } else if (finished != null) {
      unawaited(
        const ConquistaRepository().unlock(finished.achievementId).then((conquista) {
          if (conquista != null) unlockedAchievement.value = conquista;
          return SaveSlotService.instance.syncActiveSummaryFromState(clock: time);
        }),
      );
    }
    final shouldGraduate = playGraduationCutscene || _graduateAfterPeriodBanner;
    _graduateAfterPeriodBanner = false;
    if (shouldGraduate) {
      _startGraduationCutscene();
      if (unlockedAchievement.value == null) {
        unawaited(_audio?.crossfadeMusic(_kGraduationMusic, volume: 0.56, fadeIn: 1.4));
      }
    } else {
      _celebrateNearbyNpcs();
      _restoreBackgroundMusicIfIdle();
    }
  }

  /// Atalho de debug (apenas PC) para visualizar a cutscene de formatura e os créditos finais.
  void debugTriggerGraduationCutscene() {
    if (graduationCutscene.value != null) return;
    dialog.value = null;
    lesson.value = null;
    quiz.value = null;
    mapView.value = null;
    achievementsOpen.value = false;
    inventoryOpen.value = false;
    phoneOpen.value = false;
    _startGraduationCutscene();
    final audio = _audio;
    if (audio != null) {
      unawaited(
        audio.load(sfx: const {}, streams: const [_kGraduationMusic]).then((_) {
          audio.crossfadeMusic(_kGraduationMusic, volume: 0.56, fadeIn: 1.2);
        }),
      );
    }
  }

  void _startGraduationCutscene() {
    graduationCutscene.value = HubGraduationController(
      character: SelectedCharacterService.instance.current,
      onFinish: () {
        graduationCutscene.value = null;
        _skipSaveOnRemove = true;
        unawaited(
          CampaignReset.resetForNewGame(quests: quests, clock: time).whenComplete(() {
            if (onEndingCredits != null) {
              onEndingCredits!.call();
            } else {
              onReturnToMenu?.call();
            }
          }),
        );
      },
    );
  }

  @override
  void pauseEngine() {
    super.pauseEngine();
    _audio?.pause();
  }

  @override
  void resumeEngine() {
    super.resumeEngine();
    _audio?.resume();
  }

  @override
  void onRemove() {
    progression.removeListener(_onProgression);
    unlockedAchievement.removeListener(_onUnlockedAchievementChanged);
    if (!_skipSaveOnRemove) {
      unawaited(savePlayerPosition());
      unawaited(time.save());
      unawaited(SaveSlotService.instance.syncActiveSummaryFromState(clock: time));
    }
    _audio?.dispose();
    super.onRemove();
  }

  void _onArrive(NavDestination _) => UiSounds.instance.play(UiSound.confirm);

  Future<void> _rememberRevealed() {
    final seals = this.seals;
    if (seals == null) return Future.value();
    return progression.marcarReveladas({
      for (final zone in seals.zones)
        if (!seals.isSealed(zone.faseId)) zone.faseId,
    });
  }

  /// Verifica se um NPC está atualmente presente e acessível (não selado e não esperando em interna) no campus.
  bool isNpcAvailableForQuest(String npcName) {
    if (isNpcWaitingForTutoringIndoors(npcName)) return false;
    for (final comp in npcs) {
      if (comp.npc.nome == npcName && !comp.hasLeftCampus) {
        return !isNpcSealed(comp.npc);
      }
    }
    return false;
  }

  /// Verifica se um local do campus (ex.: BIBLIOTECA, PRÉDIO 43) está fora de zonas seladas.
  bool isPlaceAvailableForQuest(String placeName) {
    final place = placeNamed(placeName);
    final data = _outdoorMapData ?? mapData;
    if (place == null || data == null) return false;
    final raw = Offset(
      place.tileX * data.tileWidth * kMapScale,
      place.tileY * data.tileHeight * kMapScale,
    );
    return seals?.sealedAtWorld(raw) == null;
  }

  Future<void> _loadNpcPresentationState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedTiers = prefs.getStringList(_scopedPresentedNpcTiersKey);
      _presentedNpcTiers.clear();
      if (savedTiers != null) {
        for (final raw in savedTiers) {
          final parsed = int.tryParse(raw);
          if (parsed != null) _presentedNpcTiers.add(parsed);
        }
      }
      final introAlreadySeen = prefs.getBool(_scopedIntroSeenKey) ?? false;
      // Se a cutscene de introdução do Felipe Belém vai rodar agora, segura o tier 0
      // para apresentar os colegas logo ao fim da introdução.
      _introCompletedForNpcs = !(playIntroCutscene && !introAlreadySeen);
    } catch (_) {}
  }

  Future<void> _saveNpcPresentationState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final sorted = _presentedNpcTiers.toList()..sort();
      await prefs.setStringList(
        _scopedPresentedNpcTiersKey,
        [for (final t in sorted) '$t'],
      );
    } catch (_) {}
  }

  void _onIntroCutsceneFinished() {
    _introCompletedForNpcs = true;
    if (_sinceLoad < kRevealDelay) _sinceLoad = kRevealDelay;
    _syncUnlockedNpcs();
  }

  void _queueNpcPresentationTier(int tier) {
    if (tier < 0 || tier > 3) return;
    if (_presentedNpcTiers.contains(tier) || _npcIntroQueue.contains(tier)) return;
    _npcIntroQueue.add(tier);
  }

  void _syncUnlockedNpcs() {
    final chosenNpc = SelectedCharacterService.instance.current.npcName?.trim().toLowerCase();
    final tier = completedPeriodCount;
    final allowTier0Students = _introCompletedForNpcs || tier > 0;
    for (final npc in _allDbNpcs) {
      final normalized = npc.nome.trim().toLowerCase();
      if (chosenNpc != null && normalized == chosenNpc) continue;
      if (_spawnedNpcNames.contains(normalized)) continue;
      final isStudent = kNpcUnlockTier.containsKey(npc.nome);
      final reqTier = npcUnlockTier(npc.nome);
      if (isStudent && reqTier == 0 && !allowTier0Students) continue;
      if (reqTier > tier) continue;
      _spawnedNpcNames.add(normalized);
      final component = NpcComponent(npc);
      component.setHidden(
        isIndoor ||
            isNpcWaitingForTutoringIndoors(npc.nome) ||
            scheduledIndoorBuildingFor(npc.nome, time.value.minutes) != null,
      );
      npcs.add(component);
      world.add(component);
      if (!isIndoor && !component.isHidden && hubMap.value != null) {
        component.ensureReachable();
      }
    }
    if (allowTier0Students) {
      _queueNpcPresentationTier(0);
    }
    for (var t = 1; t <= tier && t <= 3; t++) {
      _queueNpcPresentationTier(t);
    }
    if (!isIndoor) {
      for (final comp in npcs) {
        comp.setHidden(isNpcHiddenOutdoors(comp));
      }
    }
    quests.dropUnavailableActive(
      unlockedTier: tier,
      isNpcAvailable: isNpcAvailableForQuest,
      isPlaceAvailable: isPlaceAvailableForQuest,
    );
  }

  void _onProgression() {
    _syncUnlockedNpcs();

    final seals = this.seals;
    if (seals == null) return;
    var relocked = false;
    for (final zone in seals.zones) {
      final open = progression.desbloqueada(zone.faseId);
      if (!open && !seals.isSealed(zone.faseId)) {
        seals.seal(zone.faseId);
        relocked = true;
      } else if (open &&
          seals.isSealed(zone.faseId) &&
          !_revealQueue.contains(zone) &&
          cinematic.value?.zone != zone) {
        _revealQueue.add(zone);
      }
      if (!open) _revealQueue.remove(zone);
    }
    if (relocked) {
      _refreshNav();
      unawaited(_rememberRevealed());
    }
  }

  String requirementFor(HubZone zone) {
    final before = progression.anterior(zone.faseId);
    return before == null ? 'a fase anterior' : progression.nome(before);
  }

  bool isNpcSealed(Npc npc) {
    final zone = hubZoneForNpc(npc.nome);
    return zone != null && (seals?.isSealed(zone.faseId) ?? false);
  }

  /// Retorna a fase do professor se ele ainda estiver bloqueado pelo progresso
  /// (precisa ter vencido a fase anterior E passado na prova do professor anterior).
  HubZone? lockedZoneForNpc(Npc npc) {
    final zone = hubZoneForNpc(npc.nome);
    if (zone == null) return null;
    if (ProgressionService.desbloquearTudo) return null;
    final prevProf = _previousProfessorFor(npc.nome);
    final prevQuizOk = prevProf == null || _passedQuizProfessors.contains(prevProf);
    if (progression.desbloqueada(zone.faseId) && prevQuizOk) return null;
    return zone;
  }

  void _celebrateNearbyNpcs() {
    if (!isLoaded) return;
    final view = camera.visibleWorldRect.inflate(90);
    var cheered = 0;
    for (final npc in npcs) {
      if (cheered >= 4) break;
      if (!npc.isMounted || npc.hasLeftCampus || !view.contains(npc.position.toOffset())) continue;
      final line = progressBarkFor(
        npcName: npc.npc.nome,
        progression: progression,
        completedQuests: quests.completed.length,
        turn: cheered,
        passedQuizProfessors: _passedQuizProfessors,
      );
      if (line == null) continue;
      npc.celebrateProgress(player.position, line);
      cheered++;
    }
  }

  void _startReveal() {
    final zone = _revealQueue.removeAt(0);
    keysPressed.clear();
    TouchInput.instance.releaseAll();
    hubMap.value?.navigator.clear();
    sealNotice.value = null;
    final cine = ZoneUnlockCinematic(zone: zone, audio: _audio, onDone: _endReveal);
    cinematic.value = cine;
    world.add(cine);
  }

  void _endReveal(ZoneUnlockCinematic cine) {
    seals?.unseal(cine.zone.faseId);
    cinematic.value = null;
    _sinceLoad = kRevealDelay - 0.6;
    _refreshNav();
    unawaited(_rememberRevealed());
  }

  Vector2 _campusExitWorldPos() {
    final data = mapData;
    final place = placeNamed(kCampusExitPlace);
    if (data == null || place == null) return player.position.clone();
    final raw = Vector2(
      place.tileX * data.tileWidth * kMapScale,
      place.tileY * data.tileHeight * kMapScale,
    );
    return snapToReachable(raw);
  }

  void _startNextNpcArrival() {
    if (_npcIntroQueue.isEmpty || npcArrival.value != null) return;
    final tier = _npcIntroQueue.removeAt(0);
    _presentedNpcTiers.add(tier);
    unawaited(_saveNpcPresentationState());

    final group = <NpcComponent>[
      for (final comp in npcs)
        if (kNpcUnlockTier.containsKey(comp.npc.nome) &&
            npcUnlockTier(comp.npc.nome) == tier &&
            !isNpcWaitingForTutoringIndoors(comp.npc.nome))
          comp,
    ];
    if (group.isEmpty) return;

    final exitCenter = _campusExitWorldPos();
    const barks = [
      'Chegamos!',
      'Bora codar!',
      'Oi pessoal!',
      'Partiu PUC!',
      'Turma reunida!',
    ];

    _stagedArrivalNpcs
      ..clear()
      ..addAll(group);

    final cols = (group.length / 2).ceil().clamp(1, 6);
    for (var i = 0; i < group.length; i++) {
      final row = i ~/ cols;
      final col = i % cols;
      final rowCount = row == 0 ? min(cols, group.length) : group.length - cols;
      final offsetX = (col - (rowCount - 1) / 2) * 18.0;
      final offsetY = (row - 0.5) * 16.0;
      final spot = snapToReachable(Vector2(exitCenter.x + offsetX, exitCenter.y + offsetY));
      final bark = i < 3 ? barks[(tier + i) % barks.length] : null;
      group[i].stageForPresentation(spot, bark: bark);
    }

    final info = buildNpcArrivalInfo(
      tier,
      [for (final c in group) c.npc.nome],
      exitCenter,
    );
    if (info == null) {
      for (final c in _stagedArrivalNpcs) {
        c.releaseFromPresentation();
      }
      _stagedArrivalNpcs.clear();
      return;
    }

    keysPressed.clear();
    TouchInput.instance.releaseAll();
    hubMap.value?.navigator.clear();
    _npcArrivalStartCam = camera.viewfinder.position.clone();
    camera.stop();

    npcArrival.value = info;
    _playCelebrationMusic(_kNpcArrivalFanfare, volume: 0.72);
  }

  void updateNpcArrivalCamera(double t, Vector2 targetWorldPos) {
    final start = _npcArrivalStartCam ?? player.position;
    final viewfinder = camera.viewfinder;
    const peakZoom = kZoom * 1.16;
    if (t < 0.16) {
      final k = Curves.easeOutCubic.transform((t / 0.16).clamp(0.0, 1.0));
      viewfinder.position = Vector2(
        start.x + (targetWorldPos.x - start.x) * k,
        start.y + (targetWorldPos.y - start.y) * k,
      );
      viewfinder.zoom = kZoom + (peakZoom - kZoom) * k;
    } else if (t <= 0.82) {
      viewfinder.position = targetWorldPos.clone();
      viewfinder.zoom = peakZoom;
    } else {
      final k = Curves.easeInOutCubic.transform(((t - 0.82) / 0.18).clamp(0.0, 1.0));
      final back = player.position;
      viewfinder.position = Vector2(
        targetWorldPos.x + (back.x - targetWorldPos.x) * k,
        targetWorldPos.y + (back.y - targetWorldPos.y) * k,
      );
      viewfinder.zoom = peakZoom + (kZoom - peakZoom) * k;
    }
  }

  void finishNpcArrival() {
    if (npcArrival.value == null) return;
    for (final c in _stagedArrivalNpcs) {
      c.releaseFromPresentation();
    }
    _stagedArrivalNpcs.clear();
    _npcArrivalStartCam = null;
    camera.viewfinder.zoom = kZoom;
    camera.viewfinder.position = player.position.clone();
    camera.follow(player);
    npcArrival.value = null;
    _restoreBackgroundMusicIfIdle();
  }

  void _refreshNav() {
    final map = hubMap.value;
    if (map == null) return;
    hubMap.value = map.withFreshNav(this, onArrive: _onArrive);
  }

  void bumpedInto(Rect feet) {
    final zone = seals?.sealedAtWorld(Offset(feet.center.dx, feet.bottom));
    if (zone == null || inputLocked) return;
    _noticeTimer = kSealNoticeSeconds;
    if (sealNotice.value != zone) sealNotice.value = zone;
    if (_bumpCooldown <= 0) {
      _bumpCooldown = 1.6;
      UiSounds.instance.play(UiSound.error);
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    clock.value += dt;
    if (!inputLocked) {
      time.tick(dt, autoWrap: false);
      if (time.reachedDayEnd && sleeping.value == null) {
        _startSleepCutscene();
      }
    }
    _sinceLoad += dt;
    if (_bumpCooldown > 0) _bumpCooldown -= dt;
    if (_noticeTimer > 0) {
      _noticeTimer -= dt;
      if (_noticeTimer <= 0) sealNotice.value = null;
    }
    if (_rewardNoticeTimer > 0) {
      _rewardNoticeTimer -= dt;
      if (_rewardNoticeTimer <= 0) quests.clearRewardNotice();
    }
    _tickPairChats(dt);
    if (cinematic.value == null && _revealQueue.isNotEmpty && _sinceLoad >= kRevealDelay && !inputLocked) {
      _startReveal();
    } else if (npcArrival.value == null &&
        _npcIntroQueue.isNotEmpty &&
        _sinceLoad >= kRevealDelay &&
        !isIndoor &&
        !inputLocked &&
        !_completingPeriod &&
        cinematic.value == null &&
        _revealQueue.isEmpty &&
        periodBanner.value == null &&
        _pendingPeriodAchievement == null &&
        unlockedAchievement.value == null) {
      _startNextNpcArrival();
    }
    introCutscene.value?.tick(dt);
    graduationCutscene.value?.tick(dt);
    dialog.value?.tick(dt);
    lesson.value?.tick(dt);
    quiz.value?.tick(dt);
    if (!isIndoor) {
      hubMap.value?.navigator.update(dt, playerFeet);
      _posSaveTimer += dt;
      if (_posSaveTimer >= 2.0) {
        _posSaveTimer = 0;
        unawaited(savePlayerPosition());
      }
    }
    _checkNpcContact();
    _checkBuildingContact();
    touchLocked.value = inputLocked;
  }

  void openMap() {
    final map = hubMap.value;
    if (map == null || inputLocked || paused || isIndoor) return;
    keysPressed.clear();
    UiSounds.instance.play(UiSound.open);
    mapView.value = HubMapController(map, playerFeet, onPick: _goTo);
  }

  void closeMap() {
    if (mapView.value == null) return;
    UiSounds.instance.play(UiSound.close);
    mapView.value = null;
  }

  void openAchievements() {
    if (inputLocked || paused) return;
    keysPressed.clear();
    UiSounds.instance.play(UiSound.open);
    achievementsOpen.value = true;
  }

  void closeAchievements() {
    if (!achievementsOpen.value) return;
    UiSounds.instance.play(UiSound.close);
    achievementsOpen.value = false;
  }

  void openInventory() {
    if (inputLocked || paused) return;
    keysPressed.clear();
    UiSounds.instance.play(UiSound.open);
    inventoryOpen.value = true;
  }

  void closeInventory() {
    if (!inventoryOpen.value) return;
    UiSounds.instance.play(UiSound.close);
    inventoryOpen.value = false;
  }

  void openPhone() {
    if (inputLocked || paused) return;
    keysPressed.clear();
    UiSounds.instance.play(UiSound.open);
    phoneOpen.value = true;
  }

  void closePhone() {
    if (!phoneOpen.value) return;
    UiSounds.instance.play(UiSound.close);
    phoneOpen.value = false;
  }

  void clearRoute() {
    final nav = hubMap.value?.navigator;
    if (nav == null || !nav.active) return;
    UiSounds.instance.play(UiSound.select);
    nav.clear();
  }

  void _goTo(NavDestination destination) {
    hubMap.value?.navigator.navigateTo(destination, playerFeet);
    UiSounds.instance.play(UiSound.confirm);
    mapView.value = null;
  }

  bool npcBlocks(Rect feet) => npcs.any((n) => n.isActiveInScene && n.footRect.overlaps(feet));

  bool walkableForPlayer(Rect feet) =>
      groundFree(feet) && (isIndoor || !(seals?.blocks(feet) ?? false));

  bool groundFree(Rect feet) {
    final data = mapData;
    if (data != null && data.isIndoor) {
      final mapFeet = Rect.fromLTRB(
        feet.left / kMapScale,
        feet.top / kMapScale,
        feet.right / kMapScale,
        feet.bottom / kMapScale,
      );
      if (!data.isIndoorFloor(mapFeet)) return false;
      final c = collision;
      if (c == null) return true;
      return !c.blocksRect(mapFeet.left, mapFeet.top, mapFeet.right, mapFeet.bottom);
    }
    if (data != null && data.playable.isDefined) {
      final inside = data.playable.isWalkable(
        feet.center.dx / kMapScale / data.tileWidth,
        feet.bottom / kMapScale / data.tileHeight,
      );
      if (!inside) return false;
    }
    final c = collision;
    if (c == null) return true;
    return !c.blocksRect(
      feet.left / kMapScale,
      feet.top / kMapScale,
      feet.right / kMapScale,
      feet.bottom / kMapScale,
    );
  }

  void _startSleepCutscene() {
    keysPressed.clear();
    TouchInput.instance.releaseAll();
    hubMap.value?.navigator.clear();
    dialog.value = null;
    mapView.value = null;
    sleeping.value = time.value.nextDayLabel;
  }

  /// Chamado no meio da cutscene de dormir (tela totalmente escura): vira o dia para 07:00.
  void onSleepMidpoint() {
    time.advanceToNextMorning();
    for (final npc in npcs) {
      npc.resetForNewDay();
    }
  }

  void finishSleepCutscene() {
    sleeping.value = null;
  }

  void _checkBuildingContact() {
    if (!isLoaded || _indoorTransitioning) return;
    if (inputLocked) {
      if (nearBuilding.value != null) nearBuilding.value = null;
      if (atIndoorExit.value) atIndoorExit.value = false;
      if (nearIndoorTask.value != null) nearIndoorTask.value = null;
      if (nearIndoorEgg.value) nearIndoorEgg.value = false;
      return;
    }
    final feet = player.footRectAt(player.position);
    final mapFeet = Rect.fromLTRB(
      feet.left / kMapScale,
      feet.top / kMapScale,
      feet.right / kMapScale,
      feet.bottom / kMapScale,
    );
    if (isIndoor) {
      if (nearBuilding.value != null) nearBuilding.value = null;
      final ent = mapData?.entrance;
      final canExit = ent != null && ent.inflate(18).overlaps(mapFeet);
      if (atIndoorExit.value != canExit) {
        atIndoorExit.value = canExit;
      }

      HubQuest? closestTask;
      var bestDist = double.infinity;
      if (!quests.hasItem && _indoorTaskSpots.isNotEmpty) {
        final feetWorld = playerFeet;
        for (final spot in _indoorTaskSpots) {
          final dist = (feetWorld - Offset(spot.position.x, spot.position.y)).distance;
          final nearZone = spot.mapZone.inflate(22).overlaps(mapFeet) || dist <= 26;
          if (nearZone && dist < bestDist) {
            bestDist = dist;
            closestTask = spot.quest;
          }
        }
      }
      if (nearIndoorTask.value != closestTask) {
        nearIndoorTask.value = closestTask;
      }

      final buildingId = currentIndoorBuilding.value?.id;
      final eggAchievementId =
          buildingId == null ? null : kIndoorEasterEggAchievementByBuildingId[buildingId];
      final eggZones = mapData?.eggZones ?? const <Rect>[];
      final nearEgg = eggAchievementId != null &&
          !_unlockedEasterEggIds.contains(eggAchievementId) &&
          eggZones.any((z) => z.inflate(24).overlaps(mapFeet));
      if (nearIndoorEgg.value != nearEgg) {
        nearIndoorEgg.value = nearEgg;
      }
      return;
    }
    if (atIndoorExit.value) atIndoorExit.value = false;
    if (nearIndoorTask.value != null) nearIndoorTask.value = null;
    if (nearIndoorEgg.value) nearIndoorEgg.value = false;
    // Infla a área dos pés em 26px do mapa (360 graus ao redor do personagem)
    // para detectar a aproximação em qualquer face de qualquer prédio.
    final probe = mapFeet.inflate(26);
    final hit = collision?.buildingTouchingRect(
      probe.left,
      probe.top,
      probe.right,
      probe.bottom,
    );
    if (nearBuilding.value != hit) {
      nearBuilding.value = hit;
    }
  }

  /// Entra na interna (.tmx) do prédio em que o jogador está encostando.
  Future<void> enterNearBuilding() async {
    final building = nearBuilding.value;
    if (building == null) return;
    await enterBuilding(building);
  }

  /// Carrega o `.tmx` da interna de [building] e posiciona o jogador na `entrada`.
  Future<void> enterBuilding(HubBuilding building) async {
    if (_indoorTransitioning || isIndoor || inputLocked) return;
    _indoorTransitioning = true;
    keysPressed.clear();
    TouchInput.instance.releaseAll();
    try {
      await savePlayerPosition();
      _outdoorMapData = mapData;
      _outdoorCollision = collision;
      _savedOutdoorPosition = player.position.clone();

      final indoorData = await MapData.loadTmx(building.tmxAssetPath, images);
      final indoorCollision = await CollisionMap.build(indoorData);

      for (final npc in npcs) {
        npc.setHidden(true);
      }
      if (_fogComponent?.isMounted ?? false) world.remove(_fogComponent!);
      if (_lightingComponent?.isMounted ?? false) world.remove(_lightingComponent!);
      if (_routeTrailComponent?.isMounted ?? false) world.remove(_routeTrailComponent!);

      mapData = indoorData;
      collision = indoorCollision;
      nearBuilding.value = null;
      currentIndoorBuilding.value = building;

      var p = 0;
      for (final layer in indoorData.layers) {
        final comp = TileLayerComponent(
          layer: layer,
          mapData: indoorData,
          isIndoorLayer: true,
        )..priority = p++;
        _indoorLayers.add(comp);
        world.add(comp);
      }

      final ent = indoorData.entrance;
      if (ent != null) {
        final c = ent.center * kMapScale;
        player.position.setValues(
          c.dx - kPlayerW / 2,
          c.dy - kPlayerH + kFootH / 2,
        );
      } else {
        player.position.setZero();
      }
      player.snapToFree();
      final savedOutdoor = _savedOutdoorPosition;
      _indoorBackdropShift = savedOutdoor == null
          ? Offset.zero
          : Offset(
              player.position.x - savedOutdoor.x,
              player.position.y - savedOutdoor.y,
            );
      _populateIndoorNpcs(building, indoorData);
      _refreshIndoorTasks(building, indoorData);
      atIndoorExit.value = true;
      UiSounds.instance.play(UiSound.open);
    } finally {
      _indoorTransitioning = false;
    }
  }

  /// Popula os itens de missão correspondentes aos objetos `type="task"` da interna atual.
  void _refreshIndoorTasks(HubBuilding building, MapData indoorData) {
    _indoorTaskSpots.clear();
    nearIndoorTask.value = null;
    if (!quests.hasItem && indoorData.taskZones.isNotEmpty) {
      final singleZone = indoorData.taskZones.length == 1;
      for (var i = 0; i < indoorData.taskZones.length; i++) {
        final zone = indoorData.taskZones[i];
        final q = quests.indoorTaskForBuilding(
          building.label,
          taskZoneIndex: singleZone ? null : i,
          unlockedTier: beatenPhaseCount,
          isNpcAvailable: isNpcAvailableForQuest,
        );
        if (q != null) {
          _indoorTaskSpots.add(
            IndoorTaskSpot(
              quest: q,
              position: Vector2(zone.center.dx * kMapScale, zone.center.dy * kMapScale),
              mapZone: zone,
            ),
          );
        }
      }
    }
    questPickup.setIndoorTasks(_indoorTaskSpots);
    if (_indoorTaskSpots.isNotEmpty && !questPickup.isMounted) {
      world.add(questPickup);
    }
  }

  /// Coleta o item do objeto `type="task"` próximo ao jogador dentro da interna atual.
  void collectNearIndoorTask() {
    final task = nearIndoorTask.value;
    if (task == null || !isIndoor || quests.hasItem) return;
    UiSounds.instance.play(UiSound.confirm);
    _rewardNoticeTimer = 3.2;
    quests.acceptAndCollect(task);
    nearIndoorTask.value = null;
    _indoorTaskSpots.clear();
    questPickup.setIndoorTasks(const []);
    _trackActiveQuestRoute();
  }

  /// Desbloqueia a conquista secreta do easter egg da interna atual (`biblioteca`,
  /// `espo`, `dce` ou `predio_84`) e, ao encontrar todas as 4, enfileira a
  /// conquista 5 ([kAllEasterEggsAchievementId]) para iniciar somente após o
  /// término da animação da conquista recém-encontrada.
  Future<void> triggerIndoorEasterEgg() async {
    final buildingId = currentIndoorBuilding.value?.id;
    final eggAchievementId =
        buildingId == null ? null : kIndoorEasterEggAchievementByBuildingId[buildingId];
    if (!isIndoor ||
        eggAchievementId == null ||
        _unlockedEasterEggIds.contains(eggAchievementId)) {
      return;
    }
    _unlockedEasterEggIds.add(eggAchievementId);
    nearIndoorEgg.value = false;
    UiSounds.instance.play(UiSound.confirm);
    final repo = conquistaRepository;
    final unlocked = await repo.unlock(eggAchievementId);
    if (unlocked != null) {
      _enqueueUnlockedAchievement(unlocked);
    }
    final all = await repo.findAll(includeLockedSecrets: true);
    _unlockedEasterEggIds
      ..clear()
      ..addAll(
        all
            .where((c) => kSecretEasterEggAchievementIds.contains(c.id) && c.desbloqueada)
            .map((c) => c.id),
      );
    if (_unlockedEasterEggIds.containsAll(kSecretEasterEggAchievementIds)) {
      final masterUnlocked = await repo.unlock(kAllEasterEggsAchievementId);
      if (masterUnlocked != null) {
        _enqueueUnlockedAchievement(masterUnlocked);
      }
    }
    await SaveSlotService.instance.syncActiveSummaryFromState(clock: time);
  }

  /// Seleciona os NPCs que estão atualmente **dentro** de [building] (pela rotina
  /// do horário ou aguardando monitoria), garantindo que nenhum NPC apareça
  /// duplicado fora e dentro do prédio ao mesmo tempo.
  void _populateIndoorNpcs(HubBuilding building, MapData indoorData) {
    final targetLabel = building.label.toUpperCase();
    final visitors = <NpcComponent>[];

    // 1) Colega da missão de ajuda (monitoria) pendente deste prédio vem primeiro.
    final pendingTutoring = currentPendingTutoringMission;
    if (pendingTutoring != null &&
        pendingTutoring.buildingLabel.toUpperCase() == targetLabel) {
      final helperNpc = _npcNamed(pendingTutoring.studentName);
      if (helperNpc != null) {
        visitors.add(helperNpc);
      }
    }

    // 2) Alunos que entraram neste prédio conforme sua rotina diária.
    for (final npc in npcs) {
      if (npc.hasLeftCampus) continue;
      if (visitors.contains(npc)) continue;
      if (npc.isInsideScheduledBuilding &&
          scheduledIndoorBuildingFor(npc.npc.nome, time.value.minutes) == targetLabel) {
        visitors.add(npc);
      }
    }

    final placements = _buildIndoorNpcPlacements(indoorData, visitors.length);
    for (var i = 0; i < visitors.length && i < placements.length; i++) {
      final npc = visitors[i];
      final placement = placements[i];
      npc.enterIndoorAt(
        placement.home,
        waypoints: placement.waypoints,
        buildingLabel: building.label,
      );
    }
  }

  /// Constrói até [count] pontos distribuídos pelo interior navegável da interna,
  /// junto com a vizinhança conectada de waypoints locais de cada NPC, adaptando-se
  /// ao formato e tamanho de cada `.tmx` sem atravessar `type="building"`.
  List<({Vector2 home, List<Vector2> waypoints})> _buildIndoorNpcPlacements(
    MapData indoorData,
    int count,
  ) {
    if (count <= 0) return const [];
    final tileW = indoorData.tileWidth * kMapScale;
    final tileH = indoorData.tileHeight * kMapScale;
    final entCenter = indoorData.entrance != null
        ? Vector2(
            indoorData.entrance!.center.dx * kMapScale,
            indoorData.entrance!.center.dy * kMapScale,
          )
        : Vector2(
            player.position.x + kPlayerW / 2,
            player.position.y + kPlayerH - kFootH / 2,
          );

    final tiles = indoorData.groundTiles.isNotEmpty
        ? indoorData.groundTiles
        : indoorData.occupiedTiles;

    Vector2 keyWorldPos(int key) {
      final (tx, ty) = MapData.decodeTileKey(key);
      return Vector2((tx + 0.5) * tileW, (ty + 0.8) * tileH);
    }

    Rect feetAt(Vector2 pos) => Rect.fromLTWH(
          pos.x - kNpcFootW / 2,
          pos.y - kNpcFootH,
          kNpcFootW,
          kNpcFootH,
        );

    bool canStandAt(Vector2 pos, {double margin = 1.2}) =>
        groundFree(feetAt(pos).inflate(margin));

    bool stepFreeBetween(Vector2 a, Vector2 b) {
      for (final t in const [0.25, 0.5, 0.75]) {
        final p = a + (b - a) * t;
        if (!canStandAt(p, margin: 1.2)) return false;
      }
      return true;
    }

    int? startKey;
    var bestStartDist = double.infinity;
    for (final key in tiles) {
      final pos = keyWorldPos(key);
      if (!canStandAt(pos, margin: 0.4)) continue;
      final d = pos.distanceTo(entCenter);
      if (d < bestStartDist) {
        bestStartDist = d;
        startKey = key;
      }
    }

    final bfsDist = <int, int>{};
    final adj = <int, List<int>>{};
    if (startKey != null) {
      final queue = <int>[startKey];
      bfsDist[startKey] = 0;
      var head = 0;
      const dirs = [(1, 0), (-1, 0), (0, 1), (0, -1)];
      while (head < queue.length) {
        final curKey = queue[head++];
        final (cx, cy) = MapData.decodeTileKey(curKey);
        final curPos = keyWorldPos(curKey);
        final neighbors = adj.putIfAbsent(curKey, () => <int>[]);
        for (final (dx, dy) in dirs) {
          final nx = cx + dx;
          final ny = cy + dy;
          final nKey = ((nx + 32768) * 65536) + (ny + 32768);
          if (!tiles.contains(nKey)) continue;
          final nextPos = keyWorldPos(nKey);
          if (!canStandAt(nextPos, margin: 1.2)) continue;
          if (!stepFreeBetween(curPos, nextPos)) continue;
          neighbors.add(nKey);
          if (!bfsDist.containsKey(nKey)) {
            bfsDist[nKey] = bfsDist[curKey]! + 1;
            queue.add(nKey);
          }
        }
      }
    }

    bool notOnTask(int key) {
      final pos = keyWorldPos(key);
      final mapPoint = Offset(pos.x / kMapScale, pos.y / kMapScale);
      return !indoorData.taskZones.any((z) => z.inflate(16).contains(mapPoint));
    }

    // Prioriza tiles abertos no interior da sala (grau 4 com vizinhos livres),
    // evitando corredores estreitos de entrada ou cantos colados na porta.
    var pool = <int>[
      for (final entry in adj.entries)
        if ((bfsDist[entry.key] ?? 0) >= 4 &&
            entry.value.length == 4 &&
            notOnTask(entry.key) &&
            entry.value.fold<int>(0, (sum, n) => sum + (adj[n]?.length ?? 0)) >= 14)
          entry.key,
    ];
    if (pool.length < count) {
      pool = <int>[
        for (final entry in adj.entries)
          if ((bfsDist[entry.key] ?? 0) >= 3 &&
              entry.value.length >= 3 &&
              notOnTask(entry.key))
            entry.key,
      ];
    }
    if (pool.isEmpty) {
      pool = <int>[
        for (final key in bfsDist.keys)
          if ((bfsDist[key] ?? 0) >= 2 && notOnTask(key)) key,
      ];
    }

    pool.sort((a, b) => (bfsDist[a] ?? 0).compareTo(bfsDist[b] ?? 0));

    final chosenKeys = <int>[];
    if (pool.isNotEmpty) {
      final minD = bfsDist[pool.first] ?? 4;
      final rawMaxD = bfsDist[pool.last] ?? minD;
      final maxD = rawMaxD > 45 ? 45 : rawMaxD;
      final denom = count > 1 ? count - 1 : 1;

      for (var i = 0; i < count; i++) {
        final targetD = minD + (maxD - minD) * (i / denom);
        final ranked = List<int>.from(pool)
          ..sort(
            (a, b) => ((bfsDist[a] ?? 0) - targetD)
                .abs()
                .compareTo(((bfsDist[b] ?? 0) - targetD).abs()),
          );
        for (final candidateKey in ranked) {
          final candidatePos = keyWorldPos(candidateKey);
          if (chosenKeys.any((k) => keyWorldPos(k).distanceTo(candidatePos) < 26)) {
            continue;
          }
          chosenKeys.add(candidateKey);
          break;
        }
      }
      // Caso a sala seja muito compacta (ex.: Banco), reduz espaçamento mínimo para preencher.
      if (chosenKeys.length < count) {
        for (final candidateKey in pool) {
          if (chosenKeys.length >= count) break;
          final candidatePos = keyWorldPos(candidateKey);
          if (chosenKeys.any((k) => keyWorldPos(k).distanceTo(candidatePos) < 18)) {
            continue;
          }
          chosenKeys.add(candidateKey);
        }
      }
    }

    List<Vector2> localWaypointsFor(int homeKey) {
      final result = <Vector2>[];
      final visitedLocal = <int>{homeKey};
      final q = <(int, int)>[(homeKey, 0)];
      var head = 0;
      while (head < q.length) {
        final (cur, depth) = q[head++];
        if (depth >= 1) {
          result.add(keyWorldPos(cur));
        }
        if (depth < 4) {
          for (final next in adj[cur] ?? const <int>[]) {
            if (visitedLocal.add(next) && notOnTask(next)) {
              q.add((next, depth + 1));
            }
          }
        }
      }
      return result;
    }

    return [
      for (final key in chosenKeys)
        (
          home: keyWorldPos(key),
          waypoints: localWaypointsFor(key),
        ),
    ];
  }

  /// Sai da interna atual e volta para o Hub na frente do prédio correspondente.
  void exitIndoorBuilding() {
    if (_indoorTransitioning || !isIndoor || inputLocked) return;
    _indoorTransitioning = true;
    keysPressed.clear();
    TouchInput.instance.releaseAll();
    try {
      for (final comp in _indoorLayers) {
        if (comp.isMounted) world.remove(comp);
      }
      _indoorLayers.clear();

      mapData = _outdoorMapData;
      collision = _outdoorCollision;
      currentIndoorBuilding.value = null;
      atIndoorExit.value = false;
      nearIndoorTask.value = null;
      nearIndoorEgg.value = false;
      _indoorTaskSpots.clear();

      for (final npc in npcs) {
        npc.exitIndoor();
        npc.setHidden(isNpcHiddenOutdoors(npc));
      }
      if (_fogComponent != null && !_fogComponent!.isMounted) {
        world.add(_fogComponent!);
      }
      if (_lightingComponent != null && !_lightingComponent!.isMounted) {
        world.add(_lightingComponent!);
      }
      if (_routeTrailComponent != null && !_routeTrailComponent!.isMounted) {
        world.add(_routeTrailComponent!);
      }
      questPickup.setIndoorTasks(const []);
      if (!questPickup.isMounted) {
        world.add(questPickup);
      }

      if (_savedOutdoorPosition != null) {
        player.position.setFrom(_savedOutdoorPosition!);
        if (!walkableForPlayer(player.footRectAt(player.position))) {
          player.snapToFree();
        }
      }
      UiSounds.instance.play(UiSound.close);
    } finally {
      _indoorTransitioning = false;
    }
    _checkBuildingContact();
    if (quests.active != null) {
      _trackActiveQuestRoute();
    }
  }

  void _checkNpcContact() {
    if (!isLoaded) return;
    if (inputLocked) {
      if (nearNpc.value != null) nearNpc.value = null;
      return;
    }
    final feet = player.footRectAt(player.position);
    final feetCenter = feet.center;
    NpcComponent? closest;
    var bestDist = double.infinity;
    for (final npc in npcs) {
      if (!npc.isActiveInScene) continue;
      if (isNpcSealed(npc.npc)) continue;
      final near = npc.touchRect.inflate(14).overlaps(feet);
      if (!near) continue;
      final d = (Offset(npc.position.x, npc.position.y) - feetCenter).distance;
      if (d < bestDist) {
        bestDist = d;
        closest = npc;
      }
    }
    if (nearNpc.value != closest) {
      nearNpc.value = closest;
    }
  }

  /// Abre conversa com o NPC próximo quando o jogador aciona o botão/tecla de conversar.
  void talkToNearNpc() {
    final target = nearNpc.value;
    if (target == null || inputLocked) return;
    keysPressed.clear();
    TouchInput.instance.releaseAll();
    _openDialog(target);
  }

  void _tickPairChats(double dt) {
    if (inputLocked || npcs.length < 2) return;
    _pairChatCheckTimer -= dt;
    if (_pairChatCheckTimer > 0) return;
    _pairChatCheckTimer = 1.4;

    final view = camera.visibleWorldRect.inflate(40);
    for (var i = 0; i < npcs.length; i++) {
      final a = npcs[i];
      if (!a.canPairChat || !view.contains(a.position.toOffset())) continue;
      for (var j = i + 1; j < npcs.length; j++) {
        final b = npcs[j];
        if (!b.canPairChat || !view.contains(b.position.toOffset())) continue;
        if (a.position.distanceTo(b.position) > 46) continue;
        final key = a.npc.nome.compareTo(b.npc.nome) <= 0 ? '${a.npc.nome}|${b.npc.nome}' : '${b.npc.nome}|${a.npc.nome}';
        final turn = _pairChatTurns[key] ?? 0;
        _pairChatTurns[key] = turn + 1;
        final (lineA, lineB) = resolvePairChat(a.npc.nome, b.npc.nome, turn: turn);
        a.startPairChat(b.position, lineA, delay: 0);
        b.startPairChat(a.position, lineB, delay: 2.1);
        return;
      }
    }
  }

  NpcComponent? _npcNamed(String name) {
    for (final npc in npcs) {
      if (npc.npc.nome == name &&
          (npc.isActiveInScene || (isIndoor && !npc.hasLeftCampus))) {
        return npc;
      }
    }
    return null;
  }

  /// Posição e rótulo do objetivo atual da mini-missão para exibir no mapa e minimapa.
  ({Offset position, String label, bool isPickup})? get questMapObjective {
    final active = quests.active;
    if (active == null) return null;
    if (!quests.hasItem) {
      if (active.pickupNpc != null) {
        final npc = _npcNamed(active.pickupNpc!);
        if (npc == null) return null;
        final pos = npc.mapOutdoorPosition;
        return (
          position: Offset(pos.x, pos.y - kNpcFootH / 2),
          label: 'PEGAR: ${active.itemName.toUpperCase()} (${active.pickupNpc!.toUpperCase()})',
          isPickup: true,
        );
      }
      final spot = (!isIndoor ? questPickup.worldCenter : null) ??
          _placeWorldOffset(active.pickupPlace);
      if (spot == null) return null;
      return (
        position: spot,
        label: 'PEGAR: ${active.itemName.toUpperCase()} (${active.pickupPlace!})',
        isPickup: true,
      );
    }
    final target = _npcNamed(active.target);
    if (target == null) return null;
    final pos = target.mapOutdoorPosition;
    return (
      position: Offset(pos.x, pos.y - kNpcFootH / 2),
      label: 'ENTREGAR: ${active.target.toUpperCase()}',
      isPickup: false,
    );
  }

  Offset? _placeWorldOffset(String? placeName) {
    final place = placeNamed(placeName);
    final data = _outdoorMapData ?? mapData;
    if (place == null || data == null) return null;
    final raw = Offset(
      place.tileX * data.tileWidth * kMapScale,
      place.tileY * data.tileHeight * kMapScale,
    );
    final nav = hubMap.value?.nav;
    if (nav == null) return raw;
    // Faz snap apenas localmente (até ~4 tiles da entrada do prédio) para nunca
    // deslocar o marcador de um prédio para outra região do campus.
    final v = nav.nearestVertex(raw, inComponent: _playerNavComponent, maxRing: 8) ??
        nav.nearestVertex(raw, maxRing: 8);
    return v == null ? raw : nav.positionOf(v);
  }

  void _trackActiveQuestRoute() {
    final nav = hubMap.value?.navigator;
    final active = quests.active;
    if (nav == null || active == null) return;
    final startFeet = isIndoor && _savedOutdoorPosition != null
        ? Offset(
            _savedOutdoorPosition!.x + kPlayerW / 2,
            _savedOutdoorPosition!.y + kPlayerH - kFootH / 2,
          )
        : playerFeet;
    if (!quests.hasItem) {
      if (active.pickupNpc != null) {
        final indoorLabel = currentIndoorBuildingLabelForNpc(active.pickupNpc!);
        if (indoorLabel != null) {
          final buildingSpot = _placeWorldOffset(indoorLabel);
          if (buildingSpot != null) {
            nav.navigateTo(
              NavDestination.quest(
                'BUSCAR: ${active.pickupNpc!.toUpperCase()} (DENTRO: $indoorLabel)',
                position: buildingSpot,
              ),
              startFeet,
            );
            return;
          }
        }
        final npc = _npcNamed(active.pickupNpc!);
        if (npc != null) {
          nav.navigateTo(NavDestination.quest('BUSCAR: ${active.pickupNpc!.toUpperCase()}', npc: npc), startFeet);
        }
        return;
      }
      final spot = (!isIndoor ? questPickup.worldCenter : null) ??
          _placeWorldOffset(active.pickupPlace);
      if (spot != null) {
        nav.navigateTo(NavDestination.quest('BUSCAR: ${active.pickupPlace!}', position: spot), startFeet);
      }
      return;
    }
    final targetIndoorLabel = currentIndoorBuildingLabelForNpc(active.target);
    if (targetIndoorLabel != null) {
      final buildingSpot = _placeWorldOffset(targetIndoorLabel);
      if (buildingSpot != null) {
        nav.navigateTo(
          NavDestination.quest(
            'ENTREGAR: ${active.target.toUpperCase()} (DENTRO: $targetIndoorLabel)',
            position: buildingSpot,
          ),
          startFeet,
        );
        return;
      }
    }
    final target = _npcNamed(active.target);
    if (target != null) {
      nav.navigateTo(NavDestination.quest('ENTREGAR: ${active.target.toUpperCase()}', npc: target), startFeet);
    }
  }

  void openTutoringMission(TutoringMission mission) {
    if (activeTutoring.value != null) return;
    keysPressed.clear();
    TouchInput.instance.releaseAll();
    UiSounds.instance.play(UiSound.open);
    activeTutoring.value = mission;
  }

  void closeTutoringMission() {
    if (activeTutoring.value == null) return;
    UiSounds.instance.play(UiSound.close);
    activeTutoring.value = null;
  }

  void completeTutoringMission() {
    final mission = activeTutoring.value;
    if (mission == null) return;
    activeTutoring.value = null;
    final firstTime = !_completedTutoringIds.contains(mission.id);
    unawaited(() async {
      await _markTutoringDone(mission.id);
      if (firstTime) {
        await perfilRepository.adicionarSaldo(kTutoringRewardCoins);
        await SaveSlotService.instance.syncActiveSummaryFromState(clock: time);
      }
    }());
    UiSounds.instance.play(UiSound.confirm);
  }

  void collectQuestItem() {
    if (quests.active == null || quests.hasItem) return;
    _rewardNoticeTimer = 3.2;
    quests.collectActiveItem();
    _trackActiveQuestRoute();
  }

  void _openDialog(NpcComponent npc) {
    final base = kNpcDialogs[npc.npc.nome];
    if (base == null || isNpcSealed(npc.npc)) return;
    final locked = lockedZoneForNpc(npc.npc);
    final pickup = quests.pickupFor(npc.npc.nome);
    final delivery = locked == null && pickup == null ? quests.deliveryFor(npc.npc.nome) : null;
    final offer = !isIndoor && locked == null && pickup == null && delivery == null
        ? quests.offerFor(
            npc.npc.nome,
            unlockedTier: completedPeriodCount,
            isNpcAvailable: isNpcAvailableForQuest,
            isPlaceAvailable: isPlaceAvailableForQuest,
          )
        : null;

    final pendingIndoorTutoring = pendingIndoorTutoringFor(npc.npc.nome);

    final NpcDialogScript script;
    if (pendingIndoorTutoring != null) {
      script = NpcDialogScript(
        speaker: base.speaker,
        role: 'MONITORIA · ${pendingIndoorTutoring.subjectLabel.toUpperCase()}',
        portrait: base.portrait,
        text: pendingIndoorTutoring.askHelpText,
        options: [
          DialogOption('Ajudar ${pendingIndoorTutoring.studentName} agora', DialogAction.startTutoring),
          const DialogOption('Volto já', DialogAction.close),
        ],
      );
    } else if (pickup != null) {
      script = questPickupDialog(base, pickup);
    } else if (locked != null) {
      script = lockedProfessorDialog(base, requirementFor(locked));
    } else if (delivery != null) {
      script = questDeliveryDialog(base, delivery);
    } else if (offer != null) {
      script = questOfferDialog(base, offer);
    } else {
      final turn = _dialogTurns[npc.npc.nome] ?? 0;
      _dialogTurns[npc.npc.nome] = turn + 1;
      script = resolveNpcDialog(
        npcName: npc.npc.nome,
        base: base,
        time: time.value,
        stop: npc.currentStop,
        progression: progression,
        completedQuests: quests.completed.length,
        turn: turn,
        lessonSeen: _seenLessonProfessors.contains(npc.npc.nome),
        quizPassed: _passedQuizProfessors.contains(npc.npc.nome),
        passedQuizProfessors: _passedQuizProfessors,
        tutoringDone: isTutoringDoneForProfessor(npc.npc.nome),
        pendingTutoring: tutoringMissionForProfessor(npc.npc.nome),
        indoorBuildingLabel: isIndoor ? currentIndoorBuilding.value?.label : null,
      );
    }
    UiSounds.instance.play(UiSound.open);
    dialog.value = NpcDialogController(
      script,
      onChoose: (option) {
        dialog.value = null;
        switch (option.action) {
          case DialogAction.learn:
            openLesson(npc.npc);
          case DialogAction.quiz:
            openQuiz(npc.npc);
          case DialogAction.startTutoring:
            if (pendingIndoorTutoring != null) {
              openTutoringMission(pendingIndoorTutoring);
            }
          case DialogAction.acceptQuest:
            if (offer != null) {
              _rewardNoticeTimer = 3.2;
              quests.accept(offer);
              if (isIndoor && currentIndoorBuilding.value != null && mapData != null) {
                _refreshIndoorTasks(currentIndoorBuilding.value!, mapData!);
              }
              _trackActiveQuestRoute();
            }
          case DialogAction.collectQuestItem:
            if (pickup != null) collectQuestItem();
          case DialogAction.completeQuest:
            if (delivery != null) {
              _rewardNoticeTimer = 3.8;
              if (hubMap.value?.navigator.destination?.kind == DestinationKind.quest) {
                hubMap.value?.navigator.clear();
              }
              unawaited(
                quests.completeActive(unlockedTier: completedPeriodCount).then((_) async {
                  final count = quests.completed.length;
                  const milestones = [
                    (1, 'c2000001-7d3b-4e91-8a52-6c0f9e2b4d01'),
                    (5, 'c2000002-7d3b-4e91-8a52-6c0f9e2b4d02'),
                    (10, 'c2000003-7d3b-4e91-8a52-6c0f9e2b4d03'),
                  ];
                  Conquista? latestUnlocked;
                  for (final (threshold, id) in milestones) {
                    if (count >= threshold) {
                      final c = await const ConquistaRepository().unlock(id);
                      if (c != null) latestUnlocked = c;
                    }
                  }
                  if (latestUnlocked != null) {
                    unlockedAchievement.value = latestUnlocked;
                  }
                  await SaveSlotService.instance.syncActiveSummaryFromState(clock: time);
                }),
              );
            }
          case DialogAction.close:
            break;
          default:
            onDialogAction?.call(option.action);
        }
      },
    );
  }

  void openLesson(Npc npc) {
    final script = kNpcDialogs[npc.nome];
    final content = kLessons[npc.nome];
    if (script == null || content == null) return;
    keysPressed.clear();
    UiSounds.instance.play(UiSound.open);
    final bossBeaten = _isBossBeatenForProfessor(npc.nome);
    lesson.value = LessonController(
      content,
      script,
      bossAlreadyBeaten: bossBeaten,
      onFinish: (end) {
        lesson.value = null;
        unawaited(_markLessonSeen(npc.nome));
        if (end == LessonEnd.boss) {
          final bossAction = _bossActionForProfessor(npc.nome);
          if (bossAction != null) {
            keysPressed.clear();
            onDialogAction?.call(bossAction);
          }
        } else if (end == LessonEnd.quiz) {
          openQuiz(npc);
        }
      },
    );
  }

  void closeLesson() {
    final current = lesson.value;
    if (current == null) return;
    if (current.isLast) {
      for (final name in kLessons.keys) {
        if (kNpcDialogs[name]?.speaker == current.teacher.speaker) {
          unawaited(_markLessonSeen(name));
          break;
        }
      }
    }
    UiSounds.instance.play(UiSound.close);
    lesson.value = null;
  }

  Future<void> openQuiz(Npc npc) async {
    final script = kNpcDialogs[npc.nome];
    if (script == null || _quizLoading || quiz.value != null) return;
    keysPressed.clear();
    _quizLoading = true;
    try {
      final repository = quizRepository;
      final data = await repository.findByNpc(npc.id);
      if (data == null || data.perguntas.isEmpty) {
        UiSounds.instance.play(UiSound.error);
        return;
      }
      final previous = await repository.lastScore(data.id);
      final student = await perfilRepository.nome();
      final bossBeaten = _isBossBeatenForProfessor(npc.nome);
      final wasAlreadyPassed = _passedQuizProfessors.contains(npc.nome);
      var passedThisAttempt = false;
      var periodTriggered = false;
      UiSounds.instance.play(UiSound.open);
      quiz.value = QuizController(
        data,
        teacher: script,
        student: student ?? 'Jogador',
        previousScore: previous,
        continueLabel: npc.nome == 'Silvio' ? 'FORMAR-SE!' : 'CONCLUIR PERÍODO',
        onGraded: (answers) async {
          await repository.saveAnswers(data, answers);
          final total = data.perguntas.length;
          var acertos = 0;
          for (final p in data.perguntas) {
            final chosen = answers[p.id];
            if (chosen != null && p.alternativas.any((a) => a.id == chosen && a.correta)) {
              acertos++;
            }
          }
          if (total > 0 && acertos * 10 >= total * 6) {
            passedThisAttempt = true;
            _passedQuizProfessors.add(npc.nome);
          }
          await SaveSlotService.instance.syncActiveSummaryFromState(clock: time);
        },
        onExit: () {
          quiz.value = null;
          if (passedThisAttempt && !wasAlreadyPassed && !periodTriggered && bossBeaten) {
            periodTriggered = true;
            unawaited(_completeProfessorPeriod(npc.nome));
          }
        },
        onContinue: bossBeaten
            ? () {
                quiz.value = null;
                keysPressed.clear();
                if (!periodTriggered && !wasAlreadyPassed) {
                  periodTriggered = true;
                  unawaited(_completeProfessorPeriod(npc.nome));
                }
              }
            : null,
      );
    } finally {
      _quizLoading = false;
    }
  }

  void closeQuiz() {
    if (quiz.value == null) return;
    UiSounds.instance.play(UiSound.close);
    quiz.value = null;
  }

  void closeDialog() {
    if (dialog.value == null) return;
    UiSounds.instance.play(UiSound.close);
    dialog.value = null;
  }

  static final Map<LogicalKeyboardKey, int> _optionKeys = {
    LogicalKeyboardKey.digit1: 0,
    LogicalKeyboardKey.digit2: 1,
    LogicalKeyboardKey.digit3: 2,
    LogicalKeyboardKey.digit4: 3,
    LogicalKeyboardKey.numpad1: 0,
    LogicalKeyboardKey.numpad2: 1,
    LogicalKeyboardKey.numpad3: 2,
    LogicalKeyboardKey.numpad4: 3,
  };

  KeyEventResult _dialogKey(NpcDialogController dialog, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.handled;
    final key = event.logicalKey;
    final settings = GameSettings.instance;
    final down = event is KeyDownEvent;
    if (key == LogicalKeyboardKey.escape) {
      if (down) closeDialog();
    } else if (settings.matches(GameAction.moveUp, key)) {
      dialog.moveSelection(-1);
    } else if (settings.matches(GameAction.moveDown, key)) {
      dialog.moveSelection(1);
    } else if (down &&
        (settings.matches(GameAction.interact, key) ||
            key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter ||
            key == LogicalKeyboardKey.space)) {
      dialog.confirm();
    } else if (down && _optionKeys.containsKey(key)) {
      dialog.confirm(_optionKeys[key]);
    }
    return KeyEventResult.handled;
  }

  static bool _isConfirm(LogicalKeyboardKey key) =>
      GameSettings.instance.matches(GameAction.interact, key) ||
      key == LogicalKeyboardKey.enter ||
      key == LogicalKeyboardKey.numpadEnter ||
      key == LogicalKeyboardKey.space;

  KeyEventResult _lessonKey(LessonController lesson, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.handled;
    final key = event.logicalKey;
    final settings = GameSettings.instance;
    final down = event is KeyDownEvent;
    if (key == LogicalKeyboardKey.escape) {
      if (down) closeLesson();
    } else if (settings.matches(GameAction.moveUp, key)) {
      lesson.moveSelection(-1);
    } else if (settings.matches(GameAction.moveDown, key)) {
      lesson.moveSelection(1);
    } else if (down && settings.matches(GameAction.moveLeft, key)) {
      lesson.back();
    } else if (down && settings.matches(GameAction.moveRight, key)) {
      lesson.next();
    } else if (down && _isConfirm(key)) {
      lesson.advance();
    } else if (down && _optionKeys.containsKey(key)) {
      lesson.choose(_optionKeys[key]!);
    }
    return KeyEventResult.handled;
  }

  KeyEventResult _quizKey(QuizController quiz, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.handled;
    final key = event.logicalKey;
    final settings = GameSettings.instance;
    final down = event is KeyDownEvent;
    if (key == LogicalKeyboardKey.escape) {
      if (down && !quiz.cancel()) closeQuiz();
    } else if (settings.matches(GameAction.moveUp, key)) {
      quiz.up();
    } else if (settings.matches(GameAction.moveDown, key)) {
      quiz.down();
    } else if (settings.matches(GameAction.moveLeft, key)) {
      quiz.left();
    } else if (settings.matches(GameAction.moveRight, key)) {
      quiz.right();
    } else if (down && _isConfirm(key)) {
      quiz.interact();
    } else if (down && _optionKeys.containsKey(key)) {
      quiz.mark(_optionKeys[key]!);
    }
    return KeyEventResult.handled;
  }

  KeyEventResult _mapKey(HubMapController map, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.handled;
    final key = event.logicalKey;
    final settings = GameSettings.instance;
    final down = event is KeyDownEvent;
    if (key == LogicalKeyboardKey.escape || settings.matches(GameAction.map, key)) {
      if (down) closeMap();
    } else if (settings.matches(GameAction.moveUp, key) || settings.matches(GameAction.moveLeft, key)) {
      map.moveSelection(-1);
    } else if (settings.matches(GameAction.moveDown, key) || settings.matches(GameAction.moveRight, key)) {
      map.moveSelection(1);
    } else if (down &&
        (settings.matches(GameAction.interact, key) ||
            key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter ||
            key == LogicalKeyboardKey.space)) {
      map.confirm();
    } else if (down && (key == LogicalKeyboardKey.backspace || key == LogicalKeyboardKey.delete)) {
      clearRoute();
    }
    return KeyEventResult.handled;
  }

  @override
  void releaseHeldKeys() => keysPressed.clear();

  @override
  void onTouchAction(GameAction action) {
    if (action != GameAction.interact) return;
    if (graduationCutscene.value != null) {
      graduationCutscene.value!.advance();
      return;
    }
    if (introCutscene.value != null) {
      introCutscene.value!.advance();
      return;
    }
    if (cinematic.value != null) {
      cinematic.value!.skip();
      return;
    }
    if (activeTutoring.value != null) return;
    if (phoneOpen.value) {
      closePhone();
    } else if (!inputLocked) {
      openPhone();
    }
  }

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.f9 &&
        (kDebugMode || const bool.fromEnvironment('DEV_TOOLS')) &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      this.keysPressed.clear();
      debugTriggerGraduationCutscene();
      return KeyEventResult.handled;
    }
    final grad = graduationCutscene.value;
    if (grad != null) {
      this.keysPressed.clear();
      if (event is KeyDownEvent) {
        if (event.logicalKey == LogicalKeyboardKey.escape) {
          grad.finish();
        } else if (_isConfirm(event.logicalKey)) {
          grad.advance();
        }
      }
      return KeyEventResult.handled;
    }
    final intro = introCutscene.value;
    if (intro != null) {
      this.keysPressed.clear();
      if (event is KeyDownEvent) {
        if (event.logicalKey == LogicalKeyboardKey.escape) {
          intro.skipAll();
        } else if (_isConfirm(event.logicalKey)) {
          intro.advance();
        }
      }
      return KeyEventResult.handled;
    }
    final cine = cinematic.value;
    if (cine != null) {
      this.keysPressed.clear();
      if (event is KeyDownEvent && (_isConfirm(event.logicalKey) || event.logicalKey == LogicalKeyboardKey.escape)) {
        cine.skip();
      }
      return KeyEventResult.handled;
    }
    if (npcArrival.value != null) {
      this.keysPressed.clear();
      if (event is KeyDownEvent && (_isConfirm(event.logicalKey) || event.logicalKey == LogicalKeyboardKey.escape)) {
        finishNpcArrival();
      }
      return KeyEventResult.handled;
    }
    final openQuiz = quiz.value;
    if (openQuiz != null) {
      this.keysPressed.clear();
      return _quizKey(openQuiz, event);
    }
    final openLesson = lesson.value;
    if (openLesson != null) {
      this.keysPressed.clear();
      return _lessonKey(openLesson, event);
    }
    if (_quizLoading) {
      this.keysPressed.clear();
      return KeyEventResult.handled;
    }
    final open = dialog.value;
    if (open != null) {
      this.keysPressed
        ..clear()
        ..addAll(keysPressed);
      return _dialogKey(open, event);
    }
    final map = mapView.value;
    if (map != null) {
      this.keysPressed.clear();
      return _mapKey(map, event);
    }
    if (achievementsOpen.value) {
      this.keysPressed.clear();
      final key = event.logicalKey;
      if (event is KeyDownEvent &&
          (key == LogicalKeyboardKey.escape || GameSettings.instance.matches(GameAction.achievements, key))) {
        closeAchievements();
      }
      return KeyEventResult.handled;
    }
    if (inventoryOpen.value) {
      this.keysPressed.clear();
      final key = event.logicalKey;
      if (event is KeyDownEvent &&
          (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyI)) {
        closeInventory();
      }
      return KeyEventResult.handled;
    }
    if (activeTutoring.value != null) {
      this.keysPressed.clear();
      if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
        closeTutoringMission();
      }
      return KeyEventResult.handled;
    }
    if (phoneOpen.value) {
      this.keysPressed.clear();
      final key = event.logicalKey;
      if (event is KeyDownEvent &&
          (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyE)) {
        closePhone();
      }
      return KeyEventResult.handled;
    }
    // O Esc sobe para a tela, que abre as configurações.
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent &&
        nearNpc.value != null &&
        _isConfirm(event.logicalKey)) {
      talkToNearNpc();
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent && GameSettings.instance.matches(GameAction.map, event.logicalKey)) {
      openMap();
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent && GameSettings.instance.matches(GameAction.achievements, event.logicalKey)) {
      openAchievements();
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.keyI) {
      openInventory();
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.keyE) {
      openPhone();
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.backspace || event.logicalKey == LogicalKeyboardKey.delete)) {
      clearRoute();
      return KeyEventResult.handled;
    }
    this.keysPressed
      ..clear()
      ..addAll(keysPressed);
    return KeyEventResult.handled;
  }
}

enum Facing { up, upRight, right, downRight, down, downLeft, left, upLeft }

const double kPlayerFrameSize = 92;
const int kPlayerFrameCount = 8;
const double kPlayerStepTime = 0.09;
const double kPlayerDrawSize = 28;

const Map<Facing, String> _kFacingFiles = {
  Facing.up: 'up.png',
  Facing.upRight: 'up-right.png',
  Facing.right: 'right.png',
  Facing.downRight: 'down-right.png',
  Facing.down: 'down.png',
  Facing.downLeft: 'down-left.png',
  Facing.left: 'left.png',
  Facing.upLeft: 'up-left.png',
};

class PlayerComponent extends PositionComponent with HasGameReference<HubGame> {
  final Map<Facing, SpriteAnimationTicker> _animations = {};
  final Set<Facing> _mirroredFacings = {};
  Facing _facing = Facing.down;
  bool _moving = false;
  bool _spawned = false;
  bool _usesNpcSheet = false;
  double _npcAspect = 192 / 288;
  final Map<Facing, Sprite> _idleSprites = {};
  HubDirectionalSheetLayout? _directionalLayout;
  final Paint _paint = Paint()..filterQuality = FilterQuality.none;

  PlayerComponent() : super(size: Vector2(kPlayerW, kPlayerH), anchor: Anchor.topLeft);

  Facing get facing => _facing;

  @override
  Future<void> onLoad() async {
    final selected = SelectedCharacterService.instance.current;
    final studentPath = selected.hubStudentSheetPath;
    final directionalLayout = selected.hubStudentDirectionalLayout;
    if (studentPath != null &&
        directionalLayout != null &&
        await _loadDirectionalSheet(studentPath, directionalLayout)) {
      _directionalLayout = directionalLayout;
      return;
    }
    if (studentPath != null && directionalLayout == null) {
      final studentSheet = NpcSheet(
        studentPath,
        frameW: 192,
        frameH: 288,
        bodyH: 256,
        footY: 276,
      );
      final studentDef = NpcSpriteDef(
        front: NpcAnim(studentSheet, const [(0, 0)], stepTime: 1),
        walkDown: NpcAnim(studentSheet, const [(0, 1), (0, 0), (0, 2), (0, 0)], stepTime: 0.14),
        walkLeft: NpcAnim(studentSheet, const [(1, 0), (1, 1), (1, 0), (1, 2)], stepTime: 0.14),
        walkRight: NpcAnim(studentSheet, const [(2, 0), (2, 1), (2, 0), (2, 2)], stepTime: 0.14),
        walkUp: NpcAnim(studentSheet, const [(3, 1), (3, 0), (3, 2), (3, 0)], stepTime: 0.14),
      );
      if (await _loadFromNpcDef(studentDef)) {
        _usesNpcSheet = true;
        return;
      }
    }

    final npcDef = selected.npcName == null ? null : kNpcSprites[selected.npcName!];
    if (npcDef != null && await _loadFromNpcDef(npcDef)) {
      _usesNpcSheet = true;
      return;
    }

    final walkDir = selected.hubWalkDir;
    for (final entry in _kFacingFiles.entries) {
      try {
        final image = await game.images.load('$walkDir${entry.value}');
        _animations[entry.key] = SpriteAnimation.fromFrameData(
          image,
          SpriteAnimationData.sequenced(
            amount: kPlayerFrameCount,
            stepTime: kPlayerStepTime,
            textureSize: Vector2.all(kPlayerFrameSize),
          ),
        ).createTicker();
      } catch (_) {}
    }
  }

  Future<bool> _loadDirectionalSheet(String path, HubDirectionalSheetLayout layout) async {
    try {
      final img = await game.images.load(path);
      final size = Vector2.all(layout.frameSize);
      for (final f in Facing.values) {
        final rowY = f.index * layout.frameSize;
        _idleSprites[f] = Sprite(img, srcPosition: Vector2(0, rowY), srcSize: size);
        final walk = [
          for (var i = 1; i <= layout.walkFrames; i++)
            Sprite(img, srcPosition: Vector2(i * layout.frameSize, rowY), srcSize: size),
        ];
        _animations[f] = SpriteAnimation.spriteList(walk, stepTime: layout.stepTime).createTicker();
      }
      return true;
    } catch (_) {
      _idleSprites.clear();
      _animations.clear();
      return false;
    }
  }

  Future<bool> _loadFromNpcDef(NpcSpriteDef def) async {
    Future<SpriteAnimationTicker?> build(NpcAnim? anim) async {
      if (anim == null) return null;
      final img = await game.images.load(anim.sheet.path);
      _npcAspect = anim.sheet.frameW / anim.sheet.frameH;
      final sprites = [
        for (final (col, row) in anim.cells)
          Sprite(
            img,
            srcPosition: Vector2(col * anim.sheet.frameW, row * anim.sheet.frameH),
            srcSize: Vector2(anim.sheet.frameW, anim.sheet.frameH),
          ),
      ];
      return SpriteAnimation.spriteList(sprites, stepTime: anim.stepTime).createTicker();
    }

    try {
      final left = await build(def.walkLeft);
      final right = await build(def.walkRight);
      final up = await build(def.walkUp) ?? await build(def.front) ?? left;
      final down = await build(def.walkDown) ?? await build(def.front) ?? left;
      if (left == null && right == null) return false;

      final walkL = left ?? right!;
      final walkR = right ?? left!;
      final mirrorL = left == null;
      final mirrorR = right == null;

      _animations[Facing.up] = up ?? walkL;
      _animations[Facing.down] = down ?? walkL;
      for (final f in [Facing.left, Facing.upLeft, Facing.downLeft]) {
        _animations[f] = walkL;
        if (mirrorL) _mirroredFacings.add(f);
      }
      for (final f in [Facing.right, Facing.upRight, Facing.downRight]) {
        _animations[f] = walkR;
        if (mirrorR) _mirroredFacings.add(f);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Facing _facingFor(Vector2 dir, Facing current) {
    if (dir.x.abs() < 0.01 && dir.y.abs() < 0.01) return current;
    final x = dir.x.abs() < 0.3 ? 0 : dir.x.sign.toInt();
    final y = dir.y.abs() < 0.3 ? 0 : dir.y.sign.toInt();
    return switch ((x, y)) {
      (0, -1) => Facing.up,
      (1, -1) => Facing.upRight,
      (1, 0) => Facing.right,
      (1, 1) => Facing.downRight,
      (0, 1) => Facing.down,
      (-1, 1) => Facing.downLeft,
      (-1, 0) => Facing.left,
      (-1, -1) => Facing.upLeft,
      _ => current,
    };
  }

  @override
  void update(double dt) {
    super.update(dt);

    final dir = Vector2.zero();

    if (!game.inputLocked) {
      final stick = TouchInput.instance.stickDirection;
      dir.setValues(stick.dx, stick.dy);

      final keys = game.keysPressed;
      final bindings = GameSettings.instance;
      if (bindings.isPressed(GameAction.moveLeft, keys)) dir.x -= 1;
      if (bindings.isPressed(GameAction.moveRight, keys)) dir.x += 1;
      if (bindings.isPressed(GameAction.moveUp, keys)) dir.y -= 1;
      if (bindings.isPressed(GameAction.moveDown, keys)) dir.y += 1;
    }

    if (dir.length2 > 1) dir.normalize();

    _moving = dir.length2 > 0.0001;
    _facing = _facingFor(dir, _facing);

    final anim = _animations[_facing];
    if (anim != null) {
      if (_moving) {
        anim.update(dt);
      } else {
        anim.reset();
      }
    }

    if (!_spawned) {
      _spawned = true;
      snapToFree();
    }
    _move(dir * kPlayerSpeed * PlayerCombatBonuses.instance.speedMultiplier * dt);
  }

  /// Aplica o deslocamento respeitando o limite jogavel 
  void _move(Vector2 step) {
    if (!isFree(position)) {
      position.setFrom(_clampToMap(position + step));
      return;
    }
    for (final d in [step, Vector2(step.x, 0), Vector2(0, step.y)]) {
      final next = _clampToMap(position + d);
      if (isFree(next)) {
        position.setFrom(next);
        return;
      }
    }
    if (step.length2 > 0.0001) {
      game.bumpedInto(footRectAt(position + step.normalized() * 6));
    }
  }

  bool get _hasArea => (game.mapData?.playable.isDefined ?? false) || game.isIndoor;

  Vector2 _clampToMap(Vector2 p) {
    if (_hasArea) return p;
    final tw = game.mapData?.tileWidth ?? 32;
    final th = game.mapData?.tileHeight ?? 32;
    return Vector2(
      p.x.clamp(kMapMinTileX * tw * kMapScale, (kMapMaxTileX + 1) * tw * kMapScale - kPlayerW),
      p.y.clamp(kMapMinTileY * th * kMapScale, (kMapMaxTileY + 1) * th * kMapScale - kPlayerH),
    );
  }

  Rect footRectAt(Vector2 p) => Rect.fromLTWH(
        p.x + (kPlayerW - kFootW) / 2,
        p.y + kPlayerH - kFootH,
        kFootW,
        kFootH,
      );

  bool isFree(Vector2 p) {
    final feet = footRectAt(p);
    return !game.npcBlocks(feet) && game.walkableForPlayer(feet);
  }

  void snapToFree() {
    if (isFree(position)) return;
    final origin = position.clone();
    for (var r = 2.0; r <= 200; r += 2) {
      for (var i = 0; i < 16; i++) {
        final a = i * 2 * pi / 16;
        final p = origin + Vector2(cos(a), sin(a)) * r;
        if (isFree(p)) {
          position.setFrom(p);
          return;
        }
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final sprite = _animations[_facing]?.getSprite();
    if (sprite != null) {
      final layout = _directionalLayout;
      if (layout != null) {
        const bodyOnScreen = 19.0;
        final drawSize = layout.frameSize * bodyOnScreen / layout.bodyH;
        final left = (kPlayerW - drawSize) / 2;
        final top = kPlayerH + 1 - layout.footY * drawSize / layout.frameSize;
        final frame = _moving ? sprite : (_idleSprites[_facing] ?? sprite);
        frame.render(canvas, position: Vector2(left, top), size: Vector2.all(drawSize), overridePaint: _paint);
        return;
      }
      if (_usesNpcSheet) {
        const drawH = 26.0;
        final drawW = drawH * _npcAspect;
        final left = (kPlayerW - drawW) / 2;
        final top = kPlayerH - drawH + 2;
        if (_mirroredFacings.contains(_facing)) {
          canvas.save();
          canvas.translate(kPlayerW / 2, 0);
          canvas.scale(-1, 1);
          canvas.translate(-kPlayerW / 2, 0);
          sprite.render(canvas, position: Vector2(left, top), size: Vector2(drawW, drawH), overridePaint: _paint);
          canvas.restore();
        } else {
          sprite.render(canvas, position: Vector2(left, top), size: Vector2(drawW, drawH), overridePaint: _paint);
        }
        return;
      }
      sprite.render(
        canvas,
        position: Vector2(-(kPlayerDrawSize - kPlayerW) / 2, kPlayerH - kPlayerDrawSize + 4),
        size: Vector2.all(kPlayerDrawSize),
        overridePaint: _paint,
      );
    } else {
      canvas.drawRect(const Rect.fromLTWH(0, 0, kPlayerW, kPlayerH), Paint()..color = Colors.amber);
    }
  }
}

class TileLayerComponent extends PositionComponent with HasGameReference<HubGame> {
  final LayerDef layer;
  final MapData mapData;
  final bool isIndoorLayer;
  final LayerRenderer _renderer;

  TileLayerComponent({
    required this.layer,
    required this.mapData,
    this.isIndoorLayer = false,
  })  : _renderer = LayerRenderer(mapData, layer),
        super(scale: Vector2.all(kMapScale));

  void renderDirect(Canvas canvas, Rect mapView) {
    _renderer.render(canvas, mapView);
  }

  @override
  void render(Canvas canvas) {
    if (isIndoorLayer != game.isIndoor) return;
    final view = game.camera.visibleWorldRect;
    _renderer.render(
      canvas,
      Rect.fromLTRB(
        view.left / kMapScale,
        view.top / kMapScale,
        view.right / kMapScale,
        view.bottom / kMapScale,
      ),
    );
  }

  @override
  void onRemove() {
    _renderer.dispose();
    super.onRemove();
  }
}

/// Renderiza o Hub externo desfocado ao fundo quando o jogador está dentro de
/// uma interna (`.tmx`), eliminando o fundo preto (void) ao redor da sala.
class _IndoorHubBackdropComponent extends Component with HasGameReference<HubGame> {
  final Paint _blurPaint = Paint()
    ..imageFilter = ImageFilter.blur(
      sigmaX: 4.5,
      sigmaY: 4.5,
      tileMode: TileMode.decal,
    );
  final Paint _dimPaint = Paint()..color = const Color(0x5A060D1A);

  @override
  void render(Canvas canvas) {
    if (!game.isIndoor || game._outdoorLayers.isEmpty) return;
    final view = game.camera.visibleWorldRect.inflate(20);
    final shift = game._indoorBackdropShift;
    final outdoorView = view.shift(-shift);
    final mapView = Rect.fromLTRB(
      outdoorView.left / kMapScale,
      outdoorView.top / kMapScale,
      outdoorView.right / kMapScale,
      outdoorView.bottom / kMapScale,
    );

    canvas.saveLayer(view, _blurPaint);
    canvas.translate(shift.dx, shift.dy);
    canvas.scale(kMapScale, kMapScale);
    for (final comp in game._outdoorLayers) {
      comp.renderDirect(canvas, mapView);
    }
    canvas.restore();

    canvas.drawRect(view, _dimPaint);
  }
}

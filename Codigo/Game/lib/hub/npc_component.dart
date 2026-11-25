import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../shared/database/npc_repository.dart';
import '../shared/graph/dijkstra.dart';
import 'dialog/npc_context_dialog.dart';
import 'hub_game.dart';
import 'time/npc_schedule.dart';

typedef SheetCell = (int, int);

class NpcSheet {
  const NpcSheet(
    this.path, {
    required this.frameW,
    required this.frameH,
    required this.bodyH,
    required this.footY,
  });

  final String path;
  final double frameW;
  final double frameH;
  final double bodyH;
  final double footY;
}

class NpcAnim {
  const NpcAnim(this.sheet, this.cells, {this.stepTime = 1});

  final NpcSheet sheet;
  final List<SheetCell> cells;
  final double stepTime;
}

class NpcSpriteDef {
  const NpcSpriteDef({
    this.front,
    this.walkLeft,
    this.walkRight,
    this.walkUp,
    this.walkDown,
    this.standLeft,
    this.standRight,
    this.poses = const [],
    this.wave,
    this.walkSpeed = 18,
    this.restMin = 3,
    this.restMax = 8,
    this.heightScale = 1,
  });

  final NpcAnim? front;
  final NpcAnim? walkLeft;
  final NpcAnim? walkRight;
  final NpcAnim? walkUp;
  final NpcAnim? walkDown;
  final NpcAnim? standLeft;
  final NpcAnim? standRight;

  final List<NpcAnim> poses;

  final NpcAnim? wave;

  final double walkSpeed;
  final double restMin;
  final double restMax;
  final double heightScale;
}

const NpcSheet _kMaxSheet = NpcSheet(
  'npcs/max/max_sheet.png',
  frameW: 64,
  frameH: 96,
  bodyH: 88,
  footY: 96,
);

const NpcSheet _kSilvioSheet = NpcSheet(
  'npcs/silvio/silvio_sheet.png',
  frameW: 80,
  frameH: 108,
  bodyH: 95,
  footY: 104,
);

const NpcSheet _kIloSheet = NpcSheet(
  'npcs/ilo/ilo_sheet.png',
  frameW: 80,
  frameH: 108,
  bodyH: 94,
  footY: 104,
);

NpcSpriteDef _studentSprite(
  String slug, {
  double walkSpeed = 24,
  double restMin = 1.2,
  double restMax = 3.2,
}) {
  final sheet = NpcSheet(
    'npcs/$slug/${slug}_sheet.png',
    frameW: 192,
    frameH: 288,
    bodyH: 262,
    footY: 276,
  );
  return NpcSpriteDef(
    front: NpcAnim(sheet, const [(0, 0)], stepTime: 1),
    walkDown: NpcAnim(sheet, const [(0, 1), (0, 0), (0, 2), (0, 0)], stepTime: 0.14),
    walkUp: NpcAnim(sheet, const [(3, 1), (3, 0), (3, 2), (3, 0)], stepTime: 0.14),
    walkLeft: NpcAnim(sheet, const [(1, 1), (1, 0), (1, 2), (1, 0)], stepTime: 0.14),
    standLeft: NpcAnim(sheet, const [(1, 0)]),
    poses: [NpcAnim(sheet, const [(3, 0)])],
    walkSpeed: walkSpeed,
    restMin: restMin,
    restMax: restMax,
    // Mesmo porte e proporção dos professores (Max, Silvio, Ilo).
    heightScale: 1.0,
  );
}

final Map<String, NpcSpriteDef> kNpcSprites = {
  'Max': NpcSpriteDef(
    front: NpcAnim(_kMaxSheet, [(0, 2), (1, 2), (2, 2)], stepTime: 0.45),
    walkDown: NpcAnim(_kMaxSheet, [(0, 2), (1, 2), (2, 2), (1, 2)], stepTime: 0.16),
    walkUp: NpcAnim(_kMaxSheet, [(3, 1), (3, 0), (3, 2), (3, 0)], stepTime: 0.14),
    walkLeft: NpcAnim(_kMaxSheet, [(0, 1), (1, 1), (2, 1), (1, 1)], stepTime: 0.14),
    standLeft: NpcAnim(_kMaxSheet, [(2, 0)]),
    poses: [
      NpcAnim(_kMaxSheet, [(1, 3)]),
      NpcAnim(_kMaxSheet, [(2, 3)]),
      NpcAnim(_kMaxSheet, [(3, 3)]),
    ],
    wave: NpcAnim(_kMaxSheet, [(0, 3)]),
    walkSpeed: 22,
  ),
  'Felipe Belém': _studentSprite(
    'felipe_belem',
    walkSpeed: 22,
    restMin: 3,
    restMax: 7,
  ),
  'Silvio': NpcSpriteDef(
    front: NpcAnim(_kSilvioSheet, [(0, 3), (3, 3)], stepTime: 0.6),
    walkDown: NpcAnim(_kSilvioSheet, [(0, 1), (0, 0), (1, 1), (0, 0)], stepTime: 0.14),
    walkUp: NpcAnim(_kSilvioSheet, [(3, 1), (3, 0), (3, 2), (3, 0)], stepTime: 0.14),
    walkLeft: NpcAnim(_kSilvioSheet, [(0, 2), (1, 2), (2, 2), (1, 2)], stepTime: 0.14),
    standLeft: NpcAnim(_kSilvioSheet, [(2, 0)]),
    poses: [
      NpcAnim(_kSilvioSheet, [(2, 3)]),
      NpcAnim(_kSilvioSheet, [(3, 0)]),
    ],
    wave: NpcAnim(_kSilvioSheet, [(1, 3)]),
    walkSpeed: 22,
  ),
  'Ilo': NpcSpriteDef(
    front: NpcAnim(_kIloSheet, [(0, 0), (0, 2)], stepTime: 0.6),
    walkDown: NpcAnim(_kIloSheet, [(0, 0), (0, 2)], stepTime: 0.16),
    walkUp: NpcAnim(_kIloSheet, [(3, 1), (3, 0), (3, 2), (3, 0)], stepTime: 0.14),
    walkLeft: NpcAnim(_kIloSheet, [(0, 1), (1, 1), (2, 1), (1, 1)], stepTime: 0.14),
    standLeft: NpcAnim(_kIloSheet, [(2, 0)]),
    poses: [
      NpcAnim(_kIloSheet, [(1, 3)]),
      NpcAnim(_kIloSheet, [(2, 3)]),
      NpcAnim(_kIloSheet, [(3, 3)]),
    ],
    wave: const NpcAnim(_kIloSheet, [(0, 3)]),
    walkSpeed: 22,
  ),
  'Ane Madjarian': _studentSprite('ane'),
  'Bruno Mesquita': _studentSprite('bruno'),
  'Camila Menezes': _studentSprite('camila'),
  'Daniel Alves': _studentSprite('daniel_alves'),
  'Daniel Lacerda': _studentSprite('daniel_lacerda'),
  'Felipe Guerzoni': _studentSprite('felipe_guerzoni'),
  'Gabriel Nogueira': _studentSprite('gabriel_nogueira'),
  'Guilherme Zuim': _studentSprite('guilherme'),
  'Hector Braz': _studentSprite('hector'),
  'Isabel Cristina': _studentSprite('izabel'),
  'Izadora Galarza': _studentSprite('izadora'),
  'Kaiky França': _studentSprite('kaiky'),
  'Kayky Marques': _studentSprite('kayky'),
  'Lucas Coelho': _studentSprite('lucas_coelho'),
  'Marcos Paulo': _studentSprite('marcos'),
  'Mateus Procopio': _studentSprite('mateus_procopio'),
  'Pedro Augusto': _studentSprite('pedro_augusto'),
  'Pedro Italo': _studentSprite('pedro_italo'),
  'Rafael Jardim': _studentSprite('rafael'),
  'Raphael Jamil': _studentSprite('raphael_jamil'),
  'Vitor Hugo': _studentSprite('vitin'),
  'Arthur Victor': _studentSprite('arthur_victor'),
  'Clarisse Assis': _studentSprite('clarisse_assis'),
  'Daniel Gomes': _studentSprite('daniel_gomes'),
  'Daniel Rocha': _studentSprite('daniel_rocha'),
  'Daniel Santos': _studentSprite('daniel_santos'),
  'Davi Martins': _studentSprite('davi_martins'),
  'Diogo Cesario': _studentSprite('diogo_cesario'),
  'Eduardo Borges': _studentSprite('eduardo_borges'),
  'Eduardo Murta': _studentSprite('eduardo_murta'),
  'Eduardo Viana': _studentSprite('eduardo_viana'),
  'Flavio Magnani': _studentSprite('flavio_magnani'),
  'Heitor Lima': _studentSprite('heitor_lima'),
  'Julia Batista': _studentSprite('julia_batista'),
  'Marcella Belchior': _studentSprite('marcella_belchior'),
  'Maria Fernanda': _studentSprite('maria_fernanda_maro'),
  'Mariana Temporini': _studentSprite('mariana_temporini'),
  'Matheus Assis': _studentSprite('matheus_assis'),
  'Michele Almeida': _studentSprite('michele_almeida'),
  'Pedro Felix': _studentSprite('pedro_felix'),
  'Pedro Mattar': _studentSprite('pedro_mattar'),
  'Pedro Niess': _studentSprite('pedro_niess'),
  'Raphael Dantas': _studentSprite('raphael_dantas'),
  'Larissa Varella': _studentSprite('larissa_varella'),
  'Matheus Magalhães': _studentSprite('matheus_magalhaes'),
  'Yasmin Torres': _studentSprite('yasmin_torres'),
};

/// Quantas fases de boss o jogador precisa concluir para cada aluno aparecer no campus.
/// Professores (ausentes deste mapa) ficam sempre disponíveis no campus.
const Map<String, int> kNpcUnlockTier = {
  // Início (0 bosses derrotados) — alunos iniciais
  'Ane Madjarian': 0,
  'Camila Menezes': 0,
  'Bruno Mesquita': 0,
  'Felipe Guerzoni': 0,
  'Gabriel Nogueira': 0,
  'Rafael Jardim': 0,
  'Arthur Victor': 0,
  'Clarisse Assis': 0,
  'Daniel Gomes': 0,
  'Davi Martins': 0,
  'Julia Batista': 0,
  'Matheus Magalhães': 0,
  'Yasmin Torres': 0,
  // Após vencer Lógica (Felipe Belém — 1 boss)
  'Daniel Alves': 1,
  'Daniel Lacerda': 1,
  'Guilherme Zuim': 1,
  'Isabel Cristina': 1,
  'Izadora Galarza': 1,
  'Daniel Rocha': 1,
  'Daniel Santos': 1,
  'Diogo Cesario': 1,
  'Eduardo Borges': 1,
  'Marcella Belchior': 1,
  'Matheus Assis': 1,
  // Após vencer Lista Encadeada (Ilo — 2 bosses)
  'Kaiky França': 2,
  'Kayky Marques': 2,
  'Marcos Paulo': 2,
  'Raphael Jamil': 2,
  'Lucas Coelho': 2,
  'Eduardo Murta': 2,
  'Eduardo Viana': 2,
  'Flavio Magnani': 2,
  'Maria Fernanda': 2,
  'Pedro Felix': 2,
  'Larissa Varella': 2,
  // Após vencer Árvore Binária (Max — 3 bosses) — turma completa!
  'Hector Braz': 3,
  'Mateus Procopio': 3,
  'Pedro Augusto': 3,
  'Pedro Italo': 3,
  'Vitor Hugo': 3,
  'Heitor Lima': 3,
  'Mariana Temporini': 3,
  'Michele Almeida': 3,
  'Pedro Mattar': 3,
  'Pedro Niess': 3,
  'Raphael Dantas': 3,
};

int npcUnlockTier(String npcName) => kNpcUnlockTier[npcName] ?? 0;

const double kNpcBodyH = kPlayerDrawSize * 64 / kPlayerFrameSize;

const double kNpcFootW = 10;
const double kNpcFootH = 5;

const double kNpcTouchMargin = 2;

const double kNpcWanderRadius = 68;

const double kNpcSpacing = 6;

const double kNpcNoticeRadius = 34;
const double kNpcForgetRadius = 46;

const double kNpcWaveCooldown = 12;

/// Distância e duração do balão rápido flutuante acima da cabeça do NPC.
const double kNpcBarkRadius = 56;
const double kNpcBarkDuration = 3.4;
const double kNpcBarkCooldown = 11;

class _Clip {
  const _Clip(this.animation, this.sheet, {this.mirrored = false});

  final SpriteAnimation animation;
  final NpcSheet sheet;
  final bool mirrored;
}

class NpcComponent extends SpriteAnimationComponent with HasGameReference<HubGame> {
  NpcComponent(this.npc) : super(anchor: Anchor.bottomCenter);

  final Npc npc;

  final Random _rng = Random();
  late final NpcSpriteDef _def;
  late Vector2 _home;
  late final Vector2 _dbHome;
  bool _positioned = false;
  bool _leftCampus = false;
  bool _indoorMode = false;
  bool _insideScheduledBuilding = false;
  bool _hidden = false;

  /// Verdadeiro quando o NPC caminhou até um prédio da sua rotina e entrou nele.
  bool get isInsideScheduledBuilding => _insideScheduledBuilding;
  Vector2? _presentationPos;
  String? _presentationBark;
  Vector2? _savedOutdoorPosition;
  Vector2? _savedOutdoorHome;
  List<Vector2> _indoorWaypoints = const [];
  String? _indoorBuildingLabel;

  bool get isHidden => _hidden;

  /// Verdadeiro quando o NPC está visível e ativo na cena atual (externa ou interna).
  bool get isActiveInScene => isMounted && !_hidden && !_leftCampus;

  /// Posição no campus externo usada pelo mapa/minimapa mesmo quando o NPC está numa interna.
  Vector2 get mapOutdoorPosition =>
      (_indoorMode && _savedOutdoorPosition != null) ? _savedOutdoorPosition! : position;

  void setHidden(bool hidden) {
    _hidden = hidden;
    if (hidden) {
      _target = null;
      _attending = false;
      _isWalking = false;
    }
  }
  NpcStop? _stop;
  List<Vector2> _route = const [];
  int _routeIndex = 0;
  _Clip? _clip;
  _Clip? _front;
  _Clip? _walkLeft;
  _Clip? _walkRight;
  _Clip? _walkUp;
  _Clip? _walkDown;
  _Clip? _standLeft;
  _Clip? _standRight;
  _Clip? _wave;
  final List<_Clip> _poses = [];

  bool _facingLeft = true;

  Vector2? _target;

  double _restTimer = 0;

  double _poseTimer = 0;

  bool _attending = false;
  double _waveCooldown = 0;

  String? _barkText;
  bool _barkCelebration = false;
  double _barkTimer = 0;
  double _barkCooldown = 0;
  int _barkTurn = 0;
  String? _pendingBark;
  double _pendingBarkDelay = 0;
  double _pairChatTimer = 0;
  double _pairChatCooldown = 0;
  double _markerPhase = 0;
  double _walkBobPhase = 0;
  bool _isWalking = false;
  TextPainter? _barkPainter;
  final Paint _shadowPaint = Paint()..color = const Color(0x40000000);
  final Paint _barkBg = Paint()..isAntiAlias = false;
  final Paint _barkBorder = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.8
    ..isAntiAlias = false;

  NpcStop? get currentStop => _stop;

  bool get hasLeftCampus => _leftCampus;

  /// Verdadeiro se este NPC aluno pode iniciar uma conversa em dupla agora.
  bool get canPairChat =>
      isMounted &&
      !_leftCampus &&
      !_attending &&
      !_traveling &&
      _pairChatTimer <= 0 &&
      _pairChatCooldown <= 0 &&
      _barkTimer <= 0 &&
      _pendingBark == null &&
      kStudentContextLines.containsKey(npc.nome);

  /// Pausa brevemente o NPC, vira para o colega e agenda o balão da conversa em dupla.
  void startPairChat(Vector2 partnerPos, String line, {double delay = 0}) {
    _target = null;
    _pairChatTimer = delay + 3.2;
    _pairChatCooldown = 22;
    final dx = partnerPos.x - position.x;
    if (dx.abs() > 1) _facingLeft = dx < 0;
    _idle();
    if (delay <= 0) {
      _showBark(line, duration: 3.0);
    } else {
      _pendingBark = line;
      _pendingBarkDelay = delay;
    }
  }

  Rect get footRect => _footAt(position);

  Rect get touchRect => footRect.inflate(kNpcTouchMargin);

  Rect _footAt(Vector2 p) => Rect.fromLTWH(p.x - kNpcFootW / 2, p.y - kNpcFootH, kNpcFootW, kNpcFootH);

  bool get _canWalk => _walkLeft != null && _walkRight != null;

  bool get _traveling => _routeIndex < _route.length;

  NpcActivity get _activity => _stop?.state ?? NpcActivity.wander;

  _Clip? get _stand => _facingLeft ? _standLeft : _standRight;

  @override
  Future<void> onLoad() async {
    final data = game.mapData!;
    _dbHome = Vector2(
      npc.x * data.tileWidth * kMapScale,
      npc.y * data.tileHeight * kMapScale,
    );
    if (!_indoorMode) {
      if (_presentationPos != null) {
        position = _presentationPos!.clone();
        _home = position.clone();
        _stop = null;
      } else {
        position = _dbHome.clone();
        final first = kNpcSchedules[npc.nome]?.at(game.time.value.minutes);
        if (first != null) position = _stopPosition(first);
        _stop = first;
        _snapToFree();
        position.setFrom(game.snapToReachable(position));
        _home = position.clone();
        _insideScheduledBuilding = first != null && isIndoorScheduleStop(npc.nome, first);
        if (_insideScheduledBuilding && !game.isIndoor) {
          _hidden = true;
        }
      }
    } else {
      _savedOutdoorPosition ??= _dbHome.clone();
      _savedOutdoorHome ??= _dbHome.clone();
    }
    _positioned = true;

    final def = kNpcSprites[npc.nome];
    if (def == null) {
      print('AVISO: NPC "${npc.nome}" sem sprite cadastrado');
      removeFromParent();
      return;
    }
    _def = def;

    _front = await _load(def.front);
    _walkLeft = await _load(def.walkLeft) ?? await _load(def.walkRight, mirrored: true);
    _walkRight = await _load(def.walkRight) ?? await _load(def.walkLeft, mirrored: true);
    _walkUp = await _load(def.walkUp);
    _walkDown = await _load(def.walkDown);
    _standLeft = await _load(def.standLeft) ?? await _load(def.standRight, mirrored: true);
    _standRight = await _load(def.standRight) ?? await _load(def.standLeft, mirrored: true);
    _wave = await _load(def.wave);
    for (final pose in def.poses) {
      _poses.add((await _load(pose))!);
    }

    paint.filterQuality = FilterQuality.none;
    if (_presentationPos != null) {
      _facingLeft = false;
      if (_wave != null) {
        _play(_wave!);
        _poseTimer = 5.4;
      } else if (_front != null) {
        _play(_front!);
      } else {
        _idle();
      }
      if (_presentationBark != null) {
        _showBark(_presentationBark!, duration: 5.0, celebration: true);
      }
    } else {
      _idle();
    }

    _restTimer = _between(0.3, 2.0);
  }

  /// Posiciona o NPC na formação de apresentação na saída do campus e acena.
  void stageForPresentation(Vector2 pos, {String? bark}) {
    _presentationPos = pos.clone();
    _presentationBark = bark;
    _insideScheduledBuilding = false;
    _leftCampus = false;
    _hidden = false;
    opacity = 1;
    _clearRoute();
    _target = null;
    _attending = false;
    position.setFrom(pos);
    _home = pos.clone();
    _facingLeft = false;
    if (_positioned) {
      if (_wave != null) {
        _play(_wave!);
        _poseTimer = 5.4;
      } else if (_front != null) {
        _play(_front!);
      }
      if (bark != null) {
        _showBark(bark, duration: 5.0, celebration: true);
      }
    }
  }

  /// Após a apresentação na saída, libera o NPC para caminhar até sua rotina no campus.
  void releaseFromPresentation() {
    _presentationPos = null;
    _presentationBark = null;
    _stop = null;
    _poseTimer = 0;
  }

  Future<_Clip?> _load(NpcAnim? anim, {bool mirrored = false}) async {
    if (anim == null) return null;
    final sheet = anim.sheet;
    final image = await game.images.load(sheet.path);
    final frameSize = Vector2(sheet.frameW, sheet.frameH);
    final sprites = [
      for (final (col, row) in anim.cells)
        Sprite(image, srcPosition: Vector2(col * sheet.frameW, row * sheet.frameH), srcSize: frameSize),
    ];
    return _Clip(SpriteAnimation.spriteList(sprites, stepTime: anim.stepTime), sheet, mirrored: mirrored);
  }

  void _snapToFree() {
    if (game.groundFree(footRect)) return;
    final origin = position.clone();
    for (var r = 2.0; r <= 60; r += 2) {
      for (var i = 0; i < 16; i++) {
        final a = i * 2 * pi / 16;
        final p = origin + Vector2(cos(a), sin(a)) * r;
        if (game.groundFree(_footAt(p))) {
          position.setFrom(p);
          return;
        }
      }
    }
  }

  @override
  void update(double dt) {
    if (_hidden) {
      // Se o NPC está oculto fora porque entrou num prédio pela rotina, continua
      // acompanhando o relógio do Hub para sair do prédio quando o próximo horário começar.
      if (_insideScheduledBuilding && !_indoorMode && !game.isIndoor) {
        _followSchedule();
      }
      return;
    }
    super.update(dt);
    if (_leftCampus) return;
    _updatePriority();
    if (_presentationPos != null) {
      _tickBark(dt);
      return;
    }
    if (!_indoorMode) _followSchedule();
    _tickBark(dt);
    if (!_canWalk) return;

    _waveCooldown -= dt;
    final near = _playerDistance();
    final talking = game.dialog.value != null;
    final noticeR = _indoorMode ? 11.0 : kNpcNoticeRadius;
    final forgetR = _indoorMode ? 15.0 : kNpcForgetRadius;
    if (talking || near < (_attending ? forgetR : noticeR)) {
      _isWalking = false;
      _walkBobPhase = 0;
      if (!_attending) {
        _attend(greet: !talking);
      } else if (_poseTimer <= 0 && _front == null) {
        _lookAtPlayer();
        _idle();
      }
      _tickPose(dt);
      return;
    }
    if (_attending) {
      _attending = false;
      if (_traveling) {
        _startRouteStep();
      } else {
        _rest();
      }
    }

    if (_pairChatTimer > 0) {
      _isWalking = false;
      _walkBobPhase = 0;
      _pairChatTimer -= dt;
      return;
    }

    if (_traveling) {
      _isWalking = true;
      _walkBobPhase += dt * 11.5;
      _tickRoute(dt);
    } else if (_target == null) {
      _isWalking = false;
      _walkBobPhase = 0;
      _tickRest(dt);
    } else {
      _isWalking = true;
      _walkBobPhase += dt * 11.5;
      _tickWalk(dt);
    }
  }

  /// Coloca o NPC dentro de um prédio (interna), preservando sua posição no campus externo
  /// e atribuindo pontos de rotina interna para caminhar e interagir na sala.
  void enterIndoorAt(
    Vector2 indoorPos, {
    List<Vector2> waypoints = const [],
    String? buildingLabel,
  }) {
    if (!_indoorMode) {
      _savedOutdoorPosition = position.clone();
      _savedOutdoorHome = _positioned ? _home.clone() : position.clone();
    }
    _indoorMode = true;
    _hidden = false;
    _indoorWaypoints = [for (final w in waypoints) w.clone()];
    _indoorBuildingLabel = buildingLabel;
    priority = kPlayerPriority + 1;
    _clearRoute();
    _target = null;
    _attending = false;
    position.setFrom(indoorPos);
    _home = indoorPos.clone();
    _rest();
    _restTimer = _between(0.15, 0.75);
  }

  /// Restaura o NPC para o campus externo ao sair do prédio.
  void exitIndoor() {
    if (!_indoorMode) return;
    _indoorMode = false;
    _indoorWaypoints = const [];
    _indoorBuildingLabel = null;
    _clearRoute();
    _target = null;
    _attending = false;
    if (_savedOutdoorPosition != null) {
      position.setFrom(_savedOutdoorPosition!);
    }
    if (_savedOutdoorHome != null) {
      _home = _savedOutdoorHome!.clone();
    }
    _savedOutdoorPosition = null;
    _savedOutdoorHome = null;
    _rest();
  }

  /// Garante que o NPC esteja na área conectada do jogador (fora de canteiros fechados).
  void ensureReachable() {
    if (!_positioned) return;
    position.setFrom(game.snapToReachable(position));
    _home = position.clone();
    _target = null;
  }

  /// Reposiciona o NPC para o início de um novo dia às 07:00.
  void resetForNewDay() {
    if (!_positioned) return;
    _leftCampus = false;
    opacity = 1;
    _clearRoute();
    _target = null;
    _attending = false;
    _barkText = null;
    _barkPainter = null;
    _barkTimer = 0;
    final first = kNpcSchedules[npc.nome]?.at(game.time.value.minutes);
    _stop = first;
    position.setFrom(first != null ? _stopPosition(first) : game.snapToReachable(_dbHome.clone()));
    _home = position.clone();
    _insideScheduledBuilding = first != null && isIndoorScheduleStop(npc.nome, first);
    if (!game.isIndoor) {
      setHidden(_insideScheduledBuilding || game.isNpcWaitingForTutoringIndoors(npc.nome));
    }
    _rest();
  }

  Vector2 _stopPosition(NpcStop stop) {
    final place = placeNamed(stop.place);
    if (place == null) return game.snapToReachable(_dbHome.clone());
    final data = game.mapData!;
    final raw = Vector2(
      (place.tileX + stop.dx) * data.tileWidth * kMapScale,
      (place.tileY + stop.dy) * data.tileHeight * kMapScale,
    );
    return game.snapToReachable(raw);
  }

  /// Quando a agenda muda de ponto, o NPC sempre caminha pelo grafo do mapa
  /// até o novo destino — nunca teleporta, esteja na tela ou fora dela.
  void _followSchedule() {
    final stop = kNpcSchedules[npc.nome]?.at(game.time.value.minutes);
    if (stop == null || identical(stop, _stop)) return;
    if (_attending || game.dialog.value != null) return;

    final dest = _stopPosition(stop);
    if (game.seals?.sealedAtWorld(dest.toOffset()) != null) return;

    final willGoIndoor = isIndoorScheduleStop(npc.nome, stop);
    if (_insideScheduledBuilding && !willGoIndoor) {
      _insideScheduledBuilding = false;
      if (!game.isIndoor && !game.isNpcWaitingForTutoringIndoors(npc.nome)) {
        setHidden(false);
      }
      game.onNpcIndoorStateChanged(npc.nome);
    }

    if (position.distanceTo(dest) < 14) {
      _stop = stop;
      _clearRoute();
      _home = dest;
      _target = null;
      if (willGoIndoor) {
        _insideScheduledBuilding = true;
        if (!game.isIndoor) setHidden(true);
        game.onNpcIndoorStateChanged(npc.nome);
      }
      _rest();
      return;
    }

    if (!_canWalk) return;
    final route = _computeRoute(position, dest);
    if (route.isEmpty) {
      if (willGoIndoor) {
        _stop = stop;
        _home = dest;
        _insideScheduledBuilding = true;
        if (!game.isIndoor) setHidden(true);
        game.onNpcIndoorStateChanged(npc.nome);
      }
      return;
    }
    _stop = stop;
    _home = route.last;
    _route = route;
    _routeIndex = 0;
    _target = null;
    _startRouteStep();
  }

  List<Vector2> _computeRoute(Vector2 from, Vector2 to) {
    final nav = game.hubMap.value?.nav;
    if (nav == null) return const [];
    final start = nav.nearestVertex(from.toOffset());
    if (start == null) return const [];
    final goal = nav.nearestVertex(to.toOffset(), inComponent: nav.component[start]);
    if (goal == null || goal == start) return const [];
    final tree = dijkstra(nav.graph, start, target: goal);
    final vertices = tree.pathTo(goal);
    if (vertices.length < 2) return const [];
    return [
      for (var i = 1; i < vertices.length; i++)
        Vector2(nav.positionOf(vertices[i]).dx, nav.positionOf(vertices[i]).dy),
    ];
  }

  _Clip _walkClipFor(Vector2 delta) {
    if (delta.y.abs() > delta.x.abs() * 1.15) {
      if (delta.y < 0 && _walkUp != null) return _walkUp!;
      if (delta.y > 0 && _walkDown != null) return _walkDown!;
    }
    if (delta.x.abs() > 0.5) _facingLeft = delta.x < 0;
    return _facingLeft ? _walkLeft! : _walkRight!;
  }

  void _startRouteStep() {
    if (!_traveling) {
      _finishRoute(snap: false);
      return;
    }
    _poseTimer = 0;
    _play(_walkClipFor(_route[_routeIndex] - position));
  }

  void _tickRoute(double dt) {
    final waypoint = _route[_routeIndex];
    final delta = waypoint - position;
    final dist = delta.length;
    final speed = max(_def.walkSpeed, 28.0);
    final step = speed * dt;
    final arrived = dist <= step;
    final next = arrived ? waypoint : position + delta * (step / dist);

    if (dist > 0.5) _play(_walkClipFor(delta));
    position.setFrom(next);
    if (arrived) {
      _routeIndex++;
      _startRouteStep();
    }
  }

  void _finishRoute({required bool snap}) {
    _clearRoute();
    if (identical(_stop, kLeaveCampusStop)) {
      _insideScheduledBuilding = false;
      _leftCampus = true;
      opacity = 0;
      _barkText = null;
      _barkPainter = null;
      _barkTimer = 0;
      return;
    }
    _home = position.clone();
    if (_stop != null && isIndoorScheduleStop(npc.nome, _stop)) {
      _insideScheduledBuilding = true;
      if (!game.isIndoor) setHidden(true);
      game.onNpcIndoorStateChanged(npc.nome);
      return;
    }
    _rest();
  }

  void _clearRoute() {
    _route = const [];
    _routeIndex = 0;
  }

  /// Vira para o jogador, acena e exibe um balão dourado comemorando o progresso.
  void celebrateProgress(Vector2 playerPos, String line) {
    if (!isMounted || _leftCampus) return;
    final dx = playerPos.x - position.x;
    if (dx.abs() > 1) _facingLeft = dx < 0;
    final wave = _wave;
    if (wave != null && !_traveling) {
      _play(wave);
      _poseTimer = 1.4;
    }
    _showBark(line, duration: 4.2, celebration: true);
  }

  void _showBark(String line, {double duration = kNpcBarkDuration, bool celebration = false}) {
    _barkText = line;
    _barkCelebration = celebration;
    _barkTimer = duration;
    _barkCooldown = kNpcBarkCooldown;
    _barkPainter = TextPainter(
      text: TextSpan(
        text: line,
        style: TextStyle(
          fontFamily: 'PressStart2P',
          fontSize: 3.2,
          height: 1.2,
          color: celebration ? const Color(0xFFFFD54F) : const Color(0xFFFFFFFF),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  void _tickBark(double dt) {
    _markerPhase += dt * 4.5;
    if (_pairChatCooldown > 0) _pairChatCooldown -= dt;
    if (_barkCooldown > 0) _barkCooldown -= dt;

    if (_pendingBark != null) {
      if (game.inputLocked) {
        _pendingBark = null;
        _pendingBarkDelay = 0;
      } else {
        _pendingBarkDelay -= dt;
        if (_pendingBarkDelay <= 0) {
          final line = _pendingBark!;
          _pendingBark = null;
          _showBark(line, duration: 3.0);
        }
      }
    }

    if (_barkTimer > 0) {
      _barkTimer -= dt;
      if (_barkTimer <= 0 || game.inputLocked) {
        _barkText = null;
        _barkPainter = null;
        _barkTimer = 0;
      }
      return;
    }
    if (game.inputLocked || _barkCooldown > 0 || _pairChatTimer > 0) return;
    if (game.pendingIndoorTutoringFor(npc.nome) != null) return;
    if (_playerDistance() > kNpcBarkRadius) return;
    final turn = _barkTurn++;
    if (_indoorMode && _indoorBuildingLabel != null && turn % 2 == 0) {
      _showBark(_indoorBarkFor(_indoorBuildingLabel!, turn ~/ 2));
      return;
    }
    final completedQuests = game.quests.completed.length;
    final progressBark = turn % 3 == 0
        ? progressBarkFor(
            npcName: npc.nome,
            progression: game.progression,
            completedQuests: completedQuests,
            turn: turn ~/ 3,
            passedQuizProfessors: game.passedQuizProfessors,
          )
        : null;
    final line = resolveNpcBark(
      npcName: npc.nome,
      time: game.time.value,
      stop: _stop,
      locked: game.lockedZoneForNpc(npc) != null,
      progression: game.progression,
      completedQuests: completedQuests,
      turn: turn,
      passedQuizProfessors: game.passedQuizProfessors,
    );
    if (line == null) return;
    _showBark(line, celebration: progressBark != null && line == progressBark);
  }

  @override
  void render(Canvas canvas) {
    if (_hidden) return;
    if (!_leftCampus && _clip != null) {
      final footY = size.y * anchor.y;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.x / 2, footY - 0.5),
          width: kNpcFootW * 1.05,
          height: kNpcFootH * 0.75,
        ),
        _shadowPaint,
      );
    }
    final bobY = _isWalking ? -sin(_walkBobPhase).abs() * 0.75 : 0.0;
    if (bobY != 0) {
      canvas.save();
      canvas.translate(0, bobY);
      super.render(canvas);
      canvas.restore();
    } else {
      super.render(canvas);
    }
    if (_leftCampus) return;
    final painter = _barkPainter;
    if (painter == null || _barkText == null || _barkTimer <= 0) {
      _renderQuestMarker(canvas);
      return;
    }

    // Fade suave na entrada (0.25s) e saída (0.45s).
    final elapsed = kNpcBarkDuration - _barkTimer;
    final alpha = (elapsed < 0.25 ? elapsed / 0.25 : (_barkTimer < 0.45 ? _barkTimer / 0.45 : 1.0)).clamp(0.0, 1.0);

    canvas.save();
    if (scale.x < 0) {
      canvas.translate(size.x / 2, 0);
      canvas.scale(-1, 1);
      canvas.translate(-size.x / 2, 0);
    }

    const padX = 3.5;
    const padY = 2.4;
    final boxW = painter.width + padX * 2;
    final boxH = painter.height + padY * 2;
    final cx = size.x / 2;
    final bottom = -2.5;
    final rect = Rect.fromLTWH(cx - boxW / 2, bottom - boxH, boxW, boxH);

    _barkBg.color = const Color(0xE60A1736).withValues(alpha: 0.9 * alpha);
    _barkBorder.color = (_barkCelebration ? const Color(0xFFFFD54F) : const Color(0xFF9CF6FF)).withValues(alpha: alpha);

    canvas.drawRect(rect, _barkBg);
    canvas.drawRect(rect, _barkBorder);

    // Pontinha inferior do balão apontando para o NPC.
    final tail = Path()
      ..moveTo(cx - 2, bottom)
      ..lineTo(cx + 2, bottom)
      ..lineTo(cx, bottom + 2.4)
      ..close();
    canvas.drawPath(tail, _barkBg);

    if (alpha < 0.99) {
      canvas.saveLayer(rect, Paint()..color = Color.fromRGBO(255, 255, 255, alpha));
      painter.paint(canvas, Offset(rect.left + padX, rect.top + padY));
      canvas.restore();
    } else {
      painter.paint(canvas, Offset(rect.left + padX, rect.top + padY));
    }
    canvas.restore();
  }

  /// Desenha balão de monitoria ('! AJUDA' verde) dentro do prédio ou '!' / '?' de missão.
  void _renderQuestMarker(Canvas canvas) {
    final indoorTutoring = game.pendingIndoorTutoringFor(npc.nome);
    if (indoorTutoring != null) {
      final bob = sin(_markerPhase) * 1.6;
      const color = Color(0xFF4ADE80);

      canvas.save();
      if (scale.x < 0) {
        canvas.translate(size.x / 2, 0);
        canvas.scale(-1, 1);
        canvas.translate(-size.x / 2, 0);
      }

      final tp = TextPainter(
        text: const TextSpan(
          text: '! AJUDA',
          style: TextStyle(fontFamily: 'PressStart2P', fontSize: 3.4, color: color),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      const padX = 3.2;
      const padY = 2.2;
      final boxW = tp.width + padX * 2;
      final boxH = tp.height + padY * 2;
      final cx = size.x / 2;
      final bottom = -4.0 + bob;
      final rect = Rect.fromLTWH(cx - boxW / 2, bottom - boxH, boxW, boxH);

      _barkBg.color = const Color(0xF0081B26);
      _barkBorder.color = color;
      canvas.drawRect(rect, _barkBg);
      canvas.drawRect(rect, _barkBorder);
      final tail = Path()
        ..moveTo(cx - 2, bottom)
        ..lineTo(cx + 2, bottom)
        ..lineTo(cx, bottom + 2.4)
        ..close();
      canvas.drawPath(tail, _barkBg);

      tp.paint(canvas, Offset(rect.left + padX, rect.top + padY));
      canvas.restore();
      return;
    }

    final hasPickup = game.quests.pickupFor(npc.nome) != null;
    final hasDelivery = !hasPickup && game.quests.deliveryFor(npc.nome) != null;
    final hasOffer = !hasPickup &&
        !hasDelivery &&
        game.quests.offerFor(
              npc.nome,
              unlockedTier: game.beatenPhaseCount,
              isNpcAvailable: game.isNpcAvailableForQuest,
              isPlaceAvailable: game.isPlaceAvailableForQuest,
            ) !=
            null;
    if (!hasPickup && !hasDelivery && !hasOffer) return;

    final symbol = hasOffer ? '!' : '?';
    final color = hasPickup
        ? const Color(0xFFFFD54F)
        : (hasDelivery ? const Color(0xFF9CF6FF) : const Color(0xFFFFD54F));
    final bob = sin(_markerPhase) * 1.4;

    canvas.save();
    if (scale.x < 0) {
      canvas.translate(size.x / 2, 0);
      canvas.scale(-1, 1);
      canvas.translate(-size.x / 2, 0);
    }

    final cx = size.x / 2;
    final bottom = -3.5 + bob;
    final rect = Rect.fromLTWH(cx - 4.2, bottom - 8.2, 8.4, 8.2);
    _barkBg.color = const Color(0xE60A1736);
    _barkBorder.color = color;
    canvas.drawRect(rect, _barkBg);
    canvas.drawRect(rect, _barkBorder);

    final tp = TextPainter(
      text: TextSpan(
        text: symbol,
        style: TextStyle(fontFamily: 'PressStart2P', fontSize: 4.5, color: color),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(cx - tp.width / 2, rect.top + (rect.height - tp.height) / 2 + 0.3));
    canvas.restore();
  }

  void _updatePriority() {
    final playerFeet = game.player.position.y + kPlayerH;
    final next = playerFeet < position.y ? kPlayerPriority + 1 : kPlayerPriority - 1;
    if (priority != next) priority = next;
  }

  Vector2 get _playerFeet {
    final p = game.player.position;
    return Vector2(p.x + kPlayerW / 2, p.y + kPlayerH);
  }

  double _playerDistance() => _playerFeet.distanceTo(position);

  void _lookAtPlayer() {
    final dx = _playerFeet.x - position.x;
    if (dx.abs() > 1) _facingLeft = dx < 0;
  }

  void _attend({required bool greet}) {
    _attending = true;
    _target = null;
    _lookAtPlayer();
    if (greet && _wave != null && _waveCooldown <= 0) {
      _waveCooldown = kNpcWaveCooldown;
      _pose(_wave!, 1.6);
    } else {
      _idle();
    }
  }

  void _rest() {
    _target = null;
    final activity = _activity;
    _restTimer = _indoorMode
        ? _between(0.7, 1.8)
        : _between(_def.restMin, _def.restMax) * activity.restScale;
    if (_poses.isNotEmpty && _rng.nextDouble() < activity.poseChance) {
      _pose(_poses[_rng.nextInt(_poses.length)], _restTimer * _between(0.5, 0.9));
    } else if (_front != null && _stand != null) {
      _pose(_stand!, _between(0.6, 2));
    } else {
      _idle();
    }
  }

  void _tickRest(double dt) {
    _tickPose(dt);
    _restTimer -= dt;
    if (_restTimer > 0) return;
    final target = _pickTarget();
    if (target == null) {
      _rest();
      return;
    }
    _target = target;
    _poseTimer = 0;
    _play(_walkClipFor(target - position));
  }

  void _tickWalk(double dt) {
    final target = _target!;
    final delta = target - position;
    final dist = delta.length;
    final step = _def.walkSpeed * dt;
    final arrived = dist <= step;
    final next = arrived ? target : position + delta * (step / dist);
    final allowed = _indoorMode ? _pathFree(position, next) : _canStand(next);
    if (!allowed) {
      _rest();
      return;
    }
    position.setFrom(next);
    if (arrived) _rest();
  }

  String _indoorBarkFor(String buildingLabel, int turn) {
    final key = buildingLabel.toUpperCase();
    final lines = switch (key) {
      'BIBLIOTECA' => const [
          'Silêncio na biblioteca...',
          'Revisando o livro de AEDS!',
          'Estudando para a próxima prova.',
        ],
      'DCE' => const [
          'Pausa rápida aqui no DCE!',
          'Bora organizar o grupo de estudos?',
          'Nada melhor que descansar entre aulas.',
        ],
      'COMPLEXO ESPORTIVO' => const [
          'Treino depois da aula de lógica!',
          'Quadra liberada hoje!',
          'Alongando antes de voltar pro lab.',
        ],
      'SANTANDER' => const [
          'Resolvendo a carteirinha rapidinho.',
          'Fila andando bem hoje!',
          'Já volto para a sala de aula.',
        ],
      'GALPÃO A' || 'GALPÃO B' => const [
          'Testando o projeto aqui no galpão!',
          'Olha esse protótipo rodando!',
          'Ajustando os cabos da bancada.',
        ],
      _ => [
          'Revisando no quadro do $key...',
          'Esperando a próxima aula aqui!',
          'Anotando os exemplos do professor.',
        ],
    };
    return lines[(npc.nome.hashCode.abs() + turn) % lines.length];
  }

  Vector2? _pickTarget() {
    if (_indoorMode && _indoorWaypoints.isNotEmpty) {
      final startIdx = _rng.nextInt(_indoorWaypoints.length);
      for (var i = 0; i < _indoorWaypoints.length && i < 16; i++) {
        final wp = _indoorWaypoints[(startIdx + i * 3) % _indoorWaypoints.length];
        final dHome = wp.distanceTo(_home);
        final dCur = wp.distanceTo(position);
        if (dCur < 7 || dCur > 36 || dHome > 40) continue;
        if (_pathFree(position, wp)) return wp.clone();
      }
    }
    final radius = _indoorMode ? 22.0 : kNpcWanderRadius * _activity.wanderScale;
    if (radius <= 1) return null;
    for (var i = 0; i < 16; i++) {
      final angle = _rng.nextDouble() * 2 * pi;
      final dist = _between(radius * 0.3, radius);
      final candidate = _home + Vector2(cos(angle) * dist, sin(angle) * dist * 0.85);
      if (candidate.distanceTo(position) < (_indoorMode ? 6 : 12)) continue;
      if (_pathFree(position, candidate)) return candidate;
    }
    return null;
  }

  bool _pathFree(Vector2 from, Vector2 to) {
    final stepSize = _indoorMode ? 0.8 : 3.0;
    final steps = max(1, (from.distanceTo(to) / stepSize).ceil());
    for (var i = 1; i <= steps; i++) {
      final p = from + (to - from) * (i / steps);
      if (!_canStand(p)) return false;
    }
    return true;
  }

  bool _canStand(Vector2 p) {
    final feet = _footAt(p);
    final checkFeet = _indoorMode ? feet.inflate(1.2) : feet;
    if (!game.groundFree(checkFeet)) return false;
    final spacing = _indoorMode ? 3.0 : kNpcSpacing;
    final crowded = game.npcs.any(
      (n) => n != this && n.isActiveInScene && n.footRect.inflate(spacing).overlaps(feet),
    );
    if (crowded) return false;
    final player = game.player.footRectAt(game.player.position);
    return !feet.inflate(kNpcTouchMargin + 2).overlaps(player);
  }

  void _pose(_Clip clip, double duration) {
    _play(clip);
    _poseTimer = duration;
  }

  void _tickPose(double dt) {
    if (_poseTimer <= 0) return;
    _poseTimer -= dt;
    if (_poseTimer <= 0) _idle();
  }

  void _idle() {
    _poseTimer = 0;
    final clip = _front ?? _stand ?? (_facingLeft ? _walkLeft : _walkRight);
    if (clip != null) _play(clip);
  }

  void _play(_Clip clip) {
    if (_clip == clip) return;
    _clip = clip;
    animation = clip.animation;
    final sheet = clip.sheet;
    final drawScale = kNpcBodyH * _def.heightScale / sheet.bodyH;
    size = Vector2(sheet.frameW * drawScale, sheet.frameH * drawScale);
    anchor = Anchor(0.5, sheet.footY / sheet.frameH);
    scale.x = clip.mirrored ? -1 : 1;
  }

  double _between(double a, double b) => a + _rng.nextDouble() * (b - a);
}

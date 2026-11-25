// O que todo ataque da Sentinela recebe e devolve. O diretor cria um
// ataque por vez; o ataque escreve o programa nos painéis, move a
// Sentinela, cria os perigos e, no fim, diz se o jogador ganhou o
// contra-ataque.

import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'package:flame/components.dart';

import '../../../shared/fx/camera_director.dart';
import '../../../shared/fx/cinematic/cinematic_overlay.dart';
import '../../../shared/fx/cinematic/cinematic_time.dart';
import '../../../shared/player/player.dart';
import '../audio/logica_audio.dart';
import '../boss/sentinel_boss.dart';
import '../fx/logica_clips.dart';
import '../../../shared/hud/code_panels.dart';
import '../world/bridge_arena.dart';

/// Tudo o que um ataque usa, montado uma vez pelo diretor.
class AttackContext {
  AttackContext({
    required this.world,
    required this.boss,
    required this.player,
    required this.arena,
    required this.board,
    required this.clips,
    required this.audio,
    required this.camera,
    required this.overlay,
    required this.time,
    required this.announce,
    required this.hurt,
    required this.random,
  });

  final World world;
  final SentinelBoss boss;
  final Player player;
  final LogicBridgeArena arena;
  final CodeBoard board;
  final LogicaClips clips;
  final LogicaAudio audio;
  final CameraDirector camera;
  final CinematicOverlay overlay;
  final CinematicTime time;
  final void Function(String text) announce;

  /// Dano no jogador vindo de [direction] (-1/1); devolve se acertou.
  final bool Function(int damage, String reason, double direction) hurt;
  final math.Random random;

  /// O corpo do jogador (dos pés à cabeça) em coordenadas do mundo.
  Rect get playerBody => Rect.fromLTWH(
    player.position.x - 16,
    player.position.y - 74,
    32,
    74,
  );

  /// Quanto o jogador está acima do chão firme sob ele.
  double get playerHeight {
    final floor = arena.surfaceYAt(player.position.x);
    if (floor == null || player.position.y > floor + 4) return 0;
    return floor - player.position.y;
  }
}

/// Como o ataque terminou.
class AttackOutcome {
  const AttackOutcome({this.counter = 0, this.hit = false, this.solved = false});

  /// Segundos de contra-ataque (0: nenhum).
  final double counter;

  /// O jogador levou dano no ataque.
  final bool hit;

  /// O jogador consertou o código (o bug do `=`).
  final bool solved;
}

/// Um ataque em andamento. O diretor o adiciona ao mundo e espera o
/// [onFinished]; [cancel] encerra no meio (troca de ato, derrota).
abstract class SentinelAttackRun extends Component {
  SentinelAttackRun(this.context, {super.priority});

  final AttackContext context;

  void Function(AttackOutcome outcome)? onFinished;

  bool _done = false;
  bool get done => _done;

  /// O jogador levou dano neste ataque.
  bool wasHit = false;

  /// Ataque com o jogador e a Sentinela vivos?
  bool get alive => !_done && !context.player.isDefeated;

  /// Termina o ataque e avisa o diretor.
  void finish(AttackOutcome outcome) {
    if (_done) return;
    _done = true;
    cleanUp();
    removeFromParent();
    onFinished?.call(outcome);
  }

  /// Encerra sem avisar (o diretor já sabe).
  void cancel() {
    if (_done) return;
    _done = true;
    cleanUp();
    removeFromParent();
  }

  /// Tira avisos e perigos do mundo.
  void cleanUp();

  /// Dano de um golpe deste ataque.
  bool hurt(String reason, double direction) {
    final hit = context.hurt(1, reason, direction);
    if (hit) wasHit = true;
    return hit;
  }

  @override
  void onRemove() {
    cleanUp();
    super.onRemove();
  }
}

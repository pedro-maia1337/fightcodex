import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';

import '../linked_list_assets.dart';
import '../track/linear_track.dart';
import '../track/slot.dart';

/// `list-plaques.png` (gerada por `tools/linked_list/gen_fx_sheets.py`):
/// duas placas de 64x40 lado a lado — HEAD (latão) e NULL (ferro).
const String listPlaquesAssetPath =
    '${linkedListAssetRoot}effects/list-plaques.png';
const double _plaqueNativeWidth = 64;
const double _plaqueNativeHeight = 40;

/// Ampliação da pixel art: 112x70 de mundo (Módulo 16, vagões maiores).
const double listPlaqueScale = 1.75;

/// Base da placa HEAD acima do ponto de chão do vagão: acima da cabeça de
/// um player em pé no vagão (topo do collider a 38px + 110px de player),
/// senão o próprio player a esconde justamente quando está na cabeça.
const double headPlaqueHeightAboveSlot = 215; // Módulo 16: pouso a 91px + 110px de player

/// Placa NULL: pendurada logo depois da cauda, no sentido do `next`.
const double nullPlaqueOffsetAlongNext = 165;
const double nullPlaqueHeightAboveSlot = 95;

/// Atrás do player e do boss, à frente do cenário.
const int fxPriorityListPlaques = -1;

/// Rapidez com que as placas deslizam para o novo nó (1/s).
const double _followStiffness = 9;

/// As placas HEAD/NULL da lista: HEAD fica sobre o primeiro nó sólido e
/// NULL pendurada depois do último, no sentido em que o `next` aponta.
///
/// Só lê o trilho — nenhuma escrita em slot, `next` ou `prev`. Quando o
/// boss remove a cabeça ou a cauda, a placa desliza até o novo nó, o que
/// mostra o ponteiro mudando de dono em vez de só afirmar.
class ListPlaques extends Component {
  ListPlaques({required this.track}) : super(priority: fxPriorityListPlaques);

  final LinearTrack track;

  late final _Plaque _head;
  late final _Plaque _null;

  @override
  Future<void> onLoad() async {
    final image = await Flame.images.load(listPlaquesAssetPath);
    Sprite cell(int i) => Sprite(
      image,
      srcPosition: Vector2(i * _plaqueNativeWidth, 0),
      srcSize: Vector2(_plaqueNativeWidth, _plaqueNativeHeight),
    );
    _head = _Plaque(cell(0));
    _null = _Plaque(cell(1));
    await addAll([_head, _null]);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!isLoaded) {
      return;
    }

    final occupied = [
      for (final slot in track.slots)
        if (slot.vagao?.isSolid ?? false) slot,
    ];

    if (occupied.isEmpty) {
      _head.targetVisible = false;
      _null.targetVisible = false;
    } else {
      final head = occupied.first;
      final tail = occupied.last;
      _head
        ..targetVisible = true
        ..target.setValues(head.x, head.y - headPlaqueHeightAboveSlot);
      final dir = _nextDirectionAt(tail);
      _null
        ..targetVisible = true
        ..target.setValues(
          tail.x + dir * nullPlaqueOffsetAlongNext,
          tail.y - nullPlaqueHeightAboveSlot,
        );
    }

    _head.step(dt);
    _null.step(dt);
  }

  /// Sinal horizontal do `next` saindo de [slot] (neste trilho, -1: o
  /// `next` corre para a esquerda).
  double _nextDirectionAt(Slot slot) {
    final next = slot.next;
    if (next != null) {
      return (next.x - slot.x).sign;
    }
    final prev = slot.prev;
    if (prev != null) {
      return (slot.x - prev.x).sign;
    }
    return -1;
  }
}

class _Plaque extends SpriteComponent {
  _Plaque(Sprite sprite)
    : super(
        sprite: sprite,
        size: Vector2(_plaqueNativeWidth, _plaqueNativeHeight) *
            listPlaqueScale,
        anchor: Anchor.bottomCenter,
      ) {
    paint = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;
    opacity = 0;
  }

  final Vector2 target = Vector2.zero();
  bool targetVisible = false;
  bool _placed = false;
  double _time = 0;

  void step(double dt) {
    _time += dt;
    if (!_placed && targetVisible) {
      position.setFrom(target);
      _placed = true;
    }
    final t = 1 - math.exp(-_followStiffness * dt);
    position += (target - position) * t;
    // Balanço leve, como uma placa pendurada por correntes.
    angle = math.sin(_time * 1.7) * 0.035;
    final goal = targetVisible ? 1.0 : 0.0;
    opacity = (opacity + (goal - opacity) * t).clamp(0.0, 1.0);
  }
}

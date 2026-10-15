// Dados de cada rota: nós, tempos e trajetória da bola de fogo.

import 'package:flame/components.dart';

import 'strike_json.dart';

class StrikeNodeData {
  StrikeNodeData(Map<String, dynamic> json)
    : index = json['index'] as int,
      top = Vector2(strikeNum(json['x']), strikeNum(json['y'])),
      turn = json['turn'] as int,
      reveal = strikeNum(json['reveal']),
      strike = json['strike'] == null ? null : strikeNum(json['strike']);

  final int index;
  final Vector2 top;
  final int turn;
  final double reveal;

  final double? strike;
}

class StrikeRouteData {
  StrikeRouteData(Map<String, dynamic> json, this.fireballStep)
    : impact = Vector2(
        strikeNum(json['impact'][0]),
        strikeNum(json['impact'][1]),
      ),
      arrival = strikeNum(json['arrival']),
      nodes = [
        for (final n in json['nodes'] as List)
          StrikeNodeData(n as Map<String, dynamic>),
      ],
      fireball = strikePoints(json['fireball']),
      reveal = strikePoints(json['reveal']);

  final Vector2 impact;
  final double arrival;
  final List<StrikeNodeData> nodes;
  final List<List<double>> fireball;
  final List<List<double>> reveal;
  final double fireballStep;

  Vector2 headAt(double t) {
    final f = (t / fireballStep).clamp(0.0, fireball.length - 1.0);
    final i = f.floor();
    final a = fireball[i];
    final b = fireball[(i + 1).clamp(0, fireball.length - 1)];
    final k = f - i;
    return Vector2(a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k);
  }
}

// O código que o Cartógrafo roda, nos painéis Terminal e Memória (os mesmos
// da fase de Lógica): o laço da busca do ato (BFS com fila, DFS com pilha,
// Dijkstra com heap) na caçada e na rota, e o laço do golpe no Traçado e no
// Mergulho.
//
// Não muda a luta: a cada quadro lê o estágio do diretor e a faixa do HUD
// (fronteira e visitados, que a caçada e a rota já atualizam) e escreve no
// [CodeBoard]. Assim a linha acesa acompanha os saltos dele.

import 'dart:ui' show Color;

import 'package:flame/components.dart';

import '../../../shared/hud/code_panels.dart';
import '../boss/cartographer_director.dart';
import '../boss/cartographer_hunt.dart';
import '../boss/cartographer_route.dart';
import '../boss/cartographer_strikes.dart';
import '../config/grafos_layout_config.dart';
import '../grafos_fx_config.dart';
import '../graph/graph_search.dart';
import 'grafos_hud.dart';

/// Os painéis nas cores do céu do arquipélago.
const CodePanelStyle grafosCodeStyle = CodePanelStyle(
  accent: grafosEdgeBfs,
  danger: grafosHudDanger,
  flash: grafosEdgePath,
  flashHot: Color(0xFFFFF6C2),
  keyword: grafosEdgeDfs,
  number: grafosEdgePath,
  text: grafosHudText,
  dim: Color(0xFF8193B3),
  keywords: {'if', 'else', 'for', 'while', 'break'},
  literals: {'null', 'true', 'false'},
);

/// As linhas da busca: [goal] troca o `saltar(v)` da caçada pelo teste de
/// chegada da rota.
List<String> searchCode(SearchKind kind, {bool goal = false}) {
  final visit = goal ? '  if (v == alvo) break;' : '  saltar(v);';
  return switch (kind) {
    SearchKind.bfs => [
      'fila.add(inicio);',
      'while (!fila.vazia()) {',
      '  v = fila.remover();',
      visit,
      '  for (w : vizinhos(v))',
      '    if (!visto[w]) fila.add(w);',
      '}',
    ],
    SearchKind.dfs => [
      'pilha.push(inicio);',
      'while (!pilha.vazia()) {',
      '  v = pilha.pop();',
      visit,
      '  for (w : vizinhos(v))',
      '    if (!visto[w]) pilha.push(w);',
      '}',
    ],
    SearchKind.dijkstra => [
      'heap.add(inicio, 0);',
      'while (!heap.vazio()) {',
      '  v = heap.menor();',
      visit,
      '  for (w : vizinhos(v))',
      '    relaxar(v, w, custo);',
      '}',
    ],
  };
}

/// Linhas da busca: tirar da fronteira, visitar e pôr os vizinhos nela.
const int _lineStart = 0;
const int _linePop = 2;
const int _lineVisit = 3;
const int _linePush = 5;

/// Por quanto tempo a linha de tirar da fronteira fica acesa antes da de
/// visitar.
const double _popHold = 0.35;

class GrafosCodeSync extends Component {
  GrafosCodeSync({required this.director, required this.strip});

  final CartographerDirector director;
  final GrafosHudStrip strip;
  final CodeBoard board = CodeBoard();

  /// O programa no Terminal agora (muda só quando o golpe/estágio muda).
  String _program = '';

  /// O que já está na Memória, para só piscar quando muda.
  final Map<String, String> _shown = {};

  int _visitedCount = 0;
  double _sincePop = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _sincePop += dt;
    switch (director.stage) {
      case CartographerStage.hunt:
        _syncSearch(
          'hunt-${director.kind.name}',
          director.kind,
          title: 'CACADA ${director.kind.label}',
          leaving: director.hunt.phase == HuntPhase.leaving ||
              director.hunt.phase == HuntPhase.travel,
          intro: director.hunt.phase == HuntPhase.intro,
        );
      case CartographerStage.route:
        _syncRoute();
      case CartographerStage.strike:
        _syncStrike();
      case CartographerStage.exposed:
        // O código do golpe fica à vista enquanto ele está exposto.
        break;
      case CartographerStage.cinematic ||
          CartographerStage.drift ||
          CartographerStage.freezing ||
          CartographerStage.escape ||
          CartographerStage.defeated ||
          CartographerStage.victory:
        _reset();
    }
  }

  void _reset() {
    if (_program.isEmpty && board.isEmpty) return;
    _program = '';
    _shown.clear();
    _visitedCount = 0;
    board.clear();
  }

  /// Troca o programa do Terminal quando [key] muda.
  bool _load(String key, List<String> lines, String title, {int? active}) {
    if (_program == key) return false;
    _program = key;
    _shown.clear();
    _visitedCount = 0;
    board
      ..clear()
      ..show(lines, title: title, active: active);
    return true;
  }

  void _write(String name, String value) {
    if (_shown[name] == value) return;
    _shown[name] = value;
    board.write(name, value);
  }

  void _syncSearch(
    String key,
    SearchKind kind, {
    required String title,
    bool goal = false,
    bool leaving = false,
    bool intro = false,
  }) {
    _load(key, searchCode(kind, goal: goal), title, active: _lineStart);
    final visited = strip.visited;
    if (visited.length != _visitedCount) {
      _visitedCount = visited.length;
      _sincePop = 0;
    }
    if (intro || visited.isEmpty) {
      board.activeLine = _lineStart;
    } else if (leaving) {
      board.activeLine = _linePush;
    } else {
      board.activeLine = _sincePop < _popHold ? _linePop : _lineVisit;
    }
    _writeFrontier(kind);
    if (visited.isNotEmpty) {
      _write('v', _label(visited.last));
      _write('visto', visited.map(_label).join(' '));
    }
  }

  void _writeFrontier(SearchKind kind) {
    final name = switch (kind) {
      SearchKind.bfs => 'fila',
      SearchKind.dfs => 'pilha',
      SearchKind.dijkstra => 'heap',
    };
    final items = strip.frontier;
    final costs = strip.frontierCosts;
    final text = [
      for (var i = 0; i < items.length; i++)
        if (strip.hideNext && _isNext(kind, i, items.length))
          '?'
        else if (kind == SearchKind.dijkstra && i < costs.length)
          '${_label(items[i])}:${costs[i]}'
        else
          _label(items[i]),
    ].join(' ');
    _write(name, '[$text]');
  }

  /// Quem sai primeiro da fronteira: o topo da pilha (o último) e, na fila
  /// e no heap, o primeiro.
  static bool _isNext(SearchKind kind, int i, int length) =>
      kind == SearchKind.dfs ? i == length - 1 : i == 0;

  void _syncRoute() {
    final route = director.route;
    final kind = route.kind;
    switch (route.phase) {
      case RoutePhase.search:
        _syncSearch(
          'route-search-${kind.name}',
          kind,
          title: 'ROTA ${kind.label}',
          goal: true,
        );
      case RoutePhase.pathHold || RoutePhase.chase || RoutePhase.lesson:
        _load('route-chase-${kind.name}', const [
          'rota = caminho(pai, alvo);',
          'for (ilha : rota)',
          '  pular(ilha);',
        ], 'ROTA ${kind.label}', active: 0);
        final path = strip.route;
        board.activeLine = route.phase == RoutePhase.chase ? 2 : 0;
        if (path.isNotEmpty) {
          _write('rota', path.map(_label).join('>'));
          _write('ilha', _label(path.first));
        }
        if (strip.routeNote.isNotEmpty) {
          _write('custo', strip.routeNote.split(' · ').first.replaceFirst('custo ', ''));
        }
      case RoutePhase.idle:
        break;
    }
  }

  void _syncStrike() {
    final kind = director.strikes.kind;
    switch (kind) {
      case StrikeKind.trace:
        final search = director.kind;
        _load('strike-trace-${search.name}', [
          'ordem = ${search.label.toLowerCase()}(inicio);',
          'for (v : ordem)',
          '  explodir(v);',
        ], director.strikes.title, active: 1);
      case StrikeKind.dive:
        _load('strike-dive', const [
          'alvo = sortear(vizinhos(voce));',
          'mergulhar(alvo);',
        ], director.strikes.title, active: 0);
      case null:
        break;
    }
  }

  static String _label(int v) => GrafosLayoutConfig.vertexLabel(v);
}

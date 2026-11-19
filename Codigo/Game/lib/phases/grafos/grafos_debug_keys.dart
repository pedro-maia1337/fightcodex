/// Legenda das teclas de debug da fase de grafos, desenhada pelo
/// `DebugHelpOverlay` compartilhado (H mostra/esconde). As teclas são
/// tratadas em `GrafosGame.onKeyEvent`.
const List<String> grafosDebugLegend = [
  'DEBUG — Cartografo (H esconde)',
  'N   pular para o proximo ato',
  'B   fixar o mapa agora (golpe do ato e cacada)',
  '1-4 Atos II/III: fixar com Rota DFS / Rota Dijkstra / Mergulho / Eco',
  'P   -3 de vida no Cartografo',
  'M   mostrar o grau de todos os vertices',
  'R   forcar a queda (renasce na ultima ilha)',
];

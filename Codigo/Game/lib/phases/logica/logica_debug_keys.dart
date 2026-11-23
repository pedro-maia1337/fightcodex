/// Legenda das teclas de debug da fase de Lógica, desenhada pelo
/// `DebugHelpOverlay` compartilhado (H mostra/esconde). As teclas são
/// tratadas em `LogicaGame.onKeyEvent` e só valem quando não estão ligadas
/// a uma ação do jogador.
const List<String> logicaDebugLegend = [
  'DEBUG — Sentinela (H esconde)',
  'N   levar a vida ao piso do ato',
  'P   -3 de vida na Sentinela',
  '1-5 proximo ataque: if / for / while cristal / while x / furia',
  'R   forcar a queda (renasce no ultimo refugio)',
];

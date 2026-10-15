// Conversões auxiliares para ler o manifesto JSON dos clipes.

double strikeNum(dynamic v) => (v as num).toDouble();

List<List<double>> strikePoints(dynamic list) => [
  for (final p in list as List) [for (final v in p as List) strikeNum(v)],
];

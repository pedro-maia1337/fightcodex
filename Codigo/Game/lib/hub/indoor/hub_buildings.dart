/// Mapeamento entre os prédios do Hub principal e seus arquivos TMX internos.
class HubBuilding {
  const HubBuilding({
    required this.id,
    required this.tilesetName,
    required this.label,
    required this.tmxAssetPath,
  });

  final String id;

  /// Nome do tileset de imagem única no `hubPUCCoreu.tmx` / `map_data.json`.
  final String tilesetName;

  /// Nome exibido no botão de porta ao encostar no prédio.
  final String label;

  /// Caminho do arquivo `.tmx` da interna correspondente.
  final String tmxAssetPath;
}

const List<HubBuilding> kHubBuildings = [
  HubBuilding(
    id: 'biblioteca',
    tilesetName: 'biblioteca',
    label: 'BIBLIOTECA',
    tmxAssetPath: 'assets/hub/Intern/Bib.tmx',
  ),
  HubBuilding(
    id: 'dce',
    tilesetName: 'dce',
    label: 'DCE',
    tmxAssetPath: 'assets/hub/Intern/dce.tmx',
  ),
  HubBuilding(
    id: 'espo',
    tilesetName: 'espo',
    label: 'COMPLEXO ESPORTIVO',
    tmxAssetPath: 'assets/hub/Intern/espo.tmx',
  ),
  HubBuilding(
    id: 'galpao_a',
    tilesetName: 'predioGalpaoA',
    label: 'GALPÃO A',
    tmxAssetPath: 'assets/hub/Intern/GalpA.tmx',
  ),
  HubBuilding(
    id: 'galpao_b',
    tilesetName: 'predioGalpaoB',
    label: 'GALPÃO B',
    tmxAssetPath: 'assets/hub/Intern/GalpB.tmx',
  ),
  HubBuilding(
    id: 'predio_10',
    tilesetName: 'predio10',
    label: 'PRÉDIO 10',
    tmxAssetPath: 'assets/hub/Intern/P10.tmx',
  ),
  HubBuilding(
    id: 'predio_24',
    tilesetName: 'predio24',
    label: 'PRÉDIO 24',
    tmxAssetPath: 'assets/hub/Intern/P24.tmx',
  ),
  HubBuilding(
    id: 'predio_47',
    tilesetName: 'predio47',
    label: 'PRÉDIO 47',
    tmxAssetPath: 'assets/hub/Intern/P47.tmx',
  ),
  HubBuilding(
    id: 'predio_84',
    tilesetName: 'predio84 (2)',
    label: 'PRÉDIO 84',
    tmxAssetPath: 'assets/hub/Intern/P84.tmx',
  ),
  HubBuilding(
    id: 'predio_34',
    tilesetName: 'predio34 (1)',
    label: 'PRÉDIO 34',
    tmxAssetPath: 'assets/hub/Intern/Sala34.tmx',
  ),
  HubBuilding(
    id: 'predio_43',
    tilesetName: 'predio43',
    label: 'PRÉDIO 43',
    tmxAssetPath: 'assets/hub/Intern/Sala43.tmx',
  ),
  HubBuilding(
    id: 'santander',
    tilesetName: 'san',
    label: 'SANTANDER',
    tmxAssetPath: 'assets/hub/Intern/san.tmx',
  ),
];

final Map<String, HubBuilding> kHubBuildingsByTileset = {
  for (final b in kHubBuildings) b.tilesetName: b,
};

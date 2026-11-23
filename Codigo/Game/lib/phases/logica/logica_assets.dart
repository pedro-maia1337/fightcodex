// Caminhos e medidas das artes da fase de Lógica.
//
// As folhas são geradas a partir de `assets/phases/logica/source/` pelos
// scripts de `tools/logica/` (process_boss_sheets.py, process_world_sheets.py,
// process_fx_sheets.py e gen_vignette.py); as medidas abaixo são as que os
// scripts imprimem.

library;

const String logicaAssetRoot = 'phases/logica/';

const String logicaLevelConfigPath =
    'assets/${logicaAssetRoot}level/logica_config.json';

// ---------------------------------------------------------------------------
// Templo (camadas de fundo, sem mudança)
// ---------------------------------------------------------------------------

const String logicaSkyAssetPath = '${logicaAssetRoot}temple/temple-sky.png';
const String logicaCityAssetPath = '${logicaAssetRoot}temple/temple-city.png';
const String logicaArchesAssetPath =
    '${logicaAssetRoot}temple/temple-arches.png';

/// Textura do chão central e dos refúgios (o recorte das pontes deu lugar
/// a `platforms/bridge_*.png`).
const String logicaGroundAssetPath =
    '${logicaAssetRoot}temple/temple-ground.png';

/// Céu vermelho com nuvens em laço, que aparece no Ato III.
const String logicaSkyAct3AssetPath =
    '${logicaAssetRoot}background/temple-sky-act3.png';

/// Vinheta da tela (cantos violeta-escuros), de `tools/logica/gen_vignette.py`.
const String logicaVignetteAssetPath = '${logicaAssetRoot}ui/vignette.png';

/// Moldura dos painéis Terminal e Memória: 180x89, borda de 15 px.
const String logicaPanelAssetPath = '${logicaAssetRoot}ui/terminal_panel.png';
const double logicaPanelBorder = 15;

// ---------------------------------------------------------------------------
// Sentinela (boss/): todas as folhas têm o mesmo quadro
// ---------------------------------------------------------------------------

/// Uma animação da Sentinela: arquivo e número de quadros. Os quadros são
/// de [sentinelFrameWidth] x [sentinelFrameHeight], virados para a direita.
enum SentinelSheet {
  idle('idle.png', 4),
  actShift('act_shift.png', 4),
  ifElse('ifelse.png', 4),
  forCast('for_cast.png', 4),
  whileChannel('while_channel.png', 4),
  stunned('stunned.png', 4),
  hurt('hurt.png', 4),
  defeat('defeat.png', 6);

  const SentinelSheet(this.file, this.frames);

  final String file;
  final int frames;

  String get assetPath => '${logicaAssetRoot}boss/$file';
}

const double sentinelFrameWidth = 184;
const double sentinelFrameHeight = 156;

/// Linha dos pés no quadro (a mesma em todas as folhas).
const double sentinelFrameBase = 154;

/// Cristal do peito no quadro (a mesma coluna em todas as folhas).
const double sentinelChestX = 92;
const double sentinelChestY = 74;

/// Altura de pé (do arco de runas aos pés) em px da folha.
const double sentinelStandingHeight = 120;

// ---------------------------------------------------------------------------
// Plataformas e objetos
// ---------------------------------------------------------------------------

/// Pontes: a arte inteira (tabuleiro em cima, dois apoios pendurados).
class BridgeArt {
  const BridgeArt({
    required this.path,
    required this.width,
    required this.height,
    required this.deckTop,
    required this.deckBottom,
    required this.supports,
  });

  final String path;
  final double width;
  final double height;

  /// Linhas do tabuleiro (a pedra onde se pisa).
  final double deckTop;
  final double deckBottom;

  /// Colunas de cada apoio pendurado [início, fim).
  final List<(double, double)> supports;
}

const BridgeArt bridgeUpperArt = BridgeArt(
  path: '${logicaAssetRoot}platforms/bridge_upper.png',
  width: 388,
  height: 98,
  deckTop: 3,
  deckBottom: 40,
  supports: [(64, 135), (253, 324)],
);

const BridgeArt bridgeLowerArt = BridgeArt(
  path: '${logicaAssetRoot}platforms/bridge_lower.png',
  width: 392,
  height: 99,
  deckTop: 2,
  deckBottom: 39,
  supports: [(71, 129), (263, 321)],
);

/// Placas 0..4 das pontes (Ato II): 5 quadros de 52x69.
const String bridgeNumbersAssetPath =
    '${logicaAssetRoot}platforms/bridge_numbers.png';
const double bridgeNumberWidth = 52;
const double bridgeNumberHeight = 69;

/// Cristais: 4 quadros (apagado, aceso, golpeado, aceso calmo), base no
/// fundo do quadro.
const String crystalCyanAssetPath = '${logicaAssetRoot}world/crystal_cyan.png';
const double crystalCyanWidth = 64;
const double crystalCyanHeight = 77;
const String crystalOrangeAssetPath =
    '${logicaAssetRoot}world/crystal_orange.png';
const double crystalOrangeWidth = 70;
const double crystalOrangeHeight = 93;

/// Runas golpeáveis: 3 quadros (parada, golpeada, resolvida) de 58x59.
const String codeRunesAssetPath = '${logicaAssetRoot}world/code_runes.png';
const double codeRuneWidth = 58;
const double codeRuneHeight = 59;

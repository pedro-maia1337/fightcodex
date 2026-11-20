library;

const String grafosAssetRoot = 'phases/grafos/';

const String grafosLevelConfigPath =
    'assets/${grafosAssetRoot}level/grafos_config.json';

const String grafosSkyAssetPath = '${grafosAssetRoot}background/sky.jpg';

/// Duas camadas de nuvens: as distantes (menores, mais frias) e as
/// próximas (maiores, mais detalhadas, emoldurando o centro).
const String grafosCloudsFarAssetPath =
    '${grafosAssetRoot}background/clouds_far.png';
const String grafosCloudsNearAssetPath =
    '${grafosAssetRoot}background/clouds_near.png';

/// A ilha pequena reaparece, esmaecida, nas camadas de fundo.
const String grafosFarIslandAssetPath = '${grafosAssetRoot}islands/ilha.png';

/// O Cartógrafo Perdido: idle em 4 frames de 81×92, virados para a direita.
const String grafosBossIdleAssetPath = '${grafosAssetRoot}boss/idle.png';

/// Ataque (lançar a tinta): 4 frames no mesmo quadro do idle.
const String grafosBossAttackAssetPath = '${grafosAssetRoot}boss/ataque.png';

/// Mergulho (agacha, salta, investe e pousa): 4 frames de 268×102,
/// gerados de `source/boss_mergulho.png` por `tools/grafos/process_dive.py`.
/// São os saltos dele na Caçada Final.
const String grafosBossDiveAssetPath = '${grafosAssetRoot}boss/mergulho.png';

/// Derrota (cai e vira uma pilha de capa): 4 frames de 113×87.
const String grafosBossDefeatAssetPath = '${grafosAssetRoot}boss/derrotado.png';

/// Caçada: some na tinta (e, tocada ao contrário, reaparece), corte com o
/// compasso, feitiço com o mapa e tonto. Geradas de `source/boss_*.png`
/// por `tools/grafos/process_boss_sheets.py`.
const String grafosBossWarpAssetPath = '${grafosAssetRoot}boss/teleporte.png';
const String grafosBossSlashAssetPath = '${grafosAssetRoot}boss/golpe.png';
const String grafosBossCastAssetPath = '${grafosAssetRoot}boss/conjurar.png';
const String grafosBossDazedAssetPath = '${grafosAssetRoot}boss/atordoado.png';

/// Vinheta da tela (cantos azul-escuros), gerada por
/// `tools/grafos/gen_vignette.py`.
const String grafosVignetteAssetPath = '${grafosAssetRoot}vignette/vignette.png';

/// Traçado (ergue o mapa, ele arde e despeja o rio), fúria (troca de ato) e
/// dano (recua com o golpe). Geradas de `source/boss_*.png` por
/// `tools/grafos/process_boss_sheets.py`.
const String grafosBossTraceAssetPath = '${grafosAssetRoot}boss/tracado.png';
const String grafosBossFuryAssetPath = '${grafosAssetRoot}boss/furia.png';
const String grafosBossHurtAssetPath = '${grafosAssetRoot}boss/dano.png';

/// Faixa de luz que se repete ao longo das arestas.
const String grafosEdgeTextureAssetPath =
    '${grafosAssetRoot}effects/edge_bridge.png';

/// Cabeça do rio de tinta: 8 frames, uma linha por busca.
const String grafosRiverHeadAssetPath =
    '${grafosAssetRoot}effects/ink_river_head.png';

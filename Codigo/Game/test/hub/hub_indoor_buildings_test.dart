import 'dart:ui';

import 'package:flame/cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/collision_map.dart';
import 'package:linked_list_first_phase/hub/hub_game.dart';
import 'package:linked_list_first_phase/hub/indoor/hub_buildings.dart';
import 'package:linked_list_first_phase/hub/map_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('todos os 12 prédios do Hub mapeiam para suas internas TMX com entrada e colisões building', () async {
    final images = Images(prefix: 'assets/hub/');
    final hubData = await MapData.load('assets/hub/map_data.json', images);
    final hubCollision = await CollisionMap.build(hubData);

    expect(kHubBuildings.length, 12);

    // Verifica que cada um dos 12 prédios existe no Hub e é detectado ao encostar
    for (final building in kHubBuildings) {
      TileEntry? foundTile;
      LayerDef? foundLayer;
      for (final layer in hubData.layers) {
        for (final bucket in layer.buckets.values) {
          for (final tile in bucket) {
            final ts = hubData.findTileset(tile.gid);
            if (ts?.name == building.tilesetName) {
              foundTile = tile;
              foundLayer = layer;
              break;
            }
          }
        }
      }
      expect(foundTile, isNotNull, reason: 'Tileset ${building.tilesetName} deve existir no Hub');
      final rect = hubData.tileRect(foundLayer!, foundTile!)!;
      final hit = hubCollision.buildingTouchingRect(
        rect.left,
        rect.top,
        rect.right,
        rect.bottom,
      );
      expect(hit, equals(building), reason: 'Colisão do prédio ${building.label} deve ser detectada');
    }

    // Verifica que todos os 12 arquivos .tmx carregam com entrada, camadas e objetos building
    for (final building in kHubBuildings) {
      final indoorData = await MapData.loadTmx(building.tmxAssetPath, images);
      expect(indoorData.isIndoor, isTrue, reason: '${building.tmxAssetPath} deve ser marcado como indoor');
      expect(indoorData.failedImages, isEmpty, reason: '${building.tmxAssetPath} não deve falhar ao carregar atlas');
      expect(indoorData.entrance, isNotNull, reason: '${building.tmxAssetPath} deve ter objeto type="entrada"');
      expect(indoorData.colliders, isNotEmpty, reason: '${building.tmxAssetPath} deve ter objetos type="building"');

      final indoorCollision = await CollisionMap.build(indoorData);
      final game = HubGame()
        ..mapData = indoorData
        ..collision = indoorCollision;

      // Posição de spawn na entrada deve estar livre das classes building
      final ent = indoorData.entrance!;
      final spawnWorld = ent.center * kMapScale;
      final spawnFeet = Rect.fromLTWH(
        spawnWorld.dx - kFootW / 2,
        spawnWorld.dy - kFootH / 2,
        kFootW,
        kFootH,
      );
      expect(
        game.groundFree(spawnFeet),
        isTrue,
        reason: 'Spawn na entrada de ${building.tmxAssetPath} deve ser livre para o jogador',
      );

      // Objetos type="building" devem bloquear passagem
      final firstBuildingCollider = indoorData.colliders.first;
      expect(
        indoorCollision.blocksRect(
          firstBuildingCollider.left,
          firstBuildingCollider.top,
          firstBuildingCollider.right,
          firstBuildingCollider.bottom,
        ),
        isTrue,
        reason: 'Objetos building em ${building.tmxAssetPath} devem bloquear passagem',
      );
    }
  });
}

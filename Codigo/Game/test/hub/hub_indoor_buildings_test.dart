import 'dart:ui';

import 'package:flame/cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/collision_map.dart';
import 'package:linked_list_first_phase/hub/hub_game.dart';
import 'package:linked_list_first_phase/hub/indoor/hub_buildings.dart';
import 'package:linked_list_first_phase/hub/map_data.dart';
import 'package:linked_list_first_phase/hub/quests/hub_quests.dart';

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

    // Verifica entrada 360° na fachada frontal do DCE (tileX=35, tileY=-8) e na entrada do Complexo Esportivo (tileX=163.8, tileY=76 e cerca oeste tileX=157.5, tileY=50)
    final dceBuilding = kHubBuildings.firstWhere((b) => b.id == 'dce');
    final dceFrontFeet = const Rect.fromLTWH(35 * 32, -8.1 * 32, 23, 13).inflate(26);
    expect(
      hubCollision.buildingTouchingRect(
        dceFrontFeet.left,
        dceFrontFeet.top,
        dceFrontFeet.right,
        dceFrontFeet.bottom,
      ),
      equals(dceBuilding),
      reason: 'Aproximar pela parte frontal do DCE deve detectar o DCE',
    );

    final espoBuilding = kHubBuildings.firstWhere((b) => b.id == 'espo');
    final espoGateFeet = const Rect.fromLTWH(163.8 * 32, 76 * 32, 23, 13).inflate(26);
    expect(
      hubCollision.buildingTouchingRect(
        espoGateFeet.left,
        espoGateFeet.top,
        espoGateFeet.right,
        espoGateFeet.bottom,
      ),
      equals(espoBuilding),
      reason: 'Aproximar pela entrada conectada à rua do Complexo Esportivo deve detectar o Complexo',
    );
    final espoWestFenceFeet = const Rect.fromLTWH(156.8 * 32, 50 * 32, 23, 13).inflate(26);
    expect(
      hubCollision.buildingTouchingRect(
        espoWestFenceFeet.left,
        espoWestFenceFeet.top,
        espoWestFenceFeet.right,
        espoWestFenceFeet.bottom,
      ),
      isNull,
      reason: 'A cerca superior distante da rua não deve acionar a entrada do Complexo Esportivo',
    );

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

      // Objetos type="task" não devem ser adicionados aos colliders físicos
      for (final taskZone in indoorData.taskZones) {
        expect(
          indoorData.colliders.contains(taskZone),
          isFalse,
          reason: 'Objeto task em ${building.tmxAssetPath} não deve ser físico',
        );
      }

      // Toda interna com objeto type="task" só exibe o item/exclamação QUANDO o jogador pegar a missão
      if (indoorData.taskZones.isNotEmpty) {
        final single = indoorData.taskZones.length == 1;
        for (var i = 0; i < indoorData.taskZones.length; i++) {
          final quests = HubQuestService(persist: false);
          expect(
            quests.indoorTaskForBuilding(
              building.label,
              taskZoneIndex: single ? null : i,
            ),
            isNull,
            reason: 'Sem missão aceita, não deve aparecer item em ${building.label}',
          );
          final matchingQuest = kHubQuests.firstWhere(
            (q) =>
                q.pickupPlace?.toUpperCase() == building.label.toUpperCase() &&
                (single || q.taskZoneIndex == i),
          );
          quests.accept(matchingQuest);
          final task = quests.indoorTaskForBuilding(
            building.label,
            taskZoneIndex: single ? null : i,
          );
          expect(
            task,
            equals(matchingQuest),
            reason: 'Após pegar a missão de ${building.label} (zona $i), a task deve ficar ativa no ponto',
          );
        }
      }
    }
  });
}

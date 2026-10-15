// Carrega o atlas de sprites e o manifesto das rotas do golpe.

import 'dart:convert';

import 'package:flame/flame.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../binary_tree_assets.dart';
import 'strike_clip_data.dart';
import 'strike_route_data.dart';

const String strikeClipsRoot = '${binaryTreeAssetRoot}effects/';

class StrikeClips {
  StrikeClips._(this.clips, this.routes);

  final Map<String, StrikeClipData> clips;
  final Map<int, StrikeRouteData> routes;

  StrikeClipData operator [](String name) => clips[name]!;

  static Future<StrikeClips> load() async {
    final json =
        jsonDecode(
              await rootBundle.loadString(
                'assets/${strikeClipsRoot}root_strike.json',
              ),
            )
            as Map<String, dynamic>;
    final atlases = [
      for (final a in json['atlases'] as List)
        await Flame.images.load('$strikeClipsRoot$a'),
    ];
    final clips = {
      for (final e in (json['clips'] as Map<String, dynamic>).entries)
        e.key: StrikeClipData(e.value as Map<String, dynamic>, atlases),
    };
    return StrikeClips._(clips, {
      for (final e in (json['routes'] as Map<String, dynamic>).entries)
        int.parse(e.key): StrikeRouteData(
          e.value as Map<String, dynamic>,
          clips['fireball_${e.key}']!.step,
        ),
    });
  }
}

// Põe os sprites do golpe no mundo e controla o desaparecimento deles.

import 'package:flame/components.dart';

import '../fx/strike_clip.dart';
import '../fx/strike_clips.dart';

class StrikeSprites {
  StrikeSprites({required this.world, required this.clips});

  final World world;
  final StrikeClips clips;

  final List<StrikeClip> _active = [];
  final List<StrikeClip> _telegraph = [];

  StrikeClip play(
    String clip, {
    Vector2? at,
    List<List<double>>? path,
    (double, double) Function()? band,
    required int priority,
    bool telegraph = false,
  }) {
    final c = StrikeClip(
      clips[clip],
      at: at,
      path: path,
      band: band,
      priority: priority,
    );
    world.add(c);
    _active.add(c);
    if (telegraph) {
      _telegraph.add(c);
    }
    return c;
  }

  void fadeTelegraph(double seconds) {
    for (final c in _telegraph) {
      c.fadeOut(seconds);
    }
  }

  void fadeAll(double seconds) {
    for (final c in _active) {
      c.fadeOut(seconds);
    }
  }

  void reset() {
    _active.clear();
    _telegraph.clear();
  }
}

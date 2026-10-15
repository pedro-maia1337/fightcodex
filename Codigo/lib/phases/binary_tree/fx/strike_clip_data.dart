// Dados de um clipe: frames do atlas, tempo e modo de repetição.

import 'dart:ui';

import 'strike_json.dart';

class StrikeFrame {
  StrikeFrame(this.image, List<dynamic> f)
    : src = Rect.fromLTWH(
        strikeNum(f[1]),
        strikeNum(f[2]),
        strikeNum(f[3]),
        strikeNum(f[4]),
      ),
      dst = Rect.fromLTWH(
        strikeNum(f[5]),
        strikeNum(f[6]),
        strikeNum(f[7]),
        strikeNum(f[8]),
      );

  final Image image;
  final Rect src;
  final Rect dst;
}

class StrikeClipData {
  StrikeClipData(Map<String, dynamic> json, List<Image> atlases)
    : step = strikeNum(json['step']),
      loop = json['loop'] as int?,
      hold = json['hold'] == true,
      blend = json['blend'] == 'plus' ? BlendMode.plus : BlendMode.srcOver,
      frames = [
        for (final f in json['frames'] as List)
          f == null ? null : StrikeFrame(atlases[f[0] as int], f as List),
      ];

  final double step;
  final int? loop;
  final bool hold;
  final BlendMode blend;
  final List<StrikeFrame?> frames;

  int? indexAt(double t) {
    final i = t ~/ step;
    final loop = this.loop;
    if (i < frames.length) {
      return i;
    }
    if (loop != null) {
      return loop + (i - loop) % (frames.length - loop);
    }
    return hold ? frames.length - 1 : null;
  }
}

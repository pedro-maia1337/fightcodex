import 'dart:ui';

/// Coordinates in the native 1672 x 941 menu artwork.
abstract final class MenuLayout {
  static const canvasSize = Size(1672, 941);

  static const playButton = Rect.fromLTWH(1100, 350, 400, 90);
  static const howToPlayButton = Rect.fromLTWH(1100, 455, 400, 90);
  static const aboutButton = Rect.fromLTWH(1100, 555, 400, 90);
  static const exitButton = Rect.fromLTWH(1100, 655, 400, 90);
}

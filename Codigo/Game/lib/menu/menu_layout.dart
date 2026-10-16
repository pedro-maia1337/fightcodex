import 'dart:ui';

abstract final class MenuLayout {
  static const canvasSize = Size(1672, 941);

  static const playButton = Rect.fromLTWH(1100, 345, 500, 90);
  static const howToPlayButton = Rect.fromLTWH(1100, 435, 500, 90);
  static const settingsButton = Rect.fromLTWH(1100, 525, 500, 90);
  static const aboutButton = Rect.fromLTWH(1100, 615, 500, 90);
  static const exitButton = Rect.fromLTWH(1100, 705, 500, 90);
}

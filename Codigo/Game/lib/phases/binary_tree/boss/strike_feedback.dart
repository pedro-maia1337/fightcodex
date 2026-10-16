// Tremor, zoom, flash e câmera lenta de cada momento do golpe.

import '../../../shared/fx/camera_director.dart';
import '../fx/arena_dim.dart';
import '../fx/cinematic_overlay.dart';
import '../fx/cinematic_time.dart';
import 'root_strike_config.dart';

class StrikeFeedback {
  StrikeFeedback({
    required this.cameraDirector,
    required this.overlay,
    required this.dim,
    required this.time,
  });

  final CameraDirector cameraDirector;
  final CinematicOverlay overlay;
  final ArenaDim dim;
  final CinematicTime time;

  void begin() {
    overlay
      ..letterbox = true
      ..mode = CinematicTextMode.banner
      ..title = rootStrikeTitle
      ..caption = '';
    dim.target = 1;
    cameraDirector.shake(amplitude: 1.5, duration: rootStrikeGazeDuration);
  }

  void release() {
    time.hitStop(rootReleaseHitStop);
    cameraDirector
      ..shake(
        amplitude: rootReleaseShakeAmplitude,
        duration: rootReleaseShakeDuration,
      )
      ..kickZoom(amount: rootReleaseZoomKick, duration: 0.3);
    overlay.flash(
      rootStrikeViolet,
      alpha: rootReleaseFlashAlpha,
      duration: 0.25,
    );
  }

  void nodeReached() {
    cameraDirector.shake(
      amplitude: rootNodeShakeAmplitude,
      duration: rootNodeShakeDuration,
    );
  }

  void impact() {
    time
      ..hitStop(rootImpactHitStop)
      ..slowMotion(rootImpactSlowMoDuration, rootImpactSlowMoScale);
    cameraDirector
      ..shake(
        amplitude: rootImpactShakeAmplitude,
        duration: rootImpactShakeDuration,
      )
      ..kickZoom(
        amount: rootImpactZoomKick,
        duration: rootImpactZoomKickDuration,
      );
    overlay.flash(
      rootStrikeVioletHot,
      alpha: rootImpactFlashAlpha,
      duration: rootImpactFlashDuration,
    );
  }

  void playerHit() {
    overlay.flash(rootStrikeDanger, alpha: 0.35, duration: 0.3);
    cameraDirector.shake(amplitude: 8, duration: 0.3);
    time.hitStop(0.06);
  }

  void releaseCamera() => cameraDirector.releaseFrame();

  void end() {
    overlay.letterbox = false;
    dim.target = 0;
  }
}

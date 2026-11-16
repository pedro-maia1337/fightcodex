/// Visual tuning specific to the linked_list phase (Boss Vagoneiro): the
/// gothic-cave backdrop, lanterns, wagons, chains, the boss's eyes, rim
/// light and dock, and the RemoverNo/InserirNo telegraphs.
///
/// Split out of the Módulo 12-15 `fx_config.dart` without changing any
/// value; generic tuning is in `shared/fx/fx_config.dart`. **Nothing here
/// feeds physics, collision, scale or state-machine logic.**
library;

import 'dart:ui' show Color;

import '../../../shared/fx/fx_config.dart';
import '../linked_list_assets.dart';

// ---------------------------------------------------------------------------
// Asset paths (relative to `Flame.images.prefix`).
// ---------------------------------------------------------------------------

/// 2137x736 delivered (shipped x [backdropSupersample]), opaque — the
/// *distant* backdrop layer (aerial perspective:
/// hazier, lower-contrast cave). A single panorama with cave walls at both
/// ends, not authored to tile; drawn centred and mirror-tiled.
const String backgroundLayerFarAssetPath = '${linkedListAssetRoot}background/layer-far.png';

/// 2124x740 delivered (shipped x [backdropSupersample]), pixel art with
/// real alpha in the arch openings — binarised and cleaned by
/// `clean_mid` in tools/linked_list/process_new_assets.py — the
/// *intermediate* layer; its gaps reveal [backgroundLayerFarAssetPath].
const String backgroundLayerMidAssetPath = '${linkedListAssetRoot}background/layer-mid.png';

/// 1840x736 after the crop (shipped x [backdropSupersample]), real alpha:
/// stalactites and hanging chains along the top,
/// stalagmites along the bottom, empty in between. Drawn *in front of* the
/// gameplay and scrolling faster than it — the nearest plane of the scene.
/// The two tall end spires of the delivered frame are cropped off by
/// process_new_assets.py so they never sweep across the wagons.
const String backgroundForegroundAssetPath =
    '${linkedListAssetRoot}background/foreground-frame.png';

/// 6-frame 32x32 spritesheet (sheet is 192x32).
const String fxSparkEmberAssetPath = '${linkedListAssetRoot}effects/particles/spark-ember.png';

/// 6-frame 48x64 spritesheet (sheet is 288x64), baseline-aligned.
const String fxSmokeWispAssetPath = '${linkedListAssetRoot}effects/particles/smoke-wisp.png';

// ---------------------------------------------------------------------------
// Render order (phase layers, between the shared ones).
// ---------------------------------------------------------------------------

const int fxPriorityLanternGlow = -70;
const int fxPriorityBossBackdropFx = -1;

/// Módulo 13, tarefa 6: the end-of-track wall anchors, one step further
/// back than the boss's backdrop fx. They are scenery bolted into the cave
/// wall, so they must paint *behind* every entity at priority 0 — in
/// particular behind the boss, whose silhouette is what swallows the
/// boss-side anchor's chain and makes it read as continuing into the
/// existing boss->slot 0 segment.
const int fxPriorityChainAnchor = -2;

// ---------------------------------------------------------------------------
// Parallax.
// ---------------------------------------------------------------------------

/// How much of the camera's horizontal movement each backdrop layer
/// reproduces: 0 = pinned to the screen (infinitely far), 1 = pinned to the
/// world (moves exactly with gameplay). `far` < `mid` < 1 gives the depth
/// ordering the module asks for.
/// A factor above 1 scrolls *faster* than the world — the foreground.
const double parallaxFactorFar = 0.25;
const double parallaxFactorMid = 0.55;
const double parallaxFactorForeground = 1.25;

/// World px per image px of each layer — the second depth cue: the farther
/// the plane, the smaller its detail. Chosen against the 855px-tall view
/// (see `arenaCameraZoom`): far just reaches the top of the view, mid
/// overflows it, the foreground is the coarsest.
///
/// Coverage of the camera's pan without leaning on the mirror tiling
/// (arena 3200, view 1520, so the camera travels 1680px):
///  * far: 2137 x 1.18 = 2522px; needs 1520 + 0.25 x 1680 = 1940;
///  * mid: 2124 x 1.30 = 2761px; needs 1520 + 0.55 x 1680 = 2444.
/// Both panoramas therefore show their cave walls only past the arena's
/// ends; the foreground (1.25 x 1680 of travel) is always tiled.
///
/// These are per pixel **of the delivered art** (2137x736, 2124x740 and
/// 1840x736).
/// The PNGs ship [backdropSupersample] times larger, so the layers are
/// loaded at `parallaxScale* / backdropSupersample`.
const double parallaxScaleFar = 1.18;
const double parallaxScaleMid = 1.3;
const double parallaxScaleForeground = 1.4;

/// How much larger than the delivered art the three backdrop PNGs are
/// (Lanczos + light sharpening in `process_new_assets.py`, which must use
/// the same factor). Drawing them slightly *down* instead of ~1.4x *up*
/// through the GPU's bilinear filter is what keeps the backdrop crisp.
/// Positions measured on the delivered art (the painted lanterns) are
/// multiplied by it.
const double backdropSupersample = 1.5;

/// How far below the canvas bottom the foreground's base is pushed, so only
/// the tips of its stalagmites rise into the lava band (the tallest reach
/// about y 800, the lowest wagon's base) and its stalactites stay above the
/// rail.
const double parallaxForegroundDrop = 50;

/// Above the player (0) and the wagons (`vagaoPriority`, 1) — it is the
/// nearest plane — and below the arena dim, so cinematics dim it too.
const int fxPriorityForeground = 2;

/// Height of the haze fade each layer paints over its own top edge, down
/// into [parallaxSkyFillColor]. Only `far` has an edge inside the view
/// (y 73 at 1.18); `mid` starts above it.
const double parallaxTopFadeFar = 40;
const double parallaxTopFadeMid = 0;

/// Solid fill painted behind every layer, covering whatever the camera
/// shows above `far`'s top edge.
///
/// Sampled from the new layer-far.png: its top rows are the cave ceiling,
/// modal RGB(12, 8, 24) — a near-black violet, so the fill reads as the
/// ceiling continuing up into darkness.
const Color parallaxSkyFillColor = Color(0xFF0C0818);

// ---------------------------------------------------------------------------
// Lighting.
// ---------------------------------------------------------------------------

/// On-screen diameter (world px) of the glow placed over each lantern
/// anchor from `slots_config.json`'s `decorativeAnchors`.
/// Tuned against the Windows build: the first pass (168px at 0.5) blew out
/// into flat blobs over the pale, misty upper half of layer-far, because an
/// additive blend has the most headroom over *dark* pixels and almost none
/// over light ones. Smaller and dimmer reads as a halo at both extremes.
const double lanternGlowDiameter = 150;
const double lanternGlowOpacity = 0.34;

/// Very slow, very small flicker so the lantern pools read as living fire
/// rather than as a decal. Deliberately an order of magnitude weaker than
/// the boss's eye pulse below, which is the one the module asks to be
/// noticeably pulsing.
const double lanternGlowFlickerAmplitude = 0.05;
const double lanternGlowFlickerSpeed = 1.7;

/// Boss eye glow: smaller, more saturated, clearly pulsing.
///
/// Tuned against the Windows build: 62px is ~35% of the boss's calibrated
/// 176px height, which swallowed the whole head. 30px lands on the eye
/// socket and leaves the face readable, which matters because the face is
/// what the rim light is framing.
const double bossEyeGlowDiameter = 36; // boss 210px: 41 x 210/240
const double bossEyeGlowOpacity = 0.6;
const double bossEyeGlowPulseOpacityAmplitude = 0.22;
const double bossEyeGlowPulseScaleAmplitude = 0.11;
const double bossEyeGlowPulseSpeed = 3.4;

/// Modulated over the amber glow sprite to push it towards a hotter, more
/// saturated ember tone than the lanterns'.
const Color bossEyeGlowTint = Color(0xFFFF6A28);

/// Eye position measured directly off `boss/sprite.png`, in *frame*
/// coordinates. **Re-measured in Módulo 14** for the caricatured
/// replacement sheet, whose cells are 300px (not the old 256px) and whose
/// character sits at a different point inside them: masking for warm,
/// high-saturation, high-alpha pixels in the upper half of each idle cell
/// (r > 170, r > 1.4g, r > 1.6b, sat > 0.5) gives a centroid of
/// (165.5, 108.5), stable within ±3px across all 6 idle columns — the
/// single glowing orange eye under the cap brim. Converted to the boss
/// component's local space by scaling with `bossDisplayScale`, i.e.
/// derived from the already-calibrated 176px height, never re-deriving it.
const double bossEyeFrameX = 165.5;
const double bossEyeFrameY = 108.5;

/// Wagon: the cart body is 172 native px wide, which at the calibrated
/// ≈45px-height scale (0.3879) renders as ≈66.7px.
const double vagaoContactShadowWidth = 123; // vagão a 84px: 158 x 0.78
const double vagaoContactShadowOpacity = 0.45;

/// The wagon's *visible* base is not its anchor. Every regenerated
/// `frame_*.png` is a 307x308 canvas whose cart body bottoms out at
/// y=278, i.e. `vagaoNativePaddingBelowBody` (29) native px of transparent
/// canvas sit below it; at the display scale (119.1/307 = 0.3879) that is
/// 29 * 0.3879 ≈ 11.25 world px. A shadow centred on the anchor would
/// therefore float ~11px *below* the art, which is exactly the gap the
/// acceptance criterion rules out. Lifting the shadow by that measured
/// padding puts it back on the wagon's real base.
///
/// Only the shadow moves: the anchor, the platform collider
/// (`vagaoColliderOffsetY`) and the display scale are all untouched.
///
/// Módulo 13: recomputed from -13.9 (which was the old 417x420 art's 70px
/// of padding) for the regenerated asset set.
const double vagaoContactShadowYOffset = -21; // 29px nativos x 0.724

// ---------------------------------------------------------------------------
// Boss rim light.
// ---------------------------------------------------------------------------

/// Offset (world px) the silhouette is redrawn at to build the halo — the
/// rim's thickness where the light hits square on. Each redraw's own offset
/// is scaled down by its weight, so the rim tapers along the flanks instead
/// of keeping full thickness all the way round.
const double bossRimLightWidth = 3.2;

/// Peak brightness of the finished rim.
///
/// Módulo 13: this is now the brightness of the *whole* halo, not of each
/// redraw. The redraw weights are normalised to sum to 1 before this is
/// applied (see `BossRimLight`), so nine additive copies no longer stack
/// into a blown-out near-white stroke the way they did at 0.5 each — which
/// is the other half of why the old rim read as a gold outline rather than
/// as light.
const double bossRimLightOpacity = 0.45;

/// Warm backlight tone, a touch cooler than the eye glow so the eyes stay
/// the hottest point on the character.
const Color bossRimLightColor = Color(0xFFFFB35C);

/// Slow breathing on the rim so the boss reads as the animated focal point
/// of the scene even while `idle` loops.
const double bossRimLightPulseAmplitude = 0.16;
const double bossRimLightPulseSpeed = 1.9;

/// Optional ambience: smoke drifting off the boss.
const double bossSmokeInterval = 1.15;
const double bossSmokeOpacity = 0.22;
const double bossSmokeHeight = 100;

// ---------------------------------------------------------------------------
// Juice — wagon tremor / falling.
// ---------------------------------------------------------------------------

/// Amplitude (world px) of the purely visual jitter applied to a trembling
/// wagon's sprite. Applied to the wagon's *visual child only* — the `Vagao`
/// component itself and its `platformHitbox` never move, so landing
/// geometry during `tremor` is bit-for-bit what it was before.
const double vagaoTremorJitterAmplitude = 2.5; // vagão a 84px

/// Spark emitter cadence and geometry while a wagon is in `tremor`.
const double sparkEmberStepTime = 0.07;
const double sparkEmberWidth = 40;
const double sparkEmberBurstInterval = 0.19;
const double sparkEmberSpreadX = 58;

/// Screen shake fired when a wagon enters `falling` — the shared default.
const double wagonFallShakeAmplitude = cameraShakeAmplitude;
const double wagonFallShakeDuration = cameraShakeDuration;

// ---------------------------------------------------------------------------
// Módulo 13 — integração da cena.
//
// Everything below exists for one complaint: wagons and the boss read as
// stickers pasted onto the backdrop instead of objects standing in it.
// Nothing here touches physics, colliders, slot positions, the wagon/boss
// state machines, or the section 2.3 scale calibration.
// ---------------------------------------------------------------------------

/// Shared cool tint laid over the wagons and the boss so their palette
/// belongs to the same cave the backdrop is painted in (module task 2).
///
/// Sampled from the backdrop itself rather than picked by eye: quantising
/// `layer-mid.png` and `caverna-gotica-pixelart.png` to 8 colours and
/// taking the modal bands of the gameplay half of the canvas gives a
/// consistent desaturated plum — RGB(53,33,48) H=315 S=0.38, RGB(34,21,37)
/// H=289 S=0.43, RGB(19,13,28) H=264 S=0.54. This is the middle of that
/// family, lifted in value so it tints rather than simply darkens.
const Color ambientCoolTintColor = Color(0xFF4A3A63);

/// Strength of that tint. The module asks for 5-15%; 0.11 sits in the
/// middle — enough to pull the wagons' and boss's highlights off pure
/// neutral, not enough to mud up the art or hurt readability against the
/// backdrop.
///
/// Applied as `ColorFilter.mode(colour.withOpacity(this), srcATop)`, which
/// composites the tint over the sprite's own pixels *restricted to their
/// alpha* — so transparent padding stays transparent and no silhouette is
/// widened. See `fx/ambient_light.dart`.
const double ambientCoolTintOpacity = 0.11;

/// Radius (world px) inside which a lantern anchor from
/// `slots_config.json` casts a visible warm pool on a wagon's roof
/// (module task 2, second half). Falloff is linear to zero at this
/// distance, so wagons far from every lantern get nothing at all and the
/// track is lit unevenly — which is the point.
///
/// 340px is measured against the real layout: it picks out slot 7 (61px
/// from the lantern at (215,730)) strongly, slot 0 (292px from (1590,510))
/// and slot 5 (326px) faintly, and leaves the middle of the track dark.
const double wagonLanternGlowRadius = 340;

/// Peak diameter/opacity of that pool, for a wagon sitting right on top of
/// a lantern anchor. Deliberately weaker than [lanternGlowOpacity]: this
/// is bounced light landing on a 45px object, not the lamp itself.
///
/// Tuned down from 74px/0.30 after the first render: the wagon at slot 7
/// already sits inside the backdrop lantern pool at (215,730), and an
/// additive blend stacked on top of an *already lit* patch has almost no
/// headroom left — the cart came out washed pale and desaturated against
/// its unlit neighbours, which is the opposite of the integration this is
/// for. 60px/0.16 reads as the cart catching the lamp rather than as a
/// second lamp.
const double wagonLanternGlowDiameter = 60;
const double wagonLanternGlowMaxOpacity = 0.16;

/// Where the pool sits on the wagon, in the wagon's own local space
/// (negative = up from its ground point): the roof line, i.e. the top of
/// the platform collider. Read as a visual reference only — this module
/// neither defines nor changes that collider geometry.
const double wagonLanternGlowYOffset = -44;

/// Same slow flicker as the lantern pools themselves, so a lit wagon
/// breathes with the lamp lighting it instead of sitting under a decal.
const double wagonLanternGlowFlickerAmplitude = 0.04;

/// Direction the boss's rim light comes from, as a unit vector in world
/// space (y negative = up), and the angular width of the lit arc.
///
/// Módulo 13 fix. The rim was previously drawn by redrawing the silhouette
/// at eight offsets spread evenly around the compass, which is a uniform
/// stroke — a gold outline traced around the whole character, the exact
/// artefact this module was asked to remove. A rim light is not an
/// outline: it only exists where the light actually grazes the form.
///
/// The direction is taken from the scene, not invented: the two lantern
/// anchors nearest the boss's (1530, 760) are (1520, 300) — almost
/// straight above — and (1590, 510) — above and slightly right. Normalised,
/// that averages to roughly (+0.17, -0.99).
const double bossRimLightDirX = 0.17;
const double bossRimLightDirY = -0.985;

/// Half-width (radians) of the lit arc around that direction. Offsets
/// outside it are not drawn at all; inside it, both the weight and the
/// offset distance fall off with `cos²` of the angle, so the rim is
/// brightest and thickest where the light hits square on and thins to
/// nothing along the sides.
///
/// 0.8 rad ≈ 46°, a ~92° lit arc. The first attempt used 1.05 rad (60°),
/// which was still an outline in disguise: an offset 60° off vertical is
/// 87% horizontal, so it exposed a full-height band down *both* flanks of
/// the silhouette, right past the boots. At 46° the most lateral redraw is
/// 72% vertical and its offset is already tapered, so the flanks get a
/// sliver and the underside gets nothing.
const double bossRimLightArcHalfWidth = 0.8;

/// Render scale for `sprite_anchor_left.png` / `sprite_anchor_right.png`
/// (module task 6).
///
/// Chosen so the anchors' own chain links match the links the
/// `ChainSegment` catenaries are built from, which is what makes the wall
/// fitting read as the same chain rather than as separate scenery:
///   ChainSegment world pitch = 418 * 0.62 * 0.052 ≈ 13.5 px/link
///   anchor native pitch      ≈ 132.5 px/link (autocorrelated off the art)
///   scale = 13.5 / 132.5 ≈ 0.102
/// Rounded to 0.105. At that scale the whole 867x501 asset renders ≈91x53
/// world px, with its bolted wall plate ≈38px tall — a plausible fixture
/// beside a 45px wagon.
///
/// Módulo 16 raised it to 0.16 for the thicker v2 links next to 108px
/// wagons; with the 84px wagons it follows `chainLinkRenderScale` 20% down.
const double chainAnchorRenderScale = 0.128;

/// Where the plate/tip land inside the anchor art, in native px, measured
/// with an alpha > 10 scan. The two files are exact mirrors of each other.
///  * `sprite_anchor_left`  — plate at (153, 250), free chain tip at (745, 320)
///  * `sprite_anchor_right` — plate at (713, 250), free chain tip at (121, 320)
/// Consumed by `wagon/chain_anchor.dart` to place an anchor *by its chain
/// tip*, so the fitting's chain lines up with whatever it is terminating
/// instead of being eyeballed.
const double chainAnchorTipXLeft = 745;
const double chainAnchorTipXRight = 121;
const double chainAnchorTipY = 320;

// ---------------------------------------------------------------------------
// Módulo 14 — doca do Boss, arte caricata, combate.
//
// Same rule as Módulo 13: nothing in this block feeds physics, colliders,
// slot positions or the section 2.3 calibration. The combat *rules* live in
// `boss/boss_combat.dart`; what is here is only how the fight is drawn.
// ---------------------------------------------------------------------------

/// The boss's scenery dock (Módulo 14, seções 1.1/2.1/3.4). A single
/// static prop — no grid, no animation — loaded as one sprite.
///
/// **Módulo 16:** `doca-v2.png` — a riveted deck fused to a small
/// locomotive bolted into the rock, whose two chains run out of the deck to
/// the slot-0 wagon (the head pointer is part of the art now). The heated
/// twin (`doca-v2-heated.png`, same canvas, see
/// tools/linked_list/process_new_assets.py) is crossfaded in while the
/// boss is exposed: the overheating boiler *is* the punish window.
const String bossDockAssetPath = '${linkedListAssetRoot}boss/doca-v2.png';
const String bossDockHeatedAssetPath =
    '${linkedListAssetRoot}boss/doca-v2-heated.png';

// Módulo 15, Mudança 1: `effects/corrente-restritiva.png`,
// `effects/ciclo-corrompido.png` and `wagons/decorative/no-orfao.png` are
// no longer referenced by any code path — the attacks that drew them were
// cut from the roster. The files are left in `assets/` rather than
// deleted: they cost nothing at runtime (nothing loads them) and throwing
// away delivered art is not this module's call to make.

// --- Render order -----------------------------------------------------------

/// The dock is scenery bolted to the wall, so it paints behind everything
/// at priority 0 *and* behind the two Módulo 13 chain anchors: the wagon at
/// slot 0 and the boss->slot 0 chain both cross its left tip and must stay
/// in front of it.
const int fxPriorityBossDock = -4;

/// The boss's contact shadow: above the dock it is cast on, below the boss
/// casting it. A sibling in the world rather than a child of the boss,
/// because Flame draws a component's children *after* its own render — a
/// child could only ever be an overlay (same reasoning as `BossRimLight`).
const int fxPriorityBossContactShadow = -3;

// --- Doca do Boss (Módulo 16: doca-v2) ---------------------------------------

/// `doca-v2.png` is 1536x1024; real alpha, opaque bbox (0,45)-(1481,1007).
const double bossDockCanvasWidth = 1536;
const double bossDockCanvasHeight = 1024;

/// Row (native px) where the deck's top surface starts — the row width
/// jumps from 457px (boiler only) to 1136px at row 544. The boss's visible
/// foot line is registered on it.
const double bossDockDeckTopNativeY = 544;

/// Native x on the deck where the boss stands: the left part of the deck
/// (which spans ~x 350..1010 before the boiler), close to the chains, so a
/// player on the slot-0 wagon can reach him with the sword.
const double bossDockBossNativeX = 467.5;

/// Native x where the two chains leave the dock's left edge, and the rows
/// of their centres — used to check they land on the slot-0 wagon.
const double bossDockChainTipNativeX = 0;
const List<double> bossDockChainNativeRows = [619, 710];

/// Render scale. 0.4 puts the deck at ~264px of walkable look, the rock
/// wall flush with the arena's right edge, and keeps the boss within sword
/// reach of the slot-0 wagon's edge (see gen_slots_config.py, which uses
/// the same number).
const double bossDockRenderScale = 0.4;

/// Seconds the heated twin takes to fade in/out.
const double bossDockHeatFadeSeconds = 0.25;

/// Width of the boss's contact shadow. Sized the way the other two were —
/// just over the rendered art's own width — from the measured 133 native px
/// of the widest idle frame: 133 * `bossDisplayScale` ≈ 99px of character.
const double bossContactShadowWidth = 131; // boss 210px: 150 x 210/240
const double bossContactShadowOpacity = 0.5;

// --- Slot telegraph (both primitives) ---------------------------------------

/// The pulsing ring the boss puts over a slot during his wind-up
/// (`SlotHighlight`). One shape for both primitives, two colours: amber
/// for the node about to be taken out, gold-white for the shove coming in
/// at slot 0. Reading the *colour* is the skill the fight asks for, which
/// is why the geometry deliberately does not vary.
const double slotTelegraphDiameter = 150; // vagão a 84px: 190 x 0.78

/// How far above the slot's ground point the ring is centred, so it reads
/// as marking the wagon's roof rather than the rail under it.
const double slotTelegraphHeightAboveGround = 62; // 80 x 0.78

/// RemoverNo: the node is about to shake loose and fall.
const Color removerNoTelegraphColor = Color(0xFFFF7A3D);

/// InserirNo: something is arriving at the head of the line.
const Color inserirNoTelegraphColor = Color(0xFFFFC24A);
// --- Mudança 2: the shove, made to read as a shove -------------------------
//
// The playtest complaint was that InserirNo looked like a hard cut: the
// player was simply *somewhere else* on the next frame. Four things fix
// that, and all four are visual only — none of them touches the relabel,
// the slot contents, the collider or the calibrated scales.
//   1. a longer, eased tween (this duration + `GameCurves.impactOut`);
//   2. a squash on the frame the player settles;
//   3. dust at the landing point;
//   4. a screen shake on the frame the new wagon enters slot 0.

/// Duration of the tween that carries the player to the new position of
/// the content they were standing on.
///
/// Módulo 14 used 0.28s on a plain ease-out, which is inside the range a
/// viewer reads as "teleport with a smear". Mudança 2 asks for 0.35-0.5s;
/// 0.42s sits in the middle of that window — long enough for the eye to
/// track the travel, short enough that control comes back before the
/// player needs it for the next hole.
const double empurraoPlayerTweenDuration = playerShoveTweenDuration;

/// Vertical squash applied for the two or three frames the player lands on
/// the new slot: 0.87 is a 13% compression, inside Mudança 2's 10-15%.
/// Width counter-scales as 1/sy through the existing squash machinery, so
/// this is the same spring-back the jump landing already uses — not a
/// second, parallel deformation system.
const double empurraoLandSquashFactor = playerShoveLandSquashFactor;

/// How long that squash takes to spring back. ~2.5 frames at 60fps, which
/// is the "2-3 frames" the brief asks for expressed as the duration the
/// squash system actually consumes.
const double empurraoLandSquashDuration = playerShoveLandSquashDuration;

// ---------------------------------------------------------------------------
// Atmosfera da caverna (`fx/cave_atmosphere.dart`). Visual only, like every
// block above.
// ---------------------------------------------------------------------------

/// One lantern painted into a backdrop layer: its flame's centre in the
/// layer image (native px) and the glow's on-screen diameter.
class PaintedLantern {
  const PaintedLantern(this.x, this.y, this.diameter);
  final double x;
  final double y;
  final double diameter;
}

/// One depth of drifting particles: how far away it is (its parallax
/// factor and size), and how much of it there is.
class MoteDepth {
  const MoteDepth({
    required this.parallaxFactor,
    required this.priority,
    required this.emberCount,
    required this.ashCount,
    required this.minRadius,
    required this.maxRadius,
    required this.opacity,
    required this.speed,
    this.blur = 0,
  });

  /// Share of the camera's movement the particles follow — see
  /// `ParallaxLayer`. 1 = the gameplay plane, above 1 = in front of it.
  final double parallaxFactor;
  final int priority;
  final int emberCount;
  final int ashCount;
  final double minRadius;
  final double maxRadius;
  final double opacity;

  /// Rise speed of the embers, world px/s; ash falls at a third of it.
  final double speed;

  /// Gaussian blur sigma, as a fraction of the radius: near particles are
  /// out of focus.
  final double blur;
}

// --- Render order -----------------------------------------------------------

/// Painted-lantern glows of `layer-far`: right after the layer, so the
/// haze and `layer-mid` in front of it cover them like the lanterns.
const int fxPriorityFarLanternGlow = -89;

/// The haze sits between `layer-far` (-90) and `layer-mid` (-80).
const int fxPriorityDepthHaze = -85;

/// Far embers/ash: just in front of `layer-mid`.
const int fxPriorityMotesFar = -78;

/// Painted-lantern glows of `layer-mid`.
const int fxPriorityMidLanternGlow = -75;

/// The lava's light on the backdrop: over every backdrop layer and glow,
/// under everything on the track.
const int fxPriorityLavaUplight = -60;

/// Embers/ash on the gameplay plane: behind the lava (-5), so they come
/// out of it, and behind the dock, rail and wagons.
const int fxPriorityMotesMid = -6;

// --- Haze ---------------------------------------------------------------------

/// Sampled from layer-mid's shadowed stone, a little lifted.
const Color depthHazeColor = Color(0xFF3B2558);

/// Opacity at the bottom of the band; it fades to zero at its top.
const double depthHazeOpacity = 0.55;

/// World y where the haze starts — around the top of the arches, so the
/// upper cave stays crisp and the depth reads lower down.
const double depthHazeTopY = 360;

/// Drifting wisps over the gradient.
const int depthHazeWispCount = 6;
const double depthHazeWispWidth = 520;
const double depthHazeWispOpacity = 0.22;
const double depthHazeWispSpeed = 7;

/// Between far (0.25) and mid (0.55).
const double depthHazeParallax = 0.4;

// --- Lava light ---------------------------------------------------------------

/// The lava's light, in both its uses.
const Color lavaLightColor = Color(0xFFFF6A28);

/// On the backdrop: how high it reaches above the lava surface, its
/// opacity at the surface, and how much it breathes.
const double lavaUplightHeight = 380;
const double lavaUplightOpacity = 0.2;
const double lavaUplightFlicker = 0.12;

/// The lava surface, measured from `lava.bottomY`: the top of the opaque
/// body in `lava-floor.png` (116 native px per frame at 0.8, the upper
/// ~40% of which is glow).
const double lavaSurfaceAboveBottom = 60;

/// On the wagons: ground y with no lava light (slot 4, the highest, is at
/// 575) and with full light (slots 2 and 6, the lowest, are at 815/820).
const double wagonLavaLightZeroY = 560;
const double wagonLavaLightFullY = 830;

/// >1 keeps the mid-height carts dim, so the two low ones stand out.
const double wagonLavaLightExponent = 1.4;
const double wagonLavaLightMaxOpacity = 0.5;

/// Share of the art's height, from its bottom, the gradient covers.
const double wagonLavaLightCoverage = 0.5;
const double wagonLavaLightFlicker = 0.12;

// --- Heat shimmer -------------------------------------------------------------

/// Applied to `layer-far` and `layer-mid` (`HeatWarp`): strongest at the
/// lava surface, gone [heatWarpHeight] px above it.
const double heatWarpHeight = 190;
const double heatWarpAmplitude = 1.6;

// --- Painted lanterns -----------------------------------------------------------

/// Flame centres of the lanterns painted into the backdrop layers (px of
/// the delivered art, before [backdropSupersample]), measured as the
/// centroid of the hot yellow core
/// (`python -I tools/linked_list/process_new_assets.py --only lanterns`).
/// Diameters are the glow's world size: lantern cages ~28px native, wall
/// niches ~10px.
const List<PaintedLantern> layerFarLanterns = [
  PaintedLantern(1396, 121, 70),
  PaintedLantern(164, 188, 100),
  PaintedLantern(1987, 241, 100),
];
/// layer-mid novo (2124x740): as cinco lanternas penduradas. A janela
/// acesa da torre do meio e as rachaduras de lava passam no critério de
/// cor mas não são lanternas.
const List<PaintedLantern> layerMidLanterns = [
  PaintedLantern(315, 175, 120),
  PaintedLantern(907, 233, 120),
  PaintedLantern(781, 296, 120),
  PaintedLantern(1429, 230, 110),
  PaintedLantern(1920, 184, 120),
];

/// Far lanterns sit behind the haze, so they glow dimmer.
const double paintedLanternOpacityFar = 0.32;
const double paintedLanternOpacityMid = 0.42;

/// Relative flicker of the glow's opacity.
const double paintedLanternFlicker = 0.22;

// --- Embers and ash -------------------------------------------------------------

const Color moteEmberColor = Color(0xFFFF5A1E);
const Color moteEmberCoreColor = Color(0xFFFFC27A);
const Color moteAshColor = Color(0xFF9A8FA8);

/// Three depths: tiny and dim behind the arches, small on the track, big,
/// soft and few in front of the camera.
const MoteDepth moteDepthFar = MoteDepth(
  parallaxFactor: 0.5,
  priority: fxPriorityMotesFar,
  emberCount: 40,
  ashCount: 24,
  minRadius: 0.8,
  maxRadius: 1.5,
  opacity: 0.55,
  speed: 22,
);
const MoteDepth moteDepthMid = MoteDepth(
  parallaxFactor: 1,
  priority: fxPriorityMotesMid,
  emberCount: 26,
  ashCount: 12,
  minRadius: 1.4,
  maxRadius: 2.4,
  opacity: 0.8,
  speed: 38,
);
const MoteDepth moteDepthNear = MoteDepth(
  parallaxFactor: 1.25,
  priority: fxPriorityForeground,
  emberCount: 8,
  ashCount: 5,
  minRadius: 3,
  maxRadius: 5,
  opacity: 0.5,
  speed: 60,
  blur: 0.6,
);

// --- Wagon landing --------------------------------------------------------------

/// [Vagao.landingImpact] tuning: the dip at full impact, and the sideways
/// swing for a landing at the cart's very edge on the longest hanger.
const double wagonLandingBounceMax = 3.5;
const double wagonLandingSwayMax = 6;

/// Pendulum period per sqrt(world px) of hanger: ~1.3s on the 420px chains
/// of the low carts, ~0.85s on the 180px of the highest.
const double wagonLandingSwayPeriodPerSqrtPx = 0.064;

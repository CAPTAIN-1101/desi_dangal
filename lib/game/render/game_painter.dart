import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:desi_dangal/data/fighters.dart';
import 'package:desi_dangal/data/stages.dart';
import 'package:desi_dangal/game/engine/engine.dart';
import 'package:desi_dangal/game/render/effects_painter.dart';
import 'package:desi_dangal/game/render/fighter_painter.dart';
import 'package:desi_dangal/game/render/lighting/glow.dart';
import 'package:desi_dangal/game/render/lighting/stage_lighting.dart';
import 'package:desi_dangal/game/render/stage_painter.dart';
import 'package:desi_dangal/shared/models/graphics_quality.dart';

/// Main fight-scene painter for DESI DANGAL.
///
/// The widget sizes this painter to the arena aspect (960x540 logical);
/// [paint] scales the canvas to fit [size] while preserving aspect, so
/// all sub-painters work in logical arena coordinates. Pass a
/// [Listenable] (e.g. a frame `ValueNotifier`/`Animation`) as [repaint]
/// so it redraws every tick.
class GamePainter extends CustomPainter {
  final MatchEngine engine;
  final int frame;

  /// Stage to draw behind the fighters. Defaults to the engine's stage;
  /// pass explicitly only to override it.
  final StageDef stage;

  /// High adds soft cast shadows, HDR glow and an exposure flash.
  final GraphicsQuality quality;

  GamePainter({
    required this.engine,
    required this.frame,
    required Listenable repaint,
    StageDef? stage,
    this.quality = GraphicsQuality.high,
  })  : stage = stage ?? engine.stage,
        super(repaint: repaint);

  // Banner pop-in tracking: remember when the banner text last changed.
  static String _lastBanner = '';
  static int _bannerStartFrame = 0;

  double _hash(int n) {
    final double v = math.sin(n * 127.1 + 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // Fill the screen with the 960x540 arena. On screens wider than 16:9
    // (phones in landscape) fit the width and trim the arena's top (sky)
    // and a little of its bottom (floor), up to [_maxCrop] units so
    // fighters stay in view; anything wider than that gets thin side bars.
    // Screens taller than 16:9 show the whole arena letterboxed.
    const double maxCrop = 140;
    final double visibleH = (960 * size.height / size.width)
        .clamp(540 - maxCrop, 540)
        .toDouble();
    final double scale = math.min(size.width / 960, size.height / visibleH);
    final double crop = 540 - visibleH;
    final double cropTop = crop - math.min(crop * 0.4, 40);
    final double dx = (size.width - 960 * scale) / 2;
    final double dy = (size.height - visibleH * scale) / 2 - cropTop * scale;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(dx, dy);
    canvas.scale(scale);
    canvas.clipRect(const Rect.fromLTWH(0, 0, 960, 540));

    // Screen shake: deterministic pseudo-random offset from the frame.
    final double shake = engine.shake.toDouble();
    if (shake > 0.05) {
      final double sx = (_hash(frame * 2) - 0.5) * 2 * shake;
      final double sy = (_hash(frame * 2 + 1) - 0.5) * 2 * shake;
      canvas.translate(sx, sy);
    }

    paintStage(
      canvas,
      const Size(960, 540),
      stage,
      frame,
    );

    // Fighters: whoever is knocked down / in hitstun goes behind;
    // otherwise p2 first so p1 reads in front.
    final FighterEntity p1 = engine.p1;
    final FighterEntity p2 = engine.p2;
    final bool p1Behind = p1.state == FighterState.knockdown ||
        p1.state == FighterState.ko ||
        p2.state == FighterState.superMove;
    final StageLighting lighting = lightingFor(stage);
    final bool high = quality == GraphicsQuality.high;
    if (p1Behind) {
      paintFighter(canvas, p1, frame, lighting: lighting, softShadows: high);
      paintFighter(canvas, p2, frame, lighting: lighting, softShadows: high);
    } else {
      paintFighter(canvas, p2, frame, lighting: lighting, softShadows: high);
      paintFighter(canvas, p1, frame, lighting: lighting, softShadows: high);
    }

    for (final Projectile proj in engine.projectiles) {
      paintProjectile(canvas, proj, frame);
    }
    paintParticles(canvas, engine.particles);

    // Super flash: strong hit-stop right after a super connects/fires.
    final double flash = engine.hitStopFrames > 2
        ? (0.10 + engine.hitStopFrames * 0.035).clamp(0.0, 0.42).toDouble()
        : 0.0;
    if (high) {
      // HDR: bright sources bloom; the flash is an exposure flash.
      paintGlow(
        canvas,
        const Rect.fromLTWH(0, 0, 960, 540),
        <GlowSpot>[...stageGlowSpots(stage, frame), ...engineGlowSpots(engine)],
        flash: flash,
      );
    } else if (flash > 0) {
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 960, 540),
        Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: flash),
      );
    }

    // Round banner during intro / round end / match end.
    if (engine.phase != MatchPhase.fight && engine.bannerText.isNotEmpty) {
      if (engine.bannerText != _lastBanner) {
        _lastBanner = engine.bannerText;
        _bannerStartFrame = frame;
      }
      final double progress =
          ((frame - _bannerStartFrame) / 16).clamp(0.0, 1.0).toDouble();
      paintBanner(
        canvas,
        const Size(960, 540),
        engine.bannerText,
        progress,
      );
    } else {
      _lastBanner = '';
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) => true;
}

/// Idle fighter preview for character select: draws [def] centred and
/// scaled to fit, with a soft accent disc behind. Animate by rebuilding
/// with an increasing [frame] (or wrap in a repaint listenable upstream).
class FighterPreviewPainter extends CustomPainter {
  final FighterDef def;
  final int frame;

  const FighterPreviewPainter({required this.def, required this.frame});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // Backdrop disc in the fighter's accent colour.
    final Offset center = Offset(size.width / 2, size.height * 0.52);
    final double discR = math.min(size.width, size.height) * 0.46;
    canvas.drawCircle(
      center,
      discR,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            Color(def.accentColor).withValues(alpha: 0.34),
            Color(def.accentColor).withValues(alpha: 0.05),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: discR)),
    );
    canvas.drawCircle(
      center,
      discR,
      Paint()
        ..color = Color(def.accentColor).withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // Idle fighter: logical height ~185 incl. accessory, feet at y=460.
    final FighterEntity preview = FighterEntity(def: def, x: 480, facing: 1);
    preview.y = 460;
    final double scale = math.min(size.width / 210, size.height / 205);
    canvas.save();
    canvas.translate(size.width / 2 - 480 * scale,
        size.height * 0.94 - 460 * scale);
    canvas.scale(scale);
    paintFighter(
      canvas,
      preview,
      frame,
      yaw: math.sin(frame * 0.04) * 0.38,
      lighting: StageLighting.studio,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant FighterPreviewPainter oldDelegate) =>
      oldDelegate.def != def || oldDelegate.frame != frame;
}

/// Scaled stage thumbnail for stage select.
class StagePreviewPainter extends CustomPainter {
  final StageDef stage;
  final int frame;

  const StagePreviewPainter({required this.stage, required this.frame});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    // Uniform cover-fit of the 960x540 stage into the thumbnail.
    final double scale = math.max(size.width / 960, size.height / 540);
    canvas.translate(
        (size.width - 960 * scale) / 2, (size.height - 540 * scale) / 2);
    canvas.scale(scale);
    paintStage(canvas, const Size(960, 540), stage, frame);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant StagePreviewPainter oldDelegate) =>
      oldDelegate.stage != stage || oldDelegate.frame != frame;
}

import "dart:math" as math;
import "dart:ui" as ui;

import "package:desi_dangal/game/engine/engine.dart";
import "package:desi_dangal/game/render/lighting/shading.dart";
import "package:flutter/painting.dart";

/// A bright light source that blooms (HDR glow), in arena coordinates.
class GlowSpot {
  const GlowSpot(this.center, this.radius, this.color, this.intensity);

  final Offset center;
  final double radius;
  final Color color;

  /// Linear brightness; can exceed 1 (brighter than white).
  final double intensity;
}

/// Glow never covers more than this, so fighters stay readable even with
/// many bright sources at once.
const double kMaxGlowAlpha = 0.85;

/// How strongly a source of linear [intensity] glows (filmic, capped).
double glowAlpha(double intensity) => filmic(intensity) * kMaxGlowAlpha;

/// Blooms [spots] onto [canvas] in two blurred layers (tight core + wide
/// halo). Screen blending gives a soft shoulder instead of clipping to
/// white. [flash] adds a brief whole-frame exposure flash (super hits).
void paintGlow(Canvas canvas, Rect bounds, List<GlowSpot> spots, {double flash = 0}) {
  if (spots.isNotEmpty) {
    _glowLayer(canvas, bounds, spots, blur: 6, radiusScale: 0.45, alphaScale: 1.0);
    _glowLayer(canvas, bounds, spots, blur: 18, radiusScale: 1.0, alphaScale: 0.6);
  }
  if (flash > 0) {
    canvas.drawRect(
      bounds,
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: math.min(flash, 0.42))
        ..blendMode = BlendMode.screen,
    );
  }
}

void _glowLayer(
  Canvas canvas,
  Rect bounds,
  List<GlowSpot> spots, {
  required double blur,
  required double radiusScale,
  required double alphaScale,
}) {
  canvas.saveLayer(
    bounds,
    Paint()
      ..blendMode = BlendMode.screen
      ..imageFilter = ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
  );
  for (final GlowSpot g in spots) {
    final double a = glowAlpha(g.intensity) * alphaScale;
    if (a < 0.01) continue;
    canvas.drawCircle(g.center, g.radius * radiusScale, Paint()..color = g.color.withValues(alpha: a));
  }
  canvas.restore();
}

/// Glowing things the match itself produces: projectiles, hit sparks and
/// auras, and fighters performing a super.
List<GlowSpot> engineGlowSpots(MatchEngine engine) {
  final List<GlowSpot> spots = <GlowSpot>[];
  for (final Projectile p in engine.projectiles) {
    spots.add(GlowSpot(Offset(p.x, p.y), 26, Color(p.color), 2.0));
  }
  for (final GameParticle p in engine.particles) {
    switch (p.kind) {
      case ParticleKind.spark:
      case ParticleKind.aura:
      case ParticleKind.ring:
      case ParticleKind.star:
        final double life = p.maxLife <= 0 ? 0 : p.life / p.maxLife;
        spots.add(GlowSpot(Offset(p.x, p.y), p.size * 2, Color(p.color), 1.5 * life));
      case ParticleKind.dust:
      case ParticleKind.shield:
        break;
    }
  }
  for (final FighterEntity f in <FighterEntity>[engine.p1, engine.p2]) {
    if (f.state == FighterState.superMove) {
      spots.add(GlowSpot(Offset(f.x, f.y - 90), 70, Color(f.def.accentColor), 1.8));
    }
  }
  return spots;
}

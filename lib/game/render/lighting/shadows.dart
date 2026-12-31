import "dart:math" as math;
import "dart:ui" as ui;

import "package:desi_dangal/game/render/lighting/shading.dart";
import "package:desi_dangal/game/render/lighting/stage_lighting.dart";
import "package:desi_dangal/game/render/lighting/vec3.dart";
import "package:flutter/painting.dart";

/// One body segment for shadow casting, in arena coordinates
/// (`a == b` makes a ball, e.g. the head).
class ShadowCapsule {
  const ShadowCapsule(this.a, this.b, this.radius);

  final Offset a;
  final Offset b;
  final double radius;
}

const Color _shadowColor = Color(0xFF0A0810);

/// Where point [p] (arena coordinates, y down) lands on the ground line
/// [groundY] when lit from [lightDir] (x right, y up, z toward the viewer).
/// Points on or below the ground cast onto themselves.
Offset projectToGround(Offset p, double groundY, Vec3 lightDir) {
  final double h = groundY - p.dy;
  if (h <= 0) return Offset(p.dx, groundY);
  final Vec3 l = lightDir.normalized();
  final double ly = math.max(l.y, 0.25); // keep low suns sane
  final double dx = (-l.x / ly * h).clamp(-1.4 * h, 1.4 * h).toDouble();
  // The floor behind the fighters is a thin strip, so a light in front can
  // push a shadow back only a little before it would climb the backdrop.
  final double dy = math.max(-(l.z / ly) * h * 0.18, -8.0);
  return Offset(p.dx + dx, groundY + dy);
}

/// Shadow blur grows with the caster's height above the ground: sharp at
/// the feet, soft further away (contact hardening).
double shadowBlurSigma(double height, double softness) => (1.2 + 0.045 * height) * softness;

/// Soft cast shadows of [capsules], one per key light of [lighting], each
/// as dark as that light's share of the total key intensity.
void paintCastShadows(
  Canvas canvas,
  List<ShadowCapsule> capsules,
  double groundY,
  StageLighting lighting,
) {
  if (capsules.isEmpty) return;
  final List<Light> keys = lighting.rig.keys;
  final double total = keys.fold(0.0, (double t, Light k) => t + k.intensity);
  if (total <= 0) return;

  for (final Light key in keys) {
    final double opacity =
        (lighting.shadowOpacity * key.intensity / total).clamp(0.0, 1.0).toDouble();
    if (opacity < 0.01) continue;
    // One layer per light: overlapping limbs merge instead of double-darkening.
    canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, opacity));
    for (final ShadowCapsule c in capsules) {
      final Offset a = projectToGround(c.a, groundY, key.dir);
      final Offset b = projectToGround(c.b, groundY, key.dir);
      final double height = math.max(0.0, groundY - (c.a.dy + c.b.dy) / 2);
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = _shadowColor
          ..strokeWidth = c.radius * 2 * 0.55
          ..strokeCap = StrokeCap.round
          ..maskFilter = ui.MaskFilter.blur(
            BlurStyle.normal,
            shadowBlurSigma(height, lighting.shadowSoftness),
          ),
      );
    }
    canvas.restore();
  }
}

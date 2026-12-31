import "dart:math" as math;

import "package:desi_dangal/game/render/lighting/surface_material.dart";
import "package:desi_dangal/game/render/lighting/vec3.dart";
import "package:flutter/painting.dart";

/// ACES filmic tone curve (Narkowicz fit), divided by its ceiling (2.51/2.43)
/// so it rises toward 1 without ever flattening: maps linear light (can be
/// > 1) into 0..1 with a soft shoulder instead of clipping.
double filmic(double x) {
  if (x <= 0) return 0;
  final double v = x * (2.51 * x + 0.03) / (x * (2.43 * x + 0.59) + 0.14);
  return (v * (2.43 / 2.51)).clamp(0.0, 1.0).toDouble();
}

/// A directional light. [dir] points from the surface toward the light.
class Light {
  const Light(this.dir, this.color, this.intensity);

  final Vec3 dir;
  final Color color;
  final double intensity;
}

/// All the light falling on a scene.
class LightRig {
  const LightRig({
    required this.keys,
    required this.rim,
    required this.ambientSky,
    required this.ambientGround,
    this.ambientIntensity = 0.5,
    this.wetness = 0,
    this.exposure = 1,
  });

  final List<Light> keys;
  final Light rim;
  final Color ambientSky;
  final Color ambientGround;
  final double ambientIntensity;

  /// 0..1: wet surfaces are glossier (lower roughness).
  final double wetness;
  final double exposure;

  /// The key light with the highest intensity.
  Light get strongestKey =>
      keys.reduce((Light a, Light b) => b.intensity > a.intensity ? b : a);
}

// Light passing through skin picks up this warm tint.
const Color _scatterTint = Color(0xFFC0442C);

class _Rgb {
  const _Rgb(this.r, this.g, this.b);
  final double r;
  final double g;
  final double b;

  _Rgb operator +(_Rgb o) => _Rgb(r + o.r, g + o.g, b + o.b);
  _Rgb operator *(_Rgb o) => _Rgb(r * o.r, g * o.g, b * o.b);
  _Rgb scale(double s) => _Rgb(r * s, g * s, b * s);
}

double _toLinear(double c) => math.pow(c, 2.2).toDouble();
double _toSrgb(double c) => math.pow(c.clamp(0.0, 1.0), 1 / 2.2).toDouble();

_Rgb _lin(Color c) => _Rgb(_toLinear(c.r), _toLinear(c.g), _toLinear(c.b));

_Rgb _mix(_Rgb a, _Rgb b, double t) =>
    _Rgb(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t);

/// Lit display colour of a surface with base colour [albedo] and [normal]
/// (x right, y up, z toward the viewer) under [rig]. Alpha is kept.
Color shade(Color albedo, SurfaceMaterial m, Vec3 normal, LightRig rig) {
  const Vec3 view = Vec3(0, 0, 1);
  final Vec3 n = normal.normalized();
  final _Rgb a = _lin(albedo);
  final double rough =
      (m.roughness * (1 - 0.4 * rig.wetness)).clamp(0.02, 1.0).toDouble();
  // Softly capped toward 128: our lights are broad (sun, floodlights, lamps),
  // and a pin-sharp highlight would blow out to white and lose a metal's
  // colour. Smoother still always means sharper.
  final double rawShin =
      (2 / math.max(math.pow(rough, 4).toDouble(), 1e-4) - 2).clamp(1.0, 2048.0).toDouble();
  final double shin = rawShin * 128 / (rawShin + 128);
  final _Rgb f0 = _mix(const _Rgb(0.04, 0.04, 0.04), a, m.metallic);
  final double dielectric = 1 - m.metallic;

  _Rgb sum = _mix(_lin(rig.ambientGround), _lin(rig.ambientSky), n.y * 0.5 + 0.5)
      .scale(rig.ambientIntensity * dielectric) *
      a;

  for (final Light light in rig.keys) {
    final Vec3 l = light.dir.normalized();
    final _Rgb c = _lin(light.color).scale(light.intensity);
    final double ndl = n.dot(l);
    final double wrap = m.subsurface * 0.5;
    final double diff = math.max(0.0, (ndl + wrap) / (1 + wrap));
    final double scatter = m.subsurface * math.max(0.0, diff - math.max(ndl, 0.0));
    final Vec3 h = (l + view).normalized();
    final double ndh = math.max(0.0, n.dot(h));
    final double vdh = math.max(0.0, view.dot(h));
    final double fres = math.pow(1 - vdh, 5).toDouble();
    final _Rgb f = f0 + const _Rgb(1, 1, 1).scale(fres) + f0.scale(-fres);
    final double specD =
        (shin + 8) / (8 * math.pi) * math.pow(ndh, shin).toDouble() * math.max(ndl, 0.0);
    final double sheen =
        m.sheen * math.pow(1 - math.max(n.z, 0.0), 3).toDouble() * math.max(0.0, ndl + 0.5);

    final _Rgb lit = a.scale(diff * dielectric) +
        (_lin(_scatterTint) * a).scale(scatter) +
        f.scale(specD) +
        const _Rgb(1, 1, 1).scale(sheen);
    sum = sum + c * lit;
  }

  final Vec3 lr = rig.rim.dir.normalized();
  final double rimTerm = math.pow(1 - math.max(n.z, 0.0), 3).toDouble() *
      math.max(0.0, n.x * lr.x + n.y * lr.y);
  sum = sum + _lin(rig.rim.color).scale(rig.rim.intensity * rimTerm);

  return Color.from(
    alpha: albedo.a,
    red: _toSrgb(filmic(sum.r * rig.exposure)),
    green: _toSrgb(filmic(sum.g * rig.exposure)),
    blue: _toSrgb(filmic(sum.b * rig.exposure)),
  );
}

/// Gradient colours across a cylinder-like part (limb, torso), from the edge
/// [across] points at (screen space, y down; t = +1) to the opposite edge.
List<Color> cylinderStops(
  Color albedo,
  SurfaceMaterial m,
  LightRig rig,
  Offset across, {
  int samples = 5,
}) {
  final double len = across.distance;
  final Offset u = len < 1e-9 ? const Offset(1, 0) : across / len;
  return List<Color>.generate(samples, (int i) {
    final double t = samples == 1 ? 0 : 1 - 2 * i / (samples - 1);
    final double z = math.sqrt(math.max(0.0, 1 - t * t));
    return shade(albedo, m, Vec3(u.dx * t, -u.dy * t, z), rig);
  });
}

/// Gradient colours for a rounded part (head, joint), from its brightest
/// point to the silhouette on the side away from the light.
List<Color> ovalStops(Color albedo, SurfaceMaterial m, LightRig rig, {int samples = 5}) {
  final Vec3 l = rig.strongestKey.dir.normalized();
  final Vec3 peak = (l + const Vec3(0, 0, 1)).normalized();
  final Vec3 edge = Vec3(-l.x, -l.y, 0).normalized();
  return List<Color>.generate(samples, (int i) {
    final double t = samples == 1 ? 0 : i / (samples - 1);
    return shade(albedo, m, _slerp(peak, edge, t), rig);
  });
}

/// Where the highlight sits inside a rounded part, as a gradient centre.
Alignment ovalHighlight(LightRig rig) {
  final Vec3 l = rig.strongestKey.dir.normalized();
  return Alignment(l.x * 0.5, -l.y * 0.5);
}

Vec3 _slerp(Vec3 a, Vec3 b, double t) {
  final double d = a.dot(b).clamp(-1.0, 1.0).toDouble();
  final double theta = math.acos(d);
  if (theta < 1e-5) return a;
  final double s = math.sin(theta);
  final double wa = math.sin((1 - t) * theta) / s;
  final double wb = math.sin(t * theta) / s;
  return (a * wa + b * wb).normalized();
}

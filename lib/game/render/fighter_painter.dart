import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:desi_dangal/data/fighters.dart';
import 'package:desi_dangal/game/engine/engine.dart';

/// Volumetric 3D-shaded fighter painter for DESI DANGAL.
///
/// Draws a ~150px tall stylized 3D fighter standing with feet at (`f.x`, `f.y`)
/// in logical arena coordinates (960x540, ground y=460). Local IK poses are
/// lifted into 3D space, rotated by optional [yaw], perspective-projected, and
/// depth-sorted, then shaded with a consistent key/rim/bounce lighting rig
/// using tapered 3D capsules, radial-lit spheres, bevels, cast shadows, and
/// ambient occlusion. Zero external assets or dependencies.

const double _groundY = 460;
const double _fov = 520;
const double _pivotY = -88;
const Color _shadowTint = Color(0xFF1A1328);
const Color _warmLight = Color(0xFFFFF8E8);
const Color _coolRim = Color(0xFFD6EEFF);

Color _c(int argb) => Color(argb);

Color _darken(Color c, double f) =>
    Color.lerp(c, _shadowTint, f.clamp(0.0, 1.0).toDouble())!;

Color _lighten(Color c, double f) =>
    Color.lerp(c, _warmLight, f.clamp(0.0, 1.0).toDouble())!;

Color _rim(Color c, [double f = 0.55]) =>
    Color.lerp(c, _coolRim, f.clamp(0.0, 1.0).toDouble())!;

Color _outlineOf(Color c) => _darken(c, 0.72).withValues(alpha: 0.78);

double _clamp01(double v) => v.isNaN ? 0 : v.clamp(0.0, 1.0).toDouble();

double _lerp(double a, double b, double t) => a + (b - a) * t;

Offset _lerpO(Offset a, Offset b, double t) =>
    Offset(_lerp(a.dx, b.dx, t), _lerp(a.dy, b.dy, t));

double _easeOut(double t) => 1 - math.pow(1 - _clamp01(t), 3).toDouble();

/// Attack extension curve: snap out, hold, recover.
double _attackCurve(int stateFrames, int totalFrames) {
  final double p = _clamp01(stateFrames / totalFrames);
  if (p < 0.28) return _easeOut(p / 0.28);
  if (p < 0.55) return 1;
  final double q = (p - 0.55) / 0.45;
  return 1 - (q * q * (3 - 2 * q));
}

// ---------------------------------------------------------------------------
// Minimal 3D math & camera projection
// ---------------------------------------------------------------------------

class _V3 {
  final double x;
  final double y;
  final double z;
  const _V3(this.x, this.y, this.z);

  _V3 operator +(_V3 o) => _V3(x + o.x, y + o.y, z + o.z);
  _V3 operator -(_V3 o) => _V3(x - o.x, y - o.y, z - o.z);
  _V3 operator *(double s) => _V3(x * s, y * s, z * s);
}

class _P2 {
  final Offset pos;
  final double z; // camera-space depth (+z = closer to viewer)
  final double s; // perspective scale factor
  const _P2(this.pos, this.z, this.s);
}

class _Cam {
  final double cosY;
  final double sinY;
  final double yaw;

  _Cam(this.yaw)
      : cosY = math.cos(yaw),
        sinY = math.sin(yaw);

  _P2 project(_V3 v) {
    final double rx = v.x * cosY + v.z * sinY;
    final double rz = -v.x * sinY + v.z * cosY;
    final double s = (_fov / math.max(180.0, _fov - rz)).clamp(0.68, 1.42);
    return _P2(
      Offset(rx * s, _pivotY + (v.y - _pivotY) * s),
      rz,
      s,
    );
  }

  /// Rotates a unit direction around Y (used for sphere surface features).
  _V3 rot(_V3 v) => _V3(
        v.x * cosY + v.z * sinY,
        v.y,
        -v.x * sinY + v.z * cosY,
      );
}

enum _Expr { normal, angry, grit, hurt, ko, happy, focused }

/// Computed skeleton in local space: origin at feet, +x = facing, y down.
class _Skeleton {
  Offset hip = const Offset(0, -80);
  Offset chest = const Offset(3, -118);
  Offset head = const Offset(6, -138);
  Offset nearHand = const Offset(30, -110);
  Offset farHand = const Offset(18, -98);
  Offset nearFoot = const Offset(20, 0);
  Offset farFoot = const Offset(-22, 0);
  double nearHandZ = 19;
  double farHandZ = -18;
  double nearFootZ = 12;
  double farFootZ = -12;
  double lean = 0.08;
  double headTilt = 0;
  double aura = 0; // 0..1 flame aura strength
  double orb = 0; // 0..1 charge orb size at hands
  double flash = 0; // 0..1 white hit flash
  bool shield = false;
  bool shieldHit = false;
  bool openHands = false;
  bool lying = false;
  bool speedLines = false;
  _Expr expr = _Expr.normal;
}

void paintFighter(
  Canvas canvas,
  FighterEntity f,
  int frame, {
  double yaw = 0.0,
}) {
  final FighterDef def = f.def;
  final double fx = f.x.toDouble();
  final double fy = f.y.toDouble();
  final double facing = f.facing >= 0 ? 1.0 : -1.0;
  final bool down =
      f.state == FighterState.knockdown || f.state == FighterState.ko;
  final _Skeleton s = _pose(f, frame);
  final _Cam cam = _Cam(down ? yaw * 0.25 : yaw);

  // Soft 3D ground shadow (feathered radial AO + tight core).
  final double heightAbove = (_groundY - fy).clamp(0.0, 320.0).toDouble();
  final double shadowScale =
      (1 - heightAbove / 440).clamp(0.32, 1.0).toDouble();
  final double shadowW = down ? 174.0 : 118.0 * shadowScale;
  final double shadowH = shadowW * 0.25;
  final Offset shadowCenter = Offset(fx + (down ? -facing * 6 : -3 * facing), _groundY + 6);
  canvas.drawOval(
    Rect.fromCenter(center: shadowCenter, width: shadowW * 1.28, height: shadowH * 1.35),
    Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          _shadowTint.withValues(alpha: 0.58 * shadowScale),
          _shadowTint.withValues(alpha: 0.24 * shadowScale),
          _shadowTint.withValues(alpha: 0.0),
        ],
        stops: const <double>[0.0, 0.56, 1.0],
      ).createShader(Rect.fromCenter(
          center: shadowCenter, width: shadowW * 1.28, height: shadowH * 1.35)),
  );
  // Crisp foot contact AO ovals when grounded.
  if (!down && heightAbove < 18) {
    final double aoA = (1 - heightAbove / 18) * 0.54;
    for (final _V3 foot in <_V3>[
      _V3(s.farFoot.dx, s.farFoot.dy, s.farFootZ),
      _V3(s.nearFoot.dx, s.nearFoot.dy, s.nearFootZ),
    ]) {
      if (foot.y > -6) {
        final _P2 fp = cam.project(foot);
        final Offset c = Offset(fx + facing * (fp.pos.dx + 4), _groundY + 5 + fp.z * 0.18);
        canvas.drawOval(
          Rect.fromCenter(center: c, width: 34 * fp.s, height: 10 * fp.s),
          Paint()
            ..shader = RadialGradient(
              colors: <Color>[
                _shadowTint.withValues(alpha: aoA),
                _shadowTint.withValues(alpha: 0.0),
              ],
            ).createShader(Rect.fromCenter(center: c, width: 34 * fp.s, height: 10 * fp.s)),
        );
      }
    }
  }

  canvas.save();
  canvas.translate(fx, fy);
  canvas.scale(facing, 1);

  if (s.flash > 0.02) {
    canvas.saveLayer(
      const Rect.fromLTWH(-130, -215, 260, 230),
      Paint(),
    );
    _drawBody(canvas, def, f, s, cam, frame);
    canvas.drawRect(
      const Rect.fromLTWH(-130, -215, 260, 230),
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: s.flash * 0.72)
        ..blendMode = BlendMode.srcIn,
    );
    canvas.restore();
  } else {
    _drawBody(canvas, def, f, s, cam, frame);
  }
  canvas.restore();
}

// ---------------------------------------------------------------------------
// Pose computation (2D IK preserved for exact gameplay parity + 3D depth)
// ---------------------------------------------------------------------------

_Skeleton _pose(FighterEntity f, int frame) {
  final _Skeleton s = _Skeleton();
  final int sf = f.stateFrames;
  final double bounce = math.sin(frame * 0.11) * 2.4;

  void setTorso(double hipX, double hipY, double lean, [double tilt = 0]) {
    s.hip = Offset(hipX, hipY);
    s.lean = lean;
    s.headTilt = tilt;
    s.chest = s.hip + Offset(math.sin(lean) * 40, -math.cos(lean) * 40);
    final double headLean = lean + tilt;
    s.head = s.chest + Offset(math.sin(headLean) * 24, -math.cos(headLean) * 24);
  }

  void guardHands(double bob) {
    s.nearHand = s.chest + Offset(29, 7 + bob);
    s.farHand = s.chest + Offset(18, 17 - bob);
  }

  switch (f.state) {
    case FighterState.idle:
      setTorso(0, -80 + bounce * 0.55, 0.09);
      guardHands(bounce);
      s.nearFoot = const Offset(20, 0);
      s.farFoot = const Offset(-22, 0);
      break;

    case FighterState.walk:
      final double ph = frame * 0.34;
      setTorso(0, -80 - math.cos(ph).abs() * 2.2, 0.14);
      guardHands(math.sin(ph) * 2.4);
      s.nearFoot = Offset(
          math.sin(ph) * 30, -math.max(0.0, math.sin(ph + 1.2)) * 13);
      s.farFoot = Offset(
          math.sin(ph + math.pi) * 30, -math.max(0.0, math.sin(ph + math.pi + 1.2)) * 13);
      break;

    case FighterState.crouch:
      setTorso(-2, -53, 0.34, -0.12);
      s.nearHand = s.chest + const Offset(27, 14);
      s.farHand = s.chest + const Offset(17, 24);
      s.nearFoot = const Offset(32, 0);
      s.farFoot = const Offset(-32, 0);
      s.expr = _Expr.focused;
      break;

    case FighterState.jump:
      final double p = _clamp01(sf / 42);
      final double tuck = math.sin(p * math.pi);
      setTorso(0, -82, 0.12);
      s.nearHand = s.chest + Offset(31, -22 + p * 16);
      s.farHand = s.chest + Offset(-27, -16 + p * 12);
      s.nearFoot = Offset(18, -8 - tuck * 28);
      s.farFoot = Offset(-15, -4 - tuck * 22);
      s.expr = _Expr.focused;
      break;

    case FighterState.punch:
      final double e = _attackCurve(sf, 15);
      setTorso(9 * e, -79, 0.09 + 0.30 * e, -0.06 * e);
      s.nearHand = _lerpO(s.chest + const Offset(29, 7),
          s.chest + const Offset(68, 0), e);
      s.nearHandZ = 19 + 14 * e;
      s.farHand = s.chest + const Offset(15, 15);
      s.nearFoot = Offset(20 + 10 * e, 0);
      s.farFoot = const Offset(-24, 0);
      s.expr = _Expr.grit;
      s.speedLines = e > 0.65;
      break;

    case FighterState.kick:
      final double e =
          _attackCurve(sf, f.currentMove == MoveKind.sweep ? 36 : 25);
      if (f.currentMove == MoveKind.sweep) {
        setTorso(4 * e, -52, 0.30 * e + 0.08, -0.06 * e);
        s.nearFoot = _lerpO(const Offset(24, 0), const Offset(84, -4), e);
        s.nearFootZ = 12 + 12 * e;
        s.farFoot = const Offset(-26, 0);
        s.nearHand = s.chest + const Offset(-24, 26);
        s.farHand = s.chest + const Offset(22, 4);
        s.expr = _Expr.grit;
        s.speedLines = e > 0.65;
        break;
      }
      setTorso(-3 * e, -79 + 3 * e, 0.08 - 0.30 * e, 0.08 * e);
      final Offset kickTarget =
          Offset(80, -92 - math.sin(e * math.pi) * 12);
      s.nearFoot = _lerpO(const Offset(20, 0), kickTarget, e);
      s.nearFootZ = 12 + 16 * e;
      s.farFoot = const Offset(-8, 0);
      s.nearHand = _lerpO(s.chest + const Offset(29, 7),
          s.chest + const Offset(-30, 16), e);
      s.farHand = s.chest + const Offset(24, 2);
      s.expr = _Expr.grit;
      s.speedLines = e > 0.65;
      break;

    case FighterState.grab:
      final double e = _attackCurve(sf, 34);
      setTorso(8 * e, -78, 0.10 + 0.26 * e, -0.05 * e);
      s.nearHand = _lerpO(s.chest + const Offset(29, 7),
          s.chest + const Offset(56, 6), e);
      s.farHand = _lerpO(s.chest + const Offset(18, 17),
          s.chest + const Offset(50, 22), e);
      s.nearFoot = Offset(20 + 16 * e, 0);
      s.farFoot = const Offset(-22, 0);
      s.openHands = true;
      s.expr = _Expr.angry;
      break;

    case FighterState.special:
      final bool rush = f.currentMove == MoveKind.specialRush;
      final double p = _clamp01(sf / 36);
      s.aura = 0.55;
      s.expr = _Expr.angry;
      if (rush) {
        final double e = _attackCurve(sf, 36);
        setTorso(12 * e, -76, 0.14 + 0.34 * e, -0.08 * e);
        s.nearHand = s.chest + Offset(34 + 26 * e, 10);
        s.nearHandZ = 19 + 14 * e;
        s.farHand = s.chest + const Offset(-16, 20);
        s.nearFoot = Offset(6 + 26 * e, -6 * math.sin(e * math.pi));
        s.farFoot = Offset(-30 + 18 * e, 0);
        s.speedLines = e > 0.4;
      } else {
        if (p < 0.58) {
          final double q = _easeOut(p / 0.58);
          setTorso(-2, -74 - q * 2, 0.20, 0.10);
          final Offset gather = s.chest + const Offset(26, 26);
          s.nearHand = _lerpO(s.chest + const Offset(29, 7), gather, q);
          s.farHand = _lerpO(
              s.chest + const Offset(18, 17), gather + const Offset(-4, 7), q);
          s.nearHandZ = 16;
          s.farHandZ = -8;
          s.orb = 0.25 + 0.75 * q;
        } else {
          final double q = _easeOut((p - 0.58) / 0.42);
          setTorso(7 * q, -78, 0.12 + 0.22 * q, -0.05);
          s.nearHand = _lerpO(s.chest + const Offset(26, 26),
              s.chest + const Offset(60, 8), q);
          s.farHand = _lerpO(s.chest + const Offset(22, 33),
              s.chest + const Offset(54, 18), q);
          s.nearHandZ = 18;
          s.farHandZ = -10;
          s.orb = 1.15 - 0.5 * q;
          s.speedLines = q > 0.5;
        }
        s.nearFoot = const Offset(24, 0);
        s.farFoot = const Offset(-26, 0);
      }
      break;

    case FighterState.superMove:
      final double p = _clamp01(sf / 56);
      final double rise = math.sin(math.min(1.0, p * 1.4) * math.pi * 0.5);
      setTorso(0, -80 - rise * 7 + math.sin(frame * 0.3) * 1.6,
          0.02, -0.22 * rise);
      final double wave = math.sin(frame * 0.32) * 5;
      s.nearHand = s.chest + Offset(36, -34 - 22 * rise + wave);
      s.farHand = s.chest + Offset(-36, -34 - 22 * rise - wave);
      s.nearFoot = Offset(24, -rise * 5);
      s.farFoot = Offset(-24, -rise * 5);
      s.aura = 0.45 + 0.55 * rise;
      s.orb = rise * 0.85;
      s.expr = _Expr.angry;
      break;

    case FighterState.block:
      setTorso(-1, -75 + bounce * 0.3, 0.20, -0.06);
      s.nearHand = s.chest + const Offset(25, 20);
      s.farHand = s.chest + const Offset(25, -4);
      s.nearFoot = const Offset(22, 0);
      s.farFoot = const Offset(-24, 0);
      s.shield = true;
      s.expr = _Expr.focused;
      break;

    case FighterState.blockstun:
      final double decay = math.max(0.0, 1 - sf / 14);
      final double shakeX = math.sin(sf * 2.4) * 2.4 * decay;
      setTorso(-5 * decay + shakeX, -74, 0.20 - 0.14 * decay, 0.05);
      s.nearHand = s.chest + const Offset(25, 20);
      s.farHand = s.chest + const Offset(25, -4);
      s.nearFoot = const Offset(22, 0);
      s.farFoot = const Offset(-26, 0);
      s.shield = true;
      s.shieldHit = true;
      s.expr = _Expr.grit;
      break;

    case FighterState.hitstun:
      final double decay = math.max(0.0, 1 - sf / 18);
      setTorso(-7 * decay, -78, 0.08 - 0.42 * decay, 0.30 * decay);
      s.nearHand = s.chest + Offset(6, -26 * decay + 6);
      s.farHand = s.chest + Offset(-30 * decay - 4, 8);
      s.nearFoot = const Offset(18, 0);
      s.farFoot = const Offset(-26, 0);
      s.flash = math.max(0.0, 1 - sf / 7);
      s.expr = _Expr.hurt;
      break;

    case FighterState.knockdown:
    case FighterState.ko:
      s.lying = true;
      final double settle =
          -math.sin(math.min(1.0, sf / 18) * math.pi) * 7;
      s.hip = Offset(-4, -17 + settle);
      s.chest = Offset(-44, -19 + settle);
      s.head = Offset(-70, -21 + settle);
      s.nearHand = Offset(-56, -3 + settle);
      s.farHand = Offset(-14, -34 + settle);
      s.nearFoot = const Offset(60, -6);
      s.farFoot = const Offset(50, -1);
      s.nearHandZ = 8;
      s.farHandZ = -8;
      s.nearFootZ = 8;
      s.farFootZ = -8;
      s.expr = f.state == FighterState.ko ? _Expr.ko : _Expr.hurt;
      break;

    case FighterState.win:
      final double hop = math.sin(frame * 0.16).abs();
      setTorso(0, -80 - hop * 13, -0.04, -0.10);
      final double wave = math.sin(frame * 0.3) * 6;
      s.nearHand = s.chest + Offset(34, -52 + wave);
      s.farHand = s.chest + Offset(-34, -52 - wave);
      s.nearFoot = Offset(18, -hop * 13);
      s.farFoot = Offset(-18, -hop * 13);
      s.expr = _Expr.happy;
      break;
  }
  return s;
}

// ---------------------------------------------------------------------------
// Core 3D rendering primitives
// ---------------------------------------------------------------------------

/// Shaded 3D sphere with offset key light, core shadow, bounce rim & specular.
void _sphere3D(
  Canvas canvas,
  Offset center,
  double r,
  Color base, {
  double spec = 0.42,
  double rim = 0.24,
  double shadow = 0.42,
  bool outline = true,
  double lightX = 0.34,
  double lightY = -0.38,
}) {
  if (r <= 0.3) return;
  final Rect rect = Rect.fromCircle(center: center, radius: r);
  canvas.drawCircle(
    center,
    r,
    Paint()
      ..shader = RadialGradient(
        center: Alignment(lightX, lightY),
        focal: Alignment(lightX * 0.85, lightY * 0.85),
        radius: 1.08,
        colors: <Color>[
          _lighten(base, spec),
          base,
          _darken(base, shadow),
          _darken(base, shadow * 0.55).withValues(alpha: 1.0),
        ],
        stops: const <double>[0.0, 0.46, 0.84, 1.0],
      ).createShader(rect),
  );
  // Subtle bounce rim on back-bottom crescent.
  if (rim > 0.02 && r > 3.5) {
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r * 0.88),
      math.pi * 0.62,
      math.pi * 0.72,
      false,
      Paint()
        ..color = _rim(base).withValues(alpha: rim)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, r * 0.12)
        ..strokeCap = StrokeCap.round,
    );
  }
  // Glossy specular pill.
  if (spec > 0.2 && r > 4.0) {
    canvas.save();
    canvas.translate(center.dx + lightX * r * 0.82, center.dy + lightY * r * 0.82);
    canvas.rotate(-0.55);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 0.52, height: r * 0.28),
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: (spec * 0.72).clamp(0.0, 0.55)),
    );
    canvas.restore();
  }
  if (outline) {
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = _outlineOf(base)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (r * 0.11).clamp(1.0, 1.8),
    );
  }
}

/// Tapered volumetric 3D capsule segment with cross-axial cylindrical shading.
void _capsule3D(
  Canvas canvas,
  Offset a,
  Offset b,
  double rA,
  double rB,
  Color base, {
  double spec = 0.28,
  double shadow = 0.40,
  bool outline = true,
  bool highlightLine = true,
}) {
  final Offset d = b - a;
  final double len = d.distance;
  if (len < 0.8) {
    _sphere3D(canvas, a, math.max(rA, rB), base, spec: spec, outline: outline);
    return;
  }
  final Offset u = d / len;
  // Choose normal oriented generally toward upper/front light (+x, -y).
  Offset n = Offset(-u.dy, u.dx);
  if (n.dx * 0.65 - n.dy * 0.75 < 0) n = -n;

  final Path path = Path()
    ..moveTo(a.dx + n.dx * rA, a.dy + n.dy * rA)
    ..lineTo(b.dx + n.dx * rB, b.dy + n.dy * rB)
    ..arcToPoint(
      b - n * rB,
      radius: Radius.circular(rB),
      clockwise: (n.dx * u.dy - n.dy * u.dx) < 0,
    )
    ..lineTo(a.dx - n.dx * rA, a.dy - n.dy * rA)
    ..arcToPoint(
      a + n * rA,
      radius: Radius.circular(rA),
      clockwise: (n.dx * u.dy - n.dy * u.dx) < 0,
    )
    ..close();

  final double rMid = (rA + rB) * 0.52;
  final Offset mid = (a + b) * 0.5;
  final Offset gStart = mid + n * (rMid * 1.05);
  final Offset gEnd = mid - n * (rMid * 1.05);

  canvas.drawPath(
    path,
    Paint()
      ..shader = ui.Gradient.linear(
        gStart,
        gEnd,
        <Color>[
          _lighten(base, spec + 0.12),
          _lighten(base, spec * 0.4),
          base,
          _darken(base, shadow),
          _rim(_darken(base, shadow * 0.48), 0.34),
        ],
        const <double>[0.0, 0.24, 0.5, 0.86, 1.0],
      ),
  );

  // Soft specular crest ridge along lit side.
  if (highlightLine && len > 8 && rMid > 3.5) {
    final Offset ha = a + n * (rA * 0.42) + u * (rA * 0.2);
    final Offset hb = b + n * (rB * 0.42) - u * (rB * 0.2);
    canvas.drawLine(
      ha,
      hb,
      Paint()
        ..color = _lighten(base, 0.72).withValues(alpha: 0.32)
        ..strokeWidth = math.max(1.2, rMid * 0.24)
        ..strokeCap = StrokeCap.round,
    );
  }

  if (outline) {
    canvas.drawPath(
      path,
      Paint()
        ..color = _outlineOf(base)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.45
        ..strokeJoin = StrokeJoin.round,
    );
  }
}

/// 2-bone IK solver in the fighter's local 2D plane.
Offset _ik(Offset root, Offset target, double l1, double l2, double bend) {
  Offset d = target - root;
  double dist = d.distance;
  final double maxDist = (l1 + l2) * 0.999;
  if (dist > maxDist) {
    d = d * (maxDist / dist);
    dist = maxDist;
  }
  if (dist < 1) return root + Offset(l1 * 0.7, l1 * 0.7);
  final double a = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist);
  final double h = math.sqrt(math.max(0.0, l1 * l1 - a * a));
  final Offset unit = d / dist;
  final Offset perp = Offset(-unit.dy, unit.dx) * bend;
  return root + unit * a + perp * h;
}

// ---------------------------------------------------------------------------
// Body assembly with 3D depth sorting
// ---------------------------------------------------------------------------

void _drawBody(
  Canvas canvas,
  FighterDef def,
  FighterEntity f,
  _Skeleton s,
  _Cam cam,
  int frame,
) {
  final Color primary = _c(def.primaryColor);
  final Color secondary = _c(def.secondaryColor);
  final Color skin = _c(def.skinColor);
  final Color accent = _c(def.accentColor);
  final double healthRatio =
      f.maxHealth > 0 ? _clamp01(f.health / f.maxHealth) : 1.0;

  if (s.aura > 0.02) {
    _drawAura(canvas, def, s, cam, frame);
  }

  // Build 3D joint positions.
  final double zSpan = s.lying ? 6.0 : 14.5;
  final _V3 chest3 = _V3(s.chest.dx, s.chest.dy, 0);
  final _V3 hip3 = _V3(s.hip.dx, s.hip.dy, 0);
  final _V3 head3 = _V3(s.head.dx, s.head.dy, 0);

  final _V3 nearShoulder3 = _V3(s.chest.dx + 4, s.chest.dy + 2, zSpan);
  final _V3 farShoulder3 = _V3(s.chest.dx - 4, s.chest.dy + 2, -zSpan);
  final _V3 nearHip3 = _V3(s.hip.dx + 3, s.hip.dy + 3, zSpan * 0.78);
  final _V3 farHip3 = _V3(s.hip.dx - 3, s.hip.dy + 3, -zSpan * 0.78);

  final _V3 nearFoot3 = _V3(s.nearFoot.dx, s.nearFoot.dy, s.nearFootZ);
  final _V3 farFoot3 = _V3(s.farFoot.dx, s.farFoot.dy, s.farFootZ);
  final _V3 nearHand3 = _V3(s.nearHand.dx, s.nearHand.dy, s.nearHandZ);
  final _V3 farHand3 = _V3(s.farHand.dx, s.farHand.dy, s.farHandZ);

  // Back-half of energy orb if behind front arm.
  final bool drawBackOrbFirst = s.orb > 0.02;
  if (drawBackOrbFirst) {
    _drawOrbBack(canvas, def, s, cam, frame);
  }

  // Depth-sort limbs relative to torso so 3D yaw turns cleanly.
  final List<_Part> parts = <_Part>[
    _Part(
      cam.project(farShoulder3).z - 2,
      () => _drawArm3D(canvas, farShoulder3, farHand3, _darken(primary, 0.14),
          _darken(skin, 0.08), s.openHands, cam, isFar: true),
    ),
    _Part(
      cam.project(farHip3).z - 3,
      () => _drawLeg3D(canvas, farHip3, farFoot3, _darken(secondary, 0.15),
          accent, s.lying, cam, isFar: true),
    ),
    if (def.accessory == Accessory.bat)
      _Part(
        cam.project(chest3 + const _V3(-12, 0, -13)).z,
        () => _batOnBack(canvas, s, accent, cam),
      ),
    _Part(
      cam.project(chest3).z,
      () => _drawTorso3D(canvas, def, s, chest3, hip3, nearShoulder3,
          farShoulder3, nearHip3, farHip3, cam, frame),
    ),
    _Part(
      cam.project(nearHip3).z + 2,
      () => _drawLeg3D(canvas, nearHip3, nearFoot3, secondary, accent,
          s.lying, cam, isFar: false),
    ),
    _Part(
      cam.project(head3).z + 3,
      () => _drawHead3D(canvas, def, s, head3, chest3, cam, frame, healthRatio),
    ),
    _Part(
      cam.project(nearShoulder3).z + 5,
      () => _drawArm3D(canvas, nearShoulder3, nearHand3, primary, skin,
          s.openHands, cam, isFar: false),
    ),
  ];

  parts.sort((_Part a, _Part b) => a.z.compareTo(b.z));
  for (final _Part p in parts) {
    p.draw();
  }

  if (def.accessory == Accessory.slipper) {
    _slipperInHand(canvas, nearHand3, accent, cam, frame);
  }
  if (s.shield) _drawShield3D(canvas, def, s, cam, frame);
  if (s.orb > 0.02) _drawOrbFront(canvas, def, s, cam, frame);
  if (s.speedLines) _drawSpeedLines(canvas, s, cam, frame);
  if (healthRatio < 0.38 && !s.lying && f.state != FighterState.win) {
    _drawSweat(canvas, head3, cam, frame);
  }
  if (s.lying) _drawDizzyStars(canvas, head3, cam, frame, f.state == FighterState.ko);
}

class _Part {
  final double z;
  final void Function() draw;
  const _Part(this.z, this.draw);
}

void _drawLeg3D(
  Canvas canvas,
  _V3 hip3,
  _V3 foot3,
  Color pants,
  Color accent,
  bool lying,
  _Cam cam, {
  required bool isFar,
}) {
  final Offset ankle2D = Offset(foot3.x - 2, foot3.y - 7);
  // In y-down coordinates, bend = -1 pushes standing knees forward (+x) and
  // lying knees gently upward (-y).
  final Offset knee2D = _ik(Offset(hip3.x, hip3.y), ankle2D, 43, 41, -1);
  final _V3 knee3 = _V3(knee2D.dx, knee2D.dy, (hip3.z + foot3.z) * 0.5 + (isFar ? -3 : 3));
  final _V3 ankle3 = _V3(ankle2D.dx, ankle2D.dy, foot3.z);

  final _P2 pHip = cam.project(hip3);
  final _P2 pKnee = cam.project(knee3);
  final _P2 pAnkle = cam.project(ankle3);
  final _P2 pFoot = cam.project(foot3);

  // Tapered thigh & shin capsules blended smoothly at the knee (no ball seam).
  _capsule3D(canvas, pHip.pos, pKnee.pos, 10.2 * pHip.s, 7.8 * pKnee.s, pants,
      spec: isFar ? 0.14 : 0.22, shadow: isFar ? 0.46 : 0.36);
  _capsule3D(canvas, pKnee.pos, pAnkle.pos, 7.6 * pKnee.s, 6.4 * pAnkle.s, pants,
      spec: isFar ? 0.14 : 0.22, shadow: isFar ? 0.46 : 0.36);
  // Subtle knee fill so bent silhouette stays seamless without shiny marble look.
  canvas.drawCircle(
    pKnee.pos,
    6.9 * pKnee.s,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.35, -0.3),
        colors: <Color>[
          _lighten(pants, isFar ? 0.08 : 0.16),
          pants,
          _darken(pants, isFar ? 0.38 : 0.28),
        ],
      ).createShader(Rect.fromCircle(center: pKnee.pos, radius: 6.9 * pKnee.s)),
  );

  // Rolled trouser cuff rim above shoe.
  canvas.drawOval(
    Rect.fromCenter(center: pAnkle.pos + Offset(0, -1.5 * pAnkle.s), width: 13.5 * pAnkle.s, height: 6.8 * pAnkle.s),
    Paint()..color = _darken(pants, 0.22),
  );

  // Sculpted 3D shoe.
  final double ss = pFoot.s;
  final Offset sc = pFoot.pos + Offset(5 * ss, -5 * ss);
  // Outsole bottom bevel.
  final Rect soleRect =
      Rect.fromCenter(center: sc + Offset(0, 3.2 * ss), width: 31 * ss, height: 10.5 * ss);
  canvas.drawRRect(
    RRect.fromRectAndRadius(soleRect, Radius.circular(5 * ss)),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[_lighten(accent, 0.18), accent, _darken(accent, 0.42)],
      ).createShader(soleRect),
  );
  // Upper rounded shoe shell.
  final Rect upperRect =
      Rect.fromCenter(center: sc + Offset(-0.5 * ss, -1.5 * ss), width: 29 * ss, height: 13 * ss);
  final Color shoeBase = isFar ? const Color(0xFF2B2830) : const Color(0xFF3A353E);
  canvas.drawRRect(
    RRect.fromRectAndRadius(upperRect, Radius.circular(6.5 * ss)),
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.35, -0.55),
        radius: 1.05,
        colors: <Color>[
          _lighten(shoeBase, 0.38),
          shoeBase,
          _darken(shoeBase, 0.55),
        ],
      ).createShader(upperRect),
  );
  // Glossy toe cap highlight.
  canvas.drawOval(
    Rect.fromCenter(center: sc + Offset(7.5 * ss, -4.5 * ss), width: 10 * ss, height: 4 * ss),
    Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: isFar ? 0.22 : 0.45),
  );
  // Lace dashes.
  for (int i = 0; i < 2; i++) {
    final Offset l = sc + Offset((0 + i * 3.5) * ss, (-6.2 + i * 0.6) * ss);
    canvas.drawLine(
      l,
      l + Offset(3 * ss, 0.5 * ss),
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.72)
        ..strokeWidth = 1.6 * ss
        ..strokeCap = StrokeCap.round,
    );
  }
  canvas.drawRRect(
    RRect.fromRectAndRadius(upperRect, Radius.circular(6.5 * ss)),
    Paint()
      ..color = _outlineOf(shoeBase)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35 * ss,
  );
}

void _drawArm3D(
  Canvas canvas,
  _V3 shoulder3,
  _V3 hand3,
  Color sleeve,
  Color skin,
  bool openHand,
  _Cam cam, {
  required bool isFar,
}) {
  // In y-down coordinates, bend = +1 drops elbows naturally down/back.
  final Offset elbow2D =
      _ik(Offset(shoulder3.x, shoulder3.y), Offset(hand3.x, hand3.y), 34, 32, 1);
  final _V3 elbow3 =
      _V3(elbow2D.dx, elbow2D.dy, (shoulder3.z + hand3.z) * 0.5 + (isFar ? -4 : 5));

  final _P2 pShoulder = cam.project(shoulder3);
  final _P2 pElbow = cam.project(elbow3);
  final _P2 pHand = cam.project(hand3);

  // Rounded 3D shoulder deltoid cap.
  _sphere3D(canvas, pShoulder.pos, 8.8 * pShoulder.s, sleeve,
      spec: isFar ? 0.12 : 0.22, shadow: isFar ? 0.44 : 0.34, outline: false);

  // Upper arm sleeve.
  _capsule3D(canvas, pShoulder.pos, pElbow.pos, 8.4 * pShoulder.s, 7.2 * pElbow.s,
      sleeve, spec: isFar ? 0.14 : 0.24, shadow: isFar ? 0.46 : 0.36);

  // Subtle dark cuff cavity at elbow so the forearm emerges cleanly from the sleeve.
  canvas.drawCircle(
    pElbow.pos,
    7.4 * pElbow.s,
    Paint()..color = _darken(sleeve, 0.48),
  );
  // Forearm skin.
  _capsule3D(canvas, pElbow.pos, pHand.pos, 6.2 * pElbow.s, 5.4 * pHand.s, skin,
      spec: isFar ? 0.18 : 0.30, shadow: isFar ? 0.44 : 0.34);

  // Sculpted 3D hand / fist.
  final double hs = pHand.s;
  final double r = (openHand ? 9.4 : 8.8) * hs;
  _sphere3D(canvas, pHand.pos, r, skin, spec: isFar ? 0.18 : 0.30, rim: 0.22);

  if (openHand) {
    for (int i = -1; i <= 1; i++) {
      final Offset tip = pHand.pos + Offset(13.0 * hs, i * 6.2 * hs);
      _capsule3D(canvas, pHand.pos + Offset(3 * hs, i * 3.4 * hs), tip,
          2.7 * hs, 2.1 * hs, skin, spec: 0.26, outline: true, highlightLine: false);
    }
  } else {
    // Subtle curled knuckle ridges + thumb bump.
    for (int i = -1; i <= 1; i++) {
      _sphere3D(
        canvas,
        pHand.pos + Offset(4.4 * hs, i * 3.4 * hs),
        3.0 * hs,
        _lighten(skin, 0.04),
        spec: 0.16,
        rim: 0.04,
        outline: false,
      );
    }
    _sphere3D(
      canvas,
      pHand.pos + Offset(0.8 * hs, -5.0 * hs),
      3.5 * hs,
      _lighten(skin, 0.04),
      spec: 0.18,
      rim: 0.08,
    );
  }
}

void _drawTorso3D(
  Canvas canvas,
  FighterDef def,
  _Skeleton s,
  _V3 chest3,
  _V3 hip3,
  _V3 nearShoulder3,
  _V3 farShoulder3,
  _V3 nearHip3,
  _V3 farHip3,
  _Cam cam,
  int frame,
) {
  final Color primary = _c(def.primaryColor);
  final Color accent = _c(def.accentColor);

  final _P2 pChest = cam.project(chest3);
  final _P2 pHip = cam.project(hip3);
  final _P2 pNS = cam.project(nearShoulder3);
  final _P2 pFS = cam.project(farShoulder3);
  final _P2 pNH = cam.project(nearHip3);
  final _P2 pFH = cam.project(farHip3);

  final double ts = (pChest.s + pHip.s) * 0.5;
  final double halfChest = math.max(15.5, (pNS.pos.dx - pFS.pos.dx).abs() * 0.5 + 11.5) * ts;
  final double halfHip = math.max(16.0, (pNH.pos.dx - pFH.pos.dx).abs() * 0.5 + 12.5) * ts;
  final double hemW = halfHip + 6.5 * ts;

  // Dark hollow interior visible under the flared kurta hem (gives real fabric depth).
  final Offset hemCenter = pHip.pos + Offset(0, 18.5 * ts);
  if (!s.lying) {
    canvas.drawOval(
      Rect.fromCenter(center: hemCenter, width: hemW * 2.0, height: 11.5 * ts),
      Paint()..color = _darken(primary, 0.68),
    );
  }

  // Barrel-shaped 3D kurta body.
  final Path body = Path()
    ..moveTo(pChest.pos.dx - halfChest, pChest.pos.dy - 3 * ts)
    ..quadraticBezierTo(
        pChest.pos.dx, pChest.pos.dy - 11.5 * ts, pChest.pos.dx + halfChest, pChest.pos.dy - 3 * ts)
    ..quadraticBezierTo(
        pHip.pos.dx + halfHip, pHip.pos.dy - 4 * ts, pHip.pos.dx + hemW, hemCenter.dy)
    ..quadraticBezierTo(
        pHip.pos.dx, hemCenter.dy + 9.5 * ts, pHip.pos.dx - hemW, hemCenter.dy)
    ..quadraticBezierTo(
        pHip.pos.dx - halfHip, pHip.pos.dy - 4 * ts, pChest.pos.dx - halfChest, pChest.pos.dy - 3 * ts)
    ..close();

  final Rect bRect = body.getBounds();
  // 5-stop cylindrical horizontal lighting across the chest.
  canvas.drawPath(
    body,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[
          _rim(_darken(primary, 0.36), 0.34),
          _darken(primary, 0.42),
          primary,
          _lighten(primary, 0.30),
          _darken(primary, 0.14),
        ],
        stops: const <double>[0.0, 0.22, 0.54, 0.78, 1.0],
      ).createShader(bRect),
  );

  canvas.save();
  canvas.clipPath(body);
  // Soft chest highlight pillow.
  final double frontShift = cam.sinY * 9 + 5;
  canvas.drawOval(
    Rect.fromCenter(
      center: pChest.pos + Offset(frontShift * ts, 10 * ts),
      width: halfChest * 1.05,
      height: 24 * ts,
    ),
    Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          _lighten(primary, 0.55).withValues(alpha: 0.38),
          _lighten(primary, 0.2).withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCenter(
        center: pChest.pos + Offset(frontShift * ts, 10 * ts),
        width: halfChest * 1.05,
        height: 24 * ts,
      )),
  );
  // Ambient occlusion shadow under sash and subtle vertical cloth folds.
  canvas.drawRect(
    Rect.fromLTWH(bRect.left, pHip.pos.dy + 2 * ts, bRect.width, 10 * ts),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          _shadowTint.withValues(alpha: 0.36),
          _shadowTint.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(bRect.left, pHip.pos.dy + 2 * ts, bRect.width, 10 * ts)),
  );
  for (int i = -1; i <= 1; i++) {
    final double fx = pHip.pos.dx + i * (hemW * 0.44);
    canvas.drawLine(
      Offset(fx, pHip.pos.dy + 8 * ts),
      Offset(fx + i * 3 * ts, hemCenter.dy + 4 * ts),
      Paint()
        ..color = _darken(primary, 0.45).withValues(alpha: 0.22)
        ..strokeWidth = 2.6 * ts
        ..strokeCap = StrokeCap.round,
    );
  }
  // Subtle chin/head cast shadow onto upper chest.
  canvas.drawOval(
    Rect.fromCenter(
      center: pChest.pos + Offset(0, -5 * ts),
      width: 24 * ts,
      height: 12 * ts,
    ),
    Paint()..color = _shadowTint.withValues(alpha: 0.24),
  );
  canvas.restore();

  canvas.drawPath(
    body,
    Paint()
      ..color = _outlineOf(primary)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * ts
      ..strokeJoin = StrokeJoin.round,
  );

  // V-neck collar bevel + dark interior + 3D spherical buttons.
  final double frontX = pChest.pos.dx + (cam.cosY * 3.5 + cam.sinY * 8.0) * ts;
  final Path vneck = Path()
    ..moveTo(frontX - 7.5 * ts, pChest.pos.dy - 7.5 * ts)
    ..lineTo(frontX + 7.5 * ts, pChest.pos.dy - 7.5 * ts)
    ..lineTo(frontX + 0.5 * ts, pChest.pos.dy + 10.5 * ts)
    ..close();
  canvas.drawPath(
    vneck,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[_darken(primary, 0.58), _darken(primary, 0.3)],
      ).createShader(vneck.getBounds()),
  );
  canvas.drawPath(
    vneck,
    Paint()
      ..color = _lighten(accent, 0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * ts
      ..strokeJoin = StrokeJoin.round,
  );
  for (int i = 0; i < 3; i++) {
    final double t = 0.36 + i * 0.18;
    final Offset bp = Offset(
      _lerp(frontX, pHip.pos.dx + (cam.cosY * 2 + cam.sinY * 6) * ts, t),
      _lerp(pChest.pos.dy, pHip.pos.dy, t) + 3 * ts,
    );
    _sphere3D(canvas, bp, 2.5 * ts, _lighten(accent, 0.25),
        spec: 0.55, rim: 0.0, shadow: 0.35, outline: false);
  }

  // Thick wrapped 3D sash / belt.
  final Path sash = Path()
    ..moveTo(pHip.pos.dx - halfHip - 1.5 * ts, pHip.pos.dy - 4.5 * ts)
    ..quadraticBezierTo(
        pHip.pos.dx, pHip.pos.dy + 0.5 * ts, pHip.pos.dx + halfHip + 1.5 * ts, pHip.pos.dy - 2.5 * ts)
    ..lineTo(pHip.pos.dx + halfHip + 2.5 * ts, pHip.pos.dy + 8.5 * ts)
    ..quadraticBezierTo(
        pHip.pos.dx, pHip.pos.dy + 11.5 * ts, pHip.pos.dx - halfHip - 2.5 * ts, pHip.pos.dy + 6.5 * ts)
    ..close();
  canvas.drawPath(
    sash,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          _lighten(accent, 0.34),
          accent,
          _darken(accent, 0.42),
        ],
      ).createShader(sash.getBounds()),
  );
  canvas.drawPath(
    sash,
    Paint()
      ..color = _outlineOf(accent)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4 * ts
      ..strokeJoin = StrokeJoin.round,
  );
  // Sculpted sash knot sphere + fluttering shaded ribbon tail.
  _sphere3D(
    canvas,
    pHip.pos + Offset(12 * cam.cosY * ts, 4 * ts),
    5.4 * ts,
    accent,
    spec: 0.36,
    rim: 0.2,
  );
  final double flutter = math.sin(frame * 0.22) * 4;
  final Path tail = Path()
    ..moveTo(pHip.pos.dx - halfHip + 2 * ts, pHip.pos.dy + 3 * ts)
    ..quadraticBezierTo(
      pHip.pos.dx - halfHip - 14 * ts,
      pHip.pos.dy + (14 + flutter) * ts,
      pHip.pos.dx - halfHip - 10 * ts,
      pHip.pos.dy + (31 + flutter) * ts,
    )
    ..lineTo(pHip.pos.dx - halfHip - 1 * ts, pHip.pos.dy + (27 + flutter * 0.7) * ts)
    ..quadraticBezierTo(
      pHip.pos.dx - halfHip - 3 * ts,
      pHip.pos.dy + 14 * ts,
      pHip.pos.dx - halfHip + 6 * ts,
      pHip.pos.dy + 7 * ts,
    )
    ..close();
  canvas.drawPath(
    tail,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[_lighten(accent, 0.14), _darken(accent, 0.34)],
      ).createShader(tail.getBounds()),
  );

  if (def.accessory == Accessory.laptopBag) {
    _laptopBag3D(canvas, def, chest3, hip3, cam);
  }
}

void _laptopBag3D(Canvas canvas, FighterDef def, _V3 chest3, _V3 hip3, _Cam cam) {
  final Color accent = _c(def.accentColor);
  final _P2 sTop = cam.project(chest3 + const _V3(-6, -3, 14));
  final _P2 sBot = cam.project(hip3 + const _V3(13, 8, 12));
  // Tubular leather strap across chest.
  _capsule3D(canvas, sTop.pos, sBot.pos, 3.2 * sTop.s, 3.2 * sBot.s,
      const Color(0xFF473E36), spec: 0.28, outline: true, highlightLine: true);

  // 3D extruded messenger bag box at far hip.
  final _P2 bp = cam.project(hip3 + const _V3(-25, 13, -10));
  final double bs = bp.s;
  final double w = 32 * bs;
  final double h = 26 * bs;
  final double d = 9 * bs;
  final Rect front = Rect.fromCenter(center: bp.pos, width: w, height: h);

  // Depth side face (right/left side depending on yaw).
  final Path sideFace = Path()
    ..moveTo(front.left, front.top)
    ..lineTo(front.left - d, front.top + d * 0.4)
    ..lineTo(front.left - d, front.bottom + d * 0.4)
    ..lineTo(front.left, front.bottom)
    ..close();
  canvas.drawPath(sideFace, Paint()..color = const Color(0xFF2D2722));
  // Bottom thickness face.
  final Path botFace = Path()
    ..moveTo(front.left, front.bottom)
    ..lineTo(front.left - d, front.bottom + d * 0.4)
    ..lineTo(front.right - d, front.bottom + d * 0.4)
    ..lineTo(front.right, front.bottom)
    ..close();
  canvas.drawPath(botFace, Paint()..color = const Color(0xFF241F1B));
  // Front face.
  canvas.drawRRect(
    RRect.fromRectAndRadius(front, Radius.circular(4 * bs)),
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFF665C4E), Color(0xFF453D34)],
      ).createShader(front),
  );
  // Cast shadow beneath flap.
  canvas.drawRect(
    Rect.fromLTWH(front.left + 1, front.top + 11 * bs, w - 2, 5 * bs),
    Paint()..color = _shadowTint.withValues(alpha: 0.35),
  );
  // Curved top flap.
  final Rect flap = Rect.fromLTWH(front.left, front.top, w, 12.5 * bs);
  canvas.drawRRect(
    RRect.fromRectAndRadius(flap, Radius.circular(4 * bs)),
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[Color(0xFF7D705F), Color(0xFF564C40)],
      ).createShader(flap),
  );
  // Metallic bevelled buckle clasp.
  final Rect clasp = Rect.fromCenter(
      center: Offset(front.center.dx, front.top + 12.5 * bs),
      width: 11 * bs,
      height: 7 * bs);
  canvas.drawRRect(
    RRect.fromRectAndRadius(clasp, Radius.circular(2 * bs)),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[_lighten(accent, 0.48), accent, _darken(accent, 0.4)],
      ).createShader(clasp),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(front, Radius.circular(4 * bs)),
    Paint()
      ..color = const Color(0xFF211C18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3 * bs,
  );
}

void _batOnBack(Canvas canvas, _Skeleton s, Color accent, _Cam cam) {
  final _P2 p = cam.project(_V3(s.chest.dx - 10, s.chest.dy + 4, -14));
  final double bs = p.s;
  canvas.save();
  canvas.translate(p.pos.dx, p.pos.dy);
  canvas.rotate(-0.62);
  // Cylindrical rubber grip handle.
  final Rect handle = Rect.fromLTWH(-3.6 * bs, -58 * bs, 7.2 * bs, 30 * bs);
  canvas.drawRRect(
    RRect.fromRectAndRadius(handle, Radius.circular(3.5 * bs)),
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[Color(0xFF6B5D4D), Color(0xFF2C231B), Color(0xFF473A2E)],
      ).createShader(handle),
  );
  // 3D beveled side edge of the willow blade.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(-13 * bs, -31 * bs, 21 * bs, 66 * bs),
      Radius.circular(6 * bs),
    ),
    Paint()..color = const Color(0xFF9C6931),
  );
  // Sunlit front blade face with central ridge shading.
  final Rect blade = Rect.fromLTWH(-9.5 * bs, -32 * bs, 19.5 * bs, 66 * bs);
  canvas.drawRRect(
    RRect.fromRectAndRadius(blade, Radius.circular(6.5 * bs)),
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[
          Color(0xFFE0A960),
          Color(0xFFF6C983),
          Color(0xFFCC8F49),
        ],
      ).createShader(blade),
  );
  // Painted accent band.
  final Rect band = Rect.fromLTWH(-9.5 * bs, 8 * bs, 19.5 * bs, 9 * bs);
  canvas.drawRect(
    band,
    Paint()
      ..shader = LinearGradient(
        colors: <Color>[_darken(accent, 0.25), _lighten(accent, 0.28), _darken(accent, 0.2)],
      ).createShader(band),
  );
  canvas.drawLine(
    Offset(0, -28 * bs),
    Offset(0, 30 * bs),
    Paint()
      ..color = const Color(0xFFFFE5B8).withValues(alpha: 0.65)
      ..strokeWidth = 2.0 * bs,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(blade, Radius.circular(6.5 * bs)),
    Paint()
      ..color = _outlineOf(const Color(0xFFD9A05B))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3 * bs,
  );
  canvas.restore();
}

void _slipperInHand(Canvas canvas, _V3 hand3, Color accent, _Cam cam, int frame) {
  final _P2 p = cam.project(hand3);
  final double ss = p.s;
  canvas.save();
  canvas.translate(p.pos.dx, p.pos.dy);
  canvas.rotate(-0.5 + math.sin(frame * 0.18) * 0.08);
  // Extruded thick rubber sole side wall.
  canvas.drawOval(
    Rect.fromCenter(center: Offset(8 * ss, 4 * ss), width: 37 * ss, height: 14.5 * ss),
    Paint()..color = _darken(accent, 0.45),
  );
  // Top footbed surface with radial concavity gradient.
  final Rect sole =
      Rect.fromCenter(center: Offset(9 * ss, 0), width: 36 * ss, height: 14 * ss);
  canvas.drawOval(
    sole,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.25, -0.35),
        colors: <Color>[_lighten(accent, 0.34), accent, _darken(accent, 0.25)],
      ).createShader(sole),
  );
  canvas.drawOval(
    sole,
    Paint()
      ..color = _outlineOf(accent)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3 * ss,
  );
  // Strap cast shadow.
  canvas.drawLine(
    Offset(19 * ss, 2 * ss),
    Offset(8 * ss, -4 * ss),
    Paint()
      ..color = _shadowTint.withValues(alpha: 0.28)
      ..strokeWidth = 4 * ss
      ..strokeCap = StrokeCap.round,
  );
  // 3D arched rubber straps.
  _capsule3D(canvas, Offset(20 * ss, 0), Offset(8 * ss, -7 * ss),
      2.2 * ss, 2.0 * ss, _darken(accent, 0.16), spec: 0.4, outline: false);
  _capsule3D(canvas, Offset(20 * ss, 0), Offset(8 * ss, 7 * ss),
      2.2 * ss, 2.0 * ss, _darken(accent, 0.16), spec: 0.4, outline: false);
  _sphere3D(canvas, Offset(20 * ss, 0), 3.4 * ss, const Color(0xFFFFF3C4),
      spec: 0.65, rim: 0.0, outline: false);
  canvas.restore();
}

// ---------------------------------------------------------------------------
// 3D Head, spherical face projection, and sculpted accessories
// ---------------------------------------------------------------------------

void _drawHead3D(
  Canvas canvas,
  FighterDef def,
  _Skeleton s,
  _V3 head3,
  _V3 chest3,
  _Cam cam,
  int frame,
  double healthRatio,
) {
  final Color skin = _c(def.skinColor);
  final Color hair = _c(def.hairColor);
  final _P2 ph = cam.project(head3);
  final double hs = ph.s;
  final double r = 18.0 * hs;

  // Cylindrical 3D neck connecting head to chest.
  final _P2 pnBot = cam.project(chest3 + const _V3(0, -4, 0));
  _capsule3D(
    canvas,
    pnBot.pos,
    ph.pos + Offset(-1.5 * hs, r * 0.72),
    6.4 * hs,
    5.8 * hs,
    _darken(skin, 0.12),
    spec: 0.22,
    shadow: 0.46,
    outline: false,
  );
  // Chin cast shadow onto neck.
  canvas.drawOval(
    Rect.fromCenter(center: ph.pos + Offset(0, r * 0.9), width: 14 * hs, height: 6 * hs),
    Paint()..color = _shadowTint.withValues(alpha: 0.32),
  );

  // Sculpted 3D head sphere.
  _sphere3D(canvas, ph.pos, r, skin, spec: 0.36, rim: 0.30, shadow: 0.42,
      lightX: 0.36, lightY: -0.40);

  // Subsurface cheek blush / bruise.
  final _V3 cheekV = cam.rot(const _V3(10.5, 5.5, 11.5));
  if (cheekV.z > -4) {
    final Offset ck = ph.pos + Offset(cheekV.x * hs, cheekV.y * hs);
    if (s.expr == _Expr.happy || s.expr == _Expr.normal) {
      canvas.drawCircle(
        ck,
        5.5 * hs,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              const Color(0xFFFF7B98).withValues(alpha: 0.38),
              const Color(0xFFFF7B98).withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: ck, radius: 5.5 * hs)),
      );
    }
    if (healthRatio < 0.35) {
      canvas.drawCircle(
        ck + Offset(-1 * hs, -3 * hs),
        5.8 * hs,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              const Color(0xFF7B5EA7).withValues(alpha: 0.45),
              const Color(0xFF7B5EA7).withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: ck + Offset(-1 * hs, -3 * hs), radius: 5.8 * hs)),
      );
    }
  }

  // 3D near ear with subtle shaded inner shell (softened contour).
  final _V3 earV = cam.rot(const _V3(-6, 2, 16));
  if (earV.z > -2) {
    final Offset ep = ph.pos + Offset(earV.x * hs, earV.y * hs);
    _sphere3D(canvas, ep, 4.1 * hs, _darken(skin, 0.08), spec: 0.12, rim: 0.06, outline: false);
    canvas.drawCircle(
      ep + Offset(0.5 * hs, 0.4 * hs),
      1.6 * hs,
      Paint()..color = _darken(skin, 0.34).withValues(alpha: 0.55),
    );
  }

  // Subtle ambient shadow cast by hair / hat rim across upper forehead.
  canvas.save();
  canvas.clipPath(Path()..addOval(Rect.fromCircle(center: ph.pos, radius: r)));
  canvas.drawOval(
    Rect.fromCenter(center: ph.pos + Offset(1 * hs, -r * 0.56), width: r * 2.1, height: r * 0.9),
    Paint()..color = _shadowTint.withValues(alpha: 0.22),
  );
  canvas.restore();

  _drawFace3D(canvas, def, s, ph.pos, hs, r, cam, hair);
  _drawHairAndAccessory3D(canvas, def, s, ph.pos, hs, r, cam, frame);
}

void _drawFace3D(
  Canvas canvas,
  FighterDef def,
  _Skeleton s,
  Offset h,
  double hs,
  double r,
  _Cam cam,
  Color hair,
) {
  final Color skin = _c(def.skinColor);
  final Paint ink = Paint()
    ..color = const Color(0xFF241914)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.3 * hs
    ..strokeCap = StrokeCap.round;

  // Spherical surface point helper (relative to head center).
  Offset surf(double x, double y, double z) {
    final _V3 rv = cam.rot(_V3(x, y, z));
    return h + Offset(rv.x * hs, rv.y * hs);
  }

  bool frontVisible(double x, double y, double z) =>
      cam.rot(_V3(x, y, z)).z > -5.5;

  // Draw single 3D eye (near full + peeking far eye for true 3/4 curvature).
  void drawEye(double x, double y, double z, double widthScale) {
    if (!frontVisible(x, y, z)) return;
    final Offset e = surf(x, y, z);
    final double ew = 8.6 * widthScale * hs;
    final double eh = 10.2 * hs;
    switch (s.expr) {
      case _Expr.ko:
        canvas.drawLine(e + Offset(-3.5 * widthScale * hs, -4 * hs),
            e + Offset(3.5 * widthScale * hs, 4 * hs), ink);
        canvas.drawLine(e + Offset(3.5 * widthScale * hs, -4 * hs),
            e + Offset(-3.5 * widthScale * hs, 4 * hs), ink);
        break;
      case _Expr.hurt:
        canvas.drawLine(e + Offset(-3.5 * widthScale * hs, -4.5 * hs),
            e + Offset(3.5 * widthScale * hs, 0), ink);
        canvas.drawLine(e + Offset(3.5 * widthScale * hs, 0),
            e + Offset(-3.5 * widthScale * hs, 4.5 * hs), ink);
        break;
      case _Expr.happy:
        canvas.drawArc(
          Rect.fromCenter(center: e, width: ew, height: eh * 0.85),
          math.pi * 1.08,
          math.pi * 0.84,
          false,
          ink,
        );
        break;
      case _Expr.normal:
      case _Expr.angry:
      case _Expr.grit:
      case _Expr.focused:
        // Recessed eye socket AO.
        canvas.drawOval(
          Rect.fromCenter(center: e + Offset(0, -0.5 * hs), width: ew * 1.25, height: eh * 1.18),
          Paint()..color = _darken(skin, 0.30).withValues(alpha: 0.45),
        );
        final Rect eyeRect = Rect.fromCenter(center: e, width: ew, height: eh);
        // Glossy eyeball sphere shaded under upper eyelid.
        canvas.drawOval(
          eyeRect,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0xFFD0D5E4),
                Color(0xFFFFFFFF),
                Color(0xFFF3F0EC),
              ],
              stops: <double>[0.0, 0.32, 1.0],
            ).createShader(eyeRect),
        );
        canvas.drawOval(
          eyeRect,
          Paint()
            ..color = const Color(0xFF2B2118)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4 * hs,
        );
        final double lookX = (s.expr == _Expr.focused ? 1.9 : 1.3) * widthScale * hs;
        final Offset pup = e + Offset(lookX, 0.4 * hs);
        _sphere3D(canvas, pup, 2.75 * hs, const Color(0xFF2B1C12),
            spec: 0.15, rim: 0.12, outline: false);
        // Crisp bright catchlight sparkle.
        canvas.drawCircle(
          pup + Offset(0.95 * hs, -1.05 * hs),
          1.15 * hs,
          Paint()..color = const Color(0xFFFFFFFF),
        );
        break;
    }
  }

  // Far eye peeks slightly around the cheek curve + near eye is full.
  drawEye(14.8, -2.6, -2.0, 0.56);
  drawEye(7.8, -2.6, 12.6, 1.0);

  // Sculpted 3D eyebrows.
  final Paint brow = Paint()
    ..color = _darken(hair, 0.1)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.5 * hs
    ..strokeCap = StrokeCap.round;
  final Offset bL = surf(1.2, -10.5, 13.8);
  final Offset bR = surf(13.2, -10.5, 10.6);
  switch (s.expr) {
    case _Expr.angry:
    case _Expr.grit:
      canvas.drawLine(bL + Offset(0, -2.4 * hs), bR + Offset(0, 2.4 * hs), brow);
      break;
    case _Expr.happy:
      canvas.drawArc(
        Rect.fromCenter(center: (bL + bR) * 0.5 + Offset(0, 1.5 * hs), width: 13 * hs, height: 8 * hs),
        math.pi * 1.1,
        math.pi * 0.8,
        false,
        brow,
      );
      break;
    case _Expr.hurt:
    case _Expr.ko:
      canvas.drawLine(bL + Offset(0, 2.2 * hs), bR + Offset(0, -2.8 * hs), brow);
      break;
    case _Expr.normal:
    case _Expr.focused:
      canvas.drawLine(bL, bR + Offset(0, -0.8 * hs), brow);
      break;
  }

  // 3D sculpted nose tip sphere + underside shadow.
  final Offset noseTip = surf(17.2, 2.2, 4.4);
  canvas.drawCircle(
    noseTip + Offset(-0.8 * hs, 1.8 * hs),
    2.6 * hs,
    Paint()..color = _darken(skin, 0.34).withValues(alpha: 0.45),
  );
  _sphere3D(canvas, noseTip, 3.0 * hs, _lighten(skin, 0.05),
      spec: 0.18, rim: 0.08, outline: false);

  // Volumetric moustache for pagri / crown / laptop-bag characters.
  final bool moustache = def.accessory == Accessory.pagri ||
      def.accessory == Accessory.crown ||
      def.accessory == Accessory.laptopBag;
  if (moustache && s.expr != _Expr.ko) {
    final Offset mL = surf(3.0, 9.2, 13.5);
    final Offset mC = surf(10.5, 6.8, 13.2);
    final Offset mR = surf(16.8, 9.6, 6.5);
    final Path mo = Path()
      ..moveTo(mL.dx, mL.dy)
      ..quadraticBezierTo(mC.dx, mC.dy, mR.dx, mR.dy)
      ..quadraticBezierTo(mC.dx, mC.dy + 5.8 * hs, mL.dx, mL.dy + 2.6 * hs)
      ..close();
    canvas.drawPath(
      mo,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[_lighten(hair, 0.25), hair, _darken(hair, 0.4)],
        ).createShader(mo.getBounds()),
    );
  }

  // Regal shaded beard for the boss.
  if (def.accessory == Accessory.crown) {
    final Path beard = Path()
      ..moveTo(surf(-12, 3, 12).dx, surf(-12, 3, 12).dy)
      ..quadraticBezierTo(surf(-9, 21, 9).dx, surf(-9, 21, 9).dy,
          surf(3, 24, 10).dx, surf(3, 24, 10).dy)
      ..quadraticBezierTo(surf(14, 21, 8).dx, surf(14, 21, 8).dy,
          surf(15, 7, 7).dx, surf(15, 7, 7).dy)
      ..quadraticBezierTo(surf(8, 13, 11).dx, surf(8, 13, 11).dy,
          surf(0, 13, 12).dx, surf(0, 13, 12).dy)
      ..quadraticBezierTo(surf(-8, 13, 12).dx, surf(-8, 13, 12).dy,
          surf(-12, 3, 12).dx, surf(-12, 3, 12).dy)
      ..close();
    canvas.drawPath(
      beard,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[_lighten(hair, 0.16), hair, _darken(hair, 0.42)],
        ).createShader(beard.getBounds()),
    );
  }

  // Mouth.
  final Offset mouth = surf(10.0, 11.2, 11.8);
  switch (s.expr) {
    case _Expr.happy:
      canvas.drawArc(
        Rect.fromCenter(center: mouth, width: 13 * hs, height: 10.5 * hs),
        0.15 * math.pi,
        0.7 * math.pi,
        false,
        ink..strokeWidth = 2.6 * hs,
      );
      break;
    case _Expr.grit:
      final Rect teeth = Rect.fromCenter(center: mouth, width: 12 * hs, height: 6.5 * hs);
      canvas.drawRRect(
        RRect.fromRectAndRadius(teeth, Radius.circular(2.2 * hs)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFD5D2CB)],
          ).createShader(teeth),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(teeth, Radius.circular(2.2 * hs)),
        Paint()
          ..color = const Color(0xFF2B2118)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 * hs,
      );
      for (int i = 1; i < 3; i++) {
        canvas.drawLine(
          Offset(teeth.left + i * 4 * hs, teeth.top),
          Offset(teeth.left + i * 4 * hs, teeth.bottom),
          Paint()
            ..color = const Color(0xFFA8A095)
            ..strokeWidth = 1.2 * hs,
        );
      }
      break;
    case _Expr.hurt:
    case _Expr.ko:
      final Rect mRect = Rect.fromCenter(center: mouth, width: 8.6 * hs, height: 10.5 * hs);
      canvas.drawOval(
        mRect,
        Paint()
          ..shader = const RadialGradient(
            colors: <Color>[Color(0xFF9C3535), Color(0xFF3E1418)],
          ).createShader(mRect),
      );
      canvas.drawOval(
        Rect.fromCenter(center: mouth + Offset(0, 2.8 * hs), width: 5.5 * hs, height: 4 * hs),
        Paint()..color = const Color(0xFFF07887),
      );
      break;
    case _Expr.angry:
      canvas.drawLine(
        mouth + Offset(-5 * hs, 1.5 * hs),
        mouth + Offset(5 * hs, -1 * hs),
        ink,
      );
      break;
    case _Expr.normal:
    case _Expr.focused:
      canvas.drawArc(
        Rect.fromCenter(center: mouth, width: 10 * hs, height: 7.5 * hs),
        0.2 * math.pi,
        0.55 * math.pi,
        false,
        ink,
      );
      break;
  }
}

void _drawHairAndAccessory3D(
  Canvas canvas,
  FighterDef def,
  _Skeleton s,
  Offset h,
  double hs,
  double r,
  _Cam cam,
  int frame,
) {
  final Color hair = _c(def.hairColor);
  final Color accent = _c(def.accentColor);

  void hairCap() {
    final Path cap = Path()
      ..moveTo(h.dx - r + 1 * hs, h.dy + 3 * hs)
      ..arcToPoint(Offset(h.dx + r - 2.5 * hs, h.dy - 6 * hs),
          radius: Radius.circular(r + 1.8 * hs), clockwise: true)
      ..quadraticBezierTo(h.dx + 8 * hs, h.dy - 13 * hs, h.dx + 2 * hs, h.dy - 10 * hs)
      ..quadraticBezierTo(h.dx - 4 * hs, h.dy - 14 * hs, h.dx - 9 * hs, h.dy - 9 * hs)
      ..quadraticBezierTo(h.dx - 14 * hs, h.dy - 4 * hs, h.dx - r + 1 * hs, h.dy + 3 * hs)
      ..close();
    final Rect cr = cap.getBounds();
    canvas.drawPath(
      cap,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.25, -0.5),
          radius: 1.1,
          colors: <Color>[_lighten(hair, 0.36), hair, _darken(hair, 0.45)],
        ).createShader(cr),
    );
    // Anisotropic glossy hair sheen arc.
    canvas.drawArc(
      Rect.fromCircle(center: h, radius: r * 0.84),
      math.pi * 1.18,
      math.pi * 0.56,
      false,
      Paint()
        ..color = _lighten(hair, 0.65).withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0 * hs
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      cap,
      Paint()
        ..color = _outlineOf(hair)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4 * hs
        ..strokeJoin = StrokeJoin.round,
    );
  }

  switch (def.accessory) {
    case Accessory.pagri:
      // Draped back tail behind the turban.
      final Path tail = Path()
        ..moveTo(h.dx - 19 * hs, h.dy - 8 * hs)
        ..quadraticBezierTo(h.dx - 27 * hs, h.dy + 8 * hs, h.dx - 23 * hs, h.dy + 24 * hs)
        ..lineTo(h.dx - 13 * hs, h.dy + 20 * hs)
        ..quadraticBezierTo(h.dx - 16 * hs, h.dy + 4 * hs, h.dx - 12 * hs, h.dy - 6 * hs)
        ..close();
      canvas.drawPath(
        tail,
        Paint()
          ..shader = LinearGradient(
            colors: <Color>[_lighten(accent, 0.14), _darken(accent, 0.38)],
          ).createShader(tail.getBounds()),
      );
      // Multi-fold puffy 3D turban volume.
      final Path wrap = Path()
        ..moveTo(h.dx - 22 * hs, h.dy - 4 * hs)
        ..quadraticBezierTo(h.dx - 25 * hs, h.dy - 27 * hs, h.dx - 4 * hs, h.dy - 34 * hs)
        ..quadraticBezierTo(h.dx + 19 * hs, h.dy - 37 * hs, h.dx + 22 * hs, h.dy - 18 * hs)
        ..quadraticBezierTo(h.dx + 23 * hs, h.dy - 7 * hs, h.dx + 14 * hs, h.dy - 5 * hs)
        ..quadraticBezierTo(h.dx, h.dy - 10 * hs, h.dx - 22 * hs, h.dy - 4 * hs)
        ..close();
      canvas.drawPath(
        wrap,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0.32, -0.45),
            radius: 1.08,
            colors: <Color>[
              _lighten(accent, 0.38),
              accent,
              _darken(accent, 0.42),
            ],
          ).createShader(wrap.getBounds()),
      );
      // Sculpted cloth fold ridges (bright top + dark valley).
      for (int i = 0; i < 3; i++) {
        final Rect fr = Rect.fromCenter(
          center: Offset(h.dx - 2 * hs, h.dy - (9 + i * 3.5) * hs),
          width: (41 - i * 7) * hs,
          height: (33 - i * 6) * hs,
        );
        canvas.drawArc(
          fr,
          math.pi * 1.12,
          math.pi * 0.76,
          false,
          Paint()
            ..color = _darken(accent, 0.42).withValues(alpha: 0.65)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.0 * hs,
        );
        canvas.drawArc(
          fr.shift(Offset(0, -1.6 * hs)),
          math.pi * 1.16,
          math.pi * 0.66,
          false,
          Paint()
            ..color = _lighten(accent, 0.42).withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8 * hs,
        );
      }
      // Shaded plume feather.
      final double sway = math.sin(frame * 0.14) * 2.4;
      final Path plume = Path()
        ..moveTo(h.dx + 10 * hs, h.dy - 24 * hs)
        ..quadraticBezierTo(h.dx + (16 + sway) * hs, h.dy - 41 * hs,
            h.dx + (25 + sway) * hs, h.dy - 43 * hs)
        ..quadraticBezierTo(h.dx + (15 + sway) * hs, h.dy - 33 * hs,
            h.dx + 13 * hs, h.dy - 23 * hs)
        ..close();
      canvas.drawPath(
        plume,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: <Color>[accent, _lighten(accent, 0.62)],
          ).createShader(plume.getBounds()),
      );
      // Faceted front jewel sphere in gold bezel.
      final Offset jw = h + Offset(10 * hs, -20 * hs);
      _sphere3D(canvas, jw, 5.4 * hs, const Color(0xFFFFCA42), spec: 0.65, rim: 0.1);
      _sphere3D(canvas, jw, 3.6 * hs, _c(def.projectileColor),
          spec: 0.78, rim: 0.25, outline: false);
      break;

    case Accessory.cap:
      hairCap();
      final Path dome = Path()
        ..moveTo(h.dx - 18.5 * hs, h.dy - 7 * hs)
        ..arcToPoint(Offset(h.dx + 17.5 * hs, h.dy - 8 * hs),
            radius: Radius.circular(19.5 * hs), clockwise: true)
        ..close();
      canvas.drawPath(
        dome,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0.32, -0.55),
            radius: 1.1,
            colors: <Color>[
              _lighten(accent, 0.42),
              accent,
              _darken(accent, 0.42),
            ],
          ).createShader(dome.getBounds()),
      );
      canvas.drawArc(
        Rect.fromCenter(center: h + Offset(0, -8 * hs), width: 30 * hs, height: 30 * hs),
        math.pi * 1.15,
        math.pi * 0.7,
        false,
        Paint()
          ..color = _darken(accent, 0.36).withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8 * hs,
      );
      // Top glossy button sphere.
      _sphere3D(canvas, h + Offset(0, -24.5 * hs), 3.6 * hs, _darken(accent, 0.1),
          spec: 0.55, rim: 0.12);
      // Extruded curved 3D visor (dark underside + bright top lip).
      final Rect visorBot =
          Rect.fromCenter(center: h + Offset(20 * hs, -4.5 * hs), width: 27 * hs, height: 8.5 * hs);
      canvas.drawOval(visorBot, Paint()..color = _darken(accent, 0.55));
      final Rect visorTop =
          Rect.fromCenter(center: h + Offset(20 * hs, -6.5 * hs), width: 27 * hs, height: 8.5 * hs);
      canvas.drawOval(
        visorTop,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[_lighten(accent, 0.25), accent, _darken(accent, 0.34)],
          ).createShader(visorTop),
      );
      canvas.drawOval(
        visorTop,
        Paint()
          ..color = _outlineOf(accent)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3 * hs,
      );
      break;

    case Accessory.headband:
      hairCap();
      // Fluttering shaded ribbon tails behind.
      for (int i = 0; i < 2; i++) {
        final double fl = math.sin(frame * 0.26 + i * 1.6) * 5;
        final Path tail = Path()
          ..moveTo(h.dx - 16 * hs, h.dy + (-9 + i * 5) * hs)
          ..quadraticBezierTo(h.dx - 30 * hs, h.dy + (-4 + i * 7 + fl) * hs,
              h.dx - 39 * hs, h.dy + (8 + i * 9 + fl) * hs)
          ..lineTo(h.dx - 29 * hs, h.dy + (10 + i * 8 + fl) * hs)
          ..quadraticBezierTo(h.dx - 24 * hs, h.dy + (2 + i * 6) * hs,
              h.dx - 14 * hs, h.dy + (-3 + i * 5) * hs)
          ..close();
        final Color tc = i == 0 ? accent : _darken(accent, 0.2);
        canvas.drawPath(
          tail,
          Paint()
            ..shader = LinearGradient(
              colors: <Color>[_lighten(tc, 0.24), _darken(tc, 0.34)],
            ).createShader(tail.getBounds()),
        );
      }
      // Wrapped 3D band.
      final Path band = Path()
        ..moveTo(h.dx - 17.5 * hs, h.dy - 13 * hs)
        ..quadraticBezierTo(h.dx, h.dy - 19 * hs, h.dx + 16.5 * hs, h.dy - 12 * hs)
        ..lineTo(h.dx + 15.5 * hs, h.dy - 4 * hs)
        ..quadraticBezierTo(h.dx, h.dy - 10 * hs, h.dx - 16.5 * hs, h.dy - 5 * hs)
        ..close();
      canvas.drawPath(
        band,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: <Color>[_darken(accent, 0.36), accent, _lighten(accent, 0.34), _darken(accent, 0.16)],
          ).createShader(band.getBounds()),
      );
      canvas.drawPath(
        band,
        Paint()
          ..color = _outlineOf(accent)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.35 * hs,
      );
      _sphere3D(canvas, h + Offset(3 * hs, -12 * hs), 3.6 * hs,
          const Color(0xFFFFFFFF), spec: 0.7, rim: 0.1, outline: false);
      break;

    case Accessory.headset:
      hairCap();
      // Glossy tubular arc.
      canvas.drawArc(
        Rect.fromCircle(center: h + Offset(0, -1 * hs), radius: r + 2.6 * hs),
        math.pi * 0.95,
        math.pi * 1.05,
        false,
        Paint()
          ..color = const Color(0xFF28242C)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.8 * hs,
      );
      canvas.drawArc(
        Rect.fromCircle(center: h + Offset(0, -2 * hs), radius: r + 3.2 * hs),
        math.pi * 1.05,
        math.pi * 0.85,
        false,
        Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.38)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8 * hs,
      );
      // Padded 3D oval ear cup + metallic accent shell.
      final Offset ec = h + Offset(-7 * hs, 1 * hs);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: ec + Offset(-1.8 * hs, 0), width: 13.5 * hs, height: 18 * hs),
            Radius.circular(6 * hs)),
        Paint()..color = const Color(0xFF26222B),
      );
      final Rect shell = Rect.fromCenter(center: ec, width: 12.5 * hs, height: 16.5 * hs);
      canvas.drawRRect(
        RRect.fromRectAndRadius(shell, Radius.circular(5.5 * hs)),
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0.35, -0.45),
            colors: <Color>[_lighten(accent, 0.5), accent, _darken(accent, 0.45)],
          ).createShader(shell),
      );
      _sphere3D(canvas, ec, 3.6 * hs, const Color(0xFFFFFFFF),
          spec: 0.75, rim: 0.1, outline: false);
      // Mic boom + 3D foam tip sphere.
      final Path mic = Path()
        ..moveTo(h.dx - 6 * hs, h.dy + 9 * hs)
        ..quadraticBezierTo(h.dx + 6 * hs, h.dy + 17 * hs, h.dx + 15 * hs, h.dy + 12 * hs);
      canvas.drawPath(
        mic,
        Paint()
          ..color = const Color(0xFF3A343E)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2 * hs
          ..strokeCap = StrokeCap.round,
      );
      _sphere3D(canvas, h + Offset(16 * hs, 12 * hs), 3.7 * hs,
          const Color(0xFF2D2832), spec: 0.35, rim: 0.22);
      break;

    case Accessory.bun:
      hairCap();
      final Offset bc = h + Offset(-11 * hs, -17 * hs);
      _sphere3D(canvas, bc, 10.0 * hs, hair, spec: 0.44, rim: 0.22, shadow: 0.45);
      canvas.drawArc(
        Rect.fromCircle(center: bc, radius: 5.8 * hs),
        0.4,
        3.6,
        false,
        Paint()
          ..color = _lighten(hair, 0.42).withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9 * hs,
      );
      _glasses3D(canvas, h, hs, cam, round: true);
      break;

    case Accessory.crown:
      hairCap();
      canvas.save();
      canvas.translate(h.dx - 1 * hs, h.dy - 19 * hs);
      canvas.rotate(s.lying ? 0.35 : -0.06);
      // Dark velvet inner back rim for 3D hollow depth.
      canvas.drawOval(
        Rect.fromCenter(center: Offset(0, -1 * hs), width: 36 * hs, height: 11 * hs),
        Paint()..color = const Color(0xFF4A1818),
      );
      final Path crown = Path()
        ..moveTo(-19 * hs, 6 * hs)
        ..lineTo(-19 * hs, -10 * hs)
        ..lineTo(-10 * hs, -1 * hs)
        ..lineTo(-4 * hs, -16 * hs)
        ..lineTo(3 * hs, -3 * hs)
        ..lineTo(10 * hs, -17 * hs)
        ..lineTo(16 * hs, -4 * hs)
        ..lineTo(20 * hs, -11 * hs)
        ..lineTo(20 * hs, 6 * hs)
        ..close();
      canvas.drawPath(
        crown,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: <Color>[
              Color(0xFFD18A18),
              Color(0xFFFFD866),
              Color(0xFFFFF1A8),
              Color(0xFFD4921D),
            ],
          ).createShader(crown.getBounds()),
      );
      // Metallic base band bevel.
      final Rect band = Rect.fromLTWH(-19 * hs, 1 * hs, 39 * hs, 5.5 * hs);
      canvas.drawRect(
        band,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFFFFE585), Color(0xFFC47A12)],
          ).createShader(band),
      );
      canvas.drawPath(
        crown,
        Paint()
          ..color = const Color(0xFF5C3806)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.45 * hs
          ..strokeJoin = StrokeJoin.round,
      );
      // Faceted ruby/accent gem spheres.
      for (int i = 0; i < 3; i++) {
        _sphere3D(
          canvas,
          Offset((-11 + i * 11) * hs, (-3 - (i == 1 ? 3 : 0)) * hs),
          3.4 * hs,
          accent,
          spec: 0.78,
          rim: 0.2,
          outline: false,
        );
      }
      canvas.restore();
      break;

    case Accessory.bat:
    case Accessory.slipper:
      hairCap();
      if (def.accessory == Accessory.bat) {
        canvas.drawArc(
          Rect.fromCircle(center: h, radius: r - 1 * hs),
          math.pi * 1.08,
          math.pi * 0.84,
          false,
          Paint()
            ..color = _lighten(accent, 0.14)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.6 * hs,
        );
      }
      break;

    case Accessory.laptopBag:
      hairCap();
      _glasses3D(canvas, h, hs, cam, round: false);
      break;
  }
}

void _glasses3D(
  Canvas canvas,
  Offset h,
  double hs,
  _Cam cam, {
  required bool round,
}) {
  final _V3 lv = cam.rot(const _V3(8.0, -2.0, 12.6));
  final Offset lc = h + Offset(lv.x * hs, lv.y * hs);
  final Paint framePaint = Paint()
    ..color = const Color(0xFF2B221B)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4 * hs;
  final Rect lens = round
      ? Rect.fromCircle(center: lc, radius: 8.2 * hs)
      : Rect.fromCenter(center: lc, width: 16 * hs, height: 13 * hs);
  // Subtle translucent lens gradient with diagonal glint.
  final Paint lensFill = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[
        const Color(0xFFFFFFFF).withValues(alpha: 0.42),
        const Color(0xFF9AD4FF).withValues(alpha: 0.16),
        const Color(0xFFFFFFFF).withValues(alpha: 0.28),
      ],
    ).createShader(lens);
  if (round) {
    canvas.drawOval(lens, lensFill);
    canvas.drawOval(lens, framePaint);
  } else {
    final RRect rr = RRect.fromRectAndRadius(lens, Radius.circular(3.2 * hs));
    canvas.drawRRect(rr, lensFill);
    canvas.drawRRect(rr, framePaint);
  }
  canvas.drawLine(h + Offset(0, -5 * hs), h + Offset(-12 * hs, -6 * hs), framePaint);
  canvas.drawLine(h + Offset(15 * hs, -6 * hs), h + Offset(17.5 * hs, -5 * hs), framePaint);
}

// ---------------------------------------------------------------------------
// 3D Energy effects around the fighter
// ---------------------------------------------------------------------------

void _drawAura(Canvas canvas, FighterDef def, _Skeleton s, _Cam cam, int frame) {
  final Color energy = _c(def.projectileColor);
  final double strength = s.aura;
  final _P2 ph = cam.project(_V3(s.hip.dx, -78, 0));
  final double es = ph.s;
  // Soft volumetric glow shell.
  final Rect glowRect = Rect.fromCenter(center: ph.pos, width: 160 * es, height: 205 * es);
  canvas.drawOval(
    glowRect,
    Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          _lighten(energy, 0.4).withValues(alpha: 0.34 * strength),
          energy.withValues(alpha: 0.16 * strength),
          energy.withValues(alpha: 0.0),
        ],
        stops: const <double>[0.0, 0.55, 1.0],
      ).createShader(glowRect),
  );
  // Flame ribbons.
  for (int i = 0; i < 9; i++) {
    final double t = i / 8;
    final double baseX = s.hip.dx - 40 + t * 80;
    final double flicker = 0.72 + 0.28 * math.sin(frame * 0.55 + i * 2.39);
    final double height = (62 + 74 * math.sin(t * math.pi)) * strength * flicker;
    final double sway = math.sin(frame * 0.3 + i * 1.7) * 7;
    final Path flame = Path()
      ..moveTo(baseX - 13, 2)
      ..quadraticBezierTo(baseX - 15, -height * 0.55, baseX + sway, -height)
      ..quadraticBezierTo(baseX + 15, -height * 0.55, baseX + 13, 2)
      ..close();
    canvas.drawPath(
      flame,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: <Color>[
            _lighten(energy, 0.6).withValues(alpha: 0.58 * strength),
            energy.withValues(alpha: 0.34 * strength),
            energy.withValues(alpha: 0.0),
          ],
        ).createShader(flame.getBounds()),
    );
  }
  // Rising glowing ember spheres.
  for (int i = 0; i < 10; i++) {
    final double phase = (frame * 0.022 + i * 0.137) % 1.0;
    final double x =
        s.hip.dx - 42 + ((i * 37) % 84) + math.sin(frame * 0.2 + i * 2.1) * 5;
    final double y = -phase * 165;
    canvas.drawCircle(
      Offset(x, y),
      (3.0 * (1 - phase) + 0.9) * es,
      Paint()
        ..color = _lighten(energy, 0.5)
            .withValues(alpha: 0.85 * strength * (1 - phase)),
    );
  }
  // Perspective ground energy ring.
  canvas.drawOval(
    Rect.fromCenter(center: Offset(s.hip.dx, 3), width: 124 * es, height: 24 * es),
    Paint()
      ..color = _lighten(energy, 0.3).withValues(alpha: 0.62 * strength)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5 * es,
  );
}

void _drawShield3D(
  Canvas canvas,
  FighterDef def,
  _Skeleton s,
  _Cam cam,
  int frame,
) {
  final Color accent = _c(def.accentColor);
  final _P2 pc = cam.project(_V3(s.chest.dx + 16, s.chest.dy + 8, 8));
  final double ss = pc.s;
  final double rad = 54 * ss;
  final double pulse = 0.78 + 0.22 * math.sin(frame * 0.3);
  final double alpha = (s.shieldHit ? 0.95 : 0.62) * pulse;

  // Translucent 3D holographic hemisphere fill.
  canvas.drawArc(
    Rect.fromCircle(center: pc.pos, radius: rad),
    -1.28,
    2.56,
    true,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.35, -0.35),
        colors: <Color>[
          const Color(0xFFFFFFFF).withValues(alpha: alpha * 0.34),
          accent.withValues(alpha: alpha * 0.26),
          accent.withValues(alpha: 0.02),
        ],
      ).createShader(Rect.fromCircle(center: pc.pos, radius: rad)),
  );
  // Crisp outer glowing edge + curved meridian line.
  canvas.drawArc(
    Rect.fromCircle(center: pc.pos, radius: rad),
    -1.28,
    2.56,
    false,
    Paint()
      ..color = accent.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s.shieldHit ? 7.5 : 5.5) * ss
      ..strokeCap = StrokeCap.round,
  );
  canvas.drawArc(
    Rect.fromCenter(center: pc.pos + Offset(rad * 0.25, 0), width: rad * 0.95, height: rad * 1.85),
    -1.22,
    2.44,
    false,
    Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: alpha * 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * ss,
  );
  if (s.shieldHit) {
    final double ripple = (frame % 12) / 12;
    canvas.drawCircle(
      pc.pos + Offset(52 * ss, 0),
      (8 + ripple * 28) * ss,
      Paint()
        ..color = _lighten(accent, 0.35).withValues(alpha: 0.65 * (1 - ripple))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * ss,
    );
  }
}

void _drawOrbBack(Canvas canvas, FighterDef def, _Skeleton s, _Cam cam, int frame) {
  final Color energy = _c(def.projectileColor);
  final _P2 c = cam.project(_V3(
    (s.nearHand.dx + s.farHand.dx) * 0.5 + 8,
    (s.nearHand.dy + s.farHand.dy) * 0.5 - 2,
    (s.nearHandZ + s.farHandZ) * 0.5,
  ));
  final double r = (10 + 17 * s.orb) * c.s;
  // Soft outer glow halo + back half of orbital ring.
  canvas.drawCircle(
    c.pos,
    r * 2.2,
    Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          energy.withValues(alpha: 0.45),
          energy.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: c.pos, radius: r * 2.2)),
  );
  canvas.save();
  canvas.translate(c.pos.dx, c.pos.dy);
  canvas.rotate(-0.42);
  canvas.drawArc(
    Rect.fromCenter(center: Offset.zero, width: r * 2.9, height: r * 0.92),
    math.pi,
    math.pi,
    false,
    Paint()
      ..color = _lighten(energy, 0.45).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * c.s,
  );
  canvas.restore();
}

void _drawOrbFront(Canvas canvas, FighterDef def, _Skeleton s, _Cam cam, int frame) {
  final Color energy = _c(def.projectileColor);
  final _P2 c = cam.project(_V3(
    (s.nearHand.dx + s.farHand.dx) * 0.5 + 8,
    (s.nearHand.dy + s.farHand.dy) * 0.5 - 2,
    (s.nearHandZ + s.farHandZ) * 0.5,
  ));
  final double r = (10 + 17 * s.orb + math.sin(frame * 0.5) * 1.8) * c.s;
  _sphere3D(canvas, c.pos, r, energy, spec: 0.72, rim: 0.42, shadow: 0.25, outline: false);
  canvas.drawCircle(c.pos, r * 0.42, Paint()..color = const Color(0xFFFFFFFF));

  // Front half of tilted 3D orbital ring.
  canvas.save();
  canvas.translate(c.pos.dx, c.pos.dy);
  canvas.rotate(-0.42);
  canvas.drawArc(
    Rect.fromCenter(center: Offset.zero, width: r * 2.9, height: r * 0.92),
    0,
    math.pi,
    false,
    Paint()
      ..color = _lighten(energy, 0.75).withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0 * c.s
      ..strokeCap = StrokeCap.round,
  );
  canvas.restore();

  // Orbiting 3D sparkle spheres.
  for (int i = 0; i < 6; i++) {
    final double a = frame * 0.16 + i * math.pi / 3;
    final Offset p =
        c.pos + Offset(math.cos(a) * r * 1.48, math.sin(a) * r * 0.62);
    final double ps = 0.7 + 0.45 * math.sin(a);
    _sphere3D(canvas, p, 2.5 * c.s * ps, _lighten(energy, 0.6),
        spec: 0.8, rim: 0.0, outline: false);
  }
}

void _drawSpeedLines(Canvas canvas, _Skeleton s, _Cam cam, int frame) {
  final Offset origin2D = s.nearFoot.dy < -40 ? s.nearFoot : s.nearHand;
  final _P2 o = cam.project(_V3(origin2D.dx, origin2D.dy, 12));
  for (int i = 0; i < 4; i++) {
    final double y = o.pos.dy + (-16 + i * 11) * o.s;
    final double len = (28 + ((frame * 7 + i * 13) % 24)) * o.s;
    final Offset start = Offset(o.pos.dx - 18 * o.s - len, y);
    final Offset end = Offset(o.pos.dx - 18 * o.s, y);
    canvas.drawLine(
      start,
      end,
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[
            const Color(0xFFFFFFFF).withValues(alpha: 0.0),
            const Color(0xFFFFFFFF).withValues(alpha: 0.65),
          ],
        ).createShader(Rect.fromPoints(start, end))
        ..strokeWidth = 3.2 * o.s
        ..strokeCap = StrokeCap.round,
    );
  }
}

void _drawSweat(Canvas canvas, _V3 head3, _Cam cam, int frame) {
  final _P2 ph = cam.project(head3);
  final double hs = ph.s;
  for (int i = 0; i < 3; i++) {
    final double phase = (frame * 0.03 + i * 0.37) % 1.0;
    final double dir = i.isEven ? 1 : -1;
    final Offset p = ph.pos +
        Offset(dir * (14 + phase * 22) * hs,
            (-12 - phase * 14 + phase * phase * 26) * hs);
    final double alpha = 0.9 * (1 - phase);
    final Path drop = Path()
      ..moveTo(p.dx, p.dy - 5 * hs)
      ..quadraticBezierTo(p.dx + 3.8 * hs, p.dy + 1 * hs, p.dx, p.dy + 4.6 * hs)
      ..quadraticBezierTo(p.dx - 3.8 * hs, p.dy + 1 * hs, p.dx, p.dy - 5 * hs)
      ..close();
    canvas.drawPath(
      drop,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.3, -0.3),
          colors: <Color>[
            const Color(0xFFFFFFFF).withValues(alpha: alpha),
            const Color(0xFF66C7F4).withValues(alpha: alpha),
          ],
        ).createShader(drop.getBounds()),
    );
  }
}

void _drawDizzyStars(Canvas canvas, _V3 head3, _Cam cam, int frame, bool ko) {
  final _P2 ph = cam.project(head3);
  final double hs = ph.s;
  final int count = ko ? 3 : 2;
  for (int i = 0; i < count; i++) {
    final double a = frame * 0.09 + i * (math.pi * 2 / count);
    final double depthScale = 0.78 + 0.32 * math.sin(a);
    final Offset p =
        ph.pos + Offset(math.cos(a) * 28 * hs, (-25 + math.sin(a) * 8) * hs);
    _miniStar3D(canvas, p, 8.0 * hs * depthScale, frame * 0.06 + i);
  }
}

void _miniStar3D(Canvas canvas, Offset center, double r, double rotation) {
  final Path p = Path();
  for (int i = 0; i < 10; i++) {
    final double rad = i.isEven ? r : r * 0.46;
    final double a = rotation - math.pi / 2 + i * math.pi / 5;
    final Offset pt = center + Offset(math.cos(a) * rad, math.sin(a) * rad);
    if (i == 0) {
      p.moveTo(pt.dx, pt.dy);
    } else {
      p.lineTo(pt.dx, pt.dy);
    }
  }
  p.close();
  canvas.drawPath(
    p,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(0.3, -0.35),
        colors: <Color>[
          Color(0xFFFFF4A8),
          Color(0xFFFFC53D),
          Color(0xFFD98712),
        ],
      ).createShader(p.getBounds()),
  );
  canvas.drawPath(
    p,
    Paint()
      ..color = const Color(0xFF5C3806)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeJoin = StrokeJoin.round,
  );
}

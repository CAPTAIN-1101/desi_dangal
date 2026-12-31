import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:desi_dangal/data/fighters.dart';
import 'package:desi_dangal/game/engine/engine.dart';
import 'package:desi_dangal/game/render/lighting/shading.dart';
import 'package:desi_dangal/game/render/lighting/shadows.dart';
import 'package:desi_dangal/game/render/lighting/stage_lighting.dart';
import 'package:desi_dangal/game/render/lighting/surface_material.dart';
import 'package:desi_dangal/game/render/lighting/vec3.dart';

/// Stylized-realistic 3D fighter painter for DESI DANGAL.
///
/// Renders ~158px tall adult-proportioned fighters standing with feet at
/// (`f.x`, `f.y`) in logical arena coordinates (960x540, ground y=460). Uses
/// per-archetype athletic builds, anatomical bezier muscle limbs, subsurface
/// skin shading, rim lighting, sculpted jaws/noses/lips/almond eyes, layered
/// cloth drapery, and 3D perspective yaw projection. Zero external assets.

const double _groundY = 460;
const double _fov = 560;
const double _pivotY = -88;
const Color _subsurfaceWarm = Color(0xFF7B2E1A);

// Active lighting while a fighter is being painted (set by [paintFighter],
// already mirrored for fighters facing left). The detail colours below are
// derived from it so every highlight, rim and shadow follows the stage.
StageLighting _lighting = StageLighting.studio;
LightRig get _rig => _lighting.rig;
Color _shadowTint = const Color(0xFF1A1424);
Color _warmLight = const Color(0xFFFFF4DE);
Color _coolRim = const Color(0xFFBFDFFF);

void _useLighting(StageLighting l) {
  _lighting = l;
  _warmLight = Color.lerp(l.rig.strongestKey.color, const Color(0xFFFFFFFF), 0.5)!;
  _coolRim = l.rig.rim.color;
  _shadowTint = Color.lerp(l.rig.ambientGround, const Color(0xFF0A0810), 0.7)!;
}

/// Screen-space (y down) direction toward the strongest key light.
Offset get _keyScreenDir {
  final Vec3 l = _rig.strongestKey.dir;
  final Offset d = Offset(l.x, -l.y);
  return d.distance < 1e-6 ? const Offset(1, 0) : d / d.distance;
}

Color _c(int argb) => Color(argb);

Color _darken(Color c, double f) =>
    Color.lerp(c, _shadowTint, f.clamp(0.0, 1.0).toDouble())!;

/// Realistic skin shadow shifts slightly warm-red/umber (subsurface scattering).
Color _skinShadow(Color c, double f) {
  final double t = f.clamp(0.0, 1.0).toDouble();
  final Color warm = Color.lerp(c, _subsurfaceWarm, (t * 0.65).clamp(0.0, 0.55))!;
  return Color.lerp(warm, _shadowTint, (t * 0.62).clamp(0.0, 0.72))!;
}

Color _lighten(Color c, double f) =>
    Color.lerp(c, _warmLight, f.clamp(0.0, 1.0).toDouble())!;

Color _rim(Color c, [double f = 0.52]) =>
    Color.lerp(c, _coolRim, f.clamp(0.0, 1.0).toDouble())!;

/// Ultra-subtle tinted edge (keeps silhouettes clean without cartoon black ink).
Color _edgeTint(Color c) => _darken(c, 0.70).withValues(alpha: 0.42);

Rect _safeRect(Rect r) {
  if (r.width >= 1 && r.height >= 1) return r;
  return Rect.fromCenter(center: r.center, width: math.max(1, r.width), height: math.max(1, r.height));
}

double _clamp01(double v) => v.isNaN ? 0 : v.clamp(0.0, 1.0).toDouble();

double _lerp(double a, double b, double t) => a + (b - a) * t;

Offset _lerpO(Offset a, Offset b, double t) =>
    Offset(_lerp(a.dx, b.dx, t), _lerp(a.dy, b.dy, t));

double _easeOut(double t) => 1 - math.pow(1 - _clamp01(t), 3).toDouble();

double _attackCurve(int stateFrames, int totalFrames) {
  final double p = _clamp01(stateFrames / totalFrames);
  if (p < 0.28) return _easeOut(p / 0.28);
  if (p < 0.55) return 1;
  final double q = (p - 0.55) / 0.45;
  return 1 - (q * q * (3 - 2 * q));
}

// ---------------------------------------------------------------------------
// Per-fighter athletic build & 3D projection
// ---------------------------------------------------------------------------

class _Build {
  final double shoulder;
  final double waist;
  final double limb;
  final double head;
  final bool stubble;
  final bool moustache;
  final bool beard;
  final bool silverHair;

  const _Build({
    this.shoulder = 1.0,
    this.waist = 1.0,
    this.limb = 1.0,
    this.head = 1.0,
    this.stubble = false,
    this.moustache = false,
    this.beard = false,
    this.silverHair = false,
  });
}

_Build _buildOf(FighterDef def) {
  switch (def.id) {
    case 'pehelwan':
      return const _Build(shoulder: 1.28, waist: 1.12, limb: 1.24, head: 1.0, moustache: true);
    case 'bhai-sahab':
      return const _Build(shoulder: 1.20, waist: 1.10, limb: 1.12, head: 1.02, moustache: true, beard: true);
    case 'cricket-captain':
      return const _Build(shoulder: 1.10, waist: 0.96, limb: 1.05, head: 0.98, stubble: true);
    case 'news-anchor':
      return const _Build(shoulder: 0.90, waist: 0.84, limb: 0.90, head: 0.96);
    case 'yoga-guru':
      return const _Build(shoulder: 0.92, waist: 0.86, limb: 0.90, head: 0.96);
    case 'dadi-ji':
      return const _Build(shoulder: 0.96, waist: 1.04, limb: 0.95, head: 0.98, silverHair: true);
    case 'tech-bro':
      return const _Build(shoulder: 0.96, waist: 0.92, limb: 0.94, head: 0.98, stubble: true, moustache: true);
    case 'auto-raja':
      return const _Build(shoulder: 1.00, waist: 0.94, limb: 0.98, head: 0.98, stubble: true);
    default: // chaiwala
      return const _Build(shoulder: 1.04, waist: 0.96, limb: 1.02, head: 0.98, stubble: true);
  }
}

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
  final double z;
  final double s;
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
    final double s = (_fov / math.max(200.0, _fov - rz)).clamp(0.72, 1.36);
    return _P2(Offset(rx * s, _pivotY + (v.y - _pivotY) * s), rz, s);
  }

  _V3 rot(_V3 v) => _V3(
        v.x * cosY + v.z * sinY,
        v.y,
        -v.x * sinY + v.z * cosY,
      );
}

enum _Expr { normal, angry, grit, hurt, ko, happy, focused }

class _Skeleton {
  Offset hip = const Offset(0, -80);
  Offset chest = const Offset(3, -120);
  Offset head = const Offset(6, -144);
  Offset nearHand = const Offset(30, -110);
  Offset farHand = const Offset(18, -98);
  Offset nearFoot = const Offset(20, 0);
  Offset farFoot = const Offset(-22, 0);
  double nearHandZ = 18;
  double farHandZ = -17;
  double nearFootZ = 11;
  double farFootZ = -11;
  double lean = 0.08;
  double headTilt = 0;
  double aura = 0;
  double orb = 0;
  double flash = 0;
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
  StageLighting lighting = StageLighting.studio,
  bool softShadows = false,
}) {
  _useLighting(f.facing >= 0 ? lighting : lighting.mirrored());
  try {
    _paintFighter(canvas, f, frame, yaw, softShadows ? lighting : null);
  } finally {
    _useLighting(StageLighting.studio);
  }
}

/// [castLighting] (unmirrored, world space) switches on soft cast shadows.
void _paintFighter(Canvas canvas, FighterEntity f, int frame, double yaw, StageLighting? castLighting) {
  final FighterDef def = f.def;
  final _Build build = _buildOf(def);
  final double fx = f.x.toDouble();
  final double fy = f.y.toDouble();
  final double facing = f.facing >= 0 ? 1.0 : -1.0;
  final bool down =
      f.state == FighterState.knockdown || f.state == FighterState.ko;
  final _Skeleton s = _pose(f, frame);
  final _Cam cam = _Cam(down ? yaw * 0.25 : yaw);

  // Soft directional floor shadow + tight contact AO beneath grounded soles.
  final double heightAbove = (_groundY - fy).clamp(0.0, 320.0).toDouble();
  final double shadowScale = (1 - heightAbove / 440).clamp(0.32, 1.0).toDouble();
  final double shadowW = down ? 178.0 : 124.0 * shadowScale;
  final double shadowH = shadowW * 0.23;
  final Offset sc = Offset(fx + (down ? -facing * 6 : -8 * facing), _groundY + 6);
  final Rect shadowRect = Rect.fromCenter(center: sc, width: shadowW * 1.25, height: shadowH * 1.35);
  if (castLighting != null) {
    Offset w(Offset local) => Offset(fx + facing * local.dx, fy + local.dy);
    paintCastShadows(
      canvas,
      <ShadowCapsule>[
        ShadowCapsule(w(s.hip), w(s.nearFoot), 9),
        ShadowCapsule(w(s.hip), w(s.farFoot), 9),
        ShadowCapsule(w(s.chest), w(s.nearHand), 6),
        ShadowCapsule(w(s.chest), w(s.farHand), 6),
        ShadowCapsule(w(s.hip), w(s.chest), 22),
        ShadowCapsule(w(s.head), w(s.head), 15),
      ],
      _groundY,
      castLighting,
    );
  }
  {
    // Soft ambient-occlusion pool under the body (full strength on Low,
    // where it is the only shadow; lighter under High's cast shadows).
    final double ao = castLighting != null ? 0.45 : 1.0;
    canvas.drawOval(
      shadowRect,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            _shadowTint.withValues(alpha: 0.62 * shadowScale * ao),
            _shadowTint.withValues(alpha: 0.28 * shadowScale * ao),
            _shadowTint.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.55, 1.0],
        ).createShader(shadowRect),
    );
  }
  if (!down && heightAbove < 18) {
    final double aoA = (1 - heightAbove / 18) * 0.58;
    for (final _V3 foot in <_V3>[
      _V3(s.farFoot.dx, s.farFoot.dy, s.farFootZ),
      _V3(s.nearFoot.dx, s.nearFoot.dy, s.nearFootZ),
    ]) {
      if (foot.y > -6) {
        final _P2 fp = cam.project(foot);
        final Offset c = Offset(fx + facing * (fp.pos.dx + 4), _groundY + 5 + fp.z * 0.16);
        final Rect r = Rect.fromCenter(center: c, width: 34 * fp.s, height: 9.5 * fp.s);
        canvas.drawOval(
          r,
          Paint()
            ..shader = RadialGradient(
              colors: <Color>[
                _shadowTint.withValues(alpha: aoA),
                _shadowTint.withValues(alpha: 0.0),
              ],
            ).createShader(r),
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
    _drawBody(canvas, def, build, f, s, cam, frame);
    canvas.drawRect(
      const Rect.fromLTWH(-130, -215, 260, 230),
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: s.flash * 0.68)
        ..blendMode = BlendMode.srcIn,
    );
    canvas.restore();
  } else {
    _drawBody(canvas, def, build, f, s, cam, frame);
  }
  canvas.restore();
}

// ---------------------------------------------------------------------------
// Pose computation (preserves exact combat hitbox timing & adult height)
// ---------------------------------------------------------------------------

_Skeleton _pose(FighterEntity f, int frame) {
  final _Skeleton s = _Skeleton();
  final int sf = f.stateFrames;
  final double bounce = math.sin(frame * 0.11) * 2.2;

  void setTorso(double hipX, double hipY, double lean, [double tilt = 0]) {
    s.hip = Offset(hipX, hipY);
    s.lean = lean;
    s.headTilt = tilt;
    s.chest = s.hip + Offset(math.sin(lean) * 42, -math.cos(lean) * 42);
    final double headLean = lean + tilt;
    s.head = s.chest + Offset(math.sin(headLean) * 24, -math.cos(headLean) * 24);
  }

  void guardHands(double bob) {
    s.nearHand = s.chest + Offset(31, 8 + bob);
    s.farHand = s.chest + Offset(19, 16 - bob);
  }

  switch (f.state) {
    case FighterState.idle:
      setTorso(0, -80 + bounce * 0.55, 0.08);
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
      s.nearHand = s.chest + const Offset(28, 14);
      s.farHand = s.chest + const Offset(18, 24);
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
      setTorso(9 * e, -79, 0.08 + 0.30 * e, -0.06 * e);
      s.nearHand = _lerpO(s.chest + const Offset(31, 8),
          s.chest + const Offset(70, 0), e);
      s.nearHandZ = 18 + 14 * e;
      s.farHand = s.chest + const Offset(15, 16);
      s.nearFoot = Offset(20 + 10 * e, 0);
      s.farFoot = const Offset(-24, 0);
      s.expr = _Expr.grit;
      s.speedLines = e > 0.65;
      break;

    case FighterState.kick:
      final double e = _attackCurve(sf, f.currentMove == MoveKind.sweep ? 36 : 25);
      if (f.currentMove == MoveKind.sweep) {
        setTorso(4 * e, -52, 0.30 * e + 0.08, -0.06 * e);
        s.nearFoot = _lerpO(const Offset(24, 0), const Offset(84, -4), e);
        s.nearFootZ = 11 + 12 * e;
        s.farFoot = const Offset(-26, 0);
        s.nearHand = s.chest + const Offset(-24, 26);
        s.farHand = s.chest + const Offset(22, 4);
        s.expr = _Expr.grit;
        s.speedLines = e > 0.65;
        break;
      }
      setTorso(-3 * e, -79 + 3 * e, 0.08 - 0.30 * e, 0.08 * e);
      final Offset kickTarget = Offset(82, -92 - math.sin(e * math.pi) * 12);
      s.nearFoot = _lerpO(const Offset(20, 0), kickTarget, e);
      s.nearFootZ = 11 + 16 * e;
      s.farFoot = const Offset(-8, 0);
      s.nearHand = _lerpO(s.chest + const Offset(31, 8),
          s.chest + const Offset(-30, 16), e);
      s.farHand = s.chest + const Offset(24, 2);
      s.expr = _Expr.grit;
      s.speedLines = e > 0.65;
      break;

    case FighterState.grab:
      final double e = _attackCurve(sf, 34);
      setTorso(8 * e, -78, 0.10 + 0.26 * e, -0.05 * e);
      s.nearHand = _lerpO(s.chest + const Offset(31, 8),
          s.chest + const Offset(56, 6), e);
      s.farHand = _lerpO(s.chest + const Offset(19, 16),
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
        s.nearHandZ = 18 + 14 * e;
        s.farHand = s.chest + const Offset(-16, 20);
        s.nearFoot = Offset(6 + 26 * e, -6 * math.sin(e * math.pi));
        s.farFoot = Offset(-30 + 18 * e, 0);
        s.speedLines = e > 0.4;
      } else {
        if (p < 0.58) {
          final double q = _easeOut(p / 0.58);
          setTorso(-2, -74 - q * 2, 0.20, 0.10);
          final Offset gather = s.chest + const Offset(26, 26);
          s.nearHand = _lerpO(s.chest + const Offset(31, 8), gather, q);
          s.farHand = _lerpO(s.chest + const Offset(19, 16), gather + const Offset(-4, 7), q);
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
      setTorso(0, -80 - rise * 7 + math.sin(frame * 0.3) * 1.6, 0.02, -0.22 * rise);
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
      s.nearHand = s.chest + const Offset(26, 18);
      s.farHand = s.chest + const Offset(26, -3);
      s.nearFoot = const Offset(22, 0);
      s.farFoot = const Offset(-24, 0);
      s.shield = true;
      s.expr = _Expr.focused;
      break;

    case FighterState.blockstun:
      final double decay = math.max(0.0, 1 - sf / 14);
      final double shakeX = math.sin(sf * 2.4) * 2.4 * decay;
      setTorso(-5 * decay + shakeX, -74, 0.20 - 0.14 * decay, 0.05);
      s.nearHand = s.chest + const Offset(26, 18);
      s.farHand = s.chest + const Offset(26, -3);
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
      final double settle = -math.sin(math.min(1.0, sf / 18) * math.pi) * 7;
      s.hip = Offset(-4, -17 + settle);
      s.chest = Offset(-44, -19 + settle);
      s.head = Offset(-72, -21 + settle);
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
// Realistic anatomical shading primitives (no focal cones, soft rim lights)
// ---------------------------------------------------------------------------

void _shadedOval(
  Canvas canvas,
  Offset center,
  double rx,
  double ry,
  Color base, {
  SurfaceMaterial material = SurfaceMaterials.cotton,
  double rim = 0.22,
  bool subtleEdge = true,
}) {
  if (rx <= 0.3 || ry <= 0.3) return;
  final Rect rect = Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);
  final List<Color> stops = ovalStops(base, material, _rig);
  canvas.drawOval(
    rect,
    Paint()
      ..shader = RadialGradient(
        center: ovalHighlight(_rig),
        radius: 1.25,
        colors: stops,
      ).createShader(rect),
  );
  final double rimAlpha = (rim * _rig.rim.intensity).clamp(0.0, 1.0).toDouble();
  if (rimAlpha > 0.02 && rx > 3.5) {
    // Arc on the side the rim light comes from (screen y points down).
    final double toward = math.atan2(-_rig.rim.dir.y, _rig.rim.dir.x);
    canvas.drawArc(
      Rect.fromCenter(center: center, width: rx * 1.88, height: ry * 1.88),
      toward - math.pi * 0.32,
      math.pi * 0.64,
      false,
      Paint()
        ..color = _rim(base).withValues(alpha: rimAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.9, rx * 0.09)
        ..strokeCap = StrokeCap.round,
    );
  }
  if (subtleEdge) {
    canvas.drawOval(
      rect,
      Paint()
        ..color = _edgeTint(base)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
  }
}

/// Sculpted anatomical muscle segment, shaded through its [material].
void _muscleLimb(
  Canvas canvas,
  Offset a,
  Offset b,
  double rA,
  double rB,
  double bulgeFront,
  double bulgeBack,
  Color base, {
  SurfaceMaterial material = SurfaceMaterials.cotton,
  double rim = 0.28,
}) {
  final Offset d = b - a;
  final double len = d.distance;
  if (len < 1.0) {
    _shadedOval(canvas, a, rA, rA, base, material: material, rim: rim);
    return;
  }
  final Offset u = d / len;
  // Across-normal pointing at the key light side.
  Offset n = Offset(-u.dy, u.dx);
  final Offset key = _keyScreenDir;
  if (n.dx * key.dx + n.dy * key.dy < 0) n = -n;

  final Offset pA1 = a + n * rA;
  final Offset pA2 = a - n * rA;
  final Offset pB1 = b + n * rB;
  final Offset pB2 = b - n * rB;
  final Offset midF = _lerpO(a, b, 0.36) + n * ((rA + rB) * 0.5 + bulgeFront);
  final Offset midB = _lerpO(a, b, 0.42) - n * ((rA + rB) * 0.5 + bulgeBack);
  final bool cw = (n.dx * u.dy - n.dy * u.dx) < 0;

  final Path path = Path()
    ..moveTo(pA1.dx, pA1.dy)
    ..quadraticBezierTo(midF.dx, midF.dy, pB1.dx, pB1.dy)
    ..arcToPoint(pB2, radius: Radius.circular(rB), clockwise: cw)
    ..quadraticBezierTo(midB.dx, midB.dy, pA2.dx, pA2.dy)
    ..arcToPoint(pA1, radius: Radius.circular(rA), clockwise: cw)
    ..close();

  final double rMid = (rA + rB) * 0.5 + math.max(bulgeFront, bulgeBack) * 0.5;
  final Offset mid = (a + b) * 0.5;
  final Offset gStart = mid + n * (rMid * 1.08);
  final Offset gEnd = mid - n * (rMid * 1.08);

  canvas.drawPath(
    path,
    Paint()
      ..shader = ui.Gradient.linear(
        gStart,
        gEnd,
        cylinderStops(base, material, _rig, n),
        const <double>[0.0, 0.25, 0.5, 0.75, 1.0],
      ),
  );

  // Specular ridge along the muscle belly; sharper materials shine more.
  final double ridgeAlpha = 0.35 * (1 - material.roughness);
  if (len > 10 && rMid > 3.5 && ridgeAlpha > 0.01) {
    const double t = 0.45;
    final Color ridge = shade(base, material, Vec3(n.dx * t, -n.dy * t, math.sqrt(1 - t * t)), _rig);
    final Offset ha = a + n * (rA * 0.48) + u * (len * 0.14);
    final Offset hb = b + n * (rB * 0.46) - u * (len * 0.18);
    canvas.drawLine(
      ha,
      hb,
      Paint()
        ..color = ridge.withValues(alpha: ridgeAlpha)
        ..strokeWidth = math.max(1.2, rMid * 0.22)
        ..strokeCap = StrokeCap.round,
    );
  }

  // Subtle rim edge along the shadow contour for crisp separation.
  canvas.drawLine(
    _lerpO(pA2, midB, 0.35),
    _lerpO(midB, pB2, 0.65),
    Paint()
      ..color = _rim(base).withValues(alpha: (rim * 0.85 * _rig.rim.intensity).clamp(0.0, 1.0).toDouble())
      ..strokeWidth = 1.15
      ..strokeCap = StrokeCap.round,
  );

  canvas.drawPath(
    path,
    Paint()
      ..color = _edgeTint(base)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..strokeJoin = StrokeJoin.round,
  );
}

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
  _Build build,
  FighterEntity f,
  _Skeleton s,
  _Cam cam,
  int frame,
) {
  final Color primary = _c(def.primaryColor);
  final Color secondary = _c(def.secondaryColor);
  final Color skin = _c(def.skinColor);
  final Color accent = _c(def.accentColor);
  final double healthRatio = f.maxHealth > 0 ? _clamp01(f.health / f.maxHealth) : 1.0;

  if (s.aura > 0.02) _drawAura(canvas, def, s, cam, frame);

  final double zSpan = (s.lying ? 6.0 : 14.5) * build.shoulder;
  final _V3 chest3 = _V3(s.chest.dx, s.chest.dy, 0);
  final _V3 hip3 = _V3(s.hip.dx, s.hip.dy, 0);
  final _V3 head3 = _V3(s.head.dx, s.head.dy, 0);

  final _V3 nearShoulder3 = _V3(s.chest.dx + 4, s.chest.dy + 2, zSpan);
  final _V3 farShoulder3 = _V3(s.chest.dx - 4, s.chest.dy + 2, -zSpan);
  final _V3 nearHip3 = _V3(s.hip.dx + 3, s.hip.dy + 3, zSpan * 0.72);
  final _V3 farHip3 = _V3(s.hip.dx - 3, s.hip.dy + 3, -zSpan * 0.72);

  final _V3 nearFoot3 = _V3(s.nearFoot.dx, s.nearFoot.dy, s.nearFootZ);
  final _V3 farFoot3 = _V3(s.farFoot.dx, s.farFoot.dy, s.farFootZ);
  final _V3 nearHand3 = _V3(s.nearHand.dx, s.nearHand.dy, s.nearHandZ);
  final _V3 farHand3 = _V3(s.farHand.dx, s.farHand.dy, s.farHandZ);

  if (s.orb > 0.02) _drawOrbBack(canvas, def, s, cam, frame);

  final List<_Part> parts = <_Part>[
    _Part(
      cam.project(farShoulder3).z - 2,
      () => _drawArm3D(canvas, farShoulder3, farHand3, _darken(primary, 0.16),
          _darken(skin, 0.10), s.openHands, build, cam, isFar: true),
    ),
    _Part(
      cam.project(farHip3).z - 3,
      () => _drawLeg3D(canvas, farHip3, farFoot3, _darken(secondary, 0.16),
          accent, build, cam, isFar: true),
    ),
    if (def.accessory == Accessory.bat)
      _Part(
        cam.project(chest3 + const _V3(-12, 0, -13)).z,
        () => _batOnBack(canvas, s, accent, cam),
      ),
    _Part(
      cam.project(chest3).z,
      () => _drawTorso3D(canvas, def, build, s, chest3, hip3, nearShoulder3,
          farShoulder3, nearHip3, farHip3, cam, frame),
    ),
    _Part(
      cam.project(nearHip3).z + 2,
      () => _drawLeg3D(canvas, nearHip3, nearFoot3, secondary, accent,
          build, cam, isFar: false),
    ),
    _Part(
      cam.project(head3).z + 3,
      () => _drawHead3D(canvas, def, build, s, head3, chest3, cam, frame, healthRatio),
    ),
    _Part(
      cam.project(nearShoulder3).z + 5,
      () => _drawArm3D(canvas, nearShoulder3, nearHand3, primary, skin,
          s.openHands, build, cam, isFar: false),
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
  _Build build,
  _Cam cam, {
  required bool isFar,
}) {
  final double lb = build.limb;
  final Offset ankle2D = Offset(foot3.x - 2, foot3.y - 7);
  final Offset knee2D = _ik(Offset(hip3.x, hip3.y), ankle2D, 43, 41, -1);
  final _V3 knee3 = _V3(knee2D.dx, knee2D.dy, (hip3.z + foot3.z) * 0.5 + (isFar ? -3 : 3));
  final _V3 ankle3 = _V3(ankle2D.dx, ankle2D.dy, foot3.z);

  final _P2 pHip = cam.project(hip3);
  final _P2 pKnee = cam.project(knee3);
  final _P2 pAnkle = cam.project(ankle3);
  final _P2 pFoot = cam.project(foot3);

  // Muscular quadricep/hamstring thigh + gastrocnemius calf blended smoothly
  // over the knee with no dark seam ring.
  _muscleLimb(
    canvas,
    pHip.pos,
    pKnee.pos,
    10.4 * lb * pHip.s,
    7.4 * lb * pKnee.s,
    2.6 * lb * pHip.s,
    1.8 * lb * pHip.s,
    pants,
    rim: isFar ? 0.18 : 0.30,
  );
  _muscleLimb(
    canvas,
    pKnee.pos,
    pAnkle.pos,
    7.3 * lb * pKnee.s,
    5.4 * lb * pAnkle.s,
    1.0 * lb * pKnee.s,
    2.8 * lb * pKnee.s,
    pants,
    rim: isFar ? 0.18 : 0.30,
  );
  // Seamless soft knee blend cap matching the leg lighting (no ring seam).
  _shadedOval(
    canvas,
    pKnee.pos,
    7.2 * lb * pKnee.s,
    7.0 * lb * pKnee.s,
    pants,
    rim: 0.0,
    subtleEdge: false,
  );
  // Subtle fabric fold at ankle.
  canvas.drawArc(
    Rect.fromCenter(center: pAnkle.pos + Offset(0, -3.5 * pAnkle.s), width: 12 * lb * pAnkle.s, height: 5 * pAnkle.s),
    0.2,
    math.pi - 0.4,
    false,
    Paint()
      ..color = _darken(pants, 0.45).withValues(alpha: 0.42)
      ..strokeWidth = 1.4 * pAnkle.s
      ..style = PaintingStyle.stroke,
  );

  // Anatomical sculpted sneaker / boot.
  final double ss = pFoot.s;
  final Offset f0 = pFoot.pos;
  final Color shoeBase = isFar ? const Color(0xFF28252C) : const Color(0xFF39343E);
  final Path upper = Path()
    ..moveTo(f0.dx - 10 * ss, f0.dy - 11 * ss)
    ..lineTo(f0.dx + 1 * ss, f0.dy - 11.5 * ss)
    ..quadraticBezierTo(f0.dx + 8 * ss, f0.dy - 8.5 * ss, f0.dx + 17.5 * ss, f0.dy - 5.2 * ss)
    ..quadraticBezierTo(f0.dx + 20.5 * ss, f0.dy - 2.5 * ss, f0.dx + 18.5 * ss, f0.dy - 0.5 * ss)
    ..lineTo(f0.dx - 11.5 * ss, f0.dy - 0.5 * ss)
    ..quadraticBezierTo(f0.dx - 13 * ss, f0.dy - 6 * ss, f0.dx - 10 * ss, f0.dy - 11 * ss)
    ..close();
  final Rect uRect = _safeRect(upper.getBounds());
  canvas.drawPath(
    upper,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: cylinderStops(shoeBase, SurfaceMaterials.leather, _rig, const Offset(0, -1)),
      ).createShader(uRect),
  );
  // Stitched side accent panel & layered midsole.
  canvas.drawLine(
    f0 + Offset(-6 * ss, -4.5 * ss),
    f0 + Offset(12 * ss, -4.0 * ss),
    Paint()
      ..color = accent.withValues(alpha: isFar ? 0.6 : 0.92)
      ..strokeWidth = 2.6 * ss
      ..strokeCap = StrokeCap.round,
  );
  final Rect midsole = Rect.fromLTWH(f0.dx - 12 * ss, f0.dy - 3.2 * ss, 31.5 * ss, 4.0 * ss);
  canvas.drawRRect(
    RRect.fromRectAndRadius(midsole, Radius.circular(2 * ss)),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[_lighten(accent, 0.25), const Color(0xFFDFDAD2), _darken(accent, 0.45)],
      ).createShader(midsole),
  );
  // Crossed lace hints on instep.
  for (int i = 0; i < 3; i++) {
    final Offset l = f0 + Offset((1.5 + i * 3.0) * ss, (-9.4 + i * 1.1) * ss);
    canvas.drawLine(
      l,
      l + Offset(2.4 * ss, 0.8 * ss),
      Paint()
        ..color = const Color(0xFFF3EFEA).withValues(alpha: isFar ? 0.4 : 0.78)
        ..strokeWidth = 1.2 * ss
        ..strokeCap = StrokeCap.round,
    );
  }
  canvas.drawPath(
    upper,
    Paint()
      ..color = _edgeTint(shoeBase)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85 * ss,
  );
}

void _drawArm3D(
  Canvas canvas,
  _V3 shoulder3,
  _V3 hand3,
  Color sleeve,
  Color skin,
  bool openHand,
  _Build build,
  _Cam cam, {
  required bool isFar,
}) {
  final double lb = build.limb;
  final Offset elbow2D =
      _ik(Offset(shoulder3.x, shoulder3.y), Offset(hand3.x, hand3.y), 34, 32, 1);
  final _V3 elbow3 =
      _V3(elbow2D.dx, elbow2D.dy, (shoulder3.z + hand3.z) * 0.5 + (isFar ? -4 : 5));

  final _P2 pShoulder = cam.project(shoulder3);
  final _P2 pElbow = cam.project(elbow3);
  final _P2 pHand = cam.project(hand3);

  // Deltoid shoulder rounding.
  _shadedOval(
    canvas,
    pShoulder.pos,
    8.6 * lb * pShoulder.s,
    8.2 * lb * pShoulder.s,
    sleeve,
    rim: isFar ? 0.14 : 0.24,
    subtleEdge: false,
  );

  // Upper arm sleeve (bicep taper).
  _muscleLimb(
    canvas,
    pShoulder.pos,
    pElbow.pos,
    8.2 * lb * pShoulder.s,
    6.4 * lb * pElbow.s,
    1.8 * lb * pShoulder.s,
    1.2 * lb * pShoulder.s,
    sleeve,
    rim: isFar ? 0.16 : 0.26,
  );

  // Dark sleeve cuff cavity around elbow where forearm exits.
  canvas.drawCircle(
    pElbow.pos,
    6.7 * lb * pElbow.s,
    Paint()..color = _darken(sleeve, 0.54),
  );

  // Muscular forearm with brachioradialis taper, wrist tendon shadow & cuff.
  _muscleLimb(
    canvas,
    pElbow.pos,
    pHand.pos,
    6.2 * lb * pElbow.s,
    4.6 * lb * pHand.s,
    1.7 * lb * pElbow.s,
    1.3 * lb * pElbow.s,
    skin,
    material: SurfaceMaterials.skin,
    rim: isFar ? 0.18 : 0.32,
  );
  // Subtle forearm tendon crease + per-fighter wristwatch / kada / bangle.
  final Offset wrist = _lerpO(pElbow.pos, pHand.pos, 0.86);
  final double ws = pHand.s * lb;
  if (!isFar) {
    final Offset bandDir = pHand.pos - pElbow.pos;
    if (bandDir.distance > 2) {
      final Offset bu = bandDir / bandDir.distance;
      final Offset bn = Offset(-bu.dy, bu.dx);
      canvas.drawLine(
        wrist + bn * (4.8 * ws),
        wrist - bn * (4.8 * ws),
        Paint()
          ..color = shade(const Color(0xFFD9A33A), SurfaceMaterials.metal, Vec3(bn.dx * 0.4, -bn.dy * 0.4, 0.9), _rig)
              .withValues(alpha: 0.9)
          ..strokeWidth = 2.1 * ws
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  // Sculpted hand / clenched boxer fist (palm block + curled fingers + thumb).
  final double hs = pHand.s * lb;
  final Offset hp = pHand.pos;
  _shadedOval(canvas, hp, 7.6 * hs, 6.8 * hs, skin,
      material: SurfaceMaterials.skin, rim: 0.22);
  if (openHand) {
    for (int i = -1; i <= 1; i++) {
      final Offset base = hp + Offset(4 * hs, i * 2.8 * hs);
      final Offset tip = hp + Offset(12.5 * hs, i * 5.2 * hs);
      _muscleLimb(canvas, base, tip, 2.1 * hs, 1.5 * hs, 0.2 * hs, 0.2 * hs, skin,
          material: SurfaceMaterials.skin, rim: 0.14);
    }
  } else {
    // Layered finger curls on fist front with knuckle ridge highlights.
    for (int i = 0; i < 4; i++) {
      final Offset fp = hp + Offset(4.5 * hs, (-3.6 + i * 2.4) * hs);
      _shadedOval(canvas, fp, 2.6 * hs, 1.9 * hs, _lighten(skin, 0.05),
          material: SurfaceMaterials.skin, rim: 0.06, subtleEdge: true);
    }
    _muscleLimb(canvas, hp + Offset(-1.5 * hs, -3.8 * hs),
        hp + Offset(5.4 * hs, -1.8 * hs), 2.3 * hs, 1.9 * hs, 0.4 * hs, 0.2 * hs,
        _lighten(skin, 0.04), material: SurfaceMaterials.skin, rim: 0.06);
  }
}

void _drawTorso3D(
  Canvas canvas,
  FighterDef def,
  _Build build,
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
  final Color skin = _c(def.skinColor);

  final _P2 pChest = cam.project(chest3);
  final _P2 pHip = cam.project(hip3);
  final _P2 pNS = cam.project(nearShoulder3);
  final _P2 pFS = cam.project(farShoulder3);
  final _P2 pNH = cam.project(nearHip3);
  final _P2 pFH = cam.project(farHip3);

  final double ts = (pChest.s + pHip.s) * 0.5;
  final double halfChest =
      math.max(15.0 * build.shoulder, (pNS.pos.dx - pFS.pos.dx).abs() * 0.5 + 11.5 * build.shoulder) * ts;
  final double halfWaist =
      math.max(13.5 * build.waist, (pNH.pos.dx - pFH.pos.dx).abs() * 0.5 + 10.5 * build.waist) * ts;
  final double hemW = halfWaist + 7.5 * ts;
  final Offset hemCenter = pHip.pos + Offset(0, 19.5 * ts);

  if (!s.lying) {
    canvas.drawOval(
      Rect.fromCenter(center: hemCenter, width: hemW * 2.0, height: 11.0 * ts),
      Paint()..color = _darken(primary, 0.72),
    );
  }

  // Athletic V-taper kurta / tunic torso contour with deeper core shading.
  final Path body = Path()
    ..moveTo(pChest.pos.dx - halfChest, pChest.pos.dy - 2 * ts)
    ..quadraticBezierTo(
        pChest.pos.dx, pChest.pos.dy - 12.0 * ts, pChest.pos.dx + halfChest, pChest.pos.dy - 2 * ts)
    ..quadraticBezierTo(
        pHip.pos.dx + halfWaist * 0.90, pHip.pos.dy - 8 * ts, pHip.pos.dx + hemW, hemCenter.dy)
    ..quadraticBezierTo(
        pHip.pos.dx, hemCenter.dy + 9.0 * ts, pHip.pos.dx - hemW, hemCenter.dy)
    ..quadraticBezierTo(
        pHip.pos.dx - halfWaist * 0.90, pHip.pos.dy - 8 * ts, pChest.pos.dx - halfChest, pChest.pos.dy - 2 * ts)
    ..close();

  final Rect bRect = _safeRect(body.getBounds());
  canvas.drawPath(
    body,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: cylinderStops(primary, SurfaceMaterials.cotton, _rig, const Offset(-1, 0)),
      ).createShader(bRect),
  );

  // Realistic pectoral shading, drapery folds & sash AO.
  canvas.save();
  canvas.clipPath(body);
  final double frontShift = cam.sinY * 8 + 4;
  final Rect pecRect = Rect.fromCenter(
    center: pChest.pos + Offset(frontShift * ts, 10 * ts),
    width: halfChest * 1.1,
    height: 22 * ts,
  );
  canvas.drawOval(
    pecRect,
    Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          _lighten(primary, 0.36).withValues(alpha: 0.34),
          _lighten(primary, 0.1).withValues(alpha: 0.0),
        ],
      ).createShader(pecRect),
  );
  // Subtle under-chest horizontal shadow.
  canvas.drawArc(
    Rect.fromCenter(
      center: pChest.pos + Offset(frontShift * 0.6 * ts, 16 * ts),
      width: halfChest * 1.25,
      height: 12 * ts,
    ),
    0.1,
    math.pi - 0.2,
    false,
    Paint()
      ..color = _darken(primary, 0.48).withValues(alpha: 0.26)
      ..strokeWidth = 2.4 * ts
      ..style = PaintingStyle.stroke,
  );
  // Diagonal cloth tension folds radiating upward from sash.
  for (int i = -2; i <= 2; i++) {
    final double fx = pHip.pos.dx + i * (hemW * 0.34);
    canvas.drawLine(
      Offset(fx, pHip.pos.dy + 7 * ts),
      Offset(fx + i * 3.8 * ts, hemCenter.dy + 4 * ts),
      Paint()
        ..color = _darken(primary, 0.52).withValues(alpha: 0.24)
        ..strokeWidth = 1.9 * ts
        ..strokeCap = StrokeCap.round,
    );
  }
  final Rect sashAO = Rect.fromLTWH(bRect.left, pHip.pos.dy + 4 * ts, bRect.width, 10 * ts);
  canvas.drawRect(
    sashAO,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[_shadowTint.withValues(alpha: 0.42), _shadowTint.withValues(alpha: 0.0)],
      ).createShader(sashAO),
  );
  canvas.restore();

  canvas.drawPath(
    body,
    Paint()
      ..color = _edgeTint(primary)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0 * ts,
  );

  // Realistic collar stand, V-neck skin glimpse & stitched button placket.
  final double frontX = pChest.pos.dx + (cam.cosY * 3.5 + cam.sinY * 8.0) * ts;
  final Path vneck = Path()
    ..moveTo(frontX - 7.5 * ts, pChest.pos.dy - 7.5 * ts)
    ..lineTo(frontX + 7.5 * ts, pChest.pos.dy - 7.5 * ts)
    ..lineTo(frontX + 0.5 * ts, pChest.pos.dy + 9.5 * ts)
    ..close();
  canvas.drawPath(vneck, Paint()..color = _skinShadow(skin, 0.36));
  canvas.drawPath(
    vneck,
    Paint()
      ..color = _lighten(accent, 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * ts
      ..strokeJoin = StrokeJoin.round,
  );
  // Subtle stitched placket line + small matte buttons.
  canvas.drawLine(
    Offset(frontX + 0.5 * ts, pChest.pos.dy + 9.5 * ts),
    Offset(frontX + 0.5 * ts, pHip.pos.dy - 3 * ts),
    Paint()
      ..color = _darken(primary, 0.35).withValues(alpha: 0.45)
      ..strokeWidth = 1.3 * ts,
  );
  for (int i = 0; i < 3; i++) {
    final double t = 0.38 + i * 0.16;
    final Offset bp = Offset(frontX + 0.5 * ts, _lerp(pChest.pos.dy, pHip.pos.dy, t) + 3 * ts);
    _shadedOval(canvas, bp, 1.9 * ts, 1.9 * ts, _lighten(accent, 0.2),
        rim: 0.0, subtleEdge: false);
  }
  _drawOutfitDetails(canvas, def, pChest.pos, pHip.pos, halfChest, halfWaist, frontX, ts, accent);

  // Thick woven cloth sash/belt with wrap creases.
  final Path sash = Path()
    ..moveTo(pHip.pos.dx - halfWaist - 1.5 * ts, pHip.pos.dy - 4.5 * ts)
    ..quadraticBezierTo(
        pHip.pos.dx, pHip.pos.dy + 0.5 * ts, pHip.pos.dx + halfWaist + 1.5 * ts, pHip.pos.dy - 2.5 * ts)
    ..lineTo(pHip.pos.dx + halfWaist + 2.2 * ts, pHip.pos.dy + 7.8 * ts)
    ..quadraticBezierTo(
        pHip.pos.dx, pHip.pos.dy + 10.5 * ts, pHip.pos.dx - halfWaist - 2.2 * ts, pHip.pos.dy + 5.8 * ts)
    ..close();
  canvas.drawPath(
    sash,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[_lighten(accent, 0.24), accent, _darken(accent, 0.46)],
      ).createShader(_safeRect(sash.getBounds())),
  );
  canvas.drawLine(
    Offset(pHip.pos.dx - halfWaist, pHip.pos.dy + 1.5 * ts),
    Offset(pHip.pos.dx + halfWaist, pHip.pos.dy + 3.0 * ts),
    Paint()
      ..color = _darken(accent, 0.42).withValues(alpha: 0.55)
      ..strokeWidth = 1.4 * ts,
  );
  _shadedOval(
    canvas,
    pHip.pos + Offset(11 * cam.cosY * ts, 3.5 * ts),
    5.0 * ts,
    4.6 * ts,
    accent,
    rim: 0.16,
  );
  final double flutter = math.sin(frame * 0.22) * 3.8;
  final Path tail = Path()
    ..moveTo(pHip.pos.dx - halfWaist + 2 * ts, pHip.pos.dy + 3 * ts)
    ..quadraticBezierTo(pHip.pos.dx - halfWaist - 13 * ts, pHip.pos.dy + (14 + flutter) * ts,
        pHip.pos.dx - halfWaist - 9 * ts, pHip.pos.dy + (31 + flutter) * ts)
    ..lineTo(pHip.pos.dx - halfWaist - 1 * ts, pHip.pos.dy + (27 + flutter * 0.7) * ts)
    ..quadraticBezierTo(pHip.pos.dx - halfWaist - 3 * ts, pHip.pos.dy + 14 * ts,
        pHip.pos.dx - halfWaist + 5 * ts, pHip.pos.dy + 7 * ts)
    ..close();
  canvas.drawPath(
    tail,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[_lighten(accent, 0.10), _darken(accent, 0.36)],
      ).createShader(_safeRect(tail.getBounds())),
  );

  if (def.accessory == Accessory.laptopBag) {
    _laptopBag3D(canvas, def, chest3, hip3, cam);
  }
}

/// Fighter-specific layered outfit details (gamcha, lapels, mala, pallu, badge).
void _drawOutfitDetails(
  Canvas canvas,
  FighterDef def,
  Offset chest,
  Offset hip,
  double halfChest,
  double halfWaist,
  double frontX,
  double ts,
  Color accent,
) {
  switch (def.id) {
    case 'chaiwala':
      // Checkered cotton gamcha towel draped over shoulder.
      final Path gamcha = Path()
        ..moveTo(chest.dx - 11 * ts, chest.dy - 5 * ts)
        ..quadraticBezierTo(chest.dx - 4 * ts, chest.dy + 12 * ts, chest.dx - 7 * ts, hip.dy - 2 * ts)
        ..lineTo(chest.dx + 1 * ts, hip.dy - 1 * ts)
        ..quadraticBezierTo(chest.dx + 3 * ts, chest.dy + 10 * ts, chest.dx - 4 * ts, chest.dy - 6 * ts)
        ..close();
      canvas.drawPath(gamcha, Paint()..color = const Color(0xFFF6EFE2).withValues(alpha: 0.90));
      canvas.drawPath(
        gamcha,
        Paint()
          ..color = const Color(0xFFD6453A).withValues(alpha: 0.78)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * ts,
      );
      break;
    case 'auto-raja':
      // Uniform chest pocket + stitched badge.
      final Rect pocket = Rect.fromLTWH(frontX + 2.5 * ts, chest.dy + 8 * ts, 8.5 * ts, 9 * ts);
      canvas.drawRRect(
        RRect.fromRectAndRadius(pocket, Radius.circular(1.6 * ts)),
        Paint()..color = _darken(const Color(0xFFFDD835), 0.16),
      );
      canvas.drawRect(
        Rect.fromLTWH(pocket.left + 1.5 * ts, pocket.top + 2 * ts, 5.5 * ts, 2.2 * ts),
        Paint()..color = const Color(0xFF1F6E3D),
      );
      break;
    case 'yoga-guru':
      // Wooden rudraksha mala prayer beads across chest.
      for (int i = 0; i < 9; i++) {
        final double t = i / 8;
        final double ang = math.pi * (0.15 + t * 0.70);
        final Offset bead = Offset(
          frontX + math.cos(ang) * 9.5 * ts - 1 * ts,
          chest.dy - 1 * ts + math.sin(ang) * 18 * ts,
        );
        _shadedOval(canvas, bead, 1.8 * ts, 1.8 * ts, const Color(0xFF6B3D24),
            rim: 0.0, subtleEdge: false);
      }
      break;
    case 'news-anchor':
      // Sharp tailored blazer lapel lines.
      canvas.drawLine(
        Offset(frontX - 8 * ts, chest.dy - 6 * ts),
        Offset(frontX + 0.5 * ts, chest.dy + 13 * ts),
        Paint()
          ..color = const Color(0xFFEFF3F6).withValues(alpha: 0.85)
          ..strokeWidth = 2.6 * ts
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        Offset(frontX + 8 * ts, chest.dy - 6 * ts),
        Offset(frontX + 0.5 * ts, chest.dy + 13 * ts),
        Paint()
          ..color = const Color(0xFFD6DEE5).withValues(alpha: 0.8)
          ..strokeWidth = 2.0 * ts
          ..strokeCap = StrokeCap.round,
      );
      break;
    case 'cricket-captain':
      // Athletic team chest chevron stripe.
      canvas.drawLine(
        Offset(chest.dx - halfChest * 0.8, chest.dy + 12 * ts),
        Offset(chest.dx + halfChest * 0.8, chest.dy + 9 * ts),
        Paint()
          ..color = const Color(0xFFFFC107).withValues(alpha: 0.88)
          ..strokeWidth = 3.8 * ts,
      );
      break;
    case 'tech-bro':
      // Conference ID lanyard + glowing badge card.
      final Offset card = Offset(frontX + 1.5 * ts, chest.dy + 16 * ts);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: card, width: 7.5 * ts, height: 10.5 * ts),
            Radius.circular(1.4 * ts)),
        Paint()..color = const Color(0xFFECF8FA),
      );
      canvas.drawRect(
        Rect.fromCenter(center: card + Offset(0, -3.4 * ts), width: 7.5 * ts, height: 2.6 * ts),
        Paint()..color = accent,
      );
      break;
    case 'dadi-ji':
      // Draped saree pallu with antique gold zari border.
      final Path pallu = Path()
        ..moveTo(chest.dx - halfChest * 0.85, chest.dy + 1 * ts)
        ..quadraticBezierTo(chest.dx, chest.dy + 16 * ts, hip.dx + halfWaist * 0.82, hip.dy + 4 * ts)
        ..lineTo(hip.dx + halfWaist * 0.65, hip.dy + 13 * ts)
        ..quadraticBezierTo(chest.dx - 4 * ts, chest.dy + 22 * ts, chest.dx - halfChest * 0.9, chest.dy + 10 * ts)
        ..close();
      canvas.drawPath(pallu, Paint()..color = const Color(0xFFF3B8CC).withValues(alpha: 0.55));
      canvas.drawLine(
        Offset(chest.dx - halfChest * 0.82, chest.dy + 2 * ts),
        Offset(hip.dx + halfWaist * 0.82, hip.dy + 5 * ts),
        Paint()
          ..color = shade(const Color(0xFFFFCA4F), SurfaceMaterials.metal, const Vec3(0.2, 0.3, 0.93), _rig)
              .withValues(alpha: 0.92)
          ..strokeWidth = 2.4 * ts,
      );
      break;
    case 'bhai-sahab':
      // Regal gold bandhgala collar trim & brooch pin.
      canvas.drawArc(
        Rect.fromCenter(center: Offset(frontX, chest.dy - 5 * ts), width: 17 * ts, height: 9 * ts),
        0.1,
        math.pi - 0.2,
        false,
        Paint()
          ..color = shade(const Color(0xFFFFD54F), SurfaceMaterials.metal, const Vec3(0.0, 0.5, 0.87), _rig)
              .withValues(alpha: 0.95)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 * ts,
      );
      _shadedOval(canvas, Offset(chest.dx + 8 * ts, chest.dy + 8 * ts), 2.4 * ts, 2.4 * ts,
          const Color(0xFFD9382E), material: SurfaceMaterials.glass, rim: 0.1, subtleEdge: false);
      break;
  }
}

void _laptopBag3D(Canvas canvas, FighterDef def, _V3 chest3, _V3 hip3, _Cam cam) {
  final Color accent = _c(def.accentColor);
  final _P2 sTop = cam.project(chest3 + const _V3(-6, -3, 14));
  final _P2 sBot = cam.project(hip3 + const _V3(13, 8, 12));
  _muscleLimb(canvas, sTop.pos, sBot.pos, 2.8 * sTop.s, 2.8 * sBot.s, 0.2, 0.2,
      const Color(0xFF3E352E), rim: 0.18);

  final _P2 bp = cam.project(hip3 + const _V3(-25, 13, -10));
  final double bs = bp.s;
  final double w = 31 * bs;
  final double h = 25 * bs;
  final double d = 9 * bs;
  final Rect front = Rect.fromCenter(center: bp.pos, width: w, height: h);
  canvas.drawPath(
    Path()
      ..moveTo(front.left, front.top)
      ..lineTo(front.left - d, front.top + d * 0.4)
      ..lineTo(front.left - d, front.bottom + d * 0.4)
      ..lineTo(front.left, front.bottom)
      ..close(),
    Paint()..color = const Color(0xFF28221D),
  );
  canvas.drawPath(
    Path()
      ..moveTo(front.left, front.bottom)
      ..lineTo(front.left - d, front.bottom + d * 0.4)
      ..lineTo(front.right - d, front.bottom + d * 0.4)
      ..lineTo(front.right, front.bottom)
      ..close(),
    Paint()..color = const Color(0xFF1F1A17),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(front, Radius.circular(3.5 * bs)),
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFF5C5043), Color(0xFF3B332B)],
      ).createShader(front),
  );
  canvas.drawRect(
    Rect.fromLTWH(front.left + 1, front.top + 11 * bs, w - 2, 4.5 * bs),
    Paint()..color = _shadowTint.withValues(alpha: 0.42),
  );
  final Rect flap = Rect.fromLTWH(front.left, front.top, w, 12 * bs);
  canvas.drawRRect(
    RRect.fromRectAndRadius(flap, Radius.circular(3.5 * bs)),
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[Color(0xFF6F6050), Color(0xFF4A4035)],
      ).createShader(flap),
  );
  final Rect clasp = Rect.fromCenter(
      center: Offset(front.center.dx, front.top + 12 * bs), width: 10 * bs, height: 6.5 * bs);
  canvas.drawRRect(
    RRect.fromRectAndRadius(clasp, Radius.circular(1.5 * bs)),
    Paint()
      ..shader = LinearGradient(
        colors: <Color>[_lighten(accent, 0.42), accent, _darken(accent, 0.42)],
      ).createShader(clasp),
  );
}

void _batOnBack(Canvas canvas, _Skeleton s, Color accent, _Cam cam) {
  final _P2 p = cam.project(_V3(s.chest.dx - 10, s.chest.dy + 4, -14));
  final double bs = p.s;
  canvas.save();
  canvas.translate(p.pos.dx, p.pos.dy);
  canvas.rotate(-0.62);
  final Rect handle = Rect.fromLTWH(-3.2 * bs, -58 * bs, 6.4 * bs, 29 * bs);
  canvas.drawRRect(
    RRect.fromRectAndRadius(handle, Radius.circular(3 * bs)),
    Paint()
      ..shader = const LinearGradient(
        colors: <Color>[Color(0xFF5E5245), Color(0xFF282019), Color(0xFF40342A)],
      ).createShader(handle),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(-12 * bs, -31 * bs, 20 * bs, 66 * bs), Radius.circular(5 * bs)),
    Paint()..color = const Color(0xFF93612D),
  );
  final Rect blade = Rect.fromLTWH(-9 * bs, -32 * bs, 18.5 * bs, 66 * bs);
  canvas.drawRRect(
    RRect.fromRectAndRadius(blade, Radius.circular(5.5 * bs)),
    Paint()
      ..shader = const LinearGradient(
        colors: <Color>[Color(0xFFD99F57), Color(0xFFF3C67E), Color(0xFFC18541)],
      ).createShader(blade),
  );
  // Subtle wood-grain vertical streaks.
  for (int i = -1; i <= 1; i++) {
    canvas.drawLine(
      Offset(i * 4.2 * bs, -27 * bs),
      Offset(i * 4.2 * bs, 30 * bs),
      Paint()
        ..color = const Color(0xFF8C5B28).withValues(alpha: 0.25)
        ..strokeWidth = 1.0 * bs,
    );
  }
  final Rect band = Rect.fromLTWH(-9 * bs, 8 * bs, 18.5 * bs, 8.5 * bs);
  canvas.drawRect(
    band,
    Paint()
      ..shader = LinearGradient(
        colors: <Color>[_darken(accent, 0.25), _lighten(accent, 0.22), _darken(accent, 0.25)],
      ).createShader(band),
  );
  canvas.restore();
}

void _slipperInHand(Canvas canvas, _V3 hand3, Color accent, _Cam cam, int frame) {
  final _P2 p = cam.project(hand3);
  final double ss = p.s;
  canvas.save();
  canvas.translate(p.pos.dx, p.pos.dy);
  canvas.rotate(-0.48 + math.sin(frame * 0.18) * 0.08);
  canvas.drawOval(
    Rect.fromCenter(center: Offset(8 * ss, 3.8 * ss), width: 35 * ss, height: 13.5 * ss),
    Paint()..color = _darken(accent, 0.48),
  );
  final Rect sole = Rect.fromCenter(center: Offset(9 * ss, 0), width: 34 * ss, height: 13 * ss);
  canvas.drawOval(
    sole,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.25, -0.35),
        colors: <Color>[_lighten(accent, 0.28), accent, _darken(accent, 0.30)],
      ).createShader(sole),
  );
  _muscleLimb(canvas, Offset(19 * ss, 0), Offset(8 * ss, -6.5 * ss), 2.1 * ss, 1.9 * ss,
      0.2, 0.2, _darken(accent, 0.18), rim: 0.1);
  _muscleLimb(canvas, Offset(19 * ss, 0), Offset(8 * ss, 6.5 * ss), 2.1 * ss, 1.9 * ss,
      0.2, 0.2, _darken(accent, 0.18), rim: 0.1);
  _shadedOval(canvas, Offset(19 * ss, 0), 2.9 * ss, 2.9 * ss, const Color(0xFFFFF0BE),
      rim: 0.0, subtleEdge: false);
  canvas.restore();
}

// ---------------------------------------------------------------------------
// Realistic sculpted head, jaw, almond eyes, nose bridge, lips & hair
// ---------------------------------------------------------------------------

void _drawHead3D(
  Canvas canvas,
  FighterDef def,
  _Build build,
  _Skeleton s,
  _V3 head3,
  _V3 chest3,
  _Cam cam,
  int frame,
  double healthRatio,
) {
  final Color skin = _c(def.skinColor);
  final Color hair = build.silverHair ? const Color(0xFFD0D2D6) : _c(def.hairColor);
  final _P2 ph = cam.project(head3);
  final double hs = ph.s * build.head;
  final double rx = 13.0 * hs;
  final double ry = 15.8 * hs;

  // Muscular neck + trapezius slope connecting into shoulders + jaw shadow.
  final _P2 pnBot = cam.project(chest3 + const _V3(0, -3, 0));
  final Path traps = Path()
    ..moveTo(pnBot.pos.dx - 11.5 * hs, pnBot.pos.dy + 2 * hs)
    ..quadraticBezierTo(pnBot.pos.dx - 6 * hs, pnBot.pos.dy - 4 * hs, ph.pos.dx - 5 * hs, ph.pos.dy + ry * 0.65)
    ..lineTo(ph.pos.dx + 5 * hs, ph.pos.dy + ry * 0.65)
    ..quadraticBezierTo(pnBot.pos.dx + 6 * hs, pnBot.pos.dy - 4 * hs, pnBot.pos.dx + 11.5 * hs, pnBot.pos.dy + 2 * hs)
    ..close();
  canvas.drawPath(traps, Paint()..color = _skinShadow(skin, 0.20));
  _muscleLimb(
    canvas,
    pnBot.pos,
    ph.pos + Offset(-1.0 * hs, ry * 0.65),
    6.8 * hs,
    5.6 * hs,
    0.6 * hs,
    0.6 * hs,
    _skinShadow(skin, 0.14),
    material: SurfaceMaterials.skin,
    rim: 0.26,
  );
  canvas.drawOval(
    Rect.fromCenter(center: ph.pos + Offset(1 * hs, ry * 0.85), width: 13.5 * hs, height: 6.2 * hs),
    Paint()..color = _shadowTint.withValues(alpha: 0.42),
  );

  // Realistic oval cranium tapering cleanly to a sculpted jawline & chin.
  final Offset h = ph.pos;
  final Path headPath = Path()
    ..moveTo(h.dx - rx * 0.96, h.dy - ry * 0.15)
    ..cubicTo(h.dx - rx * 1.02, h.dy - ry * 0.85, h.dx - rx * 0.35, h.dy - ry * 1.04,
        h.dx + rx * 0.10, h.dy - ry * 1.02)
    ..cubicTo(h.dx + rx * 0.72, h.dy - ry * 1.00, h.dx + rx * 1.04, h.dy - ry * 0.55,
        h.dx + rx * 1.00, h.dy + ry * 0.08)
    // Jawline sweep forward to chin.
    ..cubicTo(h.dx + rx * 0.94, h.dy + ry * 0.55, h.dx + rx * 0.66, h.dy + ry * 0.92,
        h.dx + rx * 0.28, h.dy + ry * 1.02)
    ..cubicTo(h.dx - rx * 0.18, h.dy + ry * 1.06, h.dx - rx * 0.72, h.dy + ry * 0.78,
        h.dx - rx * 0.92, h.dy + ry * 0.28)
    ..close();

  final Rect hRect = _safeRect(headPath.getBounds());
  canvas.drawPath(
    headPath,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.36, -0.35),
        radius: 1.08,
        colors: <Color>[_lighten(skin, 0.26), skin, _skinShadow(skin, 0.44)],
        stops: const <double>[0.0, 0.50, 1.0],
      ).createShader(hRect),
  );

  // Stubble / cheek contour / bruise / cap brim cast shadow clipped to head.
  canvas.save();
  canvas.clipPath(headPath);
  if (build.stubble && !build.beard) {
    canvas.drawOval(
      Rect.fromCenter(center: h + Offset(rx * 0.25, ry * 0.66), width: rx * 1.55, height: ry * 0.78),
      Paint()..color = hair.withValues(alpha: 0.24),
    );
  }
  // Warm cheekbone glow + subtle temple shadow.
  final Rect ckRect = Rect.fromCenter(center: h + Offset(rx * 0.45, ry * 0.18), width: rx * 0.72, height: ry * 0.42);
  canvas.drawOval(
    ckRect,
    Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          const Color(0xFFD8685A).withValues(alpha: 0.20),
          const Color(0xFFD8685A).withValues(alpha: 0.0),
        ],
      ).createShader(ckRect),
  );
  if (healthRatio < 0.35) {
    final Rect brRect = Rect.fromCenter(center: h + Offset(rx * 0.46, ry * 0.08), width: rx * 0.72, height: ry * 0.52);
    canvas.drawOval(
      brRect,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            const Color(0xFF6B4C8A).withValues(alpha: 0.45),
            const Color(0xFF6B4C8A).withValues(alpha: 0.0),
          ],
        ).createShader(brRect),
    );
  }
  // Cast shadow beneath hair / hat brim across upper forehead.
  canvas.drawOval(
    Rect.fromCenter(center: h + Offset(1.0 * hs, -ry * 0.58), width: rx * 2.2, height: ry * 0.72),
    Paint()..color = _shadowTint.withValues(alpha: def.accessory == Accessory.cap ? 0.34 : 0.20),
  );
  canvas.restore();

  // Crisp cool rim along back cranium edge.
  canvas.drawArc(
    Rect.fromCenter(center: h, width: rx * 1.9, height: ry * 1.94),
    math.pi * 0.72,
    math.pi * 0.58,
    false,
    Paint()
      ..color = _rim(skin).withValues(alpha: 0.32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2 * hs
      ..strokeCap = StrokeCap.round,
  );

  // Subtle sculpted near ear.
  final _V3 earV = cam.rot(const _V3(-6.2, 1.5, 11.2));
  if (earV.z > -2) {
    final Offset ep = h + Offset(earV.x * hs, earV.y * hs);
    _shadedOval(canvas, ep, 3.1 * hs, 4.4 * hs, _darken(skin, 0.06),
        material: SurfaceMaterials.skin, rim: 0.06, subtleEdge: false);
    canvas.drawOval(
      Rect.fromCenter(center: ep + Offset(0.4 * hs, 0.3 * hs), width: 2.2 * hs, height: 3.6 * hs),
      Paint()..color = _skinShadow(skin, 0.42).withValues(alpha: 0.65),
    );
  }

  _drawFace3D(canvas, def, build, s, h, hs, cam, hair);
  _drawHairAndAccessory3D(canvas, def, build, s, h, hs, rx, ry, cam, frame, hair);
}

void _drawFace3D(
  Canvas canvas,
  FighterDef def,
  _Build build,
  _Skeleton s,
  Offset h,
  double hs,
  _Cam cam,
  Color hair,
) {
  final Color skin = _c(def.skinColor);
  final Paint lash = Paint()
    ..color = const Color(0xFF1F1612)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.7 * hs
    ..strokeCap = StrokeCap.round;

  Offset surf(double x, double y, double z) {
    final _V3 rv = cam.rot(_V3(x, y, z));
    return h + Offset(rv.x * hs, rv.y * hs);
  }

  bool frontVisible(double x, double y, double z) => cam.rot(_V3(x, y, z)).z > -4.5;

  // Natural almond-shaped eye with upper-lid shadow crease, iris & catchlight.
  void drawAlmondEye(double x, double y, double z, double widthScale) {
    if (!frontVisible(x, y, z)) return;
    final Offset e = surf(x, y, z);
    final double ew = 6.2 * widthScale * hs;
    final double eh = 3.8 * hs;
    switch (s.expr) {
      case _Expr.ko:
        canvas.drawLine(e + Offset(-2.6 * widthScale * hs, -2.4 * hs),
            e + Offset(2.6 * widthScale * hs, 2.4 * hs), lash);
        canvas.drawLine(e + Offset(2.6 * widthScale * hs, -2.4 * hs),
            e + Offset(-2.6 * widthScale * hs, 2.4 * hs), lash);
        break;
      case _Expr.hurt:
        canvas.drawLine(e + Offset(-2.6 * widthScale * hs, -2.2 * hs),
            e + Offset(2.4 * widthScale * hs, 0), lash);
        canvas.drawLine(e + Offset(2.4 * widthScale * hs, 0),
            e + Offset(-2.6 * widthScale * hs, 2.2 * hs), lash);
        break;
      case _Expr.happy:
        canvas.drawArc(
          Rect.fromCenter(center: e, width: ew, height: eh * 1.4),
          math.pi * 1.08,
          math.pi * 0.84,
          false,
          lash,
        );
        break;
      case _Expr.normal:
      case _Expr.angry:
      case _Expr.grit:
      case _Expr.focused:
        // Soft recessed eye socket AO.
        canvas.drawOval(
          Rect.fromCenter(center: e + Offset(0, -0.5 * hs), width: ew * 1.4, height: eh * 2.1),
          Paint()..color = _skinShadow(skin, 0.36).withValues(alpha: 0.42),
        );
        final Path almond = Path()
          ..moveTo(e.dx - ew * 0.5, e.dy)
          ..quadraticBezierTo(e.dx, e.dy - eh * 0.92, e.dx + ew * 0.5, e.dy)
          ..quadraticBezierTo(e.dx, e.dy + eh * 0.82, e.dx - ew * 0.5, e.dy)
          ..close();
        canvas.drawPath(
          almond,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Color(0xFFC6CBD6), Color(0xFFF9F6F2)],
            ).createShader(_safeRect(almond.getBounds())),
        );
        // Iris + dark pupil + tiny corneal catchlight.
        final Offset pup = e + Offset((s.expr == _Expr.focused ? 0.9 : 0.6) * widthScale * hs, 0);
        canvas.drawCircle(pup, 1.85 * hs, Paint()..color = const Color(0xFF3E2618));
        canvas.drawCircle(pup, 1.05 * hs, Paint()..color = const Color(0xFF140D0A));
        canvas.drawCircle(pup + Offset(0.55 * hs, -0.6 * hs), 0.55 * hs,
            Paint()..color = const Color(0xFFFFFFFF));
        // Dark upper lash line + lid crease shadow.
        canvas.drawPath(
          Path()
            ..moveTo(e.dx - ew * 0.52, e.dy)
            ..quadraticBezierTo(e.dx, e.dy - eh * 0.95, e.dx + ew * 0.52, e.dy),
          lash,
        );
        canvas.drawLine(
          e + Offset(-ew * 0.42, -eh * 1.15),
          e + Offset(ew * 0.42, -eh * 1.08),
          Paint()
            ..color = _skinShadow(skin, 0.42).withValues(alpha: 0.48)
            ..strokeWidth = 0.9 * hs,
        );
        break;
    }
  }

  drawAlmondEye(10.6, -2.2, -1.6, 0.52);
  drawAlmondEye(5.4, -2.2, 10.6, 1.0);

  // Sculpted natural brow bone hairs.
  final Paint brow = Paint()
    ..color = _darken(hair, 0.16)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4 * hs
    ..strokeCap = StrokeCap.round;
  final Offset bL = surf(0.6, -6.8, 11.4);
  final Offset bR = surf(9.6, -6.8, 8.8);
  switch (s.expr) {
    case _Expr.angry:
    case _Expr.grit:
      canvas.drawLine(bL + Offset(0, -1.6 * hs), bR + Offset(0, 1.8 * hs), brow);
      break;
    case _Expr.happy:
      canvas.drawArc(
        Rect.fromCenter(center: (bL + bR) * 0.5 + Offset(0, 1.0 * hs), width: 9.5 * hs, height: 5 * hs),
        math.pi * 1.1,
        math.pi * 0.8,
        false,
        brow,
      );
      break;
    case _Expr.hurt:
    case _Expr.ko:
      canvas.drawLine(bL + Offset(0, 1.6 * hs), bR + Offset(0, -1.8 * hs), brow);
      break;
    case _Expr.normal:
    case _Expr.focused:
      canvas.drawLine(bL, bR + Offset(0, -0.5 * hs), brow);
      break;
  }

  // Realistic 3D nose bridge + soft tip + shaded nostril underside.
  final Offset bridgeTop = surf(9.8, -3.5, 6.2);
  final Offset noseTip = surf(12.8, 2.4, 4.2);
  canvas.drawLine(
    bridgeTop,
    noseTip,
    Paint()
      ..color = _lighten(skin, 0.24).withValues(alpha: 0.72)
      ..strokeWidth = 1.9 * hs
      ..strokeCap = StrokeCap.round,
  );
  canvas.drawLine(
    bridgeTop + Offset(-1.2 * hs, 0.5 * hs),
    noseTip + Offset(-1.4 * hs, 1.4 * hs),
    Paint()
      ..color = _skinShadow(skin, 0.42).withValues(alpha: 0.55)
      ..strokeWidth = 1.6 * hs
      ..strokeCap = StrokeCap.round,
  );
  canvas.drawOval(
    Rect.fromCenter(center: noseTip + Offset(-1.4 * hs, 1.6 * hs), width: 4.2 * hs, height: 2.0 * hs),
    Paint()..color = _skinShadow(skin, 0.52).withValues(alpha: 0.65),
  );

  // Full sculpted beard for boss.
  if (build.beard) {
    final Path beard = Path()
      ..moveTo(surf(-9, 3, 10).dx, surf(-9, 3, 10).dy)
      ..quadraticBezierTo(surf(-6, 17, 7).dx, surf(-6, 17, 7).dy,
          surf(3, 19, 8).dx, surf(3, 19, 8).dy)
      ..quadraticBezierTo(surf(11, 17, 6).dx, surf(11, 17, 6).dy,
          surf(12, 6, 5).dx, surf(12, 6, 5).dy)
      ..quadraticBezierTo(surf(6, 10.5, 9).dx, surf(6, 10.5, 9).dy,
          surf(0, 10.5, 10).dx, surf(0, 10.5, 10).dy)
      ..quadraticBezierTo(surf(-6, 10, 10).dx, surf(-6, 10, 10).dy,
          surf(-9, 3, 10).dx, surf(-9, 3, 10).dy)
      ..close();
    canvas.drawPath(
      beard,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[_lighten(hair, 0.14), hair, _darken(hair, 0.48)],
        ).createShader(_safeRect(beard.getBounds())),
    );
  }

  // Sculpted moustache.
  if (build.moustache && s.expr != _Expr.ko) {
    final Offset mL = surf(1.8, 6.8, 10.8);
    final Offset mC = surf(7.4, 5.2, 10.2);
    final Offset mR = surf(12.2, 7.0, 5.6);
    final Path mo = Path()
      ..moveTo(mL.dx, mL.dy)
      ..quadraticBezierTo(mC.dx, mC.dy, mR.dx, mR.dy)
      ..quadraticBezierTo(mC.dx, mC.dy + 3.6 * hs, mL.dx, mL.dy + 1.8 * hs)
      ..close();
    canvas.drawPath(
      mo,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[_lighten(hair, 0.22), hair, _darken(hair, 0.44)],
        ).createShader(_safeRect(mo.getBounds())),
    );
  }

  // Sculpted upper & lower lips with chin shadow.
  final Offset mouth = surf(7.2, 8.6, 9.8);
  final Color lipColor = Color.lerp(skin, const Color(0xFF8C413C), 0.42)!;
  switch (s.expr) {
    case _Expr.happy:
      canvas.drawArc(
        Rect.fromCenter(center: mouth, width: 9.2 * hs, height: 6.8 * hs),
        0.15 * math.pi,
        0.7 * math.pi,
        false,
        Paint()
          ..color = _darken(lipColor, 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * hs
          ..strokeCap = StrokeCap.round,
      );
      break;
    case _Expr.grit:
      final Rect teeth = Rect.fromCenter(center: mouth, width: 8.8 * hs, height: 4.5 * hs);
      canvas.drawRRect(
        RRect.fromRectAndRadius(teeth, Radius.circular(1.4 * hs)),
        Paint()..color = const Color(0xFFECE8E1),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(teeth, Radius.circular(1.4 * hs)),
        Paint()
          ..color = _darken(lipColor, 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1 * hs,
      );
      break;
    case _Expr.hurt:
    case _Expr.ko:
      final Rect mRect = Rect.fromCenter(center: mouth, width: 6.4 * hs, height: 7.4 * hs);
      canvas.drawOval(
        mRect,
        Paint()
          ..shader = const RadialGradient(
            colors: <Color>[Color(0xFF8A2F33), Color(0xFF331015)],
          ).createShader(mRect),
      );
      break;
    case _Expr.angry:
      canvas.drawLine(
        mouth + Offset(-3.8 * hs, 0.8 * hs),
        mouth + Offset(3.8 * hs, -0.6 * hs),
        Paint()
          ..color = _darken(lipColor, 0.35)
          ..strokeWidth = 2.0 * hs
          ..strokeCap = StrokeCap.round,
      );
      break;
    case _Expr.normal:
    case _Expr.focused:
      canvas.drawLine(
        mouth + Offset(-3.8 * hs, 0),
        mouth + Offset(3.8 * hs, -0.2 * hs),
        Paint()
          ..color = _darken(lipColor, 0.32)
          ..strokeWidth = 1.6 * hs
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawOval(
        Rect.fromCenter(center: mouth + Offset(0.4 * hs, 1.5 * hs), width: 4.8 * hs, height: 1.8 * hs),
        Paint()..color = _lighten(lipColor, 0.14).withValues(alpha: 0.72),
      );
      break;
  }
}

void _drawHairAndAccessory3D(
  Canvas canvas,
  FighterDef def,
  _Build build,
  _Skeleton s,
  Offset h,
  double hs,
  double rx,
  double ry,
  _Cam cam,
  int frame,
  Color hair,
) {
  final Color accent = _c(def.accentColor);

  void hairCap() {
    final Path cap = Path()
      ..moveTo(h.dx - rx * 0.98, h.dy + ry * 0.08)
      ..cubicTo(h.dx - rx * 1.12, h.dy - ry * 0.92, h.dx - rx * 0.25, h.dy - ry * 1.18,
          h.dx + rx * 0.45, h.dy - ry * 1.06)
      ..cubicTo(h.dx + rx * 1.02, h.dy - ry * 0.96, h.dx + rx * 1.08, h.dy - ry * 0.56,
          h.dx + rx * 0.78, h.dy - ry * 0.46)
      ..quadraticBezierTo(h.dx + rx * 0.22, h.dy - ry * 0.72, h.dx - rx * 0.35, h.dy - ry * 0.56)
      ..quadraticBezierTo(h.dx - rx * 0.72, h.dy - ry * 0.30, h.dx - rx * 0.98, h.dy + ry * 0.08)
      ..close();
    canvas.drawPath(
      cap,
      Paint()
        ..shader = RadialGradient(
          center: ovalHighlight(_rig),
          radius: 1.25,
          colors: ovalStops(hair, SurfaceMaterials.hair, _rig),
        ).createShader(_safeRect(cap.getBounds())),
    );
    // Flowing hair strand highlights.
    for (int i = 0; i < 3; i++) {
      canvas.drawArc(
        Rect.fromCenter(
          center: h + Offset((-1 + i * 2) * hs, -ry * 0.14),
          width: rx * (1.7 - i * 0.18),
          height: ry * (1.6 - i * 0.12),
        ),
        math.pi * 1.16,
        math.pi * 0.55,
        false,
        Paint()
          ..color = _lighten(hair, build.silverHair ? 0.65 : 0.48).withValues(alpha: 0.32)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 * hs
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  switch (def.accessory) {
    case Accessory.pagri:
      final Path tail = Path()
        ..moveTo(h.dx - rx * 1.05, h.dy - ry * 0.28)
        ..quadraticBezierTo(h.dx - rx * 1.55, h.dy + ry * 0.45, h.dx - rx * 1.32, h.dy + ry * 1.25)
        ..lineTo(h.dx - rx * 0.75, h.dy + ry * 1.05)
        ..quadraticBezierTo(h.dx - rx * 0.95, h.dy + ry * 0.28, h.dx - rx * 0.72, h.dy - ry * 0.20)
        ..close();
      canvas.drawPath(
        tail,
        Paint()
          ..shader = LinearGradient(
            colors: <Color>[_lighten(accent, 0.10), _darken(accent, 0.42)],
          ).createShader(_safeRect(tail.getBounds())),
      );
      final Path wrap = Path()
        ..moveTo(h.dx - rx * 1.24, h.dy - ry * 0.22)
        ..quadraticBezierTo(h.dx - rx * 1.42, h.dy - ry * 1.42, h.dx - rx * 0.18, h.dy - ry * 1.62)
        ..quadraticBezierTo(h.dx + rx * 1.16, h.dy - ry * 1.72, h.dx + rx * 1.25, h.dy - ry * 0.85)
        ..quadraticBezierTo(h.dx + rx * 1.28, h.dy - ry * 0.35, h.dx + rx * 0.82, h.dy - ry * 0.28)
        ..quadraticBezierTo(h.dx, h.dy - ry * 0.56, h.dx - rx * 1.24, h.dy - ry * 0.22)
        ..close();
      canvas.drawPath(
        wrap,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0.32, -0.45),
            radius: 1.08,
            colors: <Color>[_lighten(accent, 0.32), accent, _darken(accent, 0.46)],
          ).createShader(_safeRect(wrap.getBounds())),
      );
      for (int i = 0; i < 4; i++) {
        final Rect fr = Rect.fromCenter(
          center: Offset(h.dx - 1.5 * hs, h.dy - ry * (0.42 + i * 0.18)),
          width: rx * (2.3 - i * 0.28),
          height: ry * (1.4 - i * 0.16),
        );
        canvas.drawArc(
          fr,
          math.pi * 1.14,
          math.pi * 0.72,
          false,
          Paint()
            ..color = _darken(accent, 0.45).withValues(alpha: 0.62)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0 * hs,
        );
      }
      final double sway = math.sin(frame * 0.14) * 2.0;
      final Path plume = Path()
        ..moveTo(h.dx + rx * 0.58, h.dy - ry * 1.18)
        ..quadraticBezierTo(h.dx + rx * 0.92 + sway, h.dy - ry * 1.98,
            h.dx + rx * 1.48 + sway, h.dy - ry * 2.08)
        ..quadraticBezierTo(h.dx + rx * 0.90 + sway, h.dy - ry * 1.60,
            h.dx + rx * 0.74, h.dy - ry * 1.14)
        ..close();
      canvas.drawPath(
        plume,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: <Color>[accent, _lighten(accent, 0.58)],
          ).createShader(_safeRect(plume.getBounds())),
      );
      final Offset jw = h + Offset(rx * 0.58, -ry * 1.02);
      _shadedOval(canvas, jw, 4.0 * hs, 4.6 * hs, const Color(0xFFD9A32A), rim: 0.1);
      _shadedOval(canvas, jw, 2.5 * hs, 3.0 * hs, _c(def.projectileColor),
          rim: 0.2, subtleEdge: false);
      break;

    case Accessory.cap:
      hairCap();
      final Path dome = Path()
        ..moveTo(h.dx - rx * 1.08, h.dy - ry * 0.36)
        ..arcToPoint(Offset(h.dx + rx * 1.04, h.dy - ry * 0.42),
            radius: Radius.circular(rx * 1.15), clockwise: true)
        ..close();
      canvas.drawPath(
        dome,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0.30, -0.52),
            radius: 1.08,
            colors: <Color>[_lighten(accent, 0.34), accent, _darken(accent, 0.46)],
          ).createShader(_safeRect(dome.getBounds())),
      );
      // Curved stitched visor casting soft brow shadow.
      final Rect visorBot = Rect.fromCenter(
          center: h + Offset(rx * 1.12, -ry * 0.26), width: rx * 1.65, height: 6.2 * hs);
      canvas.drawOval(visorBot, Paint()..color = _darken(accent, 0.58));
      final Rect visorTop = visorBot.shift(Offset(0, -1.6 * hs));
      canvas.drawOval(
        visorTop,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[_lighten(accent, 0.20), accent, _darken(accent, 0.38)],
          ).createShader(visorTop),
      );
      break;

    case Accessory.headband:
      hairCap();
      for (int i = 0; i < 2; i++) {
        final double fl = math.sin(frame * 0.26 + i * 1.6) * 4.5;
        final Path tail = Path()
          ..moveTo(h.dx - rx * 0.94, h.dy - ry * 0.46 + i * 4 * hs)
          ..quadraticBezierTo(h.dx - rx * 1.78, h.dy - ry * 0.16 + i * 6 * hs + fl,
              h.dx - rx * 2.25, h.dy + ry * 0.38 + i * 7 * hs + fl)
          ..lineTo(h.dx - rx * 1.65, h.dy + ry * 0.48 + i * 6 * hs + fl)
          ..quadraticBezierTo(h.dx - rx * 1.38, h.dy + i * 5 * hs,
              h.dx - rx * 0.85, h.dy - ry * 0.20 + i * 4 * hs)
          ..close();
        final Color tc = i == 0 ? accent : _darken(accent, 0.20);
        canvas.drawPath(
          tail,
          Paint()
            ..shader = LinearGradient(
              colors: <Color>[_lighten(tc, 0.20), _darken(tc, 0.38)],
            ).createShader(_safeRect(tail.getBounds())),
        );
      }
      final Path band = Path()
        ..moveTo(h.dx - rx * 1.04, h.dy - ry * 0.62)
        ..quadraticBezierTo(h.dx, h.dy - ry * 0.92, h.dx + rx * 0.98, h.dy - ry * 0.56)
        ..lineTo(h.dx + rx * 0.92, h.dy - ry * 0.22)
        ..quadraticBezierTo(h.dx, h.dy - ry * 0.52, h.dx - rx * 0.98, h.dy - ry * 0.28)
        ..close();
      canvas.drawPath(
        band,
        Paint()
          ..shader = LinearGradient(
            colors: <Color>[_darken(accent, 0.38), accent, _lighten(accent, 0.28), _darken(accent, 0.18)],
          ).createShader(_safeRect(band.getBounds())),
      );
      break;

    case Accessory.headset:
      hairCap();
      canvas.drawArc(
        Rect.fromCenter(center: h + Offset(0, -1 * hs), width: rx * 2.25, height: ry * 2.15),
        math.pi * 0.96,
        math.pi * 1.04,
        false,
        Paint()
          ..color = const Color(0xFF28232C)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.4 * hs,
      );
      final Offset ec = h + Offset(-rx * 0.48, 0.8 * hs);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: ec + Offset(-1.2 * hs, 0), width: 9.8 * hs, height: 13.5 * hs),
            Radius.circular(4.8 * hs)),
        Paint()..color = const Color(0xFF1F1C22),
      );
      final Rect shell = Rect.fromCenter(center: ec, width: 9.0 * hs, height: 12.2 * hs);
      canvas.drawRRect(
        RRect.fromRectAndRadius(shell, Radius.circular(4.2 * hs)),
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0.35, -0.45),
            colors: <Color>[_lighten(accent, 0.42), accent, _darken(accent, 0.45)],
          ).createShader(shell),
      );
      final Path mic = Path()
        ..moveTo(ec.dx, ec.dy + 5.5 * hs)
        ..quadraticBezierTo(h.dx + rx * 0.35, h.dy + ry * 0.82, h.dx + rx * 0.86, h.dy + ry * 0.56);
      canvas.drawPath(
        mic,
        Paint()
          ..color = const Color(0xFF342E38)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4 * hs
          ..strokeCap = StrokeCap.round,
      );
      _shadedOval(canvas, h + Offset(rx * 0.90, ry * 0.56), 2.8 * hs, 2.8 * hs,
          const Color(0xFF25202A), rim: 0.2, subtleEdge: false);
      break;

    case Accessory.bun:
      hairCap();
      final Offset bc = h + Offset(-rx * 0.72, -ry * 0.92);
      _shadedOval(canvas, bc, 7.2 * hs, 7.2 * hs, hair, material: SurfaceMaterials.hair, rim: 0.22);
      _glasses3D(canvas, h, hs, cam, round: true);
      break;

    case Accessory.crown:
      hairCap();
      canvas.save();
      canvas.translate(h.dx - 0.5 * hs, h.dy - ry * 0.96);
      canvas.rotate(s.lying ? 0.35 : -0.05);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(0, -1 * hs), width: rx * 2.15, height: 8.5 * hs),
        Paint()..color = const Color(0xFF47161B),
      );
      final Path crown = Path()
        ..moveTo(-rx * 1.12, 4.5 * hs)
        ..lineTo(-rx * 1.12, -8.5 * hs)
        ..lineTo(-rx * 0.58, -1.5 * hs)
        ..lineTo(-rx * 0.22, -13.0 * hs)
        ..lineTo(rx * 0.16, -2.5 * hs)
        ..lineTo(rx * 0.58, -13.5 * hs)
        ..lineTo(rx * 0.92, -3.0 * hs)
        ..lineTo(rx * 1.16, -9.2 * hs)
        ..lineTo(rx * 1.16, 4.5 * hs)
        ..close();
      canvas.drawPath(
        crown,
        Paint()
          ..shader = const LinearGradient(
            colors: <Color>[Color(0xFFB57414), Color(0xFFEEC554), Color(0xFFFFF0AA), Color(0xFFC28218)],
          ).createShader(_safeRect(crown.getBounds())),
      );
      for (int i = 0; i < 3; i++) {
        _shadedOval(
          canvas,
          Offset((-rx * 0.62 + i * rx * 0.62), (-2.5 - (i == 1 ? 2.4 : 0)) * hs),
          2.4 * hs,
          2.8 * hs,
          accent,
          rim: 0.18,
          subtleEdge: false,
        );
      }
      canvas.restore();
      break;

    case Accessory.bat:
    case Accessory.slipper:
      hairCap();
      if (def.accessory == Accessory.bat) {
        canvas.drawArc(
          Rect.fromCenter(center: h, width: rx * 1.98, height: ry * 1.98),
          math.pi * 1.08,
          math.pi * 0.84,
          false,
          Paint()
            ..color = accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.4 * hs,
        );
      }
      break;

    case Accessory.laptopBag:
      hairCap();
      _glasses3D(canvas, h, hs, cam, round: false);
      break;
  }
}

void _glasses3D(Canvas canvas, Offset h, double hs, _Cam cam, {required bool round}) {
  final _V3 lv = cam.rot(const _V3(5.6, -2.0, 10.6));
  final Offset lc = h + Offset(lv.x * hs, lv.y * hs);
  final Paint framePaint = Paint()
    ..color = shade(const Color(0xFF5A4A3A), SurfaceMaterials.metal, const Vec3(0.3, 0.4, 0.87), _rig)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6 * hs;
  final Rect lens = round
      ? Rect.fromCircle(center: lc, radius: 5.8 * hs)
      : Rect.fromCenter(center: lc, width: 11.4 * hs, height: 8.4 * hs);
  final Paint lensFill = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[
        shade(const Color(0xFF9AD4FF), SurfaceMaterials.glass, const Vec3(0.45, 0.35, 0.82), _rig).withValues(alpha: 0.42),
        const Color(0xFF9AD4FF).withValues(alpha: 0.14),
        _warmLight.withValues(alpha: 0.22),
      ],
    ).createShader(lens);
  if (round) {
    canvas.drawOval(lens, lensFill);
    canvas.drawOval(lens, framePaint);
  } else {
    final RRect rr = RRect.fromRectAndRadius(lens, Radius.circular(2.2 * hs));
    canvas.drawRRect(rr, lensFill);
    canvas.drawRRect(rr, framePaint);
  }
  canvas.drawLine(h + Offset(0, -3.5 * hs), h + Offset(-8.8 * hs, -4.2 * hs), framePaint);
}

// ---------------------------------------------------------------------------
// Energy effects
// ---------------------------------------------------------------------------

void _drawAura(Canvas canvas, FighterDef def, _Skeleton s, _Cam cam, int frame) {
  final Color energy = _c(def.projectileColor);
  final double strength = s.aura;
  final _P2 ph = cam.project(_V3(s.hip.dx, -78, 0));
  final double es = ph.s;
  final Rect glowRect = Rect.fromCenter(center: ph.pos, width: 158 * es, height: 205 * es);
  canvas.drawOval(
    glowRect,
    Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          _lighten(energy, 0.38).withValues(alpha: 0.34 * strength),
          energy.withValues(alpha: 0.14 * strength),
          energy.withValues(alpha: 0.0),
        ],
        stops: const <double>[0.0, 0.56, 1.0],
      ).createShader(glowRect),
  );
  for (int i = 0; i < 9; i++) {
    final double t = i / 8;
    final double baseX = s.hip.dx - 40 + t * 80;
    final double flicker = 0.72 + 0.28 * math.sin(frame * 0.55 + i * 2.39);
    final double height = (60 + 74 * math.sin(t * math.pi)) * strength * flicker;
    final double sway = math.sin(frame * 0.3 + i * 1.7) * 7;
    final Path flame = Path()
      ..moveTo(baseX - 12, 2)
      ..quadraticBezierTo(baseX - 14, -height * 0.55, baseX + sway, -height)
      ..quadraticBezierTo(baseX + 14, -height * 0.55, baseX + 12, 2)
      ..close();
    canvas.drawPath(
      flame,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: <Color>[
            _lighten(energy, 0.55).withValues(alpha: 0.52 * strength),
            energy.withValues(alpha: 0.30 * strength),
            energy.withValues(alpha: 0.0),
          ],
        ).createShader(_safeRect(flame.getBounds())),
    );
  }
  for (int i = 0; i < 10; i++) {
    final double phase = (frame * 0.022 + i * 0.137) % 1.0;
    final double x = s.hip.dx - 42 + ((i * 37) % 84) + math.sin(frame * 0.2 + i * 2.1) * 5;
    final double y = -phase * 165;
    canvas.drawCircle(
      Offset(x, y),
      (2.8 * (1 - phase) + 0.8) * es,
      Paint()..color = _lighten(energy, 0.5).withValues(alpha: 0.85 * strength * (1 - phase)),
    );
  }
  canvas.drawOval(
    Rect.fromCenter(center: Offset(s.hip.dx, 3), width: 122 * es, height: 22 * es),
    Paint()
      ..color = _lighten(energy, 0.3).withValues(alpha: 0.58 * strength)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2 * es,
  );
}

void _drawShield3D(Canvas canvas, FighterDef def, _Skeleton s, _Cam cam, int frame) {
  final Color accent = _c(def.accentColor);
  final _P2 pc = cam.project(_V3(s.chest.dx + 16, s.chest.dy + 8, 8));
  final double ss = pc.s;
  final double rad = 54 * ss;
  final double pulse = 0.78 + 0.22 * math.sin(frame * 0.3);
  final double alpha = (s.shieldHit ? 0.95 : 0.62) * pulse;
  final Rect sRect = Rect.fromCircle(center: pc.pos, radius: rad);
  canvas.drawArc(
    sRect,
    -1.28,
    2.56,
    true,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.35, -0.35),
        colors: <Color>[
          const Color(0xFFFFFFFF).withValues(alpha: alpha * 0.32),
          accent.withValues(alpha: alpha * 0.24),
          accent.withValues(alpha: 0.02),
        ],
      ).createShader(sRect),
  );
  canvas.drawArc(
    sRect,
    -1.28,
    2.56,
    false,
    Paint()
      ..color = accent.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s.shieldHit ? 7.0 : 5.0) * ss
      ..strokeCap = StrokeCap.round,
  );
  canvas.drawArc(
    Rect.fromCenter(center: pc.pos + Offset(rad * 0.25, 0), width: rad * 0.95, height: rad * 1.85),
    -1.22,
    2.44,
    false,
    Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: alpha * 0.42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * ss,
  );
  if (s.shieldHit) {
    final double ripple = (frame % 12) / 12;
    canvas.drawCircle(
      pc.pos + Offset(52 * ss, 0),
      (8 + ripple * 28) * ss,
      Paint()
        ..color = _lighten(accent, 0.35).withValues(alpha: 0.65 * (1 - ripple))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8 * ss,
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
  final double r = (10 + 16 * s.orb) * c.s;
  final Rect hr = Rect.fromCircle(center: c.pos, radius: r * 2.2);
  canvas.drawCircle(
    c.pos,
    r * 2.2,
    Paint()
      ..shader = RadialGradient(
        colors: <Color>[energy.withValues(alpha: 0.45), energy.withValues(alpha: 0.0)],
      ).createShader(hr),
  );
  canvas.save();
  canvas.translate(c.pos.dx, c.pos.dy);
  canvas.rotate(-0.42);
  canvas.drawArc(
    Rect.fromCenter(center: Offset.zero, width: r * 2.9, height: r * 0.90),
    math.pi,
    math.pi,
    false,
    Paint()
      ..color = _lighten(energy, 0.45).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * c.s,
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
  final double r = (10 + 16 * s.orb + math.sin(frame * 0.5) * 1.8) * c.s;
  _shadedOval(canvas, c.pos, r, r, energy, rim: 0.4, subtleEdge: false);
  canvas.drawCircle(c.pos, r * 0.40, Paint()..color = const Color(0xFFFFFFFF));
  canvas.save();
  canvas.translate(c.pos.dx, c.pos.dy);
  canvas.rotate(-0.42);
  canvas.drawArc(
    Rect.fromCenter(center: Offset.zero, width: r * 2.9, height: r * 0.90),
    0,
    math.pi,
    false,
    Paint()
      ..color = _lighten(energy, 0.75).withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8 * c.s
      ..strokeCap = StrokeCap.round,
  );
  canvas.restore();
  for (int i = 0; i < 6; i++) {
    final double a = frame * 0.16 + i * math.pi / 3;
    final Offset p = c.pos + Offset(math.cos(a) * r * 1.48, math.sin(a) * r * 0.62);
    final double ps = 0.7 + 0.45 * math.sin(a);
    _shadedOval(canvas, p, 2.3 * c.s * ps, 2.3 * c.s * ps, _lighten(energy, 0.6),
        rim: 0.0, subtleEdge: false);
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
        ).createShader(_safeRect(Rect.fromPoints(start, end)))
        ..strokeWidth = 2.8 * o.s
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
        Offset(dir * (12 + phase * 22) * hs, (-10 - phase * 14 + phase * phase * 26) * hs);
    final double alpha = 0.88 * (1 - phase);
    final Path drop = Path()
      ..moveTo(p.dx, p.dy - 4.5 * hs)
      ..quadraticBezierTo(p.dx + 3.2 * hs, p.dy + 1 * hs, p.dx, p.dy + 4.0 * hs)
      ..quadraticBezierTo(p.dx - 3.2 * hs, p.dy + 1 * hs, p.dx, p.dy - 4.5 * hs)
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
        ).createShader(_safeRect(drop.getBounds())),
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
    final Offset p = ph.pos + Offset(math.cos(a) * 26 * hs, (-23 + math.sin(a) * 7) * hs);
    _miniStar3D(canvas, p, 7.2 * hs * depthScale, frame * 0.06 + i);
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
        colors: <Color>[Color(0xFFFFF4A8), Color(0xFFFFC53D), Color(0xFFD98712)],
      ).createShader(_safeRect(p.getBounds())),
  );
}

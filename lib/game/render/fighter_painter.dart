import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:desi_dangal/data/fighters.dart';
import 'package:desi_dangal/game/engine/engine.dart';

/// Cartoon vector fighter painter for DESI DANGAL.
///
/// Draws a ~150px tall fighter standing with feet at (`f.x`, `f.y`) in
/// logical arena coordinates (960x540, ground y=460). Poses are computed
/// per [FighterState] as hand/foot targets with two-bone IK elbows/knees,
/// so every state (idle bounce, walk cycle, punch, kick, grab, special,
/// super, block, hitstun, knockdown, KO, win) reads clearly. Identity
/// comes from the fighter's colours + [Accessory]. All original shapes.

const Color _outline = Color(0xFF2B2118);
const double _groundY = 460;

Color _c(int argb) => Color(argb);

Color _darken(Color c, double f) =>
    Color.lerp(c, const Color(0xFF000000), f.clamp(0.0, 1.0).toDouble())!;

Color _lighten(Color c, double f) =>
    Color.lerp(c, const Color(0xFFFFFFFF), f.clamp(0.0, 1.0).toDouble())!;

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

void paintFighter(Canvas canvas, FighterEntity f, int frame) {
  final FighterDef def = f.def;
  final double fx = f.x.toDouble();
  final double fy = f.y.toDouble();
  final double facing = f.facing >= 0 ? 1.0 : -1.0;
  final bool down =
      f.state == FighterState.knockdown || f.state == FighterState.ko;

  // Ground shadow, shrinking/fading as the fighter rises.
  final double heightAbove = (_groundY - fy).clamp(0.0, 320.0).toDouble();
  final double shadowW = down
      ? 150.0
      : math.max(44.0, 96.0 - heightAbove * 0.16);
  final double shadowA = 0.34 * (1 - heightAbove / 420).clamp(0.25, 1.0).toDouble();
  canvas.drawOval(
    Rect.fromCenter(
        center: Offset(fx + (down ? -facing * 8 : 0), _groundY + 7),
        width: shadowW,
        height: shadowW * 0.20),
    Paint()..color = const Color(0xFF000000).withValues(alpha: shadowA),
  );

  final _Skeleton s = _pose(f, frame);

  canvas.save();
  canvas.translate(fx, fy);
  canvas.scale(facing, 1);

  if (s.flash > 0.02) {
    canvas.saveLayer(
      const Rect.fromLTWH(-110, -205, 220, 215),
      Paint(),
    );
    _drawBody(canvas, def, f, s, frame);
    canvas.drawRect(
      const Rect.fromLTWH(-110, -205, 220, 215),
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: s.flash * 0.75)
        ..blendMode = BlendMode.srcIn,
    );
    canvas.restore();
  } else {
    _drawBody(canvas, def, f, s, frame);
  }
  canvas.restore();
}

// ---------------------------------------------------------------------------
// Pose computation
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
    s.head = s.chest + Offset(math.sin(headLean) * 23, -math.cos(headLean) * 23);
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
      s.nearFoot = Offset(math.sin(ph) * 30,
          -math.max(0.0, math.sin(ph + 1.2)) * 13);
      s.farFoot = Offset(math.sin(ph + math.pi) * 30,
          -math.max(0.0, math.sin(ph + math.pi + 1.2)) * 13);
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
      final double tuck = math.sin(p * math.pi); // tucked mid-flight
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
        // Low crouching sweep along the ground.
        setTorso(4 * e, -52, 0.30 * e + 0.08, -0.06 * e);
        s.nearFoot = _lerpO(const Offset(24, 0), const Offset(84, -4), e);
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
        // Dashing shoulder/elbow strike wrapped in energy.
        final double e = _attackCurve(sf, 36);
        setTorso(12 * e, -76, 0.14 + 0.34 * e, -0.08 * e);
        s.nearHand = s.chest + Offset(34 + 26 * e, 10);
        s.farHand = s.chest + const Offset(-16, 20);
        s.nearFoot = Offset(6 + 26 * e, -6 * math.sin(e * math.pi));
        s.farFoot = Offset(-30 + 18 * e, 0);
        s.speedLines = e > 0.4;
      } else {
        // Charge an energy orb, then thrust it forward.
        if (p < 0.58) {
          final double q = _easeOut(p / 0.58);
          setTorso(-2, -74 - q * 2, 0.20, 0.10);
          final Offset gather = s.chest + const Offset(26, 26);
          s.nearHand = _lerpO(s.chest + const Offset(29, 7), gather, q);
          s.farHand = _lerpO(
              s.chest + const Offset(18, 17), gather + const Offset(-4, 7), q);
          s.orb = 0.25 + 0.75 * q;
        } else {
          final double q = _easeOut((p - 0.58) / 0.42);
          setTorso(7 * q, -78, 0.12 + 0.22 * q, -0.05);
          s.nearHand = _lerpO(s.chest + const Offset(26, 26),
              s.chest + const Offset(60, 8), q);
          s.farHand = _lerpO(s.chest + const Offset(22, 33),
              s.chest + const Offset(54, 18), q);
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
      s.orb = rise * 0.8;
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
// Body drawing
// ---------------------------------------------------------------------------

void _drawBody(
    Canvas canvas, FighterDef def, FighterEntity f, _Skeleton s, int frame) {
  final Color primary = _c(def.primaryColor);
  final Color secondary = _c(def.secondaryColor);
  final Color skin = _c(def.skinColor);
  final Color accent = _c(def.accentColor);
  final double healthRatio = f.maxHealth > 0
      ? _clamp01(f.health / f.maxHealth)
      : 1.0;

  if (s.aura > 0.02) {
    _drawAura(canvas, def, s, frame);
  }

  final Offset nearShoulder = s.chest + const Offset(9, 1);
  final Offset farShoulder = s.chest + const Offset(-8, 2);
  final Offset nearHip = s.hip + const Offset(7, 3);
  final Offset farHip = s.hip + const Offset(-7, 3);

  // Far limbs first (slightly darker for depth).
  _leg(canvas, farHip, s.farFoot, _darken(secondary, 0.18), accent,
      lying: s.lying);
  _arm(canvas, farShoulder, s.farHand, _darken(primary, 0.18),
      _darken(skin, 0.10), s.openHands);
  if (def.accessory == Accessory.bat) {
    _batOnBack(canvas, s, accent);
  }

  _torso(canvas, def, s, frame);

  // Near leg over the kurta hem, then head, then near arm.
  _leg(canvas, nearHip, s.nearFoot, secondary, accent, lying: s.lying);
  _head(canvas, def, s, frame, healthRatio);
  _arm(canvas, nearShoulder, s.nearHand, primary, skin, s.openHands);
  if (def.accessory == Accessory.slipper) {
    _slipperInHand(canvas, s, accent, frame);
  }

  if (s.shield) _drawShield(canvas, def, s, frame);
  if (s.orb > 0.02) _drawOrb(canvas, def, s, frame);
  if (s.speedLines) _drawSpeedLines(canvas, s, frame);
  if (healthRatio < 0.38 && !s.lying && f.state != FighterState.win) {
    _drawSweat(canvas, s, frame);
  }
  if (s.lying) _drawDizzyStars(canvas, s, frame, f.state == FighterState.ko);
}

/// Two-bone IK: joint position for root->target with segment lengths.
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

void _limb(Canvas canvas, Offset a, Offset joint, Offset b, Color upper,
    Color lower, double wUpper, double wLower) {
  Paint stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;
  // Outline pass, then colour pass.
  canvas.drawLine(a, joint, stroke(_outline, wUpper + 4.5));
  canvas.drawLine(joint, b, stroke(_outline, wLower + 4.5));
  canvas.drawLine(a, joint, stroke(upper, wUpper));
  canvas.drawLine(joint, b, stroke(lower, wLower));
  canvas.drawCircle(joint, wLower * 0.52, Paint()..color = lower);
}

void _leg(Canvas canvas, Offset hip, Offset foot, Color pants, Color accent,
    {required bool lying}) {
  final Offset ankle = foot + const Offset(-2, -7);
  final Offset knee = _ik(hip, ankle, 43, 41, lying ? -1 : 1);
  _limb(canvas, hip, knee, ankle, pants, pants, 16, 13);
  // Shoe: rounded toe pointing forward, accent sole.
  final Rect shoe = Rect.fromCenter(
      center: foot + const Offset(5, -5), width: 29, height: 13);
  canvas.drawRRect(
    RRect.fromRectAndRadius(shoe, const Radius.circular(6)),
    Paint()..color = const Color(0xFF33302C),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(shoe, const Radius.circular(6)),
    Paint()
      ..color = _outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2,
  );
  canvas.drawLine(foot + const Offset(-8, -1.5), foot + const Offset(18, -1.5),
      Paint()
        ..color = accent
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round);
  canvas.drawLine(foot + const Offset(0, -10), foot + const Offset(10, -10),
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.75)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round);
}

void _arm(Canvas canvas, Offset shoulder, Offset hand, Color sleeve,
    Color skin, bool openHand) {
  // Elbows bend down/back.
  final Offset elbow = _ik(shoulder, hand, 34, 32, -1);
  _limb(canvas, shoulder, elbow, hand, sleeve, skin, 14, 11.5);
  // Sleeve cuff.
  canvas.drawCircle(elbow, 8, Paint()..color = sleeve);
  canvas.drawCircle(
      elbow,
      8,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
  // Fist / open palm.
  final double r = openHand ? 9.5 : 8.5;
  canvas.drawCircle(hand, r, Paint()..color = skin);
  canvas.drawCircle(
      hand,
      r,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2);
  if (openHand) {
    for (int i = -1; i <= 1; i++) {
      canvas.drawLine(
        hand + Offset(6, i * 5.0),
        hand + Offset(14, i * 7.0),
        Paint()
          ..color = skin
          ..strokeWidth = 4.4
          ..strokeCap = StrokeCap.round,
      );
    }
  } else {
    // Knuckle lines.
    canvas.drawArc(
      Rect.fromCircle(center: hand + const Offset(2, 0), radius: 5),
      -1.1,
      2.2,
      false,
      Paint()
        ..color = _darken(skin, 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
  }
}

void _torso(Canvas canvas, FighterDef def, _Skeleton s, int frame) {
  final Color primary = _c(def.primaryColor);
  final Color accent = _c(def.accentColor);
  final Offset chest = s.chest;
  final Offset hip = s.hip;

  // Kurta/shirt body with a flared hem.
  final Path body = Path()
    ..moveTo(chest.dx - 15, chest.dy - 3)
    ..quadraticBezierTo(
        chest.dx, chest.dy - 9, chest.dx + 15, chest.dy - 4)
    ..lineTo(hip.dx + 16, hip.dy + 2)
    ..lineTo(hip.dx + 21, hip.dy + 18)
    ..quadraticBezierTo(hip.dx, hip.dy + 24, hip.dx - 21, hip.dy + 18)
    ..lineTo(hip.dx - 16, hip.dy + 2)
    ..close();
  canvas.drawPath(body, Paint()..color = primary);
  // Far-side shading.
  canvas.save();
  canvas.clipPath(body);
  canvas.drawRect(
    Rect.fromLTWH(chest.dx - 24, chest.dy - 12, 22, 76),
    Paint()..color = const Color(0xFF000000).withValues(alpha: 0.16),
  );
  // Chest highlight stripe.
  canvas.drawRect(
    Rect.fromLTWH(chest.dx + 9, chest.dy - 8, 5, 62),
    Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.14),
  );
  canvas.restore();
  canvas.drawPath(
      body,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeJoin = StrokeJoin.round);

  // V-neck + button placket.
  final Path vneck = Path()
    ..moveTo(chest.dx - 7, chest.dy - 7)
    ..lineTo(chest.dx + 8, chest.dy - 7)
    ..lineTo(chest.dx + 1, chest.dy + 9)
    ..close();
  canvas.drawPath(vneck, Paint()..color = _darken(primary, 0.3));
  canvas.drawPath(
      vneck,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2);
  for (int i = 0; i < 3; i++) {
    final double t = 0.32 + i * 0.2;
    final Offset p = _lerpO(chest, hip, t) + const Offset(1, 4);
    canvas.drawCircle(p, 2.1, Paint()..color = _lighten(accent, 0.15));
  }

  // Belt / sash with a fluttering tail at the back.
  final Path sash = Path()
    ..moveTo(hip.dx - 17, hip.dy - 4)
    ..lineTo(hip.dx + 17, hip.dy - 1)
    ..lineTo(hip.dx + 18, hip.dy + 9)
    ..lineTo(hip.dx - 18, hip.dy + 6)
    ..close();
  canvas.drawPath(sash, Paint()..color = accent);
  canvas.drawPath(
      sash,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round);
  canvas.drawCircle(hip + const Offset(13, 4), 5,
      Paint()..color = _darken(accent, 0.18));
  final double flutter = math.sin(frame * 0.22) * 4;
  final Path tail = Path()
    ..moveTo(hip.dx - 16, hip.dy + 4)
    ..quadraticBezierTo(hip.dx - 30, hip.dy + 14 + flutter,
        hip.dx - 27, hip.dy + 30 + flutter)
    ..lineTo(hip.dx - 17, hip.dy + 26)
    ..quadraticBezierTo(hip.dx - 19, hip.dy + 14, hip.dx - 12, hip.dy + 8)
    ..close();
  canvas.drawPath(tail, Paint()..color = _darken(accent, 0.1));

  if (def.accessory == Accessory.laptopBag) {
    _laptopBag(canvas, def, s);
  }
}

void _laptopBag(Canvas canvas, FighterDef def, _Skeleton s) {
  final Color accent = _c(def.accentColor);
  // Diagonal strap across the torso.
  canvas.drawLine(
    s.chest + const Offset(-11, -4),
    s.hip + const Offset(15, 8),
    Paint()
      ..color = const Color(0xFF3A332C)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round,
  );
  // Bag at the far hip.
  final Rect bag = Rect.fromLTWH(s.hip.dx - 42, s.hip.dy - 2, 36, 30);
  canvas.drawRRect(
    RRect.fromRectAndRadius(bag, const Radius.circular(6)),
    Paint()..color = const Color(0xFF4A4238),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(bag, const Radius.circular(6)),
    Paint()
      ..color = _outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2,
  );
  canvas.drawRect(Rect.fromLTWH(bag.left, bag.top, bag.width, 12),
      Paint()..color = const Color(0xFF5B5142));
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset(bag.center.dx, bag.top + 13),
            width: 12,
            height: 8),
        const Radius.circular(2)),
    Paint()..color = accent,
  );
  canvas.drawArc(
    Rect.fromLTWH(bag.left + 9, bag.top - 9, 18, 12),
    math.pi,
    math.pi,
    false,
    Paint()
      ..color = const Color(0xFF3A332C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4,
  );
}

void _batOnBack(Canvas canvas, _Skeleton s, Color accent) {
  canvas.save();
  canvas.translate(s.chest.dx - 9, s.chest.dy + 4);
  canvas.rotate(-0.62);
  // Handle peeking over the shoulder, blade down the back.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        const Rect.fromLTWH(-3.5, -58, 7, 30), const Radius.circular(3)),
    Paint()..color = const Color(0xFF3A2E22),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        const Rect.fromLTWH(-10, -32, 20, 66), const Radius.circular(7)),
    Paint()..color = const Color(0xFFD9A05B),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        const Rect.fromLTWH(-10, -32, 20, 66), const Radius.circular(7)),
    Paint()
      ..color = _outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2,
  );
  canvas.drawRect(const Rect.fromLTWH(-10, 8, 20, 9),
      Paint()..color = accent);
  canvas.drawLine(const Offset(0, -28), const Offset(0, 30),
      Paint()
        ..color = const Color(0xFFB57F3E)
        ..strokeWidth = 2.4);
  canvas.restore();
}

void _slipperInHand(Canvas canvas, _Skeleton s, Color accent, int frame) {
  canvas.save();
  canvas.translate(s.nearHand.dx, s.nearHand.dy);
  canvas.rotate(-0.5 + math.sin(frame * 0.18) * 0.08);
  // Sole.
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(9, 0), width: 36, height: 14),
    Paint()..color = accent,
  );
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(9, 0), width: 36, height: 14),
    Paint()
      ..color = _outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2,
  );
  // Toe post + straps.
  canvas.drawLine(const Offset(20, 0), const Offset(8, -7),
      Paint()
        ..color = _darken(accent, 0.25)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round);
  canvas.drawLine(const Offset(20, 0), const Offset(8, 7),
      Paint()
        ..color = _darken(accent, 0.25)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round);
  canvas.drawCircle(const Offset(20, 0), 3.4,
      Paint()..color = const Color(0xFFFFF3C4));
  canvas.restore();
}

// ---------------------------------------------------------------------------
// Head, face, accessories
// ---------------------------------------------------------------------------

void _head(Canvas canvas, FighterDef def, _Skeleton s, int frame,
    double healthRatio) {
  final Color skin = _c(def.skinColor);
  final Color hair = _c(def.hairColor);
  final Offset h = s.head;
  const double r = 17.5;

  // Neck.
  canvas.drawRect(
    Rect.fromCenter(
        center: Offset(h.dx - 2, h.dy + r - 2), width: 13, height: 14),
    Paint()..color = _darken(skin, 0.12),
  );

  // Face.
  canvas.drawCircle(h, r, Paint()..color = skin);
  canvas.drawCircle(
      h,
      r,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6);
  // Ear.
  canvas.drawCircle(h + const Offset(-6, 2), 4.6,
      Paint()..color = _darken(skin, 0.08));
  canvas.drawCircle(
      h + const Offset(-6, 2),
      4.6,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8);
  // Cheek blush / bruise.
  if (s.expr == _Expr.happy || s.expr == _Expr.normal) {
    canvas.drawCircle(h + const Offset(9, 6), 4.4,
        Paint()..color = const Color(0xFFFF8FA3).withValues(alpha: 0.35));
  }
  if (healthRatio < 0.35) {
    canvas.drawCircle(h + const Offset(8, 3), 5,
        Paint()..color = const Color(0xFF7B5EA7).withValues(alpha: 0.4));
  }

  _face(canvas, def, s, frame);
  _hairAndAccessory(canvas, def, s, frame);
}

void _face(Canvas canvas, FighterDef def, _Skeleton s, int frame) {
  final Offset h = s.head;
  final Color hair = _c(def.hairColor);
  final Paint ink = Paint()
    ..color = const Color(0xFF241A12)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4
    ..strokeCap = StrokeCap.round;
  final Offset eye = h + const Offset(7.5, -2.5);

  switch (s.expr) {
    case _Expr.ko:
      // X eye.
      canvas.drawLine(eye + const Offset(-4, -4), eye + const Offset(4, 4), ink);
      canvas.drawLine(eye + const Offset(4, -4), eye + const Offset(-4, 4), ink);
      break;
    case _Expr.hurt:
      // Squeezed > eye.
      canvas.drawLine(eye + const Offset(-4, -4.5), eye + const Offset(3.5, 0), ink);
      canvas.drawLine(eye + const Offset(3.5, 0), eye + const Offset(-4, 4.5), ink);
      break;
    case _Expr.happy:
      // Upward arc eye.
      canvas.drawArc(Rect.fromCircle(center: eye, radius: 4.6), math.pi * 1.08,
          math.pi * 0.84, false, ink);
      break;
    case _Expr.normal:
    case _Expr.angry:
    case _Expr.grit:
    case _Expr.focused:
      canvas.drawOval(
        Rect.fromCenter(center: eye, width: 8.4, height: 10),
        Paint()..color = const Color(0xFFFFFFFF),
      );
      canvas.drawOval(
        Rect.fromCenter(center: eye, width: 8.4, height: 10),
        Paint()
          ..color = _outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7,
      );
      final double lookX = s.expr == _Expr.focused ? 2.2 : 1.6;
      canvas.drawCircle(eye + Offset(lookX, 0.4), 2.7,
          Paint()..color = const Color(0xFF241A12));
      canvas.drawCircle(eye + Offset(lookX + 0.9, -0.8), 0.95,
          Paint()..color = const Color(0xFFFFFFFF));
      break;
  }

  // Eyebrow.
  final Paint brow = Paint()
    ..color = hair
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.4
    ..strokeCap = StrokeCap.round;
  final double browY = h.dy - 10;
  switch (s.expr) {
    case _Expr.angry:
    case _Expr.grit:
      canvas.drawLine(Offset(h.dx + 1, browY - 2.5),
          Offset(h.dx + 13, browY + 2.5), brow);
      break;
    case _Expr.happy:
      canvas.drawArc(
          Rect.fromCenter(
              center: Offset(h.dx + 7, browY + 1), width: 13, height: 8),
          math.pi * 1.1,
          math.pi * 0.8,
          false,
          brow);
      break;
    case _Expr.hurt:
    case _Expr.ko:
      canvas.drawLine(Offset(h.dx + 1, browY + 2),
          Offset(h.dx + 13, browY - 3), brow);
      break;
    case _Expr.normal:
    case _Expr.focused:
      canvas.drawLine(
          Offset(h.dx + 1.5, browY), Offset(h.dx + 12.5, browY - 0.8), brow);
      break;
  }

  // Nose.
  canvas.drawLine(h + const Offset(15.5, 1), h + const Offset(13.5, 5),
      Paint()
        ..color = _darken(_c(def.skinColor), 0.3)
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round);

  // Moustache for pagri / crown / laptop-bag characters.
  final bool moustache = def.accessory == Accessory.pagri ||
      def.accessory == Accessory.crown ||
      def.accessory == Accessory.laptopBag;
  if (moustache && s.expr != _Expr.ko) {
    final Path mo = Path()
      ..moveTo(h.dx + 3, h.dy + 8.5)
      ..quadraticBezierTo(h.dx + 10, h.dy + 6.5, h.dx + 16, h.dy + 9.5)
      ..quadraticBezierTo(h.dx + 10, h.dy + 12, h.dx + 3, h.dy + 11)
      ..close();
    canvas.drawPath(mo, Paint()..color = hair);
  }
  // Regal beard for the crowned boss.
  if (def.accessory == Accessory.crown) {
    final Path beard = Path()
      ..moveTo(h.dx - 14, h.dy + 2)
      ..quadraticBezierTo(h.dx - 12, h.dy + 20, h.dx + 2, h.dy + 23)
      ..quadraticBezierTo(h.dx + 14, h.dy + 20, h.dx + 15, h.dy + 7)
      ..quadraticBezierTo(h.dx + 8, h.dy + 13, h.dx, h.dy + 13)
      ..quadraticBezierTo(h.dx - 9, h.dy + 13, h.dx - 14, h.dy + 2)
      ..close();
    canvas.drawPath(
        beard, Paint()..color = hair.withValues(alpha: 0.92));
  }

  // Mouth.
  final Offset mouth = h + const Offset(9.5, 10.5);
  switch (s.expr) {
    case _Expr.happy:
      canvas.drawArc(Rect.fromCenter(center: mouth, width: 13, height: 11),
          0.15 * math.pi, 0.7 * math.pi, false, ink..strokeWidth = 2.8);
      break;
    case _Expr.grit:
      final Rect teeth =
          Rect.fromCenter(center: mouth, width: 12, height: 6.5);
      canvas.drawRRect(RRect.fromRectAndRadius(teeth, const Radius.circular(2)),
          Paint()..color = const Color(0xFFFFFFFF));
      canvas.drawRRect(
          RRect.fromRectAndRadius(teeth, const Radius.circular(2)),
          Paint()
            ..color = _outline
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8);
      for (int i = 1; i < 3; i++) {
        canvas.drawLine(Offset(teeth.left + i * 4, teeth.top),
            Offset(teeth.left + i * 4, teeth.bottom),
            Paint()
              ..color = const Color(0xFFB9B2A6)
              ..strokeWidth = 1.4);
      }
      break;
    case _Expr.hurt:
    case _Expr.ko:
      canvas.drawOval(
        Rect.fromCenter(center: mouth, width: 8.5, height: 10.5),
        Paint()..color = const Color(0xFF6E2B2B),
      );
      canvas.drawOval(
        Rect.fromCenter(
            center: mouth + const Offset(0, 2.6), width: 5.5, height: 4),
        Paint()..color = const Color(0xFFE56B7A),
      );
      break;
    case _Expr.angry:
      canvas.drawLine(mouth + const Offset(-5, 1.5),
          mouth + const Offset(5, -1), ink);
      break;
    case _Expr.normal:
    case _Expr.focused:
      canvas.drawArc(Rect.fromCenter(center: mouth, width: 10, height: 8),
          0.2 * math.pi, 0.55 * math.pi, false, ink);
      break;
  }
}

void _hairAndAccessory(
    Canvas canvas, FighterDef def, _Skeleton s, int frame) {
  final Offset h = s.head;
  final Color hair = _c(def.hairColor);
  final Color accent = _c(def.accentColor);
  const double r = 17.5;

  void hairCap() {
    final Path cap = Path()
      ..moveTo(h.dx - r + 1, h.dy + 3)
      ..arcToPoint(Offset(h.dx + r - 3, h.dy - 6),
          radius: const Radius.circular(r + 1.5), clockwise: true)
      ..quadraticBezierTo(h.dx + 8, h.dy - 13, h.dx + 2, h.dy - 10)
      ..quadraticBezierTo(h.dx - 4, h.dy - 14, h.dx - 9, h.dy - 9)
      ..quadraticBezierTo(h.dx - 14, h.dy - 4, h.dx - r + 1, h.dy + 3)
      ..close();
    canvas.drawPath(cap, Paint()..color = hair);
    canvas.drawPath(
        cap,
        Paint()
          ..color = _outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round);
  }

  switch (def.accessory) {
    case Accessory.pagri:
      // Wrapped turban with fold lines, jewel and a hanging tail.
      final Path wrap = Path()
        ..moveTo(h.dx - 21, h.dy - 4)
        ..quadraticBezierTo(h.dx - 24, h.dy - 26, h.dx - 4, h.dy - 33)
        ..quadraticBezierTo(h.dx + 18, h.dy - 36, h.dx + 21, h.dy - 18)
        ..quadraticBezierTo(h.dx + 22, h.dy - 7, h.dx + 14, h.dy - 5)
        ..quadraticBezierTo(h.dx, h.dy - 10, h.dx - 21, h.dy - 4)
        ..close();
      canvas.drawPath(wrap, Paint()..color = accent);
      canvas.drawPath(
          wrap,
          Paint()
            ..color = _outline
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..strokeJoin = StrokeJoin.round);
      for (int i = 0; i < 3; i++) {
        canvas.drawArc(
          Rect.fromCenter(
              center: Offset(h.dx - 2, h.dy - 8 - i * 2),
              width: 40 - i * 7,
              height: 34 - i * 6),
          math.pi * 1.12,
          math.pi * 0.76,
          false,
          Paint()
            ..color = _darken(accent, 0.22)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4,
        );
      }
      // Front jewel + plume.
      canvas.drawCircle(h + const Offset(10, -20), 4.6,
          Paint()..color = _c(def.projectileColor));
      canvas.drawCircle(
          h + const Offset(10, -20),
          4.6,
          Paint()
            ..color = const Color(0xFFFFD166)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
      final double sway = math.sin(frame * 0.14) * 2.4;
      final Path plume = Path()
        ..moveTo(h.dx + 10, h.dy - 24)
        ..quadraticBezierTo(h.dx + 16 + sway, h.dy - 40, h.dx + 24 + sway,
            h.dy - 42)
        ..quadraticBezierTo(h.dx + 15 + sway, h.dy - 33, h.dx + 13, h.dy - 23)
        ..close();
      canvas.drawPath(plume, Paint()..color = _lighten(accent, 0.3));
      // Tail cloth behind.
      final Path tail = Path()
        ..moveTo(h.dx - 19, h.dy - 8)
        ..quadraticBezierTo(h.dx - 27, h.dy + 8, h.dx - 23, h.dy + 24)
        ..lineTo(h.dx - 13, h.dy + 20)
        ..quadraticBezierTo(h.dx - 16, h.dy + 4, h.dx - 12, h.dy - 6)
        ..close();
      canvas.drawPath(tail, Paint()..color = _darken(accent, 0.12));
      break;

    case Accessory.cap:
      hairCap();
      final Path dome = Path()
        ..moveTo(h.dx - 18, h.dy - 7)
        ..arcToPoint(Offset(h.dx + 17, h.dy - 8),
            radius: const Radius.circular(19), clockwise: true)
        ..close();
      canvas.drawPath(dome, Paint()..color = accent);
      canvas.drawPath(
          dome,
          Paint()
            ..color = _outline
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..strokeJoin = StrokeJoin.round);
      canvas.drawOval(
        Rect.fromCenter(
            center: h + const Offset(20, -6), width: 26, height: 8),
        Paint()..color = _darken(accent, 0.16),
      );
      canvas.drawOval(
        Rect.fromCenter(
            center: h + const Offset(20, -6), width: 26, height: 8),
        Paint()
          ..color = _outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.drawCircle(h + const Offset(0, -24), 3.4,
          Paint()..color = _darken(accent, 0.25));
      canvas.drawArc(
        Rect.fromCenter(center: h + const Offset(0, -8), width: 30, height: 30),
        math.pi * 1.15,
        math.pi * 0.7,
        false,
        Paint()
          ..color = _darken(accent, 0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
      break;

    case Accessory.headband:
      hairCap();
      final Path band = Path()
        ..moveTo(h.dx - 17, h.dy - 13)
        ..quadraticBezierTo(h.dx, h.dy - 19, h.dx + 16, h.dy - 12)
        ..lineTo(h.dx + 15, h.dy - 4)
        ..quadraticBezierTo(h.dx, h.dy - 10, h.dx - 16, h.dy - 5)
        ..close();
      canvas.drawPath(band, Paint()..color = accent);
      canvas.drawPath(
          band,
          Paint()
            ..color = _outline
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..strokeJoin = StrokeJoin.round);
      canvas.drawCircle(h + const Offset(3, -12), 3.6,
          Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.9));
      // Fluttering tails at the back.
      for (int i = 0; i < 2; i++) {
        final double fl = math.sin(frame * 0.26 + i * 1.6) * 5;
        final Path tail = Path()
          ..moveTo(h.dx - 16, h.dy - 9 + i * 5)
          ..quadraticBezierTo(h.dx - 30, h.dy - 4 + i * 7 + fl,
              h.dx - 38, h.dy + 8 + i * 9 + fl)
          ..lineTo(h.dx - 29, h.dy + 10 + i * 8 + fl)
          ..quadraticBezierTo(h.dx - 24, h.dy + 2 + i * 6, h.dx - 14,
              h.dy - 3 + i * 5)
          ..close();
        canvas.drawPath(
            tail, Paint()..color = i == 0 ? accent : _darken(accent, 0.18));
      }
      break;

    case Accessory.headset:
      hairCap();
      canvas.drawArc(
        Rect.fromCircle(center: h + const Offset(0, -1), radius: r + 2.5),
        math.pi * 0.95,
        math.pi * 1.05,
        false,
        Paint()
          ..color = const Color(0xFF2E2A26)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5,
      );
      // Ear cup.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: h + const Offset(-7, 1), width: 13, height: 17),
            const Radius.circular(5)),
        Paint()..color = accent,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: h + const Offset(-7, 1), width: 13, height: 17),
            const Radius.circular(5)),
        Paint()
          ..color = _outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.drawCircle(h + const Offset(-7, 1), 3.4,
          Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.85));
      // Mic boom to the mouth.
      final Path mic = Path()
        ..moveTo(h.dx - 6, h.dy + 9)
        ..quadraticBezierTo(h.dx + 6, h.dy + 17, h.dx + 15, h.dy + 12);
      canvas.drawPath(
          mic,
          Paint()
            ..color = const Color(0xFF2E2A26)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.4
            ..strokeCap = StrokeCap.round);
      canvas.drawCircle(h + const Offset(16, 12), 3.6,
          Paint()..color = const Color(0xFF2E2A26));
      break;

    case Accessory.bun:
      hairCap();
      canvas.drawCircle(h + const Offset(-11, -17), 9.5,
          Paint()..color = hair);
      canvas.drawCircle(
          h + const Offset(-11, -17),
          9.5,
          Paint()
            ..color = _outline
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2);
      canvas.drawArc(
        Rect.fromCircle(center: h + const Offset(-11, -17), radius: 5.5),
        0.4,
        3.6,
        false,
        Paint()
          ..color = _lighten(hair, 0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      // Round glasses (dadi).
      _glasses(canvas, h, round: true);
      break;

    case Accessory.crown:
      hairCap();
      canvas.save();
      canvas.translate(h.dx - 1, h.dy - 19);
      canvas.rotate(s.lying ? 0.35 : -0.06);
      final Path crown = Path()
        ..moveTo(-19, 6)
        ..lineTo(-19, -10)
        ..lineTo(-10, -1)
        ..lineTo(-4, -16)
        ..lineTo(3, -3)
        ..lineTo(10, -17)
        ..lineTo(16, -4)
        ..lineTo(20, -11)
        ..lineTo(20, 6)
        ..close();
      canvas.drawPath(crown, Paint()..color = const Color(0xFFFFC53D));
      canvas.drawPath(
          crown,
          Paint()
            ..color = _outline
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..strokeJoin = StrokeJoin.round);
      canvas.drawRect(const Rect.fromLTWH(-19, 1, 39, 5),
          Paint()..color = const Color(0xFFE8A020));
      for (int i = 0; i < 3; i++) {
        canvas.drawCircle(Offset(-11 + i * 11, -3 - (i == 1 ? 3 : 0)), 3.2,
            Paint()..color = accent);
      }
      canvas.restore();
      break;

    case Accessory.bat:
    case Accessory.slipper:
      hairCap();
      if (def.accessory == Accessory.bat) {
        // Sporty sweatband stripe in the hair.
        canvas.drawArc(
          Rect.fromCircle(center: h, radius: r - 1),
          math.pi * 1.08,
          math.pi * 0.84,
          false,
          Paint()
            ..color = accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.5,
        );
      }
      break;

    case Accessory.laptopBag:
      hairCap();
      _glasses(canvas, h, round: false);
      break;
  }
}

void _glasses(Canvas canvas, Offset h, {required bool round}) {
  final Paint framePaint = Paint()
    ..color = const Color(0xFF3A2E22)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4;
  final Rect lens = round
      ? Rect.fromCircle(center: h + const Offset(8, -2), radius: 8)
      : Rect.fromCenter(center: h + const Offset(8, -2), width: 16, height: 13);
  canvas.drawRect(lens, Paint()..color = const Color(0xFFBFE3FF).withValues(alpha: 0.28));
  if (round) {
    canvas.drawOval(lens, framePaint);
  } else {
    canvas.drawRRect(
        RRect.fromRectAndRadius(lens, const Radius.circular(3)), framePaint);
  }
  // Temple arm to the ear + bridge hint.
  canvas.drawLine(h + const Offset(0, -5), h + const Offset(-13, -6), framePaint);
  canvas.drawLine(
      h + const Offset(15, -6), h + const Offset(17, -5), framePaint);
}

// ---------------------------------------------------------------------------
// Effects around the fighter
// ---------------------------------------------------------------------------

void _drawAura(Canvas canvas, FighterDef def, _Skeleton s, int frame) {
  final Color energy = _c(def.projectileColor);
  final double strength = s.aura;
  // Soft glow.
  canvas.drawOval(
    Rect.fromCenter(
        center: Offset(s.hip.dx, -78), width: 150, height: 196),
    Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          energy.withValues(alpha: 0.34 * strength),
          energy.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCenter(
          center: Offset(s.hip.dx, -78), width: 150, height: 196)),
  );
  // Flame tongues.
  for (int i = 0; i < 9; i++) {
    final double t = i / 8;
    final double baseX = s.hip.dx - 40 + t * 80;
    final double flicker =
        0.72 + 0.28 * math.sin(frame * 0.55 + i * 2.39);
    final double height =
        (62 + 74 * math.sin(t * math.pi)) * strength * flicker;
    final double sway = math.sin(frame * 0.3 + i * 1.7) * 7;
    final Path flame = Path()
      ..moveTo(baseX - 13, 2)
      ..quadraticBezierTo(
          baseX - 15, -height * 0.55, baseX + sway, -height)
      ..quadraticBezierTo(baseX + 15, -height * 0.55, baseX + 13, 2)
      ..close();
    canvas.drawPath(
        flame,
        Paint()
          ..color = Color.lerp(energy, const Color(0xFFFFFFFF),
                  0.25 * math.sin(t * math.pi))!
              .withValues(alpha: 0.42 * strength));
  }
  // Rising embers.
  for (int i = 0; i < 10; i++) {
    final double phase = (frame * 0.022 + i * 0.137) % 1.0;
    final double x = s.hip.dx - 42 + ((i * 37) % 84) +
        math.sin(frame * 0.2 + i * 2.1) * 5;
    final double y = -phase * 165;
    canvas.drawCircle(
      Offset(x, y),
      2.6 * (1 - phase) + 0.8,
      Paint()
        ..color = _lighten(energy, 0.35)
            .withValues(alpha: 0.8 * strength * (1 - phase)),
    );
  }
  // Ground ring.
  canvas.drawOval(
    Rect.fromCenter(center: Offset(s.hip.dx, 3), width: 118, height: 22),
    Paint()
      ..color = energy.withValues(alpha: 0.55 * strength)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5,
  );
}

void _drawShield(Canvas canvas, FighterDef def, _Skeleton s, int frame) {
  final Color accent = _c(def.accentColor);
  final Offset center = s.chest + const Offset(16, 8);
  final double pulse = 0.75 + 0.25 * math.sin(frame * 0.3);
  final double alpha = (s.shieldHit ? 0.95 : 0.65) * pulse;
  canvas.drawArc(
    Rect.fromCircle(center: center, radius: 54),
    -1.25,
    2.5,
    false,
    Paint()
      ..color = accent.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.shieldHit ? 8 : 6
      ..strokeCap = StrokeCap.round,
  );
  canvas.drawArc(
    Rect.fromCircle(center: center, radius: 44),
    -1.15,
    2.3,
    false,
    Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: alpha * 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round,
  );
  if (s.shieldHit) {
    // Impact ripple + sparks at the guard point.
    final double ripple = (frame % 12) / 12;
    canvas.drawCircle(
      center + const Offset(52, 0),
      8 + ripple * 26,
      Paint()
        ..color = accent.withValues(alpha: 0.6 * (1 - ripple))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }
}

void _drawOrb(Canvas canvas, FighterDef def, _Skeleton s, int frame) {
  final Color energy = _c(def.projectileColor);
  final Offset center = (s.nearHand + s.farHand) / 2 + const Offset(8, -2);
  final double r = 10 + 17 * s.orb + math.sin(frame * 0.5) * 1.8;
  canvas.drawCircle(
    center,
    r * 2.1,
    Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          energy.withValues(alpha: 0.55),
          energy.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: r * 2.1)),
  );
  canvas.drawCircle(center, r, Paint()..color = energy);
  canvas.drawCircle(center, r * 0.62,
      Paint()..color = _lighten(energy, 0.45));
  canvas.drawCircle(center, r * 0.34,
      Paint()..color = const Color(0xFFFFFFFF));
  // Orbiting sparkles.
  for (int i = 0; i < 6; i++) {
    final double a = frame * 0.16 + i * math.pi / 3;
    final Offset p = center + Offset(math.cos(a) * r * 1.45,
        math.sin(a) * r * 1.45);
    canvas.drawCircle(p, 2.4,
        Paint()..color = _lighten(energy, 0.3).withValues(alpha: 0.9));
  }
}

void _drawSpeedLines(Canvas canvas, _Skeleton s, int frame) {
  final Paint p = Paint()
    ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.55)
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;
  final Offset origin = s.nearFoot.dy < -40 ? s.nearFoot : s.nearHand;
  for (int i = 0; i < 4; i++) {
    final double y = origin.dy - 16 + i * 11;
    final double len = 26 + ((frame * 7 + i * 13) % 22);
    canvas.drawLine(
        Offset(origin.dx - 18 - len, y), Offset(origin.dx - 18, y), p);
  }
}

void _drawSweat(Canvas canvas, _Skeleton s, int frame) {
  for (int i = 0; i < 3; i++) {
    final double phase = (frame * 0.03 + i * 0.37) % 1.0;
    final double dir = i.isEven ? 1 : -1;
    final Offset p = s.head +
        Offset(dir * (14 + phase * 22), -12 - phase * 14 + phase * phase * 26);
    final Path drop = Path()
      ..moveTo(p.dx, p.dy - 5)
      ..quadraticBezierTo(p.dx + 3.6, p.dy + 1, p.dx, p.dy + 4.4)
      ..quadraticBezierTo(p.dx - 3.6, p.dy + 1, p.dx, p.dy - 5)
      ..close();
    canvas.drawPath(
        drop,
        Paint()
          ..color = const Color(0xFF9ADCF5)
              .withValues(alpha: 0.85 * (1 - phase)));
  }
}

void _drawDizzyStars(Canvas canvas, _Skeleton s, int frame, bool ko) {
  final int count = ko ? 3 : 2;
  for (int i = 0; i < count; i++) {
    final double a = frame * 0.09 + i * (math.pi * 2 / count);
    final Offset p = s.head +
        Offset(math.cos(a) * 27, -24 + math.sin(a) * 8);
    _miniStar(canvas, p, 7.5, frame * 0.06 + i);
  }
}

void _miniStar(Canvas canvas, Offset center, double r, double rotation) {
  final Path p = Path();
  for (int i = 0; i < 10; i++) {
    final double rad = i.isEven ? r : r * 0.48;
    final double a = rotation - math.pi / 2 + i * math.pi / 5;
    final Offset pt = center + Offset(math.cos(a) * rad, math.sin(a) * rad);
    if (i == 0) {
      p.moveTo(pt.dx, pt.dy);
    } else {
      p.lineTo(pt.dx, pt.dy);
    }
  }
  p.close();
  canvas.drawPath(p, Paint()..color = const Color(0xFFFFD166));
  canvas.drawPath(
      p,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round);
}

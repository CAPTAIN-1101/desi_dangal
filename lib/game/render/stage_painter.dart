import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:desi_dangal/data/stages.dart';
import 'package:desi_dangal/game/render/lighting/glow.dart';

/// Stage background painter for DESI DANGAL.
///
/// Draws in logical arena coordinates: 960x540, ground line at y=460.
/// The caller scales the canvas; [size] is expected to be 960x540.
/// Everything is original vector shapes — no images.
const double kStageW = 960;
const double kStageH = 540;
const double kGroundY = 460;

Color _c(int argb) => Color(argb);

Color _darken(Color c, double f) =>
    Color.lerp(c, const Color(0xFF000000), f.clamp(0.0, 1.0).toDouble())!;

Color _lighten(Color c, double f) =>
    Color.lerp(c, const Color(0xFFFFFFFF), f.clamp(0.0, 1.0).toDouble())!;

/// Deterministic pseudo-random in [0,1) from an integer seed.
double _hash(int n) {
  final double v = math.sin(n * 127.1 + 311.7) * 43758.5453;
  return v - v.floorToDouble();
}

Paint _fill(Color c) => Paint()
  ..color = c
  ..style = PaintingStyle.fill
  ..isAntiAlias = true;

Paint _stroke(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..isAntiAlias = true;

const List<Color> _festive = <Color>[
  Color(0xFFFFC53D),
  Color(0xFFEF476F),
  Color(0xFF06D6A0),
  Color(0xFF4CC9F0),
  Color(0xFFF78C6B),
];

void paintStage(Canvas canvas, Size size, StageDef stage, int frame) {
  canvas.save();
  canvas.clipRect(Rect.fromLTWH(0, 0, size.width, size.height));

  _paintSky(canvas, stage, frame);
  if (stage.prop == StageProp.stadium) {
    _paintStadium(canvas, stage, frame);
  } else {
    _paintFarSkyline(canvas, stage, frame);
    switch (stage.prop) {
      case StageProp.chowk:
        _paintChowk(canvas, stage, frame);
        break;
      case StageProp.market:
        _paintMarket(canvas, stage, frame);
        break;
      case StageProp.railway:
        _paintRailway(canvas, stage, frame);
        break;
      case StageProp.stadium:
        break; // handled above
    }
    _paintStreetCrowd(canvas, stage, frame);
  }
  _paintGround(canvas, stage, frame);
  if (stage.prop == StageProp.market) {
    _paintRain(canvas, frame);
  }
  if (stage.prop == StageProp.chowk || stage.prop == StageProp.market) {
    _paintBunting(canvas, stage, frame);
  }
  _paintVignette(canvas);
  canvas.restore();
}

// ---------------------------------------------------------------------------
// Sky, sun/moon, clouds, birds
// ---------------------------------------------------------------------------

void _paintSky(Canvas canvas, StageDef stage, int frame) {
  final Rect sky = Rect.fromLTWH(0, 0, kStageW, kGroundY + 4);
  final Paint skyPaint = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[_c(stage.skyTop), _c(stage.skyBottom)],
    ).createShader(sky);
  canvas.drawRect(sky, skyPaint);

  if (stage.isNight) {
    // Twinkling stars.
    for (int i = 0; i < 90; i++) {
      final double x = _hash(i * 3 + 1) * kStageW;
      final double y = _hash(i * 3 + 2) * 300;
      final double tw = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(frame * 0.06 + i * 1.93));
      canvas.drawCircle(
        Offset(x, y),
        0.8 + _hash(i * 3 + 3) * 1.5,
        _fill(const Color(0xFFFFFFFF).withValues(alpha: 0.75 * tw)),
      );
    }
    // Crescent moon with halo.
    const Offset moon = Offset(818, 92);
    canvas.drawCircle(
      moon,
      64,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            _c(stage.sunColor).withValues(alpha: 0.35),
            _c(stage.sunColor).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: moon, radius: 64)),
    );
    canvas.drawCircle(moon, 30, _fill(_c(stage.sunColor)));
    canvas.drawCircle(
      moon + const Offset(14, -8),
      26,
      _fill(Color.lerp(_c(stage.skyTop), _c(stage.skyBottom), 0.25)!),
    );
  } else {
    // Sun with warm glow.
    const Offset sun = Offset(800, 108);
    canvas.drawCircle(
      sun,
      120,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            _c(stage.sunColor).withValues(alpha: 0.55),
            _c(stage.sunColor).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: sun, radius: 120)),
    );
    canvas.drawCircle(sun, 40, _fill(_c(stage.sunColor)));
    canvas.drawCircle(sun, 40, _stroke(_lighten(_c(stage.sunColor), 0.35), 3));
  }

  // Drifting clouds.
  final double cloudAlpha = stage.isNight ? 0.10 : 0.22;
  for (int i = 0; i < 6; i++) {
    final double speed = 0.12 + _hash(i * 7) * 0.15;
    final double x = ((_hash(i * 7 + 1) * 1150 + frame * speed) % 1150) - 110;
    final double y = 42 + _hash(i * 7 + 2) * 130;
    final double s = 0.7 + _hash(i * 7 + 3) * 0.9;
    final Paint p = _fill(const Color(0xFFFFFFFF).withValues(alpha: cloudAlpha));
    canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 130 * s, height: 34 * s), p);
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(x - 34 * s, y + 7 * s), width: 84 * s, height: 26 * s),
        p);
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(x + 38 * s, y + 6 * s), width: 92 * s, height: 28 * s),
        p);
  }

  // Birds (daytime, open-air stages).
  if (!stage.isNight && stage.prop != StageProp.stadium) {
    final Paint birdPaint = _stroke(
        _darken(_c(stage.farColor), 0.25).withValues(alpha: 0.8), 2.4);
    for (int i = 0; i < 4; i++) {
      final double x = ((frame * (0.9 + i * 0.13) + i * 260) % 1120) - 80;
      final double y = 78 + i * 26 + math.sin(frame * 0.05 + i * 2.1) * 7;
      final double flap = math.sin(frame * 0.35 + i * 1.7) * 5;
      final Path wing = Path()
        ..moveTo(x - 11, y + flap)
        ..quadraticBezierTo(x - 4, y - 4, x, y)
        ..quadraticBezierTo(x + 4, y - 4, x + 11, y + flap);
      canvas.drawPath(wing, birdPaint);
    }
  }
}

// ---------------------------------------------------------------------------
// Far skyline silhouettes
// ---------------------------------------------------------------------------

void _paintFarSkyline(Canvas canvas, StageDef stage, int frame) {
  final Color far = _c(stage.farColor);
  double x = -10;
  int i = 0;
  while (x < kStageW + 20) {
    final double w = 56 + _hash(i * 11 + 1) * 78;
    final double h = 110 + _hash(i * 11 + 2) * 165;
    final double top = kGroundY - h;
    canvas.drawRect(Rect.fromLTWH(x, top, w, h), _fill(far));
    // Rooftop details: water tank, antenna, parapet.
    final double detail = _hash(i * 11 + 3);
    if (detail < 0.4) {
      canvas.drawRect(
          Rect.fromLTWH(x + w * 0.55, top - 16, 20, 16), _fill(_darken(far, 0.12)));
      canvas.drawOval(
          Rect.fromLTWH(x + w * 0.55, top - 21, 20, 9), _fill(_darken(far, 0.2)));
    } else if (detail < 0.7) {
      canvas.drawLine(Offset(x + w * 0.5, top), Offset(x + w * 0.5, top - 30),
          _stroke(_darken(far, 0.2), 2));
      canvas.drawLine(Offset(x + w * 0.5 - 9, top - 24),
          Offset(x + w * 0.5 + 9, top - 24), _stroke(_darken(far, 0.2), 2));
    }
    // Windows.
    final int cols = math.max(1, (w / 22).floor());
    final int rows = math.max(1, (h / 34).floor());
    for (int cx = 0; cx < cols; cx++) {
      for (int ry = 0; ry < rows; ry++) {
        final double lit = _hash(i * 131 + cx * 17 + ry * 7);
        final bool on = stage.isNight ? lit > 0.45 : lit > 0.8;
        final Color wc = on
            ? _c(stage.sunColor).withValues(alpha: stage.isNight ? 0.9 : 0.45)
            : _darken(far, 0.22).withValues(alpha: 0.7);
        canvas.drawRect(
          Rect.fromLTWH(x + 8 + cx * 22, top + 14 + ry * 34, 10, 14),
          _fill(wc),
        );
      }
    }
    x += w + 4 + _hash(i * 11 + 4) * 14;
    i++;
  }
}

// ---------------------------------------------------------------------------
// Chowk: clock tower, shops, rickshaw, tea stall
// ---------------------------------------------------------------------------

void _paintChowk(Canvas canvas, StageDef stage, int frame) {
  final Color mid = _c(stage.midColor);
  final Color accent = _c(stage.accentColor);

  // Side shop blocks.
  _shopBlock(canvas, stage, -6, 196, 168, accent);
  _shopBlock(canvas, stage, 770, 196, 168, _festive[3]);

  // Clock tower (original, generic) centre-back.
  const double cx = 480;
  final Color tower = _lighten(mid, 0.08);
  canvas.drawRect(Rect.fromLTWH(cx - 78, 300, 156, 160), _fill(tower));
  canvas.drawRect(Rect.fromLTWH(cx - 46, 168, 92, 140), _fill(_lighten(tower, 0.06)));
  // Cornice + dome + finial.
  canvas.drawRect(Rect.fromLTWH(cx - 56, 158, 112, 14), _fill(_darken(tower, 0.15)));
  final Path dome = Path()
    ..moveTo(cx - 44, 158)
    ..quadraticBezierTo(cx - 40, 104, cx, 96)
    ..quadraticBezierTo(cx + 40, 104, cx + 44, 158)
    ..close();
  canvas.drawPath(dome, _fill(accent));
  canvas.drawLine(const Offset(cx, 96), const Offset(cx, 76),
      _stroke(_darken(accent, 0.2), 3));
  canvas.drawCircle(const Offset(cx, 72), 5, _fill(_c(stage.sunColor)));
  // Arched windows on the tower shaft.
  for (int r = 0; r < 2; r++) {
    final double wy = 262 + r * 44;
    final Path arch = Path()
      ..moveTo(cx - 13, wy + 30)
      ..lineTo(cx - 13, wy + 8)
      ..arcToPoint(Offset(cx + 13, wy + 8),
          radius: const Radius.circular(13))
      ..lineTo(cx + 13, wy + 30)
      ..close();
    canvas.drawPath(
        arch,
        _fill(stage.isNight
            ? _c(stage.sunColor).withValues(alpha: 0.9)
            : _darken(mid, 0.3)));
  }
  // Clock face with slowly turning hands.
  const Offset clockC = Offset(cx, 212);
  canvas.drawCircle(clockC, 34, _fill(const Color(0xFFF7F0DC)));
  canvas.drawCircle(clockC, 34, _stroke(_darken(tower, 0.35), 4));
  for (int t = 0; t < 12; t++) {
    final double a = t * math.pi / 6;
    canvas.drawLine(
      clockC + Offset(math.cos(a) * 26, math.sin(a) * 26),
      clockC + Offset(math.cos(a) * 30, math.sin(a) * 30),
      _stroke(const Color(0xFF3A2E22), 2),
    );
  }
  final double minuteA = -math.pi / 2 + frame * 0.0022;
  final double hourA = -math.pi / 2 + 2.1 + frame * 0.00018;
  canvas.drawLine(clockC, clockC + Offset(math.cos(hourA) * 17, math.sin(hourA) * 17),
      _stroke(const Color(0xFF3A2E22), 4.5));
  canvas.drawLine(
      clockC, clockC + Offset(math.cos(minuteA) * 25, math.sin(minuteA) * 25),
      _stroke(const Color(0xFF3A2E22), 3));
  canvas.drawCircle(clockC, 3.5, _fill(accent));
  // Base arch doorway.
  final Path door = Path()
    ..moveTo(cx - 24, kGroundY)
    ..lineTo(cx - 24, 408)
    ..arcToPoint(Offset(cx + 24, 408), radius: const Radius.circular(24))
    ..lineTo(cx + 24, kGroundY)
    ..close();
  canvas.drawPath(door, _fill(_darken(mid, 0.38)));

  _lampPost(canvas, stage, 238, frame);
  _lampPost(canvas, stage, 722, frame);
  _rickshaw(canvas, stage, 96, frame);
  _teaStall(canvas, stage, 800, frame);
}

void _shopBlock(Canvas canvas, StageDef stage, double x, double w, double h,
    Color awning) {
  final Color mid = _c(stage.midColor);
  final double top = kGroundY - h;
  canvas.drawRect(Rect.fromLTWH(x, top, w, h), _fill(mid));
  canvas.drawRect(
      Rect.fromLTWH(x, top, w, 12), _fill(_darken(mid, 0.18))); // parapet
  // Sign board.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 14, top + 22, w - 28, 26), const Radius.circular(4)),
    _fill(_darken(awning, 0.1)),
  );
  for (int i = 0; i < 6; i++) {
    canvas.drawCircle(
        Offset(x + 34 + i * ((w - 68) / 5), top + 35),
        3.2,
        _fill(const Color(0xFFFFFFFF).withValues(alpha: 0.85)));
  }
  // Striped awning.
  const int stripes = 7;
  for (int i = 0; i < stripes; i++) {
    final double sx = x + 6 + i * ((w - 12) / stripes);
    final Path p = Path()
      ..moveTo(sx, top + 58)
      ..lineTo(sx + (w - 12) / stripes, top + 58)
      ..lineTo(sx + (w - 12) / stripes + 7, top + 82)
      ..lineTo(sx + 7, top + 82)
      ..close();
    canvas.drawPath(
        p, _fill(i.isEven ? awning : const Color(0xFFF5EFE0)));
  }
  // Shopfront glow / shutter.
  canvas.drawRect(Rect.fromLTWH(x + 16, top + 92, w - 32, h - 92),
      _fill(_darken(mid, 0.3)));
  canvas.drawRect(
      Rect.fromLTWH(x + 16, top + 92, w - 32, 26),
      _fill(_c(stage.sunColor)
          .withValues(alpha: stage.isNight ? 0.75 : 0.35)));
}

void _lampPost(Canvas canvas, StageDef stage, double x, int frame) {
  final Color post = _darken(_c(stage.midColor), 0.45);
  canvas.drawLine(Offset(x, kGroundY), Offset(x, 300), _stroke(post, 5));
  canvas.drawLine(Offset(x, 300), Offset(x + (x < 480 ? 26 : -26), 288),
      _stroke(post, 4));
  final Offset lamp = _lampPos(x);
  final double flicker = _lampFlicker(stage, x, frame);
  canvas.drawCircle(
    lamp,
    34,
    Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          _c(stage.sunColor).withValues(alpha: 0.5 * flicker),
          _c(stage.sunColor).withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: lamp, radius: 34)),
  );
  canvas.drawCircle(lamp, 7, _fill(_lighten(_c(stage.sunColor), 0.3)));
  canvas.drawCircle(lamp, 7, _stroke(post, 2));
}

void _rickshaw(Canvas canvas, StageDef stage, double x, int frame) {
  // Parked three-wheeler silhouette (generic, original).
  final Color body = _darken(_c(stage.midColor), 0.25);
  final Color trim = _c(stage.accentColor);
  const double base = kGroundY;
  final Path shell = Path()
    ..moveTo(x, base - 18)
    ..lineTo(x + 6, base - 66)
    ..quadraticBezierTo(x + 10, base - 96, x + 44, base - 98)
    ..lineTo(x + 88, base - 98)
    ..quadraticBezierTo(x + 116, base - 96, x + 122, base - 62)
    ..lineTo(x + 128, base - 18)
    ..close();
  canvas.drawPath(shell, _fill(body));
  canvas.drawPath(shell, _stroke(_darken(body, 0.3), 2.5));
  // Canopy + windshield + seat opening.
  canvas.drawRect(Rect.fromLTWH(x + 14, base - 92, 44, 40),
      _fill(_darken(body, 0.35)));
  final Path shield = Path()
    ..moveTo(x + 88, base - 94)
    ..lineTo(x + 112, base - 92)
    ..lineTo(x + 118, base - 60)
    ..lineTo(x + 90, base - 60)
    ..close();
  canvas.drawPath(
      shield, _fill(_lighten(_c(stage.skyBottom), 0.25).withValues(alpha: 0.85)));
  canvas.drawRect(Rect.fromLTWH(x, base - 34, 128, 9), _fill(trim));
  // Wheels + mudguard.
  for (final double wx in <double>[x + 26, x + 104]) {
    canvas.drawCircle(Offset(wx, base - 14), 15, _fill(const Color(0xFF1D1A17)));
    canvas.drawCircle(Offset(wx, base - 14), 6, _fill(const Color(0xFF9A938A)));
  }
  canvas.drawArc(Rect.fromCircle(center: Offset(x + 104, base - 14), radius: 20),
      math.pi, math.pi, false, _stroke(trim, 4));
  // Headlamp.
  canvas.drawCircle(Offset(x + 124, base - 48), 5,
      _fill(_lighten(_c(stage.sunColor), 0.2)));
}

void _teaStall(Canvas canvas, StageDef stage, double x, int frame) {
  final Color wood = _darken(_c(stage.midColor), 0.2);
  const double base = kGroundY;
  // Counter + roof on poles.
  canvas.drawRect(Rect.fromLTWH(x, base - 52, 118, 52), _fill(wood));
  canvas.drawRect(Rect.fromLTWH(x - 4, base - 60, 126, 10),
      _fill(_lighten(wood, 0.15)));
  canvas.drawLine(Offset(x + 6, base - 60), Offset(x + 6, base - 116),
      _stroke(_darken(wood, 0.3), 4));
  canvas.drawLine(Offset(x + 112, base - 60), Offset(x + 112, base - 116),
      _stroke(_darken(wood, 0.3), 4));
  final Path roof = Path()
    ..moveTo(x - 12, base - 112)
    ..lineTo(x + 59, base - 138)
    ..lineTo(x + 130, base - 112)
    ..close();
  canvas.drawPath(roof, _fill(_c(stage.accentColor)));
  // Kettle + cups.
  canvas.drawOval(Rect.fromLTWH(x + 22, base - 84, 34, 26),
      _fill(const Color(0xFFB8B2A6)));
  canvas.drawLine(Offset(x + 52, base - 78), Offset(x + 66, base - 88),
      _stroke(const Color(0xFF8E887C), 5));
  canvas.drawArc(Rect.fromLTWH(x + 28, base - 96, 22, 16), math.pi, math.pi,
      false, _stroke(const Color(0xFF6E695F), 3));
  for (int i = 0; i < 3; i++) {
    canvas.drawRect(Rect.fromLTWH(x + 76 + i * 14, base - 70, 9, 10),
        _fill(const Color(0xFFF3E9D2)));
  }
  // Animated steam curls.
  for (int i = 0; i < 3; i++) {
    final double phase = (frame * 0.02 + i * 0.33) % 1.0;
    final double sx = x + 62 + math.sin(frame * 0.09 + i * 2.2) * 4;
    final double sy = base - 92 - phase * 34;
    canvas.drawCircle(
      Offset(sx, sy),
      3 + phase * 5,
      _fill(const Color(0xFFFFFFFF).withValues(alpha: 0.4 * (1 - phase))),
    );
  }
}

// ---------------------------------------------------------------------------
// Market: awnings, lanterns, crates, monsoon rain
// ---------------------------------------------------------------------------

void _paintMarket(Canvas canvas, StageDef stage, int frame) {
  final Color mid = _c(stage.midColor);
  const int shops = 5;
  const double shopW = kStageW / shops;
  for (int i = 0; i < shops; i++) {
    final double x = i * shopW;
    final double h = 185 + _hash(i * 13) * 45;
    final double top = kGroundY - h;
    canvas.drawRect(Rect.fromLTWH(x + 3, top, shopW - 6, h),
        _fill(i.isEven ? mid : _lighten(mid, 0.07)));
    // Sign board.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(x + 18, top + 14, shopW - 36, 30),
          const Radius.circular(5)),
      _fill(_darken(_festive[i % _festive.length], 0.12)),
    );
    for (int d = 0; d < 5; d++) {
      canvas.drawCircle(
          Offset(x + 40 + d * ((shopW - 80) / 4), top + 29),
          3.4,
          _fill(const Color(0xFFFFFFFF).withValues(alpha: 0.9)));
    }
    // Striped awning with scalloped edge.
    final Color awn = _festive[(i + 2) % _festive.length];
    const int stripes = 6;
    for (int s = 0; s < stripes; s++) {
      final double sx = x + 8 + s * ((shopW - 16) / stripes);
      final Path p = Path()
        ..moveTo(sx, top + 56)
        ..lineTo(sx + (shopW - 16) / stripes, top + 56)
        ..lineTo(sx + (shopW - 16) / stripes + 8, top + 88)
        ..lineTo(sx + 8, top + 88)
        ..close();
      canvas.drawPath(p, _fill(s.isEven ? awn : const Color(0xFFF5EFE0)));
      canvas.drawArc(
        Rect.fromLTWH(sx + 8, top + 82, (shopW - 16) / stripes, 12),
        0,
        math.pi,
        false,
        _fill(s.isEven ? awn : const Color(0xFFF5EFE0)),
      );
    }
    // Warm shopfront.
    canvas.drawRect(Rect.fromLTWH(x + 20, top + 98, shopW - 40, h - 98),
        _fill(_darken(mid, 0.32)));
    canvas.drawRect(
        Rect.fromLTWH(x + 20, top + 98, shopW - 40, h - 130),
        _fill(_c(stage.sunColor)
            .withValues(alpha: stage.isNight ? 0.8 : 0.45)));
    // Hanging goods silhouettes in the glow.
    for (int g = 0; g < 4; g++) {
      final double gx = x + 42 + g * ((shopW - 84) / 3);
      canvas.drawLine(Offset(gx, top + 98), Offset(gx, top + 116),
          _stroke(_darken(mid, 0.4), 2));
      canvas.drawCircle(Offset(gx, top + 124), 8,
          _fill(_darken(_festive[(i + g) % _festive.length], 0.15)));
    }
  }

  // Lantern strings swaying between shops.
  for (int row = 0; row < 2; row++) {
    final double y0 = 150 + row * 64;
    final Path wire = Path()..moveTo(-10, y0);
    for (int s = 0; s < 4; s++) {
      wire.quadraticBezierTo(
          120 + s * 240, y0 + 44, 240 + s * 240, y0);
    }
    canvas.drawPath(wire, _stroke(const Color(0xFF2E2620).withValues(alpha: 0.7), 2));
    for (int i = 0; i < 16; i++) {
      final Offset pos = _lanternPos(row, i, frame);
      final Color lc = _lanternColor(row, i);
      canvas.drawCircle(
        pos,
        17,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              lc.withValues(alpha: 0.45),
              lc.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: pos, radius: 17)),
      );
      canvas.drawOval(
          Rect.fromCenter(center: pos, width: 15, height: 19), _fill(lc));
      canvas.drawLine(Offset(pos.dx - 5, pos.dy - 8),
          Offset(pos.dx - 5, pos.dy + 8), _stroke(_darken(lc, 0.25), 1.6));
      canvas.drawLine(Offset(pos.dx + 5, pos.dy - 8),
          Offset(pos.dx + 5, pos.dy + 8), _stroke(_darken(lc, 0.25), 1.6));
    }
  }

  // Crates, sacks and produce piles along the front.
  for (int i = 0; i < 7; i++) {
    final double x = 26 + i * 138 + _hash(i * 19) * 30;
    if (i % 2 == 0) {
      canvas.drawRect(Rect.fromLTWH(x, kGroundY - 34, 44, 34),
          _fill(const Color(0xFF8A6A45)));
      canvas.drawRect(Rect.fromLTWH(x, kGroundY - 34, 44, 34),
          _stroke(const Color(0xFF654E32), 2.5));
      canvas.drawLine(Offset(x, kGroundY - 34), Offset(x + 44, kGroundY),
          _stroke(const Color(0xFF654E32), 2));
      canvas.drawLine(Offset(x + 44, kGroundY - 34), Offset(x, kGroundY),
          _stroke(const Color(0xFF654E32), 2));
      for (int f = 0; f < 5; f++) {
        canvas.drawCircle(
            Offset(x + 8 + f * 8, kGroundY - 38 - (f.isEven ? 3 : 0)),
            6,
            _fill(_festive[(i + f) % _festive.length]));
      }
    } else {
      final Path sack = Path()
        ..moveTo(x, kGroundY)
        ..quadraticBezierTo(x - 4, kGroundY - 34, x + 16, kGroundY - 40)
        ..quadraticBezierTo(x + 36, kGroundY - 34, x + 34, kGroundY)
        ..close();
      canvas.drawPath(sack, _fill(const Color(0xFFB39B72)));
      canvas.drawOval(Rect.fromLTWH(x + 4, kGroundY - 46, 26, 12),
          _fill(const Color(0xFFD9C08A)));
    }
  }
}

void _paintRain(Canvas canvas, int frame) {
  final Paint drop =
      _stroke(const Color(0xFFDCEEFF).withValues(alpha: 0.38), 1.8);
  for (int i = 0; i < 110; i++) {
    final double speed = 11 + _hash(i * 5 + 1) * 7;
    final double x =
        (_hash(i * 5 + 2) * 1020 - frame * 2.2) % 1020 - 30;
    final double y = (_hash(i * 5 + 3) * 560 + frame * speed) % 560 - 12;
    canvas.drawLine(Offset(x, y), Offset(x - 4, y + 17), drop);
  }
  // Splash rings on the ground.
  for (int i = 0; i < 14; i++) {
    final double phase = (frame * 0.045 + _hash(i * 23)) % 1.0;
    final double x = 40 + _hash(i * 23 + 1) * 880;
    final double y = kGroundY + 12 + _hash(i * 23 + 2) * 58;
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(x, y), width: 6 + phase * 22, height: 2 + phase * 6),
      _stroke(const Color(0xFFDCEEFF).withValues(alpha: 0.4 * (1 - phase)), 1.6),
    );
  }
}

// ---------------------------------------------------------------------------
// Railway: platform, tracks, signal, passing train
// ---------------------------------------------------------------------------

void _paintRailway(Canvas canvas, StageDef stage, int frame) {
  final Color mid = _c(stage.midColor);
  final Color accent = _c(stage.accentColor);

  // Station building strip behind.
  canvas.drawRect(Rect.fromLTWH(0, 318, kStageW, 142), _fill(mid));
  canvas.drawRect(Rect.fromLTWH(0, 304, kStageW, 18),
      _fill(_darken(mid, 0.22))); // platform roof edge
  for (int i = 0; i < 9; i++) {
    final double x = 44 + i * 108;
    canvas.drawRect(Rect.fromLTWH(x, 336, 62, 78), _fill(_darken(mid, 0.3)));
    canvas.drawRect(
        Rect.fromLTWH(x + 5, 342, 52, 44),
        _fill(_c(stage.sunColor)
            .withValues(alpha: stage.isNight ? 0.85 : 0.4)));
  }
  // Roof support pillars.
  for (int i = 0; i < 7; i++) {
    final double x = 70 + i * 140;
    canvas.drawRect(Rect.fromLTWH(x, 322, 10, 138), _fill(_darken(mid, 0.35)));
  }

  // Passing train (periodic): silhouette coaches with lit windows.
  final double? trainX = _trainX(frame);
  if (trainX != null) {
    _train(canvas, stage, trainX, frame);
  }

  // Overhead wires + poles.
  for (int i = 0; i < 4; i++) {
    final double x = 120 + i * 250;
    canvas.drawLine(Offset(x, 322), Offset(x, 168),
        _stroke(_darken(mid, 0.45), 5));
    canvas.drawLine(Offset(x - 52, 178), Offset(x + 52, 178),
        _stroke(_darken(mid, 0.45), 4));
  }
  canvas.drawLine(const Offset(0, 172), const Offset(kStageW, 172),
      _stroke(const Color(0xFF241F1B).withValues(alpha: 0.75), 2));
  canvas.drawLine(const Offset(0, 196), const Offset(kStageW, 196),
      _stroke(const Color(0xFF241F1B).withValues(alpha: 0.55), 1.6));

  // Station sign board.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        const Rect.fromLTWH(368, 226, 224, 42), const Radius.circular(6)),
    _fill(_darken(accent, 0.15)),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        const Rect.fromLTWH(368, 226, 224, 42), const Radius.circular(6)),
    _stroke(const Color(0xFFFFFFFF).withValues(alpha: 0.85), 2.5),
  );
  final TextPainter sign = TextPainter(
    text: const TextSpan(
      text: 'PLATFORM 1',
      style: TextStyle(
        color: Color(0xFFFFFFFF),
        fontSize: 25,
        fontWeight: FontWeight.w800,
        letterSpacing: 3,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  sign.paint(canvas, Offset(480 - sign.width / 2, 247 - sign.height / 2));

  // Signal light: red/green by period.
  const double sx = 884;
  canvas.drawLine(const Offset(sx, kGroundY), const Offset(sx, 330),
      _stroke(const Color(0xFF2C2723), 6));
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        const Rect.fromLTWH(sx - 14, 282, 28, 56), const Radius.circular(7)),
    _fill(const Color(0xFF211D1A)),
  );
  final bool green = (frame ~/ 360) % 2 == 1;
  canvas.drawCircle(
      const Offset(sx, 298),
      8,
      _fill(green
          ? const Color(0xFF5A1F1F)
          : const Color(0xFFFF4444)));
  canvas.drawCircle(
      const Offset(sx, 324),
      8,
      _fill(green
          ? const Color(0xFF2EFF8B)
          : const Color(0xFF1F4A33)));

  // Bench + luggage.
  canvas.drawRect(const Rect.fromLTWH(96, 424, 118, 10),
      _fill(_darken(mid, 0.3)));
  canvas.drawRect(const Rect.fromLTWH(96, 398, 118, 9),
      _fill(_darken(mid, 0.3)));
  canvas.drawRect(const Rect.fromLTWH(104, 434, 9, 26),
      _fill(const Color(0xFF2C2723)));
  canvas.drawRect(const Rect.fromLTWH(198, 434, 9, 26),
      _fill(const Color(0xFF2C2723)));
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        const Rect.fromLTWH(238, 420, 40, 40), const Radius.circular(6)),
    _fill(_festive[1]),
  );
  canvas.drawRect(const Rect.fromLTWH(252, 408, 12, 14),
      _stroke(const Color(0xFF3A2E22), 3.5));
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        const Rect.fromLTWH(282, 432, 34, 28), const Radius.circular(5)),
    _fill(_festive[3]),
  );

  // Tracks in front of the platform edge.
  canvas.drawRect(const Rect.fromLTWH(0, 446, kStageW, 14),
      _fill(_darken(_c(stage.groundColor), 0.35)));
  for (int i = 0; i < 24; i++) {
    canvas.drawRect(Rect.fromLTWH(8 + i * 40, 448, 24, 9),
        _fill(const Color(0xFF4A3826)));
  }
  canvas.drawLine(const Offset(0, 449), const Offset(kStageW, 449),
      _stroke(const Color(0xFFB9BDC4), 3));
  canvas.drawLine(const Offset(0, 458), const Offset(kStageW, 458),
      _stroke(const Color(0xFF9BA0A8), 3));
}

void _train(Canvas canvas, StageDef stage, double x, int frame) {
  final Color body = _darken(_c(stage.midColor), 0.32);
  final Color stripe = _c(stage.accentColor);
  const double top = 352;
  const double bottom = 446;
  // Three coaches + loco nose at the front (right side, moving right).
  for (int coach = 0; coach < 3; coach++) {
    final double cx = x + coach * 212;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(cx, top, 202, bottom - top),
          const Radius.circular(10)),
      _fill(coach.isEven ? body : _lighten(body, 0.06)),
    );
    canvas.drawRect(Rect.fromLTWH(cx, top + 52, 202, 13), _fill(stripe));
    for (int w = 0; w < 5; w++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(cx + 16 + w * 38, top + 14, 28, 30),
            const Radius.circular(4)),
        _fill(_lighten(_c(stage.sunColor), 0.25)
            .withValues(alpha: stage.isNight ? 0.95 : 0.75)),
      );
    }
    for (final double wx in <double>[cx + 36, cx + 166]) {
      canvas.drawCircle(Offset(wx, bottom + 2), 13,
          _fill(const Color(0xFF1D1A17)));
      canvas.drawCircle(Offset(wx, bottom + 2), 5,
          _fill(const Color(0xFF8E887C)));
    }
  }
  // Loco front + headlight beam.
  final double lx = x + 3 * 212;
  final Path nose = Path()
    ..moveTo(lx, top + 8)
    ..lineTo(lx + 64, top + 26)
    ..lineTo(lx + 78, bottom)
    ..lineTo(lx, bottom)
    ..close();
  canvas.drawPath(nose, _fill(_darken(body, 0.1)));
  canvas.drawRect(Rect.fromLTWH(lx, top + 52, 70, 13), _fill(stripe));
  final Offset lamp = _trainHeadlamp(x);
  canvas.drawCircle(
    lamp,
    46,
    Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          _lighten(_c(stage.sunColor), 0.3).withValues(alpha: 0.65),
          _lighten(_c(stage.sunColor), 0.3).withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: lamp, radius: 46)),
  );
  canvas.drawCircle(lamp, 8, _fill(const Color(0xFFFFF3C4)));
  canvas.drawCircle(Offset(lx + 30, bottom + 2), 13,
      _fill(const Color(0xFF1D1A17)));
  // Speed lines.
  final Paint speed =
      _stroke(const Color(0xFFFFFFFF).withValues(alpha: 0.35), 2.5);
  for (int i = 0; i < 5; i++) {
    final double y = top + 16 + i * 18;
    final double off = (frame * 9 + i * 47) % 90;
    canvas.drawLine(
        Offset(x - 30 - off, y), Offset(x - 6 - off, y), speed);
  }
}

// ---------------------------------------------------------------------------
// Stadium: stands, crowd, floodlights, big screen
// ---------------------------------------------------------------------------

void _paintStadium(Canvas canvas, StageDef stage, int frame) {
  final Color mid = _c(stage.midColor);
  final Color accent = _c(stage.accentColor);

  // Stand tiers.
  for (int tier = 0; tier < 3; tier++) {
    final double y = 118 + tier * 92;
    canvas.drawRect(Rect.fromLTWH(0, y, kStageW, 92),
        _fill(tier.isEven ? mid : _lighten(mid, 0.06)));
    canvas.drawRect(Rect.fromLTWH(0, y + 84, kStageW, 8),
        _fill(_darken(mid, 0.25)));
  }
  // Roof rim + flags.
  canvas.drawRect(const Rect.fromLTWH(0, 104, kStageW, 16),
      _fill(_darken(mid, 0.3)));
  for (int i = 0; i < 9; i++) {
    final double x = 70 + i * 103;
    canvas.drawLine(Offset(x, 104), Offset(x, 66),
        _stroke(const Color(0xFF2C2723), 3));
    final double wave = math.sin(frame * 0.14 + i * 1.1) * 4;
    final Path flag = Path()
      ..moveTo(x, 66)
      ..quadraticBezierTo(x + 16, 62 + wave, x + 32, 68 + wave)
      ..quadraticBezierTo(x + 16, 74 + wave, x, 80)
      ..close();
    canvas.drawPath(flag, _fill(_festive[i % _festive.length]));
  }

  // Realistic crowd: stepped tiers with perspective scaling, atmospheric depth,
  // varied outfits/turbans/dupattas/hair, cheering arms, flags & phone flashes.
  final Color haze = _c(stage.skyBottom);
  for (int row = 0; row < 10; row++) {
    final double depth = row / 9.0; // 0 = farthest, 1 = front row
    final double baseY = 148 + row * 25.5;
    if (baseY > 392) break;
    // Soft stepped tier shadow band behind each row.
    canvas.drawRect(
      Rect.fromLTWH(0, baseY + 6, kStageW, 11),
      _fill(_darken(mid, 0.36).withValues(alpha: 0.42)),
    );
    final double scale = 0.62 + depth * 0.44;
    final double step = 13.5 + depth * 4.5;
    final int count = (kStageW / step).ceil();
    for (int i = 0; i < count; i++) {
      final int seed = row * 131 + i * 17;
      final double jitter = (_hash(seed) - 0.5) * 4.5;
      final double x = 10 + i * step + (row.isOdd ? step * 0.48 : 0) + jitter;
      // Keep the big screen clear.
      if (x > 366 && x < 594 && baseY < 252) continue;
      // Leave small natural seat gaps.
      if (_hash(seed + 5) < 0.08) continue;

      final double hazeMix = (1.0 - depth) * 0.42 + (stage.isNight ? 0.14 : 0.04);
      final double cheerPhase = frame * 0.14 + i * 1.41 + row * 2.13;
      final double bob = math.sin(cheerPhase).abs() * (2.2 + depth * 2.0);
      _paintSpectator(
        canvas,
        Offset(x, baseY + 14 - bob),
        scale: scale,
        seed: seed,
        haze: haze,
        hazeMix: hazeMix,
        frame: frame,
        isNight: stage.isNight,
        standing: false,
        umbrella: false,
      );

      // Occasional stadium phone camera flash burst!
      if (stage.isNight && _hash(seed + (frame ~/ 9) * 37) > 0.994) {
        final Offset fp = Offset(x, baseY - 2 * scale);
        canvas.drawCircle(
          fp,
          9 * scale,
          Paint()
            ..shader = RadialGradient(
              colors: <Color>[
                const Color(0xFFFFFFFF).withValues(alpha: 0.95),
                const Color(0xFFD8F0FF).withValues(alpha: 0.35),
                const Color(0xFFFFFFFF).withValues(alpha: 0.0),
              ],
            ).createShader(Rect.fromCircle(center: fp, radius: 9 * scale)),
        );
      }
    }
    // Concrete handrail across front of each major tier.
    if (row == 2 || row == 5 || row == 8) {
      canvas.drawLine(
        Offset(0, baseY + 15),
        Offset(kStageW, baseY + 15),
        _stroke(_lighten(mid, 0.24).withValues(alpha: 0.65), 2.4),
      );
    }
  }

  // Ad boards along the front of the stands.
  for (int i = 0; i < 6; i++) {
    final double x = i * 160;
    canvas.drawRect(Rect.fromLTWH(x + 3, 402, 154, 40),
        _fill(i.isEven ? _darken(accent, 0.08) : _darken(mid, 0.35)));
    for (int d = 0; d < 5; d++) {
      canvas.drawCircle(Offset(x + 30 + d * 26, 422), 4,
          _fill(const Color(0xFFFFFFFF).withValues(alpha: 0.8)));
    }
  }

  // Big screen with a glowing star.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        const Rect.fromLTWH(384, 132, 192, 108), const Radius.circular(8)),
    _fill(const Color(0xFF10141F)),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        const Rect.fromLTWH(384, 132, 192, 108), const Radius.circular(8)),
    _stroke(accent, 3.5),
  );
  final double pulse = 0.75 + 0.25 * math.sin(frame * 0.08);
  canvas.drawCircle(
    const Offset(480, 186),
    52,
    Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          accent.withValues(alpha: 0.5 * pulse),
          accent.withValues(alpha: 0.0),
        ],
      ).createShader(
          Rect.fromCircle(center: const Offset(480, 186), radius: 52)),
  );
  _star(canvas, const Offset(480, 186), 30, 13,
      _fill(_lighten(_c(stage.sunColor), 0.15)), frame * 0.01);

  // Floodlight pylons + light cones (stronger at night).
  for (final double x in <double>[86, 874]) {
    canvas.drawLine(Offset(x, 402), Offset(x, 128),
        _stroke(const Color(0xFF2C2723), 7));
    canvas.drawLine(Offset(x - 26, 402), Offset(x, 300),
        _stroke(const Color(0xFF2C2723).withValues(alpha: 0.7), 4));
    canvas.drawLine(Offset(x + 26, 402), Offset(x, 300),
        _stroke(const Color(0xFF2C2723).withValues(alpha: 0.7), 4));
    final double coneAlpha = stage.isNight ? 0.16 : 0.06;
    final Path cone = Path()
      ..moveTo(x - 30, 128)
      ..lineTo(x + 30, 128)
      ..lineTo(x + (x < 480 ? 210 : -90), kGroundY)
      ..lineTo(x + (x < 480 ? 60 : -240), kGroundY)
      ..close();
    canvas.drawPath(
        cone, _fill(const Color(0xFFFFF6D8).withValues(alpha: coneAlpha)));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 36, 92, 72, 40), const Radius.circular(6)),
      _fill(const Color(0xFF211D1A)),
    );
    for (int r = 0; r < 2; r++) {
      for (int cIdx = 0; cIdx < 3; cIdx++) {
        final Offset lamp = Offset(x - 22 + cIdx * 22, 104 + r * 17);
        canvas.drawCircle(
          lamp,
          15,
          Paint()
            ..shader = RadialGradient(
              colors: <Color>[
                const Color(0xFFFFF3C4)
                    .withValues(alpha: stage.isNight ? 0.8 : 0.4),
                const Color(0xFFFFF3C4).withValues(alpha: 0.0),
              ],
            ).createShader(Rect.fromCircle(center: lamp, radius: 15)),
        );
        canvas.drawCircle(lamp, 6.5, _fill(const Color(0xFFFFF9E0)));
      }
    }
  }
}

void _star(Canvas canvas, Offset center, double outer, double inner,
    Paint paint, double rotation) {
  final Path p = Path();
  for (int i = 0; i < 10; i++) {
    final double r = i.isEven ? outer : inner;
    final double a = rotation - math.pi / 2 + i * math.pi / 5;
    final Offset pt = center + Offset(math.cos(a) * r, math.sin(a) * r);
    if (i == 0) {
      p.moveTo(pt.dx, pt.dy);
    } else {
      p.lineTo(pt.dx, pt.dy);
    }
  }
  p.close();
  canvas.drawPath(p, paint);
}

// ---------------------------------------------------------------------------
// Realistic spectators & street crowds for all 4 stages
// ---------------------------------------------------------------------------

const List<Color> _crowdShirts = <Color>[
  Color(0xFFD9643A),
  Color(0xFF2B7A78),
  Color(0xFFE0A83A),
  Color(0xFF3E5F9A),
  Color(0xFF8F3D5E),
  Color(0xFF5C8D4A),
  Color(0xFFC9C0B5),
  Color(0xFF6B4E71),
  Color(0xFF3A3634),
  Color(0xFFD4524E),
];

const List<Color> _skinTones = <Color>[
  Color(0xFF7B4A27),
  Color(0xFF966037),
  Color(0xFFB37949),
  Color(0xFFC99362),
  Color(0xFF693C1E),
  Color(0xFFD8A878),
];

/// Draws one realistic depth-shaded spectator anchored at [feet] (standing)
/// or waist (seated stadium row).
void _paintSpectator(
  Canvas canvas,
  Offset anchor, {
  required double scale,
  required int seed,
  required Color haze,
  required double hazeMix,
  required int frame,
  required bool isNight,
  required bool standing,
  required bool umbrella,
}) {
  Color mixHaze(Color c) => Color.lerp(c, _darken(haze, isNight ? 0.35 : 0.12), hazeMix)!;

  final Color skin = mixHaze(_skinTones[(_hash(seed + 1) * _skinTones.length).floor() % _skinTones.length]);
  final Color shirt = mixHaze(_crowdShirts[(_hash(seed + 2) * _crowdShirts.length).floor() % _crowdShirts.length]);
  final Color pants = mixHaze(Color.lerp(const Color(0xFF262A36), const Color(0xFF4A423A), _hash(seed + 3))!);
  final Color hair = mixHaze(_hash(seed + 4) > 0.90 ? const Color(0xFFBDBFC4) : const Color(0xFF1E1918));
  final double headType = _hash(seed + 9); // turban / cap / dupatta / hair
  final double action = _hash(seed + 13); // cheering / clapping / waving flag / calm
  final double leanX = (anchor.dx < 480 ? 1.0 : -1.0) * 1.1 * scale;

  final double hipY = standing ? anchor.dy - 26 * scale : anchor.dy;
  final double shoulderY = hipY - 22 * scale;
  final double headY = shoulderY - 10 * scale;

  // Legs (for standing street/platform spectators).
  if (standing) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(anchor.dx, anchor.dy + 1 * scale), width: 18 * scale, height: 4.5 * scale),
      _fill(const Color(0xFF140F18).withValues(alpha: 0.42)),
    );
    final Paint legP = _stroke(pants, 5.2 * scale);
    canvas.drawLine(Offset(anchor.dx - 4 * scale, hipY), Offset(anchor.dx - 4.5 * scale, anchor.dy - 1 * scale), legP);
    canvas.drawLine(Offset(anchor.dx + 4 * scale, hipY), Offset(anchor.dx + 4.5 * scale, anchor.dy - 1 * scale), legP);
  }

  // Animated arms (cheering, clapping, waving small pennant).
  final double wave = math.sin(frame * 0.18 + seed * 0.37);
  final Paint armP = _stroke(_darken(shirt, 0.14), 3.6 * scale);
  final Paint handP = _fill(skin);
  if (action > 0.72) {
    // Both arms raised cheering!
    final Offset lh = Offset(anchor.dx - (9.5 - wave * 1.8) * scale, shoulderY - (13 + wave.abs() * 2.5) * scale);
    final Offset rh = Offset(anchor.dx + (9.5 - wave * 1.8) * scale, shoulderY - (13 - wave.abs() * 2.5) * scale);
    canvas.drawLine(Offset(anchor.dx - 7 * scale, shoulderY + 3 * scale), lh, armP);
    canvas.drawLine(Offset(anchor.dx + 7 * scale, shoulderY + 3 * scale), rh, armP);
    canvas.drawCircle(lh, 2.0 * scale, handP);
    canvas.drawCircle(rh, 2.0 * scale, handP);
  } else if (action > 0.56) {
    // One arm pumping fist + small fluttering pennant.
    final Offset rh = Offset(anchor.dx + (10.5 + wave * 2.0) * scale, shoulderY - (15 + wave * 1.5) * scale);
    canvas.drawLine(Offset(anchor.dx + 7 * scale, shoulderY + 3 * scale), rh, armP);
    canvas.drawCircle(rh, 2.0 * scale, handP);
    if (_hash(seed + 19) > 0.65) {
      final Color fc = mixHaze(_festive[(_hash(seed + 23) * _festive.length).floor() % _festive.length]);
      final Path pennant = Path()
        ..moveTo(rh.dx, rh.dy)
        ..lineTo(rh.dx + (9 + wave * 2) * scale, rh.dy - 4 * scale)
        ..lineTo(rh.dx + 1 * scale, rh.dy - 9 * scale)
        ..close();
      canvas.drawPath(pennant, _fill(fc));
    }
  } else if (standing && action < 0.25) {
    // Clapping in front of chest.
    final Offset ch = Offset(anchor.dx + leanX * 0.6, shoulderY + 6 * scale);
    canvas.drawLine(Offset(anchor.dx - 7 * scale, shoulderY + 4 * scale), ch + Offset(-1.5 * scale, wave * 1.5 * scale), armP);
    canvas.drawLine(Offset(anchor.dx + 7 * scale, shoulderY + 4 * scale), ch + Offset(1.5 * scale, -wave * 1.5 * scale), armP);
  }

  // Shaded 3D torso / shoulders (kurtas, jackets, tees).
  final Rect torso = Rect.fromCenter(
    center: Offset(anchor.dx, (shoulderY + hipY) * 0.5 + 1 * scale),
    width: 17.5 * scale,
    height: 23 * scale,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(torso, Radius.circular(6.5 * scale)),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[
          _darken(shirt, 0.34),
          shirt,
          _lighten(shirt, 0.16),
          _darken(shirt, 0.24),
        ],
        stops: const <double>[0.0, 0.35, 0.68, 1.0],
      ).createShader(torso),
  );
  // Subtle collar notch.
  canvas.drawOval(
    Rect.fromCenter(center: Offset(anchor.dx, shoulderY + 1.5 * scale), width: 6.5 * scale, height: 3.5 * scale),
    _fill(_darken(skin, 0.22)),
  );

  // Shaded neck + oval head facing toward ring center.
  final Offset hc = Offset(anchor.dx + leanX * 0.5, headY);
  canvas.drawRect(
    Rect.fromCenter(center: Offset(hc.dx, headY + 6.5 * scale), width: 5.0 * scale, height: 6.0 * scale),
    _fill(_darken(skin, 0.18)),
  );
  final Rect headRect = Rect.fromCenter(center: hc, width: 10.6 * scale, height: 12.6 * scale);
  canvas.drawOval(
    headRect,
    Paint()
      ..shader = RadialGradient(
        center: Alignment(anchor.dx < 480 ? 0.25 : -0.25, -0.35),
        colors: <Color>[_lighten(skin, 0.18), skin, _darken(skin, 0.34)],
      ).createShader(headRect),
  );
  // Subtle eye-line shadow for realism at small scale.
  canvas.drawLine(
    Offset(hc.dx - 3 * scale + leanX * 0.4, hc.dy - 0.8 * scale),
    Offset(hc.dx + 3 * scale + leanX * 0.4, hc.dy - 0.8 * scale),
    _stroke(_darken(skin, 0.52).withValues(alpha: 0.65), 1.3 * scale),
  );

  // Varied authentic headwear / hair.
  if (headType > 0.80) {
    // Festive / traditional pagri turban.
    final Color turb = mixHaze(_festive[(_hash(seed + 29) * _festive.length).floor() % _festive.length]);
    canvas.drawOval(
      Rect.fromCenter(center: hc + Offset(0, -3.8 * scale), width: 13.8 * scale, height: 8.6 * scale),
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[_lighten(turb, 0.22), turb, _darken(turb, 0.35)],
        ).createShader(Rect.fromCenter(center: hc + Offset(0, -3.8 * scale), width: 13.8 * scale, height: 8.6 * scale)),
    );
  } else if (headType > 0.64) {
    // Dupatta / scarf draped over head and shoulders.
    final Color dup = mixHaze(_festive[(_hash(seed + 31) * _festive.length).floor() % _festive.length]);
    canvas.drawArc(
      Rect.fromCenter(center: hc + Offset(0, -1.0 * scale), width: 12.6 * scale, height: 14.2 * scale),
      math.pi * 0.92,
      math.pi * 1.16,
      false,
      _stroke(dup, 3.0 * scale),
    );
  } else if (headType > 0.48) {
    // Baseball cap.
    final Color cap = mixHaze(_crowdShirts[(_hash(seed + 37) * _crowdShirts.length).floor() % _crowdShirts.length]);
    canvas.drawArc(
      Rect.fromCenter(center: hc + Offset(0, -1.8 * scale), width: 11.4 * scale, height: 10 * scale),
      math.pi,
      math.pi,
      true,
      _fill(cap),
    );
    canvas.drawLine(
      Offset(hc.dx, hc.dy - 2.4 * scale),
      Offset(hc.dx + (anchor.dx < 480 ? 8 : -8) * scale, hc.dy - 1.6 * scale),
      _stroke(_darken(cap, 0.25), 2.1 * scale),
    );
  } else {
    // Natural hair cap.
    canvas.drawArc(
      Rect.fromCenter(center: hc + Offset(0, -1.6 * scale), width: 11.2 * scale, height: 10.6 * scale),
      math.pi * 0.95,
      math.pi * 1.10,
      true,
      _fill(hair),
    );
  }

  // Optional colorful umbrella in rainy Market stage!
  if (umbrella && _hash(seed + 41) > 0.72) {
    final Color uc = mixHaze(_festive[(_hash(seed + 43) * _festive.length).floor() % _festive.length]);
    final Offset uTop = Offset(anchor.dx + 4 * scale, headY - 12 * scale);
    canvas.drawLine(Offset(anchor.dx + 6 * scale, shoulderY + 4 * scale), uTop, _stroke(const Color(0xFF282422), 1.6 * scale));
    canvas.drawArc(
      Rect.fromCenter(center: uTop + Offset(0, 7 * scale), width: 38 * scale, height: 22 * scale),
      math.pi,
      math.pi,
      true,
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[_lighten(uc, 0.22), uc, _darken(uc, 0.35)],
        ).createShader(Rect.fromCenter(center: uTop + Offset(0, 7 * scale), width: 38 * scale, height: 22 * scale)),
    );
  }
}

/// Lively bystanders gathered behind the fighting plane on Chowk, Market, and Railway.
void _paintStreetCrowd(Canvas canvas, StageDef stage, int frame) {
  final Color haze = _c(stage.skyBottom);
  final bool rainy = stage.prop == StageProp.market;
  final int count = stage.prop == StageProp.railway ? 15 : 19;
  for (int row = 0; row < 2; row++) {
    final double scale = row == 0 ? 1.10 : 1.32;
    final double y = row == 0 ? 456.0 : 461.0;
    final double hazeMix = row == 0 ? (stage.isNight ? 0.36 : 0.24) : (stage.isNight ? 0.16 : 0.08);
    for (int i = 0; i < count; i++) {
      final int seed = 700 + row * 97 + i * 23;
      final double x = 28 + i * (904 / (count - 1)) + (_hash(seed + 7) - 0.5) * 18;
      // Keep the far center slightly sparser so the fighters read razor-sharp.
      if (row == 1 && x > 320 && x < 640 && _hash(seed + 11) < 0.65) continue;
      final double bob = math.sin(frame * 0.12 + i * 1.9 + row) * 1.4;
      _paintSpectator(
        canvas,
        Offset(x, y - bob),
        scale: scale,
        seed: seed,
        haze: haze,
        hazeMix: hazeMix,
        frame: frame,
        isNight: stage.isNight,
        standing: true,
        umbrella: rainy && row == 0,
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Bunting, ground, vignette
// ---------------------------------------------------------------------------

void _paintBunting(Canvas canvas, StageDef stage, int frame) {
  for (int row = 0; row < 2; row++) {
    final double y0 = 26 + row * 46;
    final Path wire = Path()..moveTo(-10, y0);
    for (int s = 0; s < 3; s++) {
      wire.quadraticBezierTo(160 + s * 320, y0 + 52, 320 + s * 320, y0);
    }
    canvas.drawPath(
        wire, _stroke(const Color(0xFF2E2620).withValues(alpha: 0.65), 2));
    for (int i = 0; i < 21; i++) {
      final double t = i / 20;
      final double x = 16 + t * 928;
      final double sag = math.sin((t * 3 % 1) * math.pi) * 26;
      final double flutter = math.sin(frame * 0.16 + i * 1.15 + row * 2) * 3.5;
      final Color fc = i % 5 == 4
          ? _c(stage.accentColor)
          : _festive[(i + row) % _festive.length];
      final Path flag = Path()
        ..moveTo(x - 11, y0 + sag)
        ..lineTo(x + 11, y0 + sag)
        ..lineTo(x + flutter, y0 + sag + 24)
        ..close();
      canvas.drawPath(flag, _fill(fc));
    }
  }
}

void _paintGround(Canvas canvas, StageDef stage, int frame) {
  final Color ground = _c(stage.groundColor);
  final Rect rect = Rect.fromLTWH(0, kGroundY, kStageW, kStageH - kGroundY);
  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[_lighten(ground, 0.10), _darken(ground, 0.28)],
      ).createShader(rect),
  );
  // Top edge highlight.
  canvas.drawLine(const Offset(0, kGroundY), const Offset(kStageW, kGroundY),
      _stroke(_lighten(ground, 0.35).withValues(alpha: 0.9), 3));

  // Perspective lines fanning from a vanishing point.
  final Paint persp =
      _stroke(_darken(ground, 0.3).withValues(alpha: 0.55), 2.5);
  for (int i = -6; i <= 6; i++) {
    canvas.drawLine(
      Offset(480 + i * 62, kGroundY),
      Offset(480 + i * 128, kStageH),
      persp,
    );
  }
  // Horizontal depth bands.
  for (int i = 1; i <= 3; i++) {
    final double y = kGroundY + i * i * 7.5;
    canvas.drawLine(Offset(0, y), Offset(kStageW, y),
        _stroke(_darken(ground, 0.22).withValues(alpha: 0.4), 2));
  }

  // Centre ring / mat marking.
  final Color accent = _c(stage.accentColor);
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(480, 500), width: 400, height: 58),
    _fill(accent.withValues(alpha: 0.14)),
  );
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(480, 500), width: 400, height: 58),
    _stroke(accent.withValues(alpha: 0.85), 4.5),
  );
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(480, 500), width: 300, height: 40),
    _stroke(const Color(0xFFFFFFFF).withValues(alpha: 0.5), 2.5),
  );
  canvas.drawCircle(const Offset(480, 500), 7,
      _fill(accent.withValues(alpha: 0.9)));
  // Corner ticks of the fighting mat.
  for (final double x in <double>[96, 864]) {
    canvas.drawLine(Offset(x, 474), Offset(x, 526),
        _stroke(accent.withValues(alpha: 0.6), 4));
  }

  // Market puddles reflecting the sky.
  if (stage.prop == StageProp.market) {
    for (int i = 0; i < 6; i++) {
      final double x = 90 + _hash(i * 29 + 1) * 780;
      final double y = kGroundY + 18 + _hash(i * 29 + 2) * 52;
      final double w = 70 + _hash(i * 29 + 3) * 90;
      final double shimmer = 0.30 + 0.12 * math.sin(frame * 0.07 + i * 2.4);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: w, height: w * 0.16),
        _fill(_lighten(_c(stage.skyBottom), 0.3)
            .withValues(alpha: shimmer)),
      );
    }
  }
}

void _paintVignette(Canvas canvas) {
  const Rect rect = Rect.fromLTWH(0, 0, kStageW, kStageH);
  canvas.drawRect(
    rect,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.1),
        radius: 0.95,
        colors: <Color>[
          const Color(0x00000000),
          const Color(0x00000000),
          const Color(0xFF000000).withValues(alpha: 0.30),
        ],
        stops: const <double>[0.0, 0.62, 1.0],
      ).createShader(rect),
  );
}

// ---------------------------------------------------------------------------
// Light-source positions (shared by the drawing above and the HDR glow)
// ---------------------------------------------------------------------------

Offset _lampPos(double postX) => Offset(postX + (postX < 480 ? 30 : -30), 292);

double _lampFlicker(StageDef stage, double postX, int frame) =>
    stage.isNight ? 0.85 + 0.15 * math.sin(frame * 0.4 + postX) : 0.35;

Offset _lanternPos(int row, int i, int frame) {
  final double y0 = 150 + row * 64;
  final double t = i / 15;
  final double x = 30 + t * 900;
  final double sag = math.sin((t * 4 % 1) * math.pi) * 22;
  final double sway = math.sin(frame * 0.05 + i * 1.3 + row) * 3;
  return Offset(x + sway, y0 + sag + 12);
}

Color _lanternColor(int row, int i) => _festive[(i + row * 2) % _festive.length];

/// Left edge of the passing train, or null while no train is passing
/// (one pass every 900 frames, ~15 s at 60 fps).
double? _trainX(int frame) {
  final int t = frame % 900;
  return t < 470 ? -820 + t * 4.1 : null;
}

Offset _trainHeadlamp(double trainX) => Offset(trainX + 3 * 212 + 68, 352 + 44);

/// Bright light sources in [stage] at [frame] that should bloom.
List<GlowSpot> stageGlowSpots(StageDef stage, int frame) {
  final Color sun = _c(stage.sunColor);
  switch (stage.prop) {
    case StageProp.chowk:
      return <GlowSpot>[
        GlowSpot(const Offset(800, 108), 110, sun, 2.2),
        for (final double x in <double>[238, 722])
          GlowSpot(_lampPos(x), 38, sun, 1.3 * _lampFlicker(stage, x, frame)),
      ];
    case StageProp.market:
      return <GlowSpot>[
        for (int row = 0; row < 2; row++)
          for (int i = 0; i < 16; i++) GlowSpot(_lanternPos(row, i, frame), 20, _lanternColor(row, i), 0.9),
      ];
    case StageProp.railway:
      final double? trainX = _trainX(frame);
      return <GlowSpot>[
        GlowSpot(const Offset(800, 108), 90, sun, 1.6),
        if (trainX != null) GlowSpot(_trainHeadlamp(trainX), 46, const Color(0xFFFFF3C4), 2.4),
      ];
    case StageProp.stadium:
      final double flood = stage.isNight ? 2.6 : 1.3;
      return <GlowSpot>[
        GlowSpot(const Offset(86, 112), 70, const Color(0xFFFFF3C4), flood),
        GlowSpot(const Offset(874, 112), 70, const Color(0xFFFFF3C4), flood),
        GlowSpot(const Offset(480, 186), 40, sun, 1.0),
      ];
  }
}

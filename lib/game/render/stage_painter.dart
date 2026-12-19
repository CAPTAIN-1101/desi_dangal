import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:desi_dangal/data/stages.dart';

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
  final Offset lamp = Offset(x + (x < 480 ? 30 : -30), 292);
  final double flicker =
      stage.isNight ? 0.85 + 0.15 * math.sin(frame * 0.4 + x) : 0.35;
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
      final double t = i / 15;
      final double x = 30 + t * 900;
      final double sag = math.sin((t * 4 % 1) * math.pi) * 22;
      final double sway = math.sin(frame * 0.05 + i * 1.3 + row) * 3;
      final Offset pos = Offset(x + sway, y0 + sag + 12);
      final Color lc = _festive[(i + row * 2) % _festive.length];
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
  const int cycle = 900; // ~15 s at 60 fps
  final int t = frame % cycle;
  if (t < 470) {
    final double trainX = -820 + t * 4.1;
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
  final Offset lamp = Offset(lx + 68, top + 44);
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

  // Crowd: rows of bobbing heads/bodies.
  for (int row = 0; row < 11; row++) {
    final double y = 140 + row * 27;
    if (y > 392) break;
    for (int i = 0; i < 64; i++) {
      final double x = 12 + i * 15 + (row.isOdd ? 7 : 0);
      // Keep the big screen area clear.
      if (x > 368 && x < 592 && y < 250) continue;
      final double bob =
          math.sin(frame * 0.16 + i * 1.37 + row * 2.2) * 2.6;
      final Color shirt = _festive[
          (_hash(row * 97 + i * 7) * _festive.length).floor() %
              _festive.length];
      canvas.drawCircle(Offset(x, y + bob), 4.6,
          _fill(Color.lerp(const Color(0xFF8D5524), const Color(0xFFF1C27D),
              _hash(row * 31 + i * 3))!));
      canvas.drawArc(
        Rect.fromCenter(
            center: Offset(x, y + 8 + bob), width: 11, height: 10),
        math.pi,
        math.pi,
        false,
        _fill(shirt),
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

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:desi_dangal/game/engine/engine.dart';

/// Combat effects for DESI DANGAL: particles, energy projectiles and the
/// big round banner. Logical arena coordinates (960x540). All original
/// vector shapes; text uses the default font family at w900.

double _clamp01(double v) => v.isNaN ? 0 : v.clamp(0.0, 1.0).toDouble();

Color _lighten(Color c, double f) =>
    Color.lerp(c, const Color(0xFFFFFFFF), f.clamp(0.0, 1.0).toDouble())!;

// ---------------------------------------------------------------------------
// Particles
// ---------------------------------------------------------------------------

/// Draw all live particles. `life` is treated as frames remaining out of
/// `maxLife`, so effects fade/shrink as life runs out.
void paintParticles(Canvas canvas, List<GameParticle> particles) {
  for (final GameParticle p in particles) {
    final double t = p.maxLife > 0 ? _clamp01(p.life / p.maxLife) : 0;
    if (t <= 0) continue;
    final Color color = Color(p.color);
    final Offset pos = Offset(p.x.toDouble(), p.y.toDouble());
    final double size = math.max(0.5, p.size.toDouble());

    switch (p.kind) {
      case ParticleKind.spark:
        // Bright streak along velocity with a hot core.
        final Offset vel = Offset(p.vx.toDouble(), p.vy.toDouble());
        final double speed = vel.distance;
        final Offset dir = speed > 0.1 ? vel / speed : const Offset(1, 0);
        final double len = size * (1.6 + speed * 0.55) * t;
        canvas.drawLine(
          pos - dir * len,
          pos,
          Paint()
            ..color = color.withValues(alpha: 0.9 * t)
            ..strokeWidth = math.max(1.2, size * 0.42 * t)
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawCircle(pos, math.max(1.0, size * 0.34 * t),
            Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: t));
        break;

      case ParticleKind.dust:
        // Soft puff that grows and fades.
        final double r = size * (1.7 - t) * 1.15;
        canvas.drawCircle(
          pos,
          r,
          Paint()
            ..shader = RadialGradient(
              colors: <Color>[
                color.withValues(alpha: 0.34 * t),
                color.withValues(alpha: 0.0),
              ],
            ).createShader(Rect.fromCircle(center: pos, radius: r)),
        );
        break;

      case ParticleKind.shield:
        // Small hex shard of guard energy.
        final double r = size * (0.5 + 0.5 * t);
        final Path hex = Path();
        for (int i = 0; i < 6; i++) {
          final double a = i * math.pi / 3 + (1 - t) * 1.4;
          final Offset pt = pos + Offset(math.cos(a) * r, math.sin(a) * r);
          if (i == 0) {
            hex.moveTo(pt.dx, pt.dy);
          } else {
            hex.lineTo(pt.dx, pt.dy);
          }
        }
        hex.close();
        canvas.drawPath(
            hex, Paint()..color = color.withValues(alpha: 0.35 * t));
        canvas.drawPath(
            hex,
            Paint()
              ..color = _lighten(color, 0.3).withValues(alpha: 0.9 * t)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..strokeJoin = StrokeJoin.round);
        break;

      case ParticleKind.aura:
        // Rising flame teardrop.
        final double h = size * 2.6 * t;
        final double w = size * 0.95 * t;
        final Path flame = Path()
          ..moveTo(pos.dx - w, pos.dy)
          ..quadraticBezierTo(pos.dx - w, pos.dy - h * 0.55, pos.dx,
              pos.dy - h)
          ..quadraticBezierTo(
              pos.dx + w, pos.dy - h * 0.55, pos.dx + w, pos.dy)
          ..quadraticBezierTo(pos.dx, pos.dy + h * 0.16, pos.dx - w, pos.dy)
          ..close();
        canvas.drawPath(
            flame, Paint()..color = color.withValues(alpha: 0.55 * t));
        canvas.drawCircle(pos + Offset(0, -h * 0.28), w * 0.42,
            Paint()
              ..color =
                  _lighten(color, 0.55).withValues(alpha: 0.7 * t));
        break;

      case ParticleKind.star:
        _star(canvas, pos, size * (0.45 + 0.55 * t), (1 - t) * 2.4,
            color.withValues(alpha: t));
        break;

      case ParticleKind.ring:
        // Expanding shockwave ring (size is the final radius scale).
        final double progress = 1 - t;
        final double r = size * (0.25 + 2.6 * progress);
        canvas.drawCircle(
          pos,
          r,
          Paint()
            ..color = color.withValues(alpha: 0.75 * t)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.0, 5 * t),
        );
        canvas.drawCircle(
          pos,
          r * 0.72,
          Paint()
            ..color = _lighten(color, 0.4).withValues(alpha: 0.45 * t)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(0.8, 3 * t),
        );
        break;
    }
  }
}

void _star(Canvas canvas, Offset center, double r, double rotation,
    Color color) {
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
  canvas.drawPath(p, Paint()..color = color);
}

// ---------------------------------------------------------------------------
// Projectile
// ---------------------------------------------------------------------------

/// Glowing energy ball with a fading trail and a star core.
/// Travels along `vx`; the trail streams behind it.
void paintProjectile(Canvas canvas, Projectile proj, int frame) {
  if (proj.dead) return;
  final Color color = Color(proj.color);
  final Offset pos = Offset(proj.x.toDouble(), proj.y.toDouble());
  final double dir = proj.vx >= 0 ? 1.0 : -1.0;
  final double pulse = 1 + math.sin(frame * 0.55) * 0.10;
  final double r = 17 * pulse;

  // Trail: shrinking ghost orbs behind the ball.
  for (int i = 1; i <= 6; i++) {
    final double t = i / 6;
    final Offset tp = pos +
        Offset(-dir * i * 15.0,
            math.sin(frame * 0.4 + i * 1.3) * 3.5 * t);
    final double tr = r * (1 - t * 0.72);
    canvas.drawCircle(
      tp,
      tr,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            color.withValues(alpha: 0.42 * (1 - t)),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: tp, radius: tr)),
    );
  }
  // Speed streaks in the trail.
  final Paint streak = Paint()
    ..color = _lighten(color, 0.35).withValues(alpha: 0.6)
    ..strokeWidth = 2.6
    ..strokeCap = StrokeCap.round;
  for (int i = -1; i <= 1; i++) {
    final double y = pos.dy + i * 11.0;
    final double len = 34 + ((frame * 9 + (i + 1) * 17) % 26);
    canvas.drawLine(
        Offset(pos.dx - dir * (r + len), y), Offset(pos.dx - dir * r, y),
        streak);
  }

  // Outer glow, body, hot core.
  canvas.drawCircle(
    pos,
    r * 2.3,
    Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          color.withValues(alpha: 0.55),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: pos, radius: r * 2.3)),
  );
  canvas.drawCircle(pos, r, Paint()..color = color);
  canvas.drawCircle(pos, r * 0.68, Paint()..color = _lighten(color, 0.42));

  // Rotating star core.
  _star(canvas, pos, r * 0.52, frame * 0.14 * dir,
      const Color(0xFFFFFFFF).withValues(alpha: 0.95));
  canvas.drawCircle(pos, r * 0.20, Paint()..color = _lighten(color, 0.25));

  // Orbiting sparkles.
  for (int i = 0; i < 5; i++) {
    final double a = frame * 0.22 * dir + i * math.pi * 2 / 5;
    final Offset sp =
        pos + Offset(math.cos(a) * r * 1.5, math.sin(a) * r * 1.5);
    canvas.drawCircle(sp, 2.6,
        Paint()..color = _lighten(color, 0.4).withValues(alpha: 0.9));
  }
}

// ---------------------------------------------------------------------------
// Banner
// ---------------------------------------------------------------------------

/// Big stroked banner text ("ROUND 1", "FIGHT!", "K.O.!"...) that scales
/// in with a slight overshoot. [progress] is 0..1 (0 = hidden).
void paintBanner(Canvas canvas, Size size, String text, double progress) {
  final double p = _clamp01(progress);
  if (p <= 0 || text.isEmpty) return;

  // Ease-out-back for a punchy pop.
  const double c1 = 1.70158;
  const double c3 = c1 + 1;
  final double q = p - 1;
  final double scale = 0.55 + 0.45 * (1 + c3 * q * q * q + c1 * q * q);
  final double alpha = _clamp01(p * 2.2);

  final Offset center = Offset(size.width / 2, size.height * 0.40);

  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(scale);
  canvas.rotate(-0.022);

  // Ribbon backdrop.
  final double ribbonW = size.width * 0.86;
  final Path ribbon = Path()
    ..moveTo(-ribbonW / 2, -52)
    ..lineTo(ribbonW / 2, -52)
    ..lineTo(ribbonW / 2 - 34, 52)
    ..lineTo(-ribbonW / 2 + 34, 52)
    ..close();
  canvas.drawPath(
      ribbon,
      Paint()
        ..color = const Color(0xFF140F0C).withValues(alpha: 0.62 * alpha));
  canvas.drawPath(
      ribbon,
      Paint()
        ..color = const Color(0xFFFFC53D).withValues(alpha: 0.9 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeJoin = StrokeJoin.round);

  // Text: dark stroke pass, then gradient fill pass, then a gloss pass.
  const double fontSize = 84;
  TextPainter makePainter(Paint foreground) {
    return TextPainter(
      text: TextSpan(
        text: text.toUpperCase(),
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          letterSpacing: 4,
          foreground: foreground,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout(maxWidth: size.width * 0.92);
  }

  final TextPainter strokePainter = makePainter(Paint()
    ..color = const Color(0xFF2B1608).withValues(alpha: alpha)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 13
    ..strokeJoin = StrokeJoin.round);
  final Offset textOffset =
      Offset(-strokePainter.width / 2, -strokePainter.height / 2);

  // Drop shadow.
  final TextPainter shadowPainter = makePainter(
      Paint()..color = const Color(0xFF000000).withValues(alpha: 0.45 * alpha));
  shadowPainter.paint(canvas, textOffset + const Offset(5, 7));

  strokePainter.paint(canvas, textOffset);

  final Rect textRect = Rect.fromLTWH(textOffset.dx, textOffset.dy,
      strokePainter.width, strokePainter.height);
  final TextPainter fillPainter = makePainter(Paint()
    ..shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color(0xFFFFF6D8),
        Color(0xFFFFC53D),
        Color(0xFFF2780C),
      ],
      stops: <double>[0.0, 0.52, 1.0],
    ).createShader(textRect));
  // Apply alpha via a layer so the gradient fades with the banner.
  if (alpha < 1) {
    canvas.saveLayer(
        textRect.inflate(16),
        Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: alpha));
    fillPainter.paint(canvas, textOffset);
    canvas.restore();
  } else {
    fillPainter.paint(canvas, textOffset);
  }

  canvas.restore();
}

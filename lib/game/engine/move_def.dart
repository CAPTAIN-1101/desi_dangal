/// Move frame data and stat scaling.
///
/// Frame counts assume the engine ticks at 60 updates per second.
/// A move runs startup frames (wind-up), then active frames (can hit),
/// then recovery frames (vulnerable) — [MoveDef.totalFrames] in all.
library;

import '../../data/fighters.dart';

/// The kind of move a fighter is performing.
enum MoveKind {
  punch,
  kick,
  grab,
  specialRush,
  specialProjectile,
  sweep,
  superMove,
}

/// Immutable frame data for one move, already scaled for a fighter.
class MoveDef {
  final MoveKind kind;

  /// Frames before the move can hit.
  final int startup;

  /// Frames during which the move can hit.
  final int active;

  /// Frames after the active window before the fighter can act again.
  final int recovery;

  /// Base damage on a clean hit (before combo scaling).
  final double damage;

  /// Horizontal reach in arena pixels, measured from the attacker's
  /// centre to the defender's nearest hurtbox edge. Zero for the
  /// projectile move (the projectile itself carries the hit).
  final double range;

  /// Height of the hit point above the attacker's feet, in pixels.
  /// Low values (sweep) whiff under jumpers; high values anti-air.
  final double hitHeight;

  /// Horizontal push applied to the defender on hit, in pixels.
  final double knockback;

  /// Frames the defender is stunned on a clean hit.
  final int hitstun;

  /// Frames the defender is stunned when blocking.
  final int blockstun;

  /// Fraction of [damage] dealt as chip damage on block (0..1).
  final double chipRatio;

  /// Super meter (0..100 scale) the attacker gains on a clean hit.
  /// Half of this is gained when the move is blocked.
  final double meterGain;

  /// True when a clean hit knocks the defender down.
  final bool knockdown;

  const MoveDef({
    required this.kind,
    required this.startup,
    required this.active,
    required this.recovery,
    required this.damage,
    required this.range,
    required this.hitHeight,
    required this.knockback,
    required this.hitstun,
    required this.blockstun,
    required this.chipRatio,
    required this.meterGain,
    required this.knockdown,
  });

  /// Startup + active + recovery.
  int get totalFrames => startup + active + recovery;
}

/// Unscaled base frame data per move kind (stats of 5 are "average").
const Map<MoveKind, MoveDef> _baseMoves = <MoveKind, MoveDef>{
  MoveKind.punch: MoveDef(
    kind: MoveKind.punch,
    startup: 5,
    active: 3,
    recovery: 7,
    damage: 55,
    range: 78,
    hitHeight: 105,
    knockback: 3,
    hitstun: 17,
    blockstun: 10,
    chipRatio: 0.08,
    meterGain: 8,
    knockdown: false,
  ),
  MoveKind.kick: MoveDef(
    kind: MoveKind.kick,
    startup: 9,
    active: 4,
    recovery: 12,
    damage: 85,
    range: 96,
    hitHeight: 80,
    knockback: 5,
    hitstun: 23,
    blockstun: 13,
    chipRatio: 0.10,
    meterGain: 11,
    knockdown: false,
  ),
  MoveKind.grab: MoveDef(
    kind: MoveKind.grab,
    startup: 8,
    active: 4,
    recovery: 22,
    damage: 110,
    range: 58,
    hitHeight: 90,
    knockback: 8,
    hitstun: 0,
    blockstun: 0,
    chipRatio: 0,
    meterGain: 12,
    knockdown: true,
  ),
  MoveKind.specialRush: MoveDef(
    kind: MoveKind.specialRush,
    startup: 12,
    active: 8,
    recovery: 20,
    damage: 95,
    range: 90,
    hitHeight: 95,
    knockback: 7,
    hitstun: 26,
    blockstun: 14,
    chipRatio: 0.12,
    meterGain: 14,
    knockdown: false,
  ),
  MoveKind.specialProjectile: MoveDef(
    kind: MoveKind.specialProjectile,
    startup: 14,
    active: 2,
    recovery: 18,
    damage: 70,
    range: 0,
    hitHeight: 110,
    knockback: 4,
    hitstun: 20,
    blockstun: 11,
    chipRatio: 0.10,
    meterGain: 10,
    knockdown: false,
  ),
  MoveKind.sweep: MoveDef(
    kind: MoveKind.sweep,
    startup: 11,
    active: 5,
    recovery: 20,
    damage: 75,
    range: 92,
    hitHeight: 35,
    knockback: 6,
    hitstun: 0,
    blockstun: 12,
    chipRatio: 0.10,
    meterGain: 11,
    knockdown: true,
  ),
  MoveKind.superMove: MoveDef(
    kind: MoveKind.superMove,
    startup: 18,
    active: 10,
    recovery: 28,
    damage: 260,
    range: 300,
    hitHeight: 100,
    knockback: 14,
    hitstun: 40,
    blockstun: 20,
    chipRatio: 0.20,
    meterGain: 0,
    knockdown: true,
  ),
};

double _clampDouble(double v, double lo, double hi) =>
    v < lo ? lo : (v > hi ? hi : v);

int _clampInt(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

/// Returns the frame data for [kind] scaled by [def]'s stats:
///
/// * damage x (0.75 + 0.05 * power)        — power 5 => x1.0, 9 => x1.2
/// * range  x (0.85 + 0.03 * reach)        — reach 5 => x1.0, 9 => x1.12
///   (projectile range stays 0; super range stays a flat 300)
/// * startup/recovery frames x (1.15 - 0.03 * speed), rounded and
///   clamped — speed 5 => x1.0, speed 9 => x0.88, speed 4 => x1.03.
///   Active frames are never scaled.
MoveDef moveFor(FighterDef def, MoveKind kind) {
  final MoveDef base = _baseMoves[kind]!;
  final FighterStats s = def.stats;

  final double damageScale = _clampDouble(0.75 + 0.05 * s.power, 0.7, 1.35);
  final double rangeScale = _clampDouble(0.85 + 0.03 * s.reach, 0.8, 1.2);
  final double frameScale = _clampDouble(1.15 - 0.03 * s.speed, 0.8, 1.2);

  final double range;
  if (kind == MoveKind.specialProjectile) {
    range = 0;
  } else if (kind == MoveKind.superMove) {
    range = base.range;
  } else {
    range = base.range * rangeScale;
  }

  return MoveDef(
    kind: kind,
    startup: _clampInt((base.startup * frameScale).round(), 3, 30),
    active: base.active,
    recovery: _clampInt((base.recovery * frameScale).round(), 5, 40),
    damage: base.damage * damageScale,
    range: range,
    hitHeight: base.hitHeight,
    knockback: base.knockback,
    hitstun: base.hitstun,
    blockstun: base.blockstun,
    chipRatio: base.chipRatio,
    meterGain: base.meterGain,
    knockdown: base.knockdown,
  );
}

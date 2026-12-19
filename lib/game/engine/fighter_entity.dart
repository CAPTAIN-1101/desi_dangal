/// Mutable per-match state of one fighter.
///
/// Arena coordinates are logical pixels in a 960x540 space. [x] is the
/// fighter's centre, [y] is the feet (ground level is y = 460), and
/// [facing] is +1 (right) or -1 (left). No dart:ui types are used so
/// the engine stays testable without Flutter.
library;

import '../../data/fighters.dart';
import 'input_state.dart';
import 'move_def.dart';

/// What a fighter is currently doing (drives both logic and animation).
enum FighterState {
  idle,
  walk,
  crouch,
  jump,
  punch,
  kick,
  grab,
  special,
  superMove,
  block,
  hitstun,
  blockstun,
  knockdown,
  ko,
  win,
}

class FighterEntity {
  final FighterDef def;

  /// Centre x in arena pixels (clamped to 70..890 by the engine).
  double x;

  /// Feet y in arena pixels; 460 is the ground, smaller is airborne.
  double y;

  double vx = 0;
  double vy = 0;

  /// +1 facing right, -1 facing left.
  int facing;

  double health;
  double maxHealth;

  /// Super meter, 0..100. A super move requires a full 100.
  double meter = 0;

  FighterState state = FighterState.idle;

  /// Frames spent in the current [state] (reset on every transition).
  int stateFrames = 0;

  /// Move being performed while in an attacking state, else null.
  MoveKind? currentMove;

  /// True once the current move has connected (or spawned its
  /// projectile), so one swing can only hit once.
  bool hasHitThisMove = false;

  /// In blocking stance this frame (holding away near the opponent).
  bool blocking = false;

  bool crouching = false;
  bool onGround = true;

  /// Current combo being dealt by this fighter (for the HUD counter).
  int comboHits = 0;
  double comboDamage = 0;

  /// Frames before the combo counter resets once the defender recovers.
  int comboTimer = 0;

  /// Lifetime damage dealt this match (for results/stats screens).
  double totalDamageDealt = 0;

  /// Largest combo landed this match.
  int maxCombo = 0;

  /// Previous frame's input, for pressed-edge detection.
  InputState prevInput = InputState();

  FighterEntity({
    required this.def,
    required this.x,
    required this.facing,
  })  : y = 460,
        maxHealth = def.maxHealth,
        health = def.maxHealth;

  bool get isAlive => health > 0;

  /// True while attacking, stunned, knocked down, or KO'd — i.e. the
  /// fighter cannot start a new action right now.
  bool get busy {
    switch (state) {
      case FighterState.punch:
      case FighterState.kick:
      case FighterState.grab:
      case FighterState.special:
      case FighterState.superMove:
      case FighterState.hitstun:
      case FighterState.blockstun:
      case FighterState.knockdown:
      case FighterState.ko:
        return true;
      case FighterState.idle:
      case FighterState.walk:
      case FighterState.crouch:
      case FighterState.jump:
      case FighterState.block:
      case FighterState.win:
        return false;
    }
  }

  /// Hurtbox width in pixels.
  static const double hurtWidth = 64;

  /// Hurtbox height standing / crouching (or knocked down).
  double get hurtHeight {
    if (state == FighterState.knockdown || state == FighterState.ko) {
      return 48;
    }
    return crouching ? 105 : 150;
  }

  double get hurtLeft => x - hurtWidth / 2;
  double get hurtRight => x + hurtWidth / 2;
  double get hurtTop => y - hurtHeight;
  double get hurtBottom => y;

  /// Restores the fighter for a fresh round at [startX] facing
  /// [startFacing]: full health, meter reset to 50 (half a super, so
  /// round 2+ starts lively), combo and motion cleared. Match totals
  /// ([totalDamageDealt], [maxCombo]) are kept.
  void resetForRound(double startX, int startFacing) {
    x = startX;
    y = 460;
    vx = 0;
    vy = 0;
    facing = startFacing;
    maxHealth = def.maxHealth;
    health = maxHealth;
    meter = 50;
    state = FighterState.idle;
    stateFrames = 0;
    currentMove = null;
    hasHitThisMove = false;
    blocking = false;
    crouching = false;
    onGround = true;
    comboHits = 0;
    comboDamage = 0;
    comboTimer = 0;
    prevInput = InputState();
  }
}

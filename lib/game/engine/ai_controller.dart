/// CPU opponent for DESI DANGAL.
///
/// Call [decide] once per frame for the AI-controlled fighter and feed
/// the returned [InputState] into `MatchEngine.update`. The AI thinks
/// in short "plans": it picks an input, holds it for a few frames
/// (its reaction time), then re-decides. Attack buttons are always
/// released for a few frames between plans so the engine sees clean
/// pressed edges.
///
/// Difficulty mostly changes reaction speed, block probability and
/// aggression:
/// * easy   — decides every ~18 frames, blocks 15%, makes mistakes.
///            Deliberately very beatable.
/// * normal — decides every ~10 frames, blocks 45%.
/// * hard   — decides every ~5 frames, blocks 75%, punishes whiffs,
///            anti-airs, grabs blockers, confirms combos into super.
/// [bossBoost] sharpens any difficulty further for the boss fight.
library;

import 'dart:math';

import 'fighter_entity.dart';
import 'input_state.dart';
import 'match_engine.dart';
import 'move_def.dart';
import 'projectile.dart';

enum Difficulty { easy, normal, hard }

class AiController {
  AiController({
    required this.difficulty,
    int seed = 42,
    this.bossBoost = false,
  }) : _seed = seed {
    _rng = Random(seed);
  }

  final Difficulty difficulty;
  final bool bossBoost;
  final int _seed;

  late Random _rng;
  InputState _held = InputState();
  int _holdFrames = 0;
  bool _needsRelease = false;

  /// Clears the current plan and reseeds the RNG (deterministic replay).
  void reset() {
    _rng = Random(_seed);
    _held = InputState();
    _holdFrames = 0;
    _needsRelease = false;
  }

  // --- Difficulty tuning ----------------------------------------------
  int get _reactionFrames {
    int base;
    switch (difficulty) {
      case Difficulty.easy:
        base = 18;
        break;
      case Difficulty.normal:
        base = 10;
        break;
      case Difficulty.hard:
        base = 5;
        break;
    }
    if (bossBoost) base = max(3, (base * 0.7).round());
    return base;
  }

  double get _blockProb {
    double p;
    switch (difficulty) {
      case Difficulty.easy:
        p = 0.15;
        break;
      case Difficulty.normal:
        p = 0.45;
        break;
      case Difficulty.hard:
        p = 0.75;
        break;
    }
    if (bossBoost) p = min(0.9, p + 0.15);
    return p;
  }

  double get _aggression {
    double p;
    switch (difficulty) {
      case Difficulty.easy:
        p = 0.35;
        break;
      case Difficulty.normal:
        p = 0.6;
        break;
      case Difficulty.hard:
        p = 0.85;
        break;
    }
    if (bossBoost) p = min(0.95, p + 0.1);
    return p;
  }

  double get _mistakeProb {
    switch (difficulty) {
      case Difficulty.easy:
        return 0.25;
      case Difficulty.normal:
        return 0.1;
      case Difficulty.hard:
        return 0.02;
    }
  }

  // --- Decision making --------------------------------------------------

  /// Returns the input to hold this frame for fighter [selfIndex].
  InputState decide(MatchEngine engine, int selfIndex) {
    if (_holdFrames > 0) {
      _holdFrames--;
      return _held.copy();
    }
    if (_needsRelease) {
      // Release buttons briefly so the next attack is a fresh press.
      _needsRelease = false;
      _held = InputState();
      _holdFrames = 2;
      return _held.copy();
    }
    _held = _choose(engine, selfIndex);
    _needsRelease = _held.anyAttack;
    // Attacks are tapped (3 frames); movement/blocks held until the
    // next reaction tick.
    _holdFrames = _held.anyAttack
        ? 2
        : _reactionFrames + _rng.nextInt(4);
    return _held.copy();
  }

  InputState _choose(MatchEngine engine, int selfIndex) {
    final FighterEntity self = engine.fighter(selfIndex);
    final FighterEntity opp = engine.fighter(1 - selfIndex);

    if (engine.phase != MatchPhase.fight || !self.isAlive || !opp.isAlive) {
      return InputState();
    }
    if (self.busy) return InputState();

    final double dx = opp.x - self.x;
    final double dist = dx.abs();
    final int toward = dx >= 0 ? 1 : -1;
    final bool oppAttacking = opp.currentMove != null &&
        (opp.state == FighterState.punch ||
            opp.state == FighterState.kick ||
            opp.state == FighterState.grab ||
            opp.state == FighterState.special ||
            opp.state == FighterState.superMove);
    final bool oppAirborne = !opp.onGround;
    final bool selfAirborne = !self.onGround;

    InputState dir(int d) =>
        InputState(left: d < 0, right: d > 0);
    InputState towardInput() => dir(toward);
    InputState awayInput({bool crouch = false}) {
      final InputState s = dir(-toward);
      s.down = crouch;
      return s;
    }

    // In the air: drift toward the opponent, sometimes swing.
    if (selfAirborne) {
      final InputState s = towardInput();
      if (dist < 130 && _rng.nextDouble() < _aggression) {
        if (_rng.nextBool()) {
          s.punch = true;
        } else {
          s.kick = true;
        }
      }
      return s;
    }

    // Easy AI sometimes just does something daft.
    if (_rng.nextDouble() < _mistakeProb) {
      final double r = _rng.nextDouble();
      if (r < 0.4) return InputState(); // stands there
      if (r < 0.7) return awayInput(); // backs off / blocks by luck
      final InputState s = towardInput(); // walks into danger
      return s;
    }

    // Combo follow-up: opponent is in hitstun, keep the pressure on.
    if (opp.state == FighterState.hitstun && dist < 140) {
      if (self.meter >= 100 && difficulty != Difficulty.easy) {
        return InputState(superBtn: true);
      }
      if (_rng.nextDouble() < _aggression + 0.1) {
        final InputState s = InputState();
        if (_rng.nextDouble() < 0.6) {
          s.punch = true;
        } else {
          s.kick = true;
        }
        return s;
      }
    }

    // Anti-air: opponent jumping in close.
    if (oppAirborne && dist < 180 && opp.y < MatchEngine.groundY - 40) {
      final double aaProb = difficulty == Difficulty.hard
          ? 0.85
          : (difficulty == Difficulty.normal ? 0.55 : 0.2);
      if (_rng.nextDouble() < aaProb) {
        return InputState(kick: true);
      }
      if (_rng.nextDouble() < _blockProb) return awayInput();
    }

    // Incoming projectile: block it or jump over it.
    for (final Projectile p in engine.projectiles) {
      if (p.ownerIndex == 1 - selfIndex &&
          !p.dead &&
          (p.x - self.x).abs() < 240 &&
          (self.x - p.x) * p.vx > 0) {
        if (difficulty != Difficulty.easy && _rng.nextDouble() < 0.35) {
          final InputState s = towardInput();
          s.up = true; // jump over it, toward the thrower
          return s;
        }
        if (_rng.nextDouble() < _blockProb + 0.15) {
          return awayInput();
        }
        break;
      }
    }

    // Opponent attacking in range: try to block (crouch vs sweep).
    if (oppAttacking && dist < 200) {
      // Hard AI punishes whiffed moves from just outside their range.
      if (difficulty == Difficulty.hard && dist > 130) {
        final MoveDef oppMove = moveFor(opp.def, opp.currentMove!);
        final bool inRecovery =
            opp.stateFrames >= oppMove.startup + oppMove.active;
        if (inRecovery && _rng.nextDouble() < 0.8) {
          final InputState s = towardInput();
          s.kick = true; // rushing strike punish
          return s;
        }
      }
      if (_rng.nextDouble() < _blockProb) {
        return awayInput(crouch: opp.currentMove == MoveKind.sweep);
      }
      // Failed to react: easy AI often walks into it.
      if (difficulty == Difficulty.easy && _rng.nextBool()) {
        return towardInput();
      }
      return InputState();
    }

    // Super is ready and the opponent is in range: let it rip
    // (unless they are turtling close, where a grab is smarter).
    if (self.meter >= 100 && dist <= 280) {
      final bool oppTurtling = opp.blocking && dist < 90;
      if (!oppTurtling &&
          _rng.nextDouble() < (difficulty == Difficulty.easy ? 0.5 : 0.9)) {
        return InputState(superBtn: true);
      }
    }

    // Opponent blocking up close: grab them out of it.
    if (opp.blocking && dist < 90) {
      final double grabProb = difficulty == Difficulty.hard
          ? 0.7
          : (difficulty == Difficulty.normal ? 0.45 : 0.15);
      if (_rng.nextDouble() < grabProb) {
        return InputState(grab: true);
      }
    }

    // Spacing: preferred range grows slightly with reach.
    final double preferred = 95 + self.def.stats.reach * 5;

    if (dist > preferred + 90) {
      // Far away: close the gap, zone with a projectile, or jump in.
      // Every option moves toward the opponent.
      final double r = _rng.nextDouble();
      final double projectileProb = difficulty == Difficulty.easy
          ? 0.15
          : (difficulty == Difficulty.normal ? 0.3 : 0.4);
      final bool ownProjectileOut = engine.projectiles.any(
          (Projectile p) => p.ownerIndex == selfIndex && !p.dead);
      if (dist > 320 && !ownProjectileOut && r < projectileProb) {
        final InputState s = towardInput();
        s.punch = true; // forward + punch = projectile
        return s;
      }
      if (r < projectileProb + 0.15) {
        final InputState s = towardInput();
        s.up = true; // jump-in
        return s;
      }
      return towardInput();
    }

    if (dist > preferred + 25) {
      // Mid range: walk in, or rush in with forward+kick.
      if (_rng.nextDouble() < _aggression * 0.45) {
        final InputState s = towardInput();
        s.kick = true; // rushing strike
        return s;
      }
      return towardInput();
    }

    if (dist < 68) {
      // Too close: grab, jab out, or back off (which blocks).
      final double r = _rng.nextDouble();
      if (r < 0.3) return InputState(grab: true);
      if (r < 0.65) return InputState(punch: true);
      return awayInput();
    }

    // In striking range: weighted attack choice.
    if (_rng.nextDouble() > _aggression) {
      // Hesitate: block, crouch, or shuffle.
      final double r = _rng.nextDouble();
      if (r < 0.5) return awayInput();
      if (r < 0.75) return InputState(down: true);
      return towardInput();
    }
    final double r = _rng.nextDouble();
    if (r < 0.42) return InputState(punch: true);
    if (r < 0.68) return InputState(kick: true);
    if (r < 0.8) {
      final InputState s = InputState(down: true);
      s.kick = true; // sweep
      return s;
    }
    if (r < 0.9) {
      final InputState s = towardInput();
      s.kick = true; // rush
      return s;
    }
    final InputState s = towardInput();
    s.up = true; // hop in for variety
    return s;
  }
}

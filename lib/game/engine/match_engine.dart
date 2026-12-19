/// The deterministic match simulation for DESI DANGAL.
///
/// Tick [update] once per frame (60 fps assumed) with both fighters'
/// inputs. The engine owns positions, health, meter, projectiles,
/// particles, round flow and events; rendering and audio live outside.
///
/// Rules summary:
/// * Best of 3 rounds (first to 2 round wins), [roundSeconds] per round.
/// * Hold away from the opponent while grounded to block — but only
///   when the opponent is within 260px, is attacking, or has a
///   projectile coming (proximity blocking). Further away, holding
///   away simply walks backwards. Sweeps must be blocked crouching;
///   grabs are unblockable. Chip damage can never KO (leaves 1 HP).
/// * Forward+punch fires a projectile (max 1 active per fighter; if
///   one is already out, a normal punch comes out instead).
///   Forward+kick is a rushing strike, down+kick a knockdown sweep.
/// * Super needs a full 100 meter, is consumed even on whiff, and
///   connects out to 300px. It opens with hit-stop for drama.
/// * Combo damage scales down per hit: x max(0.35, 1 - 0.08 * hits).
/// * Timeout: the fighter with the higher health fraction wins the
///   round. Equal health is a draw — no points, the round is replayed.
/// * Between rounds health/positions reset and meter resets to 50.
/// * Training mode: no timeout, no round wins, KO just resets the
///   round — the match never ends. [infiniteHealth] separately stops
///   health dropping below 1 (no KOs at all).
library;

import 'dart:math';

import '../../data/fighters.dart';
import '../../data/stages.dart';
import 'fighter_entity.dart';
import 'game_event.dart';
import 'input_state.dart';
import 'move_def.dart';
import 'particles.dart';
import 'projectile.dart';

/// High-level match flow.
enum MatchPhase { intro, fight, roundEnd, matchEnd }

class MatchEngine {
  MatchEngine({
    required this.p1Def,
    required this.p2Def,
    required this.stage,
    this.roundSeconds = 60,
    this.training = false,
    this.infiniteHealth = false,
  })  : p1 = FighterEntity(def: p1Def, x: 300, facing: 1),
        p2 = FighterEntity(def: p2Def, x: 660, facing: -1),
        timeLeft = roundSeconds.toDouble() {
    _events.add(const GameEvent(GameEventType.roundStart, 0));
  }

  final FighterDef p1Def;
  final FighterDef p2Def;
  final StageDef stage;
  final int roundSeconds;
  final bool training;
  final bool infiniteHealth;

  FighterEntity p1;
  FighterEntity p2;

  final List<Projectile> projectiles = <Projectile>[];
  final List<GameParticle> particles = <GameParticle>[];

  MatchPhase phase = MatchPhase.intro;

  /// Frames spent in the current [phase].
  int phaseFrames = 0;

  int roundNumber = 1;
  int p1RoundWins = 0;
  int p2RoundWins = 0;

  /// Total frames simulated (excluding paused frames).
  int frame = 0;

  /// Seconds left in the round (counts down during [MatchPhase.fight]).
  double timeLeft;

  /// Centre-screen banner text ("ROUND 1", "FIGHT!", "K.O.!").
  String bannerText = 'ROUND 1';

  /// -1 none yet, 0 p1, 1 p2, 2 draw. During roundEnd this mirrors
  /// [roundWinnerIndex]; at matchEnd it is the match winner.
  int winnerIndex = -1;

  /// Winner of the round that just ended (-1 while fighting).
  int roundWinnerIndex = -1;

  /// Screen-shake magnitude in pixels; decays every frame.
  double shake = 0;

  /// Frames of hit-stop remaining (simulation frozen, particles move).
  int hitStopFrames = 0;

  bool paused = false;

  static const double arenaWidth = 960;
  static const double arenaHeight = 540;
  static const double groundY = 460;
  static const double minX = 70;
  static const double maxX = 890;

  // --- Tuning -------------------------------------------------------
  static const int _introFrames = 75;
  static const int _roundEndFrames = 140;
  static const int _knockdownFrames = 60;
  static const double _gravity = 0.75;
  static const double _blockProximity = 260;
  static const double _superRange = 300;
  static const double _bodySeparation = 56;

  final List<GameEvent> _events = <GameEvent>[];
  final List<int> _stunDuration = <int>[0, 0];
  final List<int> _invulnFrames = <int>[0, 0];
  final Random _rng = Random(7);
  int _bannerFrames = 0;

  /// Fighter by index: 0 => p1, 1 => p2.
  FighterEntity fighter(int i) => i == 0 ? p1 : p2;

  /// Returns and clears the events queued since the last drain.
  List<GameEvent> drainEvents() {
    final List<GameEvent> out = List<GameEvent>.of(_events);
    _events.clear();
    return out;
  }

  void _emit(GameEventType type, int playerIndex) =>
      _events.add(GameEvent(type, playerIndex));

  // --- Main tick ----------------------------------------------------

  void update(InputState in1, InputState in2) {
    if (paused) return;
    frame++;

    if (hitStopFrames > 0) {
      hitStopFrames--;
      _updateParticles();
      _decayShake();
      _storePrev(in1, in2);
      return;
    }

    _decayShake();
    if (_bannerFrames > 0) {
      _bannerFrames--;
      if (_bannerFrames == 0 && phase == MatchPhase.fight) {
        bannerText = '';
      }
    }

    switch (phase) {
      case MatchPhase.intro:
        phaseFrames++;
        _physics(p1, 0);
        _physics(p2, 1);
        _updateParticles();
        if (phaseFrames >= _introFrames) {
          phase = MatchPhase.fight;
          phaseFrames = 0;
          bannerText = 'FIGHT!';
          _bannerFrames = 35;
          _emit(GameEventType.fight, 0);
        }
        break;
      case MatchPhase.roundEnd:
        phaseFrames++;
        _celebrateWinner();
        _physics(p1, 0);
        _physics(p2, 1);
        _pushApart();
        _updateParticles();
        if (phaseFrames >= _roundEndFrames) _advanceAfterRound();
        break;
      case MatchPhase.matchEnd:
        phaseFrames++;
        _celebrateWinner();
        _physics(p1, 0);
        _physics(p2, 1);
        _updateParticles();
        break;
      case MatchPhase.fight:
        _updateFight(in1, in2);
        break;
    }

    _storePrev(in1, in2);
  }

  void _updateFight(InputState in1, InputState in2) {
    phaseFrames++;
    for (int i = 0; i < 2; i++) {
      if (_invulnFrames[i] > 0) _invulnFrames[i]--;
    }

    _processFighter(0, in1);
    _processFighter(1, in2);

    _physics(p1, 0);
    _physics(p2, 1);
    _pushApart();

    _checkMelee(0);
    if (phase == MatchPhase.fight) _checkMelee(1);
    if (phase == MatchPhase.fight) _updateProjectiles();

    _updateComboTimers();
    _updateParticles();

    if (phase == MatchPhase.fight && !training) {
      timeLeft -= 1 / 60;
      if (timeLeft <= 0) {
        timeLeft = 0;
        _timeout();
      }
    }
  }

  void _storePrev(InputState in1, InputState in2) {
    p1.prevInput = in1.copy();
    p2.prevInput = in2.copy();
  }

  void _decayShake() {
    shake *= 0.85;
    if (shake < 0.1) shake = 0;
  }

  // --- Per-fighter state machine ------------------------------------

  double _walkSpeed(FighterDef def) => 2.2 + def.stats.speed * 0.28;

  bool _isAttacking(FighterEntity f) =>
      f.state == FighterState.punch ||
      f.state == FighterState.kick ||
      f.state == FighterState.grab ||
      f.state == FighterState.special ||
      f.state == FighterState.superMove;

  void _processFighter(int i, InputState input) {
    final FighterEntity f = fighter(i);
    final FighterEntity opp = fighter(1 - i);

    switch (f.state) {
      case FighterState.ko:
      case FighterState.win:
        f.stateFrames++;
        f.blocking = false;
        return;
      case FighterState.hitstun:
      case FighterState.blockstun:
      case FighterState.knockdown:
        f.stateFrames++;
        f.blocking = f.state == FighterState.blockstun;
        if (f.state == FighterState.blockstun) {
          f.crouching = input.down;
        } else {
          f.crouching = false;
        }
        final int duration = f.state == FighterState.knockdown
            ? _knockdownFrames
            : _stunDuration[i];
        if (f.stateFrames >= duration && f.onGround) {
          if (f.state == FighterState.knockdown) {
            _invulnFrames[i] = 15; // brief get-up protection
          }
          f.state = FighterState.idle;
          f.stateFrames = 0;
          f.blocking = false;
          f.crouching = false;
        }
        return;
      case FighterState.punch:
      case FighterState.kick:
      case FighterState.grab:
      case FighterState.special:
      case FighterState.superMove:
        f.stateFrames++;
        f.blocking = false;
        f.crouching = false;
        final MoveKind? kind = f.currentMove;
        if (kind != null) {
          final MoveDef move = moveFor(f.def, kind);
          if (kind == MoveKind.specialRush &&
              f.stateFrames < move.startup + move.active) {
            f.vx = f.facing * 6.2; // advancing strike
          }
          if (f.stateFrames >= move.totalFrames) {
            f.currentMove = null;
            f.hasHitThisMove = false;
            f.state = f.onGround ? FighterState.idle : FighterState.jump;
            f.stateFrames = 0;
          }
        }
        return;
      case FighterState.idle:
      case FighterState.walk:
      case FighterState.crouch:
      case FighterState.jump:
      case FighterState.block:
        break; // actionable — handled below
    }

    // Actionable states.
    if (!f.onGround) {
      // Air control + air punch/kick (no specials/grab/super in air).
      f.blocking = false;
      f.crouching = false;
      final double airSpeed = _walkSpeed(f.def) * 0.9;
      if (input.left) f.vx = -airSpeed;
      if (input.right) f.vx = airSpeed;
      if (input.punch && !f.prevInput.punch) {
        _startMove(i, MoveKind.punch);
      } else if (input.kick && !f.prevInput.kick) {
        _startMove(i, MoveKind.kick);
      }
      return;
    }

    // Auto-face the opponent while standing/walking.
    if ((f.state == FighterState.idle || f.state == FighterState.walk) &&
        opp.isAlive &&
        opp.x != f.x) {
      f.facing = opp.x > f.x ? 1 : -1;
    }

    final bool holdingToward =
        f.facing == 1 ? input.right : input.left;
    final bool holdingAway = f.facing == 1 ? input.left : input.right;
    final double dist = (opp.x - f.x).abs();

    // Proximity blocking: holding away blocks only under threat.
    bool threat = dist <= _blockProximity || _isAttacking(opp);
    if (!threat) {
      for (final Projectile p in projectiles) {
        if (p.ownerIndex == 1 - i &&
            !p.dead &&
            (p.x - f.x).abs() <= 280 &&
            (f.x - p.x) * p.vx > 0) {
          threat = true;
          break;
        }
      }
    }
    f.blocking = holdingAway && threat;
    f.crouching = input.down;

    // Jump (pressed edge).
    if (input.up && !f.prevInput.up) {
      f.vy = -(12.8 + f.def.stats.speed * 0.15);
      f.onGround = false;
      f.state = FighterState.jump;
      f.stateFrames = 0;
      final double speed = _walkSpeed(f.def) * 0.95;
      f.vx = input.left ? -speed : (input.right ? speed : 0);
      f.blocking = false;
      f.crouching = false;
      _emit(GameEventType.jump, i);
      return;
    }

    // Attacks (pressed edges), super > grab > punch/kick.
    if (input.superBtn && !f.prevInput.superBtn && f.meter >= 100) {
      _startMove(i, MoveKind.superMove);
      return;
    }
    if (input.grab && !f.prevInput.grab) {
      _startMove(i, MoveKind.grab);
      return;
    }
    if (input.punch && !f.prevInput.punch) {
      if (holdingToward && !_hasActiveProjectile(i)) {
        _startMove(i, MoveKind.specialProjectile);
      } else {
        _startMove(i, MoveKind.punch);
      }
      return;
    }
    if (input.kick && !f.prevInput.kick) {
      if (input.down) {
        _startMove(i, MoveKind.sweep);
      } else if (holdingToward) {
        _startMove(i, MoveKind.specialRush);
      } else {
        _startMove(i, MoveKind.kick);
      }
      return;
    }

    // Movement / stance.
    if (f.blocking) {
      f.state = FighterState.block;
      f.vx = 0;
    } else if (f.crouching) {
      f.state = FighterState.crouch;
      f.vx = 0;
    } else if (input.left || input.right) {
      f.state = FighterState.walk;
      f.vx = (input.right ? 1 : -1) * _walkSpeed(f.def);
    } else {
      f.state = FighterState.idle;
      f.vx = 0;
    }
  }

  bool _hasActiveProjectile(int ownerIndex) =>
      projectiles.any((Projectile p) => p.ownerIndex == ownerIndex && !p.dead);

  void _startMove(int i, MoveKind kind) {
    final FighterEntity f = fighter(i);
    f.currentMove = kind;
    f.hasHitThisMove = false;
    f.stateFrames = 0;
    f.blocking = false;
    f.crouching = false;
    if (f.onGround && kind != MoveKind.specialRush) f.vx = 0;
    if (kind == MoveKind.specialRush) f.vx = f.facing * 6.2;

    switch (kind) {
      case MoveKind.punch:
        f.state = FighterState.punch;
        _emit(GameEventType.whiff, i);
        break;
      case MoveKind.kick:
      case MoveKind.sweep:
        f.state = FighterState.kick;
        _emit(GameEventType.whiff, i);
        break;
      case MoveKind.grab:
        f.state = FighterState.grab;
        _emit(GameEventType.grab, i);
        break;
      case MoveKind.specialRush:
      case MoveKind.specialProjectile:
        f.state = FighterState.special;
        if (kind == MoveKind.specialRush) _emit(GameEventType.whiff, i);
        break;
      case MoveKind.superMove:
        f.state = FighterState.superMove;
        f.meter = 0; // consumed even if it whiffs
        hitStopFrames = 16;
        shake = max(shake, 8);
        _emit(GameEventType.superCharge, i);
        _emit(GameEventType.superBlast, i);
        _burst(f.x, f.y - 80, f.def.accentColor, 18,
            ParticleKind.aura, 3.5, 7);
        _burst(f.x, f.y - 80, f.def.projectileColor, 1,
            ParticleKind.ring, 0.5, 60);
        break;
    }
  }

  // --- Physics --------------------------------------------------------

  void _physics(FighterEntity f, int i) {
    if (!f.onGround) {
      f.vy += _gravity;
      f.x += f.vx;
      f.y += f.vy;
      if (f.y >= groundY) {
        final double fallSpeed = f.vy;
        f.y = groundY;
        f.vy = 0;
        f.onGround = true;
        if (fallSpeed > 4) {
          _emit(GameEventType.land, i);
          _burst(f.x, groundY - 4, 0xFFBCAAA4, 6, ParticleKind.dust, 2, 5);
        }
        switch (f.state) {
          case FighterState.jump:
            f.state = FighterState.idle;
            f.stateFrames = 0;
            f.vx = 0;
            break;
          case FighterState.punch:
          case FighterState.kick:
          case FighterState.grab:
          case FighterState.special:
          case FighterState.superMove:
            // Landing cancels an air attack.
            f.state = FighterState.idle;
            f.stateFrames = 0;
            f.currentMove = null;
            f.hasHitThisMove = false;
            f.vx = 0;
            break;
          case FighterState.hitstun:
            // Juggled fighters crash into a knockdown.
            f.state = FighterState.knockdown;
            f.stateFrames = 0;
            break;
          default:
            break; // knockdown / ko / win keep their state
        }
      }
    } else {
      f.x += f.vx;
      final bool sliding = f.busy ||
          f.state == FighterState.block ||
          f.state == FighterState.crouch ||
          f.state == FighterState.win;
      if (sliding) {
        f.vx *= 0.78;
        if (f.vx.abs() < 0.05) f.vx = 0;
      }
    }
    f.x = f.x.clamp(minX, maxX).toDouble();
  }

  void _pushApart() {
    if (p1.state == FighterState.knockdown ||
        p1.state == FighterState.ko ||
        p2.state == FighterState.knockdown ||
        p2.state == FighterState.ko) {
      return;
    }
    final bool verticalOverlap =
        p1.hurtTop < p2.hurtBottom && p2.hurtTop < p1.hurtBottom;
    if (!verticalOverlap) return;
    double dx = p2.x - p1.x;
    if (dx.abs() >= _bodySeparation) return;
    final double dir = dx >= 0 ? 1 : -1;
    final double overlap = _bodySeparation - dx.abs();
    p1.x -= dir * overlap / 2;
    p2.x += dir * overlap / 2;
    p1.x = p1.x.clamp(minX, maxX).toDouble();
    p2.x = p2.x.clamp(minX, maxX).toDouble();
    // If one fighter is pinned at a wall, the other takes the rest.
    dx = p2.x - p1.x;
    final double remaining = _bodySeparation - dx.abs();
    if (remaining > 0) {
      if (p1.x <= minX || p1.x >= maxX) {
        p2.x = (p2.x + dir * remaining).clamp(minX, maxX).toDouble();
      } else if (p2.x <= minX || p2.x >= maxX) {
        p1.x = (p1.x - dir * remaining).clamp(minX, maxX).toDouble();
      }
    }
  }

  // --- Hit detection --------------------------------------------------

  void _checkMelee(int i) {
    final FighterEntity f = fighter(i);
    final FighterEntity opp = fighter(1 - i);
    final MoveKind? kind = f.currentMove;
    if (kind == null || f.hasHitThisMove || !_isAttacking(f)) return;
    final MoveDef move = moveFor(f.def, kind);
    if (f.stateFrames < move.startup ||
        f.stateFrames >= move.startup + move.active) {
      return;
    }

    if (kind == MoveKind.specialProjectile) {
      // Spawn exactly once, on the first active frame.
      f.hasHitThisMove = true;
      projectiles.add(Projectile(
        x: f.x + f.facing * 46,
        y: f.y - 105,
        vx: f.facing * (6.5 + f.def.stats.speed * 0.25),
        ownerIndex: i,
        damage: move.damage,
        color: f.def.projectileColor,
        lifeFrames: 110,
      ));
      _emit(GameEventType.projectile, i);
      _burst(f.x + f.facing * 46, f.y - 105, f.def.projectileColor, 5,
          ParticleKind.aura, 2, 5);
      return;
    }

    if (_invulnFrames[1 - i] > 0 ||
        opp.state == FighterState.knockdown ||
        opp.state == FighterState.ko ||
        opp.state == FighterState.win) {
      return;
    }
    final double dx = opp.x - f.x;
    if (dx * f.facing < -10) return; // opponent is behind
    final double reachLimit =
        kind == MoveKind.superMove ? _superRange : move.range + 32;
    if (dx.abs() > reachLimit) return;
    final double hitY = f.y - move.hitHeight;
    if (hitY < opp.hurtTop - 12 || hitY > opp.hurtBottom + 12) return;

    f.hasHitThisMove = true;
    _applyHit(i, move);
  }

  void _updateProjectiles() {
    for (final Projectile p in projectiles) {
      if (p.dead) continue;
      p.x += p.vx;
      p.lifeFrames--;
      if (p.lifeFrames <= 0 || p.x < 20 || p.x > arenaWidth - 20) {
        p.dead = true;
      }
    }
    // Projectile vs projectile: they cancel each other out.
    for (int a = 0; a < projectiles.length; a++) {
      for (int b = a + 1; b < projectiles.length; b++) {
        final Projectile pa = projectiles[a];
        final Projectile pb = projectiles[b];
        if (pa.dead || pb.dead || pa.ownerIndex == pb.ownerIndex) continue;
        if ((pa.x - pb.x).abs() < 24 && (pa.y - pb.y).abs() < 30) {
          pa.dead = true;
          pb.dead = true;
          _burst((pa.x + pb.x) / 2, pa.y, 0xFFFFFFFF, 10,
              ParticleKind.spark, 3, 5);
        }
      }
    }
    for (final Projectile p in projectiles) {
      if (p.dead || phase != MatchPhase.fight) continue;
      final FighterEntity def = fighter(1 - p.ownerIndex);
      if (_invulnFrames[1 - p.ownerIndex] > 0 ||
          def.state == FighterState.knockdown ||
          def.state == FighterState.ko ||
          def.state == FighterState.win) {
        continue; // passes over a downed fighter
      }
      if (p.x >= def.hurtLeft - 14 &&
          p.x <= def.hurtRight + 14 &&
          p.y >= def.hurtTop - 6 &&
          p.y <= def.hurtBottom) {
        p.dead = true;
        final MoveDef move =
            moveFor(fighter(p.ownerIndex).def, MoveKind.specialProjectile);
        _applyHit(p.ownerIndex, move);
      }
    }
    projectiles.removeWhere((Projectile p) => p.dead);
  }

  void _applyHit(int attackerIndex, MoveDef move) {
    final FighterEntity atk = fighter(attackerIndex);
    final FighterEntity def = fighter(1 - attackerIndex);
    final int defIndex = 1 - attackerIndex;
    final MoveKind kind = move.kind;

    final bool facingAttacker =
        (atk.x - def.x) == 0 || ((atk.x - def.x) > 0) == (def.facing > 0);
    final bool canBlock = kind != MoveKind.grab &&
        def.blocking &&
        def.onGround &&
        facingAttacker &&
        (kind != MoveKind.sweep || def.crouching);

    if (canBlock) {
      final double chip = move.damage * move.chipRatio;
      // Chip damage can never KO — it leaves the defender at 1 HP.
      def.health = max(1.0, def.health - chip);
      def.state = FighterState.blockstun;
      def.stateFrames = 0;
      _stunDuration[defIndex] = move.blockstun;
      def.currentMove = null;
      def.hasHitThisMove = false;
      def.x = (def.x + atk.facing * move.knockback * 0.4)
          .clamp(minX, maxX)
          .toDouble();
      def.vx = atk.facing * move.knockback * 0.55;
      atk.x = (atk.x - atk.facing * 2).clamp(minX, maxX).toDouble();
      atk.meter = min(100, atk.meter + move.meterGain * 0.5);
      def.meter = min(100, def.meter + 4);
      atk.comboHits = 0;
      atk.comboDamage = 0;
      atk.comboTimer = 0;
      _emit(GameEventType.block, defIndex);
      _burst(def.x - def.facing * 30, def.y - 95, 0xFF4FC3F7, 7,
          ParticleKind.shield, 2.5, 6);
      if (kind == MoveKind.superMove) shake = max(shake, 6);
      return;
    }

    // Clean hit, with combo damage scaling.
    final bool wasCombo =
        def.state == FighterState.hitstun && atk.comboHits > 0;
    if (!wasCombo) {
      atk.comboHits = 0;
      atk.comboDamage = 0;
    }
    final double scale = max(0.35, 1 - 0.08 * atk.comboHits);
    final double damage = move.damage * scale;

    def.health -= damage;
    if (infiniteHealth && def.health < 1) def.health = 1;
    atk.totalDamageDealt += damage;
    atk.comboHits++;
    atk.comboDamage += damage;
    atk.comboTimer = 30;
    if (atk.comboHits > atk.maxCombo) atk.maxCombo = atk.comboHits;
    atk.meter = min(100, atk.meter + move.meterGain);
    def.meter = min(100, def.meter + 4 + damage * 0.04);

    switch (kind) {
      case MoveKind.punch:
      case MoveKind.specialProjectile:
        _emit(GameEventType.punchHit, attackerIndex);
        break;
      case MoveKind.kick:
      case MoveKind.sweep:
      case MoveKind.specialRush:
        _emit(GameEventType.kickHit, attackerIndex);
        break;
      case MoveKind.grab:
        _emit(GameEventType.throwHit, attackerIndex);
        break;
      case MoveKind.superMove:
        break; // superBlast already emitted on activation
    }
    _emit(GameEventType.hurt, defIndex);

    final int sparkCount = kind == MoveKind.superMove
        ? 26
        : (damage >= 90 ? 14 : 9);
    _burst(def.x, def.y - move.hitHeight, 0xFFFFD54F, sparkCount,
        ParticleKind.spark, 4, 5);
    if (kind == MoveKind.grab || kind == MoveKind.superMove) {
      _burst(def.x, def.y - 110, 0xFFFFF176, 8, ParticleKind.star, 3, 6);
    }
    if (kind == MoveKind.superMove) {
      shake = max(shake, 12);
    } else if (damage >= 90) {
      shake = max(shake, 5);
    }

    def.currentMove = null;
    def.hasHitThisMove = false;
    def.blocking = false;
    def.crouching = false;

    if (def.health <= 0) {
      def.health = 0;
      def.state = FighterState.ko;
      def.stateFrames = 0;
      def.vy = -6.5;
      def.vx = atk.facing * 5;
      def.onGround = false;
      _endRound(attackerIndex, ko: true);
      return;
    }

    if (move.knockdown) {
      if (kind == MoveKind.grab) {
        // Throw the defender to the attacker's front, then launch.
        def.x = (atk.x + atk.facing * 72).clamp(minX, maxX).toDouble();
        def.vy = -8;
        def.vx = atk.facing * 7;
      } else if (kind == MoveKind.superMove) {
        def.vy = -7;
        def.vx = atk.facing * move.knockback * 0.7;
      } else {
        // Sweep: low pop, falls flat.
        def.vy = -3.5;
        def.vx = atk.facing * move.knockback * 0.6;
      }
      def.onGround = false;
      def.state = FighterState.knockdown;
      def.stateFrames = 0;
    } else {
      def.state = FighterState.hitstun;
      def.stateFrames = 0;
      _stunDuration[defIndex] = move.hitstun;
      def.x = (def.x + atk.facing * move.knockback * 0.35)
          .clamp(minX, maxX)
          .toDouble();
      def.vx = atk.facing * move.knockback * 0.45;
      if (!def.onGround) def.vy = min(def.vy, -3.0); // juggle pop
    }
  }

  void _updateComboTimers() {
    for (int i = 0; i < 2; i++) {
      final FighterEntity atk = fighter(i);
      final FighterEntity def = fighter(1 - i);
      if (atk.comboHits > 0 && def.state != FighterState.hitstun) {
        atk.comboTimer--;
        if (atk.comboTimer <= 0) {
          atk.comboHits = 0;
          atk.comboDamage = 0;
          atk.comboTimer = 0;
        }
      }
    }
  }

  // --- Round flow -----------------------------------------------------

  void _timeout() {
    final double f1 = p1.health / p1.maxHealth;
    final double f2 = p2.health / p2.maxHealth;
    if (f1 == f2) {
      _endRound(2, draw: true);
    } else {
      _endRound(f1 > f2 ? 0 : 1);
    }
  }

  void _endRound(int winner, {bool ko = false, bool draw = false}) {
    phase = MatchPhase.roundEnd;
    phaseFrames = 0;
    roundWinnerIndex = winner;
    winnerIndex = winner;
    bannerText = ko ? 'K.O.!' : (draw ? 'DRAW!' : 'TIME UP!');
    _bannerFrames = 0;
    projectiles.clear();

    if (winner == 0 || winner == 1) {
      if (!training) {
        if (winner == 0) {
          p1RoundWins++;
        } else {
          p2RoundWins++;
        }
      }
      final FighterEntity loser = fighter(1 - winner);
      if (ko) {
        _emit(GameEventType.ko, winner);
        shake = max(shake, 12);
        hitStopFrames = max(hitStopFrames, 8);
        _burst(loser.x, loser.y - 80, fighter(winner).def.accentColor, 1,
            ParticleKind.ring, 1, 90);
        _burst(loser.x, loser.y - 80, 0xFFFFF176, 16, ParticleKind.star,
            4.5, 7);
      }
      _emit(GameEventType.cheer, winner);
      // Freeze the action: winner celebrates, loser stands down.
      final FighterEntity w = fighter(winner);
      w.currentMove = null;
      if (w.isAlive && w.onGround) {
        w.state = FighterState.win;
        w.stateFrames = 0;
        w.vx = 0;
      }
      if (loser.isAlive && loser.state != FighterState.ko) {
        loser.currentMove = null;
        if (loser.onGround) {
          loser.state = FighterState.idle;
          loser.stateFrames = 0;
          loser.vx = 0;
        }
      }
    } else {
      _emit(GameEventType.cheer, 0);
      for (final FighterEntity f in <FighterEntity>[p1, p2]) {
        f.currentMove = null;
        if (f.isAlive && f.onGround) {
          f.state = FighterState.idle;
          f.stateFrames = 0;
          f.vx = 0;
        }
      }
    }
  }

  void _celebrateWinner() {
    if (winnerIndex != 0 && winnerIndex != 1) return;
    final FighterEntity w = fighter(winnerIndex);
    if (w.isAlive &&
        w.onGround &&
        (w.state == FighterState.idle || w.state == FighterState.walk)) {
      w.state = FighterState.win;
      w.stateFrames = 0;
      w.vx = 0;
    }
  }

  void _advanceAfterRound() {
    if (!training && (p1RoundWins >= 2 || p2RoundWins >= 2)) {
      phase = MatchPhase.matchEnd;
      phaseFrames = 0;
      winnerIndex = p1RoundWins >= 2 ? 0 : 1;
      bannerText = '${fighter(winnerIndex).def.name} WINS!';
      _bannerFrames = 0;
      final FighterEntity w = fighter(winnerIndex);
      if (w.isAlive && w.onGround) {
        w.state = FighterState.win;
        w.stateFrames = 0;
        w.currentMove = null;
      }
      _emit(GameEventType.cheer, winnerIndex);
      return;
    }

    // Next round (a draw replays the same round number, no points).
    if (roundWinnerIndex != 2) roundNumber++;
    p1.resetForRound(300, 1);
    p2.resetForRound(660, -1);
    projectiles.clear();
    particles.clear();
    _stunDuration[0] = 0;
    _stunDuration[1] = 0;
    _invulnFrames[0] = 0;
    _invulnFrames[1] = 0;
    timeLeft = roundSeconds.toDouble();
    phase = MatchPhase.intro;
    phaseFrames = 0;
    bannerText = 'ROUND $roundNumber';
    _bannerFrames = 0;
    winnerIndex = -1;
    roundWinnerIndex = -1;
    shake = 0;
    hitStopFrames = 0;
    _emit(GameEventType.roundStart, 0);
  }

  // --- Particles ------------------------------------------------------

  void _burst(double x, double y, int color, int count, ParticleKind kind,
      double speed, double size) {
    for (int n = 0; n < count; n++) {
      final double angle = _rng.nextDouble() * 2 * pi;
      final double v = speed * (0.35 + _rng.nextDouble() * 0.85);
      final int life = 16 + _rng.nextInt(20);
      particles.add(GameParticle(
        x: x,
        y: y,
        vx: cos(angle) * v,
        vy: sin(angle) * v - (kind == ParticleKind.dust ? 0.6 : 0),
        life: life,
        maxLife: life,
        color: color,
        size: size * (0.6 + _rng.nextDouble() * 0.8),
        kind: kind,
      ));
    }
    if (particles.length > 260) {
      particles.removeRange(0, particles.length - 260);
    }
  }

  void _updateParticles() {
    for (final GameParticle p in particles) {
      p.life--;
      p.x += p.vx;
      p.y += p.vy;
      if (p.kind == ParticleKind.spark || p.kind == ParticleKind.dust) {
        p.vy += 0.12;
      }
      p.vx *= 0.96;
      p.vy *= 0.98;
    }
    particles.removeWhere((GameParticle p) => p.life <= 0);
  }
}

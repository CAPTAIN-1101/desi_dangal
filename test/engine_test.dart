import 'dart:math';

import 'package:desi_dangal/data/fighters.dart';
import 'package:desi_dangal/data/stages.dart';
import 'package:desi_dangal/game/engine/engine.dart';
import 'package:flutter_test/flutter_test.dart';

MatchEngine makeEngine({int roundSeconds = 60, bool training = false}) {
  return MatchEngine(
    p1Def: fighterById('chaiwala'),
    p2Def: fighterById('pehelwan'),
    stage: stageById('capital-chowk'),
    roundSeconds: roundSeconds,
    training: training,
  );
}

void run(MatchEngine e, int frames, [InputState? in1, InputState? in2]) {
  for (int i = 0; i < frames; i++) {
    e.update(in1 ?? InputState(), in2 ?? InputState());
  }
}

void skipIntro(MatchEngine e) {
  int guard = 0;
  while (e.phase == MatchPhase.intro && guard++ < 300) {
    e.update(InputState(), InputState());
  }
  expect(e.phase, MatchPhase.fight);
}

void place(MatchEngine e, double x1, double x2) {
  e.p1.x = x1;
  e.p1.vx = 0;
  e.p1.facing = 1;
  e.p2.x = x2;
  e.p2.vx = 0;
  e.p2.facing = -1;
}

void main() {
  group('data', () {
    test('roster has 8 selectable fighters plus one boss', () {
      expect(kFighters.length, 9);
      expect(selectableFighters.length, 8);
      expect(selectableFighters.every((FighterDef f) => !f.isBoss), isTrue);
      expect(fighterById('bhai-sahab').isBoss, isTrue);
      expect(fighterById('dadi-ji').name, 'Dadi Ji');
    });

    test('stages: four defined, lookup and random pick work', () {
      expect(kStages.length, 4);
      expect(stageById('cricket-stadium').isNight, isTrue);
      expect(kStages.contains(randomStage(Random(1))), isTrue);
    });
  });

  group('blocking', () {
    test('blocked punch deals only chip damage, not full damage', () {
      // Blocked: p2 holds away (right, since p2 faces left).
      final MatchEngine blocked = makeEngine();
      skipIntro(blocked);
      place(blocked, 400, 480);
      final double beforeBlocked = blocked.p2.health;
      blocked.update(InputState(punch: true), InputState(right: true));
      run(blocked, 40, null, InputState(right: true));
      final double chip = beforeBlocked - blocked.p2.health;
      expect(chip, greaterThan(0));
      expect(chip, lessThan(15));

      // Unblocked: same punch lands clean for much more.
      final MatchEngine clean = makeEngine();
      skipIntro(clean);
      place(clean, 400, 480);
      final double beforeClean = clean.p2.health;
      clean.update(InputState(punch: true), InputState());
      run(clean, 40);
      final double full = beforeClean - clean.p2.health;
      expect(full, greaterThan(40));
      expect(chip, lessThan(full * 0.25));
    });

    test('chip damage cannot KO — defender survives at 1 HP', () {
      final MatchEngine e = makeEngine();
      skipIntro(e);
      place(e, 400, 480);
      e.p2.health = 2;
      e.update(InputState(punch: true), InputState(right: true));
      run(e, 40, null, InputState(right: true));
      expect(e.p2.health, 1);
      expect(e.p2.isAlive, isTrue);
      expect(e.phase, MatchPhase.fight);
    });
  });

  test('combo scaling: second hit in a combo deals less than the first',
      () {
    final MatchEngine e = makeEngine();
    skipIntro(e);
    place(e, 400, 475);

    final List<double> drops = <double>[];
    int comboAtSecondHit = 0;
    int punchesThrown = 0;
    double lastHealth = e.p2.health;
    for (int frame = 0; frame < 300 && drops.length < 2; frame++) {
      if (!e.p1.busy && punchesThrown < 2) {
        e.update(InputState(punch: true), InputState());
        punchesThrown++;
      } else {
        e.update(InputState(), InputState());
      }
      if (e.p2.health < lastHealth) {
        drops.add(lastHealth - e.p2.health);
        lastHealth = e.p2.health;
        if (drops.length == 2) comboAtSecondHit = e.p1.comboHits;
      }
    }
    expect(drops.length, 2);
    expect(drops[1], lessThan(drops[0]));
    expect(comboAtSecondHit, 2);
    expect(e.p1.maxCombo, greaterThanOrEqualTo(2));
  });

  test('meter gain on hit, and super requires a full meter', () {
    final MatchEngine e = makeEngine();
    skipIntro(e);
    place(e, 400, 480);

    // Landing a punch builds meter for both fighters.
    e.update(InputState(punch: true), InputState());
    run(e, 40);
    expect(e.p1.meter, greaterThan(0));
    expect(e.p2.meter, greaterThan(0));

    // Half meter: super does not come out, meter is kept.
    place(e, 400, 600);
    e.p1.meter = 50;
    final double hpBefore = e.p2.health;
    bool sawSuper = false;
    e.update(InputState(superBtn: true), InputState());
    for (int i = 0; i < 40; i++) {
      e.update(InputState(), InputState());
      if (e.p1.state == FighterState.superMove) sawSuper = true;
    }
    expect(sawSuper, isFalse);
    expect(e.p1.meter, 50);
    expect(e.p2.health, hpBefore);

    // Full meter at 200px: super connects for big damage, meter spent.
    e.p1.meter = 100;
    e.update(InputState(superBtn: true), InputState());
    run(e, 90);
    expect(e.p1.meter, 0);
    expect(hpBefore - e.p2.health, greaterThan(180));
  });

  test('grab is unblockable in range and whiffs out of range', () {
    final MatchEngine close = makeEngine();
    skipIntro(close);
    place(close, 400, 470);
    final double before = close.p2.health;
    bool sawKnockdown = false;
    // p2 holds away (blocking) the whole time — grab still lands.
    close.update(InputState(grab: true), InputState(right: true));
    for (int i = 0; i < 50; i++) {
      close.update(InputState(), InputState(right: true));
      if (close.p2.state == FighterState.knockdown) sawKnockdown = true;
    }
    expect(before - close.p2.health, greaterThan(80));
    expect(sawKnockdown, isTrue);

    final MatchEngine far = makeEngine();
    skipIntro(far);
    place(far, 400, 650);
    final double farBefore = far.p2.health;
    far.update(InputState(grab: true), InputState());
    run(far, 60);
    expect(far.p2.health, farBefore);
  });

  test('best of 3: two round wins take the match', () {
    final MatchEngine e = makeEngine();
    skipIntro(e);

    void koP2() {
      place(e, 400, 475);
      e.p2.health = 10;
      e.update(InputState(punch: true), InputState());
      int guard = 0;
      while (e.phase == MatchPhase.fight && guard++ < 200) {
        e.update(InputState(), InputState());
      }
      expect(e.phase, MatchPhase.roundEnd);
      expect(e.roundWinnerIndex, 0);
    }

    koP2();
    expect(e.p1RoundWins, 1);

    // Round 2 starts fresh: full health, meter reset to 50.
    int guard = 0;
    while (e.phase != MatchPhase.fight && guard++ < 500) {
      e.update(InputState(), InputState());
    }
    expect(e.phase, MatchPhase.fight);
    expect(e.roundNumber, 2);
    expect(e.p2.health, e.p2.maxHealth);
    expect(e.p1.meter, 50);

    koP2();
    expect(e.p1RoundWins, 2);
    guard = 0;
    while (e.phase != MatchPhase.matchEnd && guard++ < 500) {
      e.update(InputState(), InputState());
    }
    expect(e.phase, MatchPhase.matchEnd);
    expect(e.winnerIndex, 0);
  });

  test('timeout: higher health fraction wins the round', () {
    final MatchEngine e = makeEngine(roundSeconds: 1);
    skipIntro(e);
    e.p1.health = e.p1.maxHealth * 0.8;
    e.p2.health = e.p2.maxHealth * 0.5;
    run(e, 90);
    expect(e.phase, MatchPhase.roundEnd);
    expect(e.roundWinnerIndex, 0);
    expect(e.p1RoundWins, 1);
    expect(e.bannerText, 'TIME UP!');
  });

  test('timeout draw replays the round with no points', () {
    final MatchEngine e = makeEngine(roundSeconds: 1);
    skipIntro(e);
    e.p1.health = e.p1.maxHealth * 0.5;
    e.p2.health = e.p2.maxHealth * 0.5;
    run(e, 90);
    expect(e.phase, MatchPhase.roundEnd);
    expect(e.roundWinnerIndex, 2);
    expect(e.p1RoundWins, 0);
    expect(e.p2RoundWins, 0);
    int guard = 0;
    while (e.phase != MatchPhase.fight && guard++ < 500) {
      e.update(InputState(), InputState());
    }
    expect(e.roundNumber, 1); // replayed, not advanced
  });

  test('projectile spawns, travels, and hits', () {
    final MatchEngine e = makeEngine();
    skipIntro(e);
    place(e, 250, 700);
    final double hpBefore = e.p2.health;

    // Forward + punch = projectile special.
    e.update(InputState(right: true, punch: true), InputState());
    int guard = 0;
    while (e.projectiles.isEmpty && guard++ < 60) {
      e.update(InputState(), InputState());
    }
    expect(e.projectiles.length, 1);
    expect(e.projectiles.first.ownerIndex, 0);
    final double x1 = e.projectiles.first.x;
    run(e, 5);
    expect(e.projectiles.first.x, greaterThan(x1)); // travelling right

    guard = 0;
    while (e.p2.health == hpBefore && guard++ < 150) {
      e.update(InputState(), InputState());
    }
    expect(e.p2.health, lessThan(hpBefore));
  });

  group('AI', () {
    test('hard AI moves toward a distant opponent', () {
      final MatchEngine e = makeEngine();
      skipIntro(e);
      place(e, 200, 760); // AI is p2, opponent far to the left
      final AiController ai =
          AiController(difficulty: Difficulty.hard, seed: 42);
      bool movedToward = false;
      for (int i = 0; i < 90; i++) {
        final InputState input = ai.decide(e, 1);
        if (input.left) movedToward = true;
        expect(input.left && input.right, isFalse);
      }
      expect(movedToward, isTrue);
    });

    test('easy AI returns valid inputs and reset works', () {
      final MatchEngine e = makeEngine();
      skipIntro(e);
      place(e, 400, 520);
      final AiController ai =
          AiController(difficulty: Difficulty.easy, seed: 3);
      for (int i = 0; i < 120; i++) {
        final InputState input = ai.decide(e, 1);
        expect(input.left && input.right, isFalse);
        expect(input.up && input.down, isFalse);
        e.update(InputState(), input);
      }
      ai.reset();
      final InputState afterReset = ai.decide(e, 1);
      expect(afterReset.left && afterReset.right, isFalse);
    });
  });
}

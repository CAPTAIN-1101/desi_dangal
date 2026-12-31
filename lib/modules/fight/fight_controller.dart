import "dart:async";
import "dart:math";

import "package:desi_dangal/app/routes/app_routes.dart";
import "package:desi_dangal/data/fighters.dart";
import "package:desi_dangal/data/stages.dart";
import "package:desi_dangal/game/audio/audio_service.dart";
import "package:desi_dangal/game/engine/engine.dart";
import "package:desi_dangal/modules/fight/frame_rate_monitor.dart";
import "package:desi_dangal/shared/models/graphics_quality.dart";
import "package:desi_dangal/shared/models/match_config.dart";
import "package:desi_dangal/shared/services/fight_orientation.dart";
import "package:desi_dangal/shared/services/storage_service.dart";
import "package:flutter/scheduler.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:get/get.dart";

/// Runs one match: fixed-step (60 Hz) engine updates from a [Ticker],
/// keyboard + touch input, CPU/dummy opponents, HUD state and match flow.
///
/// Controls
/// --------
/// P1: A/D move, W jump, S crouch, J punch, K kick, I grab, L or Space super.
/// P2: Arrow keys move/jump/crouch, , punch, . kick, / grab,
///     Right Shift or M super.
/// Esc or P pauses. Hold back (away from rival) to block.
class FightController extends GetxController with GetSingleTickerProviderStateMixin {
  StorageService get storage => Get.find<StorageService>();
  AudioService get _audio => Get.find<AudioService>();

  late final MatchConfig config;
  late MatchEngine engine;
  AiController? _ai;

  FighterDef get p1Def => fighterById(config.p1Id);
  FighterDef get p2Def => fighterById(config.p2Id);
  StageDef get stageDef => stageById(config.stageId);

  bool get isTraining => config.isTraining;
  bool get isLocal2p => config.isLocal2p;

  // ------------------------------------------------------------- HUD state
  final RxDouble p1Health = 1.0.obs;
  final RxDouble p2Health = 1.0.obs;
  final RxDouble p1Ghost = 1.0.obs;
  final RxDouble p2Ghost = 1.0.obs;
  final RxDouble p1Meter = 0.0.obs;
  final RxDouble p2Meter = 0.0.obs;
  final RxInt timerSeconds = 60.obs;
  final RxInt p1RoundWins = 0.obs;
  final RxInt p2RoundWins = 0.obs;
  final RxInt p1Combo = 0.obs;
  final RxInt p2Combo = 0.obs;
  final RxDouble p1ComboDamage = 0.0.obs;
  final RxDouble p2ComboDamage = 0.0.obs;
  final RxBool paused = false.obs;
  final RxString callout = "".obs;
  final RxInt calloutSide = 0.obs;
  final Rx<DummyMode> dummyMode = DummyMode.stand.obs;

  /// Drives the game canvas repaint (also passed as the painter's repaint).
  final ValueNotifier<int> frameNotifier = ValueNotifier<int>(0);

  final FocusNode focusNode = FocusNode(debugLabel: "fight-keyboard");

  Ticker? _ticker;

  /// Drops to Low graphics (once, remembered) if High runs too slowly here.
  final FrameRateMonitor _frameMonitor = FrameRateMonitor();
  Duration _lastElapsed = Duration.zero;
  double _accumulator = 0;
  static const double _stepSeconds = 1 / 60;

  final Set<LogicalKeyboardKey> _held = <LogicalKeyboardKey>{};

  // Touch state (player 1).
  final RxBool touchLeft = false.obs;
  final RxBool touchRight = false.obs;
  final RxBool touchUp = false.obs;
  final RxBool touchDown = false.obs;
  final RxBool touchPunch = false.obs;
  final RxBool touchKick = false.obs;
  final RxBool touchGrab = false.obs;
  final RxBool touchSuper = false.obs;

  double _prevP1Meter = 0;
  double _prevP2Meter = 0;
  bool _endHandled = false;
  bool _closed = false;

  @override
  void onInit() {
    super.onInit();
    final Object? args = Get.arguments;
    config = args is MatchConfig
        ? args
        : MatchConfig(
            mode: GameMode.versus,
            p1Id: selectableFighters.first.id,
            p2Id: selectableFighters[1].id,
            stageId: kStages.first.id,
            difficulty: storage.difficultyEnum,
          );
    dummyMode.value = config.trainingDummy;
    FightOrientation.enter();
    _createEngine();
    _audio.unlock();
    _audio.startMusic();
    _ticker = createTicker(_onTick)..start();
    // Pausing or restarting must not count as slow frames.
    ever<bool>(paused, (_) => _frameMonitor.reset());
  }

  @override
  void onClose() {
    _closed = true;
    FightOrientation.exit();
    _ticker?.dispose();
    focusNode.dispose();
    frameNotifier.dispose();
    super.onClose();
  }

  void _createEngine() {
    engine = MatchEngine(
      p1Def: p1Def,
      p2Def: p2Def,
      stage: stageDef,
      roundSeconds: 60,
      training: config.isTraining,
      infiniteHealth: config.infiniteHealth,
    );
    _ai = config.cpuControlsP2
        ? AiController(
            difficulty: config.difficulty,
            seed: DateTime.now().millisecondsSinceEpoch & 0x7fffffff,
            bossBoost: config.bossFight,
          )
        : null;
    _prevP1Meter = 0;
    _prevP2Meter = 0;
    _endHandled = false;
    _syncHud(snapGhost: true);
  }

  // -------------------------------------------------------------- main loop

  void _onTick(Duration elapsed) {
    if (_closed) return;
    final Duration delta = elapsed - _lastElapsed;
    final double dt = delta.inMicroseconds / 1000000.0;
    _lastElapsed = elapsed;
    if (paused.value) return;
    if (storage.graphicsQuality.value == GraphicsQuality.high && _frameMonitor.addFrame(delta)) {
      _switchToLowGraphics();
    }
    // Clamp huge gaps (tab switch) so the game never fast-forwards wildly.
    _accumulator += min(dt, 0.25);
    int steps = 0;
    while (_accumulator >= _stepSeconds && steps < 3) {
      _stepOnce();
      _accumulator -= _stepSeconds;
      steps++;
    }
    if (steps == 3) _accumulator = 0; // drop backlog: max 3 catch-up steps
    if (steps > 0) frameNotifier.value = engine.frame;
  }

  void _stepOnce() {
    final InputState p1 = _p1Input();
    final InputState p2 = _p2Input();
    engine.update(p1, p2);
    for (final GameEvent event in engine.drainEvents()) {
      _audio.handleEvent(event);
    }
    _detectSuperCallout();
    _syncHud();
    if (engine.phase == MatchPhase.matchEnd && !_endHandled) {
      _endHandled = true;
      _scheduleFinish();
    }
  }

  void _scheduleFinish() {
    // Let the KO moment breathe; if paused, keep waiting until resumed.
    Future<void>.delayed(const Duration(milliseconds: 1600), () {
      if (_closed) return;
      if (paused.value) {
        _scheduleFinish();
        return;
      }
      _finishMatch();
    });
  }

  void _syncHud({bool snapGhost = false}) {
    final double h1 = _fraction(engine.p1.health, engine.p1.maxHealth);
    final double h2 = _fraction(engine.p2.health, engine.p2.maxHealth);
    p1Health.value = h1;
    p2Health.value = h2;
    p1Ghost.value = _ghost(p1Ghost.value, h1, snapGhost);
    p2Ghost.value = _ghost(p2Ghost.value, h2, snapGhost);
    p1Meter.value = _meterFraction(engine.p1.meter.toDouble());
    p2Meter.value = _meterFraction(engine.p2.meter.toDouble());
    timerSeconds.value = max(0, engine.timeLeft.toDouble().ceil());
    p1RoundWins.value = engine.p1RoundWins;
    p2RoundWins.value = engine.p2RoundWins;
    p1Combo.value = engine.p1.comboHits;
    p2Combo.value = engine.p2.comboHits;
    p1ComboDamage.value = engine.p1.comboDamage.toDouble();
    p2ComboDamage.value = engine.p2.comboDamage.toDouble();
  }

  double _fraction(num value, num maxValue) {
    if (maxValue <= 0) return 0;
    return (value.toDouble() / maxValue.toDouble()).clamp(0.0, 1.0);
  }

  /// Meter may be stored 0-1 or 0-100; normalise either way.
  double _meterFraction(double meter) =>
      (meter > 1 ? meter / 100 : meter).clamp(0.0, 1.0);

  /// "Chip" ghost bar: drains slowly behind real health, snaps up on reset.
  double _ghost(double ghost, double health, bool snap) {
    if (snap || health >= ghost) return health;
    return max(health, ghost - 0.0025);
  }

  /// A super spends a full meter: flash that fighter's callout line.
  void _detectSuperCallout() {
    final double m1 = _meterFraction(engine.p1.meter.toDouble());
    final double m2 = _meterFraction(engine.p2.meter.toDouble());
    if (_prevP1Meter >= 0.99 && m1 < 0.5) {
      _showCallout(p1Def.moves.callout, 0, p1Def.id);
    }
    if (_prevP2Meter >= 0.99 && m2 < 0.5) {
      _showCallout(p2Def.moves.callout, 1, p2Def.id);
    }
    _prevP1Meter = m1;
    _prevP2Meter = m2;
  }

  void _showCallout(String text, int side, String fighterId) {
    callout.value = text;
    calloutSide.value = side;
    _audio.playVoice("callout_$fighterId");
    Future<void>.delayed(const Duration(milliseconds: 1600), () {
      if (!_closed && callout.value == text) callout.value = "";
    });
  }

  // ------------------------------------------------------------------ input

  InputState _p1Input() {
    final InputState input = InputState()
      ..left = _held.contains(LogicalKeyboardKey.keyA) || touchLeft.value
      ..right = _held.contains(LogicalKeyboardKey.keyD) || touchRight.value
      ..up = _held.contains(LogicalKeyboardKey.keyW) || touchUp.value
      ..down = _held.contains(LogicalKeyboardKey.keyS) || touchDown.value
      ..punch = _held.contains(LogicalKeyboardKey.keyJ) || touchPunch.value
      ..kick = _held.contains(LogicalKeyboardKey.keyK) || touchKick.value
      ..grab = _held.contains(LogicalKeyboardKey.keyI) || touchGrab.value
      ..superBtn = _held.contains(LogicalKeyboardKey.keyL) ||
          _held.contains(LogicalKeyboardKey.space) ||
          touchSuper.value;
    return input;
  }

  InputState _p2Input() {
    if (config.cpuControlsP2) {
      return _ai?.decide(engine, 1) ?? InputState();
    }
    if (config.isTraining) return _dummyInput();
    return InputState()
      ..left = _held.contains(LogicalKeyboardKey.arrowLeft)
      ..right = _held.contains(LogicalKeyboardKey.arrowRight)
      ..up = _held.contains(LogicalKeyboardKey.arrowUp)
      ..down = _held.contains(LogicalKeyboardKey.arrowDown)
      ..punch = _held.contains(LogicalKeyboardKey.comma)
      ..kick = _held.contains(LogicalKeyboardKey.period)
      ..grab = _held.contains(LogicalKeyboardKey.slash)
      ..superBtn = _held.contains(LogicalKeyboardKey.shiftRight) ||
          _held.contains(LogicalKeyboardKey.keyM);
  }

  InputState _dummyInput() {
    final InputState input = InputState();
    final bool dummyIsRight = engine.p2.x >= engine.p1.x;
    switch (dummyMode.value) {
      case DummyMode.stand:
        break;
      case DummyMode.block:
        // Hold back = away from player 1.
        if (dummyIsRight) {
          input.right = true;
        } else {
          input.left = true;
        }
      case DummyMode.attack:
        final int cycle = engine.frame % 90;
        if (cycle < 38) {
          // Walk toward player 1.
          if (dummyIsRight) {
            input.left = true;
          } else {
            input.right = true;
          }
        } else if (cycle == 40 || cycle == 41) {
          input.punch = true;
        } else if (cycle == 58 || cycle == 59) {
          input.kick = true;
        } else if (cycle == 74) {
          input.up = true;
        }
    }
    return input;
  }

  static final Set<LogicalKeyboardKey> _gameKeys = <LogicalKeyboardKey>{
    LogicalKeyboardKey.keyA,
    LogicalKeyboardKey.keyD,
    LogicalKeyboardKey.keyW,
    LogicalKeyboardKey.keyS,
    LogicalKeyboardKey.keyJ,
    LogicalKeyboardKey.keyK,
    LogicalKeyboardKey.keyI,
    LogicalKeyboardKey.keyL,
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.comma,
    LogicalKeyboardKey.period,
    LogicalKeyboardKey.slash,
    LogicalKeyboardKey.shiftRight,
    LogicalKeyboardKey.keyM,
    LogicalKeyboardKey.escape,
    LogicalKeyboardKey.keyP,
  };

  /// Keyboard handler for the fight screen's [Focus] widget.
  ///
  /// Held keys are tracked in a set and sampled every engine step, so key
  /// repeat never double-triggers attacks. Arrows/space are consumed so the
  /// page never scrolls mid-fight.
  KeyEventResult onKeyEvent(FocusNode node, KeyEvent event) {
    final LogicalKeyboardKey key = event.logicalKey;
    if (!_gameKeys.contains(key)) return KeyEventResult.ignored;
    if (event is KeyDownEvent) {
      if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyP) {
        togglePause();
      } else {
        _held.add(key);
      }
    } else if (event is KeyUpEvent) {
      _held.remove(key);
    }
    // KeyRepeatEvent: intentionally ignored (held set already covers it).
    return KeyEventResult.handled;
  }

  void clearHeldKeys() => _held.clear();

  // ------------------------------------------------------------------ touch

  /// Joystick drag: [dx]/[dy] are offsets from the stick centre in pixels.
  void setJoystick(double dx, double dy) {
    const double deadZone = 14;
    touchLeft.value = dx < -deadZone;
    touchRight.value = dx > deadZone;
    touchUp.value = dy < -deadZone;
    touchDown.value = dy > deadZone;
  }

  void clearJoystick() {
    touchLeft.value = false;
    touchRight.value = false;
    touchUp.value = false;
    touchDown.value = false;
  }

  // ------------------------------------------------------------------ flow

  void _switchToLowGraphics() {
    storage.setGraphicsQuality(GraphicsQuality.low);
    Get.snackbar(
      "Smoother graphics",
      "Switched to standard graphics for smoother play. You can change it in Settings.",
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 4),
    );
  }

  void togglePause() {
    if (engine.phase == MatchPhase.matchEnd) return;
    paused.value = !paused.value;
    if (paused.value) clearHeldKeys();
    _audio.playSfx("uiClick");
  }

  void resume() {
    paused.value = false;
    focusNode.requestFocus();
  }

  /// Restart the same matchup from round 1 (also the training reset).
  void restart() {
    _audio.playSfx("uiSelect");
    paused.value = false;
    clearHeldKeys();
    clearJoystick();
    _createEngine();
    frameNotifier.value = engine.frame;
    focusNode.requestFocus();
  }

  void setDummyMode(DummyMode mode) {
    dummyMode.value = mode;
    _audio.playSfx("uiClick");
  }

  void quitToMenu() {
    _audio.playSfx("uiClick");
    Get.offAllNamed<void>(AppRoutes.menu);
  }

  Future<void> _finishMatch() async {
    if (_closed) return;
    final int winner = engine.winnerIndex; // 0, 1 or 2 (draw)
    final bool counts = (config.mode == GameMode.versus ||
            config.mode == GameMode.arcade) &&
        winner != 2;
    final bool newlyUnlocked = await storage.recordResult(
      won: winner == 0,
      countsForUnlock: counts,
    );

    String? nextOpponentId;
    bool isChampion = false;
    if (config.isArcade) {
      if (winner == 0) {
        if (config.arcadeStage >= kArcadeStages - 1) {
          isChampion = true;
          await storage.recordArcadeStage(kArcadeStages - 1);
        } else {
          final List<String> ladder = config.ladderIds.isNotEmpty
              ? config.ladderIds
              : buildArcadeLadder(config.p1Id);
          nextOpponentId = ladder[config.arcadeStage + 1];
          await storage.recordArcadeStage(config.arcadeStage + 1);
        }
      } else {
        await storage.recordArcadeStage(config.arcadeStage);
      }
    }

    if (_closed) return;
    Get.offNamed<void>(
      AppRoutes.result,
      arguments: ResultConfig(
        config: config,
        winnerIndex: winner,
        winnerId: winner == 1 ? config.p2Id : config.p1Id,
        p1Damage: engine.p1.totalDamageDealt.toDouble(),
        p2Damage: engine.p2.totalDamageDealt.toDouble(),
        p1MaxCombo: engine.p1.maxCombo,
        p2MaxCombo: engine.p2.maxCombo,
        p1Rounds: engine.p1RoundWins,
        p2Rounds: engine.p2RoundWins,
        timeLeft: max(0, engine.timeLeft.toDouble()),
        newlyUnlocked: newlyUnlocked,
        arcadeNextOpponentId: nextOpponentId,
        isChampion: isChampion,
      ),
    );
  }
}

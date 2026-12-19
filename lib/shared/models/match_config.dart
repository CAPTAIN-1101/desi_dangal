import "package:desi_dangal/data/fighters.dart";
import "package:desi_dangal/game/engine/engine.dart";

enum GameMode { arcade, versus, local2p, training }

extension GameModeLabel on GameMode {
  String get label => switch (this) {
        GameMode.arcade => "Arcade Ladder",
        GameMode.versus => "Versus CPU",
        GameMode.local2p => "Local 2 Players",
        GameMode.training => "Training",
      };
}

/// How the training dummy behaves.
enum DummyMode { stand, block, attack }

extension DummyModeLabel on DummyMode {
  String get label => switch (this) {
        DummyMode.stand => "Stand",
        DummyMode.block => "Block",
        DummyMode.attack => "Attack",
      };
}

/// Everything needed to start one match. Passed via `Get.arguments`.
class MatchConfig {
  const MatchConfig({
    required this.mode,
    required this.p1Id,
    required this.p2Id,
    required this.stageId,
    this.difficulty = Difficulty.normal,
    this.arcadeStage = 0,
    this.trainingDummy = DummyMode.stand,
    this.infiniteHealth = false,
    this.bossFight = false,
    this.ladderIds = const <String>[],
  });

  final GameMode mode;
  final String p1Id;
  final String p2Id;

  /// A stage id, or "random" before the select screen resolves it.
  final String stageId;
  final Difficulty difficulty;

  /// 0-based arcade ladder position (0..7).
  final int arcadeStage;
  final DummyMode trainingDummy;
  final bool infiniteHealth;

  /// Final arcade fight: CPU gets the boss boost.
  final bool bossFight;

  /// Full arcade opponent order (8 ids) once the ladder is built.
  final List<String> ladderIds;

  bool get isArcade => mode == GameMode.arcade;
  bool get isTraining => mode == GameMode.training;
  bool get isLocal2p => mode == GameMode.local2p;

  /// CPU controls player 2 in arcade/versus; training uses the dummy.
  bool get cpuControlsP2 => mode == GameMode.arcade || mode == GameMode.versus;

  MatchConfig copyWith({
    GameMode? mode,
    String? p1Id,
    String? p2Id,
    String? stageId,
    Difficulty? difficulty,
    int? arcadeStage,
    DummyMode? trainingDummy,
    bool? infiniteHealth,
    bool? bossFight,
    List<String>? ladderIds,
  }) {
    return MatchConfig(
      mode: mode ?? this.mode,
      p1Id: p1Id ?? this.p1Id,
      p2Id: p2Id ?? this.p2Id,
      stageId: stageId ?? this.stageId,
      difficulty: difficulty ?? this.difficulty,
      arcadeStage: arcadeStage ?? this.arcadeStage,
      trainingDummy: trainingDummy ?? this.trainingDummy,
      infiniteHealth: infiniteHealth ?? this.infiniteHealth,
      bossFight: bossFight ?? this.bossFight,
      ladderIds: ladderIds ?? this.ladderIds,
    );
  }
}

/// Number of fights in the arcade ladder (7 rivals + the boss).
const int kArcadeStages = 8;

/// Fixed arcade ladder for [p1Id]: every other selectable fighter in roster
/// order, with the boss last. If the player picks the (unlocked) boss, the
/// ladder is the 8 selectable fighters and the finale is a boosted rival.
List<String> buildArcadeLadder(String p1Id) {
  final List<String> rivals = selectableFighters
      .where((FighterDef f) => f.id != p1Id)
      .map((FighterDef f) => f.id)
      .toList();
  final FighterDef boss = kFighters.firstWhere(
    (FighterDef f) => f.isBoss,
    orElse: () => kFighters.last,
  );
  if (p1Id == boss.id) return rivals.take(kArcadeStages).toList();
  return <String>[...rivals.take(kArcadeStages - 1), boss.id];
}

/// Arcade difficulty ramp: easy -> normal -> hard (boss fight is hard).
Difficulty arcadeDifficultyForStage(int stage) {
  if (stage <= 1) return Difficulty.easy;
  if (stage <= 4) return Difficulty.normal;
  return Difficulty.hard;
}

/// Result of a finished match. Passed to the result screen via
/// `Get.arguments`.
class ResultConfig {
  const ResultConfig({
    required this.config,
    required this.winnerIndex,
    required this.winnerId,
    required this.p1Damage,
    required this.p2Damage,
    required this.p1MaxCombo,
    required this.p2MaxCombo,
    required this.p1Rounds,
    required this.p2Rounds,
    required this.timeLeft,
    this.newlyUnlocked = false,
    this.arcadeNextOpponentId,
    this.isChampion = false,
  });

  final MatchConfig config;

  /// 0 = player 1, 1 = player 2, 2 = draw.
  final int winnerIndex;
  final String winnerId;
  final double p1Damage;
  final double p2Damage;
  final int p1MaxCombo;
  final int p2MaxCombo;
  final int p1Rounds;
  final int p2Rounds;

  /// Seconds left on the clock in the final round.
  final double timeLeft;
  final bool newlyUnlocked;
  final String? arcadeNextOpponentId;
  final bool isChampion;

  bool get playerWon => winnerIndex == 0;
  bool get isDraw => winnerIndex == 2;
}

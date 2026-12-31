import "package:desi_dangal/game/engine/engine.dart";
import "package:desi_dangal/shared/models/graphics_quality.dart";
import "package:get/get.dart";
import "package:shared_preferences/shared_preferences.dart";

/// Local-only persistence (shared_preferences). No account, no backend.
///
/// Keys (all prefixed `dd_`):
/// dd_wins, dd_losses, dd_win_streak, dd_boss_unlocked,
/// dd_arcade_best_stage, dd_default_difficulty, dd_touch_controls,
/// dd_graphics_quality.
class StorageService extends GetxService {
  static const String _kWins = "dd_wins";
  static const String _kLosses = "dd_losses";
  static const String _kWinStreak = "dd_win_streak";
  static const String _kBossUnlocked = "dd_boss_unlocked";
  static const String _kArcadeBestStage = "dd_arcade_best_stage";
  static const String _kDefaultDifficulty = "dd_default_difficulty";
  static const String _kTouchControls = "dd_touch_controls";
  static const String _kGraphicsQuality = "dd_graphics_quality";

  /// Wins in a row needed to unlock the boss fighter.
  static const int bossUnlockStreak = 3;

  late final SharedPreferences _prefs;

  final RxInt wins = 0.obs;
  final RxInt losses = 0.obs;
  final RxInt winStreak = 0.obs;
  final RxBool bossUnlocked = false.obs;

  /// Furthest arcade stage reached (0-based stage index).
  final RxInt arcadeBestStage = 0.obs;

  /// "easy" | "normal" | "hard".
  final RxString defaultDifficulty = "normal".obs;
  final RxBool touchControls = true.obs;
  final Rx<GraphicsQuality> graphicsQuality = GraphicsQuality.high.obs;

  Future<StorageService> init() async {
    _prefs = await SharedPreferences.getInstance();
    wins.value = _prefs.getInt(_kWins) ?? 0;
    losses.value = _prefs.getInt(_kLosses) ?? 0;
    winStreak.value = _prefs.getInt(_kWinStreak) ?? 0;
    bossUnlocked.value = _prefs.getBool(_kBossUnlocked) ?? false;
    arcadeBestStage.value = _prefs.getInt(_kArcadeBestStage) ?? 0;
    defaultDifficulty.value = _prefs.getString(_kDefaultDifficulty) ?? "normal";
    touchControls.value = _prefs.getBool(_kTouchControls) ?? true;
    graphicsQuality.value = GraphicsQuality.parse(_prefs.getString(_kGraphicsQuality));
    return this;
  }

  Difficulty get difficultyEnum => switch (defaultDifficulty.value) {
        "easy" => Difficulty.easy,
        "hard" => Difficulty.hard,
        _ => Difficulty.normal,
      };

  /// Records a versus/arcade result. Returns true only when this result
  /// newly unlocked the boss (win streak reached [bossUnlockStreak]).
  ///
  /// When [countsForUnlock] is false (training / local 2P / draws) nothing
  /// is recorded at all.
  Future<bool> recordResult({
    required bool won,
    required bool countsForUnlock,
  }) async {
    if (!countsForUnlock) return false;
    if (won) {
      wins.value += 1;
      winStreak.value += 1;
    } else {
      losses.value += 1;
      winStreak.value = 0;
    }
    bool newlyUnlocked = false;
    if (!bossUnlocked.value && winStreak.value >= bossUnlockStreak) {
      bossUnlocked.value = true;
      newlyUnlocked = true;
    }
    await Future.wait<void>(<Future<void>>[
      _prefs.setInt(_kWins, wins.value),
      _prefs.setInt(_kLosses, losses.value),
      _prefs.setInt(_kWinStreak, winStreak.value),
      _prefs.setBool(_kBossUnlocked, bossUnlocked.value),
    ]);
    return newlyUnlocked;
  }

  /// Remembers the furthest arcade stage reached (0-based).
  Future<void> recordArcadeStage(int stageReached) async {
    if (stageReached <= arcadeBestStage.value) return;
    arcadeBestStage.value = stageReached;
    await _prefs.setInt(_kArcadeBestStage, stageReached);
  }

  Future<void> setDefaultDifficulty(Difficulty difficulty) async {
    defaultDifficulty.value = difficulty.name;
    await _prefs.setString(_kDefaultDifficulty, difficulty.name);
  }

  Future<void> setTouchControls(bool enabled) async {
    touchControls.value = enabled;
    await _prefs.setBool(_kTouchControls, enabled);
  }

  Future<void> setGraphicsQuality(GraphicsQuality quality) async {
    graphicsQuality.value = quality;
    await _prefs.setString(_kGraphicsQuality, quality.name);
  }

  /// Clears record/streak/unlock/arcade progress. Settings are kept.
  Future<void> resetProgress() async {
    wins.value = 0;
    losses.value = 0;
    winStreak.value = 0;
    bossUnlocked.value = false;
    arcadeBestStage.value = 0;
    await Future.wait<void>(<Future<bool>>[
      _prefs.remove(_kWins),
      _prefs.remove(_kLosses),
      _prefs.remove(_kWinStreak),
      _prefs.remove(_kBossUnlocked),
      _prefs.remove(_kArcadeBestStage),
    ]);
  }
}

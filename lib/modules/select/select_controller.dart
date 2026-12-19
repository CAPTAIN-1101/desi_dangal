import "dart:async";
import "dart:math";

import "package:desi_dangal/app/routes/app_routes.dart";
import "package:desi_dangal/data/fighters.dart";
import "package:desi_dangal/data/stages.dart";
import "package:desi_dangal/game/audio/audio_service.dart";
import "package:desi_dangal/game/engine/engine.dart";
import "package:desi_dangal/shared/models/match_config.dart";
import "package:desi_dangal/shared/services/storage_service.dart";
import "package:flutter/material.dart" show EdgeInsets;
import "package:get/get.dart";

/// Character / opponent / stage / difficulty selection for every mode.
class SelectController extends GetxController {
  StorageService get storage => Get.find<StorageService>();
  AudioService get _audio => Get.find<AudioService>();

  late final MatchConfig initial;
  GameMode get mode => initial.mode;

  final RxString p1Id = "".obs;
  final RxString p2Id = "".obs;

  /// Stage id, or "random".
  final RxString stageId = "random".obs;
  final Rx<Difficulty> difficulty = Difficulty.normal.obs;
  final Rx<DummyMode> dummyMode = DummyMode.stand.obs;
  final RxBool infiniteHealth = false.obs;

  /// Animation frame for the big fighter previews.
  final RxInt frame = 0.obs;
  Timer? _ticker;

  @override
  void onInit() {
    super.onInit();
    final Object? args = Get.arguments;
    initial = args is MatchConfig
        ? args
        : MatchConfig(
            mode: GameMode.versus,
            p1Id: selectableFighters.first.id,
            p2Id: selectableFighters[1].id,
            stageId: "random",
            difficulty: storage.difficultyEnum,
          );
    p1Id.value = initial.p1Id;
    p2Id.value = initial.p2Id;
    stageId.value = initial.stageId;
    difficulty.value = initial.difficulty;
    dummyMode.value = initial.trainingDummy;
    infiniteHealth.value = initial.infiniteHealth;
    if (mode == GameMode.arcade) {
      p2Id.value = ladder[initial.arcadeStage.clamp(0, kArcadeStages - 1)];
    }
    _ticker = Timer.periodic(const Duration(milliseconds: 33), (_) {
      frame.value = (frame.value + 2) % 100000;
    });
  }

  @override
  void onClose() {
    _ticker?.cancel();
    super.onClose();
  }

  FighterDef get p1 => fighterById(p1Id.value);
  FighterDef get p2 => fighterById(p2Id.value);

  bool isLocked(FighterDef def) => def.isBoss && !storage.bossUnlocked.value;

  /// Arcade opponent order for the current P1 pick.
  List<String> get ladder => buildArcadeLadder(p1Id.value);

  Difficulty get effectiveDifficulty => mode == GameMode.arcade
      ? arcadeDifficultyForStage(initial.arcadeStage)
      : difficulty.value;

  void pickP1(FighterDef def) {
    if (isLocked(def)) {
      _lockedHint();
      return;
    }
    _audio.unlock();
    _audio.playSfx("uiClick");
    _audio.playVoice("callout_${def.id}");
    p1Id.value = def.id;
    if (mode == GameMode.arcade) {
      p2Id.value = ladder[initial.arcadeStage.clamp(0, kArcadeStages - 1)];
    }
  }

  void pickP2(FighterDef def) {
    if (isLocked(def)) {
      _lockedHint();
      return;
    }
    _audio.unlock();
    _audio.playSfx("uiClick");
    _audio.playVoice("callout_${def.id}");
    p2Id.value = def.id;
  }

  void _lockedHint() {
    _audio.playSfx("uiClick");
    Get.snackbar(
      "Boss locked",
      "Win 3 matches in a row (Versus or Arcade) to unlock the boss fighter.",
      snackPosition: SnackPosition.BOTTOM,
      margin: const EdgeInsets.all(16),
    );
  }

  void pickStage(String id) {
    _audio.playSfx("uiClick");
    stageId.value = id;
  }

  void pickDifficulty(Difficulty value) {
    _audio.playSfx("uiClick");
    difficulty.value = value;
  }

  void pickDummyMode(DummyMode value) {
    _audio.playSfx("uiClick");
    dummyMode.value = value;
  }

  /// Builds the final config (resolving a random stage) and starts the fight.
  void fight() {
    _audio.unlock();
    _audio.playSfx("uiSelect");
    final String resolvedStage = stageId.value == "random"
        ? randomStage(Random()).id
        : stageId.value;
    final bool bossFight = mode == GameMode.arcade &&
        (p2.isBoss || initial.arcadeStage >= kArcadeStages - 1);
    Get.toNamed<void>(
      AppRoutes.fight,
      arguments: MatchConfig(
        mode: mode,
        p1Id: p1Id.value,
        p2Id: p2Id.value,
        stageId: resolvedStage,
        difficulty: effectiveDifficulty,
        arcadeStage: initial.arcadeStage,
        trainingDummy: dummyMode.value,
        infiniteHealth: mode == GameMode.training && infiniteHealth.value,
        bossFight: bossFight,
        ladderIds: mode == GameMode.arcade ? ladder : const <String>[],
      ),
    );
  }
}

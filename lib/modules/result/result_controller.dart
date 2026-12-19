import "dart:async";
import "dart:math";

import "package:desi_dangal/app/routes/app_routes.dart";
import "package:desi_dangal/data/fighters.dart";
import "package:desi_dangal/data/stages.dart";
import "package:desi_dangal/game/audio/audio_service.dart";
import "package:desi_dangal/shared/models/match_config.dart";
import "package:get/get.dart";

class ResultController extends GetxController {
  AudioService get _audio => Get.find<AudioService>();

  ResultConfig? result;
  final RxInt frame = 0.obs;
  Timer? _ticker;

  @override
  void onInit() {
    super.onInit();
    final Object? args = Get.arguments;
    result = args is ResultConfig ? args : null;
    _ticker = Timer.periodic(const Duration(milliseconds: 33), (_) {
      frame.value = (frame.value + 2) % 100000;
    });
    final ResultConfig? r = result;
    if (r != null && !r.isDraw) {
      _audio.unlock();
      _audio.playVoice(r.isChampion ? "champion" : "win_${r.winnerId}");
    }
    if (r?.newlyUnlocked ?? false) {
      _audio.playSfx("cheer");
    }
  }

  @override
  void onClose() {
    _ticker?.cancel();
    super.onClose();
  }

  FighterDef get winner => fighterById(result!.winnerId);
  FighterDef get p1 => fighterById(result!.config.p1Id);
  FighterDef get p2 => fighterById(result!.config.p2Id);

  String get headline {
    final ResultConfig r = result!;
    if (r.isChampion) return "GALI KA CHAMPION!";
    if (r.isDraw) return "DRAW!";
    if (r.config.isLocal2p) {
      return r.winnerIndex == 0 ? "PLAYER 1 WINS!" : "PLAYER 2 WINS!";
    }
    return r.playerWon ? "YOU WIN!" : "YOU LOSE";
  }

  /// Arcade: advance to the next ladder fight (fresh random stage).
  void nextFight() {
    final ResultConfig r = result!;
    final int nextStage = r.config.arcadeStage + 1;
    _audio.playSfx("uiSelect");
    Get.offNamed<void>(
      AppRoutes.fight,
      arguments: r.config.copyWith(
        p2Id: r.arcadeNextOpponentId ?? r.config.p2Id,
        stageId: randomStage(Random()).id,
        arcadeStage: nextStage,
        difficulty: arcadeDifficultyForStage(nextStage),
        bossFight: nextStage >= kArcadeStages - 1,
      ),
    );
  }

  /// Arcade loss/draw: retry the same stage against the same rival.
  void retryStage() {
    _audio.playSfx("uiSelect");
    Get.offNamed<void>(AppRoutes.fight, arguments: result!.config);
  }

  void rematch() {
    _audio.playSfx("uiSelect");
    Get.offNamed<void>(AppRoutes.fight, arguments: result!.config);
  }

  void changeFighters() {
    _audio.playSfx("uiClick");
    final MatchConfig config = result!.config;
    Get.offNamed<void>(
      AppRoutes.select,
      arguments: config.copyWith(arcadeStage: 0, bossFight: false),
    );
  }

  void mainMenu() {
    _audio.playSfx("uiClick");
    Get.offAllNamed<void>(AppRoutes.menu);
  }
}

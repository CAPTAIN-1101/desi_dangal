import "package:desi_dangal/app/routes/app_routes.dart";
import "package:desi_dangal/data/fighters.dart";
import "package:desi_dangal/game/audio/audio_service.dart";
import "package:desi_dangal/shared/models/match_config.dart";
import "package:desi_dangal/shared/services/storage_service.dart";
import "package:get/get.dart";

class MenuController extends GetxController {
  StorageService get storage => Get.find<StorageService>();
  AudioService get _audio => Get.find<AudioService>();

  @override
  void onInit() {
    super.onInit();
    _audio.startMusic();
  }

  void openMode(GameMode mode) {
    _audio.playSfx("uiSelect");
    final List<FighterDef> roster = selectableFighters;
    Get.toNamed<void>(
      AppRoutes.select,
      arguments: MatchConfig(
        mode: mode,
        p1Id: roster.first.id,
        p2Id: roster.length > 1 ? roster[1].id : roster.first.id,
        stageId: "random",
        difficulty: storage.difficultyEnum,
        infiniteHealth: mode == GameMode.training,
      ),
    );
  }

  void openHelp() {
    _audio.playSfx("uiClick");
    Get.toNamed<void>(AppRoutes.help);
  }

  void openSettings() {
    _audio.playSfx("uiClick");
    Get.toNamed<void>(AppRoutes.settings);
  }
}

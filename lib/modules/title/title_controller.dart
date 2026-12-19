import "package:desi_dangal/app/routes/app_routes.dart";
import "package:desi_dangal/game/audio/audio_service.dart";
import "package:get/get.dart";

class TitleController extends GetxController {
  AudioService get _audio => Get.find<AudioService>();

  bool _started = false;

  /// First tap also unlocks web audio (browsers require a user gesture).
  void start() {
    if (_started) return;
    _started = true;
    _audio.unlock();
    _audio.playSfx("uiSelect");
    _audio.startMusic();
    Get.offNamed<void>(AppRoutes.menu);
  }
}

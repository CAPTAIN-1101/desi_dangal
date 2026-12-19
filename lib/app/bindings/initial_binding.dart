import "package:desi_dangal/game/audio/audio_service.dart";
import "package:desi_dangal/shared/services/storage_service.dart";
import "package:get/get.dart";

/// Registers the permanent app services.
///
/// `main()` awaits their async `init()` before `runApp`, so normally both are
/// already registered here; the guards keep this binding safe on its own
/// (e.g. in tests) without replacing the initialised instances.
class InitialBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<StorageService>()) {
      Get.put<StorageService>(StorageService(), permanent: true);
    }
    if (!Get.isRegistered<AudioService>()) {
      Get.put<AudioService>(AudioService(), permanent: true);
    }
  }
}

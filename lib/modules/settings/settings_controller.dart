import "package:desi_dangal/game/audio/audio_service.dart";
import "package:desi_dangal/game/engine/engine.dart";
import "package:desi_dangal/shared/models/graphics_quality.dart";
import "package:desi_dangal/shared/services/storage_service.dart";
import "package:flutter/material.dart" show EdgeInsets;
import "package:get/get.dart";

class SettingsController extends GetxController {
  AudioService get audio => Get.find<AudioService>();
  StorageService get storage => Get.find<StorageService>();

  void setMusicVolume(double value) => audio.setMusicVolume(value);
  void setSfxVolume(double value) => audio.setSfxVolume(value);
  void setMuted(bool value) => audio.setMuted(value);

  void setDifficulty(Difficulty difficulty) {
    audio.playSfx("uiClick");
    storage.setDefaultDifficulty(difficulty);
  }

  void setTouchControls(bool enabled) {
    audio.playSfx("uiClick");
    storage.setTouchControls(enabled);
  }

  void setHighQualityGraphics(bool enabled) {
    audio.playSfx("uiClick");
    storage.setGraphicsQuality(enabled ? GraphicsQuality.high : GraphicsQuality.low);
  }

  Future<void> resetProgress() async {
    await storage.resetProgress();
    audio.playSfx("uiSelect");
    Get.snackbar(
      "Progress reset",
      "Record, streak, arcade progress and the boss unlock were cleared. "
          "Settings were kept.",
      snackPosition: SnackPosition.BOTTOM,
      margin: const EdgeInsets.all(16),
    );
  }
}

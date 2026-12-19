import "package:desi_dangal/app/theme/app_theme.dart";
import "package:desi_dangal/game/engine/engine.dart";
import "package:desi_dangal/modules/settings/settings_controller.dart";
import "package:desi_dangal/shared/widgets/common_widgets.dart";
import "package:flutter/material.dart";
import "package:get/get.dart";

class SettingsView extends GetView<SettingsController> {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Settings")),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SectionHeader(title: "Audio"),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      child: Column(
                        children: <Widget>[
                          Obx(
                            () => SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text("Mute all audio",
                                  style: TextStyle(fontWeight: FontWeight.w800)),
                              value: controller.audio.muted.value,
                              onChanged: controller.setMuted,
                            ),
                          ),
                          _volumeRow(
                            icon: Icons.music_note_outlined,
                            label: "Music",
                            value: controller.audio.musicVolume,
                            onChanged: controller.setMusicVolume,
                          ),
                          _volumeRow(
                            icon: Icons.graphic_eq,
                            label: "Sound effects",
                            value: controller.audio.sfxVolume,
                            onChanged: controller.setSfxVolume,
                          ),
                          const Padding(
                            padding: EdgeInsets.only(bottom: 12, top: 4),
                            child: Text(
                              "Music and effects are generated in-game. On the web, "
                              "audio starts after your first tap (browser rule).",
                              style: TextStyle(color: AppColors.creamDim, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SectionHeader(
                    title: "Gameplay",
                    subtitle: "Defaults for new matches. You can still change them per fight.",
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text("Default CPU difficulty",
                              style: TextStyle(fontWeight: FontWeight.w900)),
                          const SizedBox(height: 10),
                          Obx(
                            () => Wrap(
                              spacing: 10,
                              children: Difficulty.values.map((Difficulty d) {
                                return ChoiceChip(
                                  label: Text(d.name.toUpperCase()),
                                  selected: controller.storage.defaultDifficulty.value ==
                                      d.name,
                                  onSelected: (_) => controller.setDifficulty(d),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Obx(
                            () => SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text("Touch controls",
                                  style: TextStyle(fontWeight: FontWeight.w800)),
                              subtitle: const Text(
                                "On-screen joystick and buttons for Player 1. "
                                "Turn off if you only use a keyboard.",
                              ),
                              value: controller.storage.touchControls.value,
                              onChanged: controller.setTouchControls,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SectionHeader(title: "Progress"),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Obx(
                            () => Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: <Widget>[
                                InfoBadge(
                                  icon: Icons.military_tech_outlined,
                                  label:
                                      "${controller.storage.wins.value}W – ${controller.storage.losses.value}L",
                                  color: AppColors.yellow,
                                ),
                                InfoBadge(
                                  icon: Icons.local_fire_department_outlined,
                                  label: "Streak ${controller.storage.winStreak.value}",
                                  color: AppColors.orange,
                                ),
                                InfoBadge(
                                  icon: controller.storage.bossUnlocked.value
                                      ? Icons.lock_open
                                      : Icons.lock_outline,
                                  label: controller.storage.bossUnlocked.value
                                      ? "Boss unlocked"
                                      : "Boss locked",
                                  color: AppColors.teal,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          OutlinedButton.icon(
                            onPressed: () => _confirmReset(context),
                            icon: const Icon(Icons.delete_outline, color: AppColors.red),
                            label: const Text(
                              "Reset progress",
                              style: TextStyle(color: AppColors.red),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SectionHeader(title: "Credits"),
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Text(
                        "DESI DANGAL — Gali Ka Champion\n\n"
                        "An original, fictional cartoon fighting game built with "
                        "Flutter + GetX. Every fighter, stage and sound is created "
                        "for this game — no real persons, parties or politicians "
                        "are depicted, and no assets from other games are used.\n\n"
                        "100% frontend: progress lives only in this browser/device. "
                        "Online rooms would need a backend and are not included yet.",
                        style: TextStyle(height: 1.45, color: AppColors.creamDim),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _volumeRow({
    required IconData icon,
    required String label,
    required RxDouble value,
    required ValueChanged<double> onChanged,
  }) {
    return Obx(
      () => Row(
        children: <Widget>[
          Icon(icon, color: AppColors.creamDim),
          const SizedBox(width: 10),
          SizedBox(
            width: 118,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          Expanded(
            child: Slider(
              value: value.value.clamp(0.0, 1.0),
              onChanged: onChanged,
            ),
          ),
          SizedBox(
            width: 44,
            child: Text(
              "${(value.value * 100).round()}%",
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmReset(BuildContext context) {
    Get.dialog<void>(
      AlertDialog(
        backgroundColor: AppColors.inkSoft,
        title: const Text("Reset progress?"),
        content: const Text(
          "This clears your record, win streak, arcade progress and the boss "
          "unlock on this device. Audio and gameplay settings are kept. "
          "This cannot be undone.",
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Get.back<void>(), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: AppColors.cream,
            ),
            onPressed: () {
              Get.back<void>();
              controller.resetProgress();
            },
            child: const Text("Reset"),
          ),
        ],
      ),
    );
  }
}

import "package:desi_dangal/app/theme/app_theme.dart";
import "package:desi_dangal/modules/menu/menu_controller.dart";
import "package:desi_dangal/shared/models/match_config.dart";
import "package:desi_dangal/shared/widgets/common_widgets.dart";
import "package:flutter/material.dart" hide MenuController;
import "package:get/get.dart";

class MenuView extends GetView<MenuController> {
  const MenuView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 980),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _header(context),
                  const SizedBox(height: 18),
                  _recordRow(),
                  const SizedBox(height: 26),
                  LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints constraints) {
                      final int columns = constraints.maxWidth > 760
                          ? 3
                          : constraints.maxWidth > 480
                              ? 2
                              : 1;
                      final double cardWidth =
                          (constraints.maxWidth - (columns - 1) * 14) / columns;
                      return Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: <Widget>[
                          SizedBox(
                            width: cardWidth,
                            child: _ModeCard(
                              icon: Icons.emoji_events,
                              color: AppColors.yellow,
                              title: "Arcade Ladder",
                              subtitle:
                                  "Climb 8 fights, face the boss, become Gali Ka Champion.",
                              onTap: () => controller.openMode(GameMode.arcade),
                            ),
                          ),
                          SizedBox(
                            width: cardWidth,
                            child: _ModeCard(
                              icon: Icons.smart_toy_outlined,
                              color: AppColors.orange,
                              title: "Versus CPU",
                              subtitle: "One quick match against the computer. Pick your rival.",
                              onTap: () => controller.openMode(GameMode.versus),
                            ),
                          ),
                          SizedBox(
                            width: cardWidth,
                            child: _ModeCard(
                              icon: Icons.people_outline,
                              color: AppColors.teal,
                              title: "Local 2 Players",
                              subtitle: "Same keyboard, two fighters. Settle it in the gali.",
                              onTap: () => controller.openMode(GameMode.local2p),
                            ),
                          ),
                          SizedBox(
                            width: cardWidth,
                            child: _ModeCard(
                              icon: Icons.fitness_center,
                              color: AppColors.green,
                              title: "Training",
                              subtitle: "Practice combos on a dummy that stands, blocks or fights back.",
                              onTap: () => controller.openMode(GameMode.training),
                            ),
                          ),
                          SizedBox(
                            width: cardWidth,
                            child: _ModeCard(
                              icon: Icons.menu_book_outlined,
                              color: AppColors.cream,
                              title: "How to Play",
                              subtitle: "Controls, move list and tips for every mode.",
                              onTap: controller.openHelp,
                            ),
                          ),
                          SizedBox(
                            width: cardWidth,
                            child: _ModeCard(
                              icon: Icons.settings_outlined,
                              color: AppColors.creamDim,
                              title: "Settings",
                              subtitle: "Music, sound, difficulty and touch controls.",
                              onTap: controller.openSettings,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  const _OnlineCard(),
                  const SizedBox(height: 20),
                  const Text(
                    "Original fictional fighters • Cartoon violence — don't imitate • "
                    "Progress is saved only on this device",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.creamDim, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                "DESI DANGAL",
                style: Theme.of(context).textTheme.displayMedium?.copyWith(
                      color: AppColors.yellow,
                      shadows: const <Shadow>[
                        Shadow(color: AppColors.red, offset: Offset(3, 3)),
                      ],
                    ),
              ),
              const Text(
                "GALI KA CHAMPION — choose your mode",
                style: TextStyle(
                  color: AppColors.creamDim,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: "Settings",
          onPressed: controller.openSettings,
          icon: const Icon(Icons.settings, size: 28),
        ),
      ],
    );
  }

  Widget _recordRow() {
    return Obx(() {
      final storage = controller.storage;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: <Widget>[
          InfoBadge(
            icon: Icons.military_tech_outlined,
            label: "Record  ${storage.wins.value}W – ${storage.losses.value}L",
            color: AppColors.yellow,
          ),
          InfoBadge(
            icon: Icons.local_fire_department_outlined,
            label: "Win streak  ${storage.winStreak.value}",
            color: AppColors.orange,
          ),
          if (storage.bossUnlocked.value)
            const InfoBadge(
              icon: Icons.lock_open,
              label: "Boss unlocked!",
              color: AppColors.teal,
            )
          else
            const InfoBadge(
              icon: Icons.lock_outline,
              label: "Boss locked — win 3 straight to unlock",
              color: AppColors.creamDim,
            ),
          if (storage.arcadeBestStage.value > 0)
            InfoBadge(
              icon: Icons.stairs_outlined,
              label: "Best arcade stage  ${storage.arcadeBestStage.value + 1}/8",
              color: AppColors.green,
            ),
        ],
      );
    });
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.panel,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          constraints: const BoxConstraints(minHeight: 148),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.55), width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 30),
              ),
              const SizedBox(height: 12),
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(subtitle, style: const TextStyle(color: AppColors.creamDim, height: 1.3)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Honest placeholder: online play genuinely needs a backend, which this
/// frontend-only build does not have. It is disabled, not fake-functional.
class _OnlineCard extends StatelessWidget {
  const _OnlineCard();

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.55,
      child: Card(
        child: ListTile(
          leading: const Icon(Icons.wifi_off_outlined, color: AppColors.creamDim, size: 30),
          title: const Text(
            "Online Rooms — coming later",
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
          subtitle: const Text(
            "Online rooms need a backend server, so they are not part of this "
            "100% frontend build yet. Everything else works offline.",
          ),
          trailing: const Chip(label: Text("Needs backend")),
        ),
      ),
    );
  }
}

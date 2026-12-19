import "package:desi_dangal/app/theme/app_theme.dart";
import "package:desi_dangal/data/fighters.dart";
import "package:desi_dangal/game/render/game_painter.dart";
import "package:desi_dangal/modules/result/result_controller.dart";
import "package:desi_dangal/shared/models/match_config.dart";
import "package:desi_dangal/shared/widgets/common_widgets.dart";
import "package:flutter/material.dart";
import "package:get/get.dart";

class ResultView extends GetView<ResultController> {
  const ResultView({super.key});

  @override
  Widget build(BuildContext context) {
    final ResultConfig? result = controller.result;
    if (result == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text("No match result to show yet."),
              const SizedBox(height: 16),
              ChunkyButton(label: "Main Menu", onPressed: controller.mainMenu),
            ],
          ),
        ),
      );
    }
    final FighterDef winner = controller.winner;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (result.isChampion) ...<Widget>[
                    const Icon(Icons.emoji_events, size: 72, color: AppColors.yellow),
                    const SizedBox(height: 8),
                  ],
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      controller.headline,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.displayMedium?.copyWith(
                            color: result.playerWon || result.isChampion
                                ? AppColors.yellow
                                : AppColors.cream,
                            shadows: const <Shadow>[
                              Shadow(color: AppColors.red, offset: Offset(4, 4)),
                            ],
                          ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    result.isDraw
                        ? "Nobody backed down. Run it back?"
                        : "${winner.name} — ${winner.title}",
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.creamDim,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: <Color>[
                            Color(winner.primaryColor).withValues(alpha: 0.4),
                            AppColors.panel,
                            Color(winner.secondaryColor).withValues(alpha: 0.3),
                          ],
                        ),
                      ),
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: <Widget>[
                          SizedBox(
                            height: 240,
                            child: Obx(
                              () => CustomPaint(
                                painter: FighterPreviewPainter(
                                  def: winner,
                                  frame: controller.frame.value,
                                ),
                                size: const Size(280, 240),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            "“${winner.moves.winQuote}”",
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 19,
                              fontStyle: FontStyle.italic,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (result.newlyUnlocked) ...<Widget>[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.teal.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.teal, width: 2),
                      ),
                      child: const Row(
                        children: <Widget>[
                          Icon(Icons.lock_open, color: AppColors.teal, size: 32),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              "BOSS UNLOCKED! Three straight wins — the boss is "
                              "now playable in every mode.",
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (result.config.isArcade) ...<Widget>[
                    const SizedBox(height: 16),
                    _arcadeProgress(result),
                  ],
                  const SizedBox(height: 20),
                  _statsTable(result),
                  const SizedBox(height: 24),
                  ..._buttons(result),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _arcadeProgress(ResultConfig result) {
    final int stage = result.config.arcadeStage;
    final String text;
    if (result.isChampion) {
      text = "Arcade complete — all $kArcadeStages fights won. The gali is yours!";
    } else if (result.playerWon && result.arcadeNextOpponentId != null) {
      final FighterDef next = fighterById(result.arcadeNextOpponentId!);
      text = "Arcade stage ${stage + 1}/$kArcadeStages cleared. "
          "Next up: ${next.name} (${next.title}) — "
          "${arcadeDifficultyForStage(stage + 1).name.toUpperCase()} difficulty.";
    } else {
      text = "Arcade stage ${stage + 1}/$kArcadeStages — "
          "${controller.p2.name} is still standing. Retry the stage!";
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: List<Widget>.generate(kArcadeStages, (int i) {
                final bool done = result.isChampion || i < stage || (i == stage && result.playerWon);
                final bool current = i == stage && !result.isChampion;
                return Expanded(
                  child: Container(
                    height: 10,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: done
                          ? AppColors.green
                          : current
                              ? AppColors.orange
                              : AppColors.panelLight,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 10),
            Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  Widget _statsTable(ResultConfig result) {
    final FighterDef p1 = controller.p1;
    final FighterDef p2 = controller.p2;
    Widget row(String label, String left, String right) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(left,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ),
            SizedBox(
              width: 150,
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.creamDim, fontWeight: FontWeight.w700),
              ),
            ),
            Expanded(
              child: Text(right,
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    p1.name,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: Color(p1.accentColor),
                    ),
                  ),
                ),
                const SizedBox(
                  width: 150,
                  child: Text(
                    "MATCH STATS",
                    textAlign: TextAlign.center,
                    style: TextStyle(letterSpacing: 1.5, fontWeight: FontWeight.w900),
                  ),
                ),
                Expanded(
                  child: Text(
                    p2.name,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: Color(p2.accentColor),
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 22),
            row("Damage dealt", result.p1Damage.round().toString(),
                result.p2Damage.round().toString()),
            row("Best combo", "${result.p1MaxCombo} hits", "${result.p2MaxCombo} hits"),
            row("Rounds won", result.p1Rounds.toString(), result.p2Rounds.toString()),
            row("Time left", "${result.timeLeft.ceil()}s", "${result.timeLeft.ceil()}s"),
          ],
        ),
      ),
    );
  }

  List<Widget> _buttons(ResultConfig result) {
    final List<Widget> buttons = <Widget>[];
    if (result.config.isArcade && !result.isChampion) {
      if (result.playerWon && result.arcadeNextOpponentId != null) {
        buttons.add(
          ChunkyButton(
            label: "Next Fight",
            icon: Icons.arrow_forward,
            color: AppColors.red,
            foreground: AppColors.cream,
            expand: true,
            onPressed: controller.nextFight,
          ),
        );
      } else {
        buttons.add(
          ChunkyButton(
            label: "Retry Stage ${result.config.arcadeStage + 1}",
            icon: Icons.restart_alt,
            color: AppColors.red,
            foreground: AppColors.cream,
            expand: true,
            onPressed: controller.retryStage,
          ),
        );
      }
      buttons.add(const SizedBox(height: 10));
    } else if (!result.config.isArcade) {
      buttons.add(
        ChunkyButton(
          label: "Rematch",
          icon: Icons.replay,
          color: AppColors.red,
          foreground: AppColors.cream,
          expand: true,
          onPressed: controller.rematch,
        ),
      );
      buttons.add(const SizedBox(height: 10));
    }
    buttons.addAll(<Widget>[
      OutlinedButton.icon(
        onPressed: controller.changeFighters,
        icon: const Icon(Icons.people_outline),
        label: Text(result.isChampion ? "Play Arcade Again" : "Change Fighters"),
      ),
      const SizedBox(height: 10),
      TextButton.icon(
        onPressed: controller.mainMenu,
        icon: const Icon(Icons.home_outlined),
        label: const Text("Main Menu"),
      ),
    ]);
    return buttons;
  }
}

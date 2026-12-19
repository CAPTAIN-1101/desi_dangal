import "package:desi_dangal/app/theme/app_theme.dart";
import "package:desi_dangal/data/fighters.dart";
import "package:desi_dangal/data/stages.dart";
import "package:desi_dangal/game/engine/engine.dart";
import "package:desi_dangal/game/render/game_painter.dart";
import "package:desi_dangal/modules/select/select_controller.dart";
import "package:desi_dangal/shared/models/match_config.dart";
import "package:desi_dangal/shared/widgets/common_widgets.dart";
import "package:flutter/material.dart";
import "package:get/get.dart";

class SelectView extends GetView<SelectController> {
  const SelectView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(controller.mode.label),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                controller.mode == GameMode.arcade
                    ? "Stage ${controller.initial.arcadeStage + 1}/$kArcadeStages"
                    : "Choose your fighter",
                style: const TextStyle(color: AppColors.creamDim, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SectionHeader(
                    title: controller.mode == GameMode.local2p
                        ? "1 · Player 1 picks"
                        : "1 · Your fighter",
                    subtitle: "Tap a fighter to preview stats and signature moves.",
                  ),
                  _previewPanel(isP1: true),
                  const SizedBox(height: 14),
                  _fighterGrid(isP1: true),
                  ..._opponentSection(),
                  const SectionHeader(
                    title: "3 · Stage",
                    subtitle: "Four gali arenas — or let fate pick.",
                  ),
                  _stageRow(),
                  ..._optionsSection(),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: Material(
        color: AppColors.panel,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: Center(
              heightFactor: 1.0,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Row(
                  children: <Widget>[
                    Expanded(child: _matchupSummary()),
                    const SizedBox(width: 14),
                    ChunkyButton(
                      label: "FIGHT!",
                      icon: Icons.sports_martial_arts,
                      color: AppColors.red,
                      foreground: AppColors.cream,
                      onPressed: controller.fight,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- sections

  List<Widget> _opponentSection() {
    switch (controller.mode) {
      case GameMode.arcade:
        return <Widget>[
          const SectionHeader(
            title: "2 · The ladder",
            subtitle: "Eight fights in order. Difficulty rises each stage — the boss waits at the end.",
          ),
          _ladderPreview(),
        ];
      case GameMode.versus:
        return <Widget>[
          const SectionHeader(
            title: "2 · CPU rival",
            subtitle: "Who is the computer fighting as?",
          ),
          _previewPanel(isP1: false),
          const SizedBox(height: 14),
          _fighterGrid(isP1: false),
        ];
      case GameMode.local2p:
        return <Widget>[
          const SectionHeader(
            title: "2 · Player 2 picks",
            subtitle: "Player 2 uses the arrow keys + , . / and Right Shift / M. A keyboard is recommended.",
          ),
          _previewPanel(isP1: false),
          const SizedBox(height: 14),
          _fighterGrid(isP1: false),
        ];
      case GameMode.training:
        return <Widget>[
          const SectionHeader(
            title: "2 · Training dummy",
            subtitle: "Pick who stands in the ring with you.",
          ),
          _previewPanel(isP1: false),
          const SizedBox(height: 14),
          _fighterGrid(isP1: false),
        ];
    }
  }

  List<Widget> _optionsSection() {
    switch (controller.mode) {
      case GameMode.versus:
        return <Widget>[
          const SectionHeader(title: "4 · Difficulty"),
          Obx(
            () => Wrap(
              spacing: 10,
              children: Difficulty.values.map((Difficulty d) {
                return ChoiceChip(
                  label: Text(d.name.toUpperCase()),
                  selected: controller.difficulty.value == d,
                  onSelected: (_) => controller.pickDifficulty(d),
                );
              }).toList(),
            ),
          ),
        ];
      case GameMode.arcade:
        return <Widget>[
          const SectionHeader(title: "4 · Difficulty"),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              InfoBadge(
                icon: Icons.trending_up,
                label:
                    "Auto ramp: ${controller.effectiveDifficulty.name.toUpperCase()} at this stage",
                color: AppColors.yellow,
              ),
              const InfoBadge(
                icon: Icons.lock_outline,
                label: "Win 3 straight to unlock the boss as a playable fighter",
                color: AppColors.creamDim,
              ),
            ],
          ),
        ];
      case GameMode.training:
        return <Widget>[
          const SectionHeader(title: "4 · Dummy settings"),
          Obx(
            () => Wrap(
              spacing: 10,
              children: DummyMode.values.map((DummyMode d) {
                return ChoiceChip(
                  label: Text(d.label),
                  selected: controller.dummyMode.value == d,
                  onSelected: (_) => controller.pickDummyMode(d),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          Obx(
            () => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text("Infinite health", style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: const Text("Nobody gets knocked out — practice forever."),
              value: controller.infiniteHealth.value,
              onChanged: (bool v) => controller.infiniteHealth.value = v,
            ),
          ),
        ];
      case GameMode.local2p:
        return const <Widget>[
          SectionHeader(title: "4 · Controls"),
          Text(
            "P1: A/D move · W jump · S crouch · J punch · K kick · I grab · L/Space super\n"
            "P2: ←/→ move · ↑ jump · ↓ crouch · , punch · . kick · / grab · Right Shift/M super\n"
            "Hold back to block. Esc/P pauses.",
            style: TextStyle(color: AppColors.creamDim, height: 1.5),
          ),
        ];
    }
  }

  // ------------------------------------------------------------------ pieces

  Widget _matchupSummary() {
    return Obx(() {
      final String stageName = controller.stageId.value == "random"
          ? "Random stage"
          : stageById(controller.stageId.value).name;
      return Text(
        "${controller.p1.name}  VS  ${controller.p2.name}\n$stageName",
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w900, height: 1.25),
      );
    });
  }

  Widget _previewPanel({required bool isP1}) {
    return Obx(() {
      final FighterDef def = isP1 ? controller.p1 : controller.p2;
      final Color primary = Color(def.primaryColor);
      final Color secondary = Color(def.secondaryColor);
      return Card(
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[
                primary.withValues(alpha: 0.35),
                AppColors.panel,
                secondary.withValues(alpha: 0.25),
              ],
            ),
          ),
          padding: const EdgeInsets.all(16),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool narrow = constraints.maxWidth < 560;
              final Widget preview = SizedBox(
                width: narrow ? double.infinity : 240,
                height: 210,
                child: Obx(
                  () => CustomPaint(
                    painter: FighterPreviewPainter(
                      def: def,
                      frame: controller.frame.value,
                    ),
                  ),
                ),
              );
              final Widget details = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          def.name,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ),
                      if (def.isBoss)
                        const InfoBadge(
                          icon: Icons.workspace_premium,
                          label: "BOSS",
                          color: AppColors.red,
                        ),
                    ],
                  ),
                  Text(
                    def.title,
                    style: TextStyle(
                      color: Color(def.accentColor),
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(def.description, style: const TextStyle(color: AppColors.creamDim)),
                  const SizedBox(height: 10),
                  StatBar(label: "POW", value: def.stats.power, color: AppColors.red),
                  StatBar(label: "SPD", value: def.stats.speed, color: AppColors.teal),
                  StatBar(label: "HP", value: def.stats.health, color: AppColors.green),
                  StatBar(label: "RCH", value: def.stats.reach, color: AppColors.yellow),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      _moveChip("Punch", def.moves.punch),
                      _moveChip("Kick", def.moves.kick),
                      _moveChip("Special", def.moves.special),
                      _moveChip("Super", def.moves.superMove),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "“${def.moves.callout}”",
                    style: const TextStyle(
                      fontStyle: FontStyle.italic,
                      color: AppColors.creamDim,
                    ),
                  ),
                ],
              );
              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[preview, const SizedBox(height: 12), details],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  preview,
                  const SizedBox(width: 18),
                  Expanded(child: details),
                ],
              );
            },
          ),
        ),
      );
    });
  }

  Widget _moveChip(String kind, String name) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.ink.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cream.withValues(alpha: 0.18)),
      ),
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            TextSpan(
              text: "$kind: ",
              style: const TextStyle(color: AppColors.creamDim, fontSize: 12),
            ),
            TextSpan(text: name, style: const TextStyle(fontWeight: FontWeight.w900)),
          ],
        ),
      ),
    );
  }

  Widget _fighterGrid({required bool isP1}) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = constraints.maxWidth > 900
            ? 5
            : constraints.maxWidth > 600
                ? 4
                : 3;
        return Obx(() {
          final String selectedId = isP1 ? controller.p1Id.value : controller.p2Id.value;
          // Rebuild when the boss unlock state changes too.
          final bool bossUnlocked = controller.storage.bossUnlocked.value;
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: kFighters.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: columns <= 3 ? 0.78 : 0.86,
            ),
            itemBuilder: (BuildContext context, int index) {
              final FighterDef def = kFighters[index];
              final bool locked = def.isBoss && !bossUnlocked;
              final bool selected = def.id == selectedId;
              final Color accent = isP1 ? AppColors.orange : AppColors.teal;
              return Material(
                color: AppColors.panel,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => isP1 ? controller.pickP1(def) : controller.pickP2(def),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: selected
                            ? accent
                            : AppColors.cream.withValues(alpha: 0.14),
                        width: selected ? 3 : 1,
                      ),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          Color(def.primaryColor).withValues(alpha: 0.35),
                          AppColors.panel,
                        ],
                      ),
                    ),
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      children: <Widget>[
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: <Widget>[
                              CustomPaint(
                                painter: FighterPreviewPainter(def: def, frame: 12),
                              ),
                              if (locked)
                                Container(
                                  color: AppColors.ink.withValues(alpha: 0.72),
                                  alignment: Alignment.center,
                                  child: const SingleChildScrollView(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: <Widget>[
                                        Icon(Icons.lock, size: 26, color: AppColors.yellow),
                                        SizedBox(height: 2),
                                        Padding(
                                          padding: EdgeInsets.symmetric(horizontal: 4),
                                          child: Text(
                                            "Win 3 straight",
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.cream,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            def.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: selected ? accent : AppColors.cream,
                            ),
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            def.isBoss ? "Final boss" : def.title,
                            style: const TextStyle(fontSize: 11, color: AppColors.creamDim),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        });
      },
    );
  }

  Widget _ladderPreview() {
    return Obx(() {
      final List<String> ladder = controller.ladder;
      final int current = controller.initial.arcadeStage;
      return SizedBox(
        height: 118,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: ladder.length,
          separatorBuilder: (BuildContext context, int index) => const Padding(
            padding: EdgeInsets.symmetric(horizontal: 2),
            child: Icon(Icons.arrow_forward, color: AppColors.creamDim, size: 18),
          ),
          itemBuilder: (BuildContext context, int index) {
            final FighterDef def = fighterById(ladder[index]);
            final bool isCurrent = index == current;
            final bool isBoss = def.isBoss || index == ladder.length - 1;
            return Container(
              width: 104,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.panel,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isCurrent
                      ? AppColors.orange
                      : isBoss
                          ? AppColors.red.withValues(alpha: 0.7)
                          : AppColors.cream.withValues(alpha: 0.14),
                  width: isCurrent ? 3 : 1,
                ),
              ),
              child: Column(
                children: <Widget>[
                  Expanded(
                    child: CustomPaint(
                      painter: FighterPreviewPainter(def: def, frame: 12),
                      size: const Size(72, 56),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      "${index + 1}. ${def.name}",
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                    ),
                  ),
                  Text(
                    isBoss
                        ? "BOSS · HARD"
                        : arcadeDifficultyForStage(index).name.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: isBoss ? AppColors.red : AppColors.creamDim,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    });
  }

  Widget _stageRow() {
    return Obx(() {
      final String selected = controller.stageId.value;
      return SizedBox(
        height: 170,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: <Widget>[
            _stageCard(
              id: "random",
              name: "Random",
              subtitle: "Surprise me",
              selected: selected == "random",
              child: const Center(
                child: Icon(Icons.shuffle, size: 44, color: AppColors.yellow),
              ),
            ),
            ...kStages.map((StageDef stage) {
              return _stageCard(
                id: stage.id,
                name: stage.name,
                subtitle: stage.isNight ? "${stage.subtitle} · Night" : stage.subtitle,
                selected: selected == stage.id,
                child: CustomPaint(
                  painter: StagePreviewPainter(stage: stage, frame: 12),
                  size: const Size(168, 84),
                ),
              );
            }),
          ],
        ),
      );
    });
  }

  Widget _stageCard({
    required String id,
    required String name,
    required String subtitle,
    required bool selected,
    required Widget child,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Material(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => controller.pickStage(id),
          child: Container(
            width: 184,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? AppColors.orange : AppColors.cream.withValues(alpha: 0.14),
                width: selected ? 3 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SizedBox(
                  height: 84,
                  child: ClipRRect(borderRadius: BorderRadius.circular(10), child: child),
                ),
                const SizedBox(height: 6),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.creamDim),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

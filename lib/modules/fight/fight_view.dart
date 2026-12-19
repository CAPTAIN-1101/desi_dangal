import "package:desi_dangal/app/theme/app_theme.dart";
import "package:desi_dangal/game/render/game_painter.dart";
import "package:desi_dangal/modules/fight/fight_controller.dart";
import "package:desi_dangal/shared/models/match_config.dart";
import "package:desi_dangal/shared/models/move_list.dart";
import "package:desi_dangal/shared/widgets/common_widgets.dart";
import "package:flutter/material.dart";
import "package:get/get.dart";

/// Fight screen: 16:9 letterboxed canvas, HUD, touch controls, pause and
/// training overlays. All game rendering is done by [GamePainter].
class FightView extends GetView<FightController> {
  const FightView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.inkSoft,
      body: Focus(
        focusNode: controller.focusNode,
        autofocus: true,
        onKeyEvent: controller.onKeyEvent,
        onFocusChange: (bool hasFocus) {
          if (!hasFocus) controller.clearHeldKeys();
        },
        child: SafeArea(
          child: Column(
            children: <Widget>[
              _rotateHint(context),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        _canvas(),
                        _hud(context),
                        _comboPopups(),
                        _calloutBanner(),
                        _touchControls(),
                        _pauseOverlay(context),
                      ],
                    ),
                  ),
                ),
              ),
              _belowBar(context),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ canvas

  Widget _canvas() {
    return ValueListenableBuilder<int>(
      valueListenable: controller.frameNotifier,
      builder: (BuildContext context, int frame, Widget? child) {
        return CustomPaint(
          painter: GamePainter(
            engine: controller.engine,
            frame: frame,
            repaint: controller.frameNotifier,
          ),
          size: Size.infinite,
        );
      },
    );
  }

  // --------------------------------------------------------------------- HUD

  Widget _hud(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: _fighterHud(
                name: controller.p1Def.name,
                health: controller.p1Health,
                ghost: controller.p1Ghost,
                meter: controller.p1Meter,
                roundWins: controller.p1RoundWins,
                alignRight: false,
                accent: Color(controller.p1Def.primaryColor),
              ),
            ),
            const SizedBox(width: 10),
            _timerBox(),
            const SizedBox(width: 10),
            Expanded(
              child: _fighterHud(
                name: controller.p2Def.name,
                health: controller.p2Health,
                ghost: controller.p2Ghost,
                meter: controller.p2Meter,
                roundWins: controller.p2RoundWins,
                alignRight: true,
                accent: Color(controller.p2Def.primaryColor),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _timerBox() {
    return Obx(() {
      final int seconds = controller.timerSeconds.value;
      final bool urgent = seconds <= 10;
      return Container(
        width: 64,
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.ink.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: urgent ? AppColors.red : AppColors.cream.withValues(alpha: 0.5),
            width: 2,
          ),
        ),
        child: Column(
          children: <Widget>[
            Text(
              seconds.toString(),
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: urgent ? AppColors.red : AppColors.cream,
                height: 1,
              ),
            ),
            const Text(
              "TIME",
              style: TextStyle(fontSize: 9, letterSpacing: 2, color: AppColors.creamDim),
            ),
          ],
        ),
      );
    });
  }

  Widget _fighterHud({
    required String name,
    required RxDouble health,
    required RxDouble ghost,
    required RxDouble meter,
    required RxInt roundWins,
    required bool alignRight,
    required Color accent,
  }) {
    return Column(
      crossAxisAlignment: alignRight ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: alignRight ? MainAxisAlignment.end : MainAxisAlignment.start,
          children: <Widget>[
            if (!alignRight) ...<Widget>[
              _roundPips(roundWins),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                name.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                  color: AppColors.cream,
                  shadows: <Shadow>[
                    Shadow(color: accent, offset: const Offset(2, 2)),
                    const Shadow(color: Colors.black, offset: Offset(3, 3)),
                  ],
                ),
              ),
            ),
            if (alignRight) ...<Widget>[
              const SizedBox(width: 8),
              _roundPips(roundWins),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Obx(() {
          final double h = health.value;
          final Color barColor = h > 0.5
              ? AppColors.green
              : h > 0.25
                  ? AppColors.yellow
                  : AppColors.red;
          return ClipPath(
            clipper: _SlantClipper(alignRight: alignRight),
            child: Container(
              height: 20,
              color: AppColors.ink.withValues(alpha: 0.8),
              child: Stack(
                children: <Widget>[
                  // Ghost "chip" bar trailing behind recent damage.
                  Align(
                    alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: ghost.value,
                      child: Container(color: AppColors.cream.withValues(alpha: 0.85)),
                    ),
                  ),
                  Align(
                    alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: h,
                      child: Container(color: barColor),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 5),
        Obx(() {
          final double m = meter.value;
          final bool full = m >= 0.99;
          return Row(
            mainAxisAlignment: alignRight ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: <Widget>[
              if (full && !alignRight) _superReadyLabel(),
              Flexible(
                child: Container(
                  height: 12,
                  constraints: const BoxConstraints(maxWidth: 220),
                  decoration: BoxDecoration(
                    color: AppColors.ink.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: full ? AppColors.yellow : AppColors.cream.withValues(alpha: 0.35),
                      width: full ? 2 : 1,
                    ),
                    boxShadow: full
                        ? <BoxShadow>[
                            BoxShadow(
                              color: AppColors.yellow.withValues(alpha: 0.8),
                              blurRadius: 12,
                              spreadRadius: 1,
                            ),
                          ]
                        : null,
                  ),
                  child: Align(
                    alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: m,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: <Color>[AppColors.teal, AppColors.yellow],
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (full && alignRight) _superReadyLabel(),
            ],
          );
        }),
      ],
    );
  }

  Widget _superReadyLabel() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 6),
      child: Text(
        "SUPER READY!",
        style: TextStyle(
          color: AppColors.yellow,
          fontWeight: FontWeight.w900,
          fontSize: 12,
          shadows: <Shadow>[Shadow(color: Colors.black, offset: Offset(1, 1))],
        ),
      ),
    );
  }

  Widget _roundPips(RxInt roundWins) {
    return Obx(
      () => Row(
        mainAxisSize: MainAxisSize.min,
        children: List<Widget>.generate(2, (int i) {
          final bool won = i < roundWins.value;
          return Container(
            width: 13,
            height: 13,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: won ? AppColors.yellow : Colors.transparent,
              border: Border.all(color: AppColors.cream, width: 2),
            ),
          );
        }),
      ),
    );
  }

  Widget _comboPopups() {
    return Stack(
      children: <Widget>[
        Positioned(
          left: 16,
          top: 90,
          child: _comboPopup(controller.p1Combo, controller.p1ComboDamage, AppColors.orange),
        ),
        Positioned(
          right: 16,
          top: 90,
          child: _comboPopup(controller.p2Combo, controller.p2ComboDamage, AppColors.teal),
        ),
      ],
    );
  }

  Widget _comboPopup(RxInt hits, RxDouble damage, Color color) {
    return Obx(() {
      if (hits.value < 2) return const SizedBox.shrink();
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.ink.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color, width: 2),
        ),
        child: Column(
          children: <Widget>[
            Text(
              "${hits.value} HITS!",
              style: TextStyle(color: color, fontSize: 22, fontWeight: FontWeight.w900),
            ),
            Text(
              "${damage.value.round()} damage",
              style: const TextStyle(color: AppColors.creamDim, fontSize: 12),
            ),
          ],
        ),
      );
    });
  }

  Widget _calloutBanner() {
    return Positioned(
      top: 64,
      left: 16,
      right: 16,
      child: Obx(() {
        final String text = controller.callout.value;
        if (text.isEmpty) return const SizedBox.shrink();
        final bool leftSide = controller.calloutSide.value == 0;
        return Align(
          alignment: leftSide ? Alignment.centerLeft : Alignment.centerRight,
          child: Container(
          constraints: const BoxConstraints(maxWidth: 320),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.yellow,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.ink, width: 2),
          ),
          child: Text(
            "“$text”",
            style: const TextStyle(
              color: AppColors.ink,
              fontWeight: FontWeight.w900,
              fontSize: 17,
            ),
          ),
          ),
        );
      }),
    );
  }

  // ------------------------------------------------------------ touch controls

  Widget _touchControls() {
    return Obx(() {
      if (!controller.storage.touchControls.value) return const SizedBox.shrink();
      return Stack(
        children: <Widget>[
          Positioned(left: 14, bottom: 14, child: _joystick()),
          Positioned(
            right: 14,
            bottom: 14,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _touchButton("GRAB", AppColors.teal, controller.touchGrab),
                    const SizedBox(width: 10),
                    _touchButton("SUPER", AppColors.yellow, controller.touchSuper),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _touchButton("PUNCH", AppColors.orange, controller.touchPunch),
                    const SizedBox(width: 10),
                    _touchButton("KICK", AppColors.red, controller.touchKick),
                  ],
                ),
              ],
            ),
          ),
          if (controller.isLocal2p)
            Positioned(
              top: 58,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.ink.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    "Touch controls drive Player 1 — a keyboard is recommended for 2 players",
                    style: TextStyle(fontSize: 12, color: AppColors.creamDim),
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }

  Widget _joystick() {
    return _Joystick(onChanged: controller.setJoystick, onEnd: controller.clearJoystick);
  }

  Widget _touchButton(String label, Color color, RxBool state) {
    return Obx(() {
      final bool active = state.value;
      return GestureDetector(
        onTapDown: (_) => state.value = true,
        onTapUp: (_) => state.value = false,
        onTapCancel: () => state.value = false,
        child: Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: active ? 0.95 : 0.55),
            border: Border.all(color: AppColors.cream, width: active ? 3 : 2),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: active ? AppColors.ink : AppColors.cream,
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
          ),
        ),
      );
    });
  }

  // ------------------------------------------------------------------ overlays

  Widget _pauseOverlay(BuildContext context) {
    return Obx(() {
      if (!controller.paused.value) return const SizedBox.shrink();
      return Container(
        color: AppColors.ink.withValues(alpha: 0.82),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    "PAUSED",
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.displayMedium,
                  ),
                  const SizedBox(height: 18),
                  ChunkyButton(
                    label: "Resume",
                    icon: Icons.play_arrow,
                    expand: true,
                    onPressed: controller.resume,
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: controller.restart,
                    icon: const Icon(Icons.restart_alt),
                    label: const Text("Restart match"),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => _showMoveList(context),
                    icon: const Icon(Icons.menu_book_outlined),
                    label: const Text("Move list"),
                  ),
                  if (controller.isTraining) ...<Widget>[
                    const SizedBox(height: 16),
                    const Text(
                      "Training dummy",
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 8),
                    Obx(
                      () => Wrap(
                        spacing: 8,
                        children: DummyMode.values.map((DummyMode d) {
                          return ChoiceChip(
                            label: Text(d.label),
                            selected: controller.dummyMode.value == d,
                            onSelected: (_) => controller.setDummyMode(d),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: controller.restart,
                      icon: const Icon(Icons.restart_alt),
                      label: const Text("Reset positions & health"),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: controller.quitToMenu,
                    icon: const Icon(Icons.home_outlined),
                    label: const Text("Quit to main menu"),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  void _showMoveList(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.inkSoft,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text("Move list", style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 6),
                const Text(
                  "P1: A/D move · W jump · S crouch · J punch · K kick · I grab · L/Space super\n"
                  "P2: ←/→ · ↑ · ↓ · , punch · . kick · / grab · Right Shift/M super",
                  style: TextStyle(color: AppColors.creamDim, height: 1.45),
                ),
                const SizedBox(height: 14),
                ...kMoveList.map(
                  (MoveInfo move) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      "${move.input} — ${move.name}",
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    subtitle: Text(move.description),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // -------------------------------------------------------------------- chrome

  Widget _rotateHint(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final bool portraitSmall = size.height > size.width && size.width < 640;
    if (!portraitSmall) return const SizedBox.shrink();
    return Obx(() {
      if (controller.rotateHintDismissed.value) return const SizedBox.shrink();
      return Material(
        color: AppColors.panel,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: <Widget>[
              const Icon(Icons.screen_rotation_outlined, color: AppColors.yellow, size: 20),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  "Tip: rotate your phone sideways for a bigger ring. "
                  "The game still works like this!",
                  style: TextStyle(fontSize: 13),
                ),
              ),
              IconButton(
                tooltip: "Dismiss",
                onPressed: () => controller.rotateHintDismissed.value = true,
                icon: const Icon(Icons.close, size: 20),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _belowBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              controller.isTraining
                  ? "Training — pause for dummy settings & move list"
                  : "${controller.config.mode.label} · ${controller.stageDef.name}",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.creamDim, fontWeight: FontWeight.w700),
            ),
          ),
          if (controller.isTraining) ...<Widget>[
            TextButton.icon(
              onPressed: () => _showMoveList(context),
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text("Moves"),
            ),
            TextButton.icon(
              onPressed: controller.restart,
              icon: const Icon(Icons.restart_alt),
              label: const Text("Reset"),
            ),
          ],
          IconButton(
            tooltip: "Pause (Esc / P)",
            onPressed: controller.togglePause,
            icon: const Icon(Icons.pause_circle_outline, size: 30),
          ),
        ],
      ),
    );
  }
}

/// Angled health-bar clip (poster style), mirrored for player 2.
class _SlantClipper extends CustomClipper<Path> {
  const _SlantClipper({required this.alignRight});

  final bool alignRight;

  @override
  Path getClip(Size size) {
    const double slant = 14;
    if (alignRight) {
      return Path()
        ..moveTo(slant, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
    }
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width - slant, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_SlantClipper oldClipper) => oldClipper.alignRight != alignRight;
}

/// Drag joystick: reports offset from centre, springs back on release.
class _Joystick extends StatefulWidget {
  const _Joystick({required this.onChanged, required this.onEnd});

  final void Function(double dx, double dy) onChanged;
  final VoidCallback onEnd;

  @override
  State<_Joystick> createState() => _JoystickState();
}

class _JoystickState extends State<_Joystick> {
  Offset _knob = Offset.zero;
  static const double _radius = 34;

  void _update(Offset local) {
    const double centre = 56;
    Offset delta = local - const Offset(centre, centre);
    final double distance = delta.distance;
    if (distance > _radius) delta = delta * (_radius / distance);
    setState(() => _knob = delta);
    widget.onChanged(delta.dx, delta.dy);
  }

  void _reset() {
    setState(() => _knob = Offset.zero);
    widget.onEnd();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanStart: (DragStartDetails d) => _update(d.localPosition),
      onPanUpdate: (DragUpdateDetails d) => _update(d.localPosition),
      onPanEnd: (_) => _reset(),
      onPanCancel: _reset,
      child: Container(
        width: 112,
        height: 112,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.ink.withValues(alpha: 0.45),
          border: Border.all(color: AppColors.cream.withValues(alpha: 0.6), width: 2),
        ),
        child: Stack(
          children: <Widget>[
            const Center(
              child: Icon(Icons.open_with, color: AppColors.creamDim, size: 22),
            ),
            Center(
              child: Transform.translate(
                offset: _knob,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.orange.withValues(alpha: 0.85),
                    border: Border.all(color: AppColors.cream, width: 2),
                  ),
                  child: const Icon(Icons.sports_martial_arts, color: AppColors.ink),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

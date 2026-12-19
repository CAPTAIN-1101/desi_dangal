import "package:desi_dangal/app/theme/app_theme.dart";
import "package:desi_dangal/modules/help/help_controller.dart";
import "package:desi_dangal/shared/models/move_list.dart";
import "package:desi_dangal/shared/widgets/common_widgets.dart";
import "package:flutter/material.dart";
import "package:get/get.dart";

class HelpView extends GetView<HelpController> {
  const HelpView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("How to Play")),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    "First to win 2 rounds takes the match. Each round is 60 seconds — "
                    "if time runs out, whoever has more health wins the round. "
                    "Landing and taking hits fills your super meter; at full meter, "
                    "press Super for the big move.",
                    style: TextStyle(fontSize: 16, height: 1.45),
                  ),
                  const SectionHeader(title: "Controls"),
                  _controlsTable(),
                  const SectionHeader(
                    title: "Move list",
                    subtitle: "Same inputs for every fighter — the flavour is all theirs.",
                  ),
                  Card(
                    child: Column(
                      children: kMoveList
                          .map(
                            (MoveInfo move) => ListTile(
                              leading: const Icon(
                                Icons.sports_martial_arts,
                                color: AppColors.orange,
                              ),
                              title: Text(
                                "${move.input} — ${move.name}",
                                style: const TextStyle(fontWeight: FontWeight.w900),
                              ),
                              subtitle: Text(move.description),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  const SectionHeader(title: "Modes"),
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Text(
                        "• Arcade Ladder — 8 fights in a row against rising difficulty, "
                        "ending with the boss. Win to advance; lose and retry the stage.\n"
                        "• Versus CPU — one quick match; you pick the rival, stage and difficulty.\n"
                        "• Local 2 Players — two humans, one keyboard. Touch controls drive "
                        "Player 1 only, so a keyboard is recommended.\n"
                        "• Training — a dummy that stands, blocks or fights back, with "
                        "optional infinite health. Pause for dummy settings and reset.\n\n"
                        "Win 3 matches in a row in Versus or Arcade to unlock the boss "
                        "as a playable fighter. Online rooms need a backend server and "
                        "are not part of this frontend-only build yet.",
                        style: TextStyle(height: 1.5),
                      ),
                    ),
                  ),
                  const SectionHeader(title: "Tips"),
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Text(
                        "• Hold back to block — but grabs beat blocking, so keep your distance "
                        "or jump away when a rival walks in close.\n"
                        "• Forward + Punch throws your projectile. Jump over incoming ones, "
                        "or block them.\n"
                        "• Sweeps (Down + Kick) knock rivals down. Rush (Forward + Kick) "
                        "closes distance fast — don't whiff it into a punish.\n"
                        "• Save the super for when it will finish the round, or spend it "
                        "early to swing momentum. Watch the glowing SUPER READY meter.\n"
                        "• On a phone, rotate sideways for a bigger ring and use the "
                        "joystick + PUNCH/KICK/GRAB/SUPER buttons.",
                        style: TextStyle(height: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(Icons.info_outline, color: AppColors.teal),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              "All fighters are original, fictional characters. "
                              "This is cartoon slapstick — please don't imitate the "
                              "moves in real life. No real persons, parties or "
                              "politicians are depicted.",
                              style: TextStyle(color: AppColors.creamDim, height: 1.4),
                            ),
                          ),
                        ],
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

  Widget _controlsTable() {
    Widget header(String text) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Text(text, style: const TextStyle(fontWeight: FontWeight.w900)),
        );
    Widget cell(String text) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Text(text, style: const TextStyle(height: 1.3)),
        );

    const List<List<String>> rows = <List<String>>[
      <String>["Move", "A / D", "← / →", "Joystick ◀ ▶"],
      <String>["Jump", "W", "↑", "Joystick ▲"],
      <String>["Crouch", "S", "↓", "Joystick ▼"],
      <String>["Punch", "J", ",  (comma)", "PUNCH button"],
      <String>["Kick", "K", ".  (period)", "KICK button"],
      <String>["Grab", "I", "/  (slash)", "GRAB button"],
      <String>["Super", "L or Space", "Right Shift or M", "SUPER button"],
      <String>["Block", "Hold A/D away", "Hold ←/→ away", "Joystick away"],
      <String>["Pause", "Esc or P", "Esc or P", "Pause button"],
    ];

    return Card(
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStatePropertyAll<Color>(
            AppColors.orange.withValues(alpha: 0.18),
          ),
          columns: <DataColumn>[
            DataColumn(label: header("Action")),
            DataColumn(label: header("Player 1")),
            DataColumn(label: header("Player 2")),
            DataColumn(label: header("Touch (P1)")),
          ],
          rows: rows
              .map(
                (List<String> r) => DataRow(
                  cells: r.map((String c) => DataCell(cell(c))).toList(),
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

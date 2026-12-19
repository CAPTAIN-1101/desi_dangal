import 'package:desi_dangal/app/routes/app_routes.dart';
import 'package:desi_dangal/data/fighters.dart';
import 'package:desi_dangal/main.dart';
import 'package:desi_dangal/shared/models/match_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('select view shows fighter body and pins FIGHT bar to bottom', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const DesiDangalApp());
    await tester.pump(const Duration(milliseconds: 50));

    Get.offAllNamed<void>(
      AppRoutes.select,
      arguments: MatchConfig(
        mode: GameMode.versus,
        p1Id: kFighters[0].id,
        p2Id: kFighters[1].id,
        stageId: 'random',
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Body must take real space instead of being crushed by bottomNavigationBar.
    final Size scrollSize = tester.getSize(find.byType(SingleChildScrollView).first);
    expect(scrollSize.height, greaterThan(450));

    // FIGHT! bar must sit near the bottom edge (not floating mid-screen).
    final Offset fightPos = tester.getTopLeft(find.text('FIGHT!'));
    expect(fightPos.dy, greaterThan(600));

    // Choosing a different fighter updates the matchup summary.
    await tester.ensureVisible(find.text('Pehelwan Paaji').first);
    await tester.tap(find.text('Pehelwan Paaji').first);
    await tester.pump();
    expect(find.textContaining('Pehelwan Paaji  VS'), findsOneWidget);

    Get.deleteAll(force: true);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}

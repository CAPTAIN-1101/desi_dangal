import "package:desi_dangal/shared/services/fight_orientation.dart";
import "package:desi_dangal/shared/widgets/force_landscape.dart";
import "package:flutter/foundation.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";

/// Records the size it is given and has a button pinned to its top-left.
Widget _probe(ValueListenable<bool> enabled, ValueChanged<Size> onSize, VoidCallback onTap) {
  return MaterialApp(
    builder: (BuildContext context, Widget? child) =>
        ForceLandscape(enabled: enabled, child: child!),
    home: Builder(
      builder: (BuildContext context) {
        onSize(MediaQuery.sizeOf(context));
        return Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: ElevatedButton(onPressed: onTap, child: const Text("PUNCH")),
          ),
        );
      },
    ),
  );
}

void main() {
  void setScreen(WidgetTester tester, Size logical) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = logical;
    addTearDown(tester.view.reset);
  }

  bool rotated(WidgetTester tester) =>
      tester.widget<RotatedBox>(find.byType(RotatedBox)).quarterTurns == 1;

  testWidgets("during a fight, a portrait phone sees a landscape screen and taps still hit",
      (WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    setScreen(tester, const Size(390, 844));

    Size? seen;
    int taps = 0;
    await tester.pumpWidget(_probe(ValueNotifier<bool>(true), (Size s) => seen = s, () => taps++));

    expect(seen, const Size(844, 390));
    expect(rotated(tester), isTrue);

    // The app's top-left corner is drawn at the screen's top-right.
    final Rect button = tester.getRect(find.text("PUNCH"));
    expect(button.center.dx, greaterThan(390 / 2));
    expect(button.center.dy, lessThan(844 / 2));

    await tester.tap(find.text("PUNCH"));
    expect(taps, 1);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets("outside a fight, a portrait phone stays portrait", (WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    setScreen(tester, const Size(390, 844));

    Size? seen;
    await tester.pumpWidget(_probe(ValueNotifier<bool>(false), (Size s) => seen = s, () {}));

    expect(seen, const Size(390, 844));
    expect(rotated(tester), isFalse);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets("switching rotation on and off keeps the screen's state", (WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    setScreen(tester, const Size(390, 844));
    final ValueNotifier<bool> enabled = ValueNotifier<bool>(false);

    await tester.pumpWidget(_probe(enabled, (_) {}, () {}));
    final NavigatorState before = tester.state<NavigatorState>(find.byType(Navigator));

    enabled.value = true;
    await tester.pump();
    expect(rotated(tester), isTrue);
    enabled.value = false;
    await tester.pump();
    expect(rotated(tester), isFalse);

    expect(tester.state<NavigatorState>(find.byType(Navigator)), same(before));
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets("landscape phone and narrow desktop window are never rotated", (WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    setScreen(tester, const Size(844, 390));
    await tester.pumpWidget(_probe(ValueNotifier<bool>(true), (_) {}, () {}));
    expect(rotated(tester), isFalse);

    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    setScreen(tester, const Size(390, 844));
    await tester.pumpWidget(_probe(ValueNotifier<bool>(true), (_) {}, () {}));
    await tester.pump();
    expect(rotated(tester), isFalse);
    debugDefaultTargetPlatformOverride = null;
  });

  test("overlapping fights (fight → result → fight) stay in landscape until the last closes", () {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(FightOrientation.active.value, isFalse);
    FightOrientation.enter(); // fight 1
    FightOrientation.enter(); // fight 2 opens before fight 1 is disposed
    FightOrientation.exit(); // fight 1 disposed
    expect(FightOrientation.active.value, isTrue);
    FightOrientation.exit(); // fight 2 closed
    expect(FightOrientation.active.value, isFalse);
    FightOrientation.exit(); // extra exit is harmless
    expect(FightOrientation.active.value, isFalse);
  });
}

import "dart:ui" as ui;

import "package:desi_dangal/data/fighters.dart";
import "package:desi_dangal/data/stages.dart";
import "package:desi_dangal/game/engine/engine.dart";
import "package:desi_dangal/game/render/game_painter.dart";
import "package:desi_dangal/game/render/lighting/glow.dart";
import "package:desi_dangal/game/render/stage_painter.dart";
import "package:desi_dangal/shared/models/graphics_quality.dart";
import "package:flutter/foundation.dart";
import "package:flutter/painting.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("glow alpha is capped however bright the source", () {
    expect(glowAlpha(0), 0);
    expect(glowAlpha(1000), lessThanOrEqualTo(kMaxGlowAlpha));
    expect(glowAlpha(2), greaterThan(glowAlpha(1)));
  });

  test("each stage has glow sources; the stadium has its floodlights", () {
    for (final StageDef s in kStages) {
      expect(stageGlowSpots(s, 0), isNotEmpty);
    }
    final List<GlowSpot> st = stageGlowSpots(stageById("cricket-stadium"), 0);
    expect(st.where((GlowSpot g) => g.center == const Offset(86, 112)), hasLength(1));
  });

  test("the railway headlamp only glows while the train passes", () {
    bool hasLamp(int f) =>
        stageGlowSpots(stageById("railway-platform"), f).any((GlowSpot g) => g.center.dy == 396);
    expect(hasLamp(100), isTrue);
    expect(hasLamp(600), isFalse);
  });

  test("projectiles and supers glow", () {
    final MatchEngine e = MatchEngine(p1Def: kFighters[0], p2Def: kFighters[1], stage: kStages.first);
    expect(engineGlowSpots(e), isEmpty);
    e.p1.state = FighterState.superMove;
    expect(engineGlowSpots(e), hasLength(1));
  });

  test("quality parse defaults to high", () {
    expect(GraphicsQuality.parse(null), GraphicsQuality.high);
    expect(GraphicsQuality.parse("garbage"), GraphicsQuality.high);
    expect(GraphicsQuality.parse("low"), GraphicsQuality.low);
  });

  test("game painter paints every stage at both qualities", () {
    for (final StageDef s in kStages) {
      for (final GraphicsQuality q in GraphicsQuality.values) {
        final MatchEngine e = MatchEngine(p1Def: kFighters[0], p2Def: kFighters[1], stage: s);
        final ui.PictureRecorder rec = ui.PictureRecorder();
        GamePainter(engine: e, frame: 40, repaint: ValueNotifier<int>(0), quality: q)
            .paint(Canvas(rec), const Size(844, 390));
        expect(rec.endRecording(), isNotNull);
      }
    }
  });
}

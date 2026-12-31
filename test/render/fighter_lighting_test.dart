import "dart:ui" as ui;

import "package:desi_dangal/data/fighters.dart";
import "package:desi_dangal/data/stages.dart";
import "package:desi_dangal/game/engine/engine.dart";
import "package:desi_dangal/game/render/fighter_painter.dart";
import "package:desi_dangal/game/render/lighting/stage_lighting.dart";
import "package:flutter/painting.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("every fighter paints under every stage's lights without errors", () {
    for (final FighterDef def in kFighters) {
      for (final StageDef stage in kStages) {
        for (final int facing in <int>[1, -1]) {
          for (final FighterState st in <FighterState>[FighterState.idle, FighterState.knockdown]) {
            final FighterEntity f = FighterEntity(def: def, x: 480, facing: facing)
              ..y = 460
              ..state = st;
            final ui.PictureRecorder rec = ui.PictureRecorder();
            paintFighter(Canvas(rec), f, 30, lighting: lightingFor(stage));
            expect(rec.endRecording(), isNotNull);
          }
        }
      }
    }
  });
}

import "dart:ui" as ui;

import "package:desi_dangal/data/fighters.dart";
import "package:desi_dangal/data/stages.dart";
import "package:desi_dangal/game/engine/engine.dart";
import "package:desi_dangal/game/render/fighter_painter.dart";
import "package:desi_dangal/game/render/lighting/shadows.dart";
import "package:desi_dangal/game/render/lighting/stage_lighting.dart";
import "package:desi_dangal/game/render/lighting/vec3.dart";
import "package:flutter/painting.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("a point on the ground casts onto itself", () {
    expect(projectToGround(const Offset(300, 460), 460, const Vec3(0.8, 0.4, 0.4)), const Offset(300, 460));
  });

  test("shadow falls away from the light, further for higher points", () {
    const Vec3 fromRight = Vec3(0.8, 0.5, 0.3);
    final Offset low = projectToGround(const Offset(300, 440), 460, fromRight);
    final Offset high = projectToGround(const Offset(300, 300), 460, fromRight);
    expect(low.dx, lessThan(300));
    expect(high.dx, lessThan(low.dx));
    expect(high.dy, lessThan(460)); // light in front pushes the shadow back (up the screen)
  });

  test("grazing light cannot throw a shadow off to infinity", () {
    final Offset p = projectToGround(const Offset(300, 260), 460, const Vec3(1, 0.001, 0));
    expect(p.dx.isFinite, isTrue);
    expect((p.dx - 300).abs(), lessThanOrEqualTo(2.2 * 200 + 1e-6));
  });

  test("shadows stay on the floor: at most 8px back, at most 1.4x height sideways", () {
    // Low sunset light from front-right, like Capital Chowk.
    final Offset head = projectToGround(const Offset(480, 310), 460, const Vec3(0.85, 0.35, 0.4));
    expect(head.dy, greaterThanOrEqualTo(460 - 8));
    expect((head.dx - 480).abs(), lessThanOrEqualTo(1.4 * 150 + 1e-6));
  });

  test("blur grows with height and softness", () {
    expect(shadowBlurSigma(0, 1), lessThan(shadowBlurSigma(150, 1)));
    expect(shadowBlurSigma(150, 2), closeTo(2 * shadowBlurSigma(150, 1), 1e-9));
  });

  test("airborne and knocked-down fighters paint soft shadows without errors", () {
    for (final FighterState st in <FighterState>[FighterState.jump, FighterState.knockdown, FighterState.ko]) {
      final FighterEntity f = FighterEntity(def: kFighters.first, x: 480, facing: -1)
        ..y = 330
        ..state = st;
      final ui.PictureRecorder rec = ui.PictureRecorder();
      paintFighter(Canvas(rec), f, 12, lighting: lightingFor(stageById("cricket-stadium")), softShadows: true);
      expect(rec.endRecording(), isNotNull);
    }
  });

  test("cast shadows paint for every stage, including no capsules", () {
    for (final StageDef s in kStages) {
      final ui.PictureRecorder rec = ui.PictureRecorder();
      final Canvas canvas = Canvas(rec);
      paintCastShadows(canvas, const <ShadowCapsule>[ShadowCapsule(Offset(480, 400), Offset(480, 460), 12)],
          460, lightingFor(s));
      paintCastShadows(canvas, const <ShadowCapsule>[], 460, lightingFor(s));
      expect(rec.endRecording(), isNotNull);
    }
  });
}

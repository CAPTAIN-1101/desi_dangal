import "package:desi_dangal/data/stages.dart";
import "package:desi_dangal/game/render/lighting/stage_lighting.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("every stage has lighting; the stadium has two floodlight keys", () {
    for (final StageDef s in kStages) {
      expect(lightingFor(s).rig.keys, isNotEmpty);
    }
    expect(lightingFor(stageById("cricket-stadium")).rig.keys, hasLength(2));
  });

  test("unknown stage falls back to studio", () {
    const StageDef odd = StageDef(
      id: "nope",
      name: "",
      subtitle: "",
      skyTop: 0,
      skyBottom: 0,
      sunColor: 0,
      farColor: 0,
      midColor: 0,
      groundColor: 0,
      accentColor: 0,
      prop: StageProp.chowk,
    );
    expect(identical(lightingFor(odd), StageLighting.studio), isTrue);
  });

  test("mirrored flips every light's x and nothing else", () {
    final StageLighting l = lightingFor(stageById("railway-platform"));
    final StageLighting m = l.mirrored();
    for (int i = 0; i < l.rig.keys.length; i++) {
      expect(m.rig.keys[i].dir.x, -l.rig.keys[i].dir.x);
      expect(m.rig.keys[i].dir.y, l.rig.keys[i].dir.y);
      expect(m.rig.keys[i].dir.z, l.rig.keys[i].dir.z);
      expect(m.rig.keys[i].intensity, l.rig.keys[i].intensity);
    }
    expect(m.rig.rim.dir.x, -l.rig.rim.dir.x);
    expect(m.rig.wetness, l.rig.wetness);
    expect(m.shadowOpacity, l.shadowOpacity);
    expect(m.shadowSoftness, l.shadowSoftness);
  });

  test("sunset key comes from the right (sun is drawn on the right)", () {
    expect(lightingFor(stageById("capital-chowk")).rig.keys.first.dir.x, greaterThan(0));
  });

  test("the monsoon market is wet with soft, faint shadows", () {
    final StageLighting m = lightingFor(stageById("monsoon-market"));
    expect(m.rig.wetness, 0.6);
    expect(m.shadowOpacity, 0.35);
    expect(m.shadowSoftness, 2.0);
  });
}

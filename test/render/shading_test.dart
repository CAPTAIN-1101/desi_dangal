import "package:desi_dangal/game/render/lighting/shading.dart";
import "package:desi_dangal/game/render/lighting/surface_material.dart";
import "package:desi_dangal/game/render/lighting/vec3.dart";
import "package:flutter/painting.dart";
import "package:flutter_test/flutter_test.dart";

const LightRig rig = LightRig(
  keys: <Light>[Light(Vec3(1, 0.3, 0.5), Color(0xFFFFFFFF), 2.0)],
  rim: Light(Vec3(-1, 0, -0.5), Color(0xFFFFFFFF), 0.0),
  ambientSky: Color(0xFF404040),
  ambientGround: Color(0xFF202020),
);

double lum(Color c) => 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;

Vec3 halfVector() => (const Vec3(1, 0.3, 0.5).normalized() + const Vec3(0, 0, 1)).normalized();

void main() {
  test("surface facing the light is brighter than surface facing away", () {
    final Color lit = shade(const Color(0xFF808080), SurfaceMaterials.cotton, const Vec3(1, 0, 0.3), rig);
    final Color dark = shade(const Color(0xFF808080), SurfaceMaterials.cotton, const Vec3(-1, 0, 0.3), rig);
    expect(lum(lit), greaterThan(lum(dark) + 0.2));
  });

  test("metal highlight takes the metal's colour; plastic highlight stays white", () {
    final Vec3 h = halfVector();
    final Color gold = shade(const Color(0xFFD4A537), SurfaceMaterials.metal, h, rig);
    final Color gloss = shade(const Color(0xFFD4A537), SurfaceMaterials.glass, h, rig);
    expect(gold.r - gold.b, greaterThan(0.25));
    expect(gloss.r - gloss.b, lessThan(gold.r - gold.b));
  });

  test("smooth surface has a brighter, tighter highlight than rough", () {
    final Vec3 h = halfVector();
    const Vec3 off = Vec3(0.2, 0.1, 1);
    const Color c = Color(0xFF303030);
    expect(lum(shade(c, SurfaceMaterials.glass, h, rig)),
        greaterThan(lum(shade(c, SurfaceMaterials.cotton, h, rig))));
    expect(lum(shade(c, SurfaceMaterials.glass, off, rig)),
        lessThan(lum(shade(c, SurfaceMaterials.glass, h, rig)) - 0.2));
  });

  test("skin's shadow side is warmer than cotton's", () {
    const Vec3 terminator = Vec3(-0.15, 0, 1);
    const Color c = Color(0xFFB07850);
    final Color skin = shade(c, SurfaceMaterials.skin, terminator, rig);
    final Color cloth = shade(c, SurfaceMaterials.cotton, terminator, rig);
    expect(skin.r - skin.b, greaterThan(cloth.r - cloth.b));
  });

  test("filmic is 0 at 0, monotonic, and never reaches past 1", () {
    expect(filmic(0), 0);
    double prev = 0;
    for (double x = 0.1; x < 50; x *= 1.5) {
      expect(filmic(x), greaterThan(prev));
      prev = filmic(x);
    }
    expect(filmic(1000), lessThanOrEqualTo(1.0));
  });

  test("cylinderStops runs lit edge to dark edge with no NaN", () {
    final List<Color> s =
        cylinderStops(const Color(0xFF3060C0), SurfaceMaterials.cotton, rig, const Offset(1, 0));
    expect(s, hasLength(5));
    expect(lum(s.first), greaterThan(lum(s.last)));
    for (final Color c in s) {
      expect(c.r.isNaN || c.g.isNaN || c.b.isNaN, isFalse);
    }
  });

  test("ovalStops runs brightest point to silhouette", () {
    final List<Color> s = ovalStops(const Color(0xFF3060C0), SurfaceMaterials.cotton, rig);
    expect(s, hasLength(5));
    expect(lum(s.first), greaterThan(lum(s.last)));
  });

  test("wetness makes highlights sharper", () {
    final Vec3 h = halfVector();
    const LightRig wet = LightRig(
      keys: <Light>[Light(Vec3(1, 0.3, 0.5), Color(0xFFFFFFFF), 2.0)],
      rim: Light(Vec3(-1, 0, -0.5), Color(0xFFFFFFFF), 0),
      ambientSky: Color(0xFF404040),
      ambientGround: Color(0xFF202020),
      wetness: 1,
    );
    expect(lum(shade(const Color(0xFF303030), SurfaceMaterials.leather, h, wet)),
        greaterThan(lum(shade(const Color(0xFF303030), SurfaceMaterials.leather, h, rig))));
  });
}

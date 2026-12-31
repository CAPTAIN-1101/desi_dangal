# Material Lighting, Soft Shadows and HDR Glow Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fighters are lit by per-stage lights through physically based materials. They cast soft, contact-hardening shadows, and bright sources glow (HDR bloom). A High/Low graphics setting with auto-downgrade keeps phones smooth.

**Architecture:**
- **Shading (CPU, per frame).** A small pure-Dart shading library (`lib/game/render/lighting/`) evaluates a simplified PBR model: wrap diffuse, normalized Blinn-Phong specular from roughness, Schlick Fresnel, sheen, subsurface tint, and a filmic tone curve. It turns each painted part's cross-section into gradient colours, so the existing 2D painters keep their shapes and only their colours are computed.
- **Shadows.** Shadows are capsules from the fighter skeleton, projected onto the ground per key light and blurred more with height.
- **HDR glow.** Glow comes from emissive "glow spots" drawn in two blurred layers with `BlendMode.screen`. Screen blending gives a soft shoulder instead of clipping. No custom fragment shaders and no per-frame `toImage`: both are costly and fragile on phone browsers.

**Tech Stack:** Flutter 3.47 (Dart ≥3.3), `dart:ui` canvas, GetX, shared_preferences, flutter_test. No new dependencies.

**Spec:** `docs/superpowers/specs/2027-01-01-pbr-lighting-design.md`

## Global Constraints

- No real 3D: art stays 2D painted (CustomPaint); lighting is computed onto it.
- No new image or texture assets; no new packages in `pubspec.yaml`.
- No gameplay change: files under `lib/game/engine/` are not modified; hitboxes, timing, poses and arena layout unchanged.
- Must build for web, Android and iOS: no `dart:html`; no platform-only APIs without conditional import.
- Stage backgrounds get glow on their light sources but are not re-shaded with materials.
- Low quality = new materials and per-stage lights, today's single soft oval shadow, no glow layers, today's white super-flash rect.
- Default quality High; auto-switch to Low when a fight runs below 45 fps for 3 s, remembered in storage.
- Character-select preview uses `StageLighting.studio`.
- Run tests with `flutter test`. `test/widget_test.dart` is a stale template that already fails; leave it alone.

## Review Focus

- A fighter facing left is drawn through `canvas.scale(-1, 1)`. It must still be lit from the same world side as a right-facing fighter (Task 2 `mirrored` test; Task 3 uses it).
- Pausing, switching browser tabs, or a single long frame must not trigger the auto-downgrade (Task 6 monitor tests).
- A jumping or knocked-down fighter's shadow stays on the ground. It gets lighter and blurrier with height and never produces NaN geometry (Task 4 tests).
- Many glow sources at once (a super, sparks and stadium floodlights) must not wash fighters to white: glow alpha is capped (Task 5 test).
- Players who already have saved settings (no quality key) or a corrupt value get High (Task 6 test).

---

### Task 1: Materials and shading math

**Files:**
- Create: `lib/game/render/lighting/vec3.dart`
- Create: `lib/game/render/lighting/surface_material.dart`
- Create: `lib/game/render/lighting/shading.dart`
- Test: `test/render/shading_test.dart`

**Interfaces:**
- Produces:
  - `class Vec3 { const Vec3(this.x, this.y, this.z); final double x, y, z; Vec3 normalized(); double dot(Vec3 o); Vec3 operator +(Vec3 o); Vec3 operator *(double s); }`
    - Axes: x right, y **up**, z toward the viewer.
  - `class SurfaceMaterial { const SurfaceMaterial({required double roughness, double metallic = 0, double sheen = 0, double subsurface = 0}); }`
  - `abstract final class SurfaceMaterials { static const SurfaceMaterial skin, cotton, leather, metal, glass, hair; }`

    | Material | roughness | metallic | sheen | subsurface |
    |---|---|---|---|---|
    | skin | 0.55 | 0 | 0.10 | 0.60 |
    | cotton | 0.85 | 0 | 0.35 | 0 |
    | leather | 0.40 | 0 | 0 | 0 |
    | metal | 0.25 | 1 | 0 | 0 |
    | glass | 0.15 | 0 | 0 | 0 |
    | hair | 0.50 | 0 | 0.20 | 0 |

  - `double filmic(double x)`: ACES fit (Narkowicz) `x*(2.51x+0.03)/(x*(2.43x+0.59)+0.14)`, clamped to [0,1].
  - `class Light { const Light(this.dir, this.color, this.intensity); final Vec3 dir; final Color color; final double intensity; }`: `dir` points from the surface toward the light (normalized at use).
  - `class LightRig { const LightRig({required this.keys, required this.rim, required this.ambientSky, required this.ambientGround, this.ambientIntensity = 0.5, this.wetness = 0, this.exposure = 1}); final List<Light> keys; final Light rim; final Color ambientSky, ambientGround; final double ambientIntensity, wetness, exposure; }`
  - `Color shade(Color albedo, SurfaceMaterial m, Vec3 normal, LightRig rig)`: returns a display (sRGB) colour, alpha copied from `albedo`.
  - `List<Color> cylinderStops(Color albedo, SurfaceMaterial m, LightRig rig, Offset across, {int samples = 5})`
    - `across` is a screen-space unit vector (y down) pointing from the part's centre line toward the lit edge.
    - Returns colours from the lit edge (t=+1) to the far edge (t=−1).
  - `List<Color> ovalStops(Color albedo, SurfaceMaterial m, LightRig rig, {int samples = 5})`: colours from the brightest point to the silhouette.
  - `Alignment ovalHighlight(LightRig rig)`: `Alignment(L.x*0.5, -L.y*0.5)` of the strongest key light.

The shading algorithm (the tests don't determine it):

```text
lin(c) = sRGB→linear per channel (pow 2.2 is fine); srgb(v) = linear→sRGB
a = lin(albedo); V = (0,0,1); N = normal.normalized()
r = m.roughness * (1 - 0.4 * rig.wetness)           // wet streets are glossier
shin = clamp(2 / max(r^4, 1e-4) - 2, 1, 2048)
F0 = mix(0.04, a, m.metallic)
sum = mix(lin(ambientGround), lin(ambientSky), N.y*0.5+0.5) * a * (1-m.metallic) * ambientIntensity
for each key light (L = dir.normalized(), c = lin(color)*intensity):
  ndl = N·L
  wrap = m.subsurface * 0.5
  diff = max(0, (ndl + wrap) / (1 + wrap))
  scatter = m.subsurface * max(0, diff - max(ndl,0)) * lin(0xFFC0442C)   // warm light bleeding into the shadow side
  H = (L+V).normalized(); ndh = max(0, N·H); vdh = max(0, V·H)
  F = F0 + (1-F0) * (1-vdh)^5
  spec = F * ((shin+8)/(8π)) * ndh^shin * max(ndl,0)
  sheen = m.sheen * (1 - max(N.z,0))^3 * max(0, ndl + 0.5)
  sum += c * (diff * a * (1-m.metallic) + scatter * a + spec + sheen)
rim: Lr = rim.dir.normalized()
  sum += lin(rim.color)*rim.intensity * (1-max(N.z,0))^3 * max(0, N.x*Lr.x + N.y*Lr.y)
out = srgb(filmic(channel * exposure)) per channel
```

Cross-section normals: for `t` in `[+1 … −1]` (`samples` evenly spaced), take `N = (across.dx*t, -across.dy*t, sqrt(1-t²))`. The y is flipped because screen y points down. `ovalStops` samples `samples` normals on the great arc from the peak normal `(L+V).normalized()` to the silhouette point opposite the light, `(-L.x, -L.y, 0).normalized()`.

- [ ] **Step 1: Write the failing tests**

```dart
// test/render/shading_test.dart
const LightRig rig = LightRig(
  keys: <Light>[Light(Vec3(1, 0.3, 0.5), Color(0xFFFFFFFF), 2.0)],
  rim: Light(Vec3(-1, 0, -0.5), Color(0xFFFFFFFF), 0.0),
  ambientSky: Color(0xFF404040), ambientGround: Color(0xFF202020),
);
double lum(Color c) => 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;

test("surface facing the light is brighter than surface facing away", () {
  final Color lit = shade(const Color(0xFF808080), SurfaceMaterials.cotton, const Vec3(1, 0, 0.3), rig);
  final Color dark = shade(const Color(0xFF808080), SurfaceMaterials.cotton, const Vec3(-1, 0, 0.3), rig);
  expect(lum(lit), greaterThan(lum(dark) + 0.2));
});
test("metal highlight takes the metal's colour; plastic highlight stays white", () {
  final Vec3 h = (const Vec3(1, 0.3, 0.5).normalized() + const Vec3(0, 0, 1)).normalized();
  final Color gold = shade(const Color(0xFFD4A537), SurfaceMaterials.metal, h, rig);
  final Color gloss = shade(const Color(0xFFD4A537), SurfaceMaterials.glass, h, rig);
  expect(gold.r - gold.b, greaterThan(0.25));
  expect(gloss.r - gloss.b, lessThan(gold.r - gold.b));
});
test("smooth surface has a brighter, tighter highlight than rough", () {
  final Vec3 h = (const Vec3(1, 0.3, 0.5).normalized() + const Vec3(0, 0, 1)).normalized();
  const Vec3 off = Vec3(0.2, 0.1, 1);
  const Color c = Color(0xFF303030);
  expect(lum(shade(c, SurfaceMaterials.glass, h, rig)), greaterThan(lum(shade(c, SurfaceMaterials.cotton, h, rig))));
  expect(lum(shade(c, SurfaceMaterials.glass, off, rig)), lessThan(lum(shade(c, SurfaceMaterials.glass, h, rig)) - 0.2));
});
test("skin's shadow side is warmer than cotton's", () {
  const Vec3 terminator = Vec3(-0.15, 0, 1);
  const Color c = Color(0xFFB07850);
  final Color skin = shade(c, SurfaceMaterials.skin, terminator, rig);
  final Color cloth = shade(c, SurfaceMaterials.cotton, terminator, rig);
  expect(skin.r - skin.b, greaterThan(cloth.r - cloth.b));
});
test("filmic is 0 at 0, monotonic, and never reaches 1", () {
  expect(filmic(0), 0);
  double prev = 0;
  for (double x = 0.1; x < 50; x *= 1.5) { expect(filmic(x), greaterThan(prev)); prev = filmic(x); }
  expect(filmic(1000), lessThanOrEqualTo(1.0));
});
test("cylinderStops runs lit edge to dark edge with no NaN", () {
  final List<Color> s = cylinderStops(const Color(0xFF3060C0), SurfaceMaterials.cotton, rig, const Offset(1, 0));
  expect(s, hasLength(5));
  expect(lum(s.first), greaterThan(lum(s.last)));
  for (final Color c in s) { expect(c.r.isNaN || c.g.isNaN || c.b.isNaN, isFalse); }
});
test("wetness makes highlights sharper", () {
  final Vec3 h = (const Vec3(1, 0.3, 0.5).normalized() + const Vec3(0, 0, 1)).normalized();
  const LightRig wet = LightRig(keys: <Light>[Light(Vec3(1, 0.3, 0.5), Color(0xFFFFFFFF), 2.0)],
      rim: Light(Vec3(-1, 0, -0.5), Color(0xFFFFFFFF), 0), ambientSky: Color(0xFF404040),
      ambientGround: Color(0xFF202020), wetness: 1);
  expect(lum(shade(const Color(0xFF303030), SurfaceMaterials.leather, h, wet)),
      greaterThan(lum(shade(const Color(0xFF303030), SurfaceMaterials.leather, h, rig))));
});
```

- [ ] **Step 2: Run them and see them fail**

Run: `flutter test test/render/shading_test.dart`
Expected: compile errors (`Vec3`, `shade`… not defined).

- [ ] **Step 3: Implement `vec3.dart`, `surface_material.dart` and `shading.dart`**

Use the interfaces and algorithm above.

- [ ] **Step 4: Run the tests and see them pass**

Run: `flutter test test/render/shading_test.dart`
Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add lib/game/render/lighting test/render/shading_test.dart
git commit -m "feat(render): add PBR-style material shading library"
```

---

### Task 2: Per-stage lights

**Files:**
- Create: `lib/game/render/lighting/stage_lighting.dart`
- Test: `test/render/stage_lighting_test.dart`

**Interfaces:**
- Consumes: `LightRig`, `Light`, `Vec3` (Task 1); `StageDef` (`lib/data/stages.dart`).
- Produces:
  - `class StageLighting { const StageLighting({required this.rig, this.shadowOpacity = 0.55, this.shadowSoftness = 1.0}); final LightRig rig; final double shadowOpacity, shadowSoftness; static const StageLighting studio; StageLighting mirrored(); }`
    - `mirrored()` negates `x` of every key and rim `dir`.
  - `StageLighting lightingFor(StageDef stage)`: matches on `stage.id`; unknown ids get `studio`.

Values (colours are ARGB, directions are un-normalized `Vec3(x, y-up, z-toward-viewer)`):

| id | keys (dir · colour · intensity) | rim (dir · colour · int) | ambient sky / ground · int | extra |
|---|---|---|---|---|
| studio | (0.5,0.6,0.65) · 0xFFFFF4DE · 1.8 | (−0.8,0.2,−0.4) · 0xFFBFDFFF · 0.7 | 0xFF8A8FA0 / 0xFF4A4038 · 0.6 | — |
| capital-chowk | (0.85,0.35,0.4) · 0xFFFFB074 · 2.4 | (−0.9,0.2,−0.4) · 0xFF8F7BFF · 0.9 | 0xFF6A4A8C / 0xFF5A3A2E · 0.55 | — |
| monsoon-market | (0.2,0.9,0.45) · 0xFFDCE6EE · 1.3 | (−0.6,0.3,−0.5) · 0xFF9FD8D2 · 0.5 | 0xFF8FA4B0 / 0xFF3C4A52 · 0.9 | wetness 0.6, shadowOpacity 0.35, shadowSoftness 2.0 |
| railway-platform | (0.6,0.7,0.4) · 0xFFB8C8FF · 1.4; (−0.7,0.5,0.5) · 0xFFFFC46B · 1.1 | (0.0,0.6,−0.6) · 0xFF7986CB · 0.7 | 0xFF3A4590 / 0xFF2E2A33 · 0.5 | — |
| cricket-stadium | (−0.55,0.8,0.35) · 0xFFFFF6E0 · 1.5; (0.55,0.8,0.35) · 0xFFFFF6E0 · 1.5 | (0.0,0.9,−0.5) · 0xFFFFFFFF · 0.6 | 0xFF1C2340 / 0xFF2E5A2E · 0.45 | — |

- [ ] **Step 1: Write the failing tests**

```dart
test("every stage has lighting; the stadium has two floodlight keys", () {
  for (final StageDef s in kStages) { expect(lightingFor(s).rig.keys, isNotEmpty); }
  expect(lightingFor(stageById("cricket-stadium")).rig.keys, hasLength(2));
});
test("unknown stage falls back to studio", () {
  const StageDef odd = StageDef(id: "nope", name: "", subtitle: "", skyTop: 0, skyBottom: 0, sunColor: 0,
      farColor: 0, midColor: 0, groundColor: 0, accentColor: 0, prop: StageProp.chowk);
  expect(identical(lightingFor(odd), StageLighting.studio), isTrue);
});
test("mirrored flips every light's x and nothing else", () {
  final StageLighting l = lightingFor(stageById("railway-platform"));
  final StageLighting m = l.mirrored();
  for (int i = 0; i < l.rig.keys.length; i++) {
    expect(m.rig.keys[i].dir.x, -l.rig.keys[i].dir.x);
    expect(m.rig.keys[i].dir.y, l.rig.keys[i].dir.y);
    expect(m.rig.keys[i].dir.z, l.rig.keys[i].dir.z);
  }
  expect(m.rig.rim.dir.x, -l.rig.rim.dir.x);
  expect(m.shadowOpacity, l.shadowOpacity);
});
test("sunset key comes from the right (sun is drawn on the right)", () {
  expect(lightingFor(stageById("capital-chowk")).rig.keys.first.dir.x, greaterThan(0));
});
```

- [ ] **Step 2: Run them and see them fail**

Run: `flutter test test/render/stage_lighting_test.dart`
Expected: compile errors.

- [ ] **Step 3: Implement `stage_lighting.dart` with the table above**

- [ ] **Step 4: Run them and see them pass**

Run: `flutter test test/render/stage_lighting_test.dart`
Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add lib/game/render/lighting/stage_lighting.dart test/render/stage_lighting_test.dart
git commit -m "feat(render): add per-stage light rigs"
```

---

### Task 3: Relight the fighters through materials

**Files:**
- Modify: `lib/game/render/fighter_painter.dart`
- Modify: `lib/game/render/game_painter.dart` (pass lighting; `FighterPreviewPainter` uses studio)
- Test: `test/render/fighter_lighting_test.dart`

**Interfaces:**
- Consumes: Task 1 (`shade`, `cylinderStops`, `ovalStops`, `ovalHighlight`, `SurfaceMaterials`); Task 2 (`StageLighting`, `lightingFor`, `mirrored`).
- Produces:
  - `void paintFighter(Canvas canvas, FighterEntity f, int frame, {double yaw = 0.0, StageLighting lighting = StageLighting.studio, bool softShadows = false})`.
  - `softShadows` is wired in Task 4. Here it's accepted and ignored, so it must default to false.

Changes, in order:

1. **Lighting context.**
   - Add a file-private `_Lit` holding the active `StageLighting`. Set it at the top of `paintFighter`: use `lighting.mirrored()` when `f.facing < 0`, because the body is drawn inside `canvas.scale(facing, 1)`. Restore studio at the end.
   - Turn the constants `_shadowTint`, `_warmLight` and `_coolRim` into getters derived from it:
     - `_warmLight`: the strongest key colour lerped 50% toward white.
     - `_coolRim`: the rim colour.
     - `_shadowTint`: the ground ambient colour darkened 70% toward 0xFF0A0810.
   - This relights all 87 existing `_lighten/_darken/_rim/_skinShadow` detail uses at once.
2. **`_shadedOval`.**
   - Replace `bool isSkin` with `SurfaceMaterial material = SurfaceMaterials.cotton`.
   - Gradient colours come from `ovalStops(base, material, rig)`, with stops spaced evenly and the centre at `ovalHighlight(rig)`.
   - The rim arc is centred on the side the rim light comes from (angle `atan2(-rim.y, rim.x)`), with alpha `rim * rimLight.intensity`.
   - Drop the `lightX` and `lightY` params.
3. **`_muscleLimb`.**
   - Replace `bool isSkin` with `material`.
   - Choose the across-normal `n` by its sign against the strongest key light's screen direction `(L.x, -L.y)`. Today it's hard-coded as `n.dx*0.68 - n.dy*0.72`.
   - The linear gradient uses `cylinderStops(base, material, rig, n)`.
   - The specular ridge colour is `shade` at the peak normal, with alpha `0.35 * (1 - material.roughness)`.
4. **Call sites.**
   - Every `isSkin: true` becomes `material: SurfaceMaterials.skin`.
   - Shoes in `_drawLeg3D` use `leather`.
   - Lenses in `_glasses3D` use `glass`; the frames use `metal`.
   - Watch, kada and bangle in `_drawArm3D` (around "wristwatch / kada / bangle") use `metal`.
   - The gold zari border, bandhgala trim and brooch in `_drawOutfitDetails` use `metal`.
   - Hair in `_drawHairAndAccessory3D` uses `hair`.
   - The torso fill gradient in `_drawTorso3D` (the 5-colour shader starting `_rim(_darken(primary, 0.28), 0.48)`) uses `cylinderStops(primary, SurfaceMaterials.cotton, rig, Offset(1, 0))`, keeping its geometry.
5. **Callers.**
   - `GamePainter.paint` computes `final StageLighting lighting = lightingFor(stage);` once and passes it to both `paintFighter` calls.
   - `FighterPreviewPainter` passes `lighting: StageLighting.studio`.

- [ ] **Step 1: Write the failing test**

```dart
// Paints every fighter, on every stage, facing both ways, standing and knocked down.
test("every fighter paints under every stage's lights without errors", () {
  for (final FighterDef def in kFighters) {
    for (final StageDef stage in kStages) {
      for (final int facing in <int>[1, -1]) {
        for (final FighterState st in <FighterState>[FighterState.idle, FighterState.knockdown]) {
          final FighterEntity f = FighterEntity(def: def, x: 480, facing: facing)..y = 460..state = st;
          final ui.PictureRecorder rec = ui.PictureRecorder();
          paintFighter(Canvas(rec), f, 30, lighting: lightingFor(stage));
          expect(rec.endRecording(), isNotNull);
        }
      }
    }
  }
});
```

(`kFighters` is the full fighter list in `lib/data/fighters.dart`, boss included.)

- [ ] **Step 2: Run it and see it fail**

Run: `flutter test test/render/fighter_lighting_test.dart`
Expected: compile error, because there's no `lighting:` parameter yet.

- [ ] **Step 3: Apply changes 1 to 5**

- [ ] **Step 4: Run the full suite**

Run: `flutter test test/render test/engine_test.dart test/select_view_test.dart test/force_landscape_test.dart`
Expected: all pass. `flutter analyze lib` shows no new warnings or errors beyond the 8 existing `prefer_const_constructors` infos.

- [ ] **Step 5: Commit**

```bash
git add lib/game/render/fighter_painter.dart lib/game/render/game_painter.dart test/render/fighter_lighting_test.dart
git commit -m "feat(render): light fighters through materials and per-stage rigs"
```

---

### Task 4: Soft cast shadows

**Files:**
- Create: `lib/game/render/lighting/shadows.dart`
- Modify: `lib/game/render/fighter_painter.dart` (build capsules from the skeleton; branch on `softShadows`)
- Test: `test/render/shadows_test.dart`

**Interfaces:**
- Consumes: `Vec3`, `StageLighting` (Tasks 1 and 2).
- Produces:
  - `class ShadowCapsule { const ShadowCapsule(this.a, this.b, this.radius); final Offset a, b; final double radius; }`: arena coordinates (already offset by fighter x and facing).
  - `Offset projectToGround(Offset p, double groundY, Vec3 lightDir)`
  - `double shadowBlurSigma(double height, double softness)`: `(1.2 + 0.045 * height) * softness`.
  - `void paintCastShadows(Canvas canvas, List<ShadowCapsule> capsules, double groundY, StageLighting lighting)`

Projection (the tests pin its direction, not its exact form):

```text
h = groundY - p.dy; if h <= 0 return Offset(p.dx, groundY)
L = lightDir.normalized(); ly = max(L.y, 0.25)       // keep low suns sane
dx = clamp(-L.x / ly * h, -2.2*h, 2.2*h)
dy = -(L.z / ly) * h * 0.18                          // ground strip is foreshortened
return Offset(p.dx + dx, groundY + dy)
```

Painting, per key light:
- Open one `saveLayer` with alpha `shadowOpacity * key.intensity / Σintensity` and colour 0xFF0A0810.
- For each capsule, draw a round-capped line from the projected `a` to the projected `b`, with width `radius * 2 * 0.55`. Use `MaskFilter.blur(BlurStyle.normal, shadowBlurSigma(avg height of a and b, shadowSoftness))`.
- Restore.

Overlapping capsules merge inside the layer instead of double-darkening.

In `paintFighter`:
- With `softShadows: true`, replace the radial-oval floor shadow with `paintCastShadows(...)`.
- Capsules are the skeleton's thigh, shin, upper arm, forearm (near and far), the torso (neck to hip, radius 22) and the head (radius 15), mapped as `fx + facing * local.dx, fy + local.dy`.
- Keep the existing contact-AO foot patches in both modes.
- With `softShadows: false`, the code stays exactly as today.

- [ ] **Step 1: Write the failing tests**

```dart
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
test("blur grows with height and softness", () {
  expect(shadowBlurSigma(0, 1), lessThan(shadowBlurSigma(150, 1)));
  expect(shadowBlurSigma(150, 2), closeTo(2 * shadowBlurSigma(150, 1), 1e-9));
});
test("airborne and knocked-down fighters paint soft shadows without errors", () {
  for (final FighterState st in <FighterState>[FighterState.jump, FighterState.knockdown, FighterState.ko]) {
    final FighterEntity f = FighterEntity(def: kFighters.first, x: 480, facing: -1)..y = 330..state = st;
    final ui.PictureRecorder rec = ui.PictureRecorder();
    paintFighter(Canvas(rec), f, 12, lighting: lightingFor(stageById("cricket-stadium")), softShadows: true);
    expect(rec.endRecording(), isNotNull);
  }
});
```

- [ ] **Step 2: Run them and see them fail**

Run: `flutter test test/render/shadows_test.dart`
Expected: compile errors.

- [ ] **Step 3: Implement `shadows.dart` and the `paintFighter` branch**

- [ ] **Step 4: Run them and see them pass**

Run: `flutter test test/render`
Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add lib/game/render/lighting/shadows.dart lib/game/render/fighter_painter.dart test/render/shadows_test.dart
git commit -m "feat(render): soft contact-hardening cast shadows per key light"
```

---

### Task 5: HDR glow and exposure flash

**Files:**
- Create: `lib/game/render/lighting/glow.dart`
- Modify: `lib/game/render/stage_painter.dart` (export `stageGlowSpots`; extract shared position helpers)
- Modify: `lib/game/render/game_painter.dart` (add `quality`, collect and paint glow)
- Test: `test/render/glow_test.dart`

**Interfaces:**
- Consumes: `filmic` (Task 1); `lightingFor` (Task 2); `paintFighter(... softShadows:)` (Task 4); `GraphicsQuality` (created here, used by Task 6).
- Produces:
  - `enum GraphicsQuality { high, low; static GraphicsQuality parse(String? s) }` in `lib/shared/models/graphics_quality.dart`: returns `low` only for `"low"`, otherwise `high`.
  - `class GlowSpot { const GlowSpot(this.center, this.radius, this.color, this.intensity); final Offset center; final double radius; final Color color; final double intensity; }`: intensity is linear and may exceed 1.
  - `const double kMaxGlowAlpha = 0.85;`
  - `double glowAlpha(double intensity)` → `filmic(intensity) * kMaxGlowAlpha`.
  - `void paintGlow(Canvas canvas, Rect bounds, List<GlowSpot> spots, {double flash = 0})`
  - `List<GlowSpot> stageGlowSpots(StageDef stage, int frame)` (in `stage_painter.dart`)
  - `List<GlowSpot> engineGlowSpots(MatchEngine engine)` (in `glow.dart`)
  - `GamePainter({..., GraphicsQuality quality = GraphicsQuality.high})`

`paintGlow`:
- Layer 1: `saveLayer(bounds, Paint()..blendMode = BlendMode.screen..imageFilter = ImageFilter.blur(sigmaX: 6, sigmaY: 6))`. Draw each spot as a filled circle of radius `radius * 0.45` in `color` with alpha `glowAlpha(intensity)`, then restore.
- Layer 2: the same with blur 18, radius `radius * 1.0` and alpha `* 0.6`.
- If `flash > 0`, draw `bounds` in white with alpha `min(flash, 0.42)` and `BlendMode.screen`.

Stage spots (arena coordinates):

| stage | spots (centre · radius · colour · intensity) |
|---|---|
| chowk | sun (800,108) · 110 · sunColor · 2.2; lamps at `_lampPos(238)`, `_lampPos(722)` = (268,292), (692,292) · 38 · sunColor · 1.3 × `_lampFlicker(x, frame)` |
| market | each lantern at `_lanternPos(row, i, frame)` (rows 0–1, i 0–15) · 20 · its festive colour · 0.9 |
| railway | sun disc (800,108) · 90 · sunColor · 1.6; train headlamp when `frame % 900 < 470` at `(_trainX(frame) + 3*212 + 68, 396)` · 46 · 0xFFFFF3C4 · 2.4 |
| stadium | floodlight banks (86,112), (874,112) · 70 · 0xFFFFF3C4 · 2.6 at night, else 1.3; big-screen star (480,186) · 40 · sunColor · 1.0 |

Extract `_lampPos`, `_lampFlicker`, `_lanternPos` and `_trainX` from the existing drawing code (`_lampPost`, the market lantern loop, `_paintRailway`). The drawing and the glow then share one formula and can't drift apart.

Engine spots:
- Each projectile: (x,y) · 26 · its colour · 2.0.
- Particles of kind spark, aura, ring or star: (x,y) · size×2 · its colour · 1.5 × life/maxLife.
- Each fighter in `FighterState.superMove`: (x, y−90) · 70 · `def.accentColor` · 1.8.

In `GamePainter.paint`, inside the same scaled arena transform:
- **High:** call `paintFighter(..., softShadows: true)`, then after particles call `paintGlow(canvas, arenaRect, [...stageGlowSpots, ...engineGlowSpots], flash: hitStop flash)`. That replaces the white super-flash rect.
- **Low:** `softShadows: false`, no glow, and today's white rect.

- [ ] **Step 1: Write the failing tests**

```dart
test("glow alpha is capped however bright the source", () {
  expect(glowAlpha(0), 0);
  expect(glowAlpha(1000), lessThanOrEqualTo(kMaxGlowAlpha));
  expect(glowAlpha(2), greaterThan(glowAlpha(1)));
});
test("each stage has glow sources; the stadium has its floodlights", () {
  for (final StageDef s in kStages) { expect(stageGlowSpots(s, 0), isNotEmpty); }
  final List<GlowSpot> st = stageGlowSpots(stageById("cricket-stadium"), 0);
  expect(st.where((GlowSpot g) => g.center == const Offset(86, 112)), hasLength(1));
});
test("the railway headlamp only glows while the train passes", () {
  bool hasLamp(int f) => stageGlowSpots(stageById("railway-platform"), f).any((GlowSpot g) => g.center.dy == 396);
  expect(hasLamp(100), isTrue);
  expect(hasLamp(600), isFalse);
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
      GamePainter(engine: e, frame: 40, repaint: ValueNotifier<int>(0), quality: q).paint(Canvas(rec), const Size(844, 390));
      expect(rec.endRecording(), isNotNull);
    }
  }
});
```


- [ ] **Step 2: Run them and see them fail**

Run: `flutter test test/render/glow_test.dart`
Expected: compile errors.

- [ ] **Step 3: Implement `graphics_quality.dart`, `glow.dart`, `stageGlowSpots` and the `GamePainter` changes**

- [ ] **Step 4: Run them and see them pass**

Run: `flutter test test/render`
Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add lib/game/render lib/shared/models/graphics_quality.dart test/render/glow_test.dart
git commit -m "feat(render): HDR glow layers and exposure flash on High quality"
```

---

### Task 6: Graphics setting and auto-downgrade

**Files:**
- Modify: `lib/shared/services/storage_service.dart`
- Modify: `lib/modules/settings/settings_controller.dart`, `lib/modules/settings/settings_view.dart`
- Create: `lib/modules/fight/frame_rate_monitor.dart`
- Modify: `lib/modules/fight/fight_controller.dart`, `lib/modules/fight/fight_view.dart`
- Test: `test/frame_rate_monitor_test.dart`, `test/graphics_setting_test.dart`

**Interfaces:**
- Consumes: `GraphicsQuality` (Task 5); `GamePainter(quality:)` (Task 5).
- Produces:
  - `StorageService.graphicsQuality: Rx<GraphicsQuality>`, persisted under key `dd_graphics_quality` (value `.name`) and loaded with `GraphicsQuality.parse`.
  - `Future<void> StorageService.setGraphicsQuality(GraphicsQuality q)`
  - `class FrameRateMonitor { FrameRateMonitor({double minFps = 45, Duration window = const Duration(seconds: 3), Duration warmup = const Duration(seconds: 2)}); bool addFrame(Duration delta); void reset(); }`
    - `addFrame` returns true exactly once: the first time a full `window` of frames, collected after `warmup`, averages below `minFps`.
    - A delta over 250 ms (tab switch, breakpoint) clears the current window without counting.

Wiring:
- Settings:
  - Add a `SwitchListTile` in the same card as touch controls.
  - Title: "High-quality graphics".
  - Subtitle: "Realistic lighting, soft shadows and glow. Turn off if fights stutter."
  - The value is `graphicsQuality == high`.
- `FightController._onTick`:
  - While not paused and quality is high, feed the tick delta to a `FrameRateMonitor`.
  - On `true`, call `storage.setGraphicsQuality(GraphicsQuality.low)` and `Get.snackbar("Smoother graphics", "Switched to standard graphics for smoother play. You can change it in Settings.")`.
  - Call `reset()` on pause and resume.
- `FightView._canvas` passes `quality: controller.storage.graphicsQuality.value` to `GamePainter`. It's read each frame inside the existing `ValueListenableBuilder`, so no `Obx` is needed.

- [ ] **Step 1: Write the failing tests**

```dart
// test/frame_rate_monitor_test.dart
const Duration slow = Duration(milliseconds: 33); // ~30 fps
const Duration fast = Duration(microseconds: 16667);
int framesFor(Duration total, Duration d) => total.inMicroseconds ~/ d.inMicroseconds + 1;

test("steady 60 fps never downgrades", () {
  final FrameRateMonitor m = FrameRateMonitor();
  for (int i = 0; i < 60 * 20; i++) { expect(m.addFrame(fast), isFalse); }
});
test("sustained 30 fps downgrades once, after warmup + window", () {
  final FrameRateMonitor m = FrameRateMonitor();
  int fired = 0; int firstAt = -1;
  for (int i = 0; i < 30 * 20; i++) { if (m.addFrame(slow)) { fired++; firstAt = i; } }
  expect(fired, 1);
  expect(firstAt, greaterThanOrEqualTo(framesFor(const Duration(seconds: 5), slow) - 2));
});
test("a tab switch (one huge frame) does not downgrade", () {
  final FrameRateMonitor m = FrameRateMonitor();
  for (int i = 0; i < 200; i++) { m.addFrame(fast); }
  expect(m.addFrame(const Duration(seconds: 8)), isFalse);
  for (int i = 0; i < 60 * 10; i++) { expect(m.addFrame(fast), isFalse); }
});
test("a brief hitch inside a good window does not downgrade", () {
  final FrameRateMonitor m = FrameRateMonitor();
  for (int i = 0; i < 60 * 3; i++) { m.addFrame(fast); }
  for (int i = 0; i < 10; i++) { expect(m.addFrame(slow), isFalse); }
  for (int i = 0; i < 60 * 6; i++) { expect(m.addFrame(fast), isFalse); }
});

// test/graphics_setting_test.dart
test("old installs and corrupt values load as High; Low persists", () async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  expect((await StorageService().init()).graphicsQuality.value, GraphicsQuality.high);
  SharedPreferences.setMockInitialValues(<String, Object>{"dd_graphics_quality": "ultra"});
  expect((await StorageService().init()).graphicsQuality.value, GraphicsQuality.high);
  final StorageService s = await StorageService().init();
  await s.setGraphicsQuality(GraphicsQuality.low);
  expect((await SharedPreferences.getInstance()).getString("dd_graphics_quality"), "low");
});
```

- [ ] **Step 2: Run them and see them fail**

Run: `flutter test test/frame_rate_monitor_test.dart test/graphics_setting_test.dart`
Expected: compile errors.

- [ ] **Step 3: Implement the storage field, monitor, settings switch and fight wiring**

- [ ] **Step 4: Run everything**

Run: `flutter test test/render test/frame_rate_monitor_test.dart test/graphics_setting_test.dart test/engine_test.dart test/select_view_test.dart test/force_landscape_test.dart && flutter analyze lib`
Expected: all tests pass; analyze shows only the 8 existing infos.

- [ ] **Step 5: Commit**

```bash
git add lib/shared/services/storage_service.dart lib/modules/settings lib/modules/fight test/frame_rate_monitor_test.dart test/graphics_setting_test.dart
git commit -m "feat: graphics quality setting with automatic downgrade on slow devices"
```

---

### Task 7: See it and measure it

**Files:** none in the repo. Scripts and screenshots go in the session scratchpad.

- [ ] **Step 1: Build**

Run: `flutter build web --release`
Expected: `✓ Built build/web`.

- [ ] **Step 2: Screenshot every stage at High and Low**

- Serve `build/web` locally.
- Use the existing scratchpad puppeteer script (phone viewport 844×390, mobile UA, mouse clicks).
- Start a Versus fight on each stage, switching quality in Settings between runs.
- Check by eye against the anti-goals:
  - Fighters read clearly against each background.
  - Sunset light comes from the right.
  - The stadium shows two faint shadows.
  - Glow doesn't white out fighters.
  - The street-colour character is intact.

- [ ] **Step 3: Measure frame rate**

- In the same script, enable CDP `Emulation.setCPUThrottlingRate({rate: 4})` as a mid-range-phone proxy.
- Count `requestAnimationFrame` calls over 5 s mid-fight, once at High and once at Low.
- Pass: Low ≥ 55 fps. High ≥ 45 fps.
- If High misses, report the numbers to Mohit before tuning (glow blur radii and capsule count are the first knobs).

- [ ] **Step 4: Report**

Show Mohit the screenshots (one per stage at High, one Low for comparison) and the fps numbers.

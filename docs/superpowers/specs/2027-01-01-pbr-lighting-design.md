# Design: material-based lighting, soft shadows and HDR glow

Status: approved by Mohit (2027-01-01) · Size: project (rendering layer)

## Intent

Make Desi Dangal look premium, for players and for reviewers of the
project's application. Fighters and arenas should look physically lit:
materials react to light the way real ones do (PBR, physically based
rendering), shadows are soft, and bright light sources glow (HDR). The game
must still run smoothly on the low-end phones the project promises to
support.

## Goals

- **Materials.** Every fighter part has a material that decides how it
  reacts to light:
  - skin: soft, with a warm glow where light passes through (subsurface)
  - cotton (kurtas and other cloth): matte, with a slight sheen
  - shoes and leather: semi-gloss
  - gold, chains, glasses, buckles: metal, with sharp highlights tinted by
    the stage's colours
- **Lights per stage.** Each arena has its own key light, rim light and
  ambient light:
  - Capital Chowk: low orange sunset from the side
  - Monsoon Market: soft overcast light, wet highlights
  - Railway Platform: cool moonlight plus warm yellow platform lamps
  - Cricket Stadium: white floodlights from above, giving several faint
    shadows

  A fighter should look like it belongs in each arena.
- **Soft shadows.** Fighters cast shadows across the ground, pointing away
  from the light. A shadow is sharp at the feet and blurs with distance
  (contact hardening). Feet get a dark contact patch where they meet the
  floor (contact ambient occlusion).
- **HDR glow.**
  - Bright sources glow past white: the sun or moon, floodlights, lamps,
    fireballs and other projectiles, super moves and hit sparks.
  - A filmic tone curve finishes the frame.
  - A super hit gives a brief bright exposure flash.
- **Graphics setting.** Settings offers High and Low. Low keeps weak phones
  smooth.

## Non-goals

- No real 3D: no 3D models, meshes or 3D engine. The art stays 2D painted
  (CustomPaint), and the lighting is computed onto it.
- No new image or texture assets. Everything is still drawn in code.
- No gameplay change. Hitboxes, timing, poses and the arena layout stay
  the same.

## Anti-goals (failure even if it "works")

- The fight drops below a smooth frame rate on a mid-range Android phone
  in a browser on High, or on a low-end phone on Low.
- Fighters stop being readable: silhouettes muddy, the two fighters blend
  into the background, or the HUD and touch controls get washed out by
  glow.
- The look becomes generic or grey "realistic" and loses the game's
  colourful street character.

## Constraints (found in the code)

- **Rendering.**
  - Fighters (`lib/game/render/fighter_painter.dart`, ~2,560 lines) are
    gradient-shaded 2D shapes with a faked 3D yaw projection.
  - Lighting is baked in as one fixed warm key light and one cool rim
    colour (`_lighten`, `_darken`, `_rim`, `_skinShadow`).
  - Shading primitives are `_shadedOval`, `_muscleLimb` and the torso
    gradients.
  - Stages (`stage_painter.dart`) draw at fixed coordinates in a 960×540
    arena.
  - `game_painter.dart` composes stage, fighters, projectiles, particles
    and the banner.
- **8-bit canvas.** Flutter's canvas stores colours as 8-bit, so true
  floating-point HDR isn't available. HDR is approximated: emissive
  sources go to a separate glow layer, that layer is bloomed, and it's
  combined with the scene through a filmic tone curve.
- **Platforms.** The game ships mainly as a web app on phone browsers, and
  must also build for Android and iOS. Flutter fragment shaders
  (`FragmentProgram`) work on web and native. The project doesn't use any
  yet.
- **Stage data.** `StageDef` (`lib/data/stages.dart`) holds colours only.
  Per-stage lighting needs new data.
- **Character select.** The fighter preview on the select screen
  (`FighterPreviewPainter`) uses the same fighter painter.

## Approaches considered

1. **The look of PBR on the existing 2D art (chosen).**
   - Each primitive's gradient is computed by evaluating a simplified
     physically based model across its cross-section: wrap diffuse,
     roughness-controlled specular, Fresnel rim, and sheen or subsurface
     where relevant. Inputs are the part's material and the stage's
     lights.
   - Soft shadows are projected, blurred silhouettes.
   - HDR is an emissive glow layer plus a GPU post-processing pass
     (bloom, tone curve, exposure).
   - Keeps all existing art and gameplay, and cost stays close to today's.
2. **Rebuild in real 3D.** 3D models and a 3D renderer with true PBR.
   Most realistic, but it's a rewrite of the game, needs model assets, and
   is too heavy for low-end phones. Rejected.
3. **Post-processing only.** Add glow and a tone curve on top and leave
   the materials alone. Cheap, but it delivers neither materials nor
   per-stage lighting. Rejected as not what was asked.

## Decided

- Approach 1, with the material set, per-stage lights, shadow behaviour,
  HDR glow and High/Low setting described in Goals.

## Builder's calls (marked so Mohit can correct them)

- **What Low means.** Low drops the expensive parts: the GPU glow and tone
  pass, and blurred multi-layer cast shadows (replaced by today's single
  soft oval). It keeps the new materials and per-stage lighting, which
  cost about the same as today's gradients. *(The approved wording said
  "Low keeps today's look". Keeping a second copy of the old shading would
  double the painter code for little speed gain.)*
- **Default setting.** High. If a fight runs well below 60 fps for a few
  seconds, the game switches to Low and remembers it. Players can switch
  back in Settings.
- **Select screen.** The character-select preview uses the same materials
  under a neutral studio light.
- **Stage scenery.** Stage backgrounds get the glow treatment for their
  light sources (sun, moon, lamps, floodlights) and the overall tone
  curve. They are not re-shaded with materials: they're scenery, and
  re-shading 1,360 lines of background art gives little visible gain.
- **Builder's choice.** Exact light directions, colours, intensities and
  material values; shader details; how emissive draws are routed to the
  glow layer.

import "package:desi_dangal/data/stages.dart";
import "package:desi_dangal/game/render/lighting/shading.dart";
import "package:desi_dangal/game/render/lighting/vec3.dart";
import "package:flutter/painting.dart";

/// How a stage lights the fighters, and how their shadows look.
class StageLighting {
  const StageLighting({
    required this.rig,
    this.shadowOpacity = 0.55,
    this.shadowSoftness = 1.0,
  });

  final LightRig rig;
  final double shadowOpacity;

  /// Multiplies shadow blur (overcast light gives softer shadows).
  final double shadowSoftness;

  /// Neutral light for the character-select preview (close to the original
  /// look: warm key from front-upper-right, cool rim from behind-left).
  static const StageLighting studio = StageLighting(
    rig: LightRig(
      keys: <Light>[Light(Vec3(0.5, 0.6, 0.65), Color(0xFFFFF4DE), 1.8)],
      rim: Light(Vec3(-0.8, 0.2, -0.4), Color(0xFFBFDFFF), 0.7),
      ambientSky: Color(0xFF8A8FA0),
      ambientGround: Color(0xFF4A4038),
      ambientIntensity: 0.6,
    ),
  );

  /// The same lights seen in a horizontally mirrored drawing (fighters
  /// facing left are painted through `canvas.scale(-1, 1)`).
  StageLighting mirrored() {
    Light flip(Light l) => Light(Vec3(-l.dir.x, l.dir.y, l.dir.z), l.color, l.intensity);
    return StageLighting(
      rig: LightRig(
        keys: rig.keys.map(flip).toList(growable: false),
        rim: flip(rig.rim),
        ambientSky: rig.ambientSky,
        ambientGround: rig.ambientGround,
        ambientIntensity: rig.ambientIntensity,
        wetness: rig.wetness,
        exposure: rig.exposure,
      ),
      shadowOpacity: shadowOpacity,
      shadowSoftness: shadowSoftness,
    );
  }
}

const StageLighting _capitalChowk = StageLighting(
  rig: LightRig(
    keys: <Light>[Light(Vec3(0.85, 0.35, 0.4), Color(0xFFFFB074), 2.4)],
    rim: Light(Vec3(-0.9, 0.2, -0.4), Color(0xFF8F7BFF), 0.9),
    ambientSky: Color(0xFF6A4A8C),
    ambientGround: Color(0xFF5A3A2E),
    ambientIntensity: 0.55,
  ),
);

const StageLighting _monsoonMarket = StageLighting(
  rig: LightRig(
    keys: <Light>[Light(Vec3(0.2, 0.9, 0.45), Color(0xFFDCE6EE), 1.3)],
    rim: Light(Vec3(-0.6, 0.3, -0.5), Color(0xFF9FD8D2), 0.5),
    ambientSky: Color(0xFF8FA4B0),
    ambientGround: Color(0xFF3C4A52),
    ambientIntensity: 0.9,
    wetness: 0.6,
  ),
  shadowOpacity: 0.35,
  shadowSoftness: 2.0,
);

const StageLighting _railwayPlatform = StageLighting(
  rig: LightRig(
    keys: <Light>[
      Light(Vec3(0.6, 0.7, 0.4), Color(0xFFB8C8FF), 1.4),
      Light(Vec3(-0.7, 0.5, 0.5), Color(0xFFFFC46B), 1.1),
    ],
    rim: Light(Vec3(0.0, 0.6, -0.6), Color(0xFF7986CB), 0.7),
    ambientSky: Color(0xFF3A4590),
    ambientGround: Color(0xFF2E2A33),
    ambientIntensity: 0.5,
  ),
);

const StageLighting _cricketStadium = StageLighting(
  rig: LightRig(
    keys: <Light>[
      Light(Vec3(-0.55, 0.8, 0.35), Color(0xFFFFF6E0), 1.5),
      Light(Vec3(0.55, 0.8, 0.35), Color(0xFFFFF6E0), 1.5),
    ],
    rim: Light(Vec3(0.0, 0.9, -0.5), Color(0xFFFFFFFF), 0.6),
    ambientSky: Color(0xFF1C2340),
    ambientGround: Color(0xFF2E5A2E),
    ambientIntensity: 0.45,
  ),
);

/// The lights for [stage]; unknown stages get [StageLighting.studio].
StageLighting lightingFor(StageDef stage) => switch (stage.id) {
      "capital-chowk" => _capitalChowk,
      "monsoon-market" => _monsoonMarket,
      "railway-platform" => _railwayPlatform,
      "cricket-stadium" => _cricketStadium,
      _ => StageLighting.studio,
    };

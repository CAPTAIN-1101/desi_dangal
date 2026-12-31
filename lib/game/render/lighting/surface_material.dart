/// How a surface reacts to light (a small physically based parameter set).
class SurfaceMaterial {
  const SurfaceMaterial({
    required this.roughness,
    this.metallic = 0,
    this.sheen = 0,
    this.subsurface = 0,
  });

  /// 0 = mirror-smooth (tight, bright highlight), 1 = fully matte.
  final double roughness;

  /// 1 = metal: no diffuse colour, highlight tinted by the base colour.
  final double metallic;

  /// Soft grazing-angle glow of fabric fibres.
  final double sheen;

  /// Light bleeding into the shadow side, tinted warm (skin).
  final double subsurface;
}

abstract final class SurfaceMaterials {
  static const SurfaceMaterial skin =
      SurfaceMaterial(roughness: 0.55, sheen: 0.10, subsurface: 0.60);
  static const SurfaceMaterial cotton = SurfaceMaterial(roughness: 0.85, sheen: 0.35);
  static const SurfaceMaterial leather = SurfaceMaterial(roughness: 0.40);
  static const SurfaceMaterial metal = SurfaceMaterial(roughness: 0.25, metallic: 1);
  static const SurfaceMaterial glass = SurfaceMaterial(roughness: 0.15);
  static const SurfaceMaterial hair = SurfaceMaterial(roughness: 0.50, sheen: 0.20);
}

/// Rendering quality. High adds soft cast shadows and HDR glow; Low keeps
/// the material lighting but skips those to stay smooth on weak phones.
enum GraphicsQuality {
  high,
  low;

  /// Saved setting → quality. Anything but "low" (missing, old installs,
  /// corrupt values) is High.
  static GraphicsQuality parse(String? s) => s == "low" ? GraphicsQuality.low : GraphicsQuality.high;
}

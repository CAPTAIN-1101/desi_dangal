/// A travelling projectile (chai splash, bouncer ball, chappal...).
///
/// Coordinates are arena pixels (960x540 logical space); [y] is the
/// projectile's centre height.
class Projectile {
  double x;
  double y;

  /// Horizontal velocity in pixels per frame (sign = direction).
  double vx;

  /// Index of the fighter who fired it: 0 for p1, 1 for p2.
  int ownerIndex;

  /// Damage on a clean hit (already scaled by the owner's power).
  double damage;

  /// ARGB colour int for rendering.
  int color;

  /// Frames remaining before the projectile fizzles out.
  int lifeFrames;

  /// Set when the projectile hits, is blocked, clashes, or expires;
  /// the engine removes dead projectiles each frame.
  bool dead;

  Projectile({
    required this.x,
    required this.y,
    required this.vx,
    required this.ownerIndex,
    required this.damage,
    required this.color,
    this.lifeFrames = 110,
    this.dead = false,
  });
}

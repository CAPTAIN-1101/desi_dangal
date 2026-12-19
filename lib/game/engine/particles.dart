/// Cosmetic particles spawned by the engine on hits, blocks, landings
/// and KOs. Pure data — the renderer decides how each kind looks.
library;

/// Visual flavour of a particle.
enum ParticleKind { spark, dust, shield, aura, star, ring }

class GameParticle {
  double x;
  double y;
  double vx;
  double vy;

  /// Frames remaining / total frames of life.
  int life;
  int maxLife;

  /// ARGB colour int for rendering.
  int color;

  /// Base size in pixels (renderer may scale by [t]).
  double size;

  ParticleKind kind;

  GameParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.maxLife,
    required this.color,
    required this.size,
    required this.kind,
  });

  /// Life fraction remaining: 1.0 at spawn, 0.0 when dead.
  /// Handy for fading/shrinking in the renderer.
  double get t =>
      maxLife <= 0 ? 0 : (life / maxLife).clamp(0.0, 1.0).toDouble();
}

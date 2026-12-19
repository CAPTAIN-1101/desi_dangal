/// One-shot gameplay events emitted by the engine for audio/HUD.
///
/// The engine queues events as they happen; the game loop drains them
/// once per frame via `MatchEngine.drainEvents()` and plays sounds or
/// flashes accordingly. Events never affect gameplay.
library;

enum GameEventType {
  punchHit,
  kickHit,
  whiff,
  block,
  jump,
  land,
  grab,
  throwHit,
  hurt,
  superCharge,
  superBlast,
  ko,
  roundStart,
  fight,
  cheer,
  projectile,
}

class GameEvent {
  final GameEventType type;

  /// Which fighter caused the event: 0 for p1, 1 for p2.
  /// For round-level events (roundStart, fight, cheer) this is the
  /// relevant fighter where one exists, otherwise 0.
  final int playerIndex;

  const GameEvent(this.type, this.playerIndex);
}

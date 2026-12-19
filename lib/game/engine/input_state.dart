/// One frame of input for one fighter.
///
/// The UI (keyboard / touch buttons) and the AI both produce these;
/// the engine only ever reads them. Buttons are level-triggered here —
/// the engine derives "pressed this frame" edges from the previous
/// frame's input, so callers simply report what is currently held.
class InputState {
  bool left;
  bool right;
  bool up;
  bool down;
  bool punch;
  bool kick;
  bool grab;
  bool superBtn;

  InputState({
    this.left = false,
    this.right = false,
    this.up = false,
    this.down = false,
    this.punch = false,
    this.kick = false,
    this.grab = false,
    this.superBtn = false,
  });

  /// An independent copy (mutating the copy does not affect this one).
  InputState copy() => InputState(
        left: left,
        right: right,
        up: up,
        down: down,
        punch: punch,
        kick: kick,
        grab: grab,
        superBtn: superBtn,
      );

  /// Releases every button/direction.
  void clear() {
    left = false;
    right = false;
    up = false;
    down = false;
    punch = false;
    kick = false;
    grab = false;
    superBtn = false;
  }

  /// True when any attack button is held.
  bool get anyAttack => punch || kick || grab || superBtn;
}

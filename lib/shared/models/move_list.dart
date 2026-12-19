/// One row of the shared move list (help screen + pause/training overlay).
typedef MoveInfo = ({String input, String name, String description});

const List<MoveInfo> kMoveList = <MoveInfo>[
  (
    input: "Punch",
    name: "Jab",
    description: "Fast, short-range strike. Great for starting combos.",
  ),
  (
    input: "Kick",
    name: "Kick",
    description: "Slower than the jab but reaches further and hits harder.",
  ),
  (
    input: "Forward + Punch",
    name: "Special Projectile",
    description: "Each fighter throws their own signature projectile.",
  ),
  (
    input: "Forward + Kick",
    name: "Rush Attack",
    description: "Dash in with a lunging strike to close the distance.",
  ),
  (
    input: "Down + Kick",
    name: "Sweep",
    description: "Low sweeping kick that knocks the rival down.",
  ),
  (
    input: "Grab (close)",
    name: "Grab & Throw",
    description: "Up close, grab and throw. Beats blocking — step back to avoid it.",
  ),
  (
    input: "Hold Back",
    name: "Block",
    description: "Hold away from your rival to block strikes and projectiles.",
  ),
  (
    input: "Up",
    name: "Jump",
    description: "Hop over sweeps and projectiles; attack in the air too.",
  ),
  (
    input: "Super (full meter)",
    name: "Super Move",
    description: "When the meter is full and glowing, unleash the big one.",
  ),
];

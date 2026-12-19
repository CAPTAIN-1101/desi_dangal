/// Fighter roster for DESI DANGAL — Gali Ka Champion.
///
/// Every fighter is an original, fictional archetype. No real people,
/// politicians, parties, or existing game characters are referenced.
/// Colours are plain ARGB ints so this file stays Material-independent;
/// the render layer wraps them in `Color(...)`.
library;

/// Visual accessory the renderer draws on a fighter.
enum Accessory {
  pagri,
  cap,
  headband,
  headset,
  bat,
  slipper,
  laptopBag,
  bun,
  crown,
}

/// Core combat stats, each nominally in the 1..10 range.
///
/// [power] scales move damage, [speed] scales walk speed and move
/// frame data, [health] scales max HP, [reach] scales move range.
class FighterStats {
  final int power;
  final int speed;
  final int health;
  final int reach;

  const FighterStats({
    required this.power,
    required this.speed,
    required this.health,
    required this.reach,
  });
}

/// Display names and flavour lines for a fighter's moves.
class MoveNames {
  final String punch;
  final String kick;
  final String special;
  final String superMove;
  final String callout;
  final String winQuote;

  const MoveNames({
    required this.punch,
    required this.kick,
    required this.special,
    required this.superMove,
    required this.callout,
    required this.winQuote,
  });
}

/// Static definition of one fighter (identity, colours, stats, moves).
class FighterDef {
  final String id;
  final String name;
  final String title;
  final String description;

  /// ARGB colour ints (0xAARRGGBB).
  final int primaryColor;
  final int secondaryColor;
  final int skinColor;
  final int hairColor;
  final int accentColor;
  final int projectileColor;

  final Accessory accessory;
  final FighterStats stats;
  final MoveNames moves;
  final bool isBoss;

  const FighterDef({
    required this.id,
    required this.name,
    required this.title,
    required this.description,
    required this.primaryColor,
    required this.secondaryColor,
    required this.skinColor,
    required this.hairColor,
    required this.accentColor,
    required this.projectileColor,
    required this.accessory,
    required this.stats,
    required this.moves,
    this.isBoss = false,
  });

  /// Max HP derived from the health stat: 900 + 30 per health point,
  /// so health 5 => 1050 HP and the boss (health 10) => 1200 HP.
  double get maxHealth => 900 + stats.health * 30;
}

/// The full roster: 8 selectable fighters plus the boss.
const List<FighterDef> kFighters = <FighterDef>[
  FighterDef(
    id: 'chaiwala',
    name: 'Chaiwala Champion',
    title: 'Tapri Ka Tiger',
    description:
        'Runs the busiest tea stall in the gali. His hands move faster '
        'than boiling chai, and nobody leaves his stall undefeated.',
    primaryColor: 0xFFF57C00,
    secondaryColor: 0xFFFFF3E0,
    skinColor: 0xFF8D5524,
    hairColor: 0xFF212121,
    accentColor: 0xFF00897B,
    projectileColor: 0xFFFFB300,
    accessory: Accessory.headband,
    stats: FighterStats(power: 6, speed: 8, health: 6, reach: 5),
    moves: MoveNames(
      punch: 'Cutting Chai Jab',
      kick: 'Bun Maska Kick',
      special: 'Garam Chai Splash',
      superMove: 'Full Kettle Dhamaka',
      callout: 'Chai garam, haath garam!',
      winQuote: 'Ek cutting aur ho jaye, champion ke naam!',
    ),
  ),
  FighterDef(
    id: 'auto-raja',
    name: 'Auto Raja',
    title: 'Meter Se Tez',
    description:
        'Knows every shortcut in the city and every pothole by name. '
        'Refuses to slow down for traffic, signals, or opponents.',
    primaryColor: 0xFFFDD835,
    secondaryColor: 0xFF263238,
    skinColor: 0xFFA0662C,
    hairColor: 0xFF1A1A1A,
    accentColor: 0xFF43A047,
    projectileColor: 0xFFFFEE58,
    accessory: Accessory.cap,
    stats: FighterStats(power: 5, speed: 9, health: 5, reach: 5),
    moves: MoveNames(
      punch: 'Meter Down Punch',
      kick: 'Rickshaw Kick-Start',
      special: 'Horn OK Please',
      superMove: 'Full Speed Galli Run',
      callout: 'Bhaiya, meter se chalega!',
      winQuote: 'Route clear, Raja clear!',
    ),
  ),
  FighterDef(
    id: 'pehelwan',
    name: 'Pehelwan Paaji',
    title: 'Akhada Ka Sher',
    description:
        'Trained in the mitti of the old akhada on badam milk and '
        'discipline. One grip from Paaji and the match is history.',
    primaryColor: 0xFFC62828,
    secondaryColor: 0xFFFFE0B2,
    skinColor: 0xFFB07A45,
    hairColor: 0xFF3E2723,
    accentColor: 0xFFFF8F00,
    projectileColor: 0xFFFF7043,
    accessory: Accessory.pagri,
    stats: FighterStats(power: 9, speed: 4, health: 9, reach: 6),
    moves: MoveNames(
      punch: 'Akhada Thappad',
      kick: 'Mitti Kick',
      special: 'Dangal Dhakka',
      superMove: 'Rustam-e-Gali Slam',
      callout: 'Zor lagaa ke, haiya!',
      winQuote: 'Akhada jeeta, dil bhi jeeta.',
    ),
  ),
  FighterDef(
    id: 'yoga-guru',
    name: 'Yoga Guru',
    title: 'Shanti Ka Yoddha',
    description:
        'Calm breath, impossible balance, and a leg that reaches '
        'where nobody expects. Fights like meditation, hits like thunder.',
    primaryColor: 0xFF6A1B9A,
    secondaryColor: 0xFFE1BEE7,
    skinColor: 0xFFC68642,
    hairColor: 0xFF4E342E,
    accentColor: 0xFF26A69A,
    projectileColor: 0xFFAB47BC,
    accessory: Accessory.bun,
    stats: FighterStats(power: 5, speed: 6, health: 6, reach: 9),
    moves: MoveNames(
      punch: 'Pranayam Palm',
      kick: 'Surya Namaskar Kick',
      special: 'Chakra Wave',
      superMove: 'Kundalini Rising',
      callout: 'Saans andar... shakti bahar!',
      winQuote: 'Shanti mili. Tumhe bhi milegi, kal subah paanch baje.',
    ),
  ),
  FighterDef(
    id: 'news-anchor',
    name: 'News Anchor',
    title: 'Prime Time Punisher',
    description:
        'Loud, relentless, and always live. She does not wait for '
        'answers — she debates with her fists at full volume.',
    primaryColor: 0xFF1565C0,
    secondaryColor: 0xFFECEFF1,
    skinColor: 0xFFD9A066,
    hairColor: 0xFF212121,
    accentColor: 0xFFD32F2F,
    projectileColor: 0xFF42A5F5,
    accessory: Accessory.headset,
    stats: FighterStats(power: 6, speed: 7, health: 5, reach: 7),
    moves: MoveNames(
      punch: 'Breaking News Jab',
      kick: 'Prime Time Kick',
      special: 'Sound Bite Blast',
      superMove: 'Nation Wants To Know',
      callout: 'Janta jawab maangti hai!',
      winQuote: 'Aur ye thi aaj ki sabse badi khabar — meri jeet!',
    ),
  ),
  FighterDef(
    id: 'cricket-captain',
    name: 'Cricket Captain',
    title: 'Last Over Legend',
    description:
        'Cool under pressure, deadly in the death overs. Treats every '
        'fight like a final and every opponent like a loose delivery.',
    primaryColor: 0xFF1E88E5,
    secondaryColor: 0xFFFFC107,
    skinColor: 0xFF9C6642,
    hairColor: 0xFF263238,
    accentColor: 0xFFFF7043,
    projectileColor: 0xFF29B6F6,
    accessory: Accessory.bat,
    stats: FighterStats(power: 7, speed: 7, health: 7, reach: 8),
    moves: MoveNames(
      punch: 'Cover Drive Punch',
      kick: 'Yorker Kick',
      special: 'Bouncer Ball',
      superMove: 'Last Ball Sixer',
      callout: 'Match abhi baaki hai, dost!',
      winQuote: 'Trophy gali ki, mehnat meri.',
    ),
  ),
  FighterDef(
    id: 'tech-bro',
    name: 'Tech Bro',
    title: 'Startup Ka Sultan',
    description:
        'Pitches fast, pivots faster. His laptop bag has seen a '
        'hundred investor meetings and survived every single one.',
    primaryColor: 0xFF37474F,
    secondaryColor: 0xFF80CBC4,
    skinColor: 0xFFC68642,
    hairColor: 0xFF000000,
    accentColor: 0xFF00E5FF,
    projectileColor: 0xFF18FFFF,
    accessory: Accessory.laptopBag,
    stats: FighterStats(power: 5, speed: 8, health: 5, reach: 6),
    moves: MoveNames(
      punch: 'Standup Jab',
      kick: 'Deadline Kick',
      special: 'Bug Report Blast',
      superMove: 'Series A Slam',
      callout: 'Let us disrupt this dangal!',
      winQuote: 'Valuation up, opponent down.',
    ),
  ),
  FighterDef(
    id: 'dadi-ji',
    name: 'Dadi Ji',
    title: 'Chappal Queen',
    description:
        'Sixty years of gali wisdom and one legendary slipper. '
        'Underestimate Dadi Ji once — you will not get a second chance.',
    primaryColor: 0xFFAD1457,
    secondaryColor: 0xFFF8BBD0,
    skinColor: 0xFFB07A45,
    hairColor: 0xFFBDBDBD,
    accentColor: 0xFFFFB300,
    projectileColor: 0xFFF06292,
    accessory: Accessory.slipper,
    stats: FighterStats(power: 8, speed: 5, health: 7, reach: 7),
    moves: MoveNames(
      punch: 'Belan Punch',
      kick: 'Chappal Kick',
      special: 'Uddti Chappal',
      superMove: 'Dadi Ka Aashirwad',
      callout: 'Beta, khana kha ke aaya hai?',
      winQuote: 'Jeet gayi Dadi. Ab sab chai piyo.',
    ),
  ),
  FighterDef(
    id: 'bhai-sahab',
    name: 'Bhai Sahab',
    title: 'Gali Ka Badshah',
    description:
        'The final word of the mohalla. Every gali champion eventually '
        'stands before Bhai Sahab — and most sit back down.',
    primaryColor: 0xFF212121,
    secondaryColor: 0xFFFFD54F,
    skinColor: 0xFF8D5524,
    hairColor: 0xFF000000,
    accentColor: 0xFFB71C1C,
    projectileColor: 0xFFFFD740,
    accessory: Accessory.crown,
    stats: FighterStats(power: 9, speed: 6, health: 10, reach: 8),
    moves: MoveNames(
      punch: 'Faisla Punch',
      kick: 'Darbaar Kick',
      special: 'Hukum Wave',
      superMove: 'Aakhri Faisla',
      callout: 'Gali mein mera hukum chalta hai.',
      winQuote: 'Badshah ek hi hota hai.',
    ),
    isBoss: true,
  ),
];

/// Looks up a fighter by [id]. Throws [ArgumentError] for unknown ids.
FighterDef fighterById(String id) {
  for (final FighterDef def in kFighters) {
    if (def.id == id) return def;
  }
  throw ArgumentError.value(id, 'id', 'Unknown fighter id');
}

/// Fighters the player can pick (everyone except the boss).
List<FighterDef> get selectableFighters =>
    kFighters.where((FighterDef f) => !f.isBoss).toList(growable: false);

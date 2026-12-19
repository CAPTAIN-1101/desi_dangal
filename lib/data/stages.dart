/// Stage definitions for DESI DANGAL — Gali Ka Champion.
///
/// Colours are plain ARGB ints so this file stays Material-independent;
/// the render layer wraps them in `Color(...)`.
library;

import 'dart:math';

/// Signature background prop the renderer draws for a stage.
enum StageProp { chowk, market, railway, stadium }

/// Static definition of one fighting stage.
class StageDef {
  final String id;
  final String name;
  final String subtitle;

  /// ARGB colour ints (0xAARRGGBB).
  final int skyTop;
  final int skyBottom;
  final int sunColor;
  final int farColor;
  final int midColor;
  final int groundColor;
  final int accentColor;

  final StageProp prop;
  final bool isNight;

  const StageDef({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.skyTop,
    required this.skyBottom,
    required this.sunColor,
    required this.farColor,
    required this.midColor,
    required this.groundColor,
    required this.accentColor,
    required this.prop,
    this.isNight = false,
  });
}

/// All stages, in arcade order.
const List<StageDef> kStages = <StageDef>[
  StageDef(
    id: 'capital-chowk',
    name: 'Capital Chowk',
    subtitle: 'Sunset at the big crossing',
    skyTop: 0xFF4A2C6D,
    skyBottom: 0xFFFF8A50,
    sunColor: 0xFFFFD54F,
    farColor: 0xFF5E3A6E,
    midColor: 0xFF3E2A4A,
    groundColor: 0xFF4E342E,
    accentColor: 0xFFFFB300,
    prop: StageProp.chowk,
  ),
  StageDef(
    id: 'monsoon-market',
    name: 'Monsoon Market',
    subtitle: 'Wet streets, hot pakode',
    skyTop: 0xFF37474F,
    skyBottom: 0xFF78909C,
    sunColor: 0xFFCFD8DC,
    farColor: 0xFF455A64,
    midColor: 0xFF263238,
    groundColor: 0xFF37474F,
    accentColor: 0xFF26A69A,
    prop: StageProp.market,
  ),
  StageDef(
    id: 'railway-platform',
    name: 'Railway Platform',
    subtitle: 'Last train to the final',
    skyTop: 0xFF283593,
    skyBottom: 0xFF7986CB,
    sunColor: 0xFFFFECB3,
    farColor: 0xFF3949AB,
    midColor: 0xFF1A237E,
    groundColor: 0xFF4E342E,
    accentColor: 0xFFFF7043,
    prop: StageProp.railway,
  ),
  StageDef(
    id: 'cricket-stadium',
    name: 'Cricket Stadium',
    subtitle: 'Floodlights and full house',
    skyTop: 0xFF0D1B3E,
    skyBottom: 0xFF1E3A5F,
    sunColor: 0xFFFFFFFF,
    farColor: 0xFF16294D,
    midColor: 0xFF0F2038,
    groundColor: 0xFF2E7D32,
    accentColor: 0xFFFFD740,
    prop: StageProp.stadium,
    isNight: true,
  ),
];

/// Looks up a stage by [id]. Throws [ArgumentError] for unknown ids.
StageDef stageById(String id) {
  for (final StageDef def in kStages) {
    if (def.id == id) return def;
  }
  throw ArgumentError.value(id, 'id', 'Unknown stage id');
}

/// Picks a uniformly random stage using [random].
StageDef randomStage(Random random) => kStages[random.nextInt(kStages.length)];

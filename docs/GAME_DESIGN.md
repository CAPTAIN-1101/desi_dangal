# Game design

DESI DANGAL — Gali Ka Champion is an original, fictional cartoon fighting
game. Every fighter is an invented neighbourhood archetype; no real persons,
parties or politicians are depicted, and nothing is copied from existing
games. Violence is slapstick; the game tells players not to imitate it.

## Roster (9)

Eight selectable fighters plus one locked boss. Exact names/stats live in
`lib/data/fighters.dart` (`kFighters`); this table describes the archetypes.

| Slot | Fighter | Title |
| --- | --- | --- |
| 1 | Chaiwala Champion | Tapri Ka Tiger |
| 2 | Auto Raja | Meter Se Tez |
| 3 | Pehelwan Paaji | Akhada Ka Sher |
| 4 | Yoga Guru | Shanti Ka Yoddha |
| 5 | News Anchor | Prime Time Punisher |
| 6 | Cricket Captain | Last Over Legend |
| 7 | Tech Bro | Startup Ka Sultan |
| 8 | Dadi Ji | Chappal Queen |
| Boss | Bhai Sahab | Gali Ka Badshah |

Stats (power/speed/health/reach, 1–10) differentiate playstyles: e.g. the
pehelwan hits hardest, the auto raja is fastest, Dadi Ji's chappal has
surprising reach, and Bhai Sahab is strong across the board.

Each fighter defines: colours (primary/secondary/skin/hair/accent/projectile),
an accessory, stats (power/speed/health/reach), and named moves — punch,
kick, special, super, a super callout line and a win quote.

**Unlock:** the boss becomes playable after 3 straight wins in Versus or
Arcade (persisted locally). In arcade he is always the final opponent
(unless you play as him, in which case the finale is a boosted rival).

## Stages (4)

Defined in `lib/data/stages.dart` (`kStages`):

| Stage | Subtitle | Notes |
| --- | --- | --- |
| Capital Chowk | Sunset at the big crossing | Chowk prop, sunset palette |
| Monsoon Market | Wet streets, hot pakode | Market stalls |
| Railway Platform | Last train to the final | Platform + train |
| Cricket Stadium | Floodlights and full house | Night stage, stadium prop |

The select screen offers all four plus Random; arcade picks a fresh stage
each fight.

## Match rules

- Best of 3 rounds (first to 2), 60 seconds per round.
- Timeout: higher remaining health wins the round; equal health is a draw.
- Super meter fills by dealing/taking damage; at full meter, Super
  unleashes the fighter's signature move with a callout banner.
- HUD: angled health bars with a trailing "chip" ghost bar, round pips,
  centre timer, glowing SUPER READY meters, combo counter with damage.

## Move list (shared inputs)

| Input | Move | Notes |
| --- | --- | --- |
| Punch | Jab | Fast, short range, combo starter |
| Kick | Kick | Slower, longer reach, more damage |
| Forward + Punch | Special projectile | Each fighter's signature projectile |
| Forward + Kick | Rush attack | Lunging strike to close distance |
| Down + Kick | Sweep | Low knockdown |
| Grab (close) | Grab & throw | Beats blocking; whiffs at range |
| Hold back | Block | Blocks strikes and projectiles |
| Up | Jump | Air attacks allowed |
| Super (full meter) | Super move | Big damage, callout line |

## CPU AI

`AiController` in the engine, three difficulties:

- **Easy** — slower reactions, more mistakes, rarely blocks or uses super.
- **Normal** — blocks sometimes, uses specials, punishes whiffs.
- **Hard** — fast reactions, frequent blocks, combos, super on confirm.
- **Boss boost** — arcade finale only: hard AI with extra aggression/stats.

Arcade ramp: stages 1–2 easy, 3–5 normal, 6–8 hard (stage 8 = boss boost).
Training dummy modes: stand / block (holds back) / attack (approach +
periodic strikes).

## Audio

Generated in-game by `AudioService` (no sampled/copyrighted audio):

- Music loop (starts after first tap on web; volume/mute in Settings).
- SFX: `punch`, `kick`, `whiff`, `block`, `jump`, `land`, `grab`, `throw`,
  `hurt`, `superCharge`, `superBlast`, `ko`, `roundSting`, `uiClick`,
  `uiSelect`, `cheer`.
- Engine events are forwarded to `AudioService.handleEvent`.

## Architecture

```
UI (GetX modules) ──MatchConfig──▶ FightController
                                      │ 60 Hz fixed-step accumulator (max 3 catch-up)
                                      ▼
                              MatchEngine (pure Dart, deterministic)
                                ▲ InputState          │ GameEvents
              keyboard / touch / AI / dummy           ▼
                              GamePainter (CustomPaint)   AudioService
```

- `lib/modules/*` — title, menu, select, fight, result, settings, help
  (view + controller + binding each; routes in `lib/app/routes/`).
- `lib/shared/` — `StorageService` (local persistence), `MatchConfig` /
  `ResultConfig`, shared widgets and the move list.
- `lib/data/` — fighter and stage definitions (pure data).
- `lib/game/engine/` — match simulation + AI; no Flutter UI dependencies.
- `lib/game/render/` — `GamePainter`, `FighterPreviewPainter`,
  `StagePreviewPainter`.
- `lib/game/audio/` — `AudioService` (GetX service).

Persistence keys (`shared_preferences`, all local): `dd_wins`, `dd_losses`,
`dd_win_streak`, `dd_boss_unlocked`, `dd_arcade_best_stage`,
`dd_default_difficulty`, `dd_touch_controls`.

## Adding a fighter

1. Add a `FighterDef` to `kFighters` in `lib/data/fighters.dart` with a
   unique `id`, colours, accessory, stats and move names (`isBoss: false`
   for a regular fighter).
2. That's mostly it — select grids, previews, ladder and result screens are
   data-driven. Note the arcade ladder assumes 8 selectable + 1 boss
   (`kArcadeStages = 8` in `lib/shared/models/match_config.dart`); adjust
   `buildArcadeLadder` if the roster size changes.
3. If the fighter needs a new accessory look, extend the `Accessory` enum
   and its drawing in the render layer.

## Adding a stage

1. Add a `StageDef` to `kStages` in `lib/data/stages.dart` (unique `id`,
   name, subtitle, palette/props, `isNight`).
2. Teach the stage painter about any new `prop` value.
3. The select screen and random picker pick it up automatically.

## Future (needs a backend)

Online rooms/matchmaking are intentionally absent: they require a server,
realtime transport and latency-hiding netcode. The deterministic 60 Hz
engine is rollback-friendly if that work is ever funded. See
[SETUP.md](SETUP.md).

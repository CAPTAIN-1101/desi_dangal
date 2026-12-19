# DESI DANGAL — Gali Ka Champion

An original, fictional, cartoon street-fighting game built with
**Flutter + GetX**. Nine gali-legend archetype fighters (8 selectable + a
locked boss), four hand-drawn arenas, arcade ladder, versus CPU, local
2-player on one keyboard, and a training mode — all rendered with
`CustomPaint`, all sound generated in-game.

> **All fighters are original, fictional characters.** No real persons,
> parties or politicians are depicted, and no assets, names or code from any
> existing game are used. Cartoon slapstick only — please don't imitate the
> moves in real life.

## Honest status

- **100% frontend.** No backend, no account, no network calls for gameplay.
  Progress (record, streak, boss unlock, arcade stage) is saved only on the
  device/browser via `shared_preferences`.
- **Online rooms are not included** — they genuinely need a backend server.
  The menu shows them as a disabled "coming later" card rather than faking it.
- **Not compiled in the build VM.** This project was written in an
  environment without the Flutter SDK, so it has **not** been run through
  `flutter analyze` / `flutter run` yet. First run is yours: if anything
  errors, paste the full error output back and it will be fixed.

## Run it

```bash
unzip desi_dangal_flutter_getx.zip
cd desi_dangal
flutter create --platforms=web,android,ios .
cp docs/web_index_backup.html web/index.html
flutter pub get
flutter analyze && flutter test
flutter run -d chrome        # web (recommended)
# or
flutter run                  # any connected device/emulator
```

Build for the web:

```bash
flutter build web --release
```

Then deploy the `build/web/` folder to any static host. Because routing is
handled in-app, configure an **SPA fallback** (serve `index.html` for unknown
paths) — see [docs/SETUP.md](docs/SETUP.md) for host-specific notes.

## How to play

First to win 2 rounds takes the match; rounds are 60 seconds.

| Action | Player 1 | Player 2 | Touch (P1) |
| --- | --- | --- | --- |
| Move | A / D | ← / → | Joystick ◀ ▶ |
| Jump | W | ↑ | Joystick ▲ |
| Crouch | S | ↓ | Joystick ▼ |
| Punch | J | , (comma) | PUNCH |
| Kick | K | . (period) | KICK |
| Grab | I | / (slash) | GRAB |
| Super | L or Space | Right Shift or M | SUPER |
| Block | Hold back | Hold back | Joystick away |
| Pause | Esc / P | Esc / P | Pause button |

Moves (same inputs for everyone, each fighter's flavour is their own):
Punch jab · Kick · Forward+Punch projectile special · Forward+Kick rush ·
Down+Kick sweep · Grab up close (beats blocking) · Hold back to block ·
Super at full, glowing meter.

**Modes:** Arcade Ladder (8 fights, rising difficulty, boss finale) ·
Versus CPU · Local 2 Players (one keyboard; touch drives P1 only) ·
Training (dummy stands / blocks / fights back, optional infinite health).

**Unlock:** win 3 matches in a row in Versus or Arcade to unlock the boss
as a playable fighter.

## Project layout

```
lib/
  main.dart                 # service init + GetMaterialApp
  app/                      # theme, routes, bindings
  shared/                   # storage service, match config, common widgets
  modules/                  # title, menu, select, fight, result, settings, help
  data/                     # fighter + stage definitions
  game/
    engine/                 # fixed-step match engine + CPU AI
    render/                 # CustomPaint fighters, stages, effects
    audio/                  # generated music + SFX service
web/                        # index.html, manifest, icons
assets/audio/               # (generated audio; folder kept for assets)
docs/                       # SETUP.md, GAME_DESIGN.md
```

More detail: [docs/GAME_DESIGN.md](docs/GAME_DESIGN.md) (roster, stages,
moves, AI, how to add fighters/stages) and [docs/SETUP.md](docs/SETUP.md)
(run/build/deploy).

## Tech

Flutter (Material 3) · GetX routing/state · `audioplayers` ·
`shared_preferences` · `google_fonts` (Archivo Black + DM Sans).
No backend, no analytics, no accounts.

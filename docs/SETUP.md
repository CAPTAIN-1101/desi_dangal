# Setup, build & deploy

## Prerequisites

- Flutter SDK with Dart `>=3.3.0 <4.0.0` (`flutter --version` to check).
- For web: Chrome (or any modern browser) via `flutter run -d chrome`.

> This project was authored in a VM **without the Flutter SDK**, so it has
> not been compiled or analysed there. Your first `flutter pub get` +
> `flutter run` is the first real compile. If it errors, paste the full
> output back for a fix.

## Run locally

```bash
cd desi_dangal
flutter pub get
flutter analyze        # optional but recommended on first run
flutter run -d chrome  # web
```

Other targets work too (`flutter run` with a device/emulator attached);
the game is designed landscape-first and letterboxes its 16:9 ring, with
touch controls for phones/tablets.

Notes:

- **Audio on web** starts only after the first user tap (browser autoplay
  rule) — that's what the title screen's "TAP TO START" is for.
- **Fonts** (Archivo Black + DM Sans) load via `google_fonts` at runtime,
  so the first launch needs internet for fonts; gameplay itself is offline.
- **Progress** is stored in `shared_preferences` (browser local storage on
  web) under `dd_*` keys. Clearing site data resets it.

## Build for web

```bash
flutter build web --release
```

Output: `build/web/`. Deploy that folder to any static host
(Netlify, Vercel, GitHub Pages, Firebase Hosting, nginx, …).

### SPA fallback (important)

Routes (`/menu`, `/select`, `/fight`, …) are handled inside the app. If a
visitor refreshes or deep-links to a sub-path, the host must serve
`index.html` instead of a 404:

- **Netlify** — add `build/web/_redirects` (or `web/_redirects` before
  building) containing: `/*  /index.html  200`
- **Vercel** — `vercel.json`: `{ "rewrites": [{ "source": "/(.*)",
  "destination": "/index.html" }] }`
- **Firebase Hosting** — in `firebase.json` hosting config:
  `"rewrites": [{ "source": "**", "destination": "/index.html" }]`
- **nginx** — `location / { try_files $uri $uri/ /index.html; }`
- **GitHub Pages** — copy `index.html` to `404.html` in the deployed folder.

If you deploy under a sub-path (e.g. `example.com/games/dangal/`), build
with the matching base href:

```bash
flutter build web --release --base-href /games/dangal/
```

## Controls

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

Local 2-player shares one keyboard; touch controls drive Player 1 only, so
a keyboard is recommended for that mode. On phones, rotate to landscape for
a bigger ring (portrait still works, with a dismissible hint).

## Modes

- **Arcade Ladder** — 8 fights: the other 7 selectable fighters in roster
  order, then the boss. Difficulty ramps easy → normal → hard; the boss
  fight adds a boost. Win to advance, lose to retry the stage.
- **Versus CPU** — pick both fighters, stage and difficulty. One match.
- **Local 2 Players** — two humans, one keyboard.
- **Training** — dummy stands / blocks / attacks, optional infinite health,
  pause menu has dummy settings, move list and reset.

Win 3 in a row (Versus or Arcade) to unlock the boss as a playable fighter.

## No backend — and what online would need later

This build is **100% frontend**: no server, no accounts, no network
gameplay. The menu's "Online Rooms" card is intentionally disabled.

Adding real online rooms later would need, at minimum:

1. A backend for matchmaking/rooms and identity (even anonymous guest ids).
2. A realtime transport (WebSockets) with authoritative or rollback netcode
   — fighting games are extremely latency-sensitive, so this is the hard part.
3. Hosting costs and abuse moderation.

The engine is deterministic fixed-step (60 Hz), which is the right starting
point for rollback netcode if that day comes.

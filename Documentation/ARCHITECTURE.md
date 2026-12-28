# GYRA — Architecture

The playable round, the local save, and the meta screens live in this tree. Domain rules stay in pure Dart. Flame draws the ring and forwards taps. The shell shows the HUD, pause, results, and the menu screens. Analytics, ads, purchases, and online play sit behind interfaces.

The engine is Flutter for the app shell and Flame for the playfield.

## Principles

- Domain rules stay out of view widgets.
- Balance numbers live in data, not in controllers.
- No `GameManager` that owns every system.
- No circular imports between layers.
- Singletons are not the default access pattern.
- Interfaces only where a seam is real (analytics, ads, purchases, boosters).
- No backend, accounts, or live services are required to play.
- Names in code are English. Comments in code are English.

## Runtime shape

```text
main
  -> locks portrait and the ink system bars
  -> runs GyraApp, which owns GyraServices
Bootstrap (/)
  -> applies the same chrome again
  -> replaces itself with Main Menu
Main Menu (/menu)
  -> Play, Missions, Shop, Looks, Achievements, Leagues, Settings
  -> an optional daily claim that never hides Play
Gameplay (/play)
  -> Flutter HUD reads a RoundSnapshot (score, best, lives, combo, multiplier)
  -> GyraPlayfield draws the ring from the selected cosmetic
  -> a left or right tap turns the ring one segment
  -> Pause freezes Round and leaves Resume and Menu tappable
  -> zero lives shows score, best, and coins on the same route
  -> Play again calls Round.restart
  -> Menu pops back to Main Menu
```

`lib/shell/shell_chrome.dart` is the portrait and frame-timing note. `ProductInfo.targetFrameRate` is 60. Flutter follows the display refresh rate, so the app does not install a custom ticker and does not add a wakelock plugin.

The reference frame is 1080 by 1920. That pair is a design constant for later art and for tests. Widgets lay out from `MediaQuery` and constraints. The Flame playfield measures the ring and spokes from the canvas it is given. Nothing assumes a fixed pixel canvas. On tablets `TabletFrame` scales the phone layouts.

Ball positions in the rules are fractions of the fall. The playfield maps that fraction onto the visible spoke. `DifficultyCursor` replaces speed, spawn gap, colors, spokes, and special balls when elapsed time crosses a step. Slow motion multiplies fall speed only, and pause stops the clock that ends it. The playfield clamps a single frame to 0.1 seconds so a hitch cannot dump the balls. That clamp is presentation safety. The rules still accept any `dt` a test passes in.

## Layers

| Path | Now | May depend on |
|---|---|---|
| `lib/core` | Product constants, Firebase keys, AdMob ids, route names. Pure Dart. No Flame, no Flutter. | Nothing in this repo |
| `lib/rules` | Round, ring, combos, difficulty steps, landings, lives, tap guard. Pure Dart. | Nothing in this repo |
| `lib/progression` | Save, coins, challenges, daily rewards, cosmetics, boosters | `lib/core`, `lib/rules` (the round result) |
| `lib/services` | Analytics, ads, store catalog, rewards, audio | `lib/core`, `lib/progression`, `lib/rules` |
| `lib/online` | Rankings, leagues, accounts, cloud save | `lib/core`, `lib/progression` |
| `lib/notifications` | Local reminders and league push | `lib/core`, `lib/progression` |
| `lib/shell` | Bootstrap, menu, HUD, pause, results, meta screens | `lib/core`, `lib/rules`, `lib/progression`, `lib/services`, `lib/game`, Flutter, `material_ui` |
| `lib/game` | `GyraPlayfield`, ring layout, and cosmetic drawing | `lib/rules`, Flame |
| `backend` | Cloud Functions, Firestore rules, weekly league close | Firebase |
| `test` | Rules, save, services, menu, layout, playfield input | the libraries above |

`lib/rules` does not import Flutter, Flame, `lib/services`, or `lib/progression`. Tests of score and lives do not need a game widget.

`GyraPlayfield` owns one `Round`. A tap asks `TapGuard` whether this pointer is already down, then calls `Round.turn` only while the round is playing. The shell never decides if a color matched. It listens to `ValueNotifier<RoundSnapshot>` for the HUD, pause, and the results panel. The screen disposes that notifier. Play again calls `restart` on the same game instance. The screen writes the best score, grants challenges, and plays a cue. It does not change the points the round already awarded.

`PlayerProgress` is the save in memory. `SaveRepository` writes `player_save.json` and copies a valid file to `player_save.json.bak` before replacing it. A corrupt primary falls back to that backup. If both are unreadable, the session uses defaults and leaves the bad bytes on disk. Widget tests and `FLUTTER_TEST` use an in-memory store.

`GyraServices` is created by the app, not by a static singleton. It holds the progress, the analytics logger, the ad session, the store gateway, and the audio director. Ads start only after UMP consent and, on iOS, ATT. A release build without production AdMob units keeps ads off.

Flutter 3.50 deprecates `package:flutter/material.dart`. The shell uses `package:material_ui/material_ui.dart`.

## Module map

There is no `GameManager`, `ScoreManager`, or `SpawnController`. The responsibilities are the types below.

| Module | Where it lives |
|---|---|
| Gameplay | `GyraPlayfield` draws and forwards taps |
| Scoring | `Round` and `ComboTable` |
| Difficulty | `DifficultyStep` on `RoundConfig`, applied by `DifficultyCursor` |
| Economy | `EconomyConfig`, `buyCosmetic`, `Booster` |
| Challenges | `challengeCatalog` and `challengeMet` over `RoundResult` |
| Progression | `PlayerProgress` grants coins, cosmetics, and daily rewards |
| Persistence | `PlayerSave` and `SaveRepository` |
| Monetization | `AdPolicy`, `AdGateway`, `storeCatalog`, `StoreGateway` |
| Analytics | `Analytics`, `DebugAnalytics`, `NoOpAnalytics`, `ConsentedAnalytics` |
| Online | `OnlineService`, Firebase Auth, Firestore, Cloud Functions |

Rules that stay in force:

- Scoring, difficulty, economy, and challenges do not import the shell.
- The shell reads state and forwards input. It does not decide if a catch was correct.
- Analytics and monetization are leaves. Nothing in `lib/rules` names Firebase, an ad SDK, or a purchase SDK.
- Domain types do not import Flame. The playfield may.

## State machine

`RoundTransitions` allows only these jumps on the round itself:

```text
playing -> paused
paused -> playing
playing -> gameOver
gameOver -> playing   (continue once, after a completed rewarded placement)
```

Restart replaces the round. It is not a jump from game over. Pause adds no elapsed time, so the balls, the spawn clock, the slow-motion timer, and life or score changes stay frozen. The pause panel is ordinary Flutter and stays interactive.

The shell routes are separate. Loading replaces itself with the menu. The menu pushes gameplay and the meta screens. Game over and results are one panel on `/play`, not a new route. Menu from that panel or from pause pops to the menu.

## Persistence

Local versioned JSON. The phone save does not need a server. Optional cloud save uses Firebase after the player signs in.

`ProductInfo.saveVersion` is `4`. Older files migrate and keep the fields they had. Missing keys use defaults. A selected id the player does not own falls back to the classic item.

## Platform

- Portrait only. Android `android:screenOrientation="portrait"` and `android:appCategory="game"`. iOS `UISupportedInterfaceOrientations` is portrait. The Xcode target is iPhone and iPad (`TARGETED_DEVICE_FAMILY = "1,2"`) with `UIRequiresFullScreen`. On tablets `TabletFrame` scales the phone layouts. Runtime lock is `DeviceOrientation.portraitUp`, so upside-down is off as well.
- Company name `Gyra`, product name `GYRA`, version `1.0.0`.
- Android `applicationId` and iOS bundle id are `com.gyraapp.game`. The Android namespace matches the same id. The Kotlin package is `com.gyraapp.game`.
- The release manifest does not declare `INTERNET` itself. The Firebase and ads plugins merge that permission into the release app. The debug and profile manifests still allow the Flutter tool's observatory.
- Firebase keys in `lib/core/firebase_config.dart` identify project `gyra-game`. AdMob production units are the GYRA units; debug and profile keep Google's test units. Store builds hide rankings only when Firebase keys are missing, and hide ads only when production units are missing.
- `ENFORCE_APP_CHECK` defaults to `false` in `backend/functions/src/index.ts`.

## Dependencies

Direct runtime packages include Flutter, `material_ui`, `flame`, `path_provider`, `audioplayers`, Firebase, Google sign-in, Sign in with Apple, `in_app_purchase`, `google_mobile_ads`, `app_tracking_transparency`, `firebase_messaging`, and `flutter_local_notifications`. Dev dependencies include `flutter_test`, `flutter_lints`, and `flutter_launcher_icons`.

## Tests

- Product name, tagline, save version, company, and the application id.
- Ring rules: turns, landings, clutch, rainbow balls, bombs, chameleons, waves, and segment swaps.
- Tablet framing, store screenshots (when asked), ads consent flow, purchases, online reports, and notifications.
- Backend unit tests for calendar, scoring, leagues, names, and push.

## What this build still waits on

Account-owned pieces still listed in `docs/puesta-en-marcha.md`: App Store Connect and Play Console apps, Google/Apple sign-in client ids, and signing secrets. Firebase keys, AdMob ids, and the public privacy / `app-ads.txt` URLs are already in the repo.

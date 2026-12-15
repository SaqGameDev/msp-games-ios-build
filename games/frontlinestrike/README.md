# Frontline Strike — Godot Game Template

A complete, ready-to-reskin top-down twin-stick arena shooter template for
Godot 4, by **MR SAQLAIN PRODUCTIONS**.

## What the game is

- **6 missions** with escalating waves: chasers, fast strikers, shooters and
  tanks — and the **WARLORD boss** (minion spawns + 3-way spread shot) on
  Mission 6.
- Effects included: muzzle flash, tracer rounds, hit sparks, explosion
  particle bursts, screen shake, enemy hit-flash, player damage vignette and
  low-HP pulse, floating score text, shell casings and dust.
- Screens included: splash, main menu, mission select (with best scores),
  settings (music/SFX volume, touch sensitivity, mute), pause, game over,
  victory, credits, privacy note, and an Unlock Full Game store screen.
- All audio is procedurally generated (no external/copyrighted assets):
  shoot, hit, explosion, reload, empty click, pickup, UI click, player hurt,
  win/lose stingers, and a 16-second looping synth music track.
  Audio buses: Music / SFX.
- Saves locally in `user://` only: unlocked missions, best scores, settings,
  and the full-game-owned flag. No ads, no analytics, no accounts, no data
  collected.

## Requirements

- **Godot 4.7.2-stable** (GDScript, Mobile renderer). The project declares
  Godot 4.7 / Mobile features in `project.godot`; other Godot 4.x versions
  may open it but are not the verified target.
- For Android exports: Godot export templates for your engine version, plus
  the Android SDK / JDK setup Godot requires. The Gradle `android/` build
  template is generated on demand by Godot and is not included.
- For iOS exports: macOS with Xcode and your own Apple Developer Team ID
  (left blank in the included export presets).

## How to open and run

1. Unzip the template.
2. In Godot, choose **Import** and select this folder's `project.godot`.
3. Press **Play** (F6/F5) — the main scene is `scenes/main.tscn`.

## Controls

- **Touch:** virtual twin sticks (left = move, right = aim + fire), plus
  on-screen RELOAD and pause buttons.
- **Desktop:** WASD / arrow keys to move, mouse to aim and fire, **R** to
  reload, **Esc** or **P** to pause.

## Project structure

- `project.godot` — engine/project configuration
- `scenes/main.tscn` — main scene
- `scripts/main.gd` — screen manager (menus, settings, unlock screen)
- `scripts/game_world.gd` — gameplay: player, enemies/AI, waves, boss, FX, HUD
- `scripts/stick_overlay.gd` — virtual joystick rendering
- `scripts/save_manager.gd` — persistence (autoload `SaveManager`)
- `scripts/sound_manager.gd` — audio pools + music (autoload `SoundManager`)
- `scripts/shop_manager.gd` — in-app purchase abstraction (autoload `ShopManager`)
- `audio/` — generated WAV sound effects and music
- `gen_audio.py` — the generator script that produced the audio
- `icon*.png`, `icon.svg`, `icon_adaptive_*.png` — app icons (replace with yours)
- `export_presets.cfg` — sanitized export presets (see below)
- `tests/smoke_test.gd` — headless smoke test script
- `addons/GodotGooglePlayBilling/` — third-party billing plugin (see below)

## Reskin / replace-art notes

- Gameplay visuals are drawn in code (see `scripts/game_world.gd` and
  `scripts/main.gd`), so a reskin is mostly palette/shape changes in those
  scripts — no sprite atlas to repaint.
- Replace `icon.svg`, `icon.png`, `icon_192.png` and the adaptive icon
  foreground/background PNGs with your own artwork, then re-import.
- Replace any WAV in `audio/` with your own file of the same name, or edit
  and re-run `gen_audio.py` to regenerate the procedural audio.
- Rename the game in `project.godot` (`config/name`) and in the export
  presets before publishing.

## Monetization design

The template ships with a **demo + one-time unlock** design:

- Missions 1–2 are free (the demo).
- **One non-consumable in-app purchase** unlocks the full game
  (Missions 3–6), with restore-purchases support in `scripts/shop_manager.gd`.
- Before publishing, set your own product ID in `scripts/shop_manager.gd`
  (`PRODUCT_ID`) and create the matching product in Google Play Console /
  App Store Connect. The shipped value is a placeholder from the original
  release and will not work under your developer account.

## Export presets (sanitized)

`export_presets.cfg` is included as a starting point with all signing
credentials removed: keystore/codesign fields are stripped, export paths and
company/copyright/team fields are blank, and package/bundle IDs are set to
`com.example.frontlinestrike`. **You must** set your own package/bundle ID,
create and use your own signing keystore, and fill in your own store details
before exporting a release build. No keystore, password, or signed build is
included in this template.

## Third-party components

- **Godot Engine** — MIT License (engine not included).
- **GodotGooglePlayBilling plugin v3.3.0** (in `addons/`) — official Godot
  Android plugin for the Google Play Billing library, MIT License, copyright
  Godot Engine contributors; its `LICENSE` file is included in the addon
  folder. It contains prebuilt `.aar` libraries from that plugin. If you do
  not need Google Play billing, you can disable/remove the addon and stub out
  `scripts/shop_manager.gd`.

## License

See `LICENSE.txt`. In short: the Fab Standard License applies to this
purchase via Fab. You may modify the template and sell compiled games made
from it. You may not resell or redistribute the source template itself.

## Support

- Publisher: **MR SAQLAIN PRODUCTIONS**
- Support: support@mrsaqlainproductions.com

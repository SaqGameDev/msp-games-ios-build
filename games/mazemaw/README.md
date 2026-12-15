# Mazemaw — Godot Game Template

A complete, ready-to-reskin procedural maze adventure game template for
Godot 4, by **MR SAQLAIN PRODUCTIONS**.

## What the game is

- **Mechanic:** Procedural maze adventure
- **Twist:** Every maze is procedurally generated: find the key, dodge spike traps, grab relics, open the door, and reach the exit.
- Complete game loop with menus, settings, pause, game over / victory flow,
  and an Unlock Full Game store screen, following the shared MR SAQLAIN
  PRODUCTIONS template structure.
- All audio is procedurally generated (no external/copyrighted assets).
  Audio buses: Music / SFX.
- Saves locally in `user://` only. No ads, no analytics, no accounts,
  no data collected.

## Requirements

- **Godot 4.7.2-stable** (GDScript, Mobile renderer). Other Godot 4.x
  versions may open it but are not the verified target.
- For Android exports: Godot export templates for your engine version, plus
  the Android SDK / JDK setup Godot requires. The Gradle `android/` build
  template is generated on demand by Godot and is not included.
- For iOS exports: macOS with Xcode and your own Apple Developer Team ID
  (left blank in the included export presets).

## How to open and run

1. Unzip the template.
2. In Godot, choose **Import** and select this folder's `project.godot`.
3. Press **Play** (F6/F5).

## Controls

Touch, mouse, and keyboard controls are implemented in-game for this
mechanic — see the in-game help / settings screens and the input handling
in the scripts under `scripts/` for the exact bindings for this title.

## Project structure

- `project.godot` — engine/project configuration
- `scenes/main.tscn`
- `scripts/game_world.gd`
- `scripts/main.gd`
- `scripts/save_manager.gd`
- `scripts/shop_manager.gd`
- `scripts/sound_manager.gd`
- `audio/` — generated WAV sound effects and music (if present)
- `gen_audio.py` — the generator script that produced the audio (if present)
- `icon*.png`, `icon.svg`, `icon_adaptive_*.png` — app icons (replace with yours)
- `export_presets.cfg` — sanitized export presets (see below)
- `tests/` — smoke test script (if present)
- `addons/GodotGooglePlayBilling/` — third-party addon (see below)

## Reskin / replace-art notes

- Gameplay visuals are drawn in code in the scripts under `scripts/`, so a
  reskin is mostly palette/shape changes there — no sprite atlas to repaint.
- Replace the icon files with your own artwork, then re-import.
- Replace any WAV in `audio/` with your own file of the same name, or edit
  and re-run `gen_audio.py` to regenerate the procedural audio.
- Rename the game in `project.godot` (`config/name`) and in the export
  presets before publishing.

## Monetization design

The template ships with a **demo + one-time unlock** design:

- Early levels are free (the demo).
- **One non-consumable in-app purchase** unlocks the full game, with
  restore-purchases support in `scripts/shop_manager.gd` (if present).
- Before publishing, set your own product ID in `scripts/shop_manager.gd`
  (`PRODUCT_ID`) and create the matching product in Google Play Console /
  App Store Connect. The shipped value is a placeholder from the original
  release and will not work under your developer account. Likewise set
  your own package/bundle ID (presets ship as `com.example.mazemaw`).

## Export presets (sanitized)

`export_presets.cfg` is included as a starting point with all signing
credentials removed: keystore/codesign fields are stripped, export paths and
company/copyright/team fields are blank, and package/bundle IDs are set to
`com.example.mazemaw`. **You must** set your own package/bundle ID,
create and use your own signing keystore, and fill in your own store details
before exporting a release build. No keystore, password, or signed build is
included in this template.

## Third-party components

- **Godot Engine** — MIT License (engine not included).
- **GodotGooglePlayBilling plugin** (in `addons/`) — official Godot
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

# MSP Games — iOS build monorepo

300 Godot games by MR SAQLAIN PRODUCTIONS, one repo, built on GitHub Actions
(macOS runners): Godot 4.8 exports each game to an Xcode project, then
`xcodebuild archive` compiles it (unsigned until Apple signing secrets exist).

- `games/<slug>/` — older 100 games, minimal Godot projects (one IAP unlock each)
- `shared/godot200/` — shared framework + specs + sources for the new 200 games;
  each project is generated in CI by `tools/prepare_game.py`
- `games.json` — all 300: title, slug, bundle id `com.msp.<slug>`, price, IAPs
- `.github/workflows/ios-build.yml` — dispatch with slugs / all / older100 /
  new200, batched matrix, per-game summary + artifacts

Sanitized: no keystores, passwords, tokens, certificates, or build artifacts
in this repo or its history. Apple signing material lives only in GitHub
Secrets (APPLE_TEAM_ID, APPLE_DISTRIBUTION_CERT_P12_BASE64,
APPLE_DISTRIBUTION_CERT_PASSWORD, ASC_API_KEY_P8_BASE64, ASC_API_KEY_ID,
ASC_API_ISSUER_ID) — never in code.

#!/usr/bin/env python3
"""Prepare one game project for iOS export: prepare_game.py <slug> <outdir>
Older 100: copy games/<slug>. New 200: generate from shared/godot200.
Writes iOS export preset (team id from APPLE_TEAM_ID env, placeholder if absent)
and a flattened 1024x1024 icon. No secrets in repo."""
import json, os, shutil, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
slug, out = sys.argv[1], os.path.abspath(sys.argv[2])
games = {g["slug"]: g for g in json.load(open(os.path.join(ROOT, "games.json")))}
g = games[slug]
if os.path.isdir(out): shutil.rmtree(out)
if g["source_set"] == "older100":
    shutil.copytree(os.path.join(ROOT, "games", slug), out)
else:
    sh = os.path.join(ROOT, "shared/godot200")
    sys.path.insert(0, sh)
    import gen_assets, gen_game
    gen_assets.make_screenshots = lambda spec, d: None
    gen_assets.make_banner = lambda spec, p: None
    gen_game.ROOT = os.path.join(os.path.dirname(out), "_genroot")
    os.makedirs(os.path.join(gen_game.ROOT, "tools"), exist_ok=True)
    # gen_game expects ROOT/tools/framework and ROOT/games_src
    for name, target in [("framework", os.path.join(sh, "framework")),
                         ("games_src", os.path.join(sh, "games_src"))]:
        link = os.path.join(gen_game.ROOT, "tools" if name == "framework" else "", name)
        if not os.path.lexists(link): os.symlink(target, link)
    spec = next(s for s in gen_game.SPECS if s["slug"] == slug)
    proj = gen_game.build(spec, "4.8")
    shutil.copytree(proj, out)
    for d in ["listing", "keystore", "builds"]:
        shutil.rmtree(os.path.join(out, d), ignore_errors=True)
# iOS preset (older games already carry it; new games get it here)
preset_src = os.path.join(ROOT, "games", "abyssnaut", "export_presets.cfg")
preset = open(preset_src).read().replace("abyssnaut", slug)
team = os.environ.get("APPLE_TEAM_ID") or "TEAMID0000"
open(os.path.join(out, "export_presets.cfg"), "w").write(preset.replace("__TEAM_ID__", team))
# 1024 icon, no alpha
from PIL import Image
icon = Image.open(os.path.join(out, "icon.png")).convert("RGBA").resize((1024, 1024))
bg = Image.new("RGB", (1024, 1024), (0, 0, 0)); bg.paste(icon, mask=icon.split()[3])
bg.save(os.path.join(out, "icon_1024.png"))
os.makedirs(os.path.join(out, "build"), exist_ok=True)
open(os.path.join(out, "build/.gdignore"), "w").write("")
print("prepared", slug, g["source_set"], "->", out)

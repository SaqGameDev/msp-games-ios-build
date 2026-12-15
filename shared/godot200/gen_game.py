"""Assemble one game project: python3 gen_game.py <slug> [godot_version]"""
import os, shutil, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from specs import SPECS
import gen_assets

ROOT = os.path.expanduser("~/workspace/godot-200")

PROJECT = """; Engine configuration file.
; {title} - MR SAQLAIN PRODUCTIONS

config_version=5

[application]

config/name="{title}"
config/description="{tagline} Paid premium game. No ads, no in-app purchases, no accounts, no data collected."
run/main_scene="res://scenes/main.tscn"
config/features=PackedStringArray("{ver}", "Mobile")
config/icon="res://icon.png"
boot_splash/bg_color=Color({bg_r}, {bg_g}, {bg_b}, 1)

[audio]

buses/default_bus_layout="res://audio_bus_layout.tres"

[display]

window/size/viewport_width={vw}
window/size/viewport_height={vh}
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"
window/handheld/orientation="{orient}"

[input_devices]

pointing/emulate_touch_from_mouse=true
pointing/emulate_mouse_from_touch=false

[rendering]

renderer/rendering_method="mobile"
renderer/rendering_method.mobile="mobile"
textures/vram_compression/import_etc2_astc=true
environment/defaults/default_clear_color=Color({bg_r}, {bg_g}, {bg_b}, 1)
"""

PRESET_OPTS = """
gradle_build/use_gradle_build={gradle}
gradle_build/export_format={fmt}
custom_template/debug=""
custom_template/release=""
gradle_build/android_source_template=""
gradle_build/compress_native_libraries=false
gradle_build/min_sdk="24"
gradle_build/target_sdk="36"
architectures/armeabi-v7a=false
architectures/arm64-v8a=true
architectures/x86=false
architectures/x86_64=false
version/code=1
version/name="1.0.0"
package/unique_name="com.msp.{slug}"
package/name="{title}"
package/signed=true
package/app_category=2
package/retain_data_on_uninstall=false
package/exclude_from_recents=false
package/show_in_android_tv=false
package/show_in_app_library=true
package/show_as_launcher_app=true
launcher_icons/main_192x192="res://icon_192.png"
launcher_icons/adaptive_foreground_432x432="res://icon_adaptive_fg.png"
launcher_icons/adaptive_background_432x432="res://icon_adaptive_bg.png"
launcher_icons/adaptive_monochrome_432x432=""
screen/immersive_mode=true
screen/support_small=true
screen/support_normal=true
screen/support_large=true
screen/support_xlarge=true
user_data_backup/allow=false
command_line/extra_args=""
apk_expansion/enable=false
permissions/custom_permissions=PackedStringArray()
permissions/access_network_state=false
permissions/internet=false
permissions/access_wifi_state=false
permissions/camera=false
permissions/record_audio=false
permissions/vibrate=false
permissions/wake_lock=false
permissions/write_external_storage=false
permissions/read_external_storage=false
"""

PRESETS = """[preset.0]

name="Android AAB"
platform="Android"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path=""
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.0.options]
{opts_aab}
[preset.1]

name="Android APK"
platform="Android"
runnable=false
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path=""
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.1.options]
{opts_apk}"""

MAIN_TSCN = """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/main.gd" id="1_main"]

[node name="Main" type="Node2D"]
script = ExtResource("1_main")
"""

BUS_LAYOUT = """[gd_resource type="AudioBusLayout" format=3]

[resource]
bus/1/name = &"Music"
bus/1/solo = false
bus/1/mute = false
bus/1/bypass_fx = false
bus/1/volume_db = 0.0
bus/1/send = &"Master"
bus/2/name = &"SFX"
bus/2/solo = false
bus/2/mute = false
bus/2/bypass_fx = false
bus/2/volume_db = 0.0
bus/2/send = &"Master"
"""

def build(spec, ver="4.8"):
    slug = spec["slug"]
    proj = os.path.join(ROOT, "work", slug)
    if os.path.isdir(proj):
        shutil.rmtree(proj)
    for d in ["scenes", "scripts", "audio", "tests", "listing", "keystore", "builds/android"]:
        os.makedirs(os.path.join(proj, d), exist_ok=True)
    portrait = spec["orientation"] == "portrait"
    bg = spec["bg_bottom"]
    with open(os.path.join(proj, "project.godot"), "w") as f:
        f.write(PROJECT.format(title=spec["title"], tagline=spec["tagline"], ver=ver,
            vw=720 if portrait else 1280, vh=1280 if portrait else 720,
            orient=spec["orientation"],
            bg_r=round(bg[0]/255, 3), bg_g=round(bg[1]/255, 3), bg_b=round(bg[2]/255, 3)))
    opts_aab = PRESET_OPTS.format(gradle="true", fmt=1, slug=slug, title=spec["title"])
    opts_apk = PRESET_OPTS.format(gradle="false", fmt=0, slug=slug, title=spec["title"])
    with open(os.path.join(proj, "export_presets.cfg"), "w") as f:
        f.write(PRESETS.format(opts_aab=opts_aab, opts_apk=opts_apk))
    with open(os.path.join(proj, "scenes/main.tscn"), "w") as f:
        f.write(MAIN_TSCN)
    with open(os.path.join(proj, "audio_bus_layout.tres"), "w") as f:
        f.write(BUS_LAYOUT)
    fw = os.path.join(ROOT, "tools/framework")
    shutil.copy(os.path.join(fw, "main.gd"), os.path.join(proj, "scripts/main.gd"))
    shutil.copy(os.path.join(fw, "game_base.gd"), os.path.join(proj, "scripts/game_base.gd"))
    shutil.copy(os.path.join(fw, "smoke_test.gd"), os.path.join(proj, "tests/smoke_test.gd"))
    shutil.copy(os.path.join(ROOT, "games_src", slug + ".gd"), os.path.join(proj, "scripts/game_world.gd"))
    # art
    icon = gen_assets.make_icon(spec, os.path.join(proj, "icon.png"), 512)
    icon.resize((192, 192)).save(os.path.join(proj, "icon_192.png"))
    icon.save(os.path.join(proj, "listing/icon_512.png"))
    gen_assets.make_adaptive(spec, os.path.join(proj, "icon_adaptive_fg.png"),
                             os.path.join(proj, "icon_adaptive_bg.png"))
    gen_assets.make_banner(spec, os.path.join(proj, "listing/feature_graphic_1024x500.png"))
    gen_assets.make_screenshots(spec, os.path.join(proj, "listing"))
    # audio
    gen_assets.make_audio(spec, os.path.join(proj, "audio"))
    # listing metadata
    listing = f"""# {spec['title']} — store listing

- Package: com.msp.{slug}
- Price: ${spec['price']:.2f} (paid upfront, no ads, no in-app purchases)
- Category: {spec['category']}
- Orientation: {spec['orientation']}
- Publisher: MR SAQLAIN PRODUCTIONS
- Support: support@mrsaqlainproductions.com

## Short description
{spec['tagline']} {spec['mechanic']}.

## Full description
{spec['desc']}

No ads. No in-app purchases. No account. No data collected. Works fully offline.
Buy once, own it, and play whenever you like — tap Buy Now and start your first run in under a minute. Add it to your wishlist if you want to come back later, and follow MR SAQLAIN PRODUCTIONS for more premium games.

## Privacy policy
{spec['title']} does not collect, store, share, or transmit any personal data. The game contains no advertising, no analytics, and no third-party tracking, and it works fully offline. Your best score and settings are saved only on your device. Publisher: MR SAQLAIN PRODUCTIONS. Contact: support@mrsaqlainproductions.com.

## Assets
- listing/icon_512.png (512x512)
- listing/feature_graphic_1024x500.png (1024x500)
- listing/screenshot_1.png .. screenshot_4.png
"""
    with open(os.path.join(proj, "listing/listing.md"), "w") as f:
        f.write(listing)
    readme = f"""# {spec['title']}

{spec['tagline']}

{spec['desc']}

Built with Godot. Paid premium game by MR SAQLAIN PRODUCTIONS — no ads, no in-app purchases, no data collected.

- Package: com.msp.{slug}
- Orientation: {spec['orientation']}
- Controls: touch (see in-game HOW TO PLAY)
"""
    with open(os.path.join(proj, "README.md"), "w") as f:
        f.write(readme)
    with open(os.path.join(proj, "LICENSE.txt"), "w") as f:
        f.write("Copyright MR SAQLAIN PRODUCTIONS. All rights reserved.\n")
    with open(os.path.join(proj, ".gitignore"), "w") as f:
        f.write(".godot/\nandroid/\nbuilds/\n*.apk\n*.aab\n")
    print("generated", proj)
    return proj

if __name__ == "__main__":
    slug = sys.argv[1]
    ver = sys.argv[2] if len(sys.argv) > 2 else "4.8"
    spec = next(s for s in SPECS if s["slug"] == slug)
    build(spec, ver)

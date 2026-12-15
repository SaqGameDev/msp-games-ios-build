extends Control
## Grillvex — screen manager: splash, menu, level select, how-to, settings,
## credits, privacy, unlock (IAP) screen, and the game world itself.

var _screen: Control
var _world = null
var _current_level: int = 1
var _unlock_status: Label

const LEVEL_NAMES := ["First Grill", "Breakfast Rush", "Lunch Line", "The Perfect Sear", "Double Stack", "Spice Alley", "Dinner Surge", "The Critic", "Midnight Diner", "Grillvex Prime"]
const ACCENT := Color(1.000, 0.550, 0.200)

func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    var bg := ColorRect.new()
    bg.color = Color(0.10,0.05,0.03, 1)
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    _screen = Control.new()
    _screen.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(_screen)
    ShopManager.purchase_completed.connect(_on_purchase_completed)
    ShopManager.purchase_failed.connect(_on_purchase_failed)
    _show_splash()

func _clear_screen() -> void:
    get_tree().paused = false
    for c in _screen.get_children():
        c.queue_free()
    _world = null

func _title_label(text: String, size: int = 54) -> Label:
    var l := Label.new()
    l.text = text
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", ACCENT)
    return l

func _label(text: String, size: int = 20, color := Color(0.88, 0.9, 0.95)) -> Label:
    var l := Label.new()
    l.text = text
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    return l

func _button(text: String, action: Callable) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = Vector2(340, 52)
    b.add_theme_font_size_override("font_size", 21)
    b.pressed.connect(func() -> void:
        SoundManager.play("ui")
        action.call())
    return b

func _column(width: float = 760.0) -> VBoxContainer:
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 12)
    v.set_anchors_preset(Control.PRESET_CENTER)
    v.position = Vector2(-width / 2.0, -310)
    v.custom_minimum_size = Vector2(width, 620)
    _screen.add_child(v)
    return v

func _back_row(v: VBoxContainer) -> void:
    v.add_child(_button("◀ Back", func() -> void: _show_menu()))

func _show_splash() -> void:
    _clear_screen()
    var v := _column(700.0)
    v.add_child(_title_label("GRILLVEX", 64))
    var sub := _label("Hot grill. Short tempers. Perfect sear.\nby MR SAQLAIN PRODUCTIONS", 24, Color(0.7, 0.85, 1))
    sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(sub)
    var note := _label("No ads • No accounts • No data collected", 18, Color(0.55, 0.65, 0.75))
    note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(note)
    get_tree().create_timer(1.6).timeout.connect(_show_menu)

func _show_menu() -> void:
    _clear_screen()
    var v := _column(700.0)
    v.add_child(_title_label("GRILLVEX"))
    var owned := _label("FULL GAME UNLOCKED ✔" if SaveManager.full_game_owned else "DEMO — Levels 1–3 free", 20, Color(0.45, 0.95, 0.5) if SaveManager.full_game_owned else Color(1, 0.8, 0.4))
    owned.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(owned)
    v.add_child(_button("▶  Play — Level Select", func() -> void: _show_levels()))
    if not SaveManager.full_game_owned:
        v.add_child(_button("★  Unlock Full Game", func() -> void: _show_unlock()))
    v.add_child(_button("?  How to Play", func() -> void: _show_howto()))
    v.add_child(_button("⚙  Settings", func() -> void: _show_settings()))
    v.add_child(_button("✎  Credits", func() -> void: _show_credits()))
    v.add_child(_button("ⓘ  Privacy", func() -> void: _show_privacy()))
    v.add_child(_button("↺  Restore Purchase", func() -> void:
        _show_unlock()
        ShopManager.restore_purchases()))

func _show_levels() -> void:
    _clear_screen()
    var v := _column(880.0)
    v.add_child(_title_label("SELECT LEVEL", 38))
    var grid := GridContainer.new()
    grid.columns = 1 if 10 <= 6 else 2
    grid.add_theme_constant_override("h_separation", 12)
    grid.add_theme_constant_override("v_separation", 10)
    v.add_child(grid)
    for m in range(1, 10 + 1):
        var best := int(SaveManager.best_scores.get(str(m), 0))
        var suffix := ""
        if best > 0:
            suffix = "  •  Best %d" % best
        var extra: String = str(SaveManager.best_extra.get(str(m), ""))
        if extra != "":
            suffix += "  •  " + extra
        var text := "Level %d — %s%s" % [m, str(LEVEL_NAMES[m - 1]), suffix]
        if SaveManager.needs_purchase(m):
            text = "🔒 %d — %s (Full Game)" % [m, str(LEVEL_NAMES[m - 1])]
        elif m > SaveManager.unlocked_level:
            text = "🔒 %d — %s (finish previous)" % [m, str(LEVEL_NAMES[m - 1])]
        var mm := m
        var b := Button.new()
        b.text = text
        b.custom_minimum_size = Vector2(420, 46)
        b.add_theme_font_size_override("font_size", 18)
        b.pressed.connect(func() -> void:
            SoundManager.play("ui")
            _on_level_chosen(mm))
        grid.add_child(b)
    _back_row(v)

func _on_level_chosen(m: int) -> void:
    if SaveManager.needs_purchase(m):
        _show_unlock()
    elif SaveManager.can_play(m):
        _start_game(m)
    else:
        _show_levels()

func _show_howto() -> void:
    _clear_screen()
    var v := _column(820.0)
    v.add_child(_title_label("HOW TO PLAY", 40))
    v.add_child(_label("Orders queue up on the left — each wants a dish before its patience runs out.\\nTap an empty grill slot to place a raw patty. It cooks on its own: serve it while the heat bar is GREEN.\\nTap a perfectly cooked patty to serve the matching order. Burnt patties must be trashed (tap them).\\nServe the level quota before the dinner rush ends. Lost orders cost hearts — lose 3 and the kitchen closes.", 21))
    _back_row(v)

func _show_settings() -> void:
    _clear_screen()
    var v := _column(700.0)
    v.add_child(_title_label("SETTINGS", 40))
    v.add_child(_label("Music volume"))
    var music := HSlider.new()
    music.min_value = 0.0
    music.max_value = 1.0
    music.step = 0.05
    music.value = SaveManager.music_volume
    music.custom_minimum_size = Vector2(600, 40)
    music.value_changed.connect(func(val: float) -> void:
        SaveManager.music_volume = val
        SaveManager.save_game()
        SoundManager.apply_settings())
    v.add_child(music)
    v.add_child(_label("Sound effects volume"))
    var sfx := HSlider.new()
    sfx.min_value = 0.0
    sfx.max_value = 1.0
    sfx.step = 0.05
    sfx.value = SaveManager.sfx_volume
    sfx.custom_minimum_size = Vector2(600, 40)
    sfx.value_changed.connect(func(val: float) -> void:
        SaveManager.sfx_volume = val
        SaveManager.save_game()
        SoundManager.apply_settings()
        SoundManager.play("ui"))
    v.add_child(sfx)
    v.add_child(_label("Touch sensitivity"))
    var sens := HSlider.new()
    sens.min_value = 0.5
    sens.max_value = 1.8
    sens.step = 0.1
    sens.value = SaveManager.touch_sensitivity
    sens.custom_minimum_size = Vector2(600, 40)
    sens.value_changed.connect(func(val: float) -> void:
        SaveManager.touch_sensitivity = val
        SaveManager.save_game())
    v.add_child(sens)
    var mute := CheckBox.new()
    mute.text = "Mute all audio"
    mute.button_pressed = SaveManager.muted
    mute.add_theme_font_size_override("font_size", 20)
    mute.toggled.connect(func(on: bool) -> void:
        SaveManager.muted = on
        SaveManager.save_game()
        SoundManager.apply_settings())
    v.add_child(mute)
    _back_row(v)

func _show_credits() -> void:
    _clear_screen()
    var v := _column(760.0)
    v.add_child(_title_label("CREDITS", 40))
    v.add_child(_label("Grillvex\n\nDesigned, developed and published by\nMR SAQLAIN PRODUCTIONS\n\nEngine: Godot 4 (MIT licence)\nAll sound effects and music were generated procedurally\nfor this game. No third-party assets.\n\nThank you for playing — and for supporting premium,\nno-ads game development.", 21))
    _back_row(v)

func _show_privacy() -> void:
    _clear_screen()
    var v := _column(820.0)
    v.add_child(_title_label("PRIVACY", 40))
    v.add_child(_label("Grillvex respects your privacy:\n\n• No ads of any kind.\n• No analytics, trackers or third-party SDKs.\n• No accounts and no sign-in.\n• We collect NO personal data. Your progress and settings\n  are stored only on your device.\n• The single in-app purchase is processed entirely by\n  Google Play / the Apple App Store — we never see or\n  store your payment details.\n\nPublisher: MR SAQLAIN PRODUCTIONS\nSupport: support@mrsaqlainproductions.com", 20))
    _back_row(v)

func _show_unlock() -> void:
    _clear_screen()
    var v := _column(780.0)
    v.add_child(_title_label("UNLOCK FULL GAME", 40))
    var price := ShopManager.price_text
    var price_line := "One purchase unlocks Levels 4–10, forever. No ads, no subscriptions, no other in-app purchases."
    if price != "":
        price_line = "Price: %s — %s" % [price, price_line]
    v.add_child(_label(price_line, 21))
    _unlock_status = _label("", 19, Color(1, 0.85, 0.4))
    v.add_child(_unlock_status)
    if SaveManager.full_game_owned:
        _unlock_status.text = "You already own the full game. Thank you!"
    elif ShopManager.is_store_available():
        _unlock_status.text = "Purchasing via %s…" % ShopManager.platform_name()
        v.add_child(_button("★  Buy — Unlock Full Game", func() -> void: ShopManager.buy_unlock()))
        v.add_child(_button("↺  Restore Purchase", func() -> void: ShopManager.restore_purchases()))
    elif OS.has_feature("editor"):
        _unlock_status.text = "Editor test mode: the store is not available here."
        v.add_child(_button("★  [DEBUG] Unlock (editor only)", func() -> void:
            if ShopManager.debug_unlock():
                _show_unlock()))
    else:
        _unlock_status.text = "Unlock available on Android / iOS — get Grillvex on Google Play or the App Store to unlock the full game."
    _back_row(v)

func _on_purchase_completed() -> void:
    if is_inside_tree() and _world == null:
        _show_unlock()
        if _unlock_status != null and is_instance_valid(_unlock_status):
            _unlock_status.text = "✔ Full game unlocked! All levels are open."

func _on_purchase_failed(message: String) -> void:
    if _unlock_status != null and is_instance_valid(_unlock_status):
        _unlock_status.text = message

func _start_game(n: int) -> void:
    _clear_screen()
    _current_level = n
    _world = preload("res://scripts/game_world.gd").new()
    _world.setup(n)
    _world.exit_to_menu.connect(_show_menu)
    _world.request_unlock.connect(_show_unlock)
    _world.play_level.connect(func(nxt: int) -> void: _start_game(nxt))
    _screen.add_child(_world)

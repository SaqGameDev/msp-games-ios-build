extends Control
## Frontline Strike — screen manager: splash, menu, mission select, settings,
## credits, privacy, unlock (IAP) screen, and the game world itself.

var _screen: Control
var _world: Node2D = null
var _current_mission: int = 1
var _unlock_status: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_screen = Control.new()
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_screen)
	ShopManager.purchase_completed.connect(_on_purchase_completed)
	ShopManager.purchase_failed.connect(_on_purchase_failed)
	_show_splash()

# ------------------------------------------------------------ helpers

func _clear_screen() -> void:
	for c in _screen.get_children():
		c.queue_free()
	if _world != null:
		_world.queue_free()
		_world = null

func _title_label(text: String, size: int = 54) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 0.78, 0.22))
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
	b.custom_minimum_size = Vector2(340, 54)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(func() -> void:
		SoundManager.play("ui")
		action.call())
	return b

func _column(width: float = 760.0) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.position = Vector2(-width / 2.0, -300)
	v.custom_minimum_size = Vector2(width, 600)
	_screen.add_child(v)
	return v

func _back_row(v: VBoxContainer) -> void:
	v.add_child(_button("◀ Back", func() -> void: _show_menu()))

# ------------------------------------------------------------ screens

func _show_splash() -> void:
	_clear_screen()
	var v := _column(700.0)
	v.add_child(_title_label("FRONTLINE STRIKE", 64))
	var sub := _label("A premium twin-stick shooter by\nMR SAQLAIN PRODUCTIONS", 24, Color(0.7, 0.85, 1))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var note := _label("No ads • No accounts • No data collected", 18, Color(0.55, 0.65, 0.75))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(note)
	get_tree().create_timer(1.6).timeout.connect(_show_menu)

func _show_menu() -> void:
	_clear_screen()
	var v := _column(700.0)
	v.add_child(_title_label("FRONTLINE STRIKE"))
	var owned := _label("FULL GAME UNLOCKED ✔" if SaveManager.full_game_owned else "DEMO — Missions 1–2 free", 20, Color(0.45, 0.95, 0.5) if SaveManager.full_game_owned else Color(1, 0.8, 0.4))
	owned.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(owned)
	v.add_child(_button("▶  Play — Mission Select", func() -> void: _show_missions()))
	if not SaveManager.full_game_owned:
		v.add_child(_button("★  Unlock Full Game", func() -> void: _show_unlock()))
	v.add_child(_button("⚙  Settings", func() -> void: _show_settings()))
	v.add_child(_button("✎  Credits", func() -> void: _show_credits()))
	v.add_child(_button("ⓘ  Privacy", func() -> void: _show_privacy()))
	v.add_child(_button("↺  Restore Purchase", func() -> void:
		_show_unlock()
		ShopManager.restore_purchases()))

func _show_missions() -> void:
	_clear_screen()
	var v := _column(820.0)
	v.add_child(_title_label("SELECT MISSION", 40))
	var names := {
		1: "Boot Camp Breach", 2: "Supply Yard Siege", 3: "Convoy Ambush",
		4: "Night Raid", 5: "Iron Crossfire", 6: "Frontline Final — BOSS",
	}
	for m in range(1, 7):
		var best := int(SaveManager.best_scores.get(str(m), 0))
		var suffix := ""
		if best > 0:
			suffix = "  •  Best %d" % best
		var text := "Mission %d — %s%s" % [m, str(names[m]), suffix]
		if SaveManager.needs_purchase(m):
			text = "🔒 Mission %d — %s  (Full Game)" % [m, str(names[m])]
		elif m > SaveManager.unlocked_mission:
			text = "🔒 Mission %d — %s  (finish previous)" % [m, str(names[m])]
		var mm := m
		v.add_child(_button(text, func() -> void: _on_mission_chosen(mm)))
	_back_row(v)

func _on_mission_chosen(m: int) -> void:
	if SaveManager.needs_purchase(m):
		_show_unlock()
	elif SaveManager.can_play(m):
		_start_game(m)
	else:
		_show_missions()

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
	v.add_child(_label("FRONTLINE STRIKE\n\nDesigned, developed and published by\nMR SAQLAIN PRODUCTIONS\n\nEngine: Godot 4 (MIT licence)\nAll sound effects and music were generated procedurally\nfor this game. No third-party assets.\n\nThank you for playing — and for supporting premium,\nno-ads game development.", 21))
	_back_row(v)

func _show_privacy() -> void:
	_clear_screen()
	var v := _column(820.0)
	v.add_child(_title_label("PRIVACY", 40))
	v.add_child(_label("Frontline Strike respects your privacy:\n\n• No ads of any kind.\n• No analytics, trackers or third-party SDKs.\n• No accounts and no sign-in.\n• We collect NO personal data. Your progress and settings\n  are stored only on your device.\n• The single in-app purchase is processed entirely by\n  Google Play / the Apple App Store — we never see or\n  store your payment details.\n\nPublisher: MR SAQLAIN PRODUCTIONS\nSupport: support@mrsaqlainproductions.com", 20))
	_back_row(v)

func _show_unlock() -> void:
	_clear_screen()
	var v := _column(780.0)
	v.add_child(_title_label("UNLOCK FULL GAME", 40))
	var price := ShopManager.price_text
	var price_line := "One purchase unlocks Missions 3–6 (including the Warlord boss fight), forever. No ads, no subscriptions, no other in-app purchases."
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
		# Desktop / Windows build: Microsoft/Google/Apple storefronts are not
		# integrated here, so the unlock is sold only in the mobile builds.
		_unlock_status.text = "Unlock available on Android / iOS — get Frontline Strike on Google Play or the App Store to unlock the full game."
	_back_row(v)

func _on_purchase_completed() -> void:
	if is_inside_tree():
		_show_unlock()
		if _unlock_status != null and is_instance_valid(_unlock_status):
			_unlock_status.text = "✔ Full game unlocked! Missions 3–6 are open."

func _on_purchase_failed(message: String) -> void:
	if _unlock_status != null and is_instance_valid(_unlock_status):
		_unlock_status.text = message

# ------------------------------------------------------------ game

func _start_game(m: int) -> void:
	_clear_screen()
	_current_mission = m
	_world = preload("res://scripts/game_world.gd").new()
	_world.set("mission", m)
	_world.connect("exit_to_menu", _show_menu)
	_world.connect("request_unlock", func() -> void:
		_show_unlock())
	_world.connect("restart_mission", func() -> void: _start_game(_current_mission))
	_world.connect("play_mission", func(next: int) -> void: _start_game(next))
	_screen.add_child(_world)

extends Node2D
## Shell: menu / how-to / pause / game-over, HUD, score, best-score save, audio.
## The game itself lives in scripts/game_world.gd (extends game_base.gd).

const GameWorld := preload("res://scripts/game_world.gd")
const SOUND_NAMES := ["ui", "tap", "good", "bad", "pop", "coin", "hit", "jump", "win", "lose", "power", "hurt"]

var vw: float = 720.0
var vh: float = 1280.0
var top_pad: float = 120.0
var font: Font
var world: Node2D
var meta: Dictionary = {}
var state: String = "menu"  # menu | playing | paused | over
var show_howto: bool = false
var score: int = 0
var best: int = 0
var plays: int = 0
var hud_text: String = ""
var over_headline: String = ""
var over_win: bool = false
var muted: bool = false
var buttons: Array = []  # {rect, label, action, primary}
var _pool: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _streams: Dictionary = {}
var _time: float = 0.0

func _ready() -> void:
	var vp := get_viewport_rect().size
	vw = vp.x
	vh = vp.y
	top_pad = 118.0 if vh > vw else 92.0
	font = ThemeDB.fallback_font
	_load_save()
	world = GameWorld.new()
	add_child(world)
	world.setup(self)
	meta = world.meta()
	world.start_game()  # attract backdrop behind the menu
	_init_audio()
	get_viewport().size_changed.connect(_on_size_changed)

func _on_size_changed() -> void:
	var vp := get_viewport_rect().size
	vw = vp.x
	vh = vp.y
	top_pad = 118.0 if vh > vw else 92.0
	if world:
		world.setup(self)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if state == "playing":
			_pause()
		elif state == "paused":
			_resume()
		elif state == "over":
			state = "menu"
		else:
			get_tree().quit()
		queue_redraw()

# ---------- audio ----------
func _init_audio() -> void:
	for i in range(12):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -14.0
	add_child(_music)
	for n in SOUND_NAMES:
		var path := "res://audio/%s.wav" % n
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
	var mpath := "res://audio/music.wav"
	if ResourceLoader.exists(mpath):
		var stream: AudioStreamWAV = load(mpath)
		if stream:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
			_music.stream = stream
			if not muted:
				_music.play()

func sfx(sound_name: String, pitch: float = 1.0) -> void:
	if muted or not _streams.has(sound_name):
		return
	for p in _pool:
		if not p.playing:
			p.stream = _streams[sound_name]
			p.pitch_scale = pitch * randf_range(0.96, 1.04)
			p.play()
			return

func _toggle_mute() -> void:
	muted = not muted
	if muted:
		_music.stop()
	elif _music.stream:
		_music.play()
	_save()

# ---------- save ----------
func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://save.cfg") == OK:
		best = int(cfg.get_value("game", "best", 0))
		plays = int(cfg.get_value("game", "plays", 0))
		muted = bool(cfg.get_value("game", "muted", false))

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "best", best)
	cfg.set_value("game", "plays", plays)
	cfg.set_value("game", "muted", muted)
	cfg.save("user://save.cfg")

# ---------- game API used by worlds ----------
func add_score(n: int) -> void:
	score += n

func set_score(n: int) -> void:
	score = n

func set_hud(s: String) -> void:
	hud_text = s

func end_game(win: bool, headline: String) -> void:
	if state != "playing":
		return
	over_win = win
	over_headline = headline
	state = "over"
	if score > best:
		best = score
	_save()
	sfx("win" if win else "lose")
	queue_redraw()

# ---------- flow ----------
func _start_play() -> void:
	score = 0
	hud_text = ""
	plays += 1
	_save()
	world.setup(self)
	world.start_game()
	state = "playing"
	show_howto = false
	sfx("ui")

func _pause() -> void:
	if state == "playing":
		state = "paused"
		sfx("ui")

func _resume() -> void:
	if state == "paused":
		state = "playing"
		sfx("ui")

func _to_menu() -> void:
	state = "menu"
	world.setup(self)
	world.start_game()
	sfx("ui")

func _process(delta: float) -> void:
	_time += delta
	if state == "playing":
		world.process_game(delta)
	world.queue_redraw()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		return
	if event is InputEventScreenTouch and event.pressed:
		for b in buttons:
			if b.rect.has_point(event.position):
				_on_action(b.action)
				get_viewport().set_input_as_handled()
				return
	if state == "playing":
		world.handle_input(event)

func _on_action(action: String) -> void:
	match action:
		"play": _start_play()
		"howto": show_howto = not show_howto; sfx("ui")
		"pause": _pause()
		"resume": _resume()
		"restart": _start_play()
		"menu": _to_menu()
		"mute": _toggle_mute()
	queue_redraw()

# ---------- drawing ----------
func _draw() -> void:
	buttons.clear()
	var accent: Color = meta.get("accent", Color(1, 0.8, 0.2))
	var accent2: Color = meta.get("accent2", Color(0.2, 0.9, 0.6))
	if state == "playing" or state == "paused":
		_draw_hud(accent)
	if state == "menu":
		_draw_menu(accent, accent2)
	elif state == "paused":
		_dim()
		_panel_title("PAUSED", accent)
		_button_stack([["RESUME", "resume", true], ["RESTART", "restart", false], ["MENU", "menu", false]])
	elif state == "over":
		_dim()
		_panel_title(over_headline, accent2 if over_win else accent)
		var cy := vh * 0.40
		_txt("SCORE  %d" % score, vw * 0.5, cy, 54, Color.WHITE)
		_txt("BEST  %d" % best, vw * 0.5, cy + 64.0, 36, Color(1, 1, 1, 0.75))
		_button_stack([["PLAY AGAIN", "play", true], ["MENU", "menu", false]])

func _txt(s: String, cx: float, y: float, size: int, color: Color) -> void:
	draw_string(font, Vector2(cx - vw * 0.5, y), s, HORIZONTAL_ALIGNMENT_CENTER, vw, size, color)

func _dim() -> void:
	draw_rect(Rect2(0, 0, vw, vh), Color(0, 0, 0, 0.62))

func _panel_title(s: String, color: Color) -> void:
	_txt(s, vw * 0.5, vh * 0.30, 64, color)

func _draw_hud(accent: Color) -> void:
	draw_rect(Rect2(0, 0, vw, top_pad - 14.0), Color(0, 0, 0, 0.38))
	draw_string(font, Vector2(24, top_pad - 44.0), "SCORE %d" % score, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color.WHITE)
	if hud_text != "":
		_txt(hud_text, vw * 0.5, top_pad - 44.0, 36, accent)
	var pr := Rect2(vw - 96.0, 16.0, 76.0, top_pad - 46.0)
	_rr(pr, Color(1, 1, 1, 0.16), 16)
	_txt("II", pr.get_center().x, pr.get_center().y + 16.0, 40, Color.WHITE)
	buttons.append({"rect": pr, "label": "II", "action": "pause", "primary": false})

func _draw_menu(accent: Color, accent2: Color) -> void:
	_dim()
	var title: String = meta.get("title", "Game")
	var words := title.split(" ")
	var ty := vh * 0.20
	if words.size() >= 2 and vw < vh:
		_txt(words[0].to_upper(), vw * 0.5, ty, 84, Color.WHITE)
		_txt(" ".join(words.slice(1)).to_upper(), vw * 0.5, ty + 92.0, 84, accent)
		ty += 92.0
	else:
		_txt(title.to_upper(), vw * 0.5, ty, 76, Color.WHITE)
	_txt(meta.get("tagline", ""), vw * 0.5, ty + 62.0, 32, Color(1, 1, 1, 0.85))
	if best > 0:
		_txt("BEST  %d" % best, vw * 0.5, ty + 116.0, 34, accent2)
	if show_howto:
		var lines: Array = meta.get("howto", [])
		var ly := vh * 0.52
		for line in lines:
			_txt(str(line), vw * 0.5, ly, 32, Color.WHITE)
			ly += 48.0
		_button_stack([["PLAY", "play", true], ["CLOSE", "howto", false]])
	else:
		_button_stack([["PLAY", "play", true], ["HOW TO PLAY", "howto", false]])
	# mute toggle, bottom corner
	var mr := Rect2(vw - 110.0, vh - 96.0, 86.0, 72.0)
	_rr(mr, Color(1, 1, 1, 0.16), 16)
	_txt("MUTE" if not muted else "SOUND", mr.get_center().x, mr.get_center().y + 11.0, 26, Color.WHITE)
	buttons.append({"rect": mr, "label": "mute", "action": "mute", "primary": false})
	_txt("MR SAQLAIN PRODUCTIONS", vw * 0.5, vh - 34.0, 24, Color(1, 1, 1, 0.55))

func _button_stack(items: Array) -> void:
	var bw := minf(vw * 0.72, 520.0)
	var bh := 92.0
	var gap := 26.0
	var total := items.size() * bh + (items.size() - 1) * gap
	var y := vh * 0.66 - total * 0.5
	if state == "menu" and show_howto:
		y = vh * 0.78 - total * 0.5
	var accent: Color = meta.get("accent", Color(1, 0.8, 0.2))
	for it in items:
		var rect := Rect2(vw * 0.5 - bw * 0.5, y, bw, bh)
		var primary: bool = it[2]
		_rr(rect, accent if primary else Color(1, 1, 1, 0.18), 24)
		_txt(it[0], rect.get_center().x, rect.get_center().y + 17.0, 42,
			Color(0.08, 0.06, 0.02) if primary else Color.WHITE)
		buttons.append({"rect": rect, "label": it[0], "action": it[1], "primary": primary})
		y += bh + gap

func _rr(rect: Rect2, color: Color, radius: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	draw_style_box(sb, rect)

extends Node2D
## Recallix — memory cards with a shrinking peek and skull trap pairs.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 8
const GAME_TITLE := "Recallix"
const ACCENT := Color(0.850, 0.650, 1.000)
const ACCENT2 := Color(0.400, 0.950, 0.850)
const GLYPHS := ["★", "♥", "♦", "♣", "☀", "☾", "⚑", "✿", "♞"]
const GCARD := [Color(0.98, 0.45, 0.40), Color(0.40, 0.75, 1.0), Color(0.55, 0.95, 0.50), Color(1.0, 0.85, 0.35), Color(0.80, 0.55, 1.0), Color(1.0, 0.60, 0.80), Color(0.45, 0.95, 0.85), Color(0.95, 0.70, 0.45), Color(0.70, 0.85, 0.45)]

var cards: Array = []
var cols := 4
var pairs := 4
var peek_t := 3.0
var peek_done := false
var open_idx: Array = []
var lock_t := 0.0
var matched := 0
var time_left := 75.0


# ---- shared world framework (injected by factory) ----
const VW := 1280.0
const VH := 720.0
var level: int = 1
var score: int = 0
var elapsed: float = 0.0
var finished: bool = false
var shake: float = 0.0
var flash_t: float = 0.0
var flash_color: Color = Color(1, 0.15, 0.15)
var particles: Array = []
var floaters: Array = []
var hud_layer: CanvasLayer
var _score_lbl: Label
var _info_lbl: Label
var _sub_lbl: Label
var _banner_lbl: Label
var _banner_t: float = 0.0
var _vignette: ColorRect
var _pause_ov: PanelContainer
var _end_ov: PanelContainer
var _end_title: Label
var _end_detail: Label
var _end_next: Button
var _accent: Color = Color(1, 0.8, 0.25)

func setup(l: int) -> void:
    level = l

func _c_init(accent: Color) -> void:
    _accent = accent
    hud_layer = CanvasLayer.new()
    hud_layer.layer = 10
    add_child(hud_layer)
    _vignette = ColorRect.new()
    _vignette.color = Color(1, 0, 0, 0)
    _vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
    _vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hud_layer.add_child(_vignette)
    var title_lbl := _mk_label(GAME_TITLE, 17, _accent)
    title_lbl.position = Vector2(18, 10)
    hud_layer.add_child(title_lbl)
    _score_lbl = _mk_label("SCORE 0", 21, Color(1, 0.9, 0.45))
    _score_lbl.position = Vector2(18, 34)
    hud_layer.add_child(_score_lbl)
    _info_lbl = _mk_label("", 21, Color(0.92, 0.95, 1.0))
    _info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _info_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
    _info_lbl.position = Vector2(-350, 12)
    _info_lbl.custom_minimum_size = Vector2(700, 30)
    hud_layer.add_child(_info_lbl)
    _sub_lbl = _mk_label("", 17, Color(0.7, 0.8, 0.92))
    _sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _sub_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
    _sub_lbl.position = Vector2(-350, 40)
    _sub_lbl.custom_minimum_size = Vector2(700, 26)
    hud_layer.add_child(_sub_lbl)
    _banner_lbl = _mk_label("", 42, Color(1, 0.85, 0.3))
    _banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _banner_lbl.set_anchors_preset(Control.PRESET_CENTER)
    _banner_lbl.position = Vector2(-450, -170)
    _banner_lbl.custom_minimum_size = Vector2(900, 60)
    hud_layer.add_child(_banner_lbl)
    var pause_btn := Button.new()
    pause_btn.text = "II"
    pause_btn.add_theme_font_size_override("font_size", 20)
    pause_btn.custom_minimum_size = Vector2(54, 46)
    pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    pause_btn.position = Vector2(-70, 12)
    pause_btn.process_mode = Node.PROCESS_MODE_ALWAYS
    pause_btn.pressed.connect(_c_toggle_pause)
    hud_layer.add_child(pause_btn)
    _build_overlays()

func _mk_label(text: String, size: int, color := Color.WHITE) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
    l.add_theme_constant_override("shadow_offset_x", 2)
    l.add_theme_constant_override("shadow_offset_y", 2)
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return l

func _mk_button(text: String) -> Button:
    var b := Button.new()
    b.text = text
    b.add_theme_font_size_override("font_size", 22)
    b.custom_minimum_size = Vector2(250, 52)
    return b

func _make_overlay() -> PanelContainer:
    var panel := PanelContainer.new()
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.position = Vector2(-210, -210)
    panel.custom_minimum_size = Vector2(420, 420)
    panel.process_mode = Node.PROCESS_MODE_ALWAYS
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.05, 0.06, 0.11, 0.96)
    style.border_color = _accent
    style.border_width_bottom = 2
    style.border_width_top = 2
    style.border_width_left = 2
    style.border_width_right = 2
    style.corner_radius_bottom_left = 12
    style.corner_radius_bottom_right = 12
    style.corner_radius_top_left = 12
    style.corner_radius_top_right = 12
    style.content_margin_left = 24
    style.content_margin_right = 24
    style.content_margin_top = 24
    style.content_margin_bottom = 24
    panel.add_theme_stylebox_override("panel", style)
    var vbox := VBoxContainer.new()
    vbox.name = "VBox"
    vbox.add_theme_constant_override("separation", 14)
    vbox.alignment = BoxContainer.ALIGNMENT_CENTER
    panel.add_child(vbox)
    var title := _mk_label("", 34, _accent)
    title.name = "Title"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    vbox.add_child(title)
    panel.visible = false
    return panel

func _build_overlays() -> void:
    _pause_ov = _make_overlay()
    var pv := _pause_ov.get_node("VBox") as VBoxContainer
    (pv.get_node("Title") as Label).text = "PAUSED"
    var resume_b := _mk_button("Resume")
    resume_b.pressed.connect(_c_toggle_pause)
    pv.add_child(resume_b)
    var restart_b := _mk_button("Restart")
    restart_b.pressed.connect(func() -> void:
        get_tree().paused = false
        play_level.emit(level))
    pv.add_child(restart_b)
    var quit_b := _mk_button("Quit to Menu")
    quit_b.pressed.connect(func() -> void:
        get_tree().paused = false
        exit_to_menu.emit())
    pv.add_child(quit_b)
    hud_layer.add_child(_pause_ov)
    _end_ov = _make_overlay()
    var ev := _end_ov.get_node("VBox") as VBoxContainer
    _end_title = ev.get_node("Title") as Label
    _end_detail = _mk_label("", 20)
    _end_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _end_detail.custom_minimum_size = Vector2(360, 90)
    ev.add_child(_end_detail)
    _end_next = _mk_button("Next")
    _end_next.pressed.connect(_c_on_next)
    ev.add_child(_end_next)
    var retry_b := _mk_button("Play Again")
    retry_b.pressed.connect(func() -> void: play_level.emit(level))
    ev.add_child(retry_b)
    var menu_b := _mk_button("Main Menu")
    menu_b.pressed.connect(func() -> void: exit_to_menu.emit())
    ev.add_child(menu_b)
    hud_layer.add_child(_end_ov)

func _c_toggle_pause() -> void:
    if finished:
        return
    get_tree().paused = not get_tree().paused
    _pause_ov.visible = get_tree().paused

func _c_pause_input(event: InputEvent) -> bool:
    if event is InputEventKey:
        var k := event as InputEventKey
        if k.pressed and not k.echo and (k.keycode == KEY_ESCAPE or k.keycode == KEY_P):
            _c_toggle_pause()
            return true
    return false

func _c_on_next() -> void:
    if level >= GAME_TOTAL:
        exit_to_menu.emit()
    elif SaveManager.needs_purchase(level + 1):
        request_unlock.emit()
    else:
        play_level.emit(level + 1)

func _c_win(detail: String, extra: String = "") -> void:
    if finished:
        return
    finished = true
    SaveManager.complete_level(level, score, extra)
    SoundManager.play("win")
    _end_title.text = "VICTORY!"
    _end_detail.text = detail + "\nScore: %d" % score
    if level >= GAME_TOTAL:
        _end_next.text = "Finish"
        _end_next.visible = true
    elif SaveManager.needs_purchase(level + 1):
        _end_next.text = "Next 🔒 Full Game"
        _end_next.visible = true
    else:
        _end_next.text = "Next Level ▶"
        _end_next.visible = true
    _end_ov.visible = true

func _c_lose(detail: String) -> void:
    if finished:
        return
    finished = true
    SoundManager.play("lose")
    _end_title.text = "GAME OVER"
    _end_detail.text = detail + "\nScore: %d" % score
    _end_next.visible = false
    _end_ov.visible = true

func _c_banner(text: String, dur: float = 2.0) -> void:
    _banner_lbl.text = text
    _banner_t = dur

func _c_set_info(t: String) -> void:
    _info_lbl.text = t

func _c_set_sub(t: String) -> void:
    _sub_lbl.text = t

func _c_add_score(n: int, pos := Vector2.ZERO) -> void:
    score += n
    _score_lbl.text = "SCORE %d" % score
    if pos != Vector2.ZERO and n != 0:
        add_floater(pos, "+%d" % n, Color(1, 0.9, 0.4))

func _c_shake(amount: float) -> void:
    shake = maxf(shake, amount)

func _c_flash(strength: float = 0.7, color := Color(1, 0.15, 0.15)) -> void:
    flash_color = color
    flash_t = maxf(flash_t, strength)

func spawn_particle(pos: Vector2, vel: Vector2, life: float, color: Color, size: float, grav: float = 0.0) -> void:
    particles.append({"pos": pos, "vel": vel, "life": life, "max": life, "color": color, "size": size, "grav": grav})

func spawn_explosion(pos: Vector2, color: Color, count: int = 18, speed: float = 250.0) -> void:
    var p := CPUParticles2D.new()
    p.amount = count
    p.one_shot = true
    p.explosiveness = 0.92
    p.lifetime = 0.65
    p.position = pos
    p.direction = Vector2.ZERO
    p.spread = 180.0
    p.initial_velocity_min = speed * 0.35
    p.initial_velocity_max = speed
    p.gravity = Vector2(0, 300)
    p.scale_amount_min = 2.0
    p.scale_amount_max = 4.5
    p.color = color
    add_child(p)
    p.emitting = true
    get_tree().create_timer(1.4).timeout.connect(p.queue_free)
    for i in range(count / 2):
        var a := randf() * TAU
        spawn_particle(pos, Vector2(cos(a), sin(a)) * randf_range(speed * 0.3, speed), randf_range(0.3, 0.7), color, randf_range(2.0, 4.0), 260.0)
    _c_shake(6.0)

func add_floater(pos: Vector2, text: String, color: Color) -> void:
    floaters.append({"pos": pos, "text": text, "color": color, "life": 0.9})

func _c_fx_update(delta: float) -> void:
    if _banner_t > 0.0:
        _banner_t -= delta
        if _banner_t <= 0.0:
            _banner_lbl.text = ""
    if shake > 0.1:
        shake = lerpf(shake, 0.0, delta * 7.0)
        position = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
    elif position != Vector2.ZERO:
        position = Vector2.ZERO
    if flash_t > 0.0:
        flash_t = maxf(0.0, flash_t - delta * 1.8)
        var c := flash_color
        c.a = flash_t * 0.4
        _vignette.color = c
    for i in range(particles.size() - 1, -1, -1):
        var p: Dictionary = particles[i]
        p["life"] = float(p["life"]) - delta
        if float(p["life"]) <= 0.0:
            particles.remove_at(i)
            continue
        var v: Vector2 = p["vel"]
        v.y += float(p["grav"]) * delta
        p["vel"] = v
        p["pos"] = (p["pos"] as Vector2) + v * delta
    for i in range(floaters.size() - 1, -1, -1):
        var f: Dictionary = floaters[i]
        f["life"] = float(f["life"]) - delta
        if float(f["life"]) <= 0.0:
            floaters.remove_at(i)
            continue
        f["pos"] = (f["pos"] as Vector2) + Vector2(0, -46) * delta

func _c_draw_fx() -> void:
    for p in particles:
        var c: Color = p["color"]
        c.a = clampf(float(p["life"]) / float(p["max"]), 0.0, 1.0)
        draw_circle(p["pos"], float(p["size"]), c)
    for f in floaters:
        var c: Color = f["color"]
        c.a = clampf(float(f["life"]) / 0.9, 0.0, 1.0)
        draw_string(ThemeDB.fallback_font, f["pos"], str(f["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 21, c)

func _c_keys() -> Vector2:
    var v := Vector2.ZERO
    if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
        v.x -= 1.0
    if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
        v.x += 1.0
    if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
        v.y -= 1.0
    if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
        v.y += 1.0
    return v


func _ready() -> void:
    _c_init(ACCENT)
    _start_level()

func _start_level() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 15000 + level * 181
    pairs = 3 + level
    cols = 4 if pairs <= 6 else 6
    var vals := []
    for i in range(pairs):
        vals.append(i)
        vals.append(i)
    if level >= 4:
        vals.append(99)
        vals.append(99)
    vals.shuffle()
    cards = []
    for i in range(vals.size()):
        cards.append({"v": int(vals[i]), "up": true, "done": false})
    peek_t = maxf(1.1, 3.6 - float(level) * 0.3)
    peek_done = false
    open_idx = []
    lock_t = 0.0
    matched = 0
    time_left = 55.0 + float(vals.size()) * 4.5
    _c_banner("MEMORISE!" , 1.4)
    _upd()

func _total_pairs() -> int:
    return pairs + (1 if level >= 4 else 0)

func _upd() -> void:
    _c_set_info("PAIRS %d/%d   %.0fs" % [matched, _total_pairs(), time_left])
    _c_set_sub("Peek %.1fs — traps (☠) cost time when matched" % peek_t)

func _card_rect(i: int) -> Rect2:
    var cw := 118.0
    var ch := 148.0
    var gx := 14.0
    var gy := 16.0
    var rows := int(ceil(float(cards.size()) / float(cols)))
    var total_w := float(cols) * cw + float(cols - 1) * gx
    var total_h := float(rows) * ch + float(rows - 1) * gy
    var x0 := (VW - total_w) * 0.5
    var y0 := 150.0 + (500.0 - total_h) * 0.5
    var cx := i % cols
    var cy := i / cols
    return Rect2(x0 + float(cx) * (cw + gx), y0 + float(cy) * (ch + gy), cw, ch)

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    var pos := Vector2.ZERO
    var tapped := false
    if event is InputEventScreenTouch and event.pressed:
        pos = (event as InputEventScreenTouch).position
        tapped = true
    if event is InputEventMouseButton and event.pressed:
        pos = (event as InputEventMouseButton).position
        tapped = true
    if tapped and peek_done and lock_t <= 0.0 and not finished:
        for i in range(cards.size()):
            if _card_rect(i).has_point(pos):
                _flip(i)
                break

func _flip(i: int) -> void:
    var c: Dictionary = cards[i]
    if bool(c["done"]) or open_idx.has(i):
        return
    c["up"] = true
    cards[i] = c
    open_idx.append(i)
    SoundManager.play("flip")
    if open_idx.size() == 2:
        var a: Dictionary = cards[open_idx[0]]
        var b: Dictionary = cards[open_idx[1]]
        if int(a["v"]) == int(b["v"]):
            a["done"] = true
            b["done"] = true
            cards[open_idx[0]] = a
            cards[open_idx[1]] = b
            if int(a["v"]) == 99:
                time_left -= 6.0
                _c_add_score(-50 if score >= 50 else 0, _card_rect(open_idx[0]).get_center())
                _c_set_sub("TRAP PAIR! −6s")
                SoundManager.play("wrong")
            else:
                matched += 1
                _c_add_score(100, _card_rect(open_idx[0]).get_center())
                SoundManager.play("match")
            open_idx = []
            if matched + (1 if level >= 4 else 0) >= _total_pairs() and _all_done():
                _c_add_score(int(time_left) * 2)
                _c_win("All pairs recalled with %.0fs to spare!" % time_left)
        else:
            lock_t = 0.75
            SoundManager.play("wrong", 0.8)
        _upd()

func _all_done() -> bool:
    for c in cards:
        if not bool(c["done"]):
            return false
    return true

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    if not peek_done:
        peek_t -= delta
        if peek_t <= 0.0:
            peek_done = true
            for i in range(cards.size()):
                var c: Dictionary = cards[i]
                if not bool(c["done"]):
                    c["up"] = false
                    cards[i] = c
            SoundManager.play("peek")
            _c_banner("RECALL!", 0.8)
    else:
        time_left -= delta
        if time_left <= 0.0:
            SoundManager.play("lose")
            _c_lose("Time! %d/%d pairs found." % [matched, _total_pairs()])
            queue_redraw()
            return
    if lock_t > 0.0:
        lock_t -= delta
        if lock_t <= 0.0 and open_idx.size() == 2:
            for i in open_idx:
                var c: Dictionary = cards[i]
                c["up"] = false
                cards[i] = c
            open_idx = []
    if int(elapsed * 4.0) != int((elapsed - delta) * 4.0):
        _upd()
    queue_redraw()

func smoke_exercise() -> Dictionary:
    peek_done = true
    for i in range(cards.size()):
        var c: Dictionary = cards[i]
        c["up"] = false
        cards[i] = c
    # find first real pair
    var first := {}
    var pair := [-1, -1]
    for i in range(cards.size()):
        var v := int(cards[i]["v"])
        if v == 99:
            continue
        if first.has(v):
            pair = [int(first[v]), i]
            break
        first[v] = i
    _flip(pair[0])
    _flip(pair[1])
    return {"ok": matched >= 1, "matched": matched}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.05, 0.04, 0.09))
    for i in range(cards.size()):
        var r := _card_rect(i)
        var c: Dictionary = cards[i]
        var v := int(c["v"])
        if bool(c["done"]):
            draw_rect(r, Color(0.20, 0.35, 0.22))
            draw_rect(r, Color(0.5, 0.9, 0.5, 0.5), false, 2.0)
        elif bool(c["up"]):
            draw_rect(r, Color(0.92, 0.93, 0.98))
        else:
            draw_rect(r, Color(0.16, 0.14, 0.26))
            draw_rect(r, ACCENT, false, 2.0)
            draw_string(ThemeDB.fallback_font, r.get_center() + Vector2(0, 12), "?", HORIZONTAL_ALIGNMENT_CENTER, -1, 40, Color(0.6, 0.55, 0.8))
            continue
        if bool(c["up"]) or bool(c["done"]):
            if v == 99:
                draw_string(ThemeDB.fallback_font, r.get_center() + Vector2(0, 14), "☠", HORIZONTAL_ALIGNMENT_CENTER, -1, 44, Color(0.15, 0.12, 0.18))
            else:
                draw_string(ThemeDB.fallback_font, r.get_center() + Vector2(0, 14), GLYPHS[v % GLYPHS.size()], HORIZONTAL_ALIGNMENT_CENTER, -1, 44, GCARD[v % GCARD.size()])
    if not peek_done:
        draw_string(ThemeDB.fallback_font, Vector2(640, 122), "MEMORISE… %.1f" % peek_t, HORIZONTAL_ALIGNMENT_CENTER, -1, 26, Color(1, 0.85, 0.4))
    _c_draw_fx()

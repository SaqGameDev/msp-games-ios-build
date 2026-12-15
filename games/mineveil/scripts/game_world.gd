extends Node2D
## Mineveil — deduction mine-clearing: numbers, flags, safe first reveal.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Mineveil"
const ACCENT := Color(0.750, 0.950, 0.600)
const ACCENT2 := Color(1.000, 0.450, 0.400)

var cols := 9
var rows := 7
var cell := 62.0
var origin := Vector2.ZERO
var mine: Array = []     # bool per cell
var num: Array = []      # adjacent mine count
var revealed: Array = []
var flagged: Array = []
var mine_count := 10
var revealed_count := 0
var flags_used := 0
var first_click := true
var flag_mode := false
var rng := RandomNumberGenerator.new()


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

func _idx(x: int, y: int) -> int:
    return y * cols + x

func _start_level() -> void:
    cols = 8 + int(mini(level, 6) / 2) # 8..11
    rows = 7
    cell = 58.0
    origin = Vector2(640.0 - float(cols) * cell * 0.5, 128.0)
    mine_count = 7 + level * 2
    rng.seed = int(level) * 3313 + 41
    var total := cols * rows
    mine = []
    num = []
    revealed = []
    flagged = []
    for i in range(total):
        mine.append(false)
        num.append(0)
        revealed.append(false)
        flagged.append(false)
    var placed := 0
    while placed < mine_count:
        var i := rng.randi_range(0, total - 1)
        if not mine[i]:
            mine[i] = true
            placed += 1
    for y in range(rows):
        for x in range(cols):
            num[_idx(x, y)] = _count_around(x, y)
    revealed_count = 0
    flags_used = 0
    first_click = true
    flag_mode = false
    _c_banner("FIELD %d" % level, 1.2)
    _upd()

func _count_around(x: int, y: int) -> int:
    var n := 0
    for dy in range(-1, 2):
        for dx in range(-1, 2):
            if dx == 0 and dy == 0:
                continue
            var nx := x + dx
            var ny := y + dy
            if nx >= 0 and nx < cols and ny >= 0 and ny < rows and mine[_idx(nx, ny)]:
                n += 1
    return n

func _upd() -> void:
    var safe_total := cols * rows - mine_count
    _c_set_info("CLEARED %d/%d  •  FLAGS %d/%d" % [revealed_count, safe_total, flags_used, mine_count])
    _c_set_sub("Tap to reveal • FLAG mode or right-click to flag a deduced mine")

func _reveal(x: int, y: int) -> void:
    if finished:
        return
    var i := _idx(x, y)
    if revealed[i] or flagged[i]:
        return
    if first_click and mine[i]:
        # guaranteed-safe first reveal: move this mine to a free corner
        mine[i] = false
        var j := 0
        while mine[j] or j == i:
            j += 1
        mine[j] = true
        for yy in range(rows):
            for xx in range(cols):
                num[_idx(xx, yy)] = _count_around(xx, yy)
    first_click = false
    if mine[i]:
        revealed[i] = true
        SoundManager.play("boom")
        _c_flash(0.9)
        _c_shake(8.0)
        _c_lose("A veil lifts — and it was teeth.")
        return
    # flood reveal for zero cells
    var queue: Array = [Vector2i(x, y)]
    while not queue.is_empty():
        var c: Vector2i = queue.pop_back()
        var ci := _idx(c.x, c.y)
        if revealed[ci] or flagged[ci] or mine[ci]:
            continue
        revealed[ci] = true
        revealed_count += 1
        if num[ci] == 0:
            for dy in range(-1, 2):
                for dx in range(-1, 2):
                    var nx := c.x + dx
                    var ny := c.y + dy
                    if nx >= 0 and nx < cols and ny >= 0 and ny < rows and not revealed[_idx(nx, ny)]:
                        queue.append(Vector2i(nx, ny))
    SoundManager.play("reveal")
    _c_add_score(revealed_count) # score tracks progress pips; real score set below
    score = revealed_count * 10
    _score_lbl.text = "SCORE %d" % score
    var safe_total := cols * rows - mine_count
    if revealed_count >= safe_total:
        _c_add_score(300)
        SoundManager.play("clear")
        _c_win("Every safe tile breathing open air.")
        return
    _upd()

func _flag(x: int, y: int) -> void:
    if finished:
        return
    var i := _idx(x, y)
    if revealed[i]:
        return
    flagged[i] = not flagged[i]
    flags_used += 1 if flagged[i] else -1
    SoundManager.play("flag")
    _upd()

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    var pos := Vector2.ZERO
    var do_flag := false
    var hit := false
    if event is InputEventScreenTouch and event.pressed:
        pos = (event as InputEventScreenTouch).position
        hit = true
        if event.double_tap:
            do_flag = true
    if event is InputEventMouseButton and event.pressed:
        pos = (event as InputEventMouseButton).position
        hit = true
        if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
            do_flag = true
    if not hit:
        return
    # flag-mode toggle button (bottom centre)
    if Rect2(540, 588, 200, 52).has_point(pos):
        flag_mode = not flag_mode
        SoundManager.play("ui")
        queue_redraw()
        return
    var cx := int(floor((pos.x - origin.x) / cell))
    var cy := int(floor((pos.y - origin.y) / cell))
    if cx >= 0 and cx < cols and cy >= 0 and cy < rows:
        if do_flag or flag_mode:
            _flag(cx, cy)
        else:
            _reveal(cx, cy)
        queue_redraw()

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if not finished:
        elapsed += delta
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    # reveal a guaranteed safe cell (first-click protection makes any cell
    # safe; pick a numbered one so the reveal is real work), flag a mine
    var sx := -1
    var sy := -1
    for y in range(rows):
        for x in range(cols):
            if not mine[_idx(x, y)] and num[_idx(x, y)] > 0 and sx < 0:
                sx = x
                sy = y
    if sx < 0:
        sx = 0
        sy = 0
    var before := revealed_count
    _reveal(sx, sy)
    var mx := -1
    var my := -1
    for y in range(rows):
        for x in range(cols):
            if mine[_idx(x, y)] and mx < 0:
                mx = x
                my = y
    _flag(mx, my)
    return {"ok": revealed_count > before and flagged[_idx(mx, my)], "revealed": revealed_count}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.04, 0.05, 0.04))
    var num_cols := [Color(0.5, 0.85, 1.0), Color(0.55, 0.95, 0.55), Color(1.0, 0.55, 0.45), Color(0.95, 0.75, 1.0), Color(1.0, 0.85, 0.4)]
    for y in range(rows):
        for x in range(cols):
            var i := _idx(x, y)
            var tl := origin + Vector2(float(x) * cell, float(y) * cell)
            var rect := Rect2(tl, Vector2(cell - 4, cell - 4))
            if revealed[i]:
                if mine[i]:
                    draw_rect(rect, Color(0.55, 0.12, 0.10))
                    draw_circle(tl + Vector2(cell, cell) * 0.5 - Vector2(2, 2), 13.0, Color(0.12, 0.1, 0.12))
                else:
                    draw_rect(rect, Color(0.10, 0.13, 0.10))
                    if num[i] > 0:
                        draw_string(ThemeDB.fallback_font, tl + Vector2(cell * 0.5 - 2, cell * 0.5 + 9), str(num[i]), HORIZONTAL_ALIGNMENT_CENTER, -1, 24, num_cols[mini(num[i] - 1, 4)])
            else:
                draw_rect(rect, Color(0.16, 0.22, 0.16))
                draw_rect(rect, ACCENT.darkened(0.3), false, 1.5)
                if flagged[i]:
                    draw_string(ThemeDB.fallback_font, tl + Vector2(cell * 0.5 - 2, cell * 0.5 + 10), "⚑", HORIZONTAL_ALIGNMENT_CENTER, -1, 26, ACCENT2)
    var fb := Rect2(540, 588, 200, 52)
    draw_rect(fb, ACCENT2 if flag_mode else Color(0.16, 0.16, 0.18))
    draw_rect(fb, ACCENT2, false, 2.0)
    draw_string(ThemeDB.fallback_font, fb.get_center() + Vector2(0, 8), "⚑ FLAG: %s" % ("ON" if flag_mode else "OFF"), HORIZONTAL_ALIGNMENT_CENTER, -1, 20, Color.WHITE if flag_mode else Color(0.85, 0.85, 0.9))
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "tap reveal • right-click / double-tap / FLAG to flag", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

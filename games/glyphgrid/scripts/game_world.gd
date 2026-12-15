extends Node2D
## Glyphgrid — nonogram: deduce the hidden picture from row/column clues.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Glyphgrid"
const ACCENT := Color(0.900, 0.900, 0.950)
const ACCENT2 := Color(0.550, 0.800, 1.000)

var n := 5
var cell := 56.0
var origin := Vector2.ZERO
var solution: Array = [] # bool
var state: Array = []    # 0 empty, 1 filled, 2 marked X
var row_clues: Array = []
var col_clues: Array = []
var mistakes := 0
var filled_ok := 0
var filled_total := 0
var mark_mode := false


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
    return y * n + x

func _clues_for(line: Array) -> Array:
    var out: Array = []
    var run := 0
    for v in line:
        if bool(v):
            run += 1
        elif run > 0:
            out.append(run)
            run = 0
    if run > 0:
        out.append(run)
    if out.is_empty():
        out.append(0)
    return out

func _start_level() -> void:
    n = 4 + mini(5, level - 1) # 4..9
    cell = 380.0 / float(n)
    origin = Vector2(640.0 - float(n) * cell * 0.5 + 70.0, 240.0)
    var rng := RandomNumberGenerator.new()
    rng.seed = int(level) * 5743 + 59
    solution = []
    state = []
    filled_total = 0
    var density := 0.52
    for i in range(n * n):
        var v := rng.randf() < density
        solution.append(v)
        state.append(0)
        if v:
            filled_total += 1
    row_clues = []
    col_clues = []
    for y in range(n):
        var line: Array = []
        for x in range(n):
            line.append(solution[_idx(x, y)])
        row_clues.append(_clues_for(line))
    for x in range(n):
        var line: Array = []
        for y in range(n):
            line.append(solution[_idx(x, y)])
        col_clues.append(_clues_for(line))
    mistakes = 0
    filled_ok = 0
    mark_mode = false
    _c_banner("GLYPH %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("FILLED %d/%d  •  MISTAKES %d/3" % [filled_ok, filled_total, mistakes])
    _c_set_sub("Clue numbers = runs of filled cells in that row / column")

func _tap_cell(x: int, y: int) -> void:
    if finished:
        return
    var i := _idx(x, y)
    if mark_mode:
        if int(state[i]) == 0:
            state[i] = 2
            SoundManager.play("mark")
        elif int(state[i]) == 2:
            state[i] = 0
            SoundManager.play("mark", 0.8)
        queue_redraw()
        return
    if int(state[i]) == 1:
        return
    if bool(solution[i]):
        state[i] = 1
        filled_ok += 1
        _c_add_score(35, origin + Vector2((float(x) + 0.5) * cell, (float(y) + 0.5) * cell))
        SoundManager.play("fill")
        if filled_ok >= filled_total:
            _c_add_score(250 + (3 - mistakes) * 60)
            SoundManager.play("reveal")
            _c_win("The glyph stands revealed.")
    else:
        mistakes += 1
        state[i] = 2
        SoundManager.play("wrong")
        _c_flash(0.4, Color(1, 0.4, 0.35))
        if mistakes >= 3:
            _c_lose("Three wrong fills — the glyph dissolves.")
    _upd()
    queue_redraw()

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    var pos := Vector2.ZERO
    var hit := false
    var right := false
    if event is InputEventScreenTouch and event.pressed:
        pos = (event as InputEventScreenTouch).position
        hit = true
        if event.double_tap:
            right = true
    if event is InputEventMouseButton and event.pressed:
        pos = (event as InputEventMouseButton).position
        hit = true
        right = (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT
    if not hit:
        return
    if Rect2(540, 636, 200, 50).has_point(pos):
        mark_mode = not mark_mode
        SoundManager.play("ui")
        queue_redraw()
        return
    var cx := int(floor((pos.x - origin.x) / cell))
    var cy := int(floor((pos.y - origin.y) / cell))
    if cx >= 0 and cx < n and cy >= 0 and cy < n:
        if right:
            var was := mark_mode
            mark_mode = true
            _tap_cell(cx, cy)
            mark_mode = was
        else:
            _tap_cell(cx, cy)

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if not finished:
        elapsed += delta
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    # fill one true cell and mark one false cell — the core verbs
    var ti := -1
    var fi := -1
    for i in range(n * n):
        if bool(solution[i]) and ti < 0:
            ti = i
        if not bool(solution[i]) and fi < 0:
            fi = i
    var before := filled_ok
    _tap_cell(ti % n, ti / n)
    mark_mode = true
    _tap_cell(fi % n, fi / n)
    return {"ok": filled_ok > before and int(state[fi]) == 2, "filled": filled_ok}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.03, 0.03, 0.07))
    # column clues (above)
    for x in range(n):
        var clues: Array = col_clues[x]
        for j in range(clues.size()):
            var txt_y := origin.y - 14.0 - float(clues.size() - 1 - j) * 26.0
            draw_string(ThemeDB.fallback_font, origin + Vector2((float(x) + 0.5) * cell, txt_y), str(int(clues[j])), HORIZONTAL_ALIGNMENT_CENTER, -1, 20, Color(0.85, 0.88, 0.95))
    # row clues (left)
    for y in range(n):
        var clues: Array = row_clues[y]
        var txt := ""
        for c in clues:
            txt += str(int(c)) + " "
        draw_string(ThemeDB.fallback_font, origin + Vector2(-16, (float(y) + 0.5) * cell + 7), txt.strip_edges(), HORIZONTAL_ALIGNMENT_RIGHT, -1, 20, Color(0.85, 0.88, 0.95))
    for y in range(n):
        for x in range(n):
            var i := _idx(x, y)
            var rect := Rect2(origin + Vector2(float(x) * cell, float(y) * cell), Vector2(cell - 3, cell - 3))
            draw_rect(rect, Color(0.10, 0.10, 0.16))
            draw_rect(rect, Color(0.4, 0.45, 0.6, 0.5), false, 1.0)
            if int(state[i]) == 1:
                draw_rect(rect.grow(-4), ACCENT)
                draw_string(ThemeDB.fallback_font, rect.get_center() + Vector2(0, cell * 0.22), "◆", HORIZONTAL_ALIGNMENT_CENTER, -1, int(cell * 0.5), Color(0, 0, 0, 0.35))
            elif int(state[i]) == 2:
                draw_string(ThemeDB.fallback_font, rect.get_center() + Vector2(0, cell * 0.2), "✕", HORIZONTAL_ALIGNMENT_CENTER, -1, int(cell * 0.42), Color(0.95, 0.5, 0.45))
            if finished and bool(solution[i]) and int(state[i]) != 1:
                draw_rect(rect.grow(-6), Color(ACCENT, 0.4))
    var mb := Rect2(540, 636, 200, 50)
    draw_rect(mb, ACCENT2 if mark_mode else Color(0.15, 0.15, 0.18))
    draw_rect(mb, ACCENT2, false, 2.0)
    draw_string(ThemeDB.fallback_font, mb.get_center() + Vector2(0, 7), "✕ MARK: %s" % ("ON" if mark_mode else "OFF"), HORIZONTAL_ALIGNMENT_CENTER, -1, 18, Color.WHITE if mark_mode else Color(0.85, 0.85, 0.9))
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "tap fill • right-click / MARK for ✕", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

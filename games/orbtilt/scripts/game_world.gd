extends Node2D
## Orbtilt — momentum tilt maze: walls are brakes, holes are patient.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 8
const GAME_TITLE := "Orbtilt"
const ACCENT := Color(0.950, 0.800, 0.500)
const ACCENT2 := Color(0.700, 0.550, 0.350)
const COLS := 13
const ROWS := 6
const CELL := 86.0
const OX := 81.0
const OY := 128.0

var ball := Vector2.ZERO
var vel := Vector2.ZERO
var start_pos := Vector2.ZERO
var gate := Vector2.ZERO
var falls := 3
var stars: Array = []
var holes: Array = []
var walls: Array = []       # Rect2 in world coords
var tilt := Vector2.ZERO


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

func _gen_maze() -> Array:
    # recursive-backtracker cell maze; returns set of wall segments as [cell, dir]
    var visited := {}
    var stack: Array = [Vector2i(0, 0)]
    visited[Vector2i(0, 0)] = true
    var open_walls := {}  # key "x,y,d" d=0 east,1 south removed walls
    while not stack.is_empty():
        var cur: Vector2i = stack[stack.size() - 1]
        var opts: Array = []
        for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
            var nx: Vector2i = cur + d
            if nx.x >= 0 and nx.x < COLS and nx.y >= 0 and nx.y < ROWS and not visited.has(nx):
                opts.append(d)
        if opts.is_empty():
            stack.pop_back()
            continue
        var dir: Vector2i = opts[randi_range(0, opts.size() - 1)]
        var nxt: Vector2i = cur + dir
        if dir == Vector2i(1, 0):
            open_walls["%d,%d,0" % [cur.x, cur.y]] = true
        elif dir == Vector2i(-1, 0):
            open_walls["%d,%d,0" % [nxt.x, nxt.y]] = true
        elif dir == Vector2i(0, 1):
            open_walls["%d,%d,1" % [cur.x, cur.y]] = true
        else:
            open_walls["%d,%d,1" % [nxt.x, nxt.y]] = true
        visited[nxt] = true
        stack.append(nxt)
    var rects: Array = []
    var t := 10.0
    # vertical walls between cells
    for r in range(ROWS):
        for c in range(COLS - 1):
            if not open_walls.has("%d,%d,0" % [c, r]):
                var x := OX + float(c + 1) * CELL
                var y := OY + float(r) * CELL
                rects.append(Rect2(x - t * 0.5, y, t, CELL))
    # horizontal walls between cells
    for r in range(ROWS - 1):
        for c in range(COLS):
            if not open_walls.has("%d,%d,1" % [c, r]):
                var x := OX + float(c) * CELL
                var y := OY + float(r + 1) * CELL
                rects.append(Rect2(x, y - t * 0.5, CELL, t))
    return rects

func _cell_center(c: Vector2i) -> Vector2:
    return Vector2(OX + (float(c.x) + 0.5) * CELL, OY + (float(c.y) + 0.5) * CELL)

func _start_level() -> void:
    seed(4100 + level * 77)
    walls = _gen_maze()
    start_pos = _cell_center(Vector2i(0, 0))
    gate = _cell_center(Vector2i(COLS - 1, ROWS - 1))
    ball = start_pos
    vel = Vector2.ZERO
    falls = 3
    tilt = Vector2.ZERO
    stars = []
    var rng := RandomNumberGenerator.new()
    rng.seed = 910 + level * 31
    var used := {Vector2i(0, 0): true, Vector2i(COLS - 1, ROWS - 1): true}
    for i in range(3):
        var cell := Vector2i(rng.randi_range(1, COLS - 1), rng.randi_range(0, ROWS - 1))
        while used.has(cell):
            cell = Vector2i(rng.randi_range(1, COLS - 1), rng.randi_range(0, ROWS - 1))
        used[cell] = true
        stars.append({"pos": _cell_center(cell), "taken": false})
    holes = []
    var nh := 2 + level
    for i in range(nh):
        var cell2 := Vector2i(rng.randi_range(1, COLS - 2), rng.randi_range(0, ROWS - 1))
        while used.has(cell2):
            cell2 = Vector2i(rng.randi_range(1, COLS - 2), rng.randi_range(0, ROWS - 1))
        used[cell2] = true
        holes.append(_cell_center(cell2) + Vector2(rng.randf_range(-16.0, 16.0), rng.randf_range(-16.0, 16.0)))
    _c_banner("MAZE %d" % level, 1.1)
    _upd()

func _upd() -> void:
    var got := 0
    for s in stars:
        if bool(s["taken"]):
            got += 1
    _c_set_info("STARS %d/3   •   FALLS LEFT %d" % [got, falls])
    _c_set_sub("Tilt with arrows / WASD / drag — roll to the golden gate")

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenDrag:
        var d := (event as InputEventScreenDrag).relative
        tilt = (tilt + d * 0.012).limit_length(1.0)
    if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        var d2 := (event as InputEventMouseMotion).relative
        tilt = (tilt + d2 * 0.012).limit_length(1.0)
    if event is InputEventScreenTouch and not event.pressed:
        tilt = Vector2.ZERO
    if event is InputEventMouseButton and not event.pressed:
        tilt = Vector2.ZERO

func _collide(pos: Vector2, r: float) -> Vector2:
    # border
    pos.x = clampf(pos.x, OX + r, OX + COLS * CELL - r)
    pos.y = clampf(pos.y, OY + r, OY + ROWS * CELL - r)
    for w in walls:
        var rect: Rect2 = w
        var closest := Vector2(clampf(pos.x, rect.position.x, rect.position.x + rect.size.x), clampf(pos.y, rect.position.y, rect.position.y + rect.size.y))
        var diff := pos - closest
        var d := diff.length()
        if d < r and d > 0.001:
            pos = closest + diff / d * r
        elif d <= 0.001:
            pos.y = rect.position.y - r
    return pos

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    var kv := _c_keys()
    if kv != Vector2.ZERO:
        tilt = kv
    var accel := tilt * 950.0
    vel += accel * delta
    vel *= pow(0.42, delta)  # friction
    if vel.length() > 430.0:
        vel = vel.limit_length(430.0)
    var prev := ball
    ball = _collide(ball + vel * delta, 16.0)
    if (ball - prev).length() < vel.length() * delta * 0.4 and vel.length() > 60.0:
        SoundManager.play("bump", 1.3)
        vel *= 0.45
    if vel.length() > 130.0 and randf() < delta * 6.0:
        SoundManager.play("roll", 1.0)
    for h in holes:
        if ball.distance_to(h) < 17.0:
            falls -= 1
            SoundManager.play("fall")
            _c_flash(0.55, Color(0.1, 0.1, 0.2))
            if falls <= 0:
                _c_lose("The holes claimed the orb for the last time.")
            else:
                ball = start_pos
                vel = Vector2.ZERO
                add_floater(start_pos + Vector2(0, -34), "%d FALLS LEFT" % falls, Color(1, 0.75, 0.6))
                _upd()
            queue_redraw()
            return
    for s in stars:
        if not bool(s["taken"]) and ball.distance_to(s["pos"]) < 27.0:
            s["taken"] = true
            _c_add_score(100, s["pos"])
            SoundManager.play("star")
            spawn_explosion(s["pos"], Color(1.0, 0.85, 0.35), 8, 120.0)
            _upd()
    if ball.distance_to(gate) < 30.0:
        var got := 0
        for s in stars:
            if bool(s["taken"]):
                got += 1
        _c_add_score(150 + got * 50)
        SoundManager.play("goal")
        _c_win("Gate reached with %d of 3 stars." % got)
    queue_redraw()

func smoke_exercise() -> Dictionary:
    var before := score
    if not stars.is_empty():
        stars[0]["pos"] = ball
    tilt = Vector2.ZERO
    vel = Vector2.ZERO
    _process(0.05)
    return {"ok": score > before, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.055, 0.045, 0.03))
    draw_rect(Rect2(OX - 12, OY - 12, COLS * CELL + 24, ROWS * CELL + 24), Color(0.13, 0.10, 0.065))
    draw_rect(Rect2(OX, OY, COLS * CELL, ROWS * CELL), Color(0.16, 0.125, 0.08))
    for w in walls:
        draw_rect(w, Color(0.23, 0.17, 0.10))
        draw_rect(w, Color(0.35, 0.27, 0.15), false, 1.5)
    for h in holes:
        draw_circle(h, 21.0, Color(0.02, 0.02, 0.02))
        draw_arc(h, 21.0, 0, TAU, 24, Color(0, 0, 0, 0.9), 3.0)
    for s in stars:
        if not bool(s["taken"]):
            draw_string(ThemeDB.fallback_font, s["pos"] + Vector2(0, 11), "★", HORIZONTAL_ALIGNMENT_CENTER, -1, 34, Color(1.0, 0.85, 0.35))
    draw_arc(gate, 27.0, 0, TAU, 28, Color(1.0, 0.82, 0.3), 4.0)
    draw_circle(gate, 9.0, Color(1.0, 0.82, 0.3, 0.8))
    draw_string(ThemeDB.fallback_font, gate + Vector2(0, -36), "GATE", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color(1, 1, 1, 0.55))
    # tilt indicator
    draw_arc(Vector2(1180, 92), 24.0, 0, TAU, 22, Color(1, 1, 1, 0.25), 2.0)
    draw_circle(Vector2(1180, 92) + tilt * 15.0, 7.0, ACCENT)
    # orb with roll shading
    draw_circle(ball, 16.0, Color(0.92, 0.78, 0.5))
    draw_circle(ball + Vector2(-5, -6), 5.5, Color(1, 1, 1, 0.7))
    draw_arc(ball, 16.0, elapsed * vel.length() * 0.02, elapsed * vel.length() * 0.02 + PI * 1.2, 16, Color(0.6, 0.45, 0.2), 2.0)
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 10), "tilt: arrows / WASD / drag • walls are brakes • 3 falls ends it", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

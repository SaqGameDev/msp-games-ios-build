extends Node2D
## Gemtumble — match-3 where big matches rotate gravity and the board with it.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 12
const GAME_TITLE := "Gemtumble"
const ACCENT := Color(0.650, 0.850, 1.000)
const ACCENT2 := Color(1.000, 0.500, 0.700)
const N := 7
const CELL := 62.0
const KINDS := 5

var board: Array = [] # int kinds, index y*N+x
var origin := Vector2(640 - (N * CELL) / 2.0, 128)
var selected := Vector2i(-1, -1)
var moves := 24
var goal := 900
var gravity := 0 # 0 down, 1 left, 2 up, 3 right (screen-relative fall dir)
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
    return y * N + x

func _start_level() -> void:
    moves = 22 + level
    goal = 800 + level * 220
    gravity = 0
    selected = Vector2i(-1, -1)
    rng.seed = int(level) * 2663 + 37
    board = []
    for i in range(N * N):
        board.append(0)
    for y in range(N):
        for x in range(N):
            var k := rng.randi_range(0, KINDS - 1)
            while (x >= 2 and board[_idx(x - 1, y)] == k and board[_idx(x - 2, y)] == k) or (y >= 2 and board[_idx(x, y - 1)] == k and board[_idx(x, y - 2)] == k):
                k = (k + 1) % KINDS
            board[_idx(x, y)] = k
    _c_banner("VEIN %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("SCORE %d/%d  •  MOVES %d  •  GRAVITY %s" % [score, goal, moves, ["▼ DOWN", "◀ LEFT", "▲ UP", "▶ RIGHT"][gravity]])
    _c_set_sub("Swap neighbours — match 4+ for bonus, match 5 / bombs spin gravity")

func _find_matches() -> Array:
    var hit := {}
    for y in range(N):
        var run := 1
        for x in range(1, N + 1):
            if x < N and board[_idx(x, y)] == board[_idx(x - 1, y)]:
                run += 1
            else:
                if run >= 3:
                    for k in range(run):
                        hit[_idx(x - 1 - k, y)] = run
                run = 1
    for x in range(N):
        var run := 1
        for y in range(1, N + 1):
            if y < N and board[_idx(x, y)] == board[_idx(x, y - 1)]:
                run += 1
            else:
                if run >= 3:
                    for k in range(run):
                        hit[_idx(x, y - 1 - k)] = maxi(int(hit.get(_idx(x, y - 1 - k), 0)), run)
                run = 1
    return [hit.keys(), hit]

func _gravity_vec() -> Vector2i:
    match gravity:
        0: return Vector2i(0, 1)
        1: return Vector2i(-1, 0)
        2: return Vector2i(0, -1)
        _: return Vector2i(1, 0)

func _collapse() -> void:
    # slide gems toward gravity; empties (-1) fill from the far edge
    var gv := _gravity_vec()
    var lines: int = N
    for line in range(lines):
        var cells: Array = []
        for step in range(N):
            var c: Vector2i
            if gv.y != 0:
                c = Vector2i(line, step)
            else:
                c = Vector2i(step, line)
            cells.append(c)
        # pack order: from gravity side backwards
        var vals: Array = []
        for c in cells:
            var v := int(board[_idx(c.x, c.y)])
            if v >= 0:
                vals.append(v)
        # write: gravity end gets vals from the end
        var write_order: Array = []
        if gv == Vector2i(0, 1) or gv == Vector2i(1, 0):
            write_order = cells.duplicate()
            write_order.reverse()
        else:
            write_order = cells
        var vi := vals.size() - 1
        for c in write_order:
            if vi >= 0:
                board[_idx(c.x, c.y)] = vals[vi]
                vi -= 1
            else:
                board[_idx(c.x, c.y)] = rng.randi_range(0, KINDS - 1)

func _resolve() -> void:
    var chain := 0
    while true:
        var res := _find_matches()
        var keys: Array = res[0]
        if keys.is_empty():
            break
        chain += 1
        var hit: Dictionary = res[1]
        var spin := false
        var gained := 0
        for k in keys:
            var run_len := int(hit[k])
            gained += 30 + (run_len - 3) * 25
            if run_len >= 5:
                spin = true
            board[int(k)] = -1
        _c_add_score(gained * chain)
        SoundManager.play("clear", 0.9 + float(chain) * 0.1)
        if chain == 1 and keys.size() >= 4:
            spin = true
        if spin:
            gravity = (gravity + 1) % 4
            SoundManager.play("spin")
            _c_banner("GRAVITY SPINS!", 0.8)
        _collapse()
    _upd()
    if score >= goal:
        _c_add_score(moves * 25)
        _c_win("Vein cleared — the mountain settles.")
    elif moves <= 0:
        _c_lose("Out of moves below the goal.")

func _try_swap(a: Vector2i, b: Vector2i) -> void:
    if finished or moves <= 0:
        return
    if b.x < 0 or b.x >= N or b.y < 0 or b.y >= N:
        return
    var ia := _idx(a.x, a.y)
    var ib := _idx(b.x, b.y)
    var tmp := int(board[ia])
    board[ia] = board[ib]
    board[ib] = tmp
    var res := _find_matches()
    if (res[0] as Array).is_empty():
        board[ib] = board[ia]
        board[ia] = tmp
        SoundManager.play("bad")
        return
    moves -= 1
    SoundManager.play("swap")
    _resolve()

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    var pos := Vector2.ZERO
    var hit := false
    if event is InputEventScreenTouch and event.pressed:
        pos = (event as InputEventScreenTouch).position
        hit = true
    if event is InputEventMouseButton and event.pressed:
        pos = (event as InputEventMouseButton).position
        hit = true
    if not hit:
        return
    var cx := int(floor((pos.x - origin.x) / CELL))
    var cy := int(floor((pos.y - origin.y) / CELL))
    if cx < 0 or cx >= N or cy < 0 or cy >= N:
        selected = Vector2i(-1, -1)
        return
    var cellv := Vector2i(cx, cy)
    if selected.x < 0:
        selected = cellv
        SoundManager.play("pick")
    elif cellv == selected:
        selected = Vector2i(-1, -1)
    elif absi(cellv.x - selected.x) + absi(cellv.y - selected.y) == 1:
        _try_swap(selected, cellv)
        selected = Vector2i(-1, -1)
    else:
        selected = cellv
    queue_redraw()

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if not finished:
        elapsed += delta
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    # craft a guaranteed horizontal match on row 0, then swap into it
    board[_idx(0, 0)] = 2
    board[_idx(1, 0)] = 2
    board[_idx(3, 0)] = 4
    board[_idx(2, 0)] = 4
    board[_idx(2, 1)] = 2 # swapping (2,0)<->(2,1) creates 2,2,2 on row 0
    var before := score
    _try_swap(Vector2i(2, 0), Vector2i(2, 1))
    return {"ok": score > before, "score": score}

func _gem_color(k: int) -> Color:
    var cols := [Color(0.95, 0.35, 0.4), Color(0.4, 0.8, 1.0), Color(0.45, 0.95, 0.55), Color(1.0, 0.85, 0.35), Color(0.8, 0.55, 1.0)]
    return cols[k % cols.size()]

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.04, 0.03, 0.08))
    # gravity arrow
    var ga: String = ["▼", "◀", "▲", "▶"][gravity]
    draw_string(ThemeDB.fallback_font, Vector2(640, 108), "GRAVITY %s" % ga, HORIZONTAL_ALIGNMENT_CENTER, -1, 22, ACCENT2)
    draw_rect(Rect2(origin - Vector2(8, 8), Vector2(N * CELL + 16, N * CELL + 16)), Color(0.08, 0.07, 0.14))
    for y in range(N):
        for x in range(N):
            var k := int(board[_idx(x, y)])
            if k < 0:
                continue
            var c := origin + Vector2((float(x) + 0.5) * CELL, (float(y) + 0.5) * CELL)
            var col := _gem_color(k)
            match k:
                0:
                    draw_circle(c, 20.0, col)
                1:
                    draw_rect(Rect2(c - Vector2(17, 17), Vector2(34, 34)), col)
                2:
                    draw_colored_polygon([c + Vector2(0, -21), c + Vector2(19, 12), c + Vector2(-19, 12)], col)
                3:
                    draw_colored_polygon([c + Vector2(0, -20), c + Vector2(16, 0), c + Vector2(0, 20), c + Vector2(-16, 0)], col)
                _:
                    draw_circle(c, 15.0, col)
                    draw_arc(c, 21.0, 0, TAU, 20, col, 3.0)
            if selected == Vector2i(x, y):
                draw_rect(Rect2(origin + Vector2(float(x) * CELL, float(y) * CELL), Vector2(CELL, CELL)), Color(1, 1, 1, 0.9), false, 3.0)
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "tap a gem, then a neighbour to swap", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

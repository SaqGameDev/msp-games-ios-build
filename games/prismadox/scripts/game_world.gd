extends Node2D
## Prismadox — match-3 puzzle. 8x8 grid, swap adjacent, cascades,
## line/bomb power gems, move-limited missions with score/collect targets.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 12
const GAME_TITLE := "Prismadox"
const ACCENT := Color(1.000, 0.360, 0.640)
const ACCENT2 := Color(0.300, 1.000, 0.860)
const GRID := 8
const CELL := 62.0
const ORIGIN := Vector2(392, 128)
const GEM_COLORS := [Color(1.0, 0.36, 0.45), Color(1.0, 0.65, 0.22), Color(0.98, 0.88, 0.30), Color(0.35, 0.92, 0.5), Color(0.32, 0.7, 1.0), Color(0.78, 0.5, 1.0)]
const LEVELS := {
    1: {"moves": 22, "target": 1500, "collect": -1, "need": 0, "colors": 5},
    2: {"moves": 22, "target": 2200, "collect": 0, "need": 12, "colors": 5},
    3: {"moves": 24, "target": 3000, "collect": -1, "need": 0, "colors": 5},
    4: {"moves": 24, "target": 3200, "collect": 2, "need": 16, "colors": 5},
    5: {"moves": 26, "target": 4200, "collect": -1, "need": 0, "colors": 6},
    6: {"moves": 26, "target": 4600, "collect": 4, "need": 20, "colors": 6},
    7: {"moves": 28, "target": 5600, "collect": -1, "need": 0, "colors": 6},
    8: {"moves": 28, "target": 6000, "collect": 1, "need": 24, "colors": 6},
    9: {"moves": 30, "target": 7200, "collect": -1, "need": 0, "colors": 6},
    10: {"moves": 30, "target": 7800, "collect": 3, "need": 28, "colors": 6},
    11: {"moves": 32, "target": 9000, "collect": -1, "need": 0, "colors": 6},
    12: {"moves": 34, "target": 11000, "collect": 5, "need": 30, "colors": 6},
}

var grid: Array = [] # grid[y][x] = {c:int, sp:int} sp: 0 normal, 1 line, 2 bomb
var moves: int = 20
var target: int = 1000
var collect_color: int = -1
var collect_need: int = 0
var collected: int = 0
var ncolors: int = 5
var sel := Vector2i(-1, -1)
var busy_t: float = 0.0
var cascade: int = 0
var rng := RandomNumberGenerator.new()
var hint_t: float = 0.0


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
    var cfg: Dictionary = LEVELS[level]
    moves = int(cfg["moves"])
    target = int(cfg["target"])
    collect_color = int(cfg["collect"])
    collect_need = int(cfg["need"])
    ncolors = int(cfg["colors"])
    collected = 0
    cascade = 0
    busy_t = 0.0
    sel = Vector2i(-1, -1)
    rng.seed = 7000 + level * 389
    _new_board()
    _update_info()

func _new_board() -> void:
    grid = []
    for y in range(GRID):
        var row: Array = []
        for x in range(GRID):
            var c := rng.randi() % ncolors
            var tries := 0
            while tries < 12 and ((x >= 2 and row[x - 1]["c"] == c and row[x - 2]["c"] == c) or (y >= 2 and grid[y - 1][x]["c"] == c and grid[y - 2][x]["c"] == c)):
                c = rng.randi() % ncolors
                tries += 1
            row.append({"c": c, "sp": 0})
        grid.append(row)

func _update_info() -> void:
    var s := "MOVES %d   TARGET %d" % [moves, target]
    if collect_color >= 0:
        s += "   COLLECT %d/%d" % [collected, collect_need]
    _c_set_info(s)
    _c_set_sub("Level %d/%d — swap neighbours, match 3+" % [level, GAME_TOTAL])

func _cell_at(p: Vector2) -> Vector2i:
    var lx := int((p.x - ORIGIN.x) / CELL)
    var ly := int((p.y - ORIGIN.y) / CELL)
    if lx < 0 or ly < 0 or lx >= GRID or ly >= GRID:
        return Vector2i(-1, -1)
    return Vector2i(lx, ly)

func _cell_center(c: Vector2i) -> Vector2:
    return ORIGIN + Vector2((float(c.x) + 0.5) * CELL, (float(c.y) + 0.5) * CELL)

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if finished or busy_t > 0.0:
        return
    var pressed_at := Vector2i(-1, -1)
    if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
        pressed_at = _cell_at(get_global_mouse_position())
    elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
        pressed_at = _cell_at(get_canvas_transform().affine_inverse() * (event as InputEventScreenTouch).position)
    if pressed_at.x < 0:
        return
    if sel.x < 0:
        sel = pressed_at
        SoundManager.play("swap", 1.1)
    elif sel == pressed_at:
        # double-tap a special gem to detonate it
        var g: Dictionary = grid[sel.y][sel.x]
        if int(g["sp"]) > 0:
            _detonate(sel, int(g["sp"]))
            sel = Vector2i(-1, -1)
            _spend_move_and_resolve()
        else:
            sel = Vector2i(-1, -1)
    elif abs(sel.x - pressed_at.x) + abs(sel.y - pressed_at.y) == 1:
        _try_swap(sel, pressed_at)
        sel = Vector2i(-1, -1)
    else:
        sel = pressed_at
    queue_redraw()

func _swap(a: Vector2i, b: Vector2i) -> void:
    var t = grid[a.y][a.x]
    grid[a.y][a.x] = grid[b.y][b.x]
    grid[b.y][b.x] = t

func _try_swap(a: Vector2i, b: Vector2i) -> void:
    _swap(a, b)
    SoundManager.play("swap")
    var m := _find_matches()
    if m.is_empty():
        _swap(a, b)
        SoundManager.play("invalid")
        return
    _spend_move_and_resolve()

func _spend_move_and_resolve() -> void:
    moves -= 1
    cascade = 0
    busy_t = 0.35
    _update_info()

func _find_matches() -> Array:
    var matched := {}
    for y in range(GRID):
        var run := 1
        for x in range(1, GRID + 1):
            if x < GRID and grid[y][x]["c"] == grid[y][x - 1]["c"]:
                run += 1
            else:
                if run >= 3:
                    for k in range(x - run, x):
                        matched[Vector2i(k, y)] = run
                run = 1
    for x in range(GRID):
        var run2 := 1
        for y in range(1, GRID + 1):
            if y < GRID and grid[y][x]["c"] == grid[y - 1][x]["c"]:
                run2 += 1
            else:
                if run2 >= 3:
                    for k in range(y - run2, y):
                        matched[Vector2i(x, k)] = run2
                run2 = 1
    return matched.keys()

func _groups_for_specials(matches: Array) -> Dictionary:
    # cells in a run of >=4 horizontally or vertically become line gems; >=5 bomb
    var specials := {}
    var inset := {}
    for c in matches:
        inset[c] = true
    for c in matches:
        var cell: Vector2i = c
        var hlen := 1
        var nx := cell.x + 1
        while nx < GRID and inset.has(Vector2i(nx, cell.y)) and grid[cell.y][nx]["c"] == grid[cell.y][cell.x]["c"]:
            hlen += 1
            nx += 1
        var vlen := 1
        var ny := cell.y + 1
        while ny < GRID and inset.has(Vector2i(cell.x, ny)) and grid[ny][cell.x]["c"] == grid[cell.y][cell.x]["c"]:
            vlen += 1
            ny += 1
        var best := maxi(hlen, vlen)
        if best >= 5:
            specials[cell] = 2
        elif best >= 4:
            specials[cell] = 1
    return specials

func _resolve_board() -> void:
    var matches := _find_matches()
    if matches.is_empty():
        busy_t = 0.0
        _check_end()
        return
    cascade += 1
    var specials := _groups_for_specials(matches)
    var pts := 0
    var special_cell := Vector2i(-1, -1)
    for c in specials.keys():
        special_cell = c
    for c in matches:
        var cell: Vector2i = c
        var g: Dictionary = grid[cell.y][cell.x]
        if collect_color >= 0 and int(g["c"]) == collect_color:
            collected += 1
        pts += 60
        spawn_explosion(_cell_center(cell), GEM_COLORS[int(g["c"])], 5, 110.0)
        if int(g["sp"]) == 1:
            _blast_line(cell, int(g["c"]))
        elif int(g["sp"]) == 2:
            _blast_bomb(cell, int(g["c"]))
    pts = int(float(pts) * (1.0 + 0.5 * float(cascade - 1)))
    _c_add_score(pts, Vector2(640, 120))
    SoundManager.play("match" if cascade == 1 else "cascade", 1.0 + 0.12 * float(cascade - 1))
    for c in matches:
        var cell2: Vector2i = c
        if specials.has(cell2) and cell2 == special_cell:
            grid[cell2.y][cell2.x] = {"c": int(grid[cell2.y][cell2.x]["c"]), "sp": int(specials[cell2])}
        else:
            grid[cell2.y][cell2.x] = {"c": -1, "sp": 0}
    _apply_gravity()
    busy_t = 0.32
    _update_info()

func _blast_line(cell: Vector2i, color_idx: int) -> void:
    SoundManager.play("power")
    for x in range(GRID):
        if grid[cell.y][x]["c"] == color_idx:
            collected += 1 if collect_color == color_idx else 0
        grid[cell.y][x] = {"c": -1, "sp": 0}
    spawn_explosion(_cell_center(cell), Color.WHITE, 16, 260.0)

func _blast_bomb(cell: Vector2i, color_idx: int) -> void:
    SoundManager.play("explosion")
    _c_shake(9.0)
    for dy in range(-1, 2):
        for dx in range(-1, 2):
            var nx := cell.x + dx
            var ny := cell.y + dy
            if nx >= 0 and ny >= 0 and nx < GRID and ny < GRID:
                if collect_color == color_idx and grid[ny][nx]["c"] == color_idx:
                    collected += 1
                grid[ny][nx] = {"c": -1, "sp": 0}
    spawn_explosion(_cell_center(cell), Color(1, 0.9, 0.5), 22, 300.0)

func _detonate(cell: Vector2i, sp: int) -> void:
    var color_idx := int(grid[cell.y][cell.x]["c"])
    grid[cell.y][cell.x] = {"c": -1, "sp": 0}
    if sp == 1:
        _blast_line(cell, color_idx)
    else:
        _blast_bomb(cell, color_idx)
    _c_add_score(200, _cell_center(cell))
    _apply_gravity()

func _apply_gravity() -> void:
    for x in range(GRID):
        var write_y := GRID - 1
        for y in range(GRID - 1, -1, -1):
            if int(grid[y][x]["c"]) >= 0:
                if write_y != y:
                    grid[write_y][x] = grid[y][x]
                    grid[y][x] = {"c": -1, "sp": 0}
                write_y -= 1
        while write_y >= 0:
            grid[write_y][x] = {"c": rng.randi() % ncolors, "sp": 0}
            write_y -= 1

func _check_end() -> void:
    var got_target := score >= target
    var got_collect := collect_color < 0 or collected >= collect_need
    if got_target and got_collect:
        _c_win("Paradox resolved in level %d — %d points." % [level, score], "")
    elif moves <= 0:
        var miss := ""
        if not got_target:
            miss += " Score %d/%d." % [score, target]
        if not got_collect:
            miss += " Collected %d/%d." % [collected, collect_need]
        _c_lose("Out of moves." + miss)

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    hint_t += delta
    if busy_t > 0.0:
        busy_t -= delta
        if busy_t <= 0.0:
            _resolve_board()
    queue_redraw()

func smoke_exercise() -> Dictionary:
    # deterministic path: set a horizontal triple and resolve it
    grid[0][0] = {"c": 1, "sp": 0}
    grid[0][1] = {"c": 1, "sp": 0}
    grid[0][2] = {"c": 1, "sp": 0}
    moves = maxi(moves, 2)
    _spend_move_and_resolve()
    for i in range(6):
        _process(0.4)
    return {"ok": score > 0, "cascade": cascade, "resolved_score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.09, 0.04, 0.14))
    # board frame
    var board := Rect2(ORIGIN - Vector2(14, 14), Vector2(CELL * GRID + 28, CELL * GRID + 28))
    draw_rect(board, Color(0.14, 0.08, 0.22))
    draw_rect(board, ACCENT, false, 3.0)
    for y in range(GRID):
        for x in range(GRID):
            var g: Dictionary = grid[y][x]
            if int(g["c"]) < 0:
                continue
            var center := _cell_center(Vector2i(x, y))
            var col: Color = GEM_COLORS[int(g["c"])]
            if int(g["sp"]) == 2:
                col = col.lightened(0.25)
            var half := CELL * 0.36
            match int(g["c"]) % 6:
                0:
                    draw_circle(center, half, col)
                1:
                    draw_rect(Rect2(center - Vector2(half, half), Vector2(half * 2, half * 2)), col)
                2:
                    draw_colored_polygon(PackedVector2Array([center + Vector2(0, -half), center + Vector2(half, half), center + Vector2(-half, half)]), col)
                3:
                    draw_colored_polygon(PackedVector2Array([center + Vector2(0, -half), center + Vector2(half, 0), center + Vector2(0, half), center + Vector2(-half, 0)]), col)
                4:
                    var hex := PackedVector2Array()
                    for k in range(6):
                        var a := float(k) * TAU / 6.0 + PI / 6.0
                        hex.append(center + Vector2(cos(a), sin(a)) * half)
                    draw_colored_polygon(hex, col)
                5:
                    var star := PackedVector2Array()
                    for k in range(10):
                        var a2 := float(k) * TAU / 10.0 - PI / 2.0
                        var rr := half if k % 2 == 0 else half * 0.5
                        star.append(center + Vector2(cos(a2), sin(a2)) * rr)
                    draw_colored_polygon(star, col)
            draw_circle(center + Vector2(-half * 0.3, -half * 0.35), 4.0, Color(1, 1, 1, 0.55))
            if int(g["sp"]) == 1:
                draw_line(center + Vector2(-half, 0), center + Vector2(half, 0), Color.WHITE, 4.0)
            elif int(g["sp"]) == 2:
                draw_circle(center, half * 0.45, Color.WHITE, false, 3.5)
            if collect_color >= 0 and int(g["c"]) == collect_color:
                draw_circle(center, half + 4.0, Color(1, 1, 1, 0.35), false, 2.0)
    # selection highlight
    if sel.x >= 0:
        var sc := _cell_center(sel)
        draw_rect(Rect2(sc - Vector2(CELL / 2, CELL / 2), Vector2(CELL, CELL)), Color(1, 1, 1, 0.9), false, 3.5)
    # side panel: target progress
    var panel := Rect2(950, 128, 280, 300)
    draw_rect(panel, Color(0.12, 0.07, 0.2, 0.9))
    draw_rect(panel, ACCENT2, false, 2.0)
    draw_string(ThemeDB.fallback_font, panel.position + Vector2(20, 42), "SCORE", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.8, 0.85, 0.95))
    draw_string(ThemeDB.fallback_font, panel.position + Vector2(20, 82), "%d / %d" % [score, target], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.95, 0.6))
    var frac := clampf(float(score) / float(maxi(target, 1)), 0.0, 1.0)
    draw_rect(Rect2(panel.position + Vector2(20, 100), Vector2(240, 12)), Color(0, 0, 0, 0.5))
    draw_rect(Rect2(panel.position + Vector2(20, 100), Vector2(240 * frac, 12)), ACCENT2)
    draw_string(ThemeDB.fallback_font, panel.position + Vector2(20, 152), "MOVES  %d" % moves, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.95, 0.96, 1.0))
    if collect_color >= 0:
        draw_string(ThemeDB.fallback_font, panel.position + Vector2(20, 196), "COLLECT", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.8, 0.85, 0.95))
        draw_circle(panel.position + Vector2(34, 226), 12.0, GEM_COLORS[collect_color])
        draw_string(ThemeDB.fallback_font, panel.position + Vector2(58, 234), "%d / %d" % [collected, collect_need], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.95, 0.6))
    if cascade > 1:
        draw_string(ThemeDB.fallback_font, Vector2(640, 108), "CHAIN x%d" % cascade, HORIZONTAL_ALIGNMENT_CENTER, -1, 24, Color(1, 0.85, 0.35))
    _c_draw_fx()

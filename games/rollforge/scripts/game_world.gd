extends Node2D
## Rollforge — marble-run builder on a routing grid. Chutes route the marble:
## '\' : from top -> right, from left -> bottom. '/' : from top -> left, from right -> bottom.
## Empty cells: entered from above -> fall; entered sideways with support below -> keep rolling.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Rollforge"
const ACCENT := Color(0.950, 0.650, 0.350)
const ACCENT2 := Color(0.500, 0.850, 1.000)
const COLS := 10
const ROWS := 7
const CELL := 74.0
const ORIGIN := Vector2(270, 128)

var solids: Dictionary = {} # Vector2i -> true (static)
var placed: Dictionary = {} # Vector2i -> int (0 = backslash chute, 1 = slash chute)
var budget := 2
var hatch := Vector2i(1, 0)
var cup := Vector2i(8, 6)
var marble := Vector2i(-1, -1)
var mdir := Vector2i(0, 1)
var running := false
var step_t := 0.0
var drops_left := 3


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

func _layout() -> Dictionary:
    # three base layouts, mirrored/shifted across the 10 levels
    var v := (level - 1) % 3
    var mir := (level - 1) / 3 % 2 == 1
    var d: Dictionary
    if v == 0:
        d = {"hatch": Vector2i(1, 0), "cup": Vector2i(3, 6), "solids": [Vector2i(2, 3)], "sol": [[1, 2, 0], [3, 2, 0]]}
    elif v == 1:
        d = {"hatch": Vector2i(8, 0), "cup": Vector2i(6, 6), "solids": [Vector2i(7, 3)], "sol": [[8, 2, 1], [6, 2, 1]]}
    else:
        d = {"hatch": Vector2i(4, 0), "cup": Vector2i(6, 6), "solids": [Vector2i(5, 3)], "sol": [[4, 2, 0], [6, 2, 0]]}
    if mir:
        d["hatch"] = Vector2i(COLS - 1 - (d["hatch"] as Vector2i).x, (d["hatch"] as Vector2i).y)
        d["cup"] = Vector2i(COLS - 1 - (d["cup"] as Vector2i).x, (d["cup"] as Vector2i).y)
        var ns: Array = []
        for s in d["solids"]:
            var sv: Vector2i = s
            ns.append(Vector2i(COLS - 1 - sv.x, sv.y))
        d["solids"] = ns
        var nsol: Array = []
        for s in d["sol"]:
            nsol.append([COLS - 1 - int(s[0]), int(s[1]), 1 - int(s[2])])
        d["sol"] = nsol
    return d

func _start_level() -> void:
    var d := _layout()
    hatch = d["hatch"]
    cup = d["cup"]
    solids = {}
    for s in d["solids"]:
        solids[s] = true
    budget = (d["sol"] as Array).size()
    placed = {}
    marble = Vector2i(-1, -1)
    running = false
    drops_left = 3
    _c_banner("RUN %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("CHUTES %d / %d  •  DROPS %d" % [placed.size(), budget, drops_left])
    _c_set_sub("Tap a cell: place chute, tap again to flip it, again to remove")

func _cell_center(c: Vector2i) -> Vector2:
    return ORIGIN + Vector2((float(c.x) + 0.5) * CELL, (float(c.y) + 0.5) * CELL)

func _tap_cell(pos: Vector2) -> void:
    if finished or running:
        return
    for y in range(ROWS):
        for x in range(COLS):
            var c := Vector2i(x, y)
            var rect := Rect2(ORIGIN + Vector2(float(x) * CELL, float(y) * CELL), Vector2(CELL, CELL))
            if rect.has_point(pos):
                if c == hatch or c == cup or solids.has(c):
                    return
                if placed.has(c):
                    if int(placed[c]) == 0:
                        placed[c] = 1
                        SoundManager.play("flip")
                    else:
                        placed.erase(c)
                        SoundManager.play("place")
                elif placed.size() < budget:
                    placed[c] = 0
                    SoundManager.play("place")
                _upd()
                queue_redraw()
                return

func _drop() -> void:
    if finished or running or drops_left <= 0:
        return
    running = true
    marble = hatch
    mdir = Vector2i(0, 1)
    step_t = 0.0
    SoundManager.play("drop")

func _step_marble() -> void:
    # apply routing of the current cell, then move
    var c := marble
    if c == cup:
        _arrive()
        return
    var exit_dir := Vector2i(0, 1)
    if placed.has(c):
        var kind := int(placed[c])
        if kind == 0: # backslash: top->right, left->bottom
            exit_dir = Vector2i(1, 0) if mdir == Vector2i(0, 1) else Vector2i(0, 1)
            if mdir == Vector2i(-1, 0) or mdir == Vector2i(0, -1):
                exit_dir = mdir # entering wrongly: passes through down-ish; treat stuck below
                _stuck()
                return
        else: # slash: top->left, right->bottom
            exit_dir = Vector2i(-1, 0) if mdir == Vector2i(0, 1) else Vector2i(0, 1)
            if mdir == Vector2i(1, 0) or mdir == Vector2i(0, -1):
                exit_dir = mdir
                _stuck()
                return
    else:
        # empty cell: sideways entry with support below keeps rolling, else fall
        if mdir.y == 0:
            var below := c + Vector2i(0, 1)
            if solids.has(below) or placed.has(below) or below.y >= ROWS:
                exit_dir = mdir
            else:
                exit_dir = Vector2i(0, 1)
        else:
            exit_dir = Vector2i(0, 1)
    var next := c + exit_dir
    mdir = exit_dir
    if next == cup:
        marble = next
        _arrive()
        return
    if next.x < 0 or next.x >= COLS or next.y >= ROWS:
        _lost()
        return
    if solids.has(next):
        _stuck()
        return
    marble = next
    SoundManager.play("roll", 1.1)

func _arrive() -> void:
    running = false
    _c_add_score(400, _cell_center(cup))
    SoundManager.play("cup")
    spawn_explosion(_cell_center(cup), ACCENT, 14, 180.0)
    SoundManager.play("win")
    _c_win("The marble rolls home.")

func _stuck() -> void:
    running = false
    _drop_failed("The marble wedges fast — reroute it.")

func _lost() -> void:
    running = false
    _drop_failed("The marble leaves the run.")

func _drop_failed(msg: String) -> void:
    drops_left -= 1
    SoundManager.play("splash")
    marble = Vector2i(-1, -1)
    if drops_left <= 0:
        _c_lose(msg + " Out of drops.")
    else:
        add_floater(Vector2(640, 640), msg, Color(1, 0.65, 0.45))
    _upd()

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
    if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_SPACE:
        _drop()
    if hit:
        if Rect2(540, 646, 200, 52).has_point(pos):
            _drop()
        else:
            _tap_cell(pos)

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if not finished:
        elapsed += delta
    if running:
        step_t += delta
        if step_t >= 0.16:
            step_t = 0.0
            _step_marble()
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    var d := _layout()
    for s in d["sol"]:
        placed[Vector2i(int(s[0]), int(s[1]))] = int(s[2])
    _drop()
    for i in range(80):
        if not running:
            break
        _step_marble()
    return {"ok": finished and score > 0, "score": score, "at_cup": marble == cup}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.03, 0.05))
    for y in range(ROWS):
        for x in range(COLS):
            var c := Vector2i(x, y)
            var rect := Rect2(ORIGIN + Vector2(float(x) * CELL + 2, float(y) * CELL + 2), Vector2(CELL - 4, CELL - 4))
            draw_rect(rect, Color(1, 1, 1, 0.05))
            if solids.has(c):
                draw_rect(rect, Color(0.35, 0.32, 0.30))
            if placed.has(c):
                draw_rect(rect, Color(0.14, 0.12, 0.08))
                var ctr := _cell_center(c)
                if int(placed[c]) == 0:
                    draw_line(ctr + Vector2(-24, -24), ctr + Vector2(24, 24), ACCENT, 9.0)
                else:
                    draw_line(ctr + Vector2(24, -24), ctr + Vector2(-24, 24), ACCENT, 9.0)
    # hatch + cup
    var hc := _cell_center(hatch)
    draw_rect(Rect2(hc - Vector2(30, 30), Vector2(60, 60)), ACCENT2, false, 3.0)
    draw_string(ThemeDB.fallback_font, hc + Vector2(0, -36), "DROP", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, ACCENT2)
    var cc := _cell_center(cup)
    draw_circle(cc, 24, Color(1, 0.85, 0.3))
    draw_circle(cc, 15, Color(0.25, 0.18, 0.05))
    if marble.x >= 0:
        draw_circle(_cell_center(marble), 15, Color(0.95, 0.95, 1.0))
        draw_circle(_cell_center(marble) + Vector2(-4, -4), 5, Color(0.55, 0.65, 0.9))
    var btn := Rect2(540, 646, 200, 52)
    draw_rect(btn, Color(0.10, 0.14, 0.08))
    draw_rect(btn, ACCENT, false, 2.0)
    draw_string(ThemeDB.fallback_font, btn.get_center() + Vector2(0, 7), "DROP ●", HORIZONTAL_ALIGNMENT_CENTER, -1, 21, Color(0.9, 1.0, 0.6))
    draw_string(ThemeDB.fallback_font, Vector2(26, 108), "tap cells to place chutes — route the marble home", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.4))
    _c_draw_fx()

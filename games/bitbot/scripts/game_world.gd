extends Node2D
## Bitbot — robot programming: queue FWD/LEFT/RIGHT cards, run the bot to its goal.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Bitbot"
const ACCENT := Color(0.500, 0.900, 1.000)
const ACCENT2 := Color(1.000, 0.600, 0.300)
const GW := 8
const GH := 6
const CELL := 90.0
const ORIGIN := Vector2(280, 90)
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var robot := Vector2i(0, 5)
var robot_dir := 1
var goal := Vector2i(7, 0)
var walls: Array = []
var pits: Array = []
var queue: Array = []
var budget := 12
var running := false
var run_step := 0.0
var run_idx := 0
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

func _cell_center(c: Vector2i) -> Vector2:
    return ORIGIN + Vector2(float(c.x) * CELL + CELL / 2.0, float(c.y) * CELL + CELL / 2.0)

func _key(x: int, y: int, d: int) -> String:
    return "%d,%d,%d" % [x, y, d]

func _blocked(c: Vector2i) -> bool:
    if c.x < 0 or c.x >= GW or c.y < 0 or c.y >= GH:
        return true
    if walls.has(c) or pits.has(c):
        return true
    return false

func _solve() -> Array:
    var prev: Dictionary = {}
    var seen: Dictionary = {}
    var q: Array = []
    q.append([robot.x, robot.y, robot_dir])
    seen[_key(robot.x, robot.y, robot_dir)] = true
    prev[_key(robot.x, robot.y, robot_dir)] = ""
    while q.size() > 0:
        var cur: Array = q.pop_front()
        var cx: int = cur[0]
        var cy: int = cur[1]
        var cd: int = cur[2]
        if cx == goal.x and cy == goal.y:
            var path: Array = []
            var k := _key(cx, cy, cd)
            while prev[k] != "":
                var parts := (prev[k] as String).split("|")
                path.push_front(parts[1])
                k = parts[0]
            return path
        for act in ["L", "R", "F"]:
            var nx := cx
            var ny := cy
            var nd := cd
            if act == "L":
                nd = (cd + 3) % 4
            elif act == "R":
                nd = (cd + 1) % 4
            else:
                var d: Vector2i = DIRS[cd]
                nx = cx + d.x
                ny = cy + d.y
                if _blocked(Vector2i(nx, ny)):
                    continue
            var k2 := _key(nx, ny, nd)
            if not seen.has(k2):
                seen[k2] = true
                prev[k2] = _key(cx, cy, cd) + "|" + act
                q.append([nx, ny, nd])
    return []

func _gen_level() -> void:
    robot = Vector2i(0, 5)
    robot_dir = 1
    goal = Vector2i(7, 0)
    walls = []
    pits = []
    var tries := 0
    while tries < 60:
        tries += 1
        walls = []
        pits = []
        var nwalls := 4 + level
        var npits := 2 + level / 2
        for i in range(nwalls):
            var c := Vector2i(rng.randi_range(0, GW - 1), rng.randi_range(0, GH - 1))
            if c != robot and c != goal and not walls.has(c):
                walls.append(c)
        for i in range(npits):
            var c := Vector2i(rng.randi_range(0, GW - 1), rng.randi_range(0, GH - 1))
            if c != robot and c != goal and not walls.has(c) and not pits.has(c):
                pits.append(c)
        var sol := _solve()
        if sol.size() > 0:
            budget = sol.size() + 4
            return
    walls = []
    pits = []
    budget = _solve().size() + 4

func _start_level() -> void:
    rng.seed = level * 733 + 17
    queue = []
    running = false
    run_idx = 0
    run_step = 0.0
    _gen_level()
    _c_banner("PROGRAM %d" % level, 1.2)
    _upd()

func _upd() -> void:
    var qtxt := ""
    for a in queue:
        qtxt += String(a) + " "
    _c_set_info("BUDGET %d/%d  •  QUEUE: %s" % [queue.size(), budget, qtxt])
    if running:
        _c_set_sub("Running…")
    else:
        _c_set_sub("Tap FWD / LEFT / RIGHT to queue, then RUN")

func _btn_rect(i: int) -> Rect2:
    return Rect2(280.0 + float(i) * 150.0, 640.0, 130.0, 56.0)

func _add_card(a: String) -> void:
    if finished or running or queue.size() >= budget:
        return
    queue.append(a)
    SoundManager.play("move")
    _upd()

func _run() -> void:
    if finished or running or queue.size() == 0:
        return
    running = true
    run_idx = 0
    run_step = 0.0
    SoundManager.play("run")
    _upd()

func _run_tick(dt: float) -> void:
    if not running:
        return
    run_step += dt
    if run_step < 0.35:
        return
    run_step = 0.0
    if run_idx >= queue.size():
        running = false
        queue = []
        _upd()
        return
    var act: String = String(queue[run_idx])
    run_idx += 1
    if act == "L":
        robot_dir = (robot_dir + 3) % 4
        SoundManager.play("turn")
    elif act == "R":
        robot_dir = (robot_dir + 1) % 4
        SoundManager.play("turn")
    else:
        var d: Vector2i = DIRS[robot_dir]
        var nxt := Vector2i(robot.x + d.x, robot.y + d.y)
        if pits.has(nxt):
            running = false
            _c_flash(0.7)
            SoundManager.play("crash")
            _c_lose("The bot drove into a pit.")
            _upd()
            return
        if _blocked(nxt):
            running = false
            queue = []
            SoundManager.play("crash")
            _upd()
            return
        robot = nxt
        SoundManager.play("move")
    if robot == goal:
        running = false
        _c_add_score(100 + (budget - queue.size()) * 10, _cell_center(robot))
        SoundManager.play("goal")
        SoundManager.play("win")
        _c_win("Program executed perfectly.")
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
    if event is InputEventKey and event.pressed and not event.echo:
        var k := (event as InputEventKey).keycode
        if k == KEY_W or k == KEY_UP:
            _add_card("F")
        elif k == KEY_A or k == KEY_LEFT:
            _add_card("L")
        elif k == KEY_D or k == KEY_RIGHT:
            _add_card("R")
        elif k == KEY_ENTER:
            _run()
        elif k == KEY_BACKSPACE:
            if queue.size() > 0:
                queue.pop_back()
        queue_redraw()
        return
    if hit:
        var labels := ["FWD", "LEFT", "RIGHT", "RUN", "UNDO", "CLEAR"]
        for i in range(6):
            if _btn_rect(i).has_point(pos):
                if i == 0:
                    _add_card("F")
                elif i == 1:
                    _add_card("L")
                elif i == 2:
                    _add_card("R")
                elif i == 3:
                    _run()
                elif i == 4:
                    if queue.size() > 0:
                        queue.pop_back()
                elif i == 5:
                    queue = []
                queue_redraw()
                _upd()
                return

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if not finished:
        elapsed += delta
        _run_tick(delta)
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    var sol := _solve()
    for a in sol:
        queue.append(a)
    _run()
    var steps := 0
    while running and steps < 1000:
        steps += 1
        _run_tick(0.4)
    return {"ok": robot == goal and score > 0, "goal": robot == goal, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.04, 0.05, 0.11))
    for gy in range(GH):
        for gx in range(GW):
            var r := Rect2(ORIGIN.x + float(gx) * CELL, ORIGIN.y + float(gy) * CELL, CELL - 4, CELL - 4)
            draw_rect(r, Color(0.13, 0.14, 0.19))
    for w in walls:
        var wc: Vector2i = w
        var r := Rect2(ORIGIN.x + float(wc.x) * CELL, ORIGIN.y + float(wc.y) * CELL, CELL - 4, CELL - 4)
        draw_rect(r, Color(0.45, 0.45, 0.50))
    for p in pits:
        var pc: Vector2i = p
        draw_circle(_cell_center(pc), 26, Color(0.02, 0.02, 0.03))
        draw_circle(_cell_center(pc), 26, Color(1, 0.3, 0.3, 0.35), false, 2.0)
    draw_rect(Rect2(ORIGIN.x + float(goal.x) * CELL, ORIGIN.y + float(goal.y) * CELL, CELL - 4, CELL - 4), Color(0.35, 1.0, 0.45))
    draw_string(ThemeDB.fallback_font, _cell_center(goal) + Vector2(0, 8), "GOAL", HORIZONTAL_ALIGNMENT_CENTER, -1, 16, Color(0, 0, 0))
    var rc := _cell_center(robot)
    draw_circle(rc, 26, ACCENT)
    var d: Vector2i = DIRS[robot_dir]
    draw_line(rc, rc + Vector2(float(d.x) * 30, float(d.y) * 30), Color(0, 0, 0), 4.0)
    var labels := ["FWD", "LEFT", "RIGHT", "RUN", "UNDO", "CLEAR"]
    for i in range(6):
        var r := _btn_rect(i)
        draw_rect(r, ACCENT2 if i == 3 else Color(0.30, 0.32, 0.38))
        draw_string(ThemeDB.fallback_font, r.get_center() + Vector2(0, 8), labels[i], HORIZONTAL_ALIGNMENT_CENTER, -1, 20, Color(0, 0, 0) if i == 3 else Color(1, 1, 1))
    _c_draw_fx()

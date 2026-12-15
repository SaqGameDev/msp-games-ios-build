extends Node2D
## Frostslide — push blocks on ice: they slide until stopped. Park all on targets.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 12
const GAME_TITLE := "Frostslide"
const ACCENT := Color(0.750, 0.950, 1.000)
const ACCENT2 := Color(1.000, 0.600, 0.750)
const CELL := 62.0

var cols := 9
var rows := 8
var origin := Vector2(359, 130)
var walls: Dictionary = {} # Vector2i -> true (border + inner)
var stoppers: Dictionary = {}
var targets: Dictionary = {}
var blocks: Array = [] # Vector2i
var selected := 0
var pushes := 0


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

func _inside(c: Vector2i) -> bool:
    return c.x >= 0 and c.x < cols and c.y >= 0 and c.y < rows

func _solid(c: Vector2i) -> bool:
    return walls.has(c) or stoppers.has(c)

func _start_level() -> void:
    # rink layouts: walls ring the border; inner walls + stoppers per level group
    walls = {}
    for x in range(cols):
        walls[Vector2i(x, 0)] = true
        walls[Vector2i(x, rows - 1)] = true
    for y in range(rows):
        walls[Vector2i(0, y)] = true
        walls[Vector2i(cols - 1, y)] = true
    stoppers = {}
    targets = {}
    blocks = []
    pushes = 0
    selected = 0
    var v := (level - 1) % 4
    if v == 0:
        blocks = [Vector2i(2, 4)]
        targets = {Vector2i(6, 4): true}
        stoppers = {Vector2i(7, 4): true}
    elif v == 1:
        blocks = [Vector2i(2, 2), Vector2i(2, 5)]
        targets = {Vector2i(6, 2): true, Vector2i(6, 5): true}
        stoppers = {Vector2i(7, 2): true, Vector2i(7, 5): true}
        walls[Vector2i(4, 3)] = true
        walls[Vector2i(4, 4)] = true
    elif v == 2:
        blocks = [Vector2i(3, 6), Vector2i(5, 1)]
        targets = {Vector2i(3, 1): true, Vector2i(7, 1): true}
        stoppers = {Vector2i(1, 5): true}
        walls[Vector2i(5, 4)] = true
        walls[Vector2i(2, 4)] = true
    else:
        blocks = [Vector2i(1, 3), Vector2i(6, 6), Vector2i(4, 2)]
        targets = {Vector2i(7, 3): true, Vector2i(6, 1): true, Vector2i(4, 5): true}
        stoppers = {Vector2i(7, 4): true, Vector2i(4, 6): true}
        walls[Vector2i(5, 4)] = true
    if level >= 9:
        # late levels: mirror the rink for a fresh read
        var nb: Array = []
        for b in blocks:
            nb.append(Vector2i(cols - 1 - (b as Vector2i).x, (b as Vector2i).y))
        blocks = nb
        var nt: Dictionary = {}
        for t in targets.keys():
            nt[Vector2i(cols - 1 - (t as Vector2i).x, (t as Vector2i).y)] = true
        targets = nt
        var ns: Dictionary = {}
        for s in stoppers.keys():
            ns[Vector2i(cols - 1 - (s as Vector2i).x, (s as Vector2i).y)] = true
        stoppers = ns
    origin = Vector2(640.0 - float(cols) * CELL * 0.5, 124.0)
    _c_banner("RINK %d" % level, 1.2)
    _upd()

func _parked() -> int:
    var n := 0
    for b in blocks:
        if targets.has(b):
            n += 1
    return n

func _upd() -> void:
    _c_set_info("PARKED %d/%d  •  PUSHES %d" % [_parked(), blocks.size(), pushes])
    _c_set_sub("Tap a block to select it, then tap a direction edge (or arrow keys)")

func _slide(bi: int, dir: Vector2i) -> void:
    if finished or bi < 0 or bi >= blocks.size():
        return
    var pos: Vector2i = blocks[bi]
    var moved := false
    while true:
        var next := pos + dir
        if not _inside(next) or _solid(next):
            break
        var occupied := false
        for j in range(blocks.size()):
            if j != bi and blocks[j] == next:
                occupied = true
        if occupied:
            break
        pos = next
        moved = true
    if moved:
        blocks[bi] = pos
        pushes += 1
        SoundManager.play("push")
        spawn_particle(_cell_center(pos), Vector2(0, -20), 0.3, ACCENT, 3.0, 50.0)
        if targets.has(pos):
            _c_add_score(150, _cell_center(pos))
            SoundManager.play("park")
        if _parked() >= blocks.size():
            _c_add_score(maxi(0, 300 - pushes * 12))
            SoundManager.play("allpark")
            SoundManager.play("win")
            _c_win("Every block parked in %d pushes." % pushes)
    else:
        SoundManager.play("bump")
    _upd()

func _cell_center(c: Vector2i) -> Vector2:
    return origin + Vector2((float(c.x) + 0.5) * CELL, (float(c.y) + 0.5) * CELL)

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventKey and event.pressed and not event.echo:
        var kc := (event as InputEventKey).keycode
        if kc == KEY_R:
            SoundManager.play("reset")
            _start_level()
            return
        var dir := Vector2i.ZERO
        if kc == KEY_LEFT or kc == KEY_A:
            dir = Vector2i(-1, 0)
        if kc == KEY_RIGHT or kc == KEY_D:
            dir = Vector2i(1, 0)
        if kc == KEY_UP or kc == KEY_W:
            dir = Vector2i(0, -1)
        if kc == KEY_DOWN or kc == KEY_S:
            dir = Vector2i(0, 1)
        if kc == KEY_TAB:
            selected = (selected + 1) % blocks.size()
            return
        if dir != Vector2i.ZERO:
            _slide(selected, dir)
            return
    var pos := Vector2.ZERO
    var hit := false
    if event is InputEventScreenTouch and event.pressed:
        pos = (event as InputEventScreenTouch).position
        hit = true
    if event is InputEventMouseButton and event.pressed:
        pos = (event as InputEventMouseButton).position
        hit = true
    if hit:
        # tap a block = select; tap beyond the selected block in a straight line = push that way
        for i in range(blocks.size()):
            if Rect2(origin + Vector2(float((blocks[i] as Vector2i).x) * CELL, float((blocks[i] as Vector2i).y) * CELL), Vector2(CELL, CELL)).has_point(pos):
                selected = i
                queue_redraw()
                return
        var bc := _cell_center(blocks[selected])
        var d := pos - bc
        if absf(d.x) > absf(d.y):
            _slide(selected, Vector2i(1 if d.x > 0 else -1, 0))
        else:
            _slide(selected, Vector2i(0, 1 if d.y > 0 else -1))

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if not finished:
        elapsed += delta
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    # solve rink 1 the real way: push the selected block toward its target repeatedly
    var guard := 0
    while not finished and guard < 24:
        guard += 1
        var b: Vector2i = blocks[selected]
        # choose the target for this block: the unparked target sharing its row or column, else any
        var tgt := Vector2i(-1, -1)
        for t in targets.keys():
            var tv: Vector2i = t
            var taken := false
            for ob in blocks:
                if ob == tv:
                    taken = true
            if not taken and (tv.x == b.x or tv.y == b.y):
                tgt = tv
                break
        if tgt.x < 0:
            for t in targets.keys():
                tgt = t
                break
        var dir := Vector2i.ZERO
        if tgt.y == b.y:
            dir = Vector2i(1 if tgt.x > b.x else -1, 0)
        elif tgt.x == b.x:
            dir = Vector2i(0, 1 if tgt.y > b.y else -1)
        else:
            dir = Vector2i(0, 1) if b.y < rows - 2 else Vector2i(1, 0)
        _slide(selected, dir)
        if _parked() < blocks.size():
            # move selection to an unparked block
            for i in range(blocks.size()):
                if not targets.has(blocks[i]):
                    selected = i
                    break
    return {"ok": finished and score > 0, "parked": _parked(), "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.03, 0.06))
    for y in range(rows):
        for x in range(cols):
            var c := Vector2i(x, y)
            var rect := Rect2(origin + Vector2(float(x) * CELL + 1, float(y) * CELL + 1), Vector2(CELL - 2, CELL - 2))
            if walls.has(c):
                draw_rect(rect, Color(0.30, 0.38, 0.52))
            else:
                draw_rect(rect, Color(0.55, 0.72, 0.92, 0.20))
            if targets.has(c):
                draw_circle(_cell_center(c), 17, Color(1, 0.75, 0.4, 0.5))
                draw_circle(_cell_center(c), 17, ACCENT2, false, 3.0)
            if stoppers.has(c):
                draw_rect(Rect2(_cell_center(c) - Vector2(15, 15), Vector2(30, 30)), Color(0.42, 0.36, 0.30))
    for i in range(blocks.size()):
        var ctr := _cell_center(blocks[i])
        var col: Color = ACCENT if targets.has(blocks[i]) else Color(0.65, 0.85, 1.0)
        draw_rect(Rect2(ctr - Vector2(24, 24), Vector2(48, 48)), col)
        if i == selected:
            draw_rect(Rect2(ctr - Vector2(29, 29), Vector2(58, 58)), Color.WHITE, false, 3.0)
    draw_string(ThemeDB.fallback_font, Vector2(26, 108), "tap a block, then tap a direction — R restarts", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.4))
    _c_draw_fx()

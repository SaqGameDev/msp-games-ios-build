extends Node2D
## Bubblevex — hex-grid bubble shooter. Clusters pop, hangers drop, ceiling descends.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Bubblevex"
const ACCENT := Color(0.550, 0.800, 1.000)
const ACCENT2 := Color(1.000, 0.450, 0.650)
const R := 21.0
const SX := 45.0
const SY := 39.0
const X0 := 322.0
const TOP := 108.0
const LINE_Y := 566.0
const COLORS := [Color(0.98, 0.35, 0.40), Color(0.35, 0.75, 1.0), Color(0.55, 0.95, 0.45), Color(1.0, 0.85, 0.30), Color(0.80, 0.50, 1.0), Color(1.0, 0.55, 0.75)]

var grid := {}
var cur_color := 0
var next_color := 1
var flying := {}
var aim := Vector2(640, 200)
var shots := 40
var shots_used := 0
var descend_every := 8
var ncolors := 4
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

func _cell_pos(c: Vector2i) -> Vector2:
    return Vector2(X0 + float(c.x) * SX + (22.5 if c.y % 2 == 1 else 0.0), TOP + float(c.y) * SY)

func _neighbors(c: Vector2i) -> Array:
    var odd := c.y % 2 == 1
    var ds := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
    if odd:
        ds += [Vector2i(1, 1), Vector2i(1, -1)]
    else:
        ds += [Vector2i(-1, 1), Vector2i(-1, -1)]
    var out := []
    for d in ds:
        var n: Vector2i = c + d
        if n.x >= 0 and n.x < 14 and n.y >= 0:
            out.append(n)
    return out

func _start_level() -> void:
    rng.seed = 9000 + level * 173
    grid = {}
    ncolors = mini(6, 4 + (level - 1) / 3)
    var rows := 4 + (level + 1) / 2
    for r in range(rows):
        for c in range(14):
            if rng.randf() < 0.16 and r > 1:
                continue
            grid[Vector2i(c, r)] = rng.randi_range(0, ncolors - 1)
    if level >= 4:
        # seed a few bomb bubbles (color code 9)
        for i in range(1 + level / 3):
            grid[Vector2i(rng.randi_range(2, 11), rng.randi_range(1, rows - 1))] = 9
    flying = {}
    shots = 34 + level * 5
    shots_used = 0
    descend_every = maxi(5, 9 - level / 2)
    cur_color = rng.randi_range(0, ncolors - 1)
    next_color = rng.randi_range(0, ncolors - 1)
    aim = Vector2(640, 200)
    _c_banner("HIVE %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("BUBBLES %d   SHOTS %d" % [grid.size(), shots - shots_used])
    _c_set_sub("Pop 3+ of a colour — hangers drop for bonus")

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventMouseMotion:
        aim = (event as InputEventMouseMotion).position
    if event is InputEventScreenDrag:
        aim = (event as InputEventScreenDrag).position
    if event is InputEventScreenTouch and not event.pressed:
        aim = (event as InputEventScreenTouch).position
        _fire()
    if event is InputEventMouseButton and not event.pressed:
        _fire()

func _fire() -> void:
    if finished or not flying.is_empty() or shots_used >= shots:
        return
    var origin := Vector2(640, 648)
    var dir := (aim - origin)
    if dir.y > -60.0:
        dir = Vector2(dir.x, -60.0)
    dir = dir.normalized()
    flying = {"pos": origin, "vel": dir * 780.0, "color": cur_color}
    cur_color = next_color
    next_color = rng.randi_range(0, ncolors - 1)
    shots_used += 1
    SoundManager.play("shoot")
    if shots_used % descend_every == 0:
        _descend()
    _upd()

func _descend() -> void:
    var moved := {}
    for k in grid.keys():
        moved[Vector2i(k.x, k.y + 1)] = grid[k]
    grid = moved
    SoundManager.play("stick", 0.7)

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    if not flying.is_empty():
        var p: Vector2 = flying["pos"]
        p += (flying["vel"] as Vector2) * delta
        if p.x < X0 - 10.0:
            p.x = X0 - 10.0
            flying["vel"] = Vector2(-(flying["vel"] as Vector2).x, (flying["vel"] as Vector2).y)
        if p.x > X0 + 13.0 * SX + 32.0:
            p.x = X0 + 13.0 * SX + 32.0
            flying["vel"] = Vector2(-(flying["vel"] as Vector2).x, (flying["vel"] as Vector2).y)
        flying["pos"] = p
        var stick := p.y <= TOP + 4.0
        if not stick:
            for k in grid.keys():
                if p.distance_to(_cell_pos(k)) < R * 1.85:
                    stick = true
                    break
        if stick:
            _stick(p)
    queue_redraw()

func _nearest_cell(p: Vector2) -> Vector2i:
    var best := Vector2i(0, 0)
    var bd := 1e9
    for r in range(16):
        for c in range(14):
            var cell := Vector2i(c, r)
            if grid.has(cell):
                continue
            var d := p.distance_squared_to(_cell_pos(cell))
            if d < bd:
                bd = d
                best = cell
    return best

func _stick(p: Vector2) -> void:
    var col := int(flying["color"])
    flying = {}
    var cell := _nearest_cell(p)
    grid[cell] = col
    SoundManager.play("stick")
    if col == 9:
        _bomb(cell)
    else:
        _resolve(cell, col)
    _after_stick()

func _bomb(center: Vector2i) -> void:
    var removed := 0
    for k in grid.keys():
        if Vector2(k - center).length() <= 2.05:
            removed += 1
    for k in grid.keys():
        pass
    var keys := grid.keys()
    for k in keys:
        if Vector2(k - center).length() <= 2.05:
            grid.erase(k)
    if removed > 0:
        _c_add_score(removed * 25, _cell_pos(center))
        SoundManager.play("bomb")
        spawn_explosion(_cell_pos(center), ACCENT2, 22, 240.0)

func _resolve(cell: Vector2i, col: int) -> void:
    var cluster := []
    var seen := {cell: true}
    var stack := [cell]
    while not stack.is_empty():
        var c: Vector2i = stack.pop_back()
        cluster.append(c)
        for n in _neighbors(c):
            if not seen.has(n) and grid.has(n) and int(grid[n]) == col:
                seen[n] = true
                stack.append(n)
    if cluster.size() < 3:
        return
    for c in cluster:
        grid.erase(c)
    _c_add_score(cluster.size() * 30, _cell_pos(cell))
    SoundManager.play("burst")
    spawn_explosion(_cell_pos(cell), COLORS[col], 14, 170.0)
    # drop disconnected
    var anchored := {}
    var st := []
    for c in range(14):
        if grid.has(Vector2i(c, 0)):
            anchored[Vector2i(c, 0)] = true
            st.append(Vector2i(c, 0))
    while not st.is_empty():
        var c: Vector2i = st.pop_back()
        for n in _neighbors(c):
            if grid.has(n) and not anchored.has(n):
                anchored[n] = true
                st.append(n)
    var dropped := 0
    for k in grid.keys():
        if not anchored.has(k):
            dropped += 1
    if dropped > 0:
        var rem := []
        for k in grid.keys():
            if not anchored.has(k):
                rem.append(k)
        for k in rem:
            grid.erase(k)
        _c_add_score(dropped * 45, _cell_pos(cell) + Vector2(0, 40))
        SoundManager.play("drop")

func _after_stick() -> void:
    if grid.is_empty():
        _c_add_score(400)
        SoundManager.play("win")
        _c_win("Hive cleared!")
    else:
        for k in grid.keys():
            if _cell_pos(k).y > LINE_Y:
                _c_lose("The hive reached the line.")
                return
        if shots_used >= shots:
            _c_lose("Out of bubbles with %d left." % grid.size())
    _upd()

func smoke_exercise() -> Dictionary:
    # build a 2-cluster of colour 0 at the top, then stick a third next to it.
    # On a populated board the target cell is occupied and _nearest_cell would
    # snap the shot to some far-away empty cell, so open the target cell first
    # and stick exactly onto it — the pop still goes through _stick/_resolve.
    grid[Vector2i(6, 0)] = 0
    grid[Vector2i(7, 0)] = 0
    grid.erase(Vector2i(6, 1))
    flying = {"pos": _cell_pos(Vector2i(6, 1)), "vel": Vector2(0, -300), "color": 0}
    _stick(flying["pos"])
    return {"ok": score > 0 and not grid.has(Vector2i(6, 0)), "left": grid.size(), "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.03, 0.04, 0.10))
    draw_rect(Rect2(X0 - 26, 84, 14 * SX + 22, LINE_Y - 70), Color(1, 1, 1, 0.04))
    draw_line(Vector2(X0 - 30, LINE_Y + 20), Vector2(X0 + 14 * SX + 26, LINE_Y + 20), Color(1, 0.3, 0.3, 0.7), 3.0)
    for k in grid.keys():
        var col := int(grid[k])
        var p := _cell_pos(k)
        if col == 9:
            draw_circle(p, R, Color(0.15, 0.15, 0.18))
            draw_string(ThemeDB.fallback_font, p + Vector2(0, 7), "✸", HORIZONTAL_ALIGNMENT_CENTER, -1, 22, Color(1, 0.6, 0.2))
        else:
            draw_circle(p, R, COLORS[col])
            draw_circle(p + Vector2(-6, -6), 6.0, Color(1, 1, 1, 0.5))
    var origin := Vector2(640, 648)
    if flying.is_empty() and not finished:
        var dir := (aim - origin)
        if dir.y > -60.0:
            dir = Vector2(dir.x, -60.0)
        dir = dir.normalized()
        for i in range(5):
            draw_circle(origin + dir * (40.0 + float(i) * 26.0), 3.0, Color(1, 1, 1, 0.35))
        draw_circle(origin, R, COLORS[cur_color])
        draw_circle(origin + Vector2(52, 10), 12.0, COLORS[next_color])
    if not flying.is_empty():
        draw_circle(flying["pos"], R, COLORS[int(flying["color"])])
    draw_rect(Rect2(origin + Vector2(-34, 14), Vector2(68, 12)), Color(0.4, 0.42, 0.5))
    _c_draw_fx()

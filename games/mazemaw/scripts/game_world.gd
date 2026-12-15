extends Node2D
## Mazemaw — maze adventure. Procedurally generated mazes (recursive
## backtracker, seeded per level). Key -> door -> exit, relics, spike traps,
## torch-light darkness, par time bonus.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 8
const GAME_TITLE := "Mazemaw"
const ACCENT := Color(1.000, 0.750, 0.330)
const ACCENT2 := Color(0.490, 0.790, 0.370)

var cols: int = 25
var rows: int = 15
var cell: float = 42.0
var origin := Vector2(115, 108)
var h_walls: Array = [] # rows+1 x cols bools (wall below cell) -> use 2 sets
var v_walls: Array = [] # rows x cols+1
var player := Vector2.ZERO
var exit_cell := Vector2i.ZERO
var key_cell := Vector2i(-1, -1)
var door_cell := Vector2i(-1, -1)
var relics: Array = []
var traps: Array = []
var has_key: bool = false
var door_open: bool = false
var hp: int = 3
var par_time: float = 90.0
var hurt_t: float = 0.0
var touch_id: int = -1
var touch_pos := Vector2.ZERO
var touch_origin := Vector2.ZERO
var sizes := {1: [21, 13], 2: [23, 13], 3: [25, 15], 4: [27, 15], 5: [29, 15], 6: [31, 17], 7: [33, 17], 8: [35, 17]}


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
    var sz: Array = sizes[level]
    cols = int(sz[0])
    rows = int(sz[1])
    cell = minf(1150.0 / float(cols), 560.0 / float(rows))
    origin = Vector2((VW - cell * cols) / 2.0, 108.0 + (560.0 - cell * rows) / 2.0)
    _generate()
    player = origin + Vector2(cell * 0.5, cell * 0.5)
    has_key = false
    door_open = false
    hp = 3
    par_time = 50.0 + float(cols * rows) * 0.16
    _c_banner("MAZE %d" % level, 1.4)
    _update_info()

func _generate() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 4000 + level * 613
    # walls: h_walls[y][x] = wall between (x,y-1) and (x,y) for y in 0..rows
    h_walls = []
    v_walls = []
    for y in range(rows + 1):
        var r: Array = []
        for x in range(cols):
            r.append(true)
        h_walls.append(r)
    for y in range(rows):
        var r2: Array = []
        for x in range(cols + 1):
            r2.append(true)
        v_walls.append(r2)
    var visited := {}
    var stack: Array = [Vector2i(0, 0)]
    visited[Vector2i(0, 0)] = true
    while stack.size() > 0:
        var cur: Vector2i = stack[stack.size() - 1]
        var nbs: Array = []
        var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
        for d: Vector2i in dirs:
            var n: Vector2i = cur + d
            if n.x >= 0 and n.y >= 0 and n.x < cols and n.y < rows and not visited.has(n):
                nbs.append(d)
        if nbs.is_empty():
            stack.pop_back()
            continue
        var d2: Vector2i = nbs[rng.randi() % nbs.size()]
        var nxt := cur + d2
        if d2 == Vector2i(1, 0):
            v_walls[cur.y][cur.x + 1] = false
        elif d2 == Vector2i(-1, 0):
            v_walls[cur.y][cur.x] = false
        elif d2 == Vector2i(0, 1):
            h_walls[cur.y + 1][cur.x] = false
        elif d2 == Vector2i(0, -1):
            h_walls[cur.y][cur.x] = false
        visited[nxt] = true
        stack.append(nxt)
    exit_cell = Vector2i(cols - 1, rows - 1)
    # key & door on the far half; door blocks the exit cell entry from the left
    key_cell = Vector2i(rng.randi_range(cols / 2, cols - 2), rng.randi_range(1, rows - 2))
    door_cell = Vector2i(cols - 2, rows - 1)
    v_walls[rows - 1][cols - 1] = true # sealed by the door until opened
    relics = []
    for i in range(3 + level / 2):
        relics.append({"cell": Vector2i(rng.randi_range(2, cols - 1), rng.randi_range(1, rows - 1)), "got": false})
    traps = []
    for i in range(2 + level):
        traps.append({"cell": Vector2i(rng.randi_range(2, cols - 2), rng.randi_range(1, rows - 2)), "phase": rng.randf_range(0.0, 2.0)})

func _update_info() -> void:
    _c_set_info("♥ %s   KEY %s   DOOR %s" % ["♥".repeat(hp), "✔" if has_key else "—", "OPEN" if door_open else "SEALED"])
    _c_set_sub("Par %.0fs • Elapsed %.0fs" % [par_time, elapsed])

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        if t.pressed and t.position.x < 700.0:
            touch_id = t.index
            touch_origin = t.position
            touch_pos = t.position
        elif not t.pressed and t.index == touch_id:
            touch_id = -1
    if event is InputEventScreenDrag:
        var dr := event as InputEventScreenDrag
        if dr.index == touch_id:
            touch_pos = dr.position

func _move_dir() -> Vector2:
    var v := _c_keys()
    if v != Vector2.ZERO:
        return v
    if touch_id >= 0:
        var d := touch_pos - touch_origin
        if d.length() > 12.0:
            return d.normalized()
    return Vector2.ZERO

func _blocked(from: Vector2, dir: Vector2) -> bool:
    var cx := int((from.x - origin.x) / cell)
    var cy := int((from.y - origin.y) / cell)
    cx = clampi(cx, 0, cols - 1)
    cy = clampi(cy, 0, rows - 1)
    if dir.x > 0.5:
        return bool(v_walls[cy][cx + 1])
    if dir.x < -0.5:
        return bool(v_walls[cy][cx])
    if dir.y > 0.5:
        return bool(h_walls[cy + 1][cx])
    if dir.y < -0.5:
        return bool(h_walls[cy][cx])
    return false

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    if hurt_t > 0.0:
        hurt_t -= delta
    var v := _move_dir()
    if v != Vector2.ZERO:
        var spd := 218.0 * SaveManager.touch_sensitivity
        # axis-separated movement with wall checks at cell borders
        var stepx := Vector2(v.x, 0).normalized() * spd * delta if v.x != 0.0 else Vector2.ZERO
        if stepx != Vector2.ZERO:
            var nxt := player + stepx
            var edge := Vector2(nxt.x + signf(v.x) * 11.0, player.y)
            var cellx := int((player.x - origin.x) / cell)
            var celly := int((player.y - origin.y) / cell)
            var at_border := false
            if v.x > 0.0:
                at_border = int((edge.x - origin.x) / cell) > cellx
            else:
                at_border = int((edge.x - origin.x) / cell) < cellx
            if not (at_border and _blocked(player, Vector2(signf(v.x), 0))):
                player.x = nxt.x
            elif at_border:
                SoundManager.play("bump", 0.8)
        var stepy := Vector2(0, v.y).normalized() * spd * delta if v.y != 0.0 else Vector2.ZERO
        if stepy != Vector2.ZERO:
            var nxt2 := player + stepy
            var edge2 := Vector2(player.x, nxt2.y + signf(v.y) * 11.0)
            var cellx2 := int((player.x - origin.x) / cell)
            var celly2 := int((player.y - origin.y) / cell)
            var at_border2 := false
            if v.y > 0.0:
                at_border2 = int((edge2.y - origin.y) / cell) > celly2
            else:
                at_border2 = int((edge2.y - origin.y) / cell) < celly2
            if not (at_border2 and _blocked(player, Vector2(0, signf(v.y)))):
                player.y = nxt2.y
            elif at_border2:
                SoundManager.play("bump", 0.8)
    player.x = clampf(player.x, origin.x + 10.0, origin.x + cell * cols - 10.0)
    player.y = clampf(player.y, origin.y + 10.0, origin.y + cell * rows - 10.0)
    var pc := Vector2i(clampi(int((player.x - origin.x) / cell), 0, cols - 1), clampi(int((player.y - origin.y) / cell), 0, rows - 1))
    # key
    if not has_key and pc == key_cell and player.distance_to(_cell_center(key_cell)) < cell * 0.55:
        has_key = true
        SoundManager.play("key")
        add_floater(player, "KEY!", ACCENT)
        _update_info()
    # door
    if has_key and not door_open and pc == door_cell and player.distance_to(_cell_center(door_cell)) < cell * 0.6:
        door_open = true
        v_walls[rows - 1][cols - 1] = false
        h_walls[rows - 1][cols - 2] = false
        SoundManager.play("door")
        _c_banner("THE DOOR OPENS", 1.2)
        _c_add_score(150)
        _update_info()
    # relics
    for r in relics:
        if not bool(r["got"]) and pc == (r["cell"] as Vector2i) and player.distance_to(_cell_center(r["cell"])) < cell * 0.55:
            r["got"] = true
            _c_add_score(120, player)
            SoundManager.play("relic")
    # traps (spikes cycle up/down)
    if hurt_t <= 0.0:
        for tr in traps:
            var phase := fmod(elapsed + float(tr["phase"]), 2.4)
            if phase < 1.4 and pc == (tr["cell"] as Vector2i) and player.distance_to(_cell_center(tr["cell"])) < cell * 0.4:
                hp -= 1
                hurt_t = 1.2
                SoundManager.play("trap")
                _c_flash(0.65)
                _c_shake(5.0)
                _update_info()
                if hp <= 0:
                    _c_lose("The Maw's teeth closed on maze %d." % level)
                    queue_redraw()
                    return
                break
    # exit
    if door_open and pc == exit_cell and player.distance_to(_cell_center(exit_cell)) < cell * 0.5:
        var bonus := 0
        if elapsed <= par_time:
            bonus = 250
            _c_add_score(bonus)
        _c_win("Escaped with %d seconds to spare%s." % [int(maxf(0.0, par_time - elapsed)), " — par beaten!" if bonus > 0 else ""], "%.0fs" % elapsed)
    if int(elapsed * 2.0) != int((elapsed - delta) * 2.0):
        _update_info()
    queue_redraw()

func _cell_center(c: Vector2i) -> Vector2:
    return origin + Vector2((float(c.x) + 0.5) * cell, (float(c.y) + 0.5) * cell)

func smoke_exercise() -> Dictionary:
    # grab the key, open the door, walk to the exit cell, trigger the win path
    player = _cell_center(key_cell)
    _process(0.05)
    var got_key := has_key
    player = _cell_center(door_cell)
    _process(0.05)
    if door_open:
        player = _cell_center(exit_cell)
        _process(0.05)
    return {"ok": got_key and door_open, "key": got_key, "door": door_open, "finished": finished}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.05, 0.04, 0.03))
    # maze floor
    var floor_rect := Rect2(origin, Vector2(cell * cols, cell * rows))
    draw_rect(floor_rect, Color(0.16, 0.13, 0.10))
    # traps
    for tr in traps:
        var cp := _cell_center(tr["cell"])
        var phase := fmod(elapsed + float(tr["phase"]), 2.4)
        var up := phase < 1.4
        var col := Color(0.85, 0.85, 0.9) if up else Color(0.5, 0.5, 0.55, 0.5)
        for k in range(3):
            var bx := cp.x - cell * 0.3 + k * cell * 0.3
            draw_colored_polygon(PackedVector2Array([Vector2(bx, cp.y + cell * 0.28), Vector2(bx + cell * 0.26, cp.y + cell * 0.28), Vector2(bx + cell * 0.13, cp.y - (cell * 0.26 if up else cell * 0.05))]), col)
    # relics
    for r in relics:
        if bool(r["got"]):
            continue
        var rp := _cell_center(r["cell"])
        draw_colored_polygon(PackedVector2Array([rp + Vector2(0, -9), rp + Vector2(7, 0), rp + Vector2(0, 9), rp + Vector2(-7, 0)]), Color(1, 0.85, 0.3))
    # key
    if not has_key:
        var kp := _cell_center(key_cell)
        draw_circle(kp, 8.0, Color(1, 0.8, 0.25), false, 3.5)
        draw_line(kp + Vector2(7, 3), kp + Vector2(15, 11), Color(1, 0.8, 0.25), 3.5)
        draw_line(kp + Vector2(12, 8), kp + Vector2(16, 4), Color(1, 0.8, 0.25), 3.0)
    # door (on exit cell's left wall)
    if not door_open:
        var dp := _cell_center(door_cell) + Vector2(cell * 0.5, 0)
        draw_line(dp + Vector2(0, -cell * 0.5), dp + Vector2(0, cell * 0.5), Color(0.85, 0.6, 0.2), 7.0)
        draw_circle(dp, 4.0, Color(1, 0.85, 0.3))
    # exit portal
    var ep := _cell_center(exit_cell)
    var ec := ACCENT2 if door_open else Color(0.4, 0.45, 0.4)
    draw_circle(ep, cell * 0.34, ec, false, 3.5)
    draw_string(ThemeDB.fallback_font, ep + Vector2(0, 5), "EXIT", HORIZONTAL_ALIGNMENT_CENTER, -1, 12, ec)
    # walls
    var wc := Color(0.55, 0.44, 0.28)
    for y in range(rows + 1):
        for x in range(cols):
            if bool(h_walls[y][x]):
                var p0 := origin + Vector2(x * cell, y * cell)
                draw_line(p0, p0 + Vector2(cell, 0), wc, 3.5)
    for y in range(rows):
        for x in range(cols + 1):
            if bool(v_walls[y][x]):
                if not door_open and x == cols - 1 and y == rows - 1:
                    continue # the door is drawn instead
                var p1 := origin + Vector2(x * cell, y * cell)
                draw_line(p1, p1 + Vector2(0, cell), wc, 3.5)
    # darkness + torch light (four rects around a soft window)
    var dark := Color(0.02, 0.015, 0.01, 0.62)
    var r_out := 190.0
    draw_rect(Rect2(0, 96, VW, maxf(0.0, player.y - r_out - 96)), dark)
    draw_rect(Rect2(0, player.y + r_out, VW, VH - player.y - r_out), dark)
    draw_rect(Rect2(0, player.y - r_out, maxf(0.0, player.x - r_out), r_out * 2), dark)
    draw_rect(Rect2(player.x + r_out, player.y - r_out, VW - player.x - r_out, r_out * 2), dark)
    var mid := Color(0.02, 0.015, 0.01, 0.30)
    var r_in := 130.0
    draw_rect(Rect2(0, player.y - r_out, player.x - r_in, r_out - r_in), mid)
    draw_rect(Rect2(player.x + r_in, player.y - r_out, VW - player.x - r_in, r_out - r_in), mid)
    draw_rect(Rect2(player.x - r_in, player.y - r_out, r_in * 2, r_out - r_in), mid)
    draw_rect(Rect2(player.x - r_in, player.y + r_in, r_in * 2, r_out - r_in), mid)
    # player explorer
    var pcol := Color(0.95, 0.9, 0.8) if hurt_t <= 0.0 or int(elapsed * 12.0) % 2 == 0 else Color(1, 0.45, 0.4)
    draw_circle(player, 12.0, pcol)
    draw_circle(player, 12.0, ACCENT, false, 2.0)
    draw_circle(player + Vector2(3, -3), 5.0, Color(0.85, 0.62, 0.42))
    draw_circle(player + Vector2(10, -8), 4.0, Color(1, 0.7, 0.25, 0.9)) # torch flame
    _c_draw_fx()

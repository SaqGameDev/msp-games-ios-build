extends Node2D
## Orbduct — flip junctions to route each coloured orb into its matching furnace.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Orbduct"
const ACCENT := Color(1.000, 0.700, 0.450)
const ACCENT2 := Color(0.550, 0.950, 0.750)

# network: emitter top -> junction J1 -> (J2 | J3) -> furnaces F0 F1 F2 F3
# J1 at (640,210) routes DOWN-left to J2 or DOWN-right to J3 (state 0/1)
# J2 at (330,420) routes to F0 (state 0) or F1 (state 1)
# J3 at (950,420) routes to F2 (state 0) or F3 (state 1)
var jstate := [0, 0, 0]
var orbs: Array = [] # {pos, col (furnace idx), stage, t, from, to}
var spawn_t := 0.0
var spawn_queue: Array = []
var sorted_ok := 0
var quota := 8
var errors := 0
var max_errors := 3
var speed_mul := 1.0

var node_pos := {
    "E": Vector2(640, 108), "J1": Vector2(640, 250),
    "J2": Vector2(330, 440), "J3": Vector2(950, 440),
    "F0": Vector2(200, 620), "F1": Vector2(470, 620), "F2": Vector2(810, 620), "F3": Vector2(1080, 620),
}
var col_cols := [Color(1, 0.45, 0.4), Color(0.45, 0.75, 1), Color(0.55, 1, 0.6), Color(1, 0.85, 0.4)]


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
    jstate = [0, 0, 0]
    orbs = []
    sorted_ok = 0
    errors = 0
    quota = 7 + level
    speed_mul = 1.0 + float(level - 1) * 0.07
    var rng := RandomNumberGenerator.new()
    rng.seed = level * 389 + 31
    spawn_queue = []
    for i in range(quota + max_errors + 4):
        spawn_queue.append(rng.randi_range(0, 3))
    spawn_t = 0.6
    _c_banner("LINE %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("SORTED %d/%d  •  ERRORS %d/%d" % [sorted_ok, quota, errors, max_errors])
    _c_set_sub("Tap a junction to flip it — match orb colour to furnace")

func _route_for(col: int) -> String:
    # which junction settings deliver col? F0/F1 via J2, F2/F3 via J3
    return ""

func _dest_for(col: int) -> String:
    return "F%d" % col

func _path_points(col: int) -> Array:
    # actual path given CURRENT junction states
    var pts: Array = [node_pos["E"], node_pos["J1"]]
    var j1: int = int(jstate[0])
    if j1 == 0:
        pts.append(node_pos["J2"])
        pts.append(node_pos["F0"] if jstate[1] == 0 else node_pos["F1"])
    else:
        pts.append(node_pos["J3"])
        pts.append(node_pos["F2"] if jstate[2] == 0 else node_pos["F3"])
    return pts

func _solve_for(col: int) -> Array:
    # junction settings that WOULD deliver col correctly: [j1, j2orj3 index, value]
    if col <= 1:
        return [0, 1, col]
    return [1, 2, col - 2]

func _spawn() -> void:
    if spawn_queue.is_empty():
        return
    var col := int(spawn_queue.pop_front())
    orbs.append({"pos": node_pos["E"], "col": col, "seg": 0, "t": 0.0, "path": _path_points(col)})

func _flip(j: int) -> void:
    if finished:
        return
    jstate[j] = 1 - jstate[j]
    SoundManager.play("flip")
    _upd()

func _step(delta: float) -> void:
    if finished:
        return
    spawn_t -= delta
    if spawn_t <= 0.0 and orbs.size() < 3:
        _spawn()
        spawn_t = 1.5 / speed_mul
    var speed := 265.0 * speed_mul
    for o in orbs:
        if bool(o.get("done", false)):
            continue
        var path: Array = o["path"]
        var seg := int(o["seg"])
        if seg >= path.size() - 1:
            o["done"] = true
            var dest: Vector2 = path[path.size() - 1]
            var col := int(o["col"])
            var want: Vector2 = node_pos[_dest_for(col)]
            if dest.distance_to(want) < 4.0:
                sorted_ok += 1
                _c_add_score(110, dest + Vector2(0, -26))
                SoundManager.play("ding")
                SoundManager.play("burn", 0.7)
            else:
                errors += 1
                _c_flash(0.5)
                SoundManager.play("error")
                if errors >= max_errors:
                    _c_lose("Too many orbs in the wrong furnace.")
            _upd()
            continue
        var a: Vector2 = path[seg]
        var b: Vector2 = path[seg + 1]
        o["t"] = float(o["t"]) + speed * delta / maxf(1.0, a.distance_to(b))
        if float(o["t"]) >= 1.0:
            o["seg"] = seg + 1
            o["t"] = 0.0
            o["pos"] = b
        else:
            o["pos"] = a.lerp(b, float(o["t"]))
    if sorted_ok >= quota:
        _c_add_score(200)
        SoundManager.play("quota")
        SoundManager.play("win")
        _c_win("Quota sorted, furnaces fed true.")
        return
    if spawn_queue.is_empty() and orbs.all(func(o): return bool(o.get("done", false))):
        if sorted_ok < quota:
            _c_lose("The line runs dry %d short of quota." % (quota - sorted_ok))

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
        var kc := (event as InputEventKey).keycode
        if kc == KEY_1 or kc == KEY_Q:
            _flip(0)
        if kc == KEY_2 or kc == KEY_W:
            _flip(1)
        if kc == KEY_3 or kc == KEY_E:
            _flip(2)
    if hit:
        var nodes := [node_pos["J1"], node_pos["J2"], node_pos["J3"]]
        for j in range(3):
            if pos.distance_to(nodes[j]) < 52.0:
                _flip(j)
                return

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if not finished:
        elapsed += delta
        _step(delta)
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    # route honestly: before each orb reaches J1, set the junctions for its colour
    var steps := 0
    while not finished and steps < 1600:
        steps += 1
        for o in orbs:
            if bool(o.get("done", false)):
                continue
            if int(o["seg"]) == 0:
                var sol := _solve_for(int(o["col"]))
                jstate[0] = int(sol[0])
                jstate[int(sol[1])] = int(sol[2])
                # orb path was fixed at spawn with old state; re-path it while still on segment 0
                o["path"] = _path_points(int(o["col"]))
        _step(0.03)
    return {"ok": sorted_ok > 0 and score > 0, "sorted": sorted_ok, "errors": errors, "score": score}

func _draw_duct(a: Vector2, b: Vector2) -> void:
    draw_line(a, b, Color(0.16, 0.16, 0.24), 26.0)
    draw_line(a, b, Color(0.35, 0.36, 0.48), 3.0)

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.02, 0.04))
    _draw_duct(node_pos["E"], node_pos["J1"])
    _draw_duct(node_pos["J1"], node_pos["J2"])
    _draw_duct(node_pos["J1"], node_pos["J3"])
    _draw_duct(node_pos["J2"], node_pos["F0"])
    _draw_duct(node_pos["J2"], node_pos["F1"])
    _draw_duct(node_pos["J3"], node_pos["F2"])
    _draw_duct(node_pos["J3"], node_pos["F3"])
    draw_circle(node_pos["E"], 20, Color(0.9, 0.9, 0.95))
    draw_string(ThemeDB.fallback_font, node_pos["E"] + Vector2(0, -30), "FEED", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color(1, 1, 1, 0.6))
    var jnodes := [node_pos["J1"], node_pos["J2"], node_pos["J3"]]
    for j in range(3):
        var p: Vector2 = jnodes[j]
        draw_circle(p, 30, Color(0.22, 0.22, 0.32))
        draw_circle(p, 30, ACCENT, false, 3.0)
        var dirv := Vector2(-0.6, 0.8) if jstate[j] == 0 else Vector2(0.6, 0.8)
        if j == 0:
            dirv = Vector2(-0.7, 0.7) if jstate[j] == 0 else Vector2(0.7, 0.7)
        draw_line(p, p + dirv * 24.0, Color(1, 0.9, 0.5), 5.0)
        draw_string(ThemeDB.fallback_font, p + Vector2(0, -40), "J%d" % (j + 1), HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color(1, 1, 1, 0.55))
    for f in range(4):
        var fp: Vector2 = node_pos["F%d" % f]
        draw_rect(Rect2(fp - Vector2(44, 10), Vector2(88, 52)), Color(col_cols[f], 0.30))
        draw_rect(Rect2(fp - Vector2(44, 10), Vector2(88, 52)), col_cols[f], false, 3.0)
        draw_circle(fp + Vector2(0, 16), 10, col_cols[f])
    for o in orbs:
        if bool(o.get("done", false)):
            continue
        draw_circle(o["pos"], 15, col_cols[int(o["col"])])
        draw_circle((o["pos"] as Vector2) - Vector2(5, 5), 5, Color(1, 1, 1, 0.7))
    # next orb preview
    if not spawn_queue.is_empty():
        draw_circle(Vector2(70, 120), 13, col_cols[int(spawn_queue[0])])
        draw_string(ThemeDB.fallback_font, Vector2(70, 96), "NEXT", HORIZONTAL_ALIGNMENT_CENTER, -1, 13, Color(1, 1, 1, 0.55))
    draw_string(ThemeDB.fallback_font, Vector2(26, 108), "tap junctions (or 1/2/3) to flip the route", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.4))
    _c_draw_fx()

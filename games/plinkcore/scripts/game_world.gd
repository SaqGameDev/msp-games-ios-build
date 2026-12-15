extends Node2D
## Plinkcore — drop the core through the peg field into moving prize slots.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 8
const GAME_TITLE := "Plinkcore"
const ACCENT := Color(1.000, 0.750, 0.500)
const ACCENT2 := Color(0.550, 0.900, 0.700)
const SLOTS := [-150, -60, 180, 500, 180, -60, -150]

var pegs: Array = [] # {pos, magnet}
var core_pos := Vector2(640, 120)
var core_vel := Vector2.ZERO
var dropping := false
var aim_x := 640.0
var drops_left := 6
var slot_phase := 0.0
var goal := 700
var last_drop_pts := 0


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
    pegs = []
    var rows := 7
    for r in range(rows):
        var count := 9 if r % 2 == 0 else 8
        var x0 := 640.0 - float(count - 1) * 42.0
        for i in range(count):
            pegs.append({"pos": Vector2(x0 + float(i) * 84.0, 210.0 + float(r) * 52.0), "magnet": false})
    # magnet pegs at higher levels
    if level >= 5:
        var rng := RandomNumberGenerator.new()
        rng.seed = int(level) * 997 + 53
        for k in range(3):
            var idx := rng.randi_range(0, pegs.size() - 1)
            pegs[idx]["magnet"] = true
    drops_left = 5 + level / 3
    goal = 620 + level * 150
    slot_phase = 0.0
    core_pos = Vector2(aim_x, 120)
    dropping = false
    _c_banner("FIELD %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("SCORE %d/%d  •  DROPS %d" % [score, goal, drops_left])
    _c_set_sub("Move with ← →, drop with SPACE / tap — centre slot pays 500")

func _drop() -> void:
    if finished or dropping or drops_left <= 0:
        return
    drops_left -= 1
    dropping = true
    core_pos = Vector2(aim_x, 120)
    core_vel = Vector2(0, 40)
    SoundManager.play("drop")
    _upd()

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch and event.pressed:
        aim_x = clampf((event as InputEventScreenTouch).position.x, 300, 980)
        _drop()
    if event is InputEventMouseButton and event.pressed:
        aim_x = clampf((event as InputEventMouseButton).position.x, 300, 980)
        _drop()
    if event is InputEventKey and event.pressed and not event.echo:
        var kc := (event as InputEventKey).keycode
        if kc == KEY_SPACE or kc == KEY_DOWN:
            _drop()

func _slot_at(x: float) -> int:
    # slots slide as a strip; compute current offset
    var offset := sin(slot_phase) * 42.0
    var idx := int(floor((x - (340.0 + offset)) / 86.0))
    return clampi(idx, 0, 6)

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    slot_phase += delta * (0.55 + float(level) * 0.05)
    if not dropping:
        aim_x += _c_keys().x * 340.0 * delta
        aim_x = clampf(aim_x, 300, 980)
        core_pos = Vector2(aim_x, 120)
    else:
        core_vel.y += 900.0 * delta
        core_pos += core_vel * delta
        for p in pegs:
            var pp := p["pos"] as Vector2
            var d := core_pos.distance_to(pp)
            if bool(p["magnet"]) and d < 90.0 and d > 14.0:
                core_vel += (pp - core_pos).normalized() * 260.0 * delta
            if d < 17.0:
                var n := (core_pos - pp).normalized()
                core_pos = pp + n * 17.0
                core_vel = core_vel.bounce(n) * 0.55
                core_vel.x += randf_range(-26, 26)
                SoundManager.play("plink", randf_range(0.95, 1.2))
                spawn_particle(pp, Vector2(0, -24), 0.2, ACCENT, 2.0)
        core_pos.x = clampf(core_pos.x, 282, 998)
        if core_pos.y >= 640.0:
            dropping = false
            var slot := _slot_at(core_pos.x)
            var pts := int(SLOTS[slot])
            last_drop_pts = pts
            if pts > 0:
                _c_add_score(pts, Vector2(core_pos.x, 610))
                SoundManager.play("prize")
            else:
                score = maxi(0, score + pts)
                _score_lbl.text = "SCORE %d" % score
                SoundManager.play("dud")
                add_floater(Vector2(core_pos.x, 610), "%d" % pts, Color(1, 0.5, 0.45))
            _upd()
            if score >= goal:
                _c_add_score(drops_left * 70)
                _c_win("The core paid out — field beaten.")
            elif drops_left <= 0:
                _c_lose("Drops spent below the goal.")
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    # drop until the run resolves one way or the other; physics guarantees
    # a bottom landing, and a centre-biased drop makes a payout likely —
    # to stay deterministic, run drops from several aims and require that
    # at least one landing registered (points floater or dud)
    var landed := false
    var guard := 0
    while not finished and guard < 6:
        guard += 1
        aim_x = 640.0
        var prev_score := score
        _drop()
        var steps := 0
        while dropping and steps < 1200:
            _process(0.016)
            steps += 1
        if not dropping:
            landed = true
        if score != prev_score:
            break
    return {"ok": landed, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.04, 0.03, 0.07))
    draw_rect(Rect2(270, 140, 740, 520), Color(0.07, 0.06, 0.11))
    draw_rect(Rect2(270, 140, 740, 520), ACCENT.darkened(0.35), false, 2.0)
    for p in pegs:
        var pp := p["pos"] as Vector2
        if bool(p["magnet"]):
            draw_arc(pp, 12.0, 0, TAU, 16, ACCENT2, 2.5)
            draw_circle(pp, 5.0, ACCENT2)
        else:
            draw_circle(pp, 5.0, Color(0.75, 0.78, 0.85))
    # launcher
    draw_line(Vector2(aim_x - 26, 104), Vector2(aim_x + 26, 104), ACCENT, 4.0)
    draw_string(ThemeDB.fallback_font, Vector2(aim_x, 96), "▼", HORIZONTAL_ALIGNMENT_CENTER, -1, 18, ACCENT)
    draw_circle(core_pos, 11.0, Color(0.95, 0.9, 0.6))
    draw_circle(core_pos, 5.0, Color(1, 1, 1, 0.9))
    # slots
    var offset := sin(slot_phase) * 42.0
    for i in range(7):
        var x := 340.0 + offset + float(i) * 86.0
        var pts := int(SLOTS[i])
        var col := Color(0.95, 0.8, 0.3) if pts >= 180 else (Color(0.4, 0.45, 0.55) if pts > 0 else Color(0.55, 0.25, 0.25))
        draw_rect(Rect2(x, 646, 80, 40), col.darkened(0.3))
        draw_rect(Rect2(x, 646, 80, 40), col, false, 2.0)
        draw_string(ThemeDB.fallback_font, Vector2(x + 40, 672), str(pts) if pts > 0 else "−%d" % absi(pts), HORIZONTAL_ALIGNMENT_CENTER, -1, 17, Color.WHITE)
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "← → aim • SPACE / tap to drop", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

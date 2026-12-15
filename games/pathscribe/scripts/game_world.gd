extends Node2D
## Pathscribe — draw the road with limited ink; the orb rolls your line.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 8
const GAME_TITLE := "Pathscribe"
const ACCENT := Color(0.950, 0.900, 0.700)
const ACCENT2 := Color(0.550, 0.750, 1.000)

var phase := "draw" # draw | roll
var path: Array = []
var ink_max := 1500.0
var ink_used := 0.0
var drawing := false
var orb := Vector2(130.0, 360.0)
var start_pos := Vector2(130.0, 360.0)
var gate := Vector2(1130.0, 360.0)
var gate_base_y := 360.0
var gate_moves := false
var roll_dist := 0.0
var tries := 3
var relics: Array = []
var seg_lens: Array = []
var path_total := 0.0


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
    phase = "draw"
    path = []
    drawing = false
    tries = 3
    ink_max = maxf(1050.0, 1560.0 - float(level) * 45.0)
    ink_used = 0.0
    path_total = 0.0
    seg_lens = []
    var sy := randf_range(220.0, 500.0)
    start_pos = Vector2(130.0, sy)
    orb = start_pos
    gate_base_y = sy if level <= 2 else randf_range(170.0, 550.0)
    gate = Vector2(1130.0, gate_base_y)
    gate_moves = level >= 5
    relics = []
    for i in range(3):
        var t := 0.3 + float(i) * 0.22
        relics.append({"pos": start_pos.lerp(gate, t) + Vector2(0, randf_range(-46.0, 46.0) if level > 1 else 0.0), "taken": false})
    _c_banner("LEVEL %d" % level, 1.1)
    _upd()

func _upd() -> void:
    _c_set_info("INK %.0f%%   •   TRIES %d" % [maxf(0.0, 100.0 - ink_used / ink_max * 100.0), tries])
    _c_set_sub("Draw from the orb to the gate, then release" if phase == "draw" else "Rolling your line…")

func _path_len() -> float:
    var s := 0.0
    for i in range(1, path.size()):
        s += (path[i] as Vector2).distance_to(path[i - 1])
    return s

func _add_point(p: Vector2) -> void:
    if path.is_empty():
        if p.distance_to(orb) > 130.0:
            return
        path.append(orb)
    var last: Vector2 = path[path.size() - 1]
    if p.distance_to(last) < 13.0:
        return
    var nl := ink_used + p.distance_to(last)
    if nl > ink_max:
        return
    ink_used = nl
    path.append(p)
    if path.size() % 6 == 0:
        SoundManager.play("draw", 1.0 + randf() * 0.2)

func _begin_roll() -> void:
    if path.size() < 2:
        path = []
        ink_used = 0.0
        return
    phase = "roll"
    roll_dist = 0.0
    seg_lens = []
    path_total = 0.0
    for i in range(1, path.size()):
        var l := (path[i] as Vector2).distance_to(path[i - 1])
        seg_lens.append(l)
        path_total += l
    SoundManager.play("roll")
    _upd()

func _pos_at(d: float) -> Vector2:
    var acc := 0.0
    for i in range(seg_lens.size()):
        var l := float(seg_lens[i])
        if d <= acc + l:
            var t := 0.0 if l <= 0.01 else (d - acc) / l
            return (path[i] as Vector2).lerp(path[i + 1], t)
        acc += l
    return path[path.size() - 1]

func _fail_try(why: String) -> void:
    tries -= 1
    SoundManager.play("bump")
    _c_flash(0.5, Color(0.5, 0.6, 1.0))
    if tries <= 0:
        _c_lose(why + " Out of tries.")
        return
    phase = "draw"
    path = []
    ink_used = 0.0
    orb = start_pos
    add_floater(start_pos + Vector2(0, -40), "%d TRIES LEFT" % tries, Color(0.9, 0.9, 1.0))
    _upd()

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if phase != "draw" or finished:
        return
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        if t.pressed:
            drawing = true
            _add_point(t.position)
        elif drawing:
            drawing = false
            _begin_roll()
    if event is InputEventScreenDrag and drawing:
        _add_point((event as InputEventScreenDrag).position)
    if event is InputEventMouseButton:
        var m := event as InputEventMouseButton
        if m.button_index == MOUSE_BUTTON_LEFT:
            if m.pressed:
                drawing = true
                _add_point(m.position)
            elif drawing:
                drawing = false
                _begin_roll()
    if event is InputEventMouseMotion and drawing:
        _add_point((event as InputEventMouseMotion).position)

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    if gate_moves:
        gate.y = gate_base_y + sin(elapsed * 0.9) * 105.0
    if phase == "roll":
        roll_dist += 300.0 * delta
        orb = _pos_at(minf(roll_dist, path_total))
        for r in relics:
            if not bool(r["taken"]) and orb.distance_to(r["pos"]) < 38.0:
                r["taken"] = true
                _c_add_score(80, r["pos"])
                SoundManager.play("relic")
        if orb.distance_to(gate) < 56.0:
            var bonus := int(maxf(0.0, (ink_max - ink_used)) / 12.0)
            _c_add_score(200 + bonus, gate)
            SoundManager.play("goal")
            spawn_explosion(gate, ACCENT, 18, 220.0)
            _c_win("The orb reached the gate with ink to spare (+%d)." % bonus)
            queue_redraw()
            return
        if roll_dist >= path_total:
            _fail_try("The line ended short of the gate.")
    queue_redraw()

func smoke_exercise() -> Dictionary:
    var before := score
    path = [start_pos, Vector2(630.0, (start_pos.y + gate.y) * 0.5), gate]
    ink_used = _path_len()
    _begin_roll()
    for i in range(30):
        _process(0.25)
        if finished:
            break
    return {"ok": score > before, "phase": phase, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.045, 0.045, 0.085))
    for gx in range(80, 1240, 80):
        draw_line(Vector2(gx, 96), Vector2(gx, 672), Color(1, 1, 1, 0.045), 1.0)
    for gy in range(96, 700, 80):
        draw_line(Vector2(56, gy), Vector2(1224, gy), Color(1, 1, 1, 0.045), 1.0)
    # ink bar
    var frac := clampf(1.0 - ink_used / ink_max, 0.0, 1.0)
    draw_rect(Rect2(440, 78, 400, 10), Color(1, 1, 1, 0.12))
    draw_rect(Rect2(440, 78, 400.0 * frac, 10), ACCENT)
    # path
    if path.size() > 1:
        draw_polyline(PackedVector2Array(path), Color(0.95, 0.9, 0.7, 0.85), 5.0, true)
    for r in relics:
        if not bool(r["taken"]):
            var p: Vector2 = r["pos"]
            draw_circle(p, 11.0, Color(1.0, 0.8, 0.3))
            draw_circle(p, 5.0, Color(1.0, 0.95, 0.7))
    # gate
    draw_arc(gate, 34.0, 0, TAU, 36, ACCENT2, 4.0)
    draw_arc(gate, 24.0, elapsed * 1.4, elapsed * 1.4 + PI * 1.4, 24, ACCENT2, 3.0)
    draw_circle(gate, 7.0, ACCENT2)
    draw_string(ThemeDB.fallback_font, gate + Vector2(0, -48), "GATE", HORIZONTAL_ALIGNMENT_CENTER, -1, 15, Color(1, 1, 1, 0.55))
    # orb
    draw_circle(orb, 17.0, Color(0.95, 0.92, 0.85))
    draw_circle(orb + Vector2(-5, -5), 5.0, Color(1, 1, 1, 0.8))
    draw_arc(start_pos, 26.0, 0, TAU, 24, Color(1, 1, 1, 0.25), 2.0)
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "drag to draw • release to roll • shorter lines bank ink bonus", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

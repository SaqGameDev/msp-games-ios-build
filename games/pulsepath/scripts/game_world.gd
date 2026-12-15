extends Node2D
## Pulsepath — 4-lane rhythm tapping with hold notes and multipliers.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Pulsepath"
const ACCENT := Color(0.900, 0.450, 1.000)
const ACCENT2 := Color(0.400, 0.950, 0.850)
const LINE_Y := 592.0
const LANE_X := [440.0, 565.0, 690.0, 815.0]
const LANE_KEYS := [KEY_D, KEY_F, KEY_J, KEY_K]

var notes: Array = [] # {lane, y, hold, resolved, held_t}
var spawn_left := 0
var spawn_t := 0.0
var speed := 300.0
var combo := 0
var best_combo := 0
var target := 1600
var lane_held := [false, false, false, false]
var total_notes := 0
var resolved := 0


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
    notes = []
    total_notes = 22 + level * 4
    spawn_left = total_notes
    spawn_t = 0.8
    speed = 275.0 + float(level) * 18.0
    combo = 0
    best_combo = 0
    target = 1300 + level * 320
    resolved = 0
    lane_held = [false, false, false, false]
    _c_banner("TRACK %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("SCORE %d / %d  •  COMBO x%d" % [score, target, 1 + combo / 8])
    _c_set_sub("Tap the lane (D F J K) as notes cross the beat line")

func _spawn() -> void:
    var lane := randi_range(0, 3)
    var is_hold := level >= 4 and randf() < 0.22
    notes.append({"lane": lane, "y": -30.0, "hold": is_hold, "len": randf_range(70.0, 130.0) if is_hold else 0.0, "resolved": false, "holding": false, "held_ok": false})
    spawn_left -= 1

func _hit_lane(lane: int) -> void:
    if finished:
        return
    var best: Dictionary = {}
    var best_d := 999.0
    for n in notes:
        if bool(n["resolved"]) or int(n["lane"]) != lane:
            continue
        var d := absf(float(n["y"]) - LINE_Y)
        if d < best_d:
            best_d = d
            best = n
    if best.is_empty() or best_d > 52.0:
        combo = 0
        SoundManager.play("miss")
        _upd()
        return
    if bool(best["hold"]):
        best["holding"] = true
        return # scored when the tail passes while held (handled in _process)
    best["resolved"] = true
    resolved += 1
    combo += 1
    best_combo = maxi(best_combo, combo)
    var mult := 1 + combo / 8
    var pts := (150 if best_d < 24.0 else 90) * mult
    _c_add_score(pts, Vector2(LANE_X[lane], LINE_Y - 40))
    SoundManager.play("perfect" if best_d < 24.0 else "hit", 1.0 + float(lane) * 0.08)
    spawn_particle(Vector2(LANE_X[lane], LINE_Y), Vector2(0, -70), 0.4, ACCENT, 3.5, 150.0)
    _upd()

func _release_lane(lane: int) -> void:
    for n in notes:
        if int(n["lane"]) == lane and bool(n.get("holding", false)):
            n["holding"] = false

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch:
        var x: float = (event as InputEventScreenTouch).position.x
        var lane := clampi(int((x - 377.0) / 125.0), 0, 3)
        if event.pressed:
            lane_held[lane] = true
            _hit_lane(lane)
        else:
            lane_held[lane] = false
            _release_lane(lane)
    if event is InputEventMouseButton:
        var x: float = (event as InputEventMouseButton).position.x
        var lane := clampi(int((x - 377.0) / 125.0), 0, 3)
        if event.pressed:
            lane_held[lane] = true
            _hit_lane(lane)
        else:
            lane_held[lane] = false
            _release_lane(lane)
    if event is InputEventKey:
        var k := event as InputEventKey
        var lane := LANE_KEYS.find(k.keycode)
        if lane >= 0:
            if k.pressed and not k.echo:
                lane_held[lane] = true
                _hit_lane(lane)
            elif not k.pressed:
                lane_held[lane] = false
                _release_lane(lane)

func _end_check() -> void:
    if resolved >= total_notes and notes.is_empty():
        if score >= target:
            _c_add_score(200)
            _c_win("Track cleared — best combo x%d." % (1 + best_combo / 8))
        else:
            _c_lose("The track ended below the target score.")

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    if spawn_left > 0:
        spawn_t -= delta
        if spawn_t <= 0.0:
            spawn_t = randf_range(0.42, 0.7) * clampf(300.0 / speed, 0.65, 1.05)
            _spawn()
    for i in range(notes.size() - 1, -1, -1):
        var n: Dictionary = notes[i]
        n["y"] = float(n["y"]) + speed * delta
        if bool(n["hold"]) and bool(n.get("holding", false)) and not bool(n["resolved"]):
            if float(n["y"]) >= LINE_Y:
                n["resolved"] = true
                resolved += 1
                combo += 1
                best_combo = maxi(best_combo, combo)
                var mult := 1 + combo / 8
                _c_add_score(190 * mult, Vector2(LANE_X[int(n["lane"])], LINE_Y - 40))
                SoundManager.play("hold")
                _upd()
        if not bool(n["resolved"]) and float(n["y"]) - (float(n["len"])) > LINE_Y + 58.0:
            n["resolved"] = true
            resolved += 1
            combo = 0
            SoundManager.play("miss")
            notes.remove_at(i)
            _upd()
            continue
        if float(n["y"]) > VH + 160.0:
            notes.remove_at(i)
            continue
        notes[i] = n
    _end_check()
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    var before := score
    notes.append({"lane": 1, "y": LINE_Y, "hold": false, "len": 0.0, "resolved": false, "holding": false, "held_ok": false})
    total_notes += 1
    spawn_left = 0
    _hit_lane(1)
    return {"ok": score > before and combo >= 1, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.03, 0.02, 0.07))
    for l in range(4):
        var x: float = LANE_X[l]
        draw_rect(Rect2(x - 52, 84, 104, VH - 84), Color(0.10, 0.08, 0.18) if l % 2 == 0 else Color(0.08, 0.06, 0.14))
        draw_circle(Vector2(x, LINE_Y), 34.0, Color(ACCENT, 0.25) if not lane_held[l] else Color(ACCENT2, 0.55))
        draw_arc(Vector2(x, LINE_Y), 34.0, 0, TAU, 28, ACCENT if not lane_held[l] else ACCENT2, 3.0)
        draw_string(ThemeDB.fallback_font, Vector2(x, LINE_Y + 62), ["D", "F", "J", "K"][l], HORIZONTAL_ALIGNMENT_CENTER, -1, 20, Color(1, 1, 1, 0.55))
    draw_line(Vector2(360, LINE_Y), Vector2(900, LINE_Y), Color(1, 1, 1, 0.35), 2.0)
    for n in notes:
        if bool(n["resolved"]):
            continue
        var x: float = LANE_X[int(n["lane"])]
        var y := float(n["y"])
        if bool(n["hold"]):
            draw_rect(Rect2(x - 15, y - float(n["len"]), 30, float(n["len"])), Color(ACCENT2, 0.65))
        draw_circle(Vector2(x, y), 21.0, ACCENT2 if bool(n["hold"]) else ACCENT)
        draw_circle(Vector2(x, y), 9.0, Color(1, 1, 1, 0.85))
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "D F J K or tap lanes • hold the long notes", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

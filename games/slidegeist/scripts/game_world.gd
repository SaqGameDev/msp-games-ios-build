extends Node2D
## Slidegeist — top-down drift racing. Checkpoint ring tracks, 2 laps,
## drift builds boost, medals by target time.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 6
const GAME_TITLE := "Slidegeist"
const ACCENT := Color(0.620, 0.980, 1.000)
const ACCENT2 := Color(1.000, 0.300, 0.430)
const TRACK_W := 105.0
const LAPS := 2
const TRACKS := {
    1: {"pts": [Vector2(220, 380), Vector2(420, 190), Vector2(760, 160), Vector2(1020, 300), Vector2(980, 520), Vector2(640, 580), Vector2(330, 560)], "gold": 52.0, "silver": 62.0, "bronze": 78.0},
    2: {"pts": [Vector2(190, 200), Vector2(560, 170), Vector2(880, 260), Vector2(1080, 480), Vector2(760, 590), Vector2(430, 460), Vector2(180, 520), Vector2(300, 330)], "gold": 58.0, "silver": 70.0, "bronze": 88.0},
    3: {"pts": [Vector2(640, 130), Vector2(1010, 220), Vector2(1050, 470), Vector2(760, 600), Vector2(420, 560), Vector2(210, 380), Vector2(330, 180)], "gold": 55.0, "silver": 66.0, "bronze": 82.0},
    4: {"pts": [Vector2(240, 480), Vector2(240, 200), Vector2(520, 300), Vector2(790, 160), Vector2(1060, 330), Vector2(830, 570), Vector2(520, 450)], "gold": 50.0, "silver": 60.0, "bronze": 75.0},
    5: {"pts": [Vector2(150, 350), Vector2(420, 150), Vector2(760, 260), Vector2(1000, 140), Vector2(1120, 420), Vector2(880, 600), Vector2(560, 500), Vector2(300, 610)], "gold": 60.0, "silver": 72.0, "bronze": 90.0},
    6: {"pts": [Vector2(640, 350), Vector2(880, 170), Vector2(1120, 330), Vector2(950, 580), Vector2(620, 490), Vector2(350, 600), Vector2(150, 400), Vector2(330, 160), Vector2(600, 210)], "gold": 64.0, "silver": 76.0, "bronze": 95.0},
}

var pts: Array = []
var car := Vector2(220, 380)
var angle: float = 0.0
var vel := Vector2.ZERO
var next_cp: int = 1
var lap: int = 1
var race_t: float = 0.0
var countdown: float = 2.2
var boost: float = 0.0
var drifting: bool = false
var finished_lap_times: Array = []
var touch_steer: float = 0.0
var touch_gas: bool = false
var touch_drift: bool = false
var smoke_trail: Array = []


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
    var cfg: Dictionary = TRACKS[level]
    pts = (cfg["pts"] as Array).duplicate()
    car = pts[0]
    var to_next: Vector2 = pts[1] - pts[0]
    angle = to_next.angle()
    vel = Vector2.ZERO
    next_cp = 1
    lap = 1
    race_t = 0.0
    countdown = 2.2
    boost = 0.0
    drifting = false
    finished_lap_times = []
    smoke_trail = []
    _c_banner("TRACK %d" % level, 1.2)
    _update_info()

func _update_info() -> void:
    var cfg: Dictionary = TRACKS[level]
    _c_set_info("LAP %d/%d   CP %d/%d   %.1fs" % [lap, LAPS, next_cp, pts.size(), race_t])
    _c_set_sub("Gold %.0fs • Silver %.0fs • Bronze %.0fs" % [float(cfg["gold"]), float(cfg["silver"]), float(cfg["bronze"])])

func _dist_to_track(p: Vector2) -> float:
    var best := 1e9
    for i in range(pts.size()):
        var a: Vector2 = pts[i]
        var b: Vector2 = pts[(i + 1) % pts.size()]
        var ab := b - a
        var t := 0.0
        if ab.length() > 0.0:
            t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
        var d := (a + ab * t).distance_to(p)
        best = minf(best, d)
    return best

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        var x := t.position.x
        if t.pressed:
            if x < 200.0:
                touch_steer = -1.0
            elif x < 400.0:
                touch_steer = 1.0
            elif x > 1080.0:
                touch_drift = true
            elif x > 880.0:
                touch_gas = true
        else:
            if x < 400.0:
                touch_steer = 0.0
            if x > 1080.0:
                touch_drift = false
            elif x > 880.0:
                touch_gas = false

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    if countdown > 0.0:
        countdown -= delta
        if countdown <= 0.0:
            _c_banner("GO!", 0.7)
            SoundManager.play("count", 1.3)
        queue_redraw()
        return
    elapsed += delta
    race_t += delta
    # steering & throttle
    var steer := 0.0
    if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
        steer -= 1.0
    if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
        steer += 1.0
    if touch_steer != 0.0:
        steer = touch_steer
    var gas := 0.0
    if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W) or touch_gas:
        gas = 1.0
    if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
        gas = -0.55
    drifting = Input.is_physical_key_pressed(KEY_SPACE) or touch_drift
    var fwd := Vector2(cos(angle), sin(angle))
    var speed_fwd := vel.dot(fwd)
    angle += steer * (1.9 if not drifting else 2.7) * delta * clampf(speed_fwd / 130.0, -1.0, 1.0)
    fwd = Vector2(cos(angle), sin(angle))
    var accel := 300.0
    if boost > 0.0 and gas > 0.0:
        accel = 560.0
        boost = maxf(0.0, boost - delta * 0.55)
        if int(elapsed * 14.0) % 2 == 0:
            spawn_particle(car - fwd * 20.0, -fwd * 60.0, 0.3, ACCENT2, 4.0)
    vel += fwd * gas * accel * delta
    # grip: kill lateral velocity (less when drifting)
    var right := Vector2(-fwd.y, fwd.x)
    var lat := vel.dot(right)
    var grip := 7.5 if not drifting else 1.6
    vel -= right * lat * minf(1.0, grip * delta)
    # drag + off-track slowdown
    var on_track := _dist_to_track(car) < TRACK_W * 0.62
    var drag := 0.45 if on_track else 1.6
    vel -= vel * drag * delta
    if vel.length() > 430.0:
        vel = vel.normalized() * 430.0
    # drifting builds boost + smoke
    if drifting and absf(lat) > 55.0 and speed_fwd > 90.0:
        boost = minf(1.0, boost + delta * 0.5)
        if int(elapsed * 20.0) % 2 == 0:
            spawn_particle(car + right * 10.0, Vector2.ZERO, 0.5, Color(0.9, 0.9, 0.95, 0.6), 5.0, 0.0)
            SoundManager.play("drift", 1.4)
    car += vel * delta
    car.x = clampf(car.x, 26.0, VW - 26.0)
    car.y = clampf(car.y, 70.0, VH - 20.0)
    # checkpoint
    var target: Vector2 = pts[next_cp]
    if car.distance_to(target) < 62.0:
        SoundManager.play("checkpoint")
        _c_add_score(120, target)
        spawn_explosion(target, ACCENT, 8, 120.0)
        next_cp += 1
        if next_cp >= pts.size():
            next_cp = 0
            finished_lap_times.append(race_t)
            lap += 1
            if lap > LAPS:
                _finish_race()
                queue_redraw()
                return
            _c_banner("FINAL LAP!", 1.2)
    if int(elapsed * 4.0) != int((elapsed - delta) * 4.0):
        _update_info()
    queue_redraw()

func _finish_race() -> void:
    var cfg: Dictionary = TRACKS[level]
    var medal := "FINISH"
    var bonus := 300
    if race_t <= float(cfg["gold"]):
        medal = "🏆 GOLD"
        bonus = 1500
    elif race_t <= float(cfg["silver"]):
        medal = "🥈 SILVER"
        bonus = 900
    elif race_t <= float(cfg["bronze"]):
        medal = "🥉 BRONZE"
        bonus = 500
    _c_add_score(bonus)
    _c_win("%s — total time %.1fs over %d laps." % [medal, race_t, LAPS], "%.1fs %s" % [race_t, medal])

func smoke_exercise() -> Dictionary:
    countdown = 0.0
    var before := score
    # drive straight at the next checkpoint by placing the car near it
    var target: Vector2 = pts[next_cp]
    car = target - Vector2(30, 0)
    vel = Vector2(220, 0)
    angle = 0.0
    _process(0.4)
    return {"ok": score > before, "cp": next_cp, "race_t": race_t}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.05, 0.08, 0.05))
    # ectoplasm grass patches
    for i in range(12):
        var gx := float((i * 173) % 1150) + 50.0
        var gy := 120.0 + float((i * 97) % 540)
        draw_circle(Vector2(gx, gy), 26.0, Color(0.35, 0.9, 0.75, 0.10))
    # track ribbon
    var ring := PackedVector2Array()
    for p in pts:
        ring.append(p)
    ring.append(pts[0])
    draw_polyline(ring, Color(0.16, 0.17, 0.22), TRACK_W)
    draw_polyline(ring, Color(0.85, 0.9, 0.95, 0.5), 3.0)
    draw_polyline(ring, ACCENT, 2.0)
    # checkpoints
    for i in range(pts.size()):
        var cp: Vector2 = pts[i]
        var is_next := i == next_cp
        var col := ACCENT2 if is_next else Color(1, 1, 1, 0.35)
        draw_circle(cp, 20.0 if is_next else 13.0, col, false, 3.5)
        draw_string(ThemeDB.fallback_font, cp + Vector2(0, 6), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, -1, 16, col)
    # start line
    var s0: Vector2 = pts[0]
    for k in range(6):
        var c := Color.WHITE if k % 2 == 0 else Color(0.1, 0.1, 0.12)
        draw_rect(Rect2(s0.x - 30 + k * 10, s0.y - 4, 10, 8), c)
    # boost meter
    var br := Rect2(500, 688, 280, 12)
    draw_rect(br, Color(0, 0, 0, 0.55))
    draw_rect(Rect2(br.position, Vector2(br.size.x * boost, br.size.y)), ACCENT2)
    draw_string(ThemeDB.fallback_font, br.position + Vector2(0, -6), "BOOST", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.6))
    # car (ghost racer)
    var fwd := Vector2(cos(angle), sin(angle))
    var rgt := Vector2(-fwd.y, fwd.x)
    var body := PackedVector2Array([
        car + fwd * 24.0 + rgt * 10.0, car + fwd * 24.0 - rgt * 10.0,
        car - fwd * 20.0 - rgt * 11.0, car - fwd * 20.0 + rgt * 11.0])
    draw_colored_polygon(body, Color(0.9, 0.97, 1.0, 0.92))
    draw_colored_polygon(PackedVector2Array([car + fwd * 8.0 + rgt * 6.0, car + fwd * 8.0 - rgt * 6.0, car - fwd * 4.0 - rgt * 6.0, car - fwd * 4.0 + rgt * 6.0]), ACCENT)
    draw_circle(car - fwd * 16.0 + rgt * 9.0, 4.5, Color(0.12, 0.12, 0.16))
    draw_circle(car - fwd * 16.0 - rgt * 9.0, 4.5, Color(0.12, 0.12, 0.16))
    draw_circle(car + fwd * 16.0 + rgt * 9.0, 4.5, Color(0.12, 0.12, 0.16))
    draw_circle(car + fwd * 16.0 - rgt * 9.0, 4.5, Color(0.12, 0.12, 0.16))
    if countdown > 0.0:
        draw_string(ThemeDB.fallback_font, Vector2(640, 330), str(ceili(countdown)), HORIZONTAL_ALIGNMENT_CENTER, -1, 90, Color(1, 0.85, 0.3))
    # touch hints
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "◀ ▶ steer   ▲ gas", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    draw_string(ThemeDB.fallback_font, Vector2(VW - 26, VH - 12), "BOOST ▶▶   DRIFT ◉", HORIZONTAL_ALIGNMENT_RIGHT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

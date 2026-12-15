extends Node2D
## Bumprix — pinball: flippers, bumpers, rollover lanes, skill ramp, magnet save.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 8
const GAME_TITLE := "Bumprix"
const ACCENT := Color(1.000, 0.450, 0.750)
const ACCENT2 := Color(0.450, 0.850, 1.000)
const WALL_L := 400.0
const WALL_R := 880.0
const WALL_T := 90.0
const FLOOR_Y := 700.0

var ball_pos := Vector2(640, 500)
var ball_vel := Vector2.ZERO
var ball_live := false
var balls_left := 3
var target := 1000
var bumpers: Array = []
var lanes: Array = []
var lanes_lit := 0
var ramp_open := false
var magnet_left := 1
var flip_l_t := 0.0
var flip_r_t := 0.0
var ramp_scored := false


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
    balls_left = 3
    magnet_left = 1
    target = 800 + level * 400
    lanes_lit = 0
    ramp_open = false
    ramp_scored = false
    bumpers = []
    var nb := mini(3 + level / 2, 6)
    var spots := [Vector2(500, 300), Vector2(640, 240), Vector2(780, 300), Vector2(570, 400), Vector2(710, 400), Vector2(640, 470)]
    for i in range(nb):
        bumpers.append(spots[i])
    lanes = [Vector2(520, 150), Vector2(640, 150), Vector2(760, 150)]
    _serve()
    _c_banner("TABLE %d" % level, 1.2)
    _upd()

func _serve() -> void:
    ball_pos = Vector2(640, 560)
    ball_vel = Vector2.ZERO
    ball_live = false
    ramp_scored = false

func _launch() -> void:
    if ball_live or finished:
        return
    ball_live = true
    ball_vel = Vector2(randf_range(-60.0, 60.0), -980.0)
    SoundManager.play("plunge")

func _upd() -> void:
    _c_set_info("BALLS %d  •  TARGET %d" % [balls_left, target])
    _c_set_sub("LANES %d/3%s" % [lanes_lit, "  •  RAMP OPEN!" if ramp_open else ""])

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    var pressed := false
    var pos := Vector2.ZERO
    if event is InputEventScreenTouch and event.pressed:
        pos = (event as InputEventScreenTouch).position
        pressed = true
    if event is InputEventMouseButton and event.pressed:
        pos = (event as InputEventMouseButton).position
        pressed = true
    if event is InputEventKey and event.pressed and not event.echo:
        var kc := (event as InputEventKey).keycode
        if kc == KEY_SPACE or kc == KEY_ENTER:
            _launch()
        if kc == KEY_A or kc == KEY_LEFT:
            flip_l_t = 0.2
        if kc == KEY_D or kc == KEY_RIGHT:
            flip_r_t = 0.2
    if pressed:
        if not ball_live:
            _launch()
        elif pos.x < 640.0:
            flip_l_t = 0.2
        else:
            flip_r_t = 0.2

func _seg_closest(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
    var ab := b - a
    var t := 0.0
    if ab.length() > 0.01:
        t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
    return a + ab * t

func _flipper(active: bool, left_side: bool) -> Array:
    var pivot := Vector2(566, 648) if left_side else Vector2(714, 648)
    var base_ang := 0.55 if left_side else PI - 0.55
    var act_ang := -0.55 if left_side else PI + 0.55
    var ang := act_ang if active else base_ang
    return [pivot, pivot + Vector2(cos(ang), sin(ang)) * 82.0]

func _step_ball(delta: float) -> void:
    if not ball_live or finished:
        return
    ball_vel.y += 950.0 * delta
    ball_vel = ball_vel.limit_length(1150.0)
    ball_pos += ball_vel * delta
    var r := 11.0
    if ball_pos.x < WALL_L + r:
        ball_pos.x = WALL_L + r
        ball_vel.x = absf(ball_vel.x) * 0.92
        SoundManager.play("flip", 0.8)
    if ball_pos.x > WALL_R - r:
        ball_pos.x = WALL_R - r
        ball_vel.x = -absf(ball_vel.x) * 0.92
    if ball_pos.y < WALL_T + r:
        ball_pos.y = WALL_T + r
        ball_vel.y = absf(ball_vel.y) * 0.92
    for b in bumpers:
        var bp: Vector2 = b
        var d := ball_pos - bp
        if d.length() < r + 27.0:
            var n := d.normalized()
            ball_pos = bp + n * (r + 27.5)
            ball_vel = n * 640.0
            _c_add_score(50, bp)
            SoundManager.play("bumper")
            spawn_particle(bp, Vector2(0, -40), 0.35, ACCENT, 3.5, 120.0)
            _check_target()
    for i in range(lanes.size()):
        var lp: Vector2 = lanes[i]
        if ball_pos.distance_to(lp) < r + 17.0 and ball_vel.y > 0.0:
            if not bool(lanes[i].x == -999.0):
                pass
            if not _lane_done(i):
                _set_lane(i)
    # flippers
    for side in range(2):
        var active := flip_l_t > 0.0 if side == 0 else flip_r_t > 0.0
        var seg := _flipper(active, side == 0)
        var cp := _seg_closest(ball_pos, seg[0], seg[1])
        var d2 := ball_pos - cp
        if d2.length() < r + 7.0:
            var n2 := d2.normalized()
            if n2 == Vector2.ZERO:
                n2 = Vector2.UP
            ball_pos = cp + n2 * (r + 7.5)
            var vn := ball_vel.dot(n2)
            if vn < 0.0:
                ball_vel -= n2 * (1.75 * vn)
            if active:
                ball_vel += Vector2(0, -430.0) + n2 * 160.0
                SoundManager.play("flip")
            ball_vel.x += (cp.x - 640.0) * 0.35
    # skill ramp zone (right lane, mid height)
    if ramp_open and not ramp_scored and ball_pos.x > WALL_R - 26.0 and ball_pos.y > 300.0 and ball_pos.y < 390.0:
        ramp_scored = true
        _c_add_score(500, ball_pos)
        SoundManager.play("ramp")
        _check_target()
    if ball_pos.y > FLOOR_Y:
        _drain()

func _lane_done(i: int) -> bool:
    return lanes_lit > i and _lit[i]

var _lit: Array = [false, false, false]

func _set_lane(i: int) -> void:
    _lit[i] = true
    lanes_lit += 1
    _c_add_score(100, lanes[i])
    SoundManager.play("lane")
    if lanes_lit >= 3:
        ramp_open = true
    _upd()

func _check_target() -> void:
    if score >= target and not finished:
        SoundManager.play("win")
        _c_win("Target smashed with %d balls to spare." % balls_left)

func _drain() -> void:
    if magnet_left > 0:
        magnet_left -= 1
        ball_pos = Vector2(640, 320)
        ball_vel = Vector2(0, -500)
        add_floater(Vector2(640, 300), "MAGNET SAVE!", ACCENT2)
        SoundManager.play("ramp", 0.8)
        return
    balls_left -= 1
    SoundManager.play("drain")
    _c_flash(0.5)
    if balls_left <= 0:
        _c_lose("The last ball drains %d points short." % (target - score))
    else:
        _serve()
    _upd()

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if flip_l_t > 0.0:
        flip_l_t -= delta
    if flip_r_t > 0.0:
        flip_r_t -= delta
    if not finished:
        elapsed += delta
        _step_ball(delta)
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _lit = [false, false, false]
    _start_level()
    _launch()
    # drop the ball straight onto the first bumper and step the real physics
    ball_pos = (bumpers[0] as Vector2) + Vector2(0, -52)
    ball_vel = Vector2(0, 420)
    ball_live = true
    for i in range(40):
        _step_ball(0.016)
    return {"ok": score > 0, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.02, 0.05))
    draw_rect(Rect2(WALL_L - 14, WALL_T - 14, WALL_R - WALL_L + 28, FLOOR_Y - WALL_T + 14), Color(0.10, 0.07, 0.20), false, 5.0)
    draw_rect(Rect2(WALL_L, WALL_T, WALL_R - WALL_L, FLOOR_Y - WALL_T), Color(0.05, 0.04, 0.12))
    if ramp_open:
        draw_rect(Rect2(WALL_R - 22, 300, 22, 90), ACCENT2)
        draw_string(ThemeDB.fallback_font, Vector2(WALL_R - 66, 290), "RAMP", HORIZONTAL_ALIGNMENT_CENTER, -1, 15, ACCENT2)
    for i in range(lanes.size()):
        var lp: Vector2 = lanes[i]
        var c: Color = ACCENT if _lit[i] else Color(0.35, 0.35, 0.45)
        draw_circle(lp, 17, c)
        draw_circle(lp, 17, Color.WHITE, false, 2.0)
    for b in bumpers:
        var bp: Vector2 = b
        draw_circle(bp, 27, ACCENT2)
        draw_circle(bp, 19, Color(1, 1, 1, 0.85))
        draw_circle(bp, 10, ACCENT)
    for side in range(2):
        var active := flip_l_t > 0.0 if side == 0 else flip_r_t > 0.0
        var seg := _flipper(active, side == 0)
        draw_line(seg[0], seg[1], Color(1, 0.9, 0.4), 13.0)
        draw_circle(seg[0], 8, Color(1, 0.9, 0.4))
    if ball_live or balls_left > 0:
        draw_circle(ball_pos, 11, Color(0.95, 0.97, 1.0))
        draw_circle(ball_pos + Vector2(-3, -3), 4, Color(0.6, 0.7, 0.9))
    if not ball_live and not finished:
        draw_string(ThemeDB.fallback_font, Vector2(640, 470), "TAP OR SPACE TO PLUNGE", HORIZONTAL_ALIGNMENT_CENTER, -1, 22, Color(1, 1, 1, 0.75))
    draw_string(ThemeDB.fallback_font, Vector2(26, 108), "tap left/right half to flip — A/D work too", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.4))
    _c_draw_fx()

extends Node2D
## Circlash — paddle rides the ring; smash the rotating brick core.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Circlash"
const ACCENT := Color(0.750, 0.600, 1.000)
const ACCENT2 := Color(1.000, 0.550, 0.350)
const CENTER := Vector2(640.0, 372.0)
const RING_R := 296.0
const PADDLE_HALF := 0.34

var paddle_ang := -PI * 0.5
var ball := Vector2(640.0, 200.0)
var vel := Vector2(210.0, 250.0)
var ball_speed := 400.0
var bricks: Array = []
var core_ang := 0.0
var rot_speed := 0.12
var lives := 3
var stuck := true
var brick_cols := [Color(0.98, 0.45, 0.45), Color(0.5, 0.8, 1.0), Color(0.6, 0.95, 0.55), Color(1.0, 0.8, 0.35), Color(0.8, 0.6, 1.0)]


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
    lives = 3
    core_ang = 0.0
    rot_speed = 0.08 + float(level) * 0.022
    ball_speed = 380.0 + float(level) * 16.0
    bricks = []
    var rings := [56.0, 102.0, 148.0]
    var counts := [6, 10, 14]
    for ri in range(3):
        if level <= 2 and ri == 2:
            continue
        for i in range(counts[ri]):
            if level <= 4 and ri == 2 and i % 2 == 1:
                continue
            bricks.append({"ang": float(i) / float(counts[ri]) * TAU + float(ri) * 0.22, "rad": rings[ri], "hp": 1 if ri < 2 else 2, "col": ri})
    paddle_ang = -PI * 0.5
    _reset_ball()
    _c_banner("CORE %d" % level, 1.1)
    _upd()

func _reset_ball() -> void:
    stuck = true
    ball = CENTER + Vector2(cos(paddle_ang), sin(paddle_ang)) * (RING_R - 26.0)

func _launch() -> void:
    if stuck and not finished:
        stuck = false
        var dir := (CENTER - ball).normalized().rotated(randf_range(-0.35, 0.35))
        vel = dir * ball_speed
        SoundManager.play("paddle", 1.15)

func _upd() -> void:
    var left := 0
    for b in bricks:
        if int(b["hp"]) > 0:
            left += 1
    _c_set_info("BRICKS %d   •   LIVES %d" % [left, lives])
    _c_set_sub("Move along the ring — tap / SPACE to launch")

func _brick_pos(b: Dictionary) -> Vector2:
    return CENTER + Vector2(cos(float(b["ang"]) + core_ang), sin(float(b["ang"]) + core_ang)) * float(b["rad"])

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventMouseMotion:
        var p := (event as InputEventMouseMotion).position
        if p.distance_to(CENTER) > 60.0:
            paddle_ang = (p - CENTER).angle()
    if event is InputEventScreenDrag:
        var p2 := (event as InputEventScreenDrag).position
        if p2.distance_to(CENTER) > 60.0:
            paddle_ang = (p2 - CENTER).angle()
    if event is InputEventMouseButton and event.pressed:
        _launch()
    if event is InputEventScreenTouch and event.pressed:
        _launch()
    if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_SPACE:
        _launch()

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    core_ang += rot_speed * delta
    var kv := _c_keys()
    if kv.x != 0.0:
        paddle_ang += kv.x * 2.6 * delta
    if stuck:
        ball = CENTER + Vector2(cos(paddle_ang), sin(paddle_ang)) * (RING_R - 26.0)
        queue_redraw()
        return
    var steps := 3
    var sdt := delta / float(steps)
    for s in range(steps):
        ball += vel * sdt
        var d := ball.distance_to(CENTER)
        # bricks
        for b in bricks:
            if int(b["hp"]) <= 0:
                continue
            var bp := _brick_pos(b)
            if ball.distance_to(bp) < 31.0:
                b["hp"] = int(b["hp"]) - 1
                var n := (ball - bp).normalized()
                if n == Vector2.ZERO:
                    n = (ball - CENTER).normalized()
                vel = vel.bounce(n).normalized() * ball_speed
                ball = bp + n * 32.0
                if int(b["hp"]) <= 0:
                    _c_add_score(60, bp)
                    SoundManager.play("brick")
                    spawn_explosion(bp, brick_cols[int(b["col"])], 8, 140.0)
                else:
                    SoundManager.play("brick", 0.8)
                _upd()
                break
        # centre hub bounce
        d = ball.distance_to(CENTER)
        if d < 30.0:
            var n2 := (ball - CENTER).normalized()
            vel = vel.bounce(n2).normalized() * ball_speed
            ball = CENTER + n2 * 31.0
        # ring / paddle
        d = ball.distance_to(CENTER)
        if d >= RING_R - 8.0:
            var bang := (ball - CENTER).angle()
            var diff := absf(wrapf(bang - paddle_ang, -PI, PI))
            if diff <= PADDLE_HALF:
                var n3 := -(ball - CENTER).normalized()
                vel = vel.bounce(n3).normalized() * ball_speed
                # english: nudge by offset from paddle centre
                vel = vel.rotated(wrapf(bang - paddle_ang, -PI, PI) * 0.35).normalized() * ball_speed
                ball = CENTER + (ball - CENTER).normalized() * (RING_R - 10.0)
                SoundManager.play("paddle")
            elif d > RING_R + 26.0:
                lives -= 1
                SoundManager.play("hurt")
                _c_flash()
                _upd()
                if lives <= 0:
                    _c_lose("The ball escaped the ring for the last time.")
                    queue_redraw()
                    return
                _reset_ball()
                break
    var any_left := false
    for b in bricks:
        if int(b["hp"]) > 0:
            any_left = true
            break
    if not any_left:
        _c_add_score(300)
        _c_win("The core is shattered — every brick broken.")
    queue_redraw()

func smoke_exercise() -> Dictionary:
    var before := score
    stuck = false
    # aim straight at the first live brick
    for b in bricks:
        if int(b["hp"]) > 0:
            var bp := _brick_pos(b)
            ball = bp + Vector2(36.0, 0.0)
            vel = Vector2(-ball_speed, 0.0)
            break
    for i in range(6):
        _process(0.03)
        if score > before:
            break
    return {"ok": score > before, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.03, 0.03, 0.09))
    draw_arc(CENTER, RING_R, 0, TAU, 72, Color(0.6, 0.55, 0.95, 0.5), 3.0)
    draw_arc(CENTER, RING_R - 16.0, 0, TAU, 72, Color(1, 1, 1, 0.08), 1.5)
    # paddle arc
    draw_arc(CENTER, RING_R, paddle_ang - PADDLE_HALF, paddle_ang + PADDLE_HALF, 24, ACCENT, 10.0)
    # core hub
    draw_circle(CENTER, 26.0, Color(0.16, 0.13, 0.28))
    draw_arc(CENTER, 26.0, 0, TAU, 28, ACCENT2, 2.5)
    draw_circle(CENTER, 7.0, ACCENT2)
    # bricks
    for b in bricks:
        if int(b["hp"]) <= 0:
            continue
        var bp := _brick_pos(b)
        var col: Color = brick_cols[int(b["col"])]
        if int(b["hp"]) == 1 and float(b["rad"]) > 140.0:
            col = col.darkened(0.25)
        var tang := bp + Vector2(cos(float(b["ang"]) + core_ang + PI * 0.5), sin(float(b["ang"]) + core_ang + PI * 0.5)) * 21.0
        var tang2 := bp - Vector2(cos(float(b["ang"]) + core_ang + PI * 0.5), sin(float(b["ang"]) + core_ang + PI * 0.5)) * 21.0
        draw_line(tang2, tang, col, 17.0)
        draw_line(tang2, tang, Color(1, 1, 1, 0.25), 2.0)
    # ball
    draw_circle(ball, 9.0, Color(1, 0.95, 0.9))
    draw_circle(ball, 4.0, Color(1, 1, 1))
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "mouse / drag / ← → ride the ring • tap to launch", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

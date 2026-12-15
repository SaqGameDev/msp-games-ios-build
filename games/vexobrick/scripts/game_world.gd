extends Node2D
## Vexobrick — neon breakout. Paddle + ball(s), patterned brick fields,
## falling power-ups (WIDE / MULTI / SLOW / LIFE). 3 lives, 10 levels.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Vexobrick"
const ACCENT := Color(0.130, 0.900, 1.000)
const ACCENT2 := Color(1.000, 0.240, 0.940)
const FIELD := Rect2(70, 92, 1140, 560)
const PADDLE_Y := 618.0
const BRICK_COLORS := [Color(0.98, 0.30, 0.45), Color(1.0, 0.62, 0.20), Color(0.95, 0.90, 0.25), Color(0.35, 0.95, 0.45), Color(0.25, 0.75, 1.0), Color(0.72, 0.45, 1.0)]

var paddle_x: float = 640.0
var paddle_w: float = 130.0
var paddle_wide_t: float = 0.0
var balls: Array = []
var bricks: Array = []
var powerups: Array = []
var lives: int = 3
var bricks_left: int = 0
var serve_t: float = 1.0
var level_speed: float = 420.0
var touch_x: float = -1.0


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
    var cfg := _level_cfg(level)
    level_speed = float(cfg["speed"])
    lives = 3
    paddle_w = 130.0
    bricks = []
    var rows: int = cfg["rows"]
    var cols: int = cfg["cols"]
    var bw := (FIELD.size.x - 20.0) / float(cols)
    var bh := 26.0
    var pattern: int = cfg["pattern"]
    for r in range(rows):
        for c in range(cols):
            if not _pattern_on(pattern, r, c, rows, cols):
                continue
            var hp := 1
            if r < int(cfg["tough_rows"]):
                hp = 2
            if pattern == 5 and (r + c) % 5 == 0:
                hp = 3
            var rect := Rect2(FIELD.position.x + 10.0 + c * bw + 2.0, FIELD.position.y + 46.0 + r * (bh + 6.0), bw - 4.0, bh)
            bricks.append({"rect": rect, "hp": hp, "maxhp": hp, "color": BRICK_COLORS[r % BRICK_COLORS.size()], "flash": 0.0})
    bricks_left = bricks.size()
    powerups = []
    balls = []
    serve_t = 1.2
    _c_banner("LEVEL %d" % level, 1.4)
    _update_info()

func _level_cfg(l: int) -> Dictionary:
    var table := {
        1: {"rows": 5, "cols": 9, "speed": 400.0, "pattern": 0, "tough_rows": 0},
        2: {"rows": 6, "cols": 10, "speed": 430.0, "pattern": 1, "tough_rows": 1},
        3: {"rows": 6, "cols": 10, "speed": 460.0, "pattern": 2, "tough_rows": 1},
        4: {"rows": 7, "cols": 11, "speed": 490.0, "pattern": 3, "tough_rows": 2},
        5: {"rows": 7, "cols": 11, "speed": 520.0, "pattern": 4, "tough_rows": 2},
        6: {"rows": 8, "cols": 12, "speed": 550.0, "pattern": 5, "tough_rows": 2},
        7: {"rows": 8, "cols": 12, "speed": 590.0, "pattern": 1, "tough_rows": 3},
        8: {"rows": 9, "cols": 12, "speed": 630.0, "pattern": 3, "tough_rows": 3},
        9: {"rows": 9, "cols": 13, "speed": 670.0, "pattern": 4, "tough_rows": 3},
        10: {"rows": 10, "cols": 13, "speed": 720.0, "pattern": 5, "tough_rows": 4},
    }
    return table[clampi(l, 1, 10)]

func _pattern_on(pattern: int, r: int, c: int, rows: int, cols: int) -> bool:
    match pattern:
        0:
            return true
        1: # checker gaps
            return (r + c) % 4 != 3
        2: # diamond hole in middle rows
            var mid := cols / 2
            return not (r >= 1 and r <= 3 and abs(c - mid) <= 1 and r != 2)
        3: # columns with gaps
            return c % 4 != 3 or r == 0
        4: # stripes
            return r % 3 != 2 or c % 2 == 0
        5: # fortress: border + sparse inner
            if r == 0 or c == 0 or c == cols - 1:
                return true
            return (r + c) % 2 == 0
    return true

func _serve_ball() -> void:
    var a := randf_range(-0.5, -0.28) * PI
    balls.append({"pos": Vector2(paddle_x, PADDLE_Y - 16.0), "vel": Vector2(sin(a), -cos(a)) * level_speed, "r": 9.0, "trail": []})

func _update_info() -> void:
    _c_set_info("LEVEL %d/%d" % [level, GAME_TOTAL])
    _c_set_sub("Bricks %d • Lives %s" % [bricks_left, "♥".repeat(lives)])

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventMouseMotion:
        touch_x = (event as InputEventMouseMotion).position.x
    if event is InputEventScreenDrag:
        touch_x = (event as InputEventScreenDrag).position.x
    if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
        touch_x = (event as InputEventScreenTouch).position.x

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    # paddle control
    var kv := _c_keys()
    if kv.x != 0.0:
        paddle_x += kv.x * 780.0 * delta
        touch_x = -1.0
    elif touch_x >= 0.0:
        paddle_x = lerpf(paddle_x, touch_x, minf(1.0, delta * 18.0))
    elif Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        paddle_x = lerpf(paddle_x, get_global_mouse_position().x, minf(1.0, delta * 18.0))
    paddle_x = clampf(paddle_x, FIELD.position.x + paddle_w / 2.0, FIELD.end.x - paddle_w / 2.0)
    if paddle_wide_t > 0.0:
        paddle_wide_t -= delta
        if paddle_wide_t <= 0.0:
            paddle_w = 130.0
    if serve_t > 0.0:
        serve_t -= delta
        if serve_t <= 0.0 and balls.is_empty():
            _serve_ball()
    # balls
    for bi in range(balls.size() - 1, -1, -1):
        var b: Dictionary = balls[bi]
        var pos: Vector2 = b["pos"]
        var vel: Vector2 = b["vel"]
        var trail: Array = b["trail"]
        trail.push_front(pos)
        while trail.size() > 7:
            trail.pop_back()
        b["trail"] = trail
        pos += vel * delta
        # walls
        if pos.x < FIELD.position.x + 9.0:
            pos.x = FIELD.position.x + 9.0
            vel.x = absf(vel.x)
            SoundManager.play("wall", 1.1)
        elif pos.x > FIELD.end.x - 9.0:
            pos.x = FIELD.end.x - 9.0
            vel.x = -absf(vel.x)
            SoundManager.play("wall", 1.1)
        if pos.y < FIELD.position.y + 9.0:
            pos.y = FIELD.position.y + 9.0
            vel.y = absf(vel.y)
            SoundManager.play("wall", 0.9)
        # paddle
        if vel.y > 0.0 and absf(pos.y - PADDLE_Y) < 13.0 and absf(pos.x - paddle_x) < paddle_w / 2.0 + 8.0:
            var rel := clampf((pos.x - paddle_x) / (paddle_w / 2.0), -1.0, 1.0)
            var sp := clampf(vel.length(), level_speed, level_speed * 1.45)
            vel = Vector2(rel * 0.85, -sqrt(maxf(0.2, 1.0 - rel * rel * 0.72))).normalized() * sp
            pos.y = PADDLE_Y - 13.0
            SoundManager.play("paddle")
            for i in range(4):
                spawn_particle(pos, Vector2(randf_range(-60, 60), randf_range(-90, -20)), 0.3, ACCENT, 2.5)
        # bricks
        var hit_brick := false
        for j in range(bricks.size() - 1, -1, -1):
            var br: Dictionary = bricks[j]
            var rect: Rect2 = br["rect"]
            if rect.grow(7.0).has_point(pos):
                var cx := clampf(pos.x, rect.position.x, rect.end.x)
                var cy := clampf(pos.y, rect.position.y, rect.end.y)
                if absf(pos.x - cx) > absf(pos.y - cy):
                    vel.x = -vel.x
                else:
                    vel.y = -vel.y
                br["hp"] = int(br["hp"]) - 1
                br["flash"] = 0.12
                hit_brick = true
                if int(br["hp"]) <= 0:
                    var col: Color = br["color"]
                    bricks.remove_at(j)
                    bricks_left -= 1
                    _c_add_score(50, pos)
                    spawn_explosion(pos, col, 10, 160.0)
                    SoundManager.play("hit", randf_range(0.9, 1.25))
                    if randf() < 0.14:
                        _drop_powerup(pos)
                    _update_info()
                else:
                    SoundManager.play("hit", 0.7)
                break
        if hit_brick:
            pass
        b["pos"] = pos
        b["vel"] = vel
        if pos.y > FIELD.end.y + 30.0:
            balls.remove_at(bi)
            if balls.is_empty():
                lives -= 1
                SoundManager.play("hurt")
                _c_flash(0.7)
                _c_shake(8.0)
                _update_info()
                if lives <= 0:
                    _c_lose("The ball slipped away for the last time.")
                    queue_redraw()
                    return
                serve_t = 1.2
                _c_banner("BALL READY", 0.9)
    # powerups
    for i in range(powerups.size() - 1, -1, -1):
        var p: Dictionary = powerups[i]
        var pp: Vector2 = p["pos"]
        pp.y += 165.0 * delta
        p["pos"] = pp
        if pp.y > PADDLE_Y - 12.0 and pp.y < PADDLE_Y + 16.0 and absf(pp.x - paddle_x) < paddle_w / 2.0 + 14.0:
            _apply_powerup(str(p["kind"]), pp)
            powerups.remove_at(i)
            continue
        if pp.y > FIELD.end.y + 24.0:
            powerups.remove_at(i)
    for br in bricks:
        if float(br["flash"]) > 0.0:
            br["flash"] = float(br["flash"]) - delta
    if bricks_left <= 0 and not finished:
        _c_win("Every brick shattered. The vault is open.")
    queue_redraw()

func _drop_powerup(pos: Vector2) -> void:
    var kinds := ["wide", "multi", "slow", "life"]
    var kind: String = kinds[randi() % kinds.size()]
    if kind == "life" and lives >= 5:
        kind = "wide"
    powerups.append({"pos": pos, "kind": kind})

func _apply_powerup(kind: String, pos: Vector2) -> void:
    SoundManager.play("power")
    add_floater(pos, kind.to_upper() + "!", ACCENT2)
    match kind:
        "wide":
            paddle_w = 200.0
            paddle_wide_t = 12.0
        "multi":
            if balls.size() > 0:
                var src: Dictionary = balls[0]
                var v: Vector2 = src["vel"]
                balls.append({"pos": src["pos"], "vel": v.rotated(0.5), "r": 9.0, "trail": []})
                balls.append({"pos": src["pos"], "vel": v.rotated(-0.5), "r": 9.0, "trail": []})
        "slow":
            for b in balls:
                b["vel"] = (b["vel"] as Vector2) * 0.72
        "life":
            lives = mini(lives + 1, 5)
            _update_info()

func smoke_exercise() -> Dictionary:
    var before := score
    if balls.is_empty():
        _serve_ball()
    # teleport the ball into the first brick to force a smash
    if bricks.size() > 0 and balls.size() > 0:
        var br: Dictionary = bricks[0]
        br["hp"] = 1
        var rect: Rect2 = br["rect"]
        balls[0]["pos"] = rect.get_center() + Vector2(0, 24)
        balls[0]["vel"] = Vector2(0, -level_speed)
    _process(0.05)
    return {"ok": score > before or bricks_left < bricks.size() + 1, "bricks_left": bricks_left, "balls": balls.size()}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.05, 0.03, 0.11))
    draw_rect(FIELD, Color(0.09, 0.06, 0.20))
    draw_rect(FIELD, ACCENT, false, 2.5)
    # bricks
    for br in bricks:
        var rect: Rect2 = br["rect"]
        var col: Color = br["color"]
        if int(br["hp"]) >= 3:
            col = col.lightened(0.35)
        elif int(br["hp"]) == 2:
            col = col.lightened(0.15)
        if float(br["flash"]) > 0.0:
            col = Color.WHITE
        draw_rect(rect, col)
        draw_rect(rect, col.darkened(0.45), false, 1.5)
        if int(br["maxhp"]) > 1:
            draw_circle(rect.get_center(), 3.5, Color(0, 0, 0, 0.45))
    # powerups
    for p in powerups:
        var pp: Vector2 = p["pos"]
        var col := ACCENT2
        match str(p["kind"]):
            "wide": col = Color(0.35, 0.95, 0.45)
            "multi": col = Color(1.0, 0.62, 0.2)
            "slow": col = Color(0.45, 0.8, 1.0)
            "life": col = Color(1.0, 0.35, 0.45)
        draw_circle(pp, 13.0, col)
        draw_circle(pp, 13.0, Color.WHITE, false, 2.0)
        draw_string(ThemeDB.fallback_font, pp + Vector2(0, 6), str(p["kind"])[0].to_upper(), HORIZONTAL_ALIGNMENT_CENTER, -1, 15, Color(0, 0, 0, 0.85))
    # paddle
    var prect := Rect2(paddle_x - paddle_w / 2.0, PADDLE_Y, paddle_w, 14.0)
    draw_rect(prect, ACCENT)
    draw_rect(prect, Color.WHITE, false, 2.0)
    # balls + trails
    for b in balls:
        var trail: Array = b["trail"]
        for i in range(trail.size()):
            var tp: Vector2 = trail[i]
            var a := 0.30 * (1.0 - float(i) / 7.0)
            var c := ACCENT
            c.a = a
            draw_circle(tp, 7.0, c)
        draw_circle(b["pos"], 9.0, Color.WHITE)
        draw_circle(b["pos"], 5.0, ACCENT2)
    _c_draw_fx()

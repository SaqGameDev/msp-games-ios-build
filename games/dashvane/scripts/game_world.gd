extends Node2D
## Dashvane — auto-runner. Double-jump charges, wind gusts, rooftop gaps & spikes.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Dashvane"
const ACCENT := Color(0.550, 0.900, 1.000)
const ACCENT2 := Color(1.000, 0.750, 0.350)
const GROUND := 612.0

var px := 300.0
var py := GROUND
var vy := 0.0
var jumps := 2
var dist := 0.0
var target := 900.0
var speed := 320.0
var world_x := 0.0
var platforms: Array = []
var spikes: Array = []
var coins: Array = []
var next_x := 0.0
var wind := 0.0
var wind_t := 0.0
var lives := 1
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

func _start_level() -> void:
    rng.seed = 27000 + level * 131
    px = 300.0
    py = GROUND
    vy = 0.0
    jumps = 2
    dist = 0.0
    target = 750.0 + float(level) * 210.0
    speed = 300.0 + float(level) * 16.0
    world_x = 0.0
    platforms = [{"x": -100.0, "w": 900.0, "y": GROUND}]
    spikes = []
    coins = []
    next_x = 800.0
    for i in range(7):
        _gen()
    wind = 0.0
    wind_t = 3.0
    _c_banner("STAGE %d" % level, 1.2)
    _upd()

func _gen() -> void:
    var gap := rng.randf_range(90.0, 170.0 + float(level) * 6.0)
    var w := rng.randf_range(260.0, 460.0)
    var y := GROUND - rng.randf_range(0.0, 130.0)
    if rng.randf() < 0.35:
        y = GROUND
    next_x += gap
    platforms.append({"x": next_x, "w": w, "y": y})
    if rng.randf() < 0.55 and y == GROUND:
        spikes.append({"x": next_x + rng.randf_range(40.0, w - 70.0), "y": GROUND})
    for i in range(rng.randi_range(1, 3)):
        coins.append({"x": next_x + 40.0 + float(i) * 44.0, "y": y - 56.0, "taken": false})
    next_x += w

func _upd() -> void:
    _c_set_info("DIST %d / %d m" % [int(dist), int(target)])
    _c_set_sub("WIND %s" % ("tailwind +" if wind > 0.2 else ("headwind −" if wind < -0.2 else "calm")))

func _jump() -> void:
    if finished or jumps <= 0:
        return
    jumps -= 1
    vy = -790.0 if jumps == 1 else -720.0
    SoundManager.play("jump", 1.0 if jumps == 1 else 1.15)
    spawn_particle(Vector2(px, py + 20), Vector2(-40, 20), 0.3, Color(1, 1, 1, 0.6), 3.5)

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch and event.pressed:
        _jump()
    if event is InputEventMouseButton and event.pressed:
        _jump()
    if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_SPACE:
        _jump()

func _ground_at(x: float, from_y: float) -> float:
    var best := -1.0
    for p in platforms:
        var sx := float(p["x"]) - world_x
        if x > sx and x < sx + float(p["w"]):
            var gy := float(p["y"])
            if gy >= from_y - 4.0 and (best < 0.0 or gy < best):
                best = gy
    return best

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    wind_t -= delta
    if wind_t <= 0.0:
        wind_t = rng.randf_range(2.5, 5.0)
        wind = rng.randf_range(-1.0, 1.0)
        if absf(wind) > 0.55:
            SoundManager.play("gust", 0.9 + absf(wind) * 0.3)
        _upd()
    var eff_speed := speed * (1.0 + wind * 0.22)
    world_x += eff_speed * delta
    dist += eff_speed * delta * 0.06
    if int(dist) % 50 < 3:
        _c_add_score(0)
    vy += 2100.0 * delta
    var prev_bottom := py + 22.0
    py += vy * delta
    var gy := _ground_at(px, prev_bottom - 22.0)
    if vy >= 0.0 and gy > 0.0 and py + 22.0 >= gy and prev_bottom <= gy + 14.0:
        py = gy - 22.0
        vy = 0.0
        jumps = 2
    if py > VH + 40.0:
        SoundManager.play("hurt")
        _c_flash()
        _c_lose("Off the rooftops at %d m." % int(dist))
        queue_redraw()
        return
    for s in spikes:
        var sx := float(s["x"]) - world_x
        if absf(sx - px) < 26.0 and absf(py + 22.0 - float(s["y"])) < 16.0:
            SoundManager.play("hurt")
            _c_flash()
            _c_lose("Spiked at %d m." % int(dist))
            queue_redraw()
            return
    for c in coins:
        if not bool(c["taken"]) and Vector2(float(c["x"]) - world_x, float(c["y"])).distance_to(Vector2(px, py)) < 40.0:
            c["taken"] = true
            _c_add_score(45, Vector2(float(c["x"]) - world_x, float(c["y"])))
            SoundManager.play("coin")
    for i in range(platforms.size() - 1, -1, -1):
        if float(platforms[i]["x"]) + float(platforms[i]["w"]) - world_x < -80.0:
            platforms.remove_at(i)
    for i in range(spikes.size() - 1, -1, -1):
        if float(spikes[i]["x"]) - world_x < -80.0:
            spikes.remove_at(i)
    for i in range(coins.size() - 1, -1, -1):
        if float(coins[i]["x"]) - world_x < -80.0:
            coins.remove_at(i)
    while platforms.size() < 8:
        _gen()
    if int(dist) % 25 == 0:
        pass
    _score_drip += eff_speed * delta * 0.06
    while _score_drip >= 30.0:
        _score_drip -= 30.0
        _c_add_score(2)
    if dist >= target:
        _c_add_score(250)
        _c_win("Stage run complete — %d m!" % int(dist))
        queue_redraw()
        return
    if int(elapsed * 4.0) != int((elapsed - delta) * 4.0):
        _upd()
    queue_redraw()

var _score_drip := 0.0

func smoke_exercise() -> Dictionary:
    # auto-runner: the player can fall and die unattended during the
    # harness's real-time waits, so reset to a fresh level first (score is
    # a framework var and survives). Step in frame-sized slices and verify
    # the jump genuinely lifts the runner while distance accrues.
    finished = false
    _start_level()
    wind = 0.0
    wind_t = 999.0
    var y0 := py
    _jump()
    var rose := false
    for i in range(10):
        _process(0.05)
        if py < y0 - 10.0:
            rose = true
    return {"ok": rose and dist >= 4.0 and jumps == 1, "dist": int(dist), "jumps": jumps}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.04, 0.08, 0.12))
    draw_circle(Vector2(1120, 130), 42.0, Color(0.95, 0.93, 0.85))
    for i in range(6):
        var cx := fmod(float(i) * 263.0 - world_x * 0.3, VW + 240.0) - 120.0
        draw_circle(Vector2(cx, 120.0 + float(i % 3) * 46.0), 30.0, Color(1, 1, 1, 0.06))
    # wind streaks
    if absf(wind) > 0.2:
        for i in range(6):
            var wy := 140.0 + float(i) * 70.0
            var off := fmod(elapsed * (300.0 + wind * 500.0) + float(i) * 211.0, VW)
            draw_line(Vector2(off, wy), Vector2(off + 56.0 * signf(wind), wy), Color(0.7, 0.9, 1, 0.30), 3.0)
    for p in platforms:
        var sx := float(p["x"]) - world_x
        var y := float(p["y"])
        draw_rect(Rect2(sx, y, float(p["w"]), VH - y), Color(0.16, 0.13, 0.15))
        draw_rect(Rect2(sx, y, float(p["w"]), 8), ACCENT)
    for s in spikes:
        var sx := float(s["x"]) - world_x
        var y := float(s["y"])
        for k in range(3):
            draw_colored_polygon(PackedVector2Array([Vector2(sx + float(k) * 14.0, y), Vector2(sx + 7.0 + float(k) * 14.0, y - 24), Vector2(sx + 14.0 + float(k) * 14.0, y)]), Color(0.85, 0.88, 0.95))
    for c in coins:
        if not bool(c["taken"]):
            draw_circle(Vector2(float(c["x"]) - world_x, float(c["y"]) + sin(elapsed * 5.0) * 3.0), 10.0, Color(1, 0.85, 0.3))
    # runner
    var leg := sin(elapsed * 14.0) * 8.0 if vy == 0.0 else 4.0
    draw_line(Vector2(px, py + 8), Vector2(px - 10, py + 22 - maxf(0.0, leg)), ACCENT, 5.0)
    draw_line(Vector2(px, py + 8), Vector2(px + 10, py + 22 - maxf(0.0, -leg)), ACCENT, 5.0)
    draw_rect(Rect2(px - 11, py - 18, 22, 27), ACCENT)
    draw_circle(Vector2(px + 2, py - 26), 9.0, Color(0.98, 0.90, 0.80))
    draw_rect(Rect2(px - 8, py - 34, 20, 6), ACCENT2)
    for j in range(2):
        var col := ACCENT2 if j < jumps else Color(1, 1, 1, 0.25)
        draw_circle(Vector2(60 + j * 26, 690), 8.0, col)
    draw_string(ThemeDB.fallback_font, Vector2(110, 696), "jumps", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.5))
    _c_draw_fx()

func signf(v: float) -> float:
    return 1.0 if v >= 0.0 else -1.0

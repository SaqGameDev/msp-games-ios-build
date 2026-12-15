extends Node2D
## Pogonix — vertical jumper. Auto-bounce platforms, crumbling steps, springs, gems.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 8
const GAME_TITLE := "Pogonix"
const ACCENT := Color(0.650, 0.850, 1.000)
const ACCENT2 := Color(1.000, 0.450, 0.750)

var px := 640.0
var py := 560.0
var vx := 0.0
var vy := 0.0
var cam_alt := 0.0
var goal := 2000.0
var platforms: Array = []
var gems: Array = []
var next_plat_y := 560.0
var rng := RandomNumberGenerator.new()
var drag_x := 0.0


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
    rng.seed = 3100 + level * 97
    px = 640.0
    py = 560.0
    vx = 0.0
    vy = -820.0
    cam_alt = 0.0
    goal = 1500.0 + float(level) * 550.0
    platforms = []
    gems = []
    platforms.append({"x": 540.0, "y": 620.0, "w": 200.0, "kind": 0, "gone": false})
    next_plat_y = 620.0
    for i in range(14):
        _gen_platform()
    _c_banner("CLIMB %d" % level, 1.2)
    _upd()

func _gen_platform() -> void:
    next_plat_y -= rng.randf_range(74.0, 104.0)
    var w := rng.randf_range(74.0, 120.0)
    var x := rng.randf_range(30.0, VW - 30.0 - w)
    var roll := rng.randf()
    var kind := 0
    if roll < 0.22 + float(level) * 0.012:
        kind = 1 # crumbling
    platforms.append({"x": x, "y": next_plat_y, "w": w, "kind": kind, "gone": false})
    if rng.randf() < 0.16:
        platforms[platforms.size() - 1]["spring"] = rng.randf_range(0.25, 0.75)
    if rng.randf() < 0.30:
        gems.append({"x": x + w * 0.5, "y": next_plat_y - 26.0, "taken": false})

func _upd() -> void:
    _c_set_info("ALT %.0f / %.0f m" % [cam_alt / 10.0, goal / 10.0])
    _c_set_sub("Dark platforms crumble after one bounce")

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenDrag:
        drag_x = clampf((event as InputEventScreenDrag).relative.x * 2.4, -26.0, 26.0)
    if event is InputEventScreenTouch and not event.pressed:
        drag_x = 0.0

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    var steer := _c_keys().x
    if drag_x != 0.0:
        steer = clampf(drag_x * 0.12, -1.0, 1.0)
    vx = lerpf(vx, steer * 430.0 * SaveManager.touch_sensitivity, delta * 10.0)
    px += vx * delta
    if px < 16.0:
        px = 16.0
    if px > VW - 16.0:
        px = VW - 16.0
    var prev_bottom := py + 16.0
    vy += 2050.0 * delta
    py += vy * delta
    var new_bottom := py + 16.0
    if vy > 0.0:
        for p in platforms:
            if bool(p.get("gone", false)):
                continue
            var top: float = float(p["y"]) - cam_alt
            if prev_bottom <= top + 2.0 and new_bottom >= top and px > float(p["x"]) - 12.0 and px < float(p["x"]) + float(p["w"]) + 12.0:
                _bounce(p)
                new_bottom = py + 16.0
                prev_bottom = new_bottom
    for g in gems:
        if not bool(g["taken"]) and Vector2(px, py).distance_to(Vector2(float(g["x"]), float(g["y"]) - cam_alt)) < 30.0:
            g["taken"] = true
            _c_add_score(50, Vector2(float(g["x"]), float(g["y"]) - cam_alt))
            SoundManager.play("gem")
    # camera follows upward progress
    if py < 250.0:
        var dy := 250.0 - py
        py = 250.0
        cam_alt += dy
        if cam_alt >= goal:
            _c_add_score(300)
            _c_win("Peak reached — %.0f metres climbed!" % (goal / 10.0))
            queue_redraw()
            return
    # recycle platforms that fall below screen
    for i in range(platforms.size() - 1, -1, -1):
        if float(platforms[i]["y"]) - cam_alt > VH + 40.0:
            platforms.remove_at(i)
    while platforms.size() < 16:
        _gen_platform()
    if py > VH + 30.0:
        SoundManager.play("fall")
        _c_flash()
        _c_lose("The climb ends at %.0f metres." % (cam_alt / 10.0))
    if int(elapsed * 4.0) != int((elapsed - delta) * 4.0):
        _upd()
    queue_redraw()

func _bounce(p: Dictionary) -> void:
    py = float(p["y"]) - cam_alt - 16.0
    if p.has("spring"):
        var sx: float = float(p["x"]) + float(p["w"]) * float(p["spring"])
        if absf(px - sx) < 18.0:
            vy = -1420.0
            SoundManager.play("spring")
            spawn_explosion(Vector2(sx, float(p["y"]) - cam_alt), ACCENT2, 10, 140.0)
            return
    vy = -880.0
    SoundManager.play("bounce", randf_range(0.95, 1.05))
    if int(p["kind"]) == 1:
        p["gone"] = true
        SoundManager.play("crumble")
        spawn_explosion(Vector2(float(p["x"]) + float(p["w"]) * 0.5, float(p["y"]) - cam_alt), Color(0.5, 0.45, 0.55), 8, 110.0)

func smoke_exercise() -> Dictionary:
    var before := score
    # put a gem right on the player and a solid platform under them
    gems.append({"x": px, "y": py + cam_alt, "taken": false})
    platforms.append({"x": px - 60.0, "y": py + cam_alt + 16.0, "w": 120.0, "kind": 0, "gone": false})
    vy = 300.0
    _process(0.12)
    return {"ok": score > before and vy < 0.0, "alt": cam_alt, "vy": vy}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.04, 0.06, 0.13))
    for i in range(10):
        var cx := fmod(float(i) * 211.0 + cam_alt * 0.25, VW + 160.0) - 80.0
        var cy := fmod(float(i) * 149.0 + cam_alt * 0.45, VH + 80.0) - 40.0
        draw_circle(Vector2(cx, cy), 26.0 + float(i % 3) * 9.0, Color(1, 1, 1, 0.05))
    # altitude progress
    var pr := Rect2(VW - 30, 120, 12, 480)
    draw_rect(pr, Color(0, 0, 0, 0.5))
    draw_rect(Rect2(pr.position + Vector2(0, pr.size.y * (1.0 - cam_alt / goal)), Vector2(12, pr.size.y * cam_alt / goal)), ACCENT)
    for p in platforms:
        if bool(p.get("gone", false)):
            continue
        var y: float = float(p["y"]) - cam_alt
        var col := ACCENT if int(p["kind"]) == 0 else Color(0.42, 0.36, 0.5)
        draw_rect(Rect2(float(p["x"]), y, float(p["w"]), 12), col)
        draw_rect(Rect2(float(p["x"]), y, float(p["w"]), 4), Color(1, 1, 1, 0.35))
        if p.has("spring"):
            var sx: float = float(p["x"]) + float(p["w"]) * float(p["spring"])
            draw_rect(Rect2(sx - 9, y - 10, 18, 10), ACCENT2)
    for g in gems:
        if not bool(g["taken"]):
            var gy: float = float(g["y"]) - cam_alt
            draw_circle(Vector2(float(g["x"]), gy), 8.0, Color(1, 0.85, 0.3))
            draw_circle(Vector2(float(g["x"]), gy), 3.5, Color.WHITE)
    # player (spring imp)
    var squash := clampf(absf(vy) / 900.0, 0.0, 0.5)
    var body := Rect2(px - 15.0 + squash * 4.0, py - 16.0 + squash * 6.0, 30.0 - squash * 8.0, 32.0 - squash * 6.0)
    draw_rect(body, ACCENT2)
    draw_circle(Vector2(px - 5, py - 6), 3.0, Color(0.1, 0.08, 0.15))
    draw_circle(Vector2(px + 5, py - 6), 3.0, Color(0.1, 0.08, 0.15))
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "◀ ▶ steer", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

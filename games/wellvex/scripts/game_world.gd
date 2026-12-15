extends Node2D
## Wellvex — launch the orb; gravity wells bend it to the stars and the portal.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 12
const GAME_TITLE := "Wellvex"
const ACCENT := Color(0.700, 0.600, 1.000)
const ACCENT2 := Color(0.450, 0.950, 0.800)
const START := Vector2(130, 360)

var orb := START
var vel := Vector2.ZERO
var flying := false
var aiming := false
var aim_to := Vector2.ZERO
var wells: Array = [] # {pos, str}
var stars: Array = [] # {pos, taken}
var portal := Vector2(1150, 360)
var launches_left := 4
var stars_got := 0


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
    orb = START
    vel = Vector2.ZERO
    flying = false
    aiming = false
    launches_left = 3 + level / 3
    stars_got = 0
    var rng := RandomNumberGenerator.new()
    rng.seed = int(level) * 2297 + 3
    portal = Vector2(rng.randf_range(1080, 1180), rng.randf_range(160, 560))
    wells = []
    var nw := 1 + level / 4
    for i in range(nw):
        wells.append({"pos": Vector2(rng.randf_range(430, 860), rng.randf_range(150, 570)), "str": rng.randf_range(0.8, 1.15)})
    stars = []
    for i in range(3):
        var t := 0.3 + float(i) * 0.22
        var p: Vector2 = START.lerp(portal, t) + Vector2(rng.randf_range(-70, 70), rng.randf_range(-110, 110))
        p.x = clampf(p.x, 200, 1120)
        p.y = clampf(p.y, 110, 620)
        stars.append({"pos": p, "taken": false})
    _c_banner("FIELD %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("LAUNCHES %d  •  STARS %d/3" % [launches_left, stars_got])
    _c_set_sub("Drag from the orb to aim — wells bend the flight")

func _launch(v: Vector2) -> void:
    if finished or flying or launches_left <= 0:
        return
    launches_left -= 1
    vel = v
    flying = true
    SoundManager.play("launch")
    _upd()

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch:
        if event.pressed and not flying:
            aiming = true
            aim_to = (event as InputEventScreenTouch).position
        elif aiming:
            aiming = false
            _launch((aim_to - orb) * 2.1)
    if event is InputEventMouseButton:
        if event.pressed and not flying:
            aiming = true
            aim_to = (event as InputEventMouseButton).position
        elif aiming:
            aiming = false
            _launch((aim_to - orb) * 2.1)
    if event is InputEventMouseMotion and aiming:
        aim_to = (event as InputEventMouseMotion).position

func _end_try() -> void:
    flying = false
    vel = Vector2.ZERO
    orb = START
    if launches_left <= 0:
        _c_lose("Out of launches — the dark keeps its stars.")
    _upd()

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    if flying:
        for w in wells:
            var wp: Vector2 = w["pos"]
            var dvec := wp - orb
            var dist := maxf(dvec.length(), 40.0)
            vel += dvec.normalized() * (float(w["str"]) * 26000.0 / dist) * delta
            if dist < 26.0:
                SoundManager.play("lost")
                _c_flash(0.5)
                _end_try()
                queue_redraw()
                return
        vel = vel.limit_length(760.0)
        orb += vel * delta
        spawn_particle(orb, Vector2.ZERO, 0.3, ACCENT, 2.5)
        for s in stars:
            if not bool(s["taken"]) and orb.distance_to(s["pos"] as Vector2) < 27.0:
                s["taken"] = true
                stars_got += 1
                _c_add_score(120, s["pos"] as Vector2)
                SoundManager.play("star")
                _upd()
        if orb.distance_to(portal) < 34.0:
            _c_add_score(250 + stars_got * 60)
            SoundManager.play("portal")
            _c_win("Portal reached with %d stars aboard." % stars_got)
            queue_redraw()
            return
        if orb.x < -30 or orb.x > VW + 30 or orb.y < 60 or orb.y > VH + 30:
            SoundManager.play("lost")
            _end_try()
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    var before := score
    # put a star right on the orb and fire a flat shot at the portal —
    # collection + flight + arrival all run through the real code
    stars[0]["pos"] = orb + Vector2(6, 0)
    wells.clear()
    var dir := (portal - orb).normalized()
    _launch(dir * 560.0)
    for i in range(300):
        _process(0.016)
        if finished:
            break
    return {"ok": score > before, "stars": stars_got, "finished": finished}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.015, 0.015, 0.05))
    for i in range(50):
        var sx := fmod(float(i * 211), VW)
        var sy := fmod(float(i * 89), 560.0) + 60.0
        draw_circle(Vector2(sx, sy), 1.6, Color(1, 1, 1, 0.35))
    for w in wells:
        var wp: Vector2 = w["pos"]
        for ring in range(3):
            draw_arc(wp, 22.0 + float(ring) * 15.0 + fmod(elapsed * 12.0, 15.0), 0, TAU, 30, Color(ACCENT, 0.35), 2.0)
        draw_circle(wp, 13.0, Color(0.10, 0.05, 0.22))
        draw_arc(wp, 13.0, 0, TAU, 20, ACCENT, 2.5)
    for s in stars:
        if not bool(s["taken"]):
            var sp := s["pos"] as Vector2
            draw_string(ThemeDB.fallback_font, sp + Vector2(0, 10), "★", HORIZONTAL_ALIGNMENT_CENTER, -1, 30, Color(1, 0.9, 0.4))
    draw_arc(portal, 30.0 + sin(elapsed * 2.4) * 4.0, 0, TAU, 30, ACCENT2, 3.5)
    draw_circle(portal, 10.0, ACCENT2)
    if aiming and not flying:
        draw_line(orb, aim_to, Color(1, 1, 1, 0.4), 2.0)
        var v := (aim_to - orb) * 2.1
        var p := orb
        var vv := v
        for i in range(10):
            vv += Vector2(0, 0) # wells make true prediction impossible — straight guide only
            p += vv * 0.05
            draw_circle(p, 2.5, Color(1, 1, 1, 0.3))
    draw_circle(orb, 13.0, Color(0.95, 0.97, 1.0))
    draw_circle(orb + Vector2(-4, -4), 4.5, ACCENT)
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "drag from the orb to aim, release to launch", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

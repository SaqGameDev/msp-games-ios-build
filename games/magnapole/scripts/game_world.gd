extends Node2D
## Magnapole — flip polarity to attract/repel the steel orb to the socket.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 8
const GAME_TITLE := "Magnapole"
const ACCENT := Color(0.950, 0.400, 0.500)
const ACCENT2 := Color(0.450, 0.700, 1.000)

var orb := Vector2(140, 360)
var vel := Vector2(90, 0)
var polarity := 1 # +1 red, -1 blue
var magnets: Array = [] # {pos, pole}
var shields: Array = [] # Rect2 dead zones
var spikes: Array = []  # Rect2 hazards
var socket := Vector2(1150, 360)
var lives := 3
var start_pos := Vector2(140, 360)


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
    orb = start_pos
    vel = Vector2(90, 0)
    polarity = 1
    lives = 3
    socket = Vector2(1150, 200 + float((level * 53) % 320))
    magnets = []
    var rng := RandomNumberGenerator.new()
    rng.seed = int(level) * 991 + 5
    var nmag := 2 + int(ceil(float(level) / 2.0))
    for i in range(nmag):
        var mp := Vector2(rng.randf_range(320, 980), rng.randf_range(130, 590))
        magnets.append({"pos": mp, "pole": 1 if i % 2 == 0 else -1})
    shields = []
    if level >= 4:
        shields.append(Rect2(520, 260, 220, 200))
    spikes = []
    if level >= 3:
        spikes.append(Rect2(760, 668, 260, 14))
    if level >= 6:
        spikes.append(Rect2(300, 40, 260, 14))
    _c_banner("FIELD %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("♥ %d  •  POLARITY %s" % [lives, "RED +" if polarity > 0 else "BLUE −"])
    _c_set_sub("Tap to flip: same poles repel, opposites attract")

func _flip() -> void:
    if finished:
        return
    polarity = -polarity
    SoundManager.play("flip")
    spawn_particle(orb, Vector2(0, -40), 0.3, ACCENT if polarity > 0 else ACCENT2, 3.5)
    _upd()

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch and event.pressed:
        _flip()
    if event is InputEventMouseButton and event.pressed:
        _flip()
    if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_SPACE:
        _flip()

func _in_shield(p: Vector2) -> bool:
    for r in shields:
        if (r as Rect2).has_point(p):
            return true
    return false

func _die() -> void:
    lives -= 1
    SoundManager.play("spike")
    _c_flash(0.7)
    spawn_explosion(orb, Color(1, 0.5, 0.4), 14, 200.0)
    if lives <= 0:
        _c_lose("The orb shattered on the spikes.")
        return
    orb = start_pos
    vel = Vector2(90, 0)
    _upd()

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    if not _in_shield(orb):
        for m in magnets:
            var mp: Vector2 = m["pos"]
            var dvec := mp - orb
            var dist := maxf(dvec.length(), 55.0)
            var pole := int(m["pole"])
            # opposite poles attract (force toward magnet), same repel
            var sign := 1.0 if pole != polarity else -1.0
            var strength := 26000.0 / (dist * 1.15)
            vel += dvec.normalized() * sign * strength * delta
    vel = vel.limit_length(330.0)
    vel *= pow(0.35, delta) # gentle drag so flips matter
    orb += vel * delta
    if orb.x < 24.0:
        orb.x = 24.0
        vel.x = absf(vel.x) * 0.7
    if orb.x > VW - 24.0:
        orb.x = VW - 24.0
        vel.x = -absf(vel.x) * 0.7
    if orb.y < 90.0:
        orb.y = 90.0
        vel.y = absf(vel.y) * 0.7
    if orb.y > VH - 24.0:
        orb.y = VH - 24.0
        vel.y = -absf(vel.y) * 0.7
    for r in spikes:
        if (r as Rect2).grow(6.0).has_point(orb):
            _die()
            queue_redraw()
            return
    if orb.distance_to(socket) < 30.0:
        _c_add_score(300 + lives * 50)
        SoundManager.play("goal")
        _c_win("Socket reached — the field bows to you.")
        queue_redraw()
        return
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    var before := score
    # coast straight into the socket with magnets out of the way (far corner
    # fields are weak), the same arrival check a real run uses
    orb = socket + Vector2(-90, 0)
    vel = Vector2(160, 0)
    for m in magnets:
        m["pos"] = Vector2(120, 640)
    for i in range(60):
        _process(0.016)
        if finished:
            break
    return {"ok": score > before and finished, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.04, 0.03, 0.06))
    for r in shields:
        draw_rect(r, Color(0.35, 0.35, 0.40, 0.35))
        draw_rect(r, Color(0.6, 0.6, 0.65), false, 2.0)
        draw_string(ThemeDB.fallback_font, (r as Rect2).position + Vector2(12, 26), "SHIELDED", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.8, 0.8, 0.85))
    for r in spikes:
        var rect := r as Rect2
        var n := int(rect.size.x / 20.0)
        for i in range(n):
            var bx := rect.position.x + float(i) * 20.0
            var dir := 1.0 if rect.position.y > VH * 0.5 else -1.0
            draw_colored_polygon([Vector2(bx, rect.position.y + (14 if dir > 0 else 0)), Vector2(bx + 20, rect.position.y + (14 if dir > 0 else 0)), Vector2(bx + 10, rect.position.y + (0 if dir > 0 else 14))], Color(0.9, 0.35, 0.3))
    for m in magnets:
        var mp: Vector2 = m["pos"]
        var pole := int(m["pole"])
        var col := Color(0.95, 0.35, 0.40) if pole > 0 else Color(0.40, 0.65, 1.0)
        for ring in range(3):
            draw_arc(mp, 26.0 + float(ring) * 13.0 + fmod(elapsed * 9.0, 13.0), 0, TAU, 32, Color(col, 0.30), 2.0)
        draw_circle(mp, 20.0, col)
        draw_string(ThemeDB.fallback_font, mp + Vector2(0, 7), "+" if pole > 0 else "−", HORIZONTAL_ALIGNMENT_CENTER, -1, 24, Color.WHITE)
    draw_arc(socket, 30.0, 0, TAU, 32, ACCENT2, 3.5)
    draw_circle(socket, 9.0, ACCENT2)
    var ocol := Color(0.95, 0.35, 0.40) if polarity > 0 else Color(0.40, 0.65, 1.0)
    draw_circle(orb, 17.0, ocol)
    draw_circle(orb + Vector2(-5, -5), 5.5, Color(1, 1, 1, 0.65))
    draw_string(ThemeDB.fallback_font, orb + Vector2(0, 6), "+" if polarity > 0 else "−", HORIZONTAL_ALIGNMENT_CENTER, -1, 20, Color.WHITE)
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "tap / SPACE to flip polarity", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

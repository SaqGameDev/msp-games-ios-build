extends Node2D
## Bowvex — hold to draw, release to loose; wind and moving rails move the gold.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 8
const GAME_TITLE := "Bowvex"
const ACCENT := Color(0.850, 0.700, 0.400)
const ACCENT2 := Color(0.600, 0.850, 0.500)
const BOW := Vector2(170.0, 380.0)

var holding := false
var draw_t := 0.0
var aim := Vector2(1020.0, 360.0)
var wind := 0.0
var arrows_left := 6
var target_score := 200
var target_pos := Vector2(1020.0, 360.0)
var target_base_y := 360.0
var rail_speed := 0.0
var rail_t := 0.0
var flying := false
var arrow_pos := Vector2.ZERO
var arrow_from := Vector2.ZERO
var arrow_to := Vector2.ZERO
var arrow_t := 0.0
var hits := 0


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
    holding = false
    draw_t = 0.0
    arrows_left = 5 + mini(3, level / 2)
    target_score = 140 + level * 45
    rail_speed = 0.0 if level < 3 else 26.0 + float(level) * 7.0
    rail_t = randf() * TAU
    hits = 0
    flying = false
    _new_target()
    _new_wind()
    _c_banner("RANGE %d" % level, 1.2)
    _upd()

func _new_target() -> void:
    target_base_y = randf_range(190.0, 530.0)
    target_pos = Vector2(randf_range(990.0, 1090.0), target_base_y)

func _new_wind() -> void:
    var wmax := 1.2 + float(level) * 0.45
    wind = randf_range(-wmax, wmax)

func _upd() -> void:
    _c_set_info("SCORE TARGET %d   •   QUIVER %d" % [target_score, arrows_left])
    _c_set_sub("Wind %+0.1f — hold to draw, release to loose" % wind)

func _sway_aim(delta: float) -> void:
    var amp := lerpf(64.0, 26.0, clampf(draw_t, 0.0, 1.0)) + float(level) * 3.0
    var t := elapsed * (2.1 + float(level) * 0.12)
    aim = target_pos + Vector2(sin(t * 1.3) * amp * 0.55, sin(t) * amp)

func _press() -> void:
    if finished or flying or arrows_left <= 0:
        return
    holding = true
    draw_t = 0.0
    SoundManager.play("draw", 1.0)

func _release() -> void:
    if not holding or finished:
        return
    holding = false
    _fire(aim)

func _fire(at: Vector2) -> void:
    if flying or arrows_left <= 0 or finished:
        return
    arrows_left -= 1
    flying = true
    arrow_from = BOW
    arrow_pos = BOW
    var flight := clampf(BOW.distance_to(at) / 700.0, 0.35, 1.1)
    arrow_to = at + Vector2(0.0, wind * 46.0 * flight)
    arrow_t = 0.0
    SoundManager.play("release", 1.0)
    _upd()

func _resolve_arrow() -> void:
    flying = false
    var d := arrow_pos.distance_to(target_pos)
    if d <= 24.0:
        hits += 1
        _c_add_score(100, target_pos)
        SoundManager.play("gold")
        spawn_explosion(target_pos, Color(1.0, 0.85, 0.35), 16, 200.0)
        _new_target()
    elif d <= 52.0:
        hits += 1
        _c_add_score(50, target_pos)
        SoundManager.play("thock")
        spawn_explosion(target_pos, Color(0.95, 0.4, 0.35), 10, 160.0)
        _new_target()
    elif d <= 88.0:
        hits += 1
        _c_add_score(25, target_pos)
        SoundManager.play("thock", 0.85)
        _new_target()
    else:
        SoundManager.play("miss")
        add_floater(arrow_pos, "MISS", Color(0.8, 0.85, 0.95))
    _new_wind()
    _upd()
    if arrows_left <= 0:
        if score >= target_score:
            _c_add_score(150)
            _c_win("Range cleared — %d scoring hits, quiver empty." % hits)
        else:
            _c_lose("Quiver empty at %d of %d points." % [score, target_score])
    elif score >= target_score and arrows_left <= 1:
        _c_add_score(100)
        _c_win("Target score reached with arrows to spare!")

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        if t.pressed:
            _press()
        else:
            _release()
    if event is InputEventMouseButton:
        var m := event as InputEventMouseButton
        if m.button_index == MOUSE_BUTTON_LEFT:
            if m.pressed:
                _press()
            else:
                _release()
    if event is InputEventKey:
        var k := event as InputEventKey
        if k.keycode == KEY_SPACE:
            if k.pressed and not k.echo:
                _press()
            elif not k.pressed:
                _release()

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    if rail_speed > 0.0:
        rail_t += delta
        target_pos.y = target_base_y + sin(rail_t * (rail_speed / 34.0)) * 92.0
    if holding:
        draw_t = minf(1.0, draw_t + delta * 1.4)
        _sway_aim(delta)
    if flying:
        arrow_t += delta * 2.6
        var tt := clampf(arrow_t, 0.0, 1.0)
        arrow_pos = arrow_from.lerp(arrow_to, tt)
        arrow_pos.y -= sin(tt * PI) * 26.0
        if arrow_t >= 1.0:
            _resolve_arrow()
    queue_redraw()

func smoke_exercise() -> Dictionary:
    var before := score
    wind = 0.0
    _fire(target_pos)
    for i in range(10):
        _process(0.2)
        if not flying:
            break
    return {"ok": score > before, "hits": hits, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.05, 0.07, 0.045))
    # range lanes + grass bands
    for i in range(6):
        draw_rect(Rect2(0, 108.0 + float(i) * 102.0, VW, 50.0), Color(0.07, 0.10, 0.05))
    draw_line(Vector2(240, 120), Vector2(240, 640), Color(1, 1, 1, 0.18), 2.0)
    # wind flag
    var flag_tip := Vector2(300.0 + wind * 26.0, 128.0)
    draw_line(Vector2(300, 96), Vector2(300, 168), Color(0.85, 0.8, 0.7), 3.0)
    draw_line(Vector2(300, 100), flag_tip + Vector2(0, 10), ACCENT, 5.0)
    draw_string(ThemeDB.fallback_font, Vector2(268, 84), "WIND %+0.1f" % wind, HORIZONTAL_ALIGNMENT_CENTER, -1, 16, Color(1, 1, 1, 0.6))
    # rail + target
    if rail_speed > 0.0:
        draw_line(Vector2(target_pos.x, 130), Vector2(target_pos.x, 600), Color(1, 1, 1, 0.14), 3.0)
    draw_circle(target_pos, 88.0, Color(0.92, 0.90, 0.84))
    draw_circle(target_pos, 62.0, Color(0.30, 0.45, 0.85))
    draw_circle(target_pos, 40.0, Color(0.90, 0.88, 0.82))
    draw_circle(target_pos, 24.0, Color(0.88, 0.28, 0.25))
    draw_circle(target_pos, 11.0, Color(1.0, 0.8, 0.25))
    # bow + archer post
    draw_rect(Rect2(BOW.x - 8, BOW.y - 10, 16, 150), Color(0.35, 0.24, 0.14))
    draw_arc(BOW, 64.0, -1.25, 1.25, 24, Color(0.75, 0.6, 0.35), 5.0)
    var nock := BOW + Vector2(-52.0 * draw_t - 4.0, 0)
    draw_line(BOW + Vector2(cos(-1.25), sin(-1.25)) * 64.0, nock, Color(0.9, 0.9, 0.9, 0.7), 1.6)
    draw_line(nock, BOW + Vector2(cos(1.25), sin(1.25)) * 64.0, Color(0.9, 0.9, 0.9, 0.7), 1.6)
    if holding or flying:
        pass
    if holding:
        draw_line(BOW, aim, Color(1, 1, 1, 0.16), 1.5)
        draw_circle(aim, 11.0, Color(1, 1, 1, 0.25), false, 2.0)
        draw_circle(aim, 3.5, ACCENT2)
        draw_arc(BOW, 30.0 + draw_t * 18.0, 0, TAU * draw_t, 24, ACCENT, 4.0)
    if flying:
        var dir := (arrow_to - arrow_from).normalized()
        draw_line(arrow_pos - dir * 30.0, arrow_pos + dir * 8.0, Color(0.9, 0.85, 0.7), 3.5)
        draw_circle(arrow_pos + dir * 8.0, 3.5, Color(0.95, 0.95, 0.95))
    # quiver
    for i in range(arrows_left):
        var qx := 60.0 + float(i) * 22.0
        draw_line(Vector2(qx, 660), Vector2(qx, 618), Color(0.85, 0.78, 0.6), 3.0)
        draw_circle(Vector2(qx, 614), 4.0, ACCENT)
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "hold to draw • release to loose • gold ring scores double", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

extends Node2D
## Equilibrix — catch falling weights to hold the great beam in the green band.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 8
const GAME_TITLE := "Equilibrix"
const ACCENT := Color(1.000, 0.850, 0.450)
const ACCENT2 := Color(0.850, 0.550, 0.950)
const BEAM_Y := 330.0
const BAND := 0.20

var tilt := 0.0       # -1..1 beam tilt (right side down is +)
var tilt_vel := 0.0
var hold := 0.0
var hold_need := 11.0
var falling: Dictionary = {} # {side, size, t, dur}
var has_falling := false
var spawn_gap := 0.0
var caught_count := 0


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
    tilt = 0.0
    tilt_vel = 0.0
    hold = 0.0
    hold_need = 10.0 + float(level) * 0.8
    has_falling = false
    spawn_gap = 0.6
    caught_count = 0
    _c_banner("BALANCE %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("HOLD %.0f%%  •  CAUGHT %d" % [clampf(hold / hold_need, 0.0, 1.0) * 100.0, caught_count])
    _c_set_sub("Tap a side to CATCH its weight — keep the beam in the green band")

func _spawn() -> void:
    var side := -1 if randf() < 0.5 else 1
    var size := randi_range(1, 3)
    falling = {"side": side, "size": size, "t": 0.0, "dur": clampf(1.45 - float(level) * 0.05, 0.95, 1.45)}
    has_falling = true

func _catch(side: int) -> void:
    if finished or not has_falling:
        return
    if int(falling["side"]) == side:
        var size := int(falling["size"])
        tilt_vel += float(side) * float(size) * 0.16
        caught_count += 1
        _c_add_score(25 * size, Vector2(640 + float(side) * 240.0, BEAM_Y - 90))
        SoundManager.play("catch")
        spawn_particle(Vector2(640 + float(side) * 240.0, BEAM_Y - 30), Vector2(0, -50), 0.4, ACCENT, 3.5, 200.0)
        has_falling = false
        spawn_gap = randf_range(0.35, 0.7)
    else:
        # tapped the wrong side: the weight is knocked away and lost
        has_falling = false
        spawn_gap = randf_range(0.35, 0.7)
        SoundManager.play("tip", 1.3)

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch and event.pressed:
        _catch(-1 if (event as InputEventScreenTouch).position.x < VW * 0.5 else 1)
    if event is InputEventMouseButton and event.pressed:
        _catch(-1 if (event as InputEventMouseButton).position.x < VW * 0.5 else 1)
    if event is InputEventKey and event.pressed and not event.echo:
        var kc := (event as InputEventKey).keycode
        if kc == KEY_LEFT or kc == KEY_A:
            _catch(-1)
        elif kc == KEY_RIGHT or kc == KEY_D:
            _catch(1)

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    # beam physics: tilt accelerates from imbalance, self-rights gently
    tilt_vel += tilt * 0.55 * delta
    tilt_vel -= tilt * 0.9 * delta # pivot damping / self-righting
    if level >= 5:
        tilt_vel += sin(elapsed * 0.9) * 0.10 * delta * float(level - 3)
    tilt_vel = clampf(tilt_vel, -1.2, 1.2)
    tilt += tilt_vel * delta
    tilt = clampf(tilt, -1.15, 1.15)
    if absf(tilt) >= 1.0:
        SoundManager.play("tip")
        _c_flash(0.8)
        _c_lose("The beam tipped past saving.")
        queue_redraw()
        return
    if absf(tilt) <= BAND:
        hold += delta
        if hold >= hold_need:
            _c_add_score(250)
            SoundManager.play("balance")
            _c_win("Held true for the full count.")
            queue_redraw()
            return
    else:
        hold = maxf(0.0, hold - delta * 0.45)
    if has_falling:
        falling["t"] = float(falling["t"]) + delta
        if float(falling["t"]) >= float(falling["dur"]):
            # uncaught weight crashes onto the pan
            var side := int(falling["side"])
            tilt_vel += float(side) * float(int(falling["size"])) * 0.20
            SoundManager.play("heavy")
            _c_shake(4.0)
            has_falling = false
            spawn_gap = randf_range(0.35, 0.7)
    else:
        spawn_gap -= delta
        if spawn_gap <= 0.0:
            _spawn()
    _upd()
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    # catch a left weight then a right weight (beam stays near true),
    # then let the hold meter accumulate inside the band
    has_falling = true
    falling = {"side": -1, "size": 1, "t": 0.0, "dur": 99.0}
    _catch(-1)
    falling = {"side": 1, "size": 1, "t": 0.0, "dur": 99.0}
    has_falling = true
    _catch(1)
    tilt = 0.0
    tilt_vel = 0.0
    for i in range(40):
        has_falling = false
        _process(0.1)
    return {"ok": caught_count >= 2 and hold > 1.5, "caught": caught_count, "hold": hold}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.05, 0.04, 0.03))
    # balance band gauge (top centre)
    draw_rect(Rect2(490, 92, 300, 16), Color(0.12, 0.12, 0.13))
    draw_rect(Rect2(490 + 150 - 150 * BAND, 92, 300 * BAND, 16), Color(0.45, 0.95, 0.5, 0.6))
    draw_rect(Rect2(490 + 150 + tilt * 140.0 - 5, 88, 10, 24), Color.WHITE)
    draw_string(ThemeDB.fallback_font, Vector2(640, 84), "TILT", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color(1, 1, 1, 0.55))
    # beam (rotates with tilt around pivot)
    var pivot := Vector2(640, BEAM_Y)
    var ang := tilt * 0.42
    var dirv := Vector2(cos(ang), sin(ang))
    var left_end := pivot - dirv * 330.0
    var right_end := pivot + dirv * 330.0
    draw_colored_polygon([Vector2(640, BEAM_Y + 130), Vector2(596, BEAM_Y + 6), Vector2(684, BEAM_Y + 6)], Color(0.30, 0.24, 0.16))
    draw_line(left_end, right_end, ACCENT.darkened(0.2), 10.0)
    for endp in [left_end, right_end]:
        draw_line(endp, endp + Vector2(0, 44), Color(0.8, 0.8, 0.85), 3.0)
        draw_arc(endp + Vector2(0, 58), 34.0, PI, TAU, 20, ACCENT2, 4.0)
        draw_rect(Rect2(endp + Vector2(-44, 56), Vector2(88, 10)), ACCENT2.darkened(0.3))
    # hold meter
    draw_rect(Rect2(440, 640, 400, 16), Color(0.12, 0.12, 0.13))
    draw_rect(Rect2(440, 640, 400.0 * clampf(hold / hold_need, 0.0, 1.0), 16), Color(0.45, 0.95, 0.5))
    draw_string(ThemeDB.fallback_font, Vector2(640, 632), "HOLD METER", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color(1, 1, 1, 0.55))
    if has_falling:
        var side := int(falling["side"])
        var size := int(falling["size"])
        var t := clampf(float(falling["t"]) / float(falling["dur"]), 0.0, 1.0)
        var wx := 640.0 + float(side) * 240.0
        var wy := lerpf(130.0, BEAM_Y - 70.0, t)
        var r := 13.0 + float(size) * 6.0
        draw_circle(Vector2(wx, wy), r, Color(0.75, 0.78, 0.85))
        draw_string(ThemeDB.fallback_font, Vector2(wx, wy + 6), str(size), HORIZONTAL_ALIGNMENT_CENTER, -1, 18, Color(0.1, 0.1, 0.15))
        draw_string(ThemeDB.fallback_font, Vector2(wx, 122), "▼", HORIZONTAL_ALIGNMENT_CENTER, -1, 22, Color(1, 1, 1, 0.6))
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "tap left / right (or ← →) to catch that side's weight", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

extends Node2D
## Jellyrix — steer a bouncing jelly into every cup; split for twin cups.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Jellyrix"
const ACCENT := Color(0.550, 1.000, 0.650)
const ACCENT2 := Color(1.000, 0.550, 0.850)
const FLOOR := 640.0

var jellies: Array = [] # {pos, vel, r, mirror}
var cups: Array = [] # {pos, filled}
var spikes: Array = [] # Rect2 on the floor
var spares := 3
var can_split := true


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

func _mk_jelly(p: Vector2, r: float, mirror: bool) -> Dictionary:
    return {"pos": p, "vel": Vector2(120, -40), "r": r, "mirror": mirror}

func _start_level() -> void:
    jellies = [_mk_jelly(Vector2(300, 400), 26.0, false)]
    spares = 3
    can_split = level >= 2
    var rng := RandomNumberGenerator.new()
    rng.seed = level * 271 + 3
    cups = [{"pos": Vector2(rng.randf_range(700, 1150), FLOOR), "filled": false}]
    if level >= 2:
        cups.append({"pos": Vector2(rng.randf_range(180, 520), FLOOR), "filled": false})
    spikes = []
    if level >= 3:
        for i in range(mini(level - 2, 4)):
            var sx := rng.randf_range(200, 1080)
            spikes.append(Rect2(sx, FLOOR - 14, 54, 14))
    _c_banner("BOUNCE %d" % level, 1.2)
    _upd()

func _upd() -> void:
    var filled := 0
    for c in cups:
        if bool(c["filled"]):
            filled += 1
    _c_set_info("CUPS %d/%d  •  SPARES %d" % [filled, cups.size(), spares])
    _c_set_sub("SPACE / SPLIT divides the jelly%s" % (" (from level 2)" if level < 2 else ""))

func _split() -> void:
    if finished or not can_split or jellies.size() != 1:
        return
    var j: Dictionary = jellies[0]
    var p: Vector2 = j["pos"]
    j["r"] = 19.0
    jellies.append({"pos": p + Vector2(36, -10), "vel": Vector2(200, -160), "r": 15.0, "mirror": true})
    SoundManager.play("split")
    spawn_particle(p, Vector2(0, -40), 0.35, ACCENT, 3.5, 60.0)

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_SPACE:
        _split()
    if event is InputEventScreenTouch and event.pressed:
        var p := (event as InputEventScreenTouch).position
        if Rect2(1050, 120, 190, 50).has_point(p):
            _split()

func _step(delta: float, steer: float) -> void:
    if finished:
        return
    for ji in range(jellies.size() - 1, -1, -1):
        var j: Dictionary = jellies[ji]
        var s := steer * (-1.0 if bool(j["mirror"]) else 1.0)
        var v: Vector2 = j["vel"]
        v.x = clampf(v.x + s * 620.0 * delta, -330.0, 330.0)
        v.y += 1150.0 * delta
        var p: Vector2 = (j["pos"] as Vector2) + v * delta
        var r := float(j["r"])
        if p.x < 60.0 + r:
            p.x = 60.0 + r
            v.x = absf(v.x) * 0.8
        if p.x > 1220.0 - r:
            p.x = 1220.0 - r
            v.x = -absf(v.x) * 0.8
        if p.y < 100.0 + r:
            p.y = 100.0 + r
            v.y = absf(v.y)
        if p.y >= FLOOR - r:
            # cup capture?
            var captured := false
            for c in cups:
                if not bool(c["filled"]) and absf(p.x - (c["pos"] as Vector2).x) < 40.0:
                    c["filled"] = true
                    captured = true
                    _c_add_score(200, c["pos"])
                    SoundManager.play("cup")
                    spawn_explosion(c["pos"] + Vector2(0, -18), ACCENT, 12, 160.0)
                    break
            if captured:
                jellies.remove_at(ji)
                _upd()
                continue
            var on_spike := false
            for sr in spikes:
                if (sr as Rect2).grow(4).has_point(Vector2(p.x, FLOOR)):
                    on_spike = true
            if on_spike:
                jellies.remove_at(ji)
                SoundManager.play("pop")
                _c_flash(0.5)
                _after_pop()
                continue
            p.y = FLOOR - r
            v.y = -sqrt(2.0 * 1150.0 * 300.0) # constant spring to ~300px apex
            v.x *= 0.92
            SoundManager.play("bounce", 0.9)
        j["pos"] = p
        j["vel"] = v
    var all_filled := true
    for c in cups:
        if not bool(c["filled"]):
            all_filled = false
    if all_filled:
        _c_add_score(spares * 60)
        SoundManager.play("win")
        _c_win("Every cup holds a jelly.")

func _after_pop() -> void:
    if jellies.is_empty():
        spares -= 1
        if spares < 0:
            _c_lose("The last jelly pops on the spikes.")
        else:
            jellies = [_mk_jelly(Vector2(300, 400), 26.0, false)]
            if cups.size() > 1:
                can_split = true
    _upd()

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if not finished:
        elapsed += delta
        var steer := _c_keys().x
        if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
            var mp := get_global_mouse_position()
            if not jellies.is_empty():
                steer = clampf((mp.x - (jellies[0]["pos"] as Vector2).x) / 140.0, -1.0, 1.0)
        _step(delta, steer)
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    # one cup on level 1: park the jelly over the cup and let it fall in
    var c0: Dictionary = cups[0]
    jellies[0]["pos"] = (c0["pos"] as Vector2) + Vector2(0, -80)
    jellies[0]["vel"] = Vector2(0, 60)
    for i in range(60):
        _step(0.016, 0.0)
        if finished:
            break
    return {"ok": finished and score > 0, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.03, 0.03, 0.06))
    draw_rect(Rect2(40, FLOOR, 1200, 8), Color(0.30, 0.34, 0.42))
    for sr in spikes:
        var r: Rect2 = sr
        for k in range(4):
            var bx := r.position.x + float(k) * 14.0
            draw_colored_polygon(PackedVector2Array([Vector2(bx, r.end.y), Vector2(bx + 7, r.position.y), Vector2(bx + 14, r.end.y)]), Color(0.85, 0.88, 0.95))
    for c in cups:
        var cp: Vector2 = c["pos"]
        var col: Color = ACCENT if bool(c["filled"]) else Color(0.9, 0.92, 1.0)
        draw_colored_polygon(PackedVector2Array([cp + Vector2(-40, -26), cp + Vector2(40, -26), cp + Vector2(28, 0), cp + Vector2(-28, 0)]), col)
    for j in jellies:
        var p: Vector2 = j["pos"]
        var r := float(j["r"])
        var squash := 1.0 + clampf(absf((j["vel"] as Vector2).y) / 2400.0, 0.0, 0.25)
        draw_circle(p, r, ACCENT if not bool(j["mirror"]) else ACCENT2)
        draw_circle(p + Vector2(-r * 0.3, -r * 0.35), r * 0.32, Color(1, 1, 1, 0.65))
        draw_circle(p + Vector2(r * 0.25, -r * 0.1), 3.5, Color(0.05, 0.1, 0.05))
    if can_split and jellies.size() == 1:
        var btn := Rect2(1050, 120, 190, 50)
        draw_rect(btn, Color(0.10, 0.14, 0.10))
        draw_rect(btn, ACCENT, false, 2.0)
        draw_string(ThemeDB.fallback_font, btn.get_center() + Vector2(0, 7), "SPLIT ✂", HORIZONTAL_ALIGNMENT_CENTER, -1, 19, Color(0.9, 1.0, 0.7))
    draw_string(ThemeDB.fallback_font, Vector2(26, 108), "steer the bounce — land in every cup", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.4))
    _c_draw_fx()

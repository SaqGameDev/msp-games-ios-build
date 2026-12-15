extends Node2D
## Flapforge — one-tap flier through forge gates; passing gates vents heat.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 8
const GAME_TITLE := "Flapforge"
const ACCENT := Color(1.000, 0.550, 0.200)
const ACCENT2 := Color(1.000, 0.850, 0.400)
const BIRD_X := 380.0

var bird_y := 360.0
var vy := 0.0
var gates: Array = []
var spawn_t := 0.0
var passed := 0
var quota := 8
var heat := 0.0
var speed := 210.0
var gap := 200.0
var dead := false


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
    bird_y = 360.0
    vy = 0.0
    gates = []
    spawn_t = 0.4
    passed = 0
    heat = 0.0
    dead = false
    speed = 195.0 + float(level) * 16.0
    gap = maxf(150.0, 205.0 - float(level) * 6.0)
    quota = 6 + level
    _c_banner("FORGE %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("GATES %d/%d" % [passed, quota])
    _c_set_sub("HEAT %d%% — pass gates to vent, cruise low to cool" % int(heat))

func _flap() -> void:
    if finished or dead:
        return
    vy = -445.0
    SoundManager.play("flap", randf_range(0.95, 1.08))
    spawn_particle(Vector2(BIRD_X - 16, bird_y + 10), Vector2(-60, 30), 0.35, ACCENT, 3.5)

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch and event.pressed:
        _flap()
    if event is InputEventMouseButton and event.pressed:
        _flap()
    if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_SPACE:
        _flap()

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    heat += delta * (5.0 + float(level) * 0.7)
    if bird_y > 560.0:
        heat = maxf(0.0, heat - delta * 16.0)
    if heat >= 100.0:
        heat = 100.0
        dead = true
        SoundManager.play("heat")
        _c_flash(0.9, Color(1, 0.5, 0.1))
        _c_lose("Overheated! Pass gates to vent heat.")
        queue_redraw()
        return
    vy += 1520.0 * delta
    bird_y += vy * delta
    if bird_y < 84.0:
        bird_y = 84.0
        vy = maxf(vy, 0.0)
    if bird_y > VH - 26.0:
        SoundManager.play("hit")
        _c_lose("Down in the slag.")
        queue_redraw()
        return
    spawn_t -= delta
    if spawn_t <= 0.0:
        spawn_t = 1.55
        var gy := randf_range(190.0, 520.0)
        gates.append({"x": VW + 40.0, "gy": gy, "scored": false})
    for i in range(gates.size() - 1, -1, -1):
        var g: Dictionary = gates[i]
        g["x"] = float(g["x"]) - speed * delta
        if not bool(g["scored"]) and float(g["x"]) < BIRD_X - 26.0:
            g["scored"] = true
            _pass_gate()
            if finished:
                queue_redraw()
                return
        if float(g["x"]) < -70.0:
            gates.remove_at(i)
            continue
        gates[i] = g
        # collision: gate column near bird
        if absf(float(g["x"]) - BIRD_X) < 30.0:
            if absf(bird_y - float(g["gy"])) > gap * 0.5 - 16.0:
                SoundManager.play("hit")
                _c_flash()
                _c_lose("Clipped a forge gate.")
                queue_redraw()
                return
    if int(elapsed * 4.0) != int((elapsed - delta) * 4.0):
        _upd()
    queue_redraw()

func _pass_gate() -> void:
    passed += 1
    heat = maxf(0.0, heat - 26.0)
    _c_add_score(100, Vector2(BIRD_X, bird_y - 30.0))
    SoundManager.play("score")
    if passed >= quota:
        _c_win("Forge cleared — %d gates, heat mastered." % passed)
    _upd()

func smoke_exercise() -> Dictionary:
    # the bird falls and dies unattended during the harness's real-time waits,
    # so reset to a fresh level first (score is a framework var and survives)
    finished = false
    _start_level()
    var before := score
    gates.append({"x": BIRD_X - 20.0, "gy": bird_y + 90.0, "scored": false})
    _process(0.35)
    return {"ok": score > before and passed >= 1, "passed": passed, "heat": int(heat)}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.07, 0.03, 0.02))
    for i in range(14):
        var fx := fmod(float(i) * 173.0 - elapsed * 40.0, VW + 80.0) - 40.0
        var fy := 660.0 - fmod(elapsed * 55.0 + float(i) * 61.0, 120.0)
        draw_circle(Vector2(fx, fy), 3.0, Color(1, 0.6, 0.25, 0.5))
    draw_rect(Rect2(0, VH - 18, VW, 18), Color(0.45, 0.16, 0.05))
    draw_rect(Rect2(0, VH - 22, VW, 4), Color(1, 0.55, 0.15))
    for g in gates:
        var gx := float(g["x"])
        var gy := float(g["gy"])
        var col := Color(0.55, 0.30, 0.22)
        draw_rect(Rect2(gx - 26, 70, 52, gy - gap * 0.5 - 70.0), col)
        draw_rect(Rect2(gx - 26, gy + gap * 0.5, 52, VH - 18 - (gy + gap * 0.5)), col)
        draw_rect(Rect2(gx - 30, gy - gap * 0.5 - 12, 60, 12), ACCENT)
        draw_rect(Rect2(gx - 30, gy + gap * 0.5, 60, 12), ACCENT)
    # heat gauge
    var hr := Rect2(490, 688, 300, 13)
    draw_rect(hr, Color(0, 0, 0, 0.55))
    var hc := Color(1, 0.55, 0.15).lerp(Color(1, 0.15, 0.1), heat / 100.0)
    draw_rect(Rect2(hr.position, Vector2(hr.size.x * heat / 100.0, hr.size.y)), hc)
    draw_string(ThemeDB.fallback_font, hr.position + Vector2(0, -5), "HEAT", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.6))
    # bird (steel sparrow)
    var tilt := clampf(vy / 900.0, -0.5, 0.7)
    var c := Vector2(BIRD_X, bird_y)
    draw_circle(c, 17.0, Color(0.92, 0.95, 1.0))
    draw_circle(c + Vector2(12, -6), 10.0, Color(0.80, 0.86, 0.95))
    draw_circle(c + Vector2(15, -7), 2.6, Color(0.08, 0.08, 0.1))
    draw_colored_polygon(PackedVector2Array([c + Vector2(20, -3), c + Vector2(32, 1), c + Vector2(20, 4)]), ACCENT2)
    var wing_y := sin(elapsed * (18.0 if vy < 0.0 else 7.0)) * 6.0
    draw_colored_polygon(PackedVector2Array([c + Vector2(-4, 0), c + Vector2(-22, -8 + wing_y), c + Vector2(-16, 6)]), ACCENT)
    draw_colored_polygon(PackedVector2Array([c + Vector2(-16, 0), c + Vector2(-30, -4 - tilt * 8.0), c + Vector2(-28, 5)]), Color(0.6, 0.65, 0.75))
    _c_draw_fx()

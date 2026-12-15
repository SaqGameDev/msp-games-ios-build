extends Node2D
## Liftloon — balloon rescue: ride layered winds, lift castaways gently, mind the fuel.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Liftloon"
const ACCENT := Color(1.000, 0.550, 0.450)
const ACCENT2 := Color(0.550, 0.850, 1.000)

var balloon := Vector2(150, 300)
var vel := Vector2.ZERO
var burning := false
var fuel := 100.0
var castaways: Array = [] # {pos, state: wait|aboard|home}
var birds: Array = [] # {pos, vx}
var aboard := 0
var delivered := 0
var quota := 3
var home_pad := Rect2(60, 596, 190, 26)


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
    balloon = Vector2(150, 300)
    vel = Vector2.ZERO
    fuel = 100.0
    aboard = 0
    delivered = 0
    quota = 2 + level / 2
    var rng := RandomNumberGenerator.new()
    rng.seed = level * 421 + 41
    castaways = []
    for i in range(quota + 1):
        castaways.append({"pos": Vector2(rng.randf_range(430, 1180), rng.randf_range(480, 590)), "state": "wait"})
    birds = []
    for i in range(level / 2):
        birds.append({"pos": Vector2(rng.randf_range(400, 1200), rng.randf_range(150, 420)), "vx": -rng.randf_range(40, 75)})
    _c_banner("RESCUE %d" % level, 1.2)
    _upd()

func _waiting() -> int:
    var n := 0
    for c in castaways:
        if String(c["state"]) == "wait":
            n += 1
    return n

func _upd() -> void:
    _c_set_info("SAVED %d/%d  •  ABOARD %d  •  FUEL %d" % [delivered, quota, aboard, int(fuel)])
    _c_set_sub("Descend gently onto castaways; bring them back to the home pad")

func _wind_at(y: float) -> float:
    # three wind bands
    if y < 240.0:
        return 120.0
    if y < 430.0:
        return -85.0
    return 55.0

func _step(delta: float, lift: bool, steer: float) -> void:
    if finished:
        return
    burning = lift and fuel > 0.0
    if burning:
        fuel -= 15.0 * delta
        vel.y -= 330.0 * delta
        SoundManager.play("burn", 0.3)
    vel.y += 150.0 * delta # gravity sag
    vel.x += (_wind_at(balloon.y) - vel.x) * delta * 1.4
    vel.x += steer * 210.0 * delta
    vel = vel.clamp(Vector2(-240, -215), Vector2(240, 235))
    balloon += vel * delta
    balloon.x = clampf(balloon.x, 46, 1234)
    if balloon.y < 92.0:
        balloon.y = 92.0
        vel.y = maxf(vel.y, 0.0)
    var basket := balloon + Vector2(0, 58)
    # ground / pad contact
    if basket.y >= 622.0:
        basket.y = 622.0
        balloon.y = 622.0 - 58.0
        if vel.y > 175.0:
            _c_flash(0.7)
            _c_shake(9.0)
            SoundManager.play("crash")
            _c_lose("Too hard a landing — the basket breaks.")
            return
        vel.y = 0.0
        # gentle pad delivery
        if home_pad.has_point(Vector2(basket.x, 622)) and aboard > 0:
            delivered += aboard
            _c_add_score(aboard * 140, balloon)
            SoundManager.play("deliver")
            for c in castaways:
                if String(c["state"]) == "aboard":
                    c["state"] = "home"
            aboard = 0
            fuel = minf(100.0, fuel + 30.0)
            _upd()
    # pickups: basket near a waiting castaway AND descending gently or settled near
    for c in castaways:
        if String(c["state"]) == "wait":
            var cp: Vector2 = c["pos"]
            if basket.distance_to(cp + Vector2(0, -6)) < 40.0 and absf(vel.y) < 190.0:
                c["state"] = "aboard"
                aboard += 1
                _c_add_score(60, cp)
                SoundManager.play("pickup")
                _upd()
    for b in birds:
        var bp: Vector2 = b["pos"]
        bp.x += float(b["vx"]) * delta
        if bp.x < -30.0:
            bp.x = 1310.0
        b["pos"] = bp
        if balloon.distance_to(bp) < 40.0:
            _c_flash(0.7)
            SoundManager.play("bird")
            _c_lose("A bird tears the envelope mid-flight.")
            return
    if fuel <= 0.0 and balloon.y < 500.0 and vel.y > 40.0 and basket.y < 600.0:
        pass # still gliding; landing check above resolves the run
    if delivered >= quota:
        _c_add_score(int(fuel) * 2)
        SoundManager.play("cheer")
        SoundManager.play("win")
        _c_win("Every castaway home before dark.")
        return
    if fuel <= 0.0 and basket.y >= 621.0 and delivered < quota:
        _c_lose("Out of fuel on the ground, rescues unfinished.")

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if not finished:
        elapsed += delta
        var lift := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
        var steer := _c_keys().x
        if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
            var mp := get_global_mouse_position()
            steer = clampf((mp.x - balloon.x) / 160.0, -1.0, 1.0)
        _step(delta, lift, steer)
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    # fly a rescue honestly: target the nearest waiting castaway, sink gently, then home
    var phase := "fetch"
    var steps := 0
    while not finished and steps < 2400:
        steps += 1
        var target := Vector2.ZERO
        if aboard > 0:
            phase = "home"
        if phase == "fetch":
            var bd := 1e9
            for c in castaways:
                if String(c["state"]) == "wait":
                    var cp: Vector2 = c["pos"]
                    if balloon.distance_squared_to(cp) < bd:
                        bd = balloon.distance_squared_to(cp)
                        target = cp + Vector2(0, -64)
            if target == Vector2.ZERO:
                phase = "home"
                target = Vector2(150, 500)
        else:
            target = Vector2(150, 540)
            if delivered >= quota:
                break
            if aboard == 0 and balloon.y > 480.0:
                phase = "fetch"
        var steer := clampf((target.x - balloon.x) / 90.0, -1.0, 1.0)
        var lift := false
        # altitude control: burn if below target line or sinking fast near ground target
        var want_y := target.y
        if balloon.y > want_y + 26.0:
            lift = true
        if vel.y > 120.0 and balloon.y > want_y - 60.0:
            lift = true
        if balloon.y < want_y - 90.0:
            lift = false
        _step(0.03, lift, steer)
    return {"ok": (delivered > 0 or aboard > 0) and score > 0, "delivered": delivered, "aboard": aboard, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.03, 0.05, 0.10))
    # wind bands
    var bands := [[110.0, 240.0, 120.0], [240.0, 430.0, -85.0], [430.0, 596.0, 55.0]]
    for i in range(3):
        var top: float = bands[i][0]
        var bot: float = bands[i][1]
        var w: float = bands[i][2]
        draw_rect(Rect2(0, top, VW, bot - top), Color(0.5, 0.7, 1.0, 0.045))
        var dirn := 1.0 if w > 0.0 else -1.0
        for k in range(6):
            var ax := fmod(float(k) * 260.0 + elapsed * w, 1400.0) - 60.0
            var ay := (top + bot) * 0.5 + sin(float(k) * 2.0) * 22.0
            draw_line(Vector2(ax, ay), Vector2(ax + dirn * 34, ay), Color(0.7, 0.85, 1.0, 0.5), 3.0)
            draw_line(Vector2(ax + dirn * 34, ay), Vector2(ax + dirn * 22, ay - 6), Color(0.7, 0.85, 1.0, 0.5), 3.0)
            draw_line(Vector2(ax + dirn * 34, ay), Vector2(ax + dirn * 22, ay + 6), Color(0.7, 0.85, 1.0, 0.5), 3.0)
    # islands + castaways
    draw_rect(Rect2(0, 622, VW, 98), Color(0.10, 0.16, 0.10))
    draw_rect(home_pad, Color(1, 0.85, 0.4, 0.35))
    draw_rect(home_pad, Color(1, 0.85, 0.4), false, 2.5)
    draw_string(ThemeDB.fallback_font, home_pad.get_center() + Vector2(0, 44), "HOME", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color(1, 0.9, 0.5))
    for c in castaways:
        var cp: Vector2 = c["pos"]
        draw_rect(Rect2(cp.x - 40, 616, 80, 8), Color(0.3, 0.24, 0.14))
        if String(c["state"]) == "wait":
            draw_circle(cp + Vector2(0, -18), 8, Color(0.98, 0.85, 0.7))
            draw_rect(Rect2(cp - Vector2(6, 12), Vector2(12, 18)), Color(1, 0.55, 0.4))
            draw_line(cp + Vector2(6, -10), cp + Vector2(16, -26), Color(0.98, 0.85, 0.7), 3.0)
    for b in birds:
        var bp: Vector2 = b["pos"]
        draw_circle(bp, 8, Color(0.15, 0.15, 0.2))
        var flap := sin(elapsed * 14.0 + bp.x) * 6.0
        draw_line(bp, bp + Vector2(-15, -6 - flap), Color(0.15, 0.15, 0.2), 3.0)
        draw_line(bp, bp + Vector2(15, -6 - flap), Color(0.15, 0.15, 0.2), 3.0)
    # balloon
    draw_circle(balloon, 40, ACCENT)
    draw_circle(balloon - Vector2(12, 10), 15, Color(1, 1, 1, 0.35))
    draw_line(balloon + Vector2(-24, 30), balloon + Vector2(-9, 52), Color(0.8, 0.75, 0.7), 2.0)
    draw_line(balloon + Vector2(24, 30), balloon + Vector2(9, 52), Color(0.8, 0.75, 0.7), 2.0)
    draw_rect(Rect2(balloon + Vector2(-13, 52), Vector2(26, 18)), Color(0.55, 0.38, 0.2))
    if burning:
        draw_colored_polygon(PackedVector2Array([balloon + Vector2(-6, 50), balloon + Vector2(6, 50), balloon + Vector2(0, 34)]), Color(1, 0.6, 0.2))
    if aboard > 0:
        draw_circle(balloon + Vector2(0, 60), 6, Color(0.98, 0.85, 0.7))
    draw_string(ThemeDB.fallback_font, Vector2(26, 108), "hold SPACE / touch to burn — ride the wind bands", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.45))
    _c_draw_fx()

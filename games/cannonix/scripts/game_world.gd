extends Node2D
## Cannonix — cannon artillery: angle, powder and wind against a moving fleet.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Cannonix"
const ACCENT := Color(1.000, 0.650, 0.250)
const ACCENT2 := Color(0.550, 0.850, 1.000)
const MUZZLE := Vector2(110, 610)
const GRAV := 320.0

var angle_deg := 45.0
var power := 400.0
var wind := 0.0
var ships: Array = [] # {pos, vx, hp}
var balls: Array = [] # {pos, vel}
var powder := 8
var hits := 0
var quota := 3
var spawn_timer := 0.5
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
    rng.seed = level * 631 + 47
    angle_deg = 45.0
    power = 400.0
    wind = rng.randf_range(-50.0, 50.0)
    ships = []
    balls = []
    powder = 6 + level
    hits = 0
    quota = 2 + level / 2
    spawn_timer = 0.5
    _c_banner("BATTERY %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("HITS %d/%d  •  POWDER %d  •  WIND %+d" % [hits, quota, powder, int(wind)])
    _c_set_sub("W/S angle, A/D powder, SPACE to fire — lead moving ships")

func _spawn_ship() -> void:
    var hp := 1
    if level >= 5 and rng.randf() < 0.4:
        hp = 2
    ships.append({"pos": Vector2(1340, rng.randf_range(200, 420)), "vx": -rng.randf_range(25.0, 50.0), "hp": hp})

func _fire() -> void:
    if finished or powder <= 0:
        return
    powder -= 1
    var a := deg_to_rad(angle_deg)
    var v := Vector2(cos(a) * power, -sin(a) * power)
    balls.append({"pos": MUZZLE, "vel": v})
    SoundManager.play("fire")
    _upd()

func _sim_hit(sx: float, sy: float, svx: float, ang: float, pow_: float, w: float) -> bool:
    var p := MUZZLE
    var v := Vector2(cos(ang) * pow_, -sin(ang) * pow_)
    var t := 0.0
    while t < 5.0:
        t += 0.02
        v.y += GRAV * 0.02
        v.x += w * 0.02
        p += v * 0.02
        var shipx := sx + svx * t
        if p.distance_to(Vector2(shipx, sy)) < 32.0:
            return true
        if p.y > 700.0 or p.x > 1400.0:
            return false
    return false

func _tick(dt: float) -> void:
    if finished:
        return
    spawn_timer -= dt
    if spawn_timer <= 0.0:
        spawn_timer = maxf(2.0, 3.5 - float(level) * 0.2)
        _spawn_ship()
    for i in range(ships.size() - 1, -1, -1):
        var s: Dictionary = ships[i]
        var p: Vector2 = s["pos"]
        p.x += float(s["vx"]) * dt
        s["pos"] = p
        if p.x < -80.0:
            ships.remove_at(i)
    for i in range(balls.size() - 1, -1, -1):
        var b: Dictionary = balls[i]
        var p: Vector2 = b["pos"]
        var v: Vector2 = b["vel"]
        v.y += GRAV * dt
        v.x += wind * dt
        p += v * dt
        b["pos"] = p
        b["vel"] = v
        var done := false
        for j in range(ships.size() - 1, -1, -1):
            var s: Dictionary = ships[j]
            var sp: Vector2 = s["pos"]
            if p.distance_to(sp) < 34.0:
                var hp := int(s["hp"]) - 1
                s["hp"] = hp
                hits += 1
                _c_add_score(150, sp)
                SoundManager.play("hit")
                spawn_explosion(sp, ACCENT, 14, 220.0)
                if hp <= 0:
                    ships.remove_at(j)
                    _c_add_score(100, sp)
                done = true
                break
        if done:
            balls.remove_at(i)
            if hits >= quota:
                _c_add_score(powder * 25)
                SoundManager.play("win")
                _c_win("The fleet is sunk.")
                _upd()
                return
            continue
        if p.y > 700.0 or p.x > 1400.0 or p.x < -40.0:
            balls.remove_at(i)
            SoundManager.play("splash")
    if powder <= 0 and balls.size() == 0 and hits < quota:
        _c_lose("Out of powder, fleet still afloat.")
    _upd()

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventKey and event.pressed and not event.echo:
        var k := (event as InputEventKey).keycode
        if k == KEY_W or k == KEY_UP:
            angle_deg = minf(75.0, angle_deg + 2.0)
        elif k == KEY_S or k == KEY_DOWN:
            angle_deg = maxf(15.0, angle_deg - 2.0)
        elif k == KEY_D or k == KEY_RIGHT:
            power = minf(700.0, power + 20.0)
        elif k == KEY_A or k == KEY_LEFT:
            power = maxf(100.0, power - 20.0)
        elif k == KEY_SPACE:
            _fire()
        _upd()
        queue_redraw()

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if not finished:
        elapsed += delta
        _tick(delta)
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    _spawn_ship()
    var guard := 0
    while not finished and guard < 40:
        guard += 1
        if ships.size() == 0:
            _spawn_ship()
        var s: Dictionary = ships[0]
        var sp: Vector2 = s["pos"]
        var svx: float = float(s["vx"])
        var found := false
        var fa := 45.0
        var fp := 400.0
        for ai in range(20, 71, 2):
            for pi in range(200, 701, 20):
                if _sim_hit(sp.x, sp.y, svx, deg_to_rad(float(ai)), float(pi), wind):
                    fa = float(ai)
                    fp = float(pi)
                    found = true
                    break
            if found:
                break
        if not found:
            ships.remove_at(0)
            continue
        angle_deg = fa
        power = fp
        _fire()
        var steps := 0
        while balls.size() > 0 and steps < 1000:
            steps += 1
            _tick(0.02)
        if hits >= quota:
            break
    return {"ok": hits > 0 and score > 0, "hits": hits, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.07, 0.08, 0.13))
    draw_rect(Rect2(0, 560, VW, 160), Color(0.10, 0.25, 0.35))
    draw_rect(Rect2(0, 560, VW, 6), Color(0.85, 0.75, 0.45))
    for s in ships:
        var sd: Dictionary = s
        var p: Vector2 = sd["pos"]
        draw_rect(Rect2(p.x - 44, p.y - 12, 88, 24), Color(0.45, 0.35, 0.25))
        draw_rect(Rect2(p.x - 12, p.y - 38, 24, 28), Color(0.65, 0.60, 0.55))
        if int(sd["hp"]) >= 2:
            draw_rect(Rect2(p.x - 44, p.y - 12, 88, 24), Color(0.5, 0.55, 0.60, 0.6))
    var a := deg_to_rad(angle_deg)
    var barrel_end := MUZZLE + Vector2(cos(a), -sin(a)) * 62.0
    draw_line(MUZZLE, barrel_end, Color(0.25, 0.25, 0.28), 14.0)
    draw_circle(MUZZLE, 22, Color(0.35, 0.35, 0.40))
    for b in balls:
        var bd: Dictionary = b
        draw_circle(bd["pos"], 8, Color(0.15, 0.15, 0.15))
        draw_circle(bd["pos"], 8, ACCENT, false, 2.0)
    draw_string(ThemeDB.fallback_font, Vector2(110, 570), "ANGLE %d  POWDER %d" % [int(angle_deg), int(power)], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1))
    _c_draw_fx()

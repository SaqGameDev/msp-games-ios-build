extends Node2D
## Turretrix — one rotating turret defends the skyline from falling meteors.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Turretrix"
const ACCENT := Color(0.950, 0.850, 0.500)
const ACCENT2 := Color(1.000, 0.500, 0.400)
const TURRET := Vector2(640, 642)
const CITY_Y := 668.0

var aim_ang := -PI / 2.0
var meteors: Array = [] # {pos, vel, kind, hp}
var shells: Array = []   # {pos, vel}
var rockets: Array = []  # {pos, vel}
var buildings: Array = [] # Rect2 with hp in parallel array
var b_hp: Array = []
var city_hp := 100
var integrity_need := 40
var kills := 0
var kills_need := 14
var spawn_t := 0.0
var fire_cd := 0.0
var rocket_t := 0.0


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
    meteors = []
    shells = []
    rockets = []
    aim_ang = -PI / 2.0
    city_hp = 100
    integrity_need = 35 + level * 2
    kills = 0
    kills_need = 11 + level * 2
    spawn_t = 0.5
    fire_cd = 0.0
    rocket_t = 6.0
    buildings = []
    b_hp = []
    var x := 90.0
    while x < 1160.0:
        var w := randf_range(70, 120)
        var h := randf_range(40, 92)
        buildings.append(Rect2(x, CITY_Y - h, w, h))
        b_hp.append(2)
        x += w + 14.0
    _c_banner("SIEGE %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("CITY %d%%  •  KILLS %d/%d" % [city_hp, kills, kills_need])
    _c_set_sub("Aim with mouse / arrows — click or SPACE to fire")

func _spawn() -> void:
    var rng := RandomNumberGenerator.new()
    rng.randomize()
    var kind := "rock"
    var roll := rng.randf()
    if level >= 5 and roll < 0.24:
        kind = "split"
    elif level >= 8 and roll > 0.86:
        kind = "swift"
    var from := Vector2(rng.randf_range(80, 1200), 96.0)
    var target_x := rng.randf_range(200, 1080)
    var fall := rng.randf_range(52.0, 78.0) + float(level) * 5.0
    if kind == "swift":
        fall *= 1.45
    var velv := Vector2((target_x - from.x) * 0.12, fall)
    meteors.append({"pos": from, "vel": velv, "kind": kind, "hp": 1})

func _fire() -> void:
    if finished or fire_cd > 0.0:
        return
    fire_cd = 0.22
    var dirv := Vector2(cos(aim_ang), sin(aim_ang))
    shells.append({"pos": TURRET + dirv * 40.0, "vel": dirv * 640.0})
    SoundManager.play("fire")
    spawn_particle(TURRET + dirv * 44.0, dirv * 60.0, 0.15, ACCENT2, 3.0)

func _fire_rocket() -> void:
    # homing rocket every ~6 s of survival at higher levels
    if meteors.is_empty():
        return
    var dirv := Vector2(cos(aim_ang), sin(aim_ang))
    rockets.append({"pos": TURRET + dirv * 40.0, "vel": dirv * 380.0})
    SoundManager.play("rocket")

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventMouseMotion:
        var mp := (event as InputEventMouseMotion).position
        if mp.distance_to(TURRET) > 20.0:
            aim_ang = clampf((mp - TURRET).angle(), -PI + 0.15, -0.15)
    if event is InputEventMouseButton and event.pressed:
        _fire()
    if event is InputEventScreenTouch and event.pressed:
        var tp := (event as InputEventScreenTouch).position
        if tp.distance_to(TURRET) > 20.0:
            aim_ang = clampf((tp - TURRET).angle(), -PI + 0.15, -0.15)
        _fire()
    if event is InputEventKey and event.pressed and not event.echo:
        if (event as InputEventKey).keycode == KEY_SPACE:
            _fire()

func _meteor_hit(m: Dictionary, pos: Vector2) -> void:
    kills += 1
    _c_add_score(70, pos)
    SoundManager.play("boom")
    spawn_explosion(pos, ACCENT, 14, 220.0)
    if str(m["kind"]) == "split":
        for s in range(2):
            meteors.append({"pos": pos + Vector2(randf_range(-24, 24), -8), "vel": Vector2(randf_range(-30, 30), 95.0), "kind": "shard", "hp": 1})

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    var keys := _c_keys()
    if keys.x != 0.0:
        aim_ang = clampf(aim_ang + keys.x * 2.2 * delta, -PI + 0.15, -0.15)
    fire_cd = maxf(0.0, fire_cd - delta)
    if level >= 6:
        rocket_t -= delta
        if rocket_t <= 0.0:
            rocket_t = 6.0
            _fire_rocket()
    spawn_t -= delta
    if spawn_t <= 0.0:
        spawn_t = randf_range(0.9, 1.5) * clampf(15.0 / float(11 + level), 0.6, 1.1)
        _spawn()
    for i in range(shells.size() - 1, -1, -1):
        var s: Dictionary = shells[i]
        var p := (s["pos"] as Vector2) + (s["vel"] as Vector2) * delta
        s["pos"] = p
        var hit := false
        for m in meteors.duplicate():
            if p.distance_to(m["pos"] as Vector2) < 24.0:
                meteors.erase(m)
                _meteor_hit(m, p)
                hit = true
                break
        if hit or p.y < 70.0 or p.x < -20.0 or p.x > VW + 20.0:
            shells.remove_at(i)
        else:
            shells[i] = s
    for i in range(rockets.size() - 1, -1, -1):
        var r: Dictionary = rockets[i]
        var p := r["pos"] as Vector2
        var v := r["vel"] as Vector2
        if not meteors.is_empty():
            var tgt := meteors[0]["pos"] as Vector2
            var want := (tgt - p).normalized() * 400.0
            v = v.lerp(want, delta * 3.2)
        p += v * delta
        r["pos"] = p
        r["vel"] = v
        var hit := false
        for m in meteors.duplicate():
            if p.distance_to(m["pos"] as Vector2) < 26.0:
                meteors.erase(m)
                _meteor_hit(m, p)
                hit = true
                break
        if hit or p.y < 60.0:
            rockets.remove_at(i)
        else:
            rockets[i] = r
    for i in range(meteors.size() - 1, -1, -1):
        var m: Dictionary = meteors[i]
        var p := (m["pos"] as Vector2) + (m["vel"] as Vector2) * delta
        m["pos"] = p
        if p.y >= CITY_Y - 12.0:
            meteors.remove_at(i)
            var dmg := 16 if str(m["kind"]) != "shard" else 8
            city_hp -= dmg
            SoundManager.play("impact")
            _c_flash(0.5)
            _c_shake(5.0)
            spawn_explosion(Vector2(p.x, CITY_Y - 10), Color(1, 0.55, 0.3), 16, 240.0)
            for bi in range(buildings.size()):
                if (buildings[bi] as Rect2).grow(6.0).has_point(Vector2(p.x, CITY_Y - 14)):
                    b_hp[bi] = maxi(0, int(b_hp[bi]) - 1)
            _upd()
            if city_hp <= 0:
                _c_lose("The skyline is rubble.")
                queue_redraw()
                return
        else:
            meteors[i] = m
    if kills >= kills_need:
        if city_hp >= integrity_need:
            _c_add_score(200 + city_hp)
            _c_win("The city still stands — %d%% strong." % city_hp)
        else:
            _c_lose("Threats down, but the city fell below safe integrity.")
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    var before := kills
    # meteor dead overhead; aim straight up and fire through the real path
    meteors.append({"pos": TURRET + Vector2(0, -190), "vel": Vector2(0, 30), "kind": "rock", "hp": 1})
    aim_ang = -PI / 2.0
    _fire()
    for i in range(50):
        _process(0.016)
        if kills > before:
            break
    return {"ok": kills > before, "kills": kills}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.03, 0.08))
    for i in range(40):
        var sx := fmod(float(i * 229), VW)
        var sy := fmod(float(i * 67), 380.0) + 40.0
        draw_circle(Vector2(sx, sy), 1.6, Color(1, 1, 1, 0.4))
    draw_rect(Rect2(0, CITY_Y, VW, VH - CITY_Y), Color(0.05, 0.05, 0.07))
    for bi in range(buildings.size()):
        var rect := buildings[bi] as Rect2
        var hp := int(b_hp[bi])
        var col := Color(0.20, 0.22, 0.30) if hp == 2 else (Color(0.16, 0.16, 0.20) if hp == 1 else Color(0.10, 0.09, 0.10))
        draw_rect(rect, col)
        if hp > 0:
            for wy in range(int(rect.size.y / 18.0)):
                for wx in range(int(rect.size.x / 20.0)):
                    if (wx * 3 + wy + bi) % 3 != 0:
                        draw_rect(Rect2(rect.position + Vector2(6 + wx * 20, 6 + wy * 18), Vector2(8, 10)), Color(1.0, 0.85, 0.45, 0.8))
    for m in meteors:
        var p := m["pos"] as Vector2
        var k := str(m["kind"])
        var r := 13.0 if k != "shard" else 8.0
        var col := Color(0.85, 0.5, 0.35) if k == "rock" else (Color(0.95, 0.65, 0.4) if k == "split" else (Color(1.0, 0.8, 0.5) if k == "swift" else Color(0.8, 0.6, 0.45)))
        draw_circle(p + Vector2(0, -r - 6), r * 0.5, Color(1, 0.5, 0.25, 0.5))
        draw_circle(p, r, col)
    for s in shells:
        draw_circle(s["pos"] as Vector2, 4.5, Color(1, 0.95, 0.6))
    for r in rockets:
        var rp := r["pos"] as Vector2
        draw_circle(rp, 6.0, ACCENT2)
        draw_circle(rp, 3.0, Color.WHITE)
    # turret
    var dirv := Vector2(cos(aim_ang), sin(aim_ang))
    draw_circle(TURRET, 20.0, Color(0.25, 0.28, 0.35))
    draw_line(TURRET, TURRET + dirv * 42.0, Color(0.6, 0.65, 0.75), 9.0)
    draw_circle(TURRET, 10.0, ACCENT)
    _c_draw_fx()

extends Node2D
## Orebit — asteroids-style mining. Blast rocks, haul ore, dock to sell,
## upgrade between sectors, meet the quota. Drones from sector 3.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 6
const GAME_TITLE := "Orebit"
const ACCENT := Color(1.000, 0.630, 0.370)
const ACCENT2 := Color(0.490, 0.910, 1.000)
const FIELD := Rect2(36, 100, 1208, 584)
const SECTORS := {
    1: {"quota": 60, "rocks": 7, "drones": 0},
    2: {"quota": 110, "rocks": 9, "drones": 0},
    3: {"quota": 170, "rocks": 10, "drones": 2},
    4: {"quota": 240, "rocks": 11, "drones": 3},
    5: {"quota": 320, "rocks": 12, "drones": 4},
    6: {"quota": 420, "rocks": 13, "drones": 5},
}

var ship := Vector2(640, 390)
var ship_vel := Vector2.ZERO
var ship_ang: float = -PI / 2.0
var hull: float = 100.0
var rocks: Array = []
var ores: Array = []
var shots: Array = []
var drones: Array = []
var cargo: int = 0
var cargo_max: int = 6
var credits_banked: int = 0
var fire_t: float = 0.0
var fire_rate: float = 0.22
var thrust_pow: float = 300.0
var hurt_t: float = 0.0
var docked: bool = false
var shop_buttons: Array = []
var bought: Dictionary = {}
var station := Vector2(640, 392)
var thrust_fx_t: float = 0.0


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
    var cfg: Dictionary = SECTORS[level]
    ship = Vector2(640, 500)
    ship_vel = Vector2.ZERO
    ship_ang = -PI / 2.0
    hull = 100.0
    cargo = 0
    credits_banked = 0
    cargo_max = 6
    fire_rate = 0.22
    thrust_pow = 300.0
    rocks = []
    ores = []
    shots = []
    drones = []
    docked = false
    shop_buttons = []
    bought = {}
    var rng := RandomNumberGenerator.new()
    rng.seed = 3000 + level * 307
    for i in range(int(cfg["rocks"])):
        var p := Vector2(rng.randf_range(100, 1180), rng.randf_range(150, 630))
        if p.distance_to(station) < 140.0:
            p.x += 200.0
        rocks.append({"pos": p, "vel": Vector2(rng.randf_range(-26, 26), rng.randf_range(-20, 20)), "size": 3, "r": 44.0, "rot": rng.randf_range(0, TAU), "vr": rng.randf_range(-0.5, 0.5)})
    for i in range(int(cfg["drones"])):
        drones.append({"pos": Vector2(rng.randf_range(100, 1180), rng.randf_range(140, 300)), "hp": 40.0, "fire_t": rng.randf_range(1.5, 3.0), "flash": 0.0})
    _c_banner("SECTOR %d" % level, 1.5)
    _update_info()

func _update_info() -> void:
    var cfg: Dictionary = SECTORS[level]
    _c_set_info("ORE %d cr / QUOTA %d   CARGO %d/%d   HULL %d" % [credits_banked, int(cfg["quota"]), cargo, cargo_max, int(maxf(hull, 0.0))])
    _c_set_sub("Dock at the station (centre) to sell ore")

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and docked:
        _tap_shop(get_global_mouse_position())
    if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
        var tp := get_canvas_transform().affine_inverse() * (event as InputEventScreenTouch).position
        if docked:
            _tap_shop(tp)

func _tap_shop(p: Vector2) -> void:
    for b in shop_buttons:
        if (b["rect"] as Rect2).has_point(p):
            _do_shop(str(b["id"]))
            return

func _do_shop(id: String) -> void:
    if id == "depart":
        if credits_banked >= int(SECTORS[level]["quota"]):
            _c_add_score(credits_banked)
            _c_win("Quota smashed — %d cr banked. The belt provides." % credits_banked, "%d cr" % credits_banked)
        return
    if bool(bought.get(id, false)):
        return
    var costs := {"cargo": 80, "thrust": 70, "blaster": 90, "hull": 60}
    var cost := int(costs[id])
    if credits_banked - _spent() < cost:
        SoundManager.play("alarm", 0.7)
        return
    bought[id] = true
    SoundManager.play("dock", 1.1)
    match id:
        "cargo":
            cargo_max += 4
        "thrust":
            thrust_pow *= 1.3
        "blaster":
            fire_rate = maxf(0.11, fire_rate * 0.65)
        "hull":
            hull = 100.0
    _build_shop()
    _update_info()

func _spent() -> int:
    var costs := {"cargo": 80, "thrust": 70, "blaster": 90, "hull": 60}
    var s := 0
    for k in bought.keys():
        if bool(bought[k]):
            s += int(costs[k])
    return s

func _wallet() -> int:
    return credits_banked - _spent()

func _build_shop() -> void:
    shop_buttons = []
    var items := [
        {"id": "cargo", "label": "CARGO +4 — 80cr"},
        {"id": "thrust", "label": "THRUSTERS +30% — 70cr"},
        {"id": "blaster", "label": "BLASTER +50% — 90cr"},
        {"id": "hull", "label": "REPAIR HULL — 60cr"},
    ]
    for i in range(items.size()):
        var it: Dictionary = items[i]
        it["rect"] = Rect2(390, 250 + i * 62, 500, 50)
        shop_buttons.append(it)
    shop_buttons.append({"id": "depart", "label": "DEPART ▶ (needs quota)", "rect": Rect2(390, 250 + 4 * 62, 500, 50)})

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    if hurt_t > 0.0:
        hurt_t -= delta
    var cfg: Dictionary = SECTORS[level]
    # docking state
    var near_station := ship.distance_to(station) < 58.0 and ship_vel.length() < 60.0
    if near_station and not docked:
        docked = true
        if cargo > 0:
            var gain := cargo * 10
            credits_banked += gain
            _c_add_score(gain, station)
            add_floater(station + Vector2(0, -50), "+%d cr" % gain, ACCENT)
            cargo = 0
            SoundManager.play("dock")
        hull = minf(100.0, hull + 12.0)
        _build_shop()
        _update_info()
    elif not near_station and docked:
        docked = false
        shop_buttons = []
    if docked:
        var want_out := Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W)
        if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_global_mouse_position().y > 590.0 and get_global_mouse_position().x > 300.0 and get_global_mouse_position().x < 560.0:
            want_out = true
        if want_out:
            docked = false
            shop_buttons = []
            ship_vel = Vector2(0, 90)
        else:
            ship_vel = ship_vel.lerp(Vector2.ZERO, delta * 4.0)
            ship = ship.lerp(station + Vector2(0, 52), delta * 3.0)
            queue_redraw()
            return
    # ship controls
    var rot := 0.0
    if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
        rot -= 1.0
    if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
        rot += 1.0
    ship_ang += rot * 3.1 * delta
    var thrusting := Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W)
    # touch: left third = rotate left, middle = thrust, right third-top = rotate right, right-bottom = fire handled via buttons zones
    if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        var mp := get_global_mouse_position()
        if mp.y > 590.0:
            if mp.x < 300.0:
                ship_ang -= 3.1 * delta
            elif mp.x < 560.0:
                thrusting = true
            elif mp.x > 980.0:
                pass
            else:
                ship_ang += 3.1 * delta
    var fwd := Vector2(cos(ship_ang), sin(ship_ang))
    if thrusting:
        ship_vel += fwd * thrust_pow * delta
        thrust_fx_t -= delta
        if thrust_fx_t <= 0.0:
            thrust_fx_t = 0.05
            spawn_particle(ship - fwd * 16.0, -fwd * 70.0 + Vector2(randf_range(-14, 14), randf_range(-14, 14)), 0.32, Color(1, 0.62, 0.25), 3.5)
            SoundManager.play("thrust", 1.6)
    ship_vel *= pow(0.28, delta) # light drag
    if ship_vel.length() > 340.0:
        ship_vel = ship_vel.normalized() * 340.0
    ship += ship_vel * delta
    # wrap around field
    if ship.x < FIELD.position.x:
        ship.x = FIELD.end.x
    elif ship.x > FIELD.end.x:
        ship.x = FIELD.position.x
    if ship.y < FIELD.position.y:
        ship.y = FIELD.end.y
    elif ship.y > FIELD.end.y:
        ship.y = FIELD.position.y
    # fire
    fire_t -= delta
    var firing := Input.is_physical_key_pressed(KEY_SPACE)
    if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_global_mouse_position().x > 980.0 and get_global_mouse_position().y > 590.0:
        firing = true
    if firing and fire_t <= 0.0:
        fire_t = fire_rate
        shots.append({"pos": ship + fwd * 20.0, "vel": fwd * 640.0 + ship_vel, "life": 1.1})
        SoundManager.play("laser")
    # shots
    for i in range(shots.size() - 1, -1, -1):
        var s: Dictionary = shots[i]
        s["pos"] = (s["pos"] as Vector2) + (s["vel"] as Vector2) * delta
        s["life"] = float(s["life"]) - delta
        var dead := float(s["life"]) <= 0.0
        if not dead:
            for r in rocks:
                if (s["pos"] as Vector2).distance_to(r["pos"]) < float(r["r"]):
                    _break_rock(r)
                    dead = true
                    break
        if not dead:
            for d in drones:
                if (s["pos"] as Vector2).distance_to(d["pos"]) < 20.0:
                    d["hp"] = float(d["hp"]) - 20.0
                    d["flash"] = 0.1
                    dead = true
                    break
        if dead:
            shots.remove_at(i)
    # rocks drift + collide
    for r in rocks:
        r["pos"] = (r["pos"] as Vector2) + (r["vel"] as Vector2) * delta
        r["rot"] = float(r["rot"]) + float(r["vr"]) * delta
        var rp: Vector2 = r["pos"]
        if rp.x < FIELD.position.x + 20.0 or rp.x > FIELD.end.x - 20.0:
            r["vel"] = Vector2(-float((r["vel"] as Vector2).x), (r["vel"] as Vector2).y)
            r["pos"] = Vector2(clampf(rp.x, FIELD.position.x + 22.0, FIELD.end.x - 22.0), rp.y)
        if rp.y < FIELD.position.y + 20.0 or rp.y > FIELD.end.y - 20.0:
            r["vel"] = Vector2((r["vel"] as Vector2).x, -float((r["vel"] as Vector2).y))
            r["pos"] = Vector2(rp.x, clampf(rp.y, FIELD.position.y + 22.0, FIELD.end.y - 22.0))
        if hurt_t <= 0.0 and ship.distance_to(r["pos"]) < float(r["r"]) * 0.8 + 12.0:
            _hurt_ship(16.0, "Asteroid collision tore the hull.")
            ship_vel = (ship - (r["pos"] as Vector2)).normalized() * 180.0
            if finished:
                queue_redraw()
                return
    # drones hunt + shoot
    for i in range(drones.size() - 1, -1, -1):
        var d: Dictionary = drones[i]
        var dp: Vector2 = d["pos"]
        var dir := (ship - dp).normalized()
        if dp.distance_to(ship) > 210.0:
            dp += dir * 85.0 * delta
        d["pos"] = dp
        if float(d["flash"]) > 0.0:
            d["flash"] = float(d["flash"]) - delta
        d["fire_t"] = float(d["fire_t"]) - delta
        if float(d["fire_t"]) <= 0.0:
            d["fire_t"] = randf_range(1.8, 2.8)
            shots.append({"pos": dp, "vel": dir * 300.0, "life": 2.2, "foe": true})
            SoundManager.play("laser", 0.7)
        if float(d["hp"]) <= 0.0:
            spawn_explosion(dp, Color(1, 0.5, 0.3), 18, 230.0)
            SoundManager.play("explosion")
            _c_add_score(120, dp)
            drones.remove_at(i)
    # enemy shots vs ship
    for i in range(shots.size() - 1, -1, -1):
        var s2: Dictionary = shots[i]
        if bool(s2.get("foe", false)):
            if hurt_t <= 0.0 and (s2["pos"] as Vector2).distance_to(ship) < 18.0:
                shots.remove_at(i)
                _hurt_ship(9.0, "Drone fire shredded the hull.")
                if finished:
                    queue_redraw()
                    return
    # ores drift to ship pickup
    for i in range(ores.size() - 1, -1, -1):
        var o: Dictionary = ores[i]
        var op: Vector2 = o["pos"]
        op += (o["vel"] as Vector2) * delta
        o["pos"] = op
        o["life"] = float(o["life"]) - delta
        if op.distance_to(ship) < 30.0:
            if cargo < cargo_max:
                cargo += 1
                SoundManager.play("ore")
                _update_info()
                ores.remove_at(i)
            continue
        if float(o["life"]) <= 0.0:
            ores.remove_at(i)
    queue_redraw()

func _break_rock(r: Dictionary) -> void:
    var rp: Vector2 = r["pos"]
    spawn_explosion(rp, Color(1, 0.63, 0.37), 14, 200.0)
    SoundManager.play("explosion", 1.1)
    rocks.erase(r)
    var sz := int(r["size"])
    var drops := 2 if sz == 3 else (1 if sz == 2 else 0)
    for k in range(drops + 1):
        ores.append({"pos": rp + Vector2(randf_range(-14, 14), randf_range(-14, 14)), "vel": Vector2(randf_range(-30, 30), randf_range(-30, 30)), "life": 26.0})
    if sz > 1:
        for k in range(2):
            rocks.append({"pos": rp + Vector2(randf_range(-16, 16), randf_range(-16, 16)), "vel": Vector2(randf_range(-45, 45), randf_range(-40, 40)), "size": sz - 1, "r": 44.0 * float(sz - 1) / 3.0 + 8.0, "rot": randf_range(0, TAU), "vr": randf_range(-0.7, 0.7)})
    _c_add_score(15, rp)

func _hurt_ship(amount: float, msg: String) -> void:
    hull -= amount
    hurt_t = 1.1
    SoundManager.play("hurt")
    _c_flash(0.7)
    _c_shake(7.0)
    _update_info()
    if hull <= 0.0:
        spawn_explosion(ship, Color(1, 0.6, 0.3), 30, 300.0)
        _c_lose(msg)

func smoke_exercise() -> Dictionary:
    # blast the nearest rock until it breaks, then scoop ore and dock-sell
    if rocks.size() > 0:
        var r: Dictionary = rocks[0]
        ship = (r["pos"] as Vector2) + Vector2(90, 0)
        ship_ang = PI # face the rock
        _break_rock(r)
    ship_vel = Vector2.ZERO
    if ores.size() > 0:
        ship = ores[0]["pos"]
        _process(0.05)
    ship = station + Vector2(0, 40)
    ship_vel = Vector2.ZERO
    _process(0.05)
    return {"ok": cargo >= 0 and (credits_banked > 0 or docked), "banked": credits_banked, "docked": docked, "cargo": cargo}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.02, 0.06))
    for i in range(40):
        var sx := float((i * 331) % 1240) + 20.0
        var sy := 110.0 + float((i * 173) % 560)
        draw_circle(Vector2(sx, sy), 1.6, Color(1, 1, 1, 0.5))
    draw_rect(FIELD, ACCENT, false, 2.0)
    # station
    draw_circle(station, 40.0, Color(0.3, 0.36, 0.48))
    draw_circle(station, 40.0, ACCENT2, false, 3.0)
    draw_circle(station, 15.0, Color(0.55, 0.65, 0.8))
    draw_arc(station, 52.0, elapsed * 0.5, elapsed * 0.5 + 4.2, 32, Color(0.5, 0.9, 1, 0.5), 2.5)
    draw_string(ThemeDB.fallback_font, station + Vector2(0, -50), "STATION — dock slowly", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color(0.7, 0.9, 1, 0.7))
    # ores
    for o in ores:
        var op: Vector2 = o["pos"]
        draw_colored_polygon(PackedVector2Array([op + Vector2(0, -8), op + Vector2(7, 2), op + Vector2(2, 8), op + Vector2(-6, 5), op + Vector2(-8, -3)]), Color(1, 0.75, 0.35))
    # rocks
    for r in rocks:
        var rp: Vector2 = r["pos"]
        var rad := float(r["r"])
        var poly := PackedVector2Array()
        for k in range(8):
            var a := float(r["rot"]) + k * TAU / 8.0
            var rr := rad * (0.82 + 0.18 * sin(float(k) * 2.7 + rad))
            poly.append(rp + Vector2(cos(a), sin(a)) * rr)
        draw_colored_polygon(poly, Color(0.48, 0.33, 0.22))
        draw_polyline(poly, Color(0.62, 0.45, 0.3), 2.0)
        draw_circle(rp + Vector2(rad * 0.25, -rad * 0.2), rad * 0.18, Color(0.38, 0.26, 0.17))
    # shots
    for s in shots:
        var col := Color(1, 0.45, 0.35) if bool(s.get("foe", false)) else Color(0.6, 0.95, 1)
        draw_circle(s["pos"], 3.5, col)
    # drones
    for d in drones:
        var dp: Vector2 = d["pos"]
        var col := Color(0.95, 0.35, 0.3) if float(d["flash"]) <= 0.0 else Color.WHITE
        draw_colored_polygon(PackedVector2Array([dp + Vector2(0, -13), dp + Vector2(12, 10), dp + Vector2(0, 5), dp + Vector2(-12, 10)]), col)
        draw_circle(dp, 4.0, Color(1, 0.9, 0.3))
    # ship
    var fwd := Vector2(cos(ship_ang), sin(ship_ang))
    var rgt := Vector2(-fwd.y, fwd.x)
    var scol := Color(0.92, 0.95, 1.0) if hurt_t <= 0.0 or int(elapsed * 12.0) % 2 == 0 else Color(1, 0.5, 0.4)
    draw_colored_polygon(PackedVector2Array([ship + fwd * 20.0, ship - fwd * 13.0 + rgt * 11.0, ship - fwd * 7.0, ship - fwd * 13.0 - rgt * 11.0]), scol)
    draw_circle(ship + fwd * 3.0, 4.5, ACCENT2)
    # hull bar
    var hr := Rect2(18, VH - 34, 230, 12)
    draw_rect(hr, Color(0, 0, 0, 0.55))
    draw_rect(Rect2(hr.position, Vector2(hr.size.x * clampf(hull / 100.0, 0.0, 1.0), hr.size.y)), Color(0.45, 0.9, 0.5))
    # touch hints
    draw_string(ThemeDB.fallback_font, Vector2(VW - 26, VH - 12), "hold bottom strip: ◀ spin • ▲ thrust • spin ▶ • FIRE (right)", HORIZONTAL_ALIGNMENT_RIGHT, -1, 14, Color(1, 1, 1, 0.3))
    # dock shop
    if docked:
        draw_rect(Rect2(340, 180, 600, 420), Color(0.05, 0.07, 0.12, 0.97))
        draw_rect(Rect2(340, 180, 600, 420), ACCENT2, false, 2.5)
        draw_string(ThemeDB.fallback_font, Vector2(640, 224), "STATION — WALLET %d cr" % _wallet(), HORIZONTAL_ALIGNMENT_CENTER, -1, 24, Color(1, 0.9, 0.5))
        for b in shop_buttons:
            var r2: Rect2 = b["rect"]
            var is_depart := str(b["id"]) == "depart"
            var owned := bool(bought.get(str(b["id"]), false))
            draw_rect(r2, Color(0.14, 0.2, 0.3) if not owned else Color(0.1, 0.25, 0.14))
            draw_rect(r2, ACCENT if not owned else Color(0.4, 0.8, 0.45), false, 2.0)
            var label := str(b["label"]) + ("  ✔" if owned and not is_depart else "")
            draw_string(ThemeDB.fallback_font, r2.position + Vector2(r2.size.x / 2, 32), label, HORIZONTAL_ALIGNMENT_CENTER, -1, 19, Color(0.95, 0.96, 1.0))
        draw_string(ThemeDB.fallback_font, Vector2(640, 580), "Fly away from the station to undock", HORIZONTAL_ALIGNMENT_CENTER, -1, 15, Color(0.7, 0.8, 0.9, 0.8))
    _c_draw_fx()

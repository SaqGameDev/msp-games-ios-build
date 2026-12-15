extends Node2D
## Pheromix — chain scent beacons: the ant column follows them to food, then home.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Pheromix"
const ACCENT := Color(1.000, 0.700, 0.400)
const ACCENT2 := Color(0.700, 0.950, 0.550)

var nest := Vector2(120, 600)
var food := Vector2(1150, 150)
var beacons: Array = [] # Vector2
var beacon_budget := 5
var puddles: Array = [] # Vector2 centers (r 52)
var ants: Array = [] # {pos, wp (next beacon idx or -2 food, -1 nest), state, has_food}
var quota := 6
var delivered := 0
var time_left := 80.0
var spawn_t := 0.0
var launched := false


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
    beacons = []
    beacon_budget = 4 + level / 2
    delivered = 0
    quota = 5 + level / 2
    time_left = 85.0 - float(level) * 1.5
    launched = false
    ants = []
    spawn_t = 0.0
    var rng := RandomNumberGenerator.new()
    rng.seed = level * 197 + 29
    puddles = []
    for i in range(1 + level / 3):
        puddles.append(Vector2(rng.randf_range(380, 950), rng.randf_range(220, 540)))
    food = Vector2(rng.randf_range(1020, 1180), rng.randf_range(130, 260))
    _c_banner("COLONY %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("HOME %d/%d  •  BEACONS %d/%d  •  %ds" % [delivered, quota, beacons.size(), beacon_budget, int(time_left)])
    _c_set_sub("Tap to lay scent — ants chain beacon to beacon, then food, then home")

func _place(p: Vector2) -> void:
    if finished or launched:
        return
    if beacons.size() >= beacon_budget:
        SoundManager.play("drown", 0.7)
        return
    beacons.append(p)
    SoundManager.play("beacon")
    spawn_particle(p, Vector2(0, -24), 0.35, ACCENT, 3.5, 50.0)
    _upd()

func _launch() -> void:
    if launched or beacons.is_empty():
        return
    launched = true
    SoundManager.play("march")

func _ant_target(a: Dictionary) -> Vector2:
    var wp := int(a["wp"])
    if wp >= 0 and wp < beacons.size():
        return beacons[wp]
    if wp == -2:
        return food
    return nest # wp == -1: home (outbound start uses wp 0..n-1 then -2; return uses n-1..0 then -1)

func _step(delta: float) -> void:
    if finished:
        return
    time_left -= delta
    if time_left <= 0.0:
        _c_lose("Dusk falls with %d ants still short of quota." % (quota - delivered))
        return
    if launched:
        spawn_t += delta
        var total_ants := quota + 3
        if ants.size() < total_ants and spawn_t > 0.55:
            spawn_t = 0.0
            ants.append({"pos": nest, "wp": 0, "has_food": false, "gone": false, "ret": false})
    for a in ants:
        if bool(a.get("gone", false)):
            continue
        var p: Vector2 = a["pos"]
        var tgt := _ant_target(a)
        var d := tgt - p
        if d.length() < 14.0:
            var wp := int(a["wp"])
            var ret := bool(a.get("ret", false))
            if not ret:
                if wp >= 0 and wp < beacons.size() - 1:
                    a["wp"] = wp + 1
                elif wp == beacons.size() - 1:
                    a["wp"] = -2
                elif wp == -2:
                    a["has_food"] = true
                    a["ret"] = true
                    a["wp"] = beacons.size() - 1
                    SoundManager.play("food", 0.8)
            else:
                if wp > 0:
                    a["wp"] = wp - 1
                elif wp == 0:
                    a["wp"] = -1
                elif wp == -1:
                    a["gone"] = true
                    if bool(a["has_food"]):
                        delivered += 1
                        _c_add_score(120, nest)
                        SoundManager.play("home")
                        _upd()
            continue
        var dir := d.normalized()
        p += dir * 148.0 * delta
        a["pos"] = p
        for pd in puddles:
            if p.distance_to(pd) < 40.0:
                a["gone"] = true
                a["pos"] = Vector2(-100, -100)
                SoundManager.play("drown", 0.8)
                break
    if delivered >= quota:
        _c_add_score(int(time_left) * 2)
        SoundManager.play("full")
        SoundManager.play("win")
        _c_win("The colony feasts. Every ant home.")

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    var pos := Vector2.ZERO
    var hit := false
    if event is InputEventScreenTouch and event.pressed:
        pos = (event as InputEventScreenTouch).position
        hit = true
    if event is InputEventMouseButton and event.pressed:
        pos = (event as InputEventMouseButton).position
        hit = true
    if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_SPACE:
        _launch()
    if hit:
        if Rect2(1040, 636, 200, 56).has_point(pos):
            _launch()
        else:
            _place(pos)

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if not finished:
        elapsed += delta
        _step(delta)
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    # lay a scent chain from nest to food arcing HIGH over any puddle (puddles sit y>=220, x 380-950)
    var mid1 := Vector2(300, 120)
    var mid2 := Vector2(700, 110)
    beacons = [mid1, mid2]
    _launch()
    for i in range(900):
        _step(0.05)
        if finished:
            break
    return {"ok": delivered > 0 and score > 0, "delivered": delivered, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.03, 0.03, 0.02))
    for pd in puddles:
        draw_circle(pd, 52, Color(0.25, 0.45, 0.75, 0.8))
        draw_circle(pd, 40, Color(0.35, 0.6, 0.9, 0.8))
    # food
    draw_circle(food, 24, Color(1, 0.55, 0.65))
    draw_circle(food + Vector2(-8, -6), 12, Color(1, 0.7, 0.75))
    draw_string(ThemeDB.fallback_font, food + Vector2(0, -34), "FOOD", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color(1, 0.75, 0.8))
    # nest
    draw_circle(nest, 30, Color(0.5, 0.36, 0.18))
    draw_circle(nest, 17, Color(0.25, 0.16, 0.08))
    draw_string(ThemeDB.fallback_font, nest + Vector2(0, 48), "NEST", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color(0.9, 0.75, 0.5))
    for i in range(beacons.size()):
        var b: Vector2 = beacons[i]
        draw_circle(b, 15, Color(ACCENT, 0.35))
        draw_circle(b, 7, ACCENT)
        draw_string(ThemeDB.fallback_font, b + Vector2(0, -22), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, -1, 14, ACCENT)
    for a in ants:
        if bool(a.get("gone", false)):
            continue
        var p: Vector2 = a["pos"]
        draw_circle(p, 7, Color(0.2, 0.13, 0.08))
        draw_circle(p + Vector2(6, 0), 5, Color(0.28, 0.18, 0.1))
        if bool(a["has_food"]):
            draw_circle(p + Vector2(-8, -8), 5, Color(1, 0.6, 0.7))
    var btn := Rect2(1040, 636, 200, 56)
    draw_rect(btn, Color(0.12, 0.10, 0.06))
    draw_rect(btn, ACCENT, false, 2.0)
    draw_string(ThemeDB.fallback_font, btn.get_center() + Vector2(0, 7), "MARCH ▶", HORIZONTAL_ALIGNMENT_CENTER, -1, 19, Color(1, 0.9, 0.55))
    draw_string(ThemeDB.fallback_font, Vector2(26, 108), "tap to lay scent beacons, then MARCH", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.4))
    _c_draw_fx()

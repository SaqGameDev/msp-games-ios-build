extends Node2D
## Grillvex — grill-order timing: cook patties to green, serve before patience runs out.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Grillvex"
const ACCENT := Color(1.000, 0.550, 0.200)
const ACCENT2 := Color(1.000, 0.850, 0.350)
const SLOT_N := 4
const DISH_COLORS := [Color(0.62, 0.38, 0.20), Color(1.0, 0.85, 0.30), Color(0.45, 0.85, 0.45)]

var orders: Array = [] # {dish, patience, max}
var slots: Array = [] # {dish, t, state: 0 empty 1 cooking 2 perfect 3 burnt}
var hearts := 3
var served := 0
var quota := 3
var order_seq := 0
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

func _new_order() -> Dictionary:
    order_seq += 1
    var dish := rng.randi_range(0, 2)
    var pat := maxf(18.0, 30.0 - float(level))
    return {"dish": dish, "patience": pat, "max": pat}

func _start_level() -> void:
    rng.seed = level * 337 + 11
    order_seq = 0
    hearts = 3
    served = 0
    quota = 3 + level / 2
    orders = []
    for i in range(3):
        orders.append(_new_order())
    slots = []
    for i in range(SLOT_N):
        slots.append({"dish": -1, "t": 0.0, "state": 0})
    _c_banner("SERVICE %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("SERVED %d/%d  •  HEARTS %d" % [served, quota, hearts])
    _c_set_sub("Tap a slot to place / serve / trash — serve while the bar is GREEN")

func _slot_rect(i: int) -> Rect2:
    return Rect2(300.0 + float(i) * 200.0, 420.0, 160.0, 110.0)

func _order_rect(i: int) -> Rect2:
    return Rect2(240.0 + float(i) * 280.0, 130.0, 220.0, 90.0)

func _act_slot(i: int) -> void:
    if finished:
        return
    var s: Dictionary = slots[i]
    var st := int(s["state"])
    if st == 0:
        if orders.size() > 0:
            var d: Dictionary = orders[0]
            s["dish"] = int(d["dish"])
            s["t"] = 0.0
            s["state"] = 1
            SoundManager.play("place")
    elif st == 2:
        var dish := int(s["dish"])
        var found := -1
        for j in range(orders.size()):
            var o: Dictionary = orders[j]
            if int(o["dish"]) == dish:
                found = j
                break
        if found >= 0:
            var o2: Dictionary = orders[found]
            var bonus := int(float(o2["patience"])) * 2
            orders.remove_at(found)
            orders.append(_new_order())
            s["dish"] = -1
            s["t"] = 0.0
            s["state"] = 0
            served += 1
            _c_add_score(100 + bonus, _slot_rect(i).get_center())
            SoundManager.play("serve")
            if served >= quota:
                _c_add_score(hearts * 50)
                SoundManager.play("win")
                _c_win("A flawless dinner service.")
        else:
            SoundManager.play("flip")
    elif st == 3:
        s["dish"] = -1
        s["t"] = 0.0
        s["state"] = 0
        SoundManager.play("flip")
    _upd()

func _tick(dt: float) -> void:
    if finished:
        return
    for s in slots:
        var st := int(s["state"])
        if st == 1 or st == 2:
            var t: float = float(s["t"]) + dt
            s["t"] = t
            if t < 3.0:
                s["state"] = 1
            elif t <= 7.0:
                s["state"] = 2
            else:
                s["state"] = 3
    for j in range(orders.size() - 1, -1, -1):
        var o: Dictionary = orders[j]
        var p: float = float(o["patience"]) - dt
        o["patience"] = p
        if p <= 0.0:
            orders.remove_at(j)
            orders.append(_new_order())
            hearts -= 1
            _c_flash(0.6)
            SoundManager.play("burnt")
            if hearts <= 0:
                _c_lose("Too many orders walked out.")
                _upd()
                return
    _upd()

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
    if event is InputEventKey and event.pressed and not event.echo:
        var k := (event as InputEventKey).keycode
        if k >= KEY_1 and k <= KEY_4:
            _act_slot(k - KEY_1)
            queue_redraw()
            return
    if hit:
        for i in range(SLOT_N):
            if _slot_rect(i).has_point(pos):
                _act_slot(i)
                queue_redraw()
                return

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if not finished:
        elapsed += delta
        _tick(delta)
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    var steps := 0
    while not finished and steps < 4000:
        steps += 1
        var acted := false
        for i in range(SLOT_N):
            var s: Dictionary = slots[i]
            if int(s["state"]) == 2:
                var dish := int(s["dish"])
                for o in orders:
                    if int((o as Dictionary)["dish"]) == dish:
                        _act_slot(i)
                        acted = true
                        break
            if acted:
                break
        if not acted:
            for i in range(SLOT_N):
                var s: Dictionary = slots[i]
                if int(s["state"]) == 3:
                    _act_slot(i)
                    acted = true
                    break
        if not acted:
            for i in range(SLOT_N):
                var s: Dictionary = slots[i]
                if int(s["state"]) == 0 and orders.size() > 0:
                    _act_slot(i)
                    break
        _tick(0.1)
    return {"ok": served > 0 and score > 0, "served": served, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.10, 0.05, 0.03))
    draw_string(ThemeDB.fallback_font, Vector2(240, 110), "ORDERS", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.6))
    for i in range(orders.size()):
        var o: Dictionary = orders[i]
        var r := _order_rect(i)
        var dish := int(o["dish"])
        draw_rect(r, DISH_COLORS[dish])
        draw_rect(r, Color(1, 1, 1, 0.7), false, 2.0)
        var pat: float = float(o["patience"])
        var mx: float = float(o["max"])
        draw_rect(Rect2(r.position.x, r.position.y + r.size.y - 10, r.size.x * clampf(pat / mx, 0.0, 1.0), 10), Color(1, 0.9, 0.4))
        draw_string(ThemeDB.fallback_font, r.position + Vector2(12, 40), "DISH %d" % (dish + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0, 0, 0))
    draw_string(ThemeDB.fallback_font, Vector2(300, 400), "GRILL — tap a slot", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.6))
    for i in range(SLOT_N):
        var s: Dictionary = slots[i]
        var r := _slot_rect(i)
        var st := int(s["state"])
        if st == 0:
            draw_rect(r, Color(0.25, 0.22, 0.20))
            draw_string(ThemeDB.fallback_font, r.get_center() + Vector2(0, 8), "EMPTY", HORIZONTAL_ALIGNMENT_CENTER, -1, 18, Color(1, 1, 1, 0.5))
        else:
            var dish := int(s["dish"])
            var t: float = float(s["t"])
            var col := Color(1.0, 0.55, 0.2)
            if st == 2:
                col = Color(0.45, 1.0, 0.45)
            elif st == 3:
                col = Color(0.12, 0.10, 0.10)
            draw_rect(r, DISH_COLORS[dish])
            draw_rect(Rect2(r.position.x, r.position.y + r.size.y - 12, r.size.x * clampf(t / 7.0, 0.0, 1.0), 12), col)
            draw_string(ThemeDB.fallback_font, r.get_center() + Vector2(0, 8), "DISH %d" % (dish + 1), HORIZONTAL_ALIGNMENT_CENTER, -1, 20, Color(0, 0, 0))
    _c_draw_fx()

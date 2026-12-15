extends Node2D
## Abyssnaut — underwater dive adventure. Swim, manage oxygen, collect
## treasure, surface to win. Mines and jellyfish cost hearts.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 6
const GAME_TITLE := "Abyssnaut"
const ACCENT := Color(0.180, 0.910, 0.780)
const ACCENT2 := Color(1.000, 0.480, 0.350)
const SEA := Rect2(40, 120, 1200, 560)
const SURFACE_Y := 150.0

var diver := Vector2(640, 180)
var diver_vel := Vector2.ZERO
var facing: float = 1.0
var oxygen: float = 100.0
var hearts: int = 3
var treasures: Array = []
var mines: Array = []
var jellies: Array = []
var bubbles: Array = []
var bubble_t: float = 0.0
var collected: int = 0
var need: int = 3
var hurt_t: float = 0.0
var boat_x: float = 640.0
var touch_id: int = -1
var touch_pos := Vector2.ZERO
var depth_dark: float = 0.0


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
    var cfg := _cfg(level)
    need = int(cfg["need"])
    oxygen = 100.0
    hearts = 3
    collected = 0
    diver = Vector2(640, 175)
    diver_vel = Vector2.ZERO
    treasures = []
    mines = []
    jellies = []
    bubbles = []
    depth_dark = float(cfg["dark"])
    var rng := RandomNumberGenerator.new()
    rng.seed = 500 + level * 131
    for i in range(need + 2):
        var x := rng.randf_range(120.0, 1160.0)
        var y := rng.randf_range(300.0, 640.0)
        treasures.append({"pos": Vector2(x, y), "got": false, "phase": rng.randf_range(0.0, TAU)})
    for i in range(int(cfg["mines"])):
        mines.append({"pos": Vector2(rng.randf_range(90.0, 1190.0), rng.randf_range(230.0, 630.0)), "phase": rng.randf_range(0.0, TAU), "r": 17.0})
    for i in range(int(cfg["jellies"])):
        jellies.append({"pos": Vector2(rng.randf_range(100.0, 1180.0), rng.randf_range(240.0, 600.0)), "dir": 1.0 if rng.randf() > 0.5 else -1.0, "speed": rng.randf_range(28.0, 55.0), "phase": rng.randf_range(0.0, TAU), "touch_t": 0.0})
    _c_banner("DIVE %d" % level, 1.5)
    _update_info()

func _cfg(l: int) -> Dictionary:
    var table := {
        1: {"need": 3, "mines": 2, "jellies": 1, "drain": 2.4, "dark": 0.15},
        2: {"need": 4, "mines": 3, "jellies": 2, "drain": 2.9, "dark": 0.25},
        3: {"need": 5, "mines": 4, "jellies": 3, "drain": 3.4, "dark": 0.38},
        4: {"need": 6, "mines": 5, "jellies": 4, "drain": 4.0, "dark": 0.5},
        5: {"need": 7, "mines": 6, "jellies": 5, "drain": 4.6, "dark": 0.62},
        6: {"need": 8, "mines": 7, "jellies": 6, "drain": 5.2, "dark": 0.74},
    }
    return table[clampi(l, 1, 6)]

func _update_info() -> void:
    _c_set_info("TREASURE %d/%d   ♥ %s" % [collected, need, "♥".repeat(hearts)])
    _c_set_sub("Oxygen %d%% — surface or bubbles refill" % int(oxygen))

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        if t.pressed and t.position.x < 640.0:
            touch_id = t.index
            touch_pos = t.position
        elif not t.pressed and t.index == touch_id:
            touch_id = -1
    if event is InputEventScreenDrag:
        var dr := event as InputEventScreenDrag
        if dr.index == touch_id:
            touch_pos = dr.position

func _target_vel() -> Vector2:
    var v := _c_keys()
    if v != Vector2.ZERO:
        return v.normalized() * 235.0
    if touch_id >= 0:
        var d := touch_pos - diver
        if d.length() > 14.0:
            return d.normalized() * 235.0
    elif Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        var d := get_global_mouse_position() - diver
        if d.length() > 14.0:
            return d.normalized() * 235.0
    return Vector2.ZERO

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    var cfg := _cfg(level)
    # oxygen
    if diver.y > SURFACE_Y + 6.0:
        oxygen -= float(cfg["drain"]) * delta * (1.0 + (diver.y - SURFACE_Y) / 900.0)
    else:
        oxygen = minf(100.0, oxygen + 26.0 * delta)
    if oxygen <= 12.0 and int(elapsed * 2.0) % 2 == 0:
        _c_set_sub("⚠ OXYGEN LOW — SURFACE! %d%%" % int(maxf(oxygen, 0.0)))
    if oxygen <= 0.0:
        oxygen = 0.0
        _hurt("You ran out of air in the deep.")
        if finished:
            queue_redraw()
            return
        oxygen = 45.0
    # diver movement
    var tv := _target_vel()
    diver_vel = diver_vel.lerp(tv, minf(1.0, delta * 5.0))
    diver_vel.y += 26.0 * delta # gentle sinking buoyancy
    diver += diver_vel * delta
    diver.x = clampf(diver.x, SEA.position.x + 20.0, SEA.end.x - 20.0)
    diver.y = clampf(diver.y, SEA.position.y + 18.0, SEA.end.y - 20.0)
    if diver_vel.x != 0.0:
        facing = signf(diver_vel.x)
    if hurt_t > 0.0:
        hurt_t -= delta
    # bubbles: ambient + refill pickups
    bubble_t -= delta
    if bubble_t <= 0.0:
        bubble_t = randf_range(0.5, 1.4)
        bubbles.append({"pos": Vector2(randf_range(80.0, 1200.0), SEA.end.y - 6.0), "r": randf_range(5.0, 10.0), "vent": false})
        if randf() < 0.4:
            bubbles.append({"pos": Vector2(randf_range(80.0, 1200.0), randf_range(360.0, 620.0)), "r": 13.0, "vent": true})
    for i in range(bubbles.size() - 1, -1, -1):
        var b: Dictionary = bubbles[i]
        var bp: Vector2 = b["pos"]
        if not bool(b["vent"]):
            bp.y -= 46.0 * delta
            bp.x += sin(elapsed * 2.0 + bp.y * 0.05) * 12.0 * delta
            b["pos"] = bp
        if bp.y < SURFACE_Y:
            bubbles.remove_at(i)
            continue
        if diver.distance_to(bp) < 26.0 + float(b["r"]):
            oxygen = minf(100.0, oxygen + (30.0 if bool(b["vent"]) else 9.0))
            SoundManager.play("bubble", randf_range(0.9, 1.2))
            spawn_particle(bp, Vector2(0, -30), 0.35, ACCENT, 3.0)
            bubbles.remove_at(i)
            _update_info()
    # treasures
    for t in treasures:
        if bool(t["got"]):
            continue
        if diver.distance_to(t["pos"]) < 30.0:
            t["got"] = true
            collected += 1
            _c_add_score(150, t["pos"])
            SoundManager.play("treasure")
            _c_banner("TREASURE %d/%d" % [collected, need], 1.0)
            _update_info()
    # mines
    if hurt_t <= 0.0:
        for m in mines:
            if diver.distance_to(m["pos"]) < 34.0:
                spawn_explosion(m["pos"], Color(1, 0.5, 0.2), 22, 260.0)
                SoundManager.play("hurt")
                _hurt("A mine blew — two more hits end the dive." if hearts > 1 else "A mine ended the dive.")
                break
    # jellies
    for j in jellies:
        var jp: Vector2 = j["pos"]
        jp.x += float(j["dir"]) * float(j["speed"]) * delta
        jp.y += sin(elapsed * 1.4 + float(j["phase"])) * 14.0 * delta
        if jp.x < 70.0:
            jp.x = 70.0
            j["dir"] = 1.0
        elif jp.x > 1210.0:
            jp.x = 1210.0
            j["dir"] = -1.0
        j["pos"] = jp
        if hurt_t <= 0.0 and diver.distance_to(jp) < 30.0:
            SoundManager.play("hurt", 1.2)
            _hurt("Stung by a jellyfish.")
    # win: collected enough and back at surface by the boat
    if collected >= need and diver.y <= SURFACE_Y + 8.0:
        _c_win("All treasure hauled aboard. The Abyssnaut surfaces rich.")
    queue_redraw()

func _hurt(msg: String) -> void:
    if finished:
        return
    hearts -= 1
    hurt_t = 1.4
    diver_vel = Vector2(0, -160)
    _c_flash(0.7)
    _c_shake(7.0)
    _update_info()
    if hearts <= 0:
        _c_lose(msg)
    else:
        _c_banner("♥ %d LEFT" % hearts, 1.0)

func smoke_exercise() -> Dictionary:
    var before := score
    if treasures.size() > 0:
        diver = treasures[0]["pos"]
        _process(0.05)
    return {"ok": collected > 0 or score > before, "collected": collected, "oxygen": int(oxygen)}

func _draw() -> void:
    # sky + boat
    draw_rect(Rect2(0, 0, VW, SURFACE_Y - 20.0), Color(0.55, 0.78, 0.92))
    draw_rect(Rect2(0, SURFACE_Y - 20.0, VW, 20), Color(0.3, 0.65, 0.85))
    draw_rect(Rect2(boat_x - 70, SURFACE_Y - 52, 140, 26), Color(0.62, 0.32, 0.16))
    draw_rect(Rect2(boat_x - 20, SURFACE_Y - 78, 44, 28), Color(0.85, 0.8, 0.7))
    draw_line(Vector2(boat_x, SURFACE_Y - 78), Vector2(boat_x, SURFACE_Y - 110), Color(0.3, 0.2, 0.1), 4.0)
    # sea gradient bands + darkness by depth setting
    var top := Color(0.05, 0.35, 0.5)
    var bot := Color(0.01, 0.08, 0.2)
    for i in range(10):
        var t := float(i) / 10.0
        var c := top.lerp(bot, t)
        c = c.darkened(depth_dark * t * 0.7)
        draw_rect(Rect2(0, SURFACE_Y + (VH - SURFACE_Y) * t, VW, (VH - SURFACE_Y) / 10.0 + 2.0), c)
    draw_rect(SEA, Color(0.9, 1, 1, 0.25), false, 2.0)
    # sandy floor + rocks
    draw_rect(Rect2(0, SEA.end.y, VW, VH - SEA.end.y), Color(0.55, 0.48, 0.3))
    for i in range(7):
        var rx := 90.0 + i * 175.0
        draw_circle(Vector2(rx, SEA.end.y + 8), 16.0 + float(i % 3) * 5.0, Color(0.4, 0.38, 0.32))
    # treasures
    for t in treasures:
        if bool(t["got"]):
            continue
        var tp: Vector2 = t["pos"]
        var bob := sin(elapsed * 1.8 + float(t["phase"])) * 3.0
        var r := Rect2(tp + Vector2(-16, -11 + bob), Vector2(32, 22))
        draw_rect(r, Color(0.55, 0.35, 0.14))
        draw_rect(r, Color(1, 0.8, 0.3), false, 2.5)
        draw_rect(Rect2(tp + Vector2(-16, -4 + bob), Vector2(32, 4)), Color(1, 0.85, 0.35))
        draw_circle(tp + Vector2(0, -20 + bob), 3.0, Color(1, 0.95, 0.5, 0.8))
    # mines
    for m in mines:
        var mp: Vector2 = m["pos"]
        mp.y += sin(elapsed * 1.2 + float(m["phase"])) * 4.0
        draw_circle(mp, 16.0, Color(0.16, 0.16, 0.2))
        for a in range(8):
            var ang := float(a) * TAU / 8.0
            draw_line(mp, mp + Vector2(cos(ang), sin(ang)) * 22.0, Color(0.16, 0.16, 0.2), 4.0)
        draw_circle(mp + Vector2(-5, -5), 4.0, Color(1, 0.3, 0.25, 0.9))
        draw_line(mp + Vector2(0, -22), Vector2(mp.x, SURFACE_Y), Color(0, 0, 0, 0.25), 1.5)
    # jellies
    for j in jellies:
        var jp: Vector2 = j["pos"]
        draw_arc(jp, 15.0, PI, TAU, 18, Color(1, 0.55, 0.8), 9.0)
        for k in range(3):
            var tx := jp.x - 10.0 + k * 10.0
            draw_line(Vector2(tx, jp.y + 2), Vector2(tx + sin(elapsed * 3.0 + k) * 3.0, jp.y + 20), Color(1, 0.55, 0.8, 0.7), 2.5)
    # bubbles
    for b in bubbles:
        var bc := ACCENT if bool(b["vent"]) else Color(0.8, 0.95, 1.0)
        draw_circle(b["pos"], float(b["r"]), bc, false, 2.0)
    # diver
    var body := Color(1, 0.72, 0.2) if hurt_t <= 0.0 or int(elapsed * 10.0) % 2 == 0 else Color(1, 0.4, 0.3)
    draw_circle(diver, 15.0, body)
    draw_circle(diver + Vector2(9 * facing, -6), 8.0, Color(0.75, 0.92, 1.0))
    draw_circle(diver + Vector2(9 * facing, -6), 5.0, Color(0.1, 0.3, 0.45))
    draw_line(diver + Vector2(-8 * facing, 8), diver + Vector2(-18 * facing, 16 + sin(elapsed * 6.0) * 4.0), body, 5.0)
    draw_line(diver + Vector2(2 * facing, 10), diver + Vector2(-6 * facing, 19 + cos(elapsed * 6.0) * 4.0), body, 5.0)
    var glow := ACCENT
    glow.a = 0.10
    draw_circle(diver, 54.0, glow)
    # oxygen bar
    var orect := Rect2(500, 78, 280, 14)
    draw_rect(orect, Color(0, 0, 0, 0.5))
    var oc := Color(0.3, 0.85, 1.0) if oxygen > 25.0 else Color(1, 0.35, 0.3)
    draw_rect(Rect2(orect.position, Vector2(orect.size.x * oxygen / 100.0, orect.size.y)), oc)
    _c_draw_fx()

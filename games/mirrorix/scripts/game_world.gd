extends Node2D
## Mirrorix — one input drives two heroes mirrored across the axis. Both pads or doom.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Mirrorix"
const ACCENT := Color(0.600, 0.950, 1.000)
const ACCENT2 := Color(1.000, 0.600, 0.850)

var hero_a := Vector2(200, 600) # left chamber, normal control
var hero_b := Vector2(1080, 600) # right chamber, mirrored horizontally
var walls_a: Array = [] # Rect2
var walls_b: Array = []
var spikes_a: Array = []
var spikes_b: Array = []
var pad_a := Rect2(540, 180, 56, 56)
var pad_b := Rect2(684, 180, 56, 56)
var lives := 3
var time_left := 75.0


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
    hero_a = Vector2(200, 600)
    hero_b = Vector2(1080, 600)
    lives = 3
    time_left = 80.0 - float(level)
    # left chamber layout (world x 60..600); right is its mirror (x' = 1220 - x - w)
    walls_a = []
    spikes_a = []
    var v := (level - 1) % 3
    if v == 0:
        walls_a = [Rect2(280, 420, 150, 20), Rect2(120, 300, 150, 20)]
        spikes_a = [Rect2(430, 596, 90, 12)]
    elif v == 1:
        walls_a = [Rect2(200, 470, 170, 20), Rect2(330, 330, 170, 20), Rect2(90, 240, 120, 20)]
        spikes_a = [Rect2(120, 596, 110, 12), Rect2(470, 596, 80, 12)]
    else:
        walls_a = [Rect2(90, 480, 130, 20), Rect2(420, 480, 130, 20), Rect2(250, 350, 140, 20), Rect2(120, 230, 110, 20), Rect2(430, 230, 110, 20)]
        spikes_a = [Rect2(300, 596, 120, 12)]
    walls_b = []
    spikes_b = []
    for r in walls_a:
        var rr: Rect2 = r
        walls_b.append(Rect2(1280.0 - rr.position.x - rr.size.x, rr.position.y, rr.size.x, rr.size.y))
    for r in spikes_a:
        var rr2: Rect2 = r
        spikes_b.append(Rect2(1280.0 - rr2.position.x - rr2.size.x, rr2.position.y, rr2.size.x, rr2.size.y))
    pad_a = Rect2(520, 168, 56, 56)
    pad_b = Rect2(1280.0 - 520.0 - 56.0, 168, 56, 56)
    _c_banner("CHAMBERS %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("LIVES %d  •  %ds" % [lives, int(time_left)])
    _c_set_sub("Both heroes must stand on their golden pads together")

func _collides(p: Vector2, walls: Array, minx: float, maxx: float) -> bool:
    var box := Rect2(p - Vector2(13, 13), Vector2(26, 26))
    for r in walls:
        if box.intersects(r):
            return true
    if p.x < minx or p.x > maxx or p.y < 96 or p.y > 612:
        return true
    return false

func _move_hero(p: Vector2, mv: Vector2, walls: Array, minx: float, maxx: float) -> Vector2:
    var np := p + Vector2(mv.x, 0)
    if not _collides(np, walls, minx, maxx):
        p = np
    np = p + Vector2(0, mv.y)
    if not _collides(np, walls, minx, maxx):
        p = np
    return p

func _on_spike(p: Vector2, spikes: Array) -> bool:
    var box := Rect2(p - Vector2(11, 11), Vector2(22, 22))
    for r in spikes:
        if box.intersects(r):
            return true
    return false

func _step(delta: float, mv: Vector2) -> void:
    if finished:
        return
    time_left -= delta
    if time_left <= 0.0:
        _c_lose("The chambers seal with the heroes apart.")
        return
    hero_a = _move_hero(hero_a, mv, walls_a, 66.0, 614.0)
    hero_b = _move_hero(hero_b, Vector2(-mv.x, mv.y), walls_b, 666.0, 1214.0)
    var hit := false
    if _on_spike(hero_a, spikes_a):
        hit = true
    if _on_spike(hero_b, spikes_b):
        hit = true
    if hit:
        lives -= 1
        _c_flash(0.6)
        _c_shake(7.0)
        SoundManager.play("spike")
        hero_a = Vector2(200, 600)
        hero_b = Vector2(1080, 600)
        if lives <= 0:
            _c_lose("The spikes claim the last life.")
            return
    var a_on := Rect2(hero_a - Vector2(13, 13), Vector2(26, 26)).intersects(pad_a)
    var b_on := Rect2(hero_b - Vector2(13, 13), Vector2(26, 26)).intersects(pad_b)
    if a_on and b_on:
        _c_add_score(300 + lives * 50 + int(time_left))
        SoundManager.play("both")
        SoundManager.play("win")
        _c_win("Two heroes, one mind, both pads lit.")
        return
    _upd()

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if not finished:
        elapsed += delta
        var mv := _c_keys() * 265.0 * delta
        if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
            var mp := get_global_mouse_position()
            var d := mp - hero_a
            if d.length() > 12.0:
                mv = d.normalized() * 265.0 * delta
        _step(delta, mv)
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    # walk the mirrored pair: steer hero A to its pad; B mirrors into place by symmetry
    var steps := 0
    while not finished and steps < 900:
        steps += 1
        var target := pad_a.get_center()
        # route: first rise to pad height lane avoiding walls by going via x=340 corridor
        var wp := target
        if hero_a.y > 470.0:
            wp = Vector2(340, 380)
        elif hero_a.y > 260.0 and absf(hero_a.x - 548.0) > 60.0:
            wp = Vector2(548, 260)
        var d := wp - hero_a
        var mv := Vector2.ZERO
        if d.length() > 8.0:
            mv = d.normalized() * 265.0 * 0.03
        _step(0.03, mv)
    return {"ok": finished and score > 0, "lives": lives, "score": score}

func _draw_chamber(walls: Array, spikes: Array, pad: Rect2, hero: Vector2, col: Color) -> void:
    for r in walls:
        draw_rect(r, Color(0.32, 0.3, 0.42))
    for r in spikes:
        var rr: Rect2 = r
        var n := int(rr.size.x / 15.0)
        for i in range(n):
            var bx := rr.position.x + float(i) * 15.0
            draw_colored_polygon(PackedVector2Array([Vector2(bx, rr.end.y), Vector2(bx + 7, rr.position.y), Vector2(bx + 15, rr.end.y)]), Color(0.95, 0.45, 0.4))
    draw_rect(pad, Color(1, 0.8, 0.3, 0.35))
    draw_rect(pad, Color(1, 0.8, 0.3), false, 3.0)
    draw_circle(hero, 14, col)
    draw_circle(hero + Vector2(0, -4), 6, Color(1, 1, 1, 0.85))

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.02, 0.05))
    draw_rect(Rect2(60, 92, 560, 524), Color(0.07, 0.07, 0.12))
    draw_rect(Rect2(660, 92, 560, 524), Color(0.07, 0.07, 0.12))
    draw_line(Vector2(640, 92), Vector2(640, 616), Color(1, 1, 1, 0.25), 3.0)
    draw_string(ThemeDB.fallback_font, Vector2(340, 648), "HERO A", HORIZONTAL_ALIGNMENT_CENTER, -1, 15, ACCENT)
    draw_string(ThemeDB.fallback_font, Vector2(940, 648), "HERO B (mirrored)", HORIZONTAL_ALIGNMENT_CENTER, -1, 15, ACCENT2)
    _draw_chamber(walls_a, spikes_a, pad_a, hero_a, ACCENT)
    _draw_chamber(walls_b, spikes_b, pad_b, hero_b, ACCENT2)
    draw_string(ThemeDB.fallback_font, Vector2(26, 108), "one input, two heroes — B mirrors your left/right", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.4))
    _c_draw_fx()

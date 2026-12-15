extends Node2D
## Perilune — ride the orbit ring; dodge shards sweeping the track.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 8
const GAME_TITLE := "Perilune"
const ACCENT := Color(0.850, 0.900, 1.000)
const ACCENT2 := Color(1.000, 0.600, 0.450)
const CENTER := Vector2(640, 392)

var ang := 0.0
var ring := 1 # 0 inner, 1 middle, 2 outer
var ring_r := [110.0, 165.0, 220.0]
var orbit_speed := 1.5
var direction := 1
var laps := 0.0
var laps_need := 5.0
var lives := 3
var shards: Array = [] # {ang, ring, speed}
var spawn_t := 0.0
var invuln := 0.0
var flip_cd := 0.0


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
    ang = 0.0
    ring = 1
    direction = 1
    laps = 0.0
    laps_need = 4.0 + float(level) * 0.5
    orbit_speed = 1.35 + float(level) * 0.07
    lives = 3
    shards = []
    spawn_t = 1.0
    invuln = 0.0
    flip_cd = 0.0
    _c_banner("ORBIT %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("♥ %d  •  LAPS %.1f/%d" % [lives, laps, int(laps_need)])
    _c_set_sub("← → (or tap sides) hop rings • SPACE flips orbit direction")

func _hop(d: int) -> void:
    ring = clampi(ring + d, 0, 2)
    SoundManager.play("hop")

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventKey and event.pressed and not event.echo:
        var kc := (event as InputEventKey).keycode
        if kc == KEY_LEFT or kc == KEY_A:
            _hop(-1)
        elif kc == KEY_RIGHT or kc == KEY_D:
            _hop(1)
        elif kc == KEY_SPACE and flip_cd <= 0.0:
            direction = -direction
            flip_cd = 1.2
            SoundManager.play("flip")
    if event is InputEventScreenTouch and event.pressed:
        var p := (event as InputEventScreenTouch).position
        var rel := p - CENTER
        if absf(rel.x) > absf(rel.y):
            _hop(1 if rel.x > 0 else -1)

func _spawn_shard() -> void:
    var r := randi_range(0, 2)
    # enter from the far side of its ring, sweeping against or with traffic
    var dirn := -direction if randf() < 0.75 else direction
    shards.append({"ang": ang + PI + randf_range(-0.5, 0.5), "ring": r, "speed": orbit_speed * float(dirn) * randf_range(0.8, 1.1)})

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    invuln = maxf(0.0, invuln - delta)
    flip_cd = maxf(0.0, flip_cd - delta)
    ang += orbit_speed * float(direction) * delta
    var prev_laps := laps
    laps = absf(ang) / TAU
    if int(laps * 2.0) != int(prev_laps * 2.0):
        _c_add_score(40)
        _upd()
    if laps >= laps_need:
        _c_add_score(200 + lives * 50)
        SoundManager.play("lap")
        _c_win("The ring releases you — orbit complete.")
        queue_redraw()
        return
    spawn_t -= delta
    if spawn_t <= 0.0:
        spawn_t = randf_range(1.1, 1.9) * clampf(1.6 / orbit_speed, 0.7, 1.15)
        _spawn_shard()
    var my_pos: Vector2 = CENTER + Vector2(cos(ang), sin(ang)) * float(ring_r[ring])
    for i in range(shards.size() - 1, -1, -1):
        var s: Dictionary = shards[i]
        s["ang"] = float(s["ang"]) + float(s["speed"]) * delta
        shards[i] = s
        var sp: Vector2 = CENTER + Vector2(cos(float(s["ang"])), sin(float(s["ang"]))) * float(ring_r[int(s["ring"])])
        if int(s["ring"]) == ring and sp.distance_to(my_pos) < 30.0:
            shards.remove_at(i)
            if invuln <= 0.0:
                lives -= 1
                invuln = 1.4
                SoundManager.play("hit")
                _c_flash(0.7)
                spawn_explosion(my_pos, Color(1, 0.5, 0.4), 14, 200.0)
                if lives <= 0:
                    _c_lose("One shard too many in the dark.")
                    queue_redraw()
                    return
                _upd()
        elif absf(float(s["ang"]) - ang) > PI * 3.0:
            shards.remove_at(i)
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    var before_ang := ang
    _hop(1)
    _hop(-1)
    for i in range(50):
        _process(0.05)
        if finished:
            break
    # deterministic dodge: park a shard on another ring and confirm survival
    shards.append({"ang": ang + 0.05, "ring": (ring + 1) % 3, "speed": 0.0})
    _process(0.05)
    return {"ok": absf(ang - before_ang) > 0.8 and lives == 3, "ang_delta": absf(ang - before_ang)}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.015, 0.02, 0.06))
    draw_circle(Vector2(1080, 104), 30.0, Color(0.9, 0.92, 0.88))
    draw_circle(CENTER, 46.0, Color(0.16, 0.2, 0.35))
    draw_arc(CENTER, 46.0, 0, TAU, 32, Color(0.5, 0.65, 1.0, 0.6), 2.0)
    for i in range(3):
        draw_arc(CENTER, ring_r[i], 0, TAU, 56, Color(ACCENT, 0.55) if i == ring else Color(0.5, 0.6, 0.9, 0.28), 2.5 if i == ring else 1.5)
    for s in shards:
        var sp: Vector2 = CENTER + Vector2(cos(float(s["ang"])), sin(float(s["ang"]))) * float(ring_r[int(s["ring"])])
        draw_colored_polygon([sp + Vector2(0, -13), sp + Vector2(10, 8), sp + Vector2(-10, 8)], Color(0.95, 0.45, 0.35))
    var my_pos: Vector2 = CENTER + Vector2(cos(ang), sin(ang)) * float(ring_r[ring])
    var blink := invuln > 0.0 and int(elapsed * 12.0) % 2 == 0
    if not blink:
        draw_circle(my_pos, 14.0, ACCENT2)
        draw_circle(my_pos + Vector2(-4, -4), 5.0, Color(1, 1, 1, 0.8))
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "← → hop rings • SPACE flip direction (cooldown)", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

extends Node2D
## Laserloot — cross the vault unseen: rotating laser sweeps, shadow pillars.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 8
const GAME_TITLE := "Laserloot"
const ACCENT := Color(1.000, 0.850, 0.400)
const ACCENT2 := Color(1.000, 0.350, 0.450)
const VAULT := Rect2(120, 120, 1040, 480)

var thief := Vector2(170, 360)
var speed := 195.0
var emitters: Array = [] # {pos, phase}
var pillars: Array = []  # Rect2
var gems: Array = []     # {pos, taken}
var gems_got := 0
var gems_need := 3
var exit_door := Vector2(1152, 360)
var alarms := 0
var start_pos := Vector2(170, 360)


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
    thief = start_pos
    gems_got = 0
    gems_need = 3 + level / 3
    alarms = 0
    var rng := RandomNumberGenerator.new()
    rng.seed = int(level) * 2087 + 29
    emitters = []
    var ne := 2 + level / 3
    var spots := [Vector2(400, 150), Vector2(880, 570), Vector2(880, 150), Vector2(400, 570), Vector2(640, 150)]
    for i in range(mini(ne, spots.size())):
        emitters.append({"pos": spots[i], "phase": rng.randf_range(0.0, TAU)})
    pillars = []
    for i in range(3 + level / 3):
        pillars.append(Rect2(rng.randf_range(280, 980), rng.randf_range(170, 470), 44, 110))
    gems = []
    for i in range(gems_need):
        gems.append({"pos": Vector2(rng.randf_range(320, 1060), rng.randf_range(180, 540)), "taken": false})
    _c_banner("VAULT %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("GEMS %d/%d  •  ALARMS %d/3" % [gems_got, gems_need, alarms])
    _c_set_sub("Stay out of the beams — pillars cast safe shadow")

func _beam_angle(e: Dictionary) -> float:
    return float(e["phase"]) + sin(elapsed * 0.55 + float(e["phase"])) * 1.05

func _in_shadow(p: Vector2, beam_from: Vector2, beam_dir: Vector2) -> bool:
    for r in pillars:
        var rect := r as Rect2
        if rect.has_point(p):
            return true
        # shadow = the pillar blocks the beam before it reaches p:
        # if the segment beam_from->p passes through the pillar, p is shadowed
        if _seg_hits_rect(beam_from, p, rect):
            return true
    return false

func _seg_hits_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
    # sample the segment coarsely — fine at this scale
    for i in range(1, 12):
        var t := float(i) / 12.0
        if rect.has_point(a.lerp(b, t)):
            return true
    return false

func _beam_hits(e: Dictionary) -> bool:
    var from := e["pos"] as Vector2
    var dirv := Vector2(cos(_beam_angle(e)), sin(_beam_angle(e)))
    var to_thief := thief - from
    var along := to_thief.dot(dirv)
    if along < 0.0 or along > 900.0:
        return false
    var perp := absf(to_thief.cross(dirv))
    if perp > 20.0:
        return false
    return not _in_shadow(thief, from, dirv)

func _alarm() -> void:
    alarms += 1
    SoundManager.play("alarm")
    _c_flash(0.85, Color(1, 0.3, 0.25))
    thief = start_pos
    if alarms >= 3:
        _c_lose("Third alarm — the vault seals with you inside.")
    _upd()

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    var mv := _c_keys()
    if mv.length() > 0.05:
        thief += mv.normalized() * speed * delta
    thief.x = clampf(thief.x, VAULT.position.x + 18, VAULT.position.x + VAULT.size.x - 18)
    thief.y = clampf(thief.y, VAULT.position.y + 18, VAULT.position.y + VAULT.size.y - 18)
    for g in gems:
        if not bool(g["taken"]) and thief.distance_to(g["pos"] as Vector2) < 26.0:
            g["taken"] = true
            gems_got += 1
            _c_add_score(120, g["pos"] as Vector2)
            SoundManager.play("gem")
            _upd()
    # beams checked on a small cadence so grazes are fair
    for e in emitters:
        if _beam_hits(e):
            _alarm()
            break
    if gems_got >= gems_need and thief.distance_to(exit_door) < 34.0:
        _c_add_score(250 + (3 - alarms) * 60)
        SoundManager.play("escape")
        _c_win("Out through the dark, pockets singing.")
        queue_redraw()
        return
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    var before := score
    # grab the first gem by direct placement, stand in a pillar's heart
    # (guaranteed shadow), then walk the exit with all gems counted
    gems[0]["pos"] = thief
    _process(0.03)
    var got_one := gems_got >= 1
    thief = (pillars[0] as Rect2).get_center()
    var hit_in_shadow := false
    for e in emitters:
        if _beam_hits(e):
            hit_in_shadow = true
    gems_got = gems_need
    thief = exit_door
    _process(0.03)
    return {"ok": got_one and not hit_in_shadow and finished and score > before, "alarms": alarms}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.03, 0.03, 0.05))
    draw_rect(VAULT, Color(0.07, 0.07, 0.10))
    draw_rect(VAULT, ACCENT.darkened(0.4), false, 2.5)
    for r in pillars:
        draw_rect(r, Color(0.22, 0.22, 0.28))
        draw_rect(r, Color(0.45, 0.45, 0.55), false, 2.0)
    # beams under gems/thief
    for e in emitters:
        var from := e["pos"] as Vector2
        var dirv := Vector2(cos(_beam_angle(e)), sin(_beam_angle(e)))
        draw_line(from, from + dirv * 900.0, Color(1, 0.25, 0.25, 0.75), 3.5)
        draw_circle(from, 10.0, Color(0.4, 0.4, 0.45))
        draw_circle(from, 5.0, Color(1, 0.3, 0.3))
    for g in gems:
        if not bool(g["taken"]):
            var p := g["pos"] as Vector2
            draw_colored_polygon([p + Vector2(0, -11), p + Vector2(9, 0), p + Vector2(0, 11), p + Vector2(-9, 0)], ACCENT2)
    draw_rect(Rect2(exit_door - Vector2(10, 34), Vector2(20, 68)), Color(0.35, 0.9, 0.5) if gems_got >= gems_need else Color(0.3, 0.3, 0.35))
    draw_string(ThemeDB.fallback_font, exit_door + Vector2(0, -44), "EXIT", HORIZONTAL_ALIGNMENT_CENTER, -1, 15, Color(0.6, 1.0, 0.7))
    draw_circle(thief, 13.0, Color(0.15, 0.15, 0.2))
    draw_arc(thief, 13.0, 0, TAU, 20, Color(0.9, 0.9, 0.95), 2.0)
    draw_circle(thief + Vector2(0, -3), 5.0, Color(0.95, 0.85, 0.7))
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "move with WASD / arrows — beams reset you; 3 alarms seal the vault", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

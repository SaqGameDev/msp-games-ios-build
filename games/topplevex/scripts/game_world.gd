extends Node2D
## Topplevex — slingshot stones vs block towers. Destroy/knock off every red target.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 12
const GAME_TITLE := "Topplevex"
const ACCENT := Color(0.950, 0.650, 0.350)
const ACCENT2 := Color(0.600, 0.850, 0.550)
const SLING := Vector2(150, 548)
const GROUND_Y := 640.0

var blocks: Array = []    # {rect:Rect2, kind, alive, vy}
var platforms: Array = [] # Rect2 tops blocks rest on (plus ground)
var stone_pos := Vector2.ZERO
var stone_vel := Vector2.ZERO
var stone_active := false
var stone_hits := 0
var stones_left := 5
var aiming := false
var aim_pull := Vector2.ZERO
var targets_left := 0
var settle_t := 0.0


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
    blocks = []
    platforms = [Rect2(0, GROUND_Y, VW, 8)]
    var rng := RandomNumberGenerator.new()
    rng.seed = int(level) * 613 + 9
    var towers := 1 + mini(3, 1 + level / 3)
    stones_left = 4 + towers
    for t in range(towers):
        var base_x := 520.0 + float(t) * 260.0 + rng.randf_range(-20, 20)
        if t > 0 and level >= 7:
            platforms.append(Rect2(base_x - 70, 470, 190, 12))
        var floor_y := GROUND_Y if t == 0 or level < 7 else 470.0
        var h := rng.randi_range(3, 4 + mini(3, level / 3))
        for i in range(h):
            var kind := "wood"
            var r := rng.randf()
            if level >= 4 and r < 0.18:
                kind = "ice"
            elif level >= 5 and r > 0.86:
                kind = "powder"
            var is_target := (i == h - 1) or (h >= 5 and i == 1)
            if is_target:
                kind = "target"
            var rect := Rect2(base_x - 30 + rng.randf_range(-4, 4), floor_y - 44.0 * float(i + 1), 60, 42)
            blocks.append({"rect": rect, "kind": kind, "alive": true, "vy": 0.0})
    targets_left = 0
    for b in blocks:
        if str(b["kind"]) == "target":
            targets_left += 1
    stone_active = false
    aiming = false
    _c_banner("TOWER %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("TARGETS %d  •  STONES %d" % [targets_left, stones_left])
    _c_set_sub("Drag from the sling, release to launch — red blocks must fall")

func _support_y(b: Dictionary) -> float:
    var rect := b["rect"] as Rect2
    var best := GROUND_Y
    for p in platforms:
        var pr := p as Rect2
        if rect.position.x + rect.size.x > pr.position.x + 6 and rect.position.x < pr.position.x + pr.size.x - 6:
            if pr.position.y >= rect.position.y + rect.size.y - 2 and pr.position.y < best:
                best = pr.position.y
    for o in blocks:
        if o == b or not bool(o["alive"]):
            continue
        var orc := o["rect"] as Rect2
        if rect.position.x + rect.size.x > orc.position.x + 6 and rect.position.x < orc.position.x + orc.size.x - 6:
            if orc.position.y >= rect.position.y + rect.size.y - 2 and orc.position.y < best:
                best = orc.position.y
    return best

func _destroy_block(b: Dictionary, chain: bool = false) -> void:
    if not bool(b["alive"]):
        return
    b["alive"] = false
    var rect := b["rect"] as Rect2
    var kind := str(b["kind"])
    var center := rect.get_center()
    if kind == "target":
        targets_left -= 1
        _c_add_score(150, center)
        SoundManager.play("target")
    elif kind == "powder":
        _c_add_score(60, center)
        SoundManager.play("powder")
        spawn_explosion(center, Color(1, 0.6, 0.25), 26, 300.0)
        for o in blocks:
            if o != b and bool(o["alive"]) and (o["rect"] as Rect2).get_center().distance_to(center) < 120.0:
                _destroy_block(o, true)
    else:
        _c_add_score(40, center)
        SoundManager.play("crash", 1.1)
    spawn_explosion(center, ACCENT if kind != "target" else ACCENT2, 10, 170.0)
    _settle()

func _settle() -> void:
    # let unsupported blocks drop to their support; targets that fall
    # off their platform (drop > 50) count as knocked down
    for b in blocks:
        if not bool(b["alive"]):
            continue
        var rect := b["rect"] as Rect2
        var sup := _support_y(b)
        var bottom := rect.position.y + rect.size.y
        if sup - bottom > 50.0 and str(b["kind"]) == "target":
            _destroy_block(b)
        elif sup > bottom + 1.0:
            rect.position.y = sup - rect.size.y
            b["rect"] = rect

func _check_end() -> void:
    if finished:
        return
    if targets_left <= 0:
        _c_add_score(stones_left * 60)
        _c_win("Every target down — timber!")
        return
    if stones_left <= 0 and not stone_active:
        _c_lose("Out of stones with targets still standing.")

func _launch() -> void:
    if finished or stone_active or stones_left <= 0:
        return
    stones_left -= 1
    stone_active = true
    stone_hits = 0
    stone_pos = SLING
    stone_vel = (SLING - aim_pull) * 3.4
    SoundManager.play("launch")
    _upd()

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch:
        if event.pressed:
            aiming = true
            aim_pull = (event as InputEventScreenTouch).position
        elif aiming:
            aiming = false
            _launch()
    if event is InputEventMouseButton:
        if event.pressed:
            aiming = true
            aim_pull = (event as InputEventMouseButton).position
        elif aiming:
            aiming = false
            _launch()
    if event is InputEventMouseMotion and aiming:
        aim_pull = (event as InputEventMouseMotion).position

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    if stone_active:
        stone_vel.y += 1050.0 * delta
        stone_pos += stone_vel * delta
        var hit_done := false
        for b in blocks:
            if not bool(b["alive"]):
                continue
            var rect := b["rect"] as Rect2
            if rect.grow(10.0).has_point(stone_pos):
                _destroy_block(b)
                stone_hits += 1
                stone_vel *= 0.45
                hit_done = true
                break
        if stone_pos.y > GROUND_Y - 8 or stone_pos.x > VW + 30 or stone_hits >= 2:
            stone_active = false
            _check_end()
            _upd()
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    var before := score
    # place a stone at speed directly onto the lowest tower block —
    # the same collision path a launched shot takes
    var target_b: Dictionary = {}
    for b in blocks:
        if bool(b["alive"]):
            target_b = b
            break
    var rect := target_b["rect"] as Rect2
    stone_active = true
    stone_hits = 0
    stone_pos = rect.get_center() + Vector2(-120, -6)
    stone_vel = Vector2(620, 0)
    for i in range(40):
        _process(0.016)
        if score > before:
            break
    return {"ok": score > before, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.05, 0.06, 0.05))
    draw_rect(Rect2(0, GROUND_Y, VW, VH - GROUND_Y), Color(0.10, 0.09, 0.07))
    for p in platforms:
        var pr := p as Rect2
        if pr.position.y < GROUND_Y:
            draw_rect(pr, Color(0.35, 0.30, 0.22))
    # sling
    draw_line(SLING + Vector2(-14, 40), SLING, Color(0.5, 0.36, 0.2), 7.0)
    draw_line(SLING + Vector2(14, 40), SLING, Color(0.5, 0.36, 0.2), 7.0)
    if aiming:
        draw_line(SLING, aim_pull, Color(1, 0.85, 0.4), 3.0)
        var pv := SLING
        var vv := (SLING - aim_pull) * 3.4
        for i in range(9):
            var t := float(i) * 0.09
            pv = SLING + vv * t + Vector2(0, 525) * t * t
            draw_circle(pv, 3.0, Color(1, 1, 1, 0.4))
    if stone_active:
        draw_circle(stone_pos, 14.0, Color(0.82, 0.82, 0.86))
    else:
        draw_circle(SLING, 14.0, Color(0.82, 0.82, 0.86))
    var kind_cols := {"wood": Color(0.62, 0.45, 0.25), "ice": Color(0.65, 0.90, 1.0), "powder": Color(0.85, 0.40, 0.25), "target": Color(0.95, 0.25, 0.25)}
    for b in blocks:
        if not bool(b["alive"]):
            continue
        var rect := b["rect"] as Rect2
        var col: Color = kind_cols[str(b["kind"])]
        draw_rect(rect, col.darkened(0.25))
        draw_rect(rect, col, false, 2.5)
        if str(b["kind"]) == "target":
            draw_circle(rect.get_center(), 9.0, Color.WHITE)
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "drag from the sling to aim, release to launch", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

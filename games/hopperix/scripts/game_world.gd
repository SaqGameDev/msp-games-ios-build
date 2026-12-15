extends Node2D
## Hopperix — road/river hopper. Grid hops, traffic lanes, log rivers.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 8
const GAME_TITLE := "Hopperix"
const ACCENT := Color(0.550, 1.000, 0.450)
const ACCENT2 := Color(1.000, 0.700, 0.250)
const CELL := 64.0
const COLS := 20
const ROWS := 10
const TOP := 92.0

var rows_cfg: Array = []
var cars: Array = []
var logs: Array = []
var player := Vector2i(9, ROWS - 1)
var hop_cd := 0.0
var carry_x := 0.0
var best_row := ROWS - 1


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
    var rng := RandomNumberGenerator.new()
    rng.seed = 7000 + level * 211
    rows_cfg = []
    for r in range(ROWS):
        var kind := 0 # grass
        if r == 0:
            kind = 3 # goal bank
        elif r == ROWS - 1:
            kind = 0
        elif r % 3 == 2:
            kind = 2 # river
        else:
            kind = 1 # road
        rows_cfg.append(kind)
    cars = []
    logs = []
    for r in range(ROWS):
        var kind := int(rows_cfg[r])
        var dirn := 1.0 if r % 2 == 0 else -1.0
        if kind == 1:
            var n := 2 + level / 2 + rng.randi_range(0, 1)
            for i in range(n):
                cars.append({"row": r, "x": rng.randf_range(0.0, VW), "spd": dirn * (90.0 + float(level) * 14.0 + rng.randf_range(0.0, 50.0)), "len": rng.randf_range(76.0, 118.0), "hue": rng.randf()})
        elif kind == 2:
            for i in range(3):
                logs.append({"row": r, "x": float(i) * 430.0 + rng.randf_range(0.0, 120.0), "spd": dirn * (55.0 + float(level) * 7.0), "len": rng.randf_range(150.0, 210.0)})
    player = Vector2i(9, ROWS - 1)
    carry_x = 0.0
    best_row = ROWS - 1
    hop_cd = 0.0
    _c_banner("CROSSING %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("ROW %d / %d" % [ROWS - player.y, ROWS])
    _c_set_sub("Ride the logs — don't trust the water")

func _row_y(r: int) -> float:
    return TOP + float(r) * CELL

func _try_hop(d: Vector2i) -> void:
    if finished or hop_cd > 0.0:
        return
    var np := player + d
    np.x = clampi(np.x, 0, COLS - 1)
    np.y = clampi(np.y, 0, ROWS - 1)
    player = np
    hop_cd = 0.13
    SoundManager.play("hop", randf_range(0.94, 1.06))
    carry_x = 0.0
    if player.y < best_row:
        best_row = player.y
        _c_add_score(15, Vector2(player) * CELL + Vector2(50, TOP))
    if int(rows_cfg[player.y]) == 3:
        _c_add_score(300)
        SoundManager.play("goal")
        _c_win("Far bank reached!")
    _upd()

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch and event.pressed:
        var p := (event as InputEventScreenTouch).position
        if p.y < 130.0:
            _try_hop(Vector2i(0, -1))
        elif p.y > VH - 110.0:
            _try_hop(Vector2i(0, 1))
        elif p.x < 180.0:
            _try_hop(Vector2i(-1, 0))
        elif p.x > VW - 180.0:
            _try_hop(Vector2i(1, 0))

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    hop_cd = maxf(0.0, hop_cd - delta)
    if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
        _try_hop(Vector2i(0, -1))
    if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
        _try_hop(Vector2i(0, 1))
    if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
        _try_hop(Vector2i(-1, 0))
    if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
        _try_hop(Vector2i(1, 0))
    for c in cars:
        c["x"] = fmod(float(c["x"]) + float(c["spd"]) * delta + VW + 200.0, VW + 200.0) - 100.0
    var on_log := false
    var log_spd := 0.0
    for l in logs:
        l["x"] = fmod(float(l["x"]) + float(l["spd"]) * delta + VW + 260.0, VW + 260.0) - 130.0
    var kind := int(rows_cfg[player.y])
    var px_center := float(player.x) * CELL + CELL * 0.5 + carry_x
    if kind == 2:
        for l in logs:
            if int(l["row"]) == player.y and px_center > float(l["x"]) and px_center < float(l["x"]) + float(l["len"]):
                on_log = true
                log_spd = float(l["spd"])
        if not on_log:
            SoundManager.play("splash")
            _c_flash(0.8, Color(0.3, 0.6, 1.0))
            _c_lose("Into the river!")
            queue_redraw()
            return
        carry_x += log_spd * delta
        if px_center < 8.0 or px_center > VW - 8.0:
            SoundManager.play("splash")
            _c_lose("Swept away!")
            queue_redraw()
            return
    if kind == 1:
        for c in cars:
            if int(c["row"]) == player.y and px_center > float(c["x"]) and px_center < float(c["x"]) + float(c["len"]):
                SoundManager.play("crash")
                _c_flash()
                _c_lose("Tagged by traffic.")
                queue_redraw()
                return
    queue_redraw()

func smoke_exercise() -> Dictionary:
    var before_row := player.y
    hop_cd = 0.0
    _try_hop(Vector2i(0, -1))
    hop_cd = 0.0
    _try_hop(Vector2i(0, -1))
    return {"ok": player.y < before_row and not finished, "row": player.y, "score": score}

func _car_color(h: float) -> Color:
    var cols := [Color(0.95, 0.35, 0.30), Color(0.35, 0.65, 1.0), Color(1.0, 0.80, 0.30), Color(0.75, 0.55, 1.0), Color(0.45, 0.95, 0.60)]
    return cols[int(h * 5.0) % 5]

func _draw() -> void:
    for r in range(ROWS):
        var y := _row_y(r)
        var kind := int(rows_cfg[r])
        var col := Color(0.10, 0.20, 0.09)
        if kind == 1:
            col = Color(0.13, 0.13, 0.16)
        elif kind == 2:
            col = Color(0.08, 0.25, 0.45)
        elif kind == 3:
            col = Color(0.45, 0.38, 0.14)
        draw_rect(Rect2(0, y, VW, CELL), col)
        if kind == 1:
            draw_rect(Rect2(0, y + CELL * 0.5 - 2, VW, 4), Color(1, 1, 1, 0.25))
    for l in logs:
        var y := _row_y(int(l["row"]))
        draw_rect(Rect2(float(l["x"]), y + 10, float(l["len"]), CELL - 20), Color(0.45, 0.30, 0.16))
        draw_circle(Vector2(float(l["x"]) + 16, y + CELL * 0.5), 9.0, Color(0.62, 0.45, 0.28))
        draw_circle(Vector2(float(l["x"]) + float(l["len"]) - 16, y + CELL * 0.5), 9.0, Color(0.62, 0.45, 0.28))
    for c in cars:
        var y := _row_y(int(c["row"]))
        var dirn := 1.0 if float(c["spd"]) > 0.0 else -1.0
        draw_rect(Rect2(float(c["x"]), y + 12, float(c["len"]), CELL - 24), _car_color(float(c["hue"])))
        draw_rect(Rect2(float(c["x"]) + float(c["len"]) * 0.30, y + 18, float(c["len"]) * 0.34, CELL - 38), Color(0.75, 0.90, 1.0))
        var hx := float(c["x"]) + (float(c["len"]) - 6.0 if dirn > 0.0 else 0.0)
        draw_rect(Rect2(hx, y + 20, 6, 10), Color(1, 0.95, 0.6))
    # player frog-bot
    var pc := Vector2(float(player.x) * CELL + CELL * 0.5 + carry_x, _row_y(player.y) + CELL * 0.5)
    draw_circle(pc, 21.0, ACCENT)
    draw_circle(pc + Vector2(-9, -10), 6.0, Color.WHITE)
    draw_circle(pc + Vector2(9, -10), 6.0, Color.WHITE)
    draw_circle(pc + Vector2(-9, -10), 3.0, Color(0.08, 0.1, 0.08))
    draw_circle(pc + Vector2(9, -10), 3.0, Color(0.08, 0.1, 0.08))
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 8), "hop: arrows / edge taps", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.4))
    _c_draw_fx()

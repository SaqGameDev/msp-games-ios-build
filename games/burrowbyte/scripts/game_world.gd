extends Node2D
## Burrowbyte — drill down: fuel burns, gems glint, lava waits below.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 6
const GAME_TITLE := "Burrowbyte"
const ACCENT := Color(1.000, 0.650, 0.300)
const ACCENT2 := Color(0.550, 0.900, 1.000)
const COLS := 14
const CELL := 64.0
const OX := 208.0
# tile kinds: 0 empty, 1 soil, 2 rock, 3 gem, 4 lava, 5 fuel
const TILE_COLS := [Color(0, 0, 0, 0), Color(0.36, 0.24, 0.13), Color(0.35, 0.35, 0.4), Color(0.3, 0.75, 0.95), Color(0.95, 0.35, 0.1), Color(0.95, 0.8, 0.25)]

var tiles: Array = []       # rows of ints
var total_rows := 46
var player := Vector2i(7, 1)
var dig_target := Vector2i(-1, -1)
var dig_t := 0.0
var dig_need := 0.2
var fuel := 100.0
var hull := 100.0
var gems := 0
var gem_goal := 4
var depth_goal := 30
var cam_y := 0.0
var move_cd := 0.0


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
    total_rows = 42 + level * 6
    depth_goal = total_rows - 8
    gem_goal = 3 + level
    fuel = 100.0
    hull = 100.0
    gems = 0
    player = Vector2i(7, 1)
    dig_target = Vector2i(-1, -1)
    dig_t = 0.0
    cam_y = 0.0
    var rng := RandomNumberGenerator.new()
    rng.seed = 2600 + level * 97
    tiles = []
    for r in range(total_rows):
        var row: Array = []
        for c in range(COLS):
            var kind := 1
            if r < 2:
                kind = 0
            else:
                var roll := rng.randf()
                var rock_p := 0.06 + float(r) / float(total_rows) * 0.16
                var lava_p := 0.0
                if r > int(total_rows * 0.55):
                    lava_p = 0.05 + float(level) * 0.006
                if roll < lava_p:
                    kind = 4
                elif roll < lava_p + rock_p:
                    kind = 2
                elif roll < lava_p + rock_p + 0.055:
                    kind = 3
                elif roll < lava_p + rock_p + 0.055 + 0.022:
                    kind = 5
            row.append(kind)
        tiles.append(row)
    _c_banner("DIG %d" % level, 1.1)
    _upd()

func _upd() -> void:
    _c_set_info("DEPTH %d/%d   •   GEMS %d/%d" % [player.y, depth_goal, gems, gem_goal])
    _c_set_sub("Fuel %.0f%%   •   Hull %.0f%%" % [fuel, hull])

func _tile(cell: Vector2i) -> int:
    if cell.x < 0 or cell.x >= COLS or cell.y < 0 or cell.y >= total_rows:
        return 2
    return int(tiles[cell.y][cell.x])

func _dig_time(kind: int) -> float:
    if kind == 2:
        return 0.85
    if kind == 4:
        return 0.3
    return 0.2

func _attempt_move(dir: Vector2i, delta: float) -> void:
    if finished:
        return
    var target: Vector2i = player + dir
    if target.x < 0 or target.x >= COLS or target.y < 0 or target.y >= total_rows:
        dig_target = Vector2i(-1, -1)
        return
    var kind := _tile(target)
    if kind == 0:
        player = target
        dig_target = Vector2i(-1, -1)
        dig_t = 0.0
        move_cd = 0.09
        _upd()
        return
    if dig_target != target:
        dig_target = target
        dig_t = 0.0
        dig_need = _dig_time(kind)
    dig_t += delta
    fuel = maxf(0.0, fuel - delta * 4.5)
    if kind == 1 or kind == 3:
        SoundManager.play("drill", 1.6)
    if dig_t >= dig_need:
        tiles[target.y][target.x] = 0
        player = target
        dig_target = Vector2i(-1, -1)
        dig_t = 0.0
        move_cd = 0.09
        fuel = maxf(0.0, fuel - 1.1)
        if kind == 3:
            gems += 1
            _c_add_score(90, _cell_screen(target))
            SoundManager.play("gem")
        elif kind == 5:
            fuel = minf(100.0, fuel + 34.0)
            _c_add_score(30, _cell_screen(target))
            SoundManager.play("fuel")
        elif kind == 4:
            hull -= 26.0
            SoundManager.play("lava")
            _c_flash(0.85, Color(1.0, 0.4, 0.1))
            _c_shake(9.0)
            add_floater(_cell_screen(target), "LAVA! HULL -26", Color(1, 0.55, 0.3))
        elif kind == 2:
            SoundManager.play("rock")
        else:
            _c_add_score(4)
        _upd()
        _check_end()

func _cell_screen(cell: Vector2i) -> Vector2:
    return Vector2(OX + (float(cell.x) + 0.5) * CELL, (float(cell.y) + 0.5) * CELL - cam_y + 96.0)

func _check_end() -> void:
    if finished:
        return
    if player.y >= depth_goal and gems >= gem_goal:
        _c_add_score(200 + int(fuel))
        _c_win("Depth goal reached with %d gems banked." % gems)
    elif hull <= 0.0:
        _c_lose("The hull gave way underground.")
    elif fuel <= 0.0:
        _c_lose("Out of fuel in the dark.")

func _held_dir() -> Vector2i:
    if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
        return Vector2i(-1, 0)
    if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
        return Vector2i(1, 0)
    if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
        return Vector2i(0, 1)
    if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
        return Vector2i(0, -1)
    return Vector2i.ZERO

var touch_dir := Vector2i.ZERO

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        if not t.pressed:
            touch_dir = Vector2i.ZERO
        else:
            var p := t.position
            if p.x < 170.0 and p.y > VH - 170.0:
                touch_dir = Vector2i(-1, 0)
            elif p.x > VW - 170.0 and p.y > VH - 170.0:
                touch_dir = Vector2i(1, 0)
            elif p.y > VH - 170.0:
                touch_dir = Vector2i(0, 1)
            elif p.y < 190.0 and p.x > 200.0:
                touch_dir = Vector2i(0, -1)
    if event is InputEventMouseButton and not (event as InputEventMouseButton).pressed:
        touch_dir = Vector2i.ZERO

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    fuel = maxf(0.0, fuel - delta * 0.32)
    if fuel <= 0.0:
        _check_end()
    move_cd = maxf(0.0, move_cd - delta)
    var dir := _held_dir()
    if dir == Vector2i.ZERO:
        dir = touch_dir
    if dir != Vector2i.ZERO and move_cd <= 0.0:
        _attempt_move(dir, delta)
    elif dir == Vector2i.ZERO:
        dig_target = Vector2i(-1, -1)
        dig_t = 0.0
    var target_cam := clampf(float(player.y) * CELL - 300.0, 0.0, float(total_rows) * CELL - 560.0)
    cam_y = lerpf(cam_y, target_cam, clampf(delta * 5.0, 0.0, 1.0))
    queue_redraw()

func smoke_exercise() -> Dictionary:
    var before := score
    tiles[player.y + 1][player.x] = 3
    for i in range(30):
        _attempt_move(Vector2i(0, 1), 0.1)
        if gems > 0:
            break
    return {"ok": gems > 0 and score > before, "gems": gems, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.05, 0.035, 0.02))
    var first_row := int(cam_y / CELL)
    for r in range(first_row, mini(total_rows, first_row + 12)):
        for c in range(COLS):
            var kind := int(tiles[r][c])
            if kind == 0:
                continue
            var rect := Rect2(OX + float(c) * CELL, float(r) * CELL - cam_y + 96.0, CELL - 2, CELL - 2)
            draw_rect(rect, TILE_COLS[kind])
            if kind == 1:
                draw_circle(rect.get_center() + Vector2(12, 8), 3.0, Color(0, 0, 0, 0.25))
            elif kind == 3:
                draw_circle(rect.get_center(), 11.0, Color(0.75, 0.98, 1.0))
                draw_circle(rect.get_center(), 5.0, Color(1, 1, 1))
            elif kind == 4:
                draw_circle(rect.get_center(), 13.0, Color(1.0, 0.55, 0.15))
                draw_circle(rect.get_center(), 6.0, Color(1.0, 0.85, 0.4))
            elif kind == 5:
                draw_rect(Rect2(rect.get_center() - Vector2(9, 12), Vector2(18, 24)), Color(1.0, 0.9, 0.4))
            elif kind == 2:
                draw_rect(rect, Color(1, 1, 1, 0.13), false, 2.0)
            if dig_target == Vector2i(c, r):
                var f := clampf(dig_t / dig_need, 0.0, 1.0)
                draw_rect(Rect2(rect.position, Vector2(rect.size.x * f, 6)), ACCENT)
    # depth goal line
    var gy := float(depth_goal) * CELL - cam_y + 96.0
    if gy > 60.0 and gy < VH + 40.0:
        draw_line(Vector2(OX - 14, gy), Vector2(OX + COLS * CELL + 14, gy), Color(0.5, 0.95, 0.5, 0.8), 3.0)
        draw_string(ThemeDB.fallback_font, Vector2(OX - 8, gy - 8), "GOAL DEPTH", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.6, 1, 0.6))
    # surface
    if cam_y < 60.0:
        draw_rect(Rect2(OX, 96.0 - cam_y, COLS * CELL, 4), Color(0.6, 0.85, 0.5))
    # player drill
    var pp := _cell_screen(player)
    draw_circle(pp, 21.0, Color(0.95, 0.65, 0.25))
    draw_circle(pp, 12.0, Color(0.4, 0.42, 0.48))
    var ddir := Vector2(dig_target - player) if dig_target != Vector2i(-1, -1) else Vector2(0, 1)
    var tip := pp + ddir * 30.0
    draw_line(pp + Vector2(-ddir.y, ddir.x) * 9.0, tip, Color(0.85, 0.85, 0.9), 5.0)
    draw_line(pp - Vector2(-ddir.y, ddir.x) * 9.0, tip, Color(0.85, 0.85, 0.9), 5.0)
    # fuel/hull bars
    draw_rect(Rect2(26, 120, 22, 380), Color(1, 1, 1, 0.12))
    draw_rect(Rect2(26, 120 + 380.0 * (1.0 - fuel / 100.0), 22, 380.0 * fuel / 100.0), Color(1.0, 0.8, 0.25))
    draw_string(ThemeDB.fallback_font, Vector2(37, 108), "FUEL", HORIZONTAL_ALIGNMENT_CENTER, -1, 13, Color(1, 1, 1, 0.55))
    draw_rect(Rect2(60, 120, 22, 380), Color(1, 1, 1, 0.12))
    draw_rect(Rect2(60, 120 + 380.0 * (1.0 - hull / 100.0), 22, 380.0 * hull / 100.0), Color(0.95, 0.4, 0.3))
    draw_string(ThemeDB.fallback_font, Vector2(71, 108), "HULL", HORIZONTAL_ALIGNMENT_CENTER, -1, 13, Color(1, 1, 1, 0.55))
    # touch pads
    draw_string(ThemeDB.fallback_font, Vector2(70, VH - 26), "◀", HORIZONTAL_ALIGNMENT_CENTER, -1, 40, Color(1, 1, 1, 0.3))
    draw_string(ThemeDB.fallback_font, Vector2(640, VH - 26), "▼", HORIZONTAL_ALIGNMENT_CENTER, -1, 40, Color(1, 1, 1, 0.3))
    draw_string(ThemeDB.fallback_font, Vector2(1210, VH - 26), "▶", HORIZONTAL_ALIGNMENT_CENTER, -1, 40, Color(1, 1, 1, 0.3))
    draw_string(ThemeDB.fallback_font, Vector2(26, 70), "dig: arrows / WASD / corner pads • rock is slow • lava bites the hull", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

extends Node2D
## Dropblox — falling blocks: move, rotate, drop; clear rows before topping out.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Dropblox"
const ACCENT := Color(0.650, 0.850, 1.000)
const ACCENT2 := Color(1.000, 0.500, 0.700)
const GW := 10
const GH := 18
const CELL := 30.0
const ORIGIN := Vector2(490, 90)
const SHAPES := {
    "I": [[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)], [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3)]],
    "O": [[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]],
    "T": [[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)], [Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(0, 1)], [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 1)]],
    "S": [[Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)], [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 2)]],
    "Z": [[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)], [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2)]],
    "L": [[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2)], [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1)], [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2)], [Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]],
    "J": [[Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(0, 2)], [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 2)], [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1)]],
}
const SHAPE_COLORS := {"I": Color(0.40, 0.85, 1.0), "O": Color(1.0, 0.85, 0.30), "T": Color(0.75, 0.45, 1.0), "S": Color(0.45, 1.0, 0.45), "Z": Color(1.0, 0.35, 0.35), "L": Color(1.0, 0.60, 0.25), "J": Color(0.40, 0.50, 1.0)}
const BAG := ["I", "O", "T", "S", "Z", "L", "J"]

var grid: Array = []
var piece_shape := "I"
var piece_rot := 0
var piece_x := 3
var piece_y := 0
var piece_active := false
var queue: Array = []
var fall_timer := 0.0
var lines := 0
var quota := 3
var combo := 0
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

func _cells(shape: String, rot: int) -> Array:
    var rots: Array = SHAPES[shape]
    return rots[rot % rots.size()]

func _fits(shape: String, rot: int, px: int, py: int) -> bool:
    for c in _cells(shape, rot):
        var cx := px + int((c as Vector2i).x)
        var cy := py + int((c as Vector2i).y)
        if cx < 0 or cx >= GW or cy >= GH:
            return false
        if cy >= 0 and int(grid[cy][cx]) == 1:
            return false
    return true

func _start_level() -> void:
    rng.seed = level * 857 + 29
    grid = []
    for y in range(GH):
        var row: Array = []
        for x in range(GW):
            row.append(0)
        grid.append(row)
    lines = 0
    quota = 2 + level
    combo = 0
    fall_timer = 0.0
    queue = ["I", "I", "O"]
    var bag: Array = []
    for b in BAG:
        bag.append(b)
    for i in range(bag.size() - 1, 0, -1):
        var j := rng.randi_range(0, i)
        var tmp = bag[i]
        bag[i] = bag[j]
        bag[j] = tmp
    for b in bag:
        queue.append(String(b))
    _spawn_piece()
    _c_banner("WELL %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("LINES %d/%d  •  COMBO %d" % [lines, quota, combo])
    _c_set_sub("Arrows to move / rotate / drop — SPACE hard-drops")

func _spawn_piece() -> void:
    if queue.size() == 0:
        var bag: Array = []
        for b in BAG:
            bag.append(b)
        for i in range(bag.size() - 1, 0, -1):
            var j := rng.randi_range(0, i)
            var tmp = bag[i]
            bag[i] = bag[j]
            bag[j] = tmp
        for b in bag:
            queue.append(String(b))
    piece_shape = String(queue.pop_front())
    piece_rot = 0
    piece_x = 3
    piece_y = 0
    piece_active = true
    if not _fits(piece_shape, piece_rot, piece_x, piece_y):
        piece_active = false
        _c_lose("The well topped out.")
        _upd()

func _lock_piece() -> void:
    for c in _cells(piece_shape, piece_rot):
        var cx := piece_x + int((c as Vector2i).x)
        var cy := piece_y + int((c as Vector2i).y)
        if cy >= 0 and cy < GH and cx >= 0 and cx < GW:
            grid[cy][cx] = 1
    piece_active = false
    SoundManager.play("lock")
    var cleared := 0
    for y in range(GH - 1, -1, -1):
        var full := true
        for x in range(GW):
            if int(grid[y][x]) == 0:
                full = false
                break
        if full:
            grid.remove_at(y)
            var row: Array = []
            for x in range(GW):
                row.append(0)
            grid.insert(0, row)
            cleared += 1
    if cleared > 0:
        lines += cleared
        combo += 1
        _c_add_score(cleared * 100 * combo)
        SoundManager.play("clear")
        spawn_explosion(Vector2(640, 300), ACCENT, 12, 180.0)
        if lines >= quota:
            _c_add_score(200)
            SoundManager.play("win")
            _c_win("The well is clear — quota smashed.")
            _upd()
            return
    else:
        combo = 0
    _spawn_piece()
    _upd()

func _try_move(dx: int, dy: int) -> bool:
    if not piece_active or finished:
        return false
    if _fits(piece_shape, piece_rot, piece_x + dx, piece_y + dy):
        piece_x += dx
        piece_y += dy
        return true
    return false

func _try_rotate() -> void:
    if not piece_active or finished:
        return
    var rots: Array = SHAPES[piece_shape]
    var nr := (piece_rot + 1) % rots.size()
    if _fits(piece_shape, nr, piece_x, piece_y):
        piece_rot = nr
        SoundManager.play("rotate")

func _hard_drop() -> void:
    if not piece_active or finished:
        return
    while _try_move(0, 1):
        pass
    SoundManager.play("drop")
    _lock_piece()

func _fall_step() -> void:
    if not piece_active or finished:
        return
    if not _try_move(0, 1):
        _lock_piece()

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventKey and event.pressed and not event.echo:
        var k := (event as InputEventKey).keycode
        if k == KEY_LEFT or k == KEY_A:
            if _try_move(-1, 0):
                SoundManager.play("move")
        elif k == KEY_RIGHT or k == KEY_D:
            if _try_move(1, 0):
                SoundManager.play("move")
        elif k == KEY_UP or k == KEY_W:
            _try_rotate()
        elif k == KEY_DOWN or k == KEY_S:
            _fall_step()
        elif k == KEY_SPACE:
            _hard_drop()
        queue_redraw()

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if not finished:
        elapsed += delta
        if piece_active:
            fall_timer += delta
            var interval := maxf(0.16, 0.62 - float(level) * 0.04)
            if fall_timer >= interval:
                fall_timer = 0.0
                _fall_step()
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    var targets := [0, 4, 8]
    var placed := 0
    var guard := 0
    while placed < 3 and guard < 200:
        guard += 1
        if not piece_active:
            break
        var want_x: int = targets[placed]
        if piece_shape == "I" and piece_rot != 0:
            _try_rotate()
        while piece_x > want_x:
            if not _try_move(-1, 0):
                break
        while piece_x < want_x:
            if not _try_move(1, 0):
                break
        _hard_drop()
        placed += 1
    return {"ok": lines > 0 and score > 0, "lines": lines, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.05, 0.04, 0.12))
    draw_rect(Rect2(ORIGIN.x - 6, ORIGIN.y - 6, GW * CELL + 12, GH * CELL + 12), Color(0.15, 0.15, 0.20))
    for y in range(GH):
        for x in range(GW):
            if int(grid[y][x]) == 1:
                var r := Rect2(ORIGIN.x + float(x) * CELL, ORIGIN.y + float(y) * CELL, CELL - 2, CELL - 2)
                draw_rect(r, ACCENT2)
    if piece_active:
        for c in _cells(piece_shape, piece_rot):
            var cx := piece_x + int((c as Vector2i).x)
            var cy := piece_y + int((c as Vector2i).y)
            var r := Rect2(ORIGIN.x + float(cx) * CELL, ORIGIN.y + float(cy) * CELL, CELL - 2, CELL - 2)
            draw_rect(r, SHAPE_COLORS[piece_shape])
    draw_string(ThemeDB.fallback_font, Vector2(ORIGIN.x + GW * CELL + 40, 140), "NEXT: %s" % (String(queue[0]) if queue.size() > 0 else "-"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
    _c_draw_fx()

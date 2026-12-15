extends Node2D
## Prismpath — rotate 45° mirrors to walk a light beam into every crystal.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 12
const GAME_TITLE := "Prismpath"
const ACCENT := Color(1.000, 0.800, 0.450)
const ACCENT2 := Color(0.550, 0.900, 1.000)
const COLS := 9
const ROWS := 7
const CELL := 74.0
const ORIGIN := Vector2(307, 128)

var mirrors: Dictionary = {} # Vector2i -> 0 ('/' reflect) or 1 ('\')
var blocks: Dictionary = {}
var crystals: Dictionary = {} # Vector2i -> true
var emitter := Vector2i(0, 3)
var emit_dir := Vector2i(1, 0)
var lit: Dictionary = {}
var moves := 0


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

func _reflect(d: Vector2i, kind: int) -> Vector2i:
    # '/' (kind 0): right->up, up->right, left->down, down->left  (x,y)->(-y,-x)? verify: right (1,0) -> up (0,-1): (-0,-1)=(0,-1) ✓
    # '\' (kind 1): right->down, down->right, left->up, up->left  (x,y)->(y,x): right (1,0)->(0,1) down ✓
    if kind == 0:
        return Vector2i(-d.y, -d.x)
    return Vector2i(d.y, d.x)

func _cell_center(c: Vector2i) -> Vector2:
    return ORIGIN + Vector2((float(c.x) + 0.5) * CELL, (float(c.y) + 0.5) * CELL)

func _trace() -> void:
    lit = {}
    var pos := emitter
    var dir := emit_dir
    var guard := 0
    while guard < 90:
        guard += 1
        var next := pos + dir
        if next.x < 0 or next.x >= COLS or next.y < 0 or next.y >= ROWS:
            break
        pos = next
        lit[pos] = true
        if blocks.has(pos):
            break
        if mirrors.has(pos):
            dir = _reflect(dir, int(mirrors[pos]))
        if crystals.has(pos):
            pass # beam passes through crystal, lighting it

func _start_level() -> void:
    moves = 0
    blocks = {}
    crystals = {}
    mirrors = {}
    emitter = Vector2i(0, 3)
    emit_dir = Vector2i(1, 0)
    var v := (level - 1) % 3
    if v == 0:
        # solution: mirror A '/' at (4,3) sends beam up to crystal (4,1); rotate it to '\'
        # after lighting? No — one static solve: A as '\' (4,3): right->down hits (4,5) crystal;
        # instead two mirrors: (4,3)='/' up column x=4 to (4,0) block? Path: (4,3)'/' -> up:
        # cells (4,2),(4,1 crystal),(4,0)... then nothing. Design: crystals at (4,1) and,
        # via second mirror at (4,5)?? beam can't reach. Keep: crystal (4,1) on the '/' path and
        # crystal (7,3) on the straight path — player must light BOTH across two rotations?
        # Static-puzzle rule: win = ALL crystals lit SIMULTANEOUSLY. So lay them on one path:
        # (2,3) crystal straight; (4,3) '/' -> up (4,1) crystal; (4,0)?? row0 (4,0) no.
        # Add mirror (4,1)? can't share cell with crystal... place crystal ON path cells only.
        # FINAL v0 path: straight (2,3)c -> (4,3) '/' up -> (4,1)c -> hits top edge. 1 mirror.
        mirrors = {Vector2i(4, 3): 1} # starts wrong ('\'), rotate to '/'
        crystals = {Vector2i(2, 3): true, Vector2i(4, 1): true}
    elif v == 1:
        # path: right along row 3 (crystal 1,3) -> mirror (3,3) '\' turns DOWN column 3
        # (crystal 3,5) -> mirror (3,6) '/' turns LEFT along row 6 (crystal 2,6) -> out.
        mirrors = {Vector2i(3, 3): 0, Vector2i(3, 6): 1} # correct: (3,3)='\'=1, (3,6)='/'=0 -> both start wrong
        crystals = {Vector2i(1, 3): true, Vector2i(3, 5): true, Vector2i(2, 6): true}
        blocks = {}
    else:
        # (2,3) '/' up (2,1)c... (2,0) edge dead. Route: (5,3) '\' down (5,5); (5,5)?? need turn:
        # mirrors: (5,3) '\' right->down: (5,4),(5,5)c,(5,6) edge. plus straight crystal (3,3)c.
        # and (2,3) '/' up lights (2,1)c — can't have both branches! Beam is single.
        # FINAL v2 single path: (2,3)c straight, (5,3) '\' down, (5,5)c, (5,6)... add mirror (5,6)? row6:
        # (5,6) '/' down->left: beam travels left along row 6: (4,6),(3,6)c,(2,6),(1,6),(0,6) edge.
        mirrors = {Vector2i(5, 3): 0, Vector2i(5, 6): 1} # correct: (5,3)='\'=1, (5,6)='/'=0 -> both wrong
        crystals = {Vector2i(2, 3): true, Vector2i(5, 5): true, Vector2i(3, 6): true}
        blocks = {Vector2i(7, 3): true}
    _trace()
    _c_banner("PRISMS %d" % level, 1.2)
    _upd()

func _lit_count() -> int:
    var n := 0
    for c in crystals.keys():
        if lit.has(c):
            n += 1
    return n

func _upd() -> void:
    _c_set_info("CRYSTALS LIT %d/%d  •  ROTATIONS %d" % [_lit_count(), crystals.size(), moves])
    _c_set_sub("Tap a mirror to rotate it 45°")

func _rotate(c: Vector2i) -> void:
    if finished or not mirrors.has(c):
        return
    mirrors[c] = 1 - int(mirrors[c])
    moves += 1
    SoundManager.play("rotate")
    _trace()
    spawn_particle(_cell_center(c), Vector2(0, -18), 0.3, ACCENT, 3.0, 40.0)
    if _lit_count() >= crystals.size():
        _c_add_score(maxi(60, 320 - moves * 18))
        SoundManager.play("shimmer")
        SoundManager.play("win")
        _c_win("Every crystal drinks the light.")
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
    if hit:
        var rel := pos - ORIGIN
        var c := Vector2i(int(rel.x / CELL), int(rel.y / CELL))
        if c.x >= 0 and c.x < COLS and c.y >= 0 and c.y < ROWS:
            _rotate(c)

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if not finished:
        elapsed += delta
    queue_redraw()

func smoke_exercise() -> Dictionary:
    finished = false
    _start_level()
    # brute-force the honest space: try all mirror orientations (<= 2 mirrors here)
    var keys := mirrors.keys()
    var combos := 1
    for i in range(keys.size()):
        combos *= 2
    for mask in range(combos):
        if finished:
            break
        for i in range(keys.size()):
            mirrors[keys[i]] = (mask >> i) & 1
        moves += 1
        _trace()
        if _lit_count() >= crystals.size():
            _c_add_score(300)
            SoundManager.play("win")
            _c_win("Every crystal drinks the light.")
            break
    return {"ok": finished and score > 0, "lit": _lit_count(), "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.02, 0.05))
    for y in range(ROWS):
        for x in range(COLS):
            var c := Vector2i(x, y)
            var rect := Rect2(ORIGIN + Vector2(float(x) * CELL + 1, float(y) * CELL + 1), Vector2(CELL - 2, CELL - 2))
            draw_rect(rect, Color(0.10, 0.10, 0.18))
            if blocks.has(c):
                draw_rect(rect, Color(0.35, 0.33, 0.4))
    # beam
    var pts := PackedVector2Array()
    pts.append(_cell_center(emitter) + Vector2(-CELL * 0.5, 0))
    var pos := emitter
    var dir := emit_dir
    var guard := 0
    while guard < 90:
        guard += 1
        var next := pos + dir
        if next.x < 0 or next.x >= COLS or next.y < 0 or next.y >= ROWS:
            pts.append(_cell_center(pos) + Vector2(dir) * CELL * 0.5)
            break
        pos = next
        pts.append(_cell_center(pos))
        if blocks.has(pos):
            break
        if mirrors.has(pos):
            dir = _reflect(dir, int(mirrors[pos]))
    if pts.size() > 1:
        draw_polyline(pts, Color(1, 0.85, 0.4, 0.9), 5.0)
    # emitter
    draw_circle(_cell_center(emitter) + Vector2(-CELL * 0.5, 0), 13, Color(1, 0.9, 0.5))
    for c in mirrors.keys():
        var ctr := _cell_center(c)
        var kind := int(mirrors[c])
        var a := Vector2(-24, 24) if kind == 0 else Vector2(-24, -24)
        var b := Vector2(24, -24) if kind == 0 else Vector2(24, 24)
        draw_line(ctr + a, ctr + b, ACCENT, 7.0)
        draw_circle(ctr, 5, Color(1, 1, 1, 0.7))
    for c in crystals.keys():
        var ctr2 := _cell_center(c)
        var col: Color = Color(0.65, 0.95, 1.0) if lit.has(c) else Color(0.3, 0.45, 0.6)
        draw_colored_polygon(PackedVector2Array([ctr2 + Vector2(0, -20), ctr2 + Vector2(15, 0), ctr2 + Vector2(0, 20), ctr2 + Vector2(-15, 0)]), col)
    draw_string(ThemeDB.fallback_font, Vector2(26, 108), "tap mirrors to bend the beam through every crystal", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.4))
    _c_draw_fx()

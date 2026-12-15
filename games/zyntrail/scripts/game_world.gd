extends Node2D
## Zyntrail — neon snake. Portal-wrap edges, obstacle shards, golden combo orbs.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 10
const GAME_TITLE := "Zyntrail"
const ACCENT := Color(0.450, 1.000, 0.550)
const ACCENT2 := Color(1.000, 0.850, 0.250)
const CELL := 28.0
const COLS := 44
const ROWS := 21
const ORIGIN := Vector2(24, 96)

var snake: Array = []
var dir := Vector2i.RIGHT
var next_dir := Vector2i.RIGHT
var step_t := 0.0
var step_iv := 0.15
var food := Vector2i(30, 10)
var gold := Vector2i(-1, -1)
var gold_t := 0.0
var combo := 0
var combo_t := 0.0
var eaten := 0
var quota := 8
var time_left := 120.0
var obstacles: Array = []
var touch_cd := 0.0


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
    rng.seed = 5000 + level * 131
    snake = [Vector2i(10, 10), Vector2i(9, 10), Vector2i(8, 10), Vector2i(7, 10)]
    dir = Vector2i.RIGHT
    next_dir = Vector2i.RIGHT
    step_iv = maxf(0.075, 0.155 - float(level) * 0.008)
    quota = 6 + level * 2
    eaten = 0
    combo = 0
    combo_t = 0.0
    time_left = 100.0 + float(level) * 5.0
    obstacles = []
    var want := (level - 1) * 3
    var guard := 0
    while obstacles.size() < want and guard < 400:
        guard += 1
        var c := Vector2i(rng.randi_range(2, COLS - 3), rng.randi_range(2, ROWS - 3))
        if c.y == 10 or snake.has(c) or obstacles.has(c):
            continue
        obstacles.append(c)
    gold = Vector2i(-1, -1)
    gold_t = 6.0
    _place_food()
    _c_banner("LEVEL %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("ORBS %d/%d   LENGTH %d   %.0fs" % [eaten, quota, snake.size(), time_left])
    _c_set_sub("COMBO x%d" % maxi(1, combo) if combo > 1 else "Golden orbs start a combo chain")

func _place_food() -> void:
    var rng := RandomNumberGenerator.new()
    rng.randomize()
    while true:
        var c := Vector2i(rng.randi_range(0, COLS - 1), rng.randi_range(0, ROWS - 1))
        if not snake.has(c) and not obstacles.has(c) and c != gold:
            food = c
            return

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch and event.pressed and touch_cd <= 0.0:
        var p := (event as InputEventScreenTouch).position
        var head_px := ORIGIN + Vector2(snake[0]) * CELL
        var d := p - head_px
        if absf(d.x) > absf(d.y):
            _turn(Vector2i(signi(int(d.x)), 0))
        else:
            _turn(Vector2i(0, signi(int(d.y))))
        touch_cd = 0.08

func signi(v: int) -> int:
    return 1 if v >= 0 else -1

func _turn(d: Vector2i) -> void:
    if d != -dir and d != Vector2i.ZERO:
        next_dir = d

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    touch_cd = maxf(0.0, touch_cd - delta)
    time_left -= delta
    if time_left <= 0.0:
        _c_lose("Out of time with %d/%d orbs." % [eaten, quota])
        queue_redraw()
        return
    if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
        _turn(Vector2i.LEFT)
    if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
        _turn(Vector2i.RIGHT)
    if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
        _turn(Vector2i.UP)
    if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
        _turn(Vector2i.DOWN)
    if combo_t > 0.0:
        combo_t -= delta
        if combo_t <= 0.0:
            combo = 0
    if gold.x < 0:
        gold_t -= delta
        if gold_t <= 0.0:
            gold = Vector2i(randi_range(1, COLS - 2), randi_range(1, ROWS - 2))
            if snake.has(gold) or obstacles.has(gold) or gold == food:
                gold = Vector2i(-1, -1)
                gold_t = 3.0
    step_t += delta
    while step_t >= step_iv:
        step_t -= step_iv
        _step()
        if finished:
            break
    if int(elapsed * 4.0) != int((elapsed - delta) * 4.0):
        _upd()
    queue_redraw()

func _step() -> void:
    dir = next_dir
    var head: Vector2i = snake[0] + dir
    head.x = posmod(head.x, COLS)
    head.y = posmod(head.y, ROWS)
    if obstacles.has(head):
        SoundManager.play("die")
        _c_flash()
        _c_lose("You slammed a shard block.")
        return
    var will_grow := head == food or head == gold
    var body_check: Array = snake if will_grow else snake.slice(0, snake.size() - 1)
    if body_check.has(head):
        SoundManager.play("die")
        _c_flash()
        _c_lose("You bit your own trail.")
        return
    snake.push_front(head)
    if head == food:
        eaten += 1
        combo = 0
        _c_add_score(50, ORIGIN + Vector2(head) * CELL)
        SoundManager.play("eat")
        spawn_explosion(ORIGIN + Vector2(head) * CELL + Vector2(14, 14), ACCENT, 6, 90.0)
        _place_food()
        if eaten >= quota:
            _c_win("Quota smashed — %d orbs eaten." % eaten)
            return
    elif head == gold:
        combo += 1
        combo_t = 4.0
        var pts := 100 * combo
        _c_add_score(pts, ORIGIN + Vector2(head) * CELL)
        SoundManager.play("bonus", 1.0 + float(combo) * 0.06)
        gold = Vector2i(-1, -1)
        gold_t = 7.0
    else:
        snake.pop_back()
    _upd()

func smoke_exercise() -> Dictionary:
    var before := score
    var head: Vector2i = snake[0]
    food = Vector2i(posmod(head.x + 1, COLS), head.y)
    dir = Vector2i.RIGHT
    next_dir = Vector2i.RIGHT
    _step()
    return {"ok": score > before and eaten >= 1, "eaten": eaten, "len": snake.size()}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.05, 0.03))
    draw_rect(Rect2(ORIGIN - Vector2(4, 4), Vector2(COLS, ROWS) * CELL + Vector2(8, 8)), Color(0.10, 0.16, 0.10), false, 3.0)
    for gx in range(COLS):
        for gy in range(ROWS):
            if (gx + gy) % 2 == 0:
                draw_rect(Rect2(ORIGIN + Vector2(gx, gy) * CELL, Vector2(CELL, CELL)), Color(1, 1, 1, 0.025))
    for o in obstacles:
        draw_rect(Rect2(ORIGIN + Vector2(o) * CELL + Vector2(3, 3), Vector2(CELL - 6, CELL - 6)), Color(0.55, 0.45, 0.65))
    var fc := ORIGIN + Vector2(food) * CELL + Vector2(CELL / 2, CELL / 2)
    draw_circle(fc, 9.0 + sin(elapsed * 6.0) * 1.5, ACCENT2)
    draw_circle(fc, 4.5, Color.WHITE)
    if gold.x >= 0:
        var gc := ORIGIN + Vector2(gold) * CELL + Vector2(CELL / 2, CELL / 2)
        draw_circle(gc, 11.0, Color(1.0, 0.85, 0.2))
        draw_circle(gc, 5.5, Color(1, 1, 1, 0.9))
    for i in range(snake.size() - 1, -1, -1):
        var p: Vector2 = ORIGIN + Vector2(snake[i]) * CELL
        var t := 1.0 - float(i) / float(maxi(1, snake.size()))
        var col := ACCENT.lerp(ACCENT2, 1.0 - t)
        var shrink := 2.0 + float(i) * 0.12
        draw_rect(Rect2(p + Vector2(shrink, shrink), Vector2(CELL - shrink * 2.0, CELL - shrink * 2.0)), col)
        if i == 0:
            draw_circle(p + Vector2(CELL / 2, CELL / 2), 4.0, Color(0.05, 0.1, 0.05))
    _c_draw_fx()

extends Node2D
## Pathwarden — open-field tower defense; enemies BFS-pathfind around YOUR towers.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 6
const GAME_TITLE := "Pathwarden"
const ACCENT := Color(0.600, 0.950, 0.550)
const ACCENT2 := Color(1.000, 0.650, 0.300)
const COLS := 16
const ROWS := 8
const CELL := 72.0
const OX := 64.0
const OY := 118.0
const ENTRY := Vector2i(0, 4)
const KEEP := Vector2i(15, 4)
const COST := [50, 40]
const RANGE := [152.0, 132.0]
const DMG := [1, 1]
const RATE := [0.45, 0.8]

var grid: Array = []          # ROWS x COLS of tower type or -1
var enemies: Array = []       # {cell pos float, hp, maxhp, slow_t, speed, reward, boss}
var towers: Array = []        # {cell, type, cd}
var shots: Array = []         # visual tracers {a,b,t}
var credits := 130
var hearts := 10
var wave := 0
var waves_total := 8
var to_spawn := 0
var spawn_t := 0.0
var between_t := 2.0
var build_type := 0
var path_cache: Array = []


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
    # build-type buttons on the HUD layer
    var b1 := _mk_button("GUN 50")
    b1.custom_minimum_size = Vector2(130, 42)
    b1.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    b1.position = Vector2(-372, 12)
    b1.pressed.connect(func() -> void: build_type = 0)
    hud_layer.add_child(b1)
    var b2 := _mk_button("FROST 40")
    b2.custom_minimum_size = Vector2(140, 42)
    b2.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    b2.position = Vector2(-222, 12)
    b2.pressed.connect(func() -> void: build_type = 1)
    hud_layer.add_child(b2)
    _start_level()

func _start_level() -> void:
    grid = []
    for r in range(ROWS):
        var row: Array = []
        for c in range(COLS):
            row.append(-1)
        grid.append(row)
    enemies = []
    towers = []
    shots = []
    credits = 120 + level * 15
    hearts = 10
    wave = 0
    waves_total = 6 + level
    to_spawn = 0
    between_t = 2.5
    build_type = 0
    path_cache = _bfs(grid)
    _c_banner("MAP %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("WAVE %d/%d   •   ❤ %d   •   ¤ %d" % [mini(wave, waves_total), waves_total, hearts, credits])
    _c_set_sub("Tap a tile to build the selected turret — tap a turret to sell (half back)")

func _bfs(g: Array) -> Array:
    var prev := {}
    var seen := {}
    var q: Array = [ENTRY]
    seen[ENTRY] = true
    var found := false
    while not q.is_empty():
        var cur: Vector2i = q.pop_front()
        if cur == KEEP:
            found = true
            break
        for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
            var nx: Vector2i = cur + d
            if nx.x < 0 or nx.x >= COLS or nx.y < 0 or nx.y >= ROWS:
                continue
            if seen.has(nx):
                continue
            if int(g[nx.y][nx.x]) >= 0 and nx != KEEP:
                continue
            seen[nx] = true
            prev[nx] = cur
            q.append(nx)
    if not found:
        return []
    var path: Array = []
    var cur2: Vector2i = KEEP
    while cur2 != ENTRY:
        path.push_front(cur2)
        cur2 = prev[cur2]
    path.push_front(ENTRY)
    return path

func _cell_center(cell: Vector2i) -> Vector2:
    return Vector2(OX + (float(cell.x) + 0.5) * CELL, OY + (float(cell.y) + 0.5) * CELL)

func _try_build(cell: Vector2i) -> bool:
    if cell == ENTRY or cell == KEEP:
        return false
    if int(grid[cell.y][cell.x]) >= 0:
        # sell
        var t := -1
        for tw in towers:
            if (tw["cell"] as Vector2i) == cell:
                t = int(tw["type"])
                towers.erase(tw)
                break
        if t >= 0:
            credits += COST[t] / 2
            grid[cell.y][cell.x] = -1
            path_cache = _bfs(grid)
            SoundManager.play("coin", 0.9)
            _upd()
            return true
        return false
    if credits < COST[build_type]:
        SoundManager.play("alarm", 1.4)
        add_floater(_cell_center(cell), "NEED ¤%d" % COST[build_type], Color(1, 0.6, 0.5))
        return false
    grid[cell.y][cell.x] = build_type
    var p := _bfs(grid)
    if p.is_empty():
        grid[cell.y][cell.x] = -1
        SoundManager.play("alarm")
        add_floater(_cell_center(cell), "PATH MUST STAY OPEN", Color(1, 0.6, 0.5))
        return false
    credits -= COST[build_type]
    towers.append({"cell": cell, "type": build_type, "cd": 0.0})
    path_cache = p
    SoundManager.play("build")
    spawn_explosion(_cell_center(cell), ACCENT, 8, 110.0)
    _upd()
    return true

func _spawn_wave() -> void:
    wave += 1
    to_spawn = 5 + wave + level
    spawn_t = 0.2
    SoundManager.play("alarm", 1.2)
    _c_banner("WAVE %d" % wave, 1.0)
    _upd()

func _make_enemy() -> Dictionary:
    var boss := wave >= waves_total and to_spawn == 1
    var hp := 2 + int(float(wave) * 0.9) + level
    if boss:
        hp *= 8
    return {"pos": _cell_center(ENTRY) + Vector2(-30, 0), "cell": ENTRY, "next": 1, "hp": hp, "maxhp": hp, "slow_t": 0.0, "speed": randf_range(48.0, 60.0) + float(level) * 2.0, "reward": 11 if not boss else 90, "boss": boss}

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    var pos := Vector2.ZERO
    var go := false
    if event is InputEventScreenTouch and event.pressed:
        pos = (event as InputEventScreenTouch).position
        go = true
    if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
        pos = (event as InputEventMouseButton).position
        go = true
    if event is InputEventKey and event.pressed and not event.echo:
        var k := (event as InputEventKey).keycode
        if k == KEY_1:
            build_type = 0
        if k == KEY_2:
            build_type = 1
    if go and not finished:
        var cx := int((pos.x - OX) / CELL)
        var cy := int((pos.y - OY) / CELL)
        if cx >= 0 and cx < COLS and cy >= 0 and cy < ROWS:
            _try_build(Vector2i(cx, cy))

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    # waves
    if to_spawn > 0:
        spawn_t -= delta
        if spawn_t <= 0.0:
            spawn_t = 0.85
            to_spawn -= 1
            enemies.append(_make_enemy())
    elif enemies.is_empty():
        if wave >= waves_total:
            _c_add_score(200 + hearts * 20)
            _c_win("The keep stands — all %d waves turned back." % waves_total)
            queue_redraw()
            return
        between_t -= delta
        if between_t <= 0.0:
            between_t = 2.5
            _spawn_wave()
    # enemies move along BFS path
    if path_cache.size() > 1:
        for i in range(enemies.size() - 1, -1, -1):
            var e: Dictionary = enemies[i]
            var idx := int(e["next"])
            if idx >= path_cache.size():
                hearts -= 1
                SoundManager.play("hurt")
                _c_flash(0.45)
                enemies.remove_at(i)
                _upd()
                if hearts <= 0:
                    _c_lose("The keep has fallen.")
                    queue_redraw()
                    return
                continue
            var target := _cell_center(path_cache[idx])
            var sp := float(e["speed"]) * (0.5 if float(e["slow_t"]) > 0.0 else 1.0)
            e["slow_t"] = maxf(0.0, float(e["slow_t"]) - delta)
            var np: Vector2 = (e["pos"] as Vector2).move_toward(target, sp * delta)
            e["pos"] = np
            if np.distance_to(target) < 3.0:
                e["next"] = idx + 1
                e["cell"] = path_cache[idx]
            enemies[i] = e
    # towers fire
    for tw in towers:
        tw["cd"] = maxf(0.0, float(tw["cd"]) - delta)
        if float(tw["cd"]) > 0.0:
            continue
        var tc := _cell_center(tw["cell"])
        var best: Dictionary = {}
        var best_prog := -1.0
        for e in enemies:
            if (e["pos"] as Vector2).distance_to(tc) <= RANGE[int(tw["type"])]:
                var prog := float(int(e["next"])) - (e["pos"] as Vector2).distance_to(_cell_center(path_cache[mini(int(e["next"]), path_cache.size() - 1)])) / CELL
                if prog > best_prog:
                    best_prog = prog
                    best = e
        if not best.is_empty():
            tw["cd"] = RATE[int(tw["type"])]
            best["hp"] = int(best["hp"]) - DMG[int(tw["type"])]
            if int(tw["type"]) == 1:
                best["slow_t"] = 1.2
            shots.append({"a": tc, "b": best["pos"], "t": 0.12, "frost": int(tw["type"]) == 1})
            SoundManager.play("shoot", 1.3)
            if int(best["hp"]) <= 0 and enemies.has(best):
                enemies.erase(best)
                credits += int(best["reward"])
                _c_add_score(15 if not bool(best["boss"]) else 200, best["pos"])
                SoundManager.play("hit")
                spawn_explosion(best["pos"], Color(1.0, 0.6, 0.3) if not bool(best["boss"]) else Color(1.0, 0.35, 0.3), 10 if not bool(best["boss"]) else 26, 170.0)
                _upd()
    for i in range(shots.size() - 1, -1, -1):
        var s: Dictionary = shots[i]
        s["t"] = float(s["t"]) - delta
        if float(s["t"]) <= 0.0:
            shots.remove_at(i)
        else:
            shots[i] = s
    queue_redraw()

func smoke_exercise() -> Dictionary:
    var before := score
    build_type = 0
    credits = 500
    _try_build(Vector2i(3, 3))
    _try_build(Vector2i(3, 5))
    var e := _make_enemy()
    e["hp"] = 1
    e["pos"] = _cell_center(Vector2i(3, 4))
    e["cell"] = Vector2i(3, 4)
    e["next"] = 1
    # recompute path target sanity: place path manually from entry to keep across row 4
    path_cache = []
    for c in range(COLS):
        path_cache.append(Vector2i(c, 4))
    enemies.append(e)
    for i in range(30):
        _process(0.1)
        if score > before:
            break
    return {"ok": score > before, "towers": towers.size(), "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.04, 0.06, 0.04))
    # field
    for r in range(ROWS):
        for c in range(COLS):
            var rect := Rect2(OX + float(c) * CELL, OY + float(r) * CELL, CELL - 2, CELL - 2)
            var col := Color(0.07, 0.11, 0.06) if (c + r) % 2 == 0 else Color(0.065, 0.10, 0.055)
            draw_rect(rect, col)
            draw_rect(rect, Color(1, 1, 1, 0.05), false, 1.0)
    # path preview
    for i in range(1, path_cache.size()):
        var a := _cell_center(path_cache[i - 1])
        var b := _cell_center(path_cache[i])
        draw_line(a, b, Color(1.0, 0.9, 0.5, 0.20), 9.0)
    # entry + keep
    draw_rect(Rect2(OX - 6, OY + 4.0 * CELL, 12, CELL - 2), Color(0.9, 0.35, 0.3))
    var kc := _cell_center(KEEP)
    draw_rect(Rect2(kc - Vector2(30, 30), Vector2(60, 60)), Color(0.55, 0.5, 0.45))
    draw_rect(Rect2(kc - Vector2(30, 30), Vector2(60, 16)), ACCENT2)
    draw_string(ThemeDB.fallback_font, kc + Vector2(0, 6), "KEEP", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color(0.1, 0.1, 0.1))
    # towers
    for tw in towers:
        var tc := _cell_center(tw["cell"])
        if int(tw["type"]) == 0:
            draw_circle(tc, 24.0, Color(0.35, 0.38, 0.45))
            draw_circle(tc, 13.0, ACCENT)
        else:
            draw_circle(tc, 24.0, Color(0.3, 0.45, 0.6))
            draw_circle(tc, 13.0, Color(0.6, 0.9, 1.0))
        draw_arc(tc, RANGE[int(tw["type"])] * 0.22, 0, TAU, 24, Color(1, 1, 1, 0.07), 1.0)
    # enemies
    for e in enemies:
        var p: Vector2 = e["pos"]
        var big := 26.0 if bool(e["boss"]) else 16.0
        draw_circle(p, big, Color(0.75, 0.3, 0.5) if not bool(e["boss"]) else Color(0.9, 0.25, 0.25))
        draw_circle(p + Vector2(-big * 0.3, -big * 0.3), big * 0.32, Color(1, 1, 1, 0.35))
        var f := clampf(float(e["hp"]) / float(e["maxhp"]), 0.0, 1.0)
        draw_rect(Rect2(p - Vector2(18, big + 12), Vector2(36, 5)), Color(0, 0, 0, 0.5))
        draw_rect(Rect2(p - Vector2(18, big + 12), Vector2(36.0 * f, 5)), Color(0.5, 0.95, 0.4))
        if float(e["slow_t"]) > 0.0:
            draw_arc(p, big + 4.0, 0, TAU, 20, Color(0.6, 0.9, 1.0), 2.0)
    for s in shots:
        draw_line(s["a"], s["b"], Color(0.6, 0.9, 1.0, 0.8) if bool(s["frost"]) else Color(1.0, 0.9, 0.45, 0.8), 2.5)
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 10), "1/2 or buttons pick turret • path (pale line) reroutes around towers • sealing it is refused", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

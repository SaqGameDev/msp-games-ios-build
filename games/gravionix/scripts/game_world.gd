extends Node2D
## Gravionix — gravity-flip platformer. ASCII levels (32px cells, 40x21).
## # solid, ^ spikes (floor), v spikes (ceiling), C core, E exit, P spawn.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 8
const GAME_TITLE := "Gravionix"
const ACCENT := Color(0.710, 1.000, 0.240)
const ACCENT2 := Color(0.540, 0.360, 1.000)
const CELL := 32.0
const GRAV := 1500.0
const RUN := 265.0

const MAPS := {
1: [
"########################################",
"#P.....................................#",
"#..........C...........................#",
"##########......########################",
"#......................................#",
"#....................C.................#",
"######################......############",
"#......................................#",
"#..........C.........................E.#",
"########################################",
"#......................................#",
"#......................................#",
"####................................####",
"#......................................#",
"#................C.....................#",
"#####......#############################",
"#......................................#",
"#....................................###",
"#..^^..............................#####",
"########################################",
"########################################",
],
2: [
"########################################",
"#......................................#",
"#..######..........######...........E..#",
"#..#....#..........#....#..........###.#",
"#..#....#....C.....#....#....C.........#",
"#..#....############....#####..........#",
"#..#...................................#",
"#..#################..........##########",
"#P..................#..................#",
"#####...............#....C.............#",
"#...................####################",
"#......^^..............................#",
"########################################",
"#......................................#",
"#.........C...........######...........#",
"#########......##################......#",
"#......................................#",
"#......................................#",
"#...........^^.........................#",
"########################################",
"########################################",
],
3: [
"########################################",
"#P........#............................#",
"#####.....#......C...........#####.....#",
"#.........####..........####.......#...#",
"#....C..........####..........C....#...#",
"##########..........############...#..E#",
"#..................................#####",
"#....######..........######............#",
"#..........#....C....#..........C......#",
"#..........###########..........####...#",
"#..^^...............................#..#",
"########################################",
"#......................................#",
"#.....####.............####............#",
"#..........C......C..........######....#",
"#####..............................#...#",
"#..................................#...#",
"#.........^^..........^^...........#...#",
"#..................................#####",
"########################################",
"########################################",
],
4: [
"########################################",
"#.............######...................#",
"#..C..........#....#..........C........#",
"######........#....#...............#####",
"#.............######...................#",
"#....................................E.#",
"#########..........#####################",
"#......................................#",
"#P.....C...........#######....C........#",
"#..##########................###########",
"#......................................#",
"#####....^^..........^^..........#######",
"#......................................#",
"#...............######.................#",
"#..C............#....#...........C.....#",
"#######.........#....#.........#########",
"#...............######.................#",
"#......................................#",
"#...........^^...............^^........#",
"########################################",
"########################################",
],
5: [
"########################################",
"#P....#........#........#..............#",
"#.....#...C....#...C....#.......C......#",
"##....####..######..#####..#########...#",
"#....................................E.#",
"#..#####################################",
"#......................................#",
"#......####..........####..........#...#",
"#..C........#...C....#......C......#...#",
"####........###..#########..##########.#",
"#......................................#",
"#....................................###",
"#....^^.....^^......^^.................#",
"########################################",
"#......................................#",
"#........####............####..........#",
"#......................................#",
"#..C..................C................#",
"##########........................######",
"#............^^........................#",
"########################################",
],
6: [
"########################################",
"#......#..........#..........#.........#",
"#..C...#....C.....#....C.....#....C....#",
"####...#####..#########..#####...#######",
"#......................................#",
"#....................................E.#",
"##..####################################",
"#P.....................................#",
"#...####......####.......####..........#",
"#..........C.......C..........C....#...#",
"#####..########..#######..##########...#",
"#......................................#",
"#......................................#",
"#..^^......^^.......^^.......^^........#",
"########################################",
"#......................................#",
"#.......######..............######.....#",
"#......................................#",
"#..C...............C................C..#",
"########################################",
"########################################",
],
7: [
"########################################",
"#P..........#..............#...........#",
"#####.......#......C.......#.....C.....#",
"#...........#####......#########.......#",
"#....C..............................E..#",
"##########....##################....####",
"#......................................#",
"#........####...........####...........#",
"#..C..........#....C....#.........C....#",
"####..........####..#####..........#####",
"#......................................#",
"#......................................#",
"#..^^....^^.....^^.....^^......^^......#",
"########################################",
"#......................................#",
"#.............######...................#",
"#....C.................................#",
"#......................C...............#",
"#########............................###",
"#.............^^.......................#",
"########################################",
],
8: [
"########################################",
"#..#.....#.....#.....#.....#.....#.....#",
"#..#..C..#..C..#..C..#..C..#..C..#..C..#",
"#..####..####..####..####..####..####..#",
"#......................................#",
"#....................................E.#",
"########################################",
"#P.....................................#",
"#......................................#",
"#...####....####....####....####.......#",
"#......................................#",
"#......^^......^^......^^......^^......#",
"########################################",
"#......................................#",
"#.........####..........####...........#",
"#......................................#",
"#...C......................C...........#",
"####................................####",
"#......................................#",
"#......................................#",
"########################################",
],
}

var solids: Array = [] # Rect2
var spikes: Array = [] # Rect2
var cores: Array = [] # {pos, got}
var exit_rect := Rect2()
var spawn := Vector2(80, 80)
var player := Vector2(80, 80)
var vel := Vector2.ZERO
var grav_dir: float = 1.0
var on_ground: bool = false
var deaths: int = 0
var cores_left: int = 0
var flip_cd: float = 0.0
var coyote: float = 0.0
var touch_left: bool = false
var touch_right: bool = false
var trail: Array = []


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
    solids = []
    spikes = []
    cores = []
    var rows: Array = MAPS[level]
    for y in range(rows.size()):
        var row: String = rows[y]
        for x in range(row.length()):
            var ch := row[x]
            var r := Rect2(x * CELL, 60.0 + y * CELL, CELL, CELL)
            match ch:
                "#":
                    solids.append(r)
                "^", "v":
                    spikes.append(r)
                "C":
                    cores.append({"pos": r.get_center(), "got": false})
                "E":
                    exit_rect = r
                "P":
                    spawn = r.get_center()
    player = spawn
    vel = Vector2.ZERO
    grav_dir = 1.0
    deaths = 0
    cores_left = cores.size()
    trail = []
    _c_banner("LEVEL %d" % level, 1.3)
    _update_info()

func _update_info() -> void:
    _c_set_info("CORES %d LEFT   DEATHS %d" % [cores_left, deaths])
    _c_set_sub("Collect every core, then reach the EXIT")

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if finished:
        return
    if event is InputEventKey:
        var k := event as InputEventKey
        if k.pressed and not k.echo and (k.keycode == KEY_SPACE or k.keycode == KEY_W or k.keycode == KEY_UP):
            _flip()
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        if t.pressed:
            if t.position.x > 880.0:
                _flip()
            elif t.position.x < 200.0:
                touch_left = true
            elif t.position.x < 420.0:
                touch_right = true
        else:
            if t.position.x < 200.0:
                touch_left = false
            elif t.position.x < 420.0:
                touch_right = false
    if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
        if get_global_mouse_position().x > 880.0:
            _flip()

func _flip() -> void:
    if flip_cd > 0.0 or finished:
        return
    grav_dir = -grav_dir
    flip_cd = 0.22
    vel.y = 60.0 * grav_dir
    SoundManager.play("flip")
    for i in range(8):
        spawn_particle(player, Vector2(randf_range(-70, 70), randf_range(-30, 30) - 90 * grav_dir), 0.35, ACCENT, 3.0)

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    if flip_cd > 0.0:
        flip_cd -= delta
    var dir := 0.0
    var kv := _c_keys()
    dir = kv.x
    if touch_left:
        dir = -1.0
    if touch_right:
        dir = 1.0
    vel.x = dir * RUN
    vel.y += GRAV * grav_dir * delta
    vel.y = clampf(vel.y, -880.0, 880.0)
    # move X with collision
    player.x += vel.x * delta
    var pr := Rect2(player - Vector2(11, 13), Vector2(22, 26))
    for s in solids:
        if pr.intersects(s):
            if vel.x > 0.0:
                player.x = s.position.x - 11.0
            elif vel.x < 0.0:
                player.x = s.end.x + 11.0
            pr = Rect2(player - Vector2(11, 13), Vector2(22, 26))
    # move Y with collision
    player.y += vel.y * delta
    pr = Rect2(player - Vector2(11, 13), Vector2(22, 26))
    on_ground = false
    for s in solids:
        if pr.intersects(s):
            if grav_dir > 0.0 and vel.y > 0.0:
                player.y = s.position.y - 13.0
                on_ground = true
            elif grav_dir < 0.0 and vel.y < 0.0:
                player.y = s.end.y + 13.0
                on_ground = true
            elif vel.y > 0.0:
                player.y = s.position.y - 13.0
            elif vel.y < 0.0:
                player.y = s.end.y + 13.0
            vel.y = 0.0
            pr = Rect2(player - Vector2(11, 13), Vector2(22, 26))
    player.x = clampf(player.x, 16.0, VW - 16.0)
    if player.y < 40.0 or player.y > VH + 60.0:
        _die()
        queue_redraw()
        return
    # trail
    trail.push_front(player)
    while trail.size() > 9:
        trail.pop_back()
    # spikes
    pr = Rect2(player - Vector2(9, 11), Vector2(18, 22))
    for s in spikes:
        if pr.intersects((s as Rect2).grow(-6.0)):
            _die()
            queue_redraw()
            return
    # cores
    for c in cores:
        if not bool(c["got"]) and player.distance_to(c["pos"]) < 24.0:
            c["got"] = true
            cores_left -= 1
            _c_add_score(100, c["pos"])
            SoundManager.play("core")
            spawn_explosion(c["pos"], ACCENT, 8, 120.0)
            if cores_left == 0:
                SoundManager.play("open")
                _c_banner("EXIT OPEN!", 1.2)
            _update_info()
    # exit
    if cores_left <= 0 and Rect2(player - Vector2(11, 13), Vector2(22, 26)).intersects(exit_rect):
        _c_add_score(maxi(0, 400 - deaths * 40))
        _c_win("Gravity mastered — deaths: %d." % deaths, "Deaths %d" % deaths)
    queue_redraw()

func _die() -> void:
    deaths += 1
    SoundManager.play("hurt")
    spawn_explosion(player, Color(1, 0.4, 0.35), 16, 220.0)
    _c_flash(0.6)
    player = spawn
    vel = Vector2.ZERO
    grav_dir = 1.0
    _update_info()

func smoke_exercise() -> Dictionary:
    # walk right, flip gravity, and grab the first core by teleport assist
    vel.x = RUN
    _process(0.05)
    _flip()
    if cores.size() > 0:
        player = cores[0]["pos"]
        _process(0.05)
    return {"ok": cores_left < cores.size() or score > 0, "cores_left": cores_left, "grav_dir": grav_dir}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.05, 0.04, 0.14))
    for i in range(9):
        draw_circle(Vector2(90 + i * 150, 110 + (i % 3) * 190), 1.8, Color(1, 1, 1, 0.25))
    for s in solids:
        draw_rect(s, Color(0.22, 0.2, 0.42))
        draw_rect(s, Color(0.4, 0.36, 0.7), false, 1.5)
    for s in spikes:
        var r: Rect2 = s
        for k in range(3):
            var bx := r.position.x + k * (CELL / 3.0)
            var up := r.position.y > 400.0 or true
            # draw 3 triangles pointing toward the room (up for floor spikes on bottom rows handled by map v/^ alike)
            draw_colored_polygon(PackedVector2Array([Vector2(bx, r.end.y), Vector2(bx + CELL / 3.0, r.end.y), Vector2(bx + CELL / 6.0, r.position.y)]), Color(0.9, 0.92, 1.0))
    # exit
    var ec := Color(0.4, 1, 0.5) if cores_left <= 0 else Color(0.35, 0.4, 0.45)
    draw_rect(exit_rect, ec, false, 3.0)
    draw_string(ThemeDB.fallback_font, exit_rect.position + Vector2(16, 22), "EXIT", HORIZONTAL_ALIGNMENT_CENTER, -1, 13, ec)
    # cores
    for c in cores:
        if bool(c["got"]):
            continue
        var cp: Vector2 = c["pos"]
        var pulse := 1.0 + sin(elapsed * 4.0 + cp.x) * 0.15
        draw_circle(cp, 9.0 * pulse, ACCENT)
        draw_circle(cp, 4.5 * pulse, Color.WHITE)
    # player trail + body (flips with gravity)
    for i in range(trail.size()):
        var tp: Vector2 = trail[i]
        var cc := ACCENT2
        cc.a = 0.16 * (1.0 - float(i) / 9.0)
        draw_circle(tp, 10.0, cc)
    var flip := 1.0 if grav_dir > 0.0 else -1.0
    draw_rect(Rect2(player - Vector2(11, 13), Vector2(22, 26)), Color(0.95, 0.97, 1.0))
    draw_rect(Rect2(player - Vector2(11, 13), Vector2(22, 26)), ACCENT2, false, 2.0)
    draw_circle(player + Vector2(4, -3 * flip), 3.2, Color(0.08, 0.08, 0.16))
    draw_circle(player + Vector2(-4, -3 * flip), 3.2, Color(0.08, 0.08, 0.16))
    # touch zones hint (bottom corners)
    draw_string(ThemeDB.fallback_font, Vector2(30, VH - 14), "◀ ▶ move", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.35))
    draw_string(ThemeDB.fallback_font, Vector2(VW - 30, VH - 14), "TAP = FLIP ⇅", HORIZONTAL_ALIGNMENT_RIGHT, -1, 16, Color(1, 1, 1, 0.35))
    _c_draw_fx()

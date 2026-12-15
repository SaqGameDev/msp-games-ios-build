extends Node2D
## Stratokestrel — side-scrolling shmup. Auto-fire cannon, weapon pods,
## 6 stages of waves; stage 3 mini-boss, stage 6 the Sky Fortress.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 6
const GAME_TITLE := "Stratokestrel"
const ACCENT := Color(1.000, 0.620, 0.170)
const ACCENT2 := Color(0.440, 0.830, 1.000)
const SKY := Rect2(30, 96, 1220, 580)
const STAGES := {
    1: {"dur": 42.0, "rate": 1.5, "mix": ["diver", "diver", "weaver"], "boss": ""},
    2: {"dur": 48.0, "rate": 1.25, "mix": ["diver", "weaver", "gunner"], "boss": ""},
    3: {"dur": 55.0, "rate": 1.1, "mix": ["diver", "gunner", "weaver", "carrier"], "boss": "mini"},
    4: {"dur": 58.0, "rate": 0.95, "mix": ["weaver", "gunner", "diver", "carrier"], "boss": ""},
    5: {"dur": 62.0, "rate": 0.85, "mix": ["gunner", "carrier", "weaver", "diver", "diver"], "boss": ""},
    6: {"dur": 40.0, "rate": 1.0, "mix": ["diver", "gunner", "weaver"], "boss": "fortress"},
}

var plane := Vector2(190, 380)
var lives: int = 3
var weapon: int = 1
var enemies: Array = []
var shots: Array = []
var eshots: Array = []
var pods: Array = []
var clouds: Array = []
var fire_t: float = 0.0
var spawn_t: float = 1.0
var stage_t: float = 0.0
var hurt_t: float = 0.0
var boss: Dictionary = {}
var boss_out: bool = false
var stage_done: bool = false
var touch_id: int = -1
var touch_pos := Vector2.ZERO
var scroll: float = 0.0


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
    plane = Vector2(190, 380)
    lives = 3
    weapon = 1
    enemies = []
    shots = []
    eshots = []
    pods = []
    boss = {}
    boss_out = false
    stage_done = false
    stage_t = 0.0
    fire_t = 0.0
    spawn_t = 1.2
    clouds = []
    var rng := RandomNumberGenerator.new()
    rng.seed = 900 + level * 71
    for i in range(14):
        clouds.append({"pos": Vector2(rng.randf_range(0, 1280), rng.randf_range(120, 640)), "s": rng.randf_range(0.6, 1.6), "v": rng.randf_range(14, 40)})
    _c_banner("STAGE %d" % level, 1.5)
    _update_info()

func _update_info() -> void:
    var cfg: Dictionary = STAGES[level]
    _c_set_info("♥ %s   GUN LV %d   %.0fs" % ["♥".repeat(lives), weapon, maxf(0.0, float(cfg["dur"]) - stage_t)])
    _c_set_sub("Stage %d/%d — clear the skies" % [level, GAME_TOTAL])

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        if t.pressed and t.position.x < 700.0:
            touch_id = t.index
            touch_pos = t.position
        elif not t.pressed and t.index == touch_id:
            touch_id = -1
    if event is InputEventScreenDrag:
        var dr := event as InputEventScreenDrag
        if dr.index == touch_id:
            touch_pos = dr.position

func _move_target() -> Vector2:
    var v := _c_keys()
    if v != Vector2.ZERO:
        return v.normalized() * 330.0
    if touch_id >= 0:
        var d := touch_pos - plane
        if d.length() > 10.0:
            return d.normalized() * minf(330.0, d.length() * 3.2)
    elif Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        var d2 := get_global_mouse_position() - plane
        if d2.length() > 10.0:
            return d2.normalized() * minf(330.0, d2.length() * 3.2)
    return Vector2.ZERO

func _spawn_enemy(kind: String, y: float = -1.0) -> void:
    if y < 0.0:
        y = randf_range(140.0, 620.0)
    var base := {"kind": kind, "pos": Vector2(1300, y), "t": 0.0, "flash": 0.0, "fire_t": randf_range(1.0, 2.4)}
    match kind:
        "diver":
            base.merge({"hp": 20.0, "r": 16.0, "speed": 150.0, "score": 100, "color": Color(0.95, 0.4, 0.3)})
        "weaver":
            base.merge({"hp": 30.0, "r": 16.0, "speed": 120.0, "score": 150, "color": Color(0.6, 0.85, 1.0)})
        "gunner":
            base.merge({"hp": 45.0, "r": 18.0, "speed": 95.0, "score": 200, "color": Color(1.0, 0.65, 0.25)})
        "carrier":
            base.merge({"hp": 110.0, "r": 26.0, "speed": 62.0, "score": 350, "color": Color(0.7, 0.45, 0.95)})
    enemies.append(base)

func _spawn_boss(kind: String) -> void:
    boss_out = true
    if kind == "mini":
        boss = {"kind": "boss", "pos": Vector2(1130, 360), "hp": 620.0, "maxhp": 620.0, "r": 52.0, "t": 0.0, "fire_t": 1.2, "flash": 0.0, "score": 1500, "color": Color(0.85, 0.3, 0.5)}
    else:
        boss = {"kind": "boss", "pos": Vector2(1100, 360), "hp": 1500.0, "maxhp": 1500.0, "r": 95.0, "t": 0.0, "fire_t": 1.0, "flash": 0.0, "score": 4000, "color": Color(0.55, 0.2, 0.65)}
    enemies.append(boss)
    _c_banner("⚠ SKY FORTRESS" if kind == "fortress" else "⚠ ACE INTERCEPTOR", 1.8)
    SoundManager.play("alarm")

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    stage_t += delta
    scroll += delta * 46.0
    var cfg: Dictionary = STAGES[level]
    # clouds drift
    for c in clouds:
        var cp: Vector2 = c["pos"]
        cp.x -= float(c["v"]) * delta
        if cp.x < -80.0:
            cp.x = 1330.0
            cp.y = randf_range(120, 640)
        c["pos"] = cp
    # plane
    plane += _move_target() * delta
    plane.x = clampf(plane.x, 50.0, 760.0)
    plane.y = clampf(plane.y, SKY.position.y + 20.0, SKY.end.y - 20.0)
    if hurt_t > 0.0:
        hurt_t -= delta
    # stage flow
    if not stage_done:
        if stage_t >= float(cfg["dur"]):
            if str(cfg["boss"]) != "" and not boss_out:
                _spawn_boss(str(cfg["boss"]))
                stage_done = true
            elif str(cfg["boss"]) == "":
                stage_done = true
        else:
            spawn_t -= delta
            if spawn_t <= 0.0:
                spawn_t = float(cfg["rate"]) * randf_range(0.8, 1.25)
                var mix: Array = cfg["mix"]
                _spawn_enemy(str(mix[randi() % mix.size()]))
    if stage_done and enemies.is_empty() and not finished:
        _c_win("Stage %d skies are clear, Kestrel." % level, "")
        queue_redraw()
        return
    # auto-fire
    fire_t -= delta
    if fire_t <= 0.0:
        fire_t = 0.16
        var dirs := [Vector2(1, 0)]
        if weapon >= 2:
            dirs = [Vector2(1, -0.14), Vector2(1, 0.14)]
        if weapon >= 3:
            dirs = [Vector2(1, -0.22), Vector2(1, 0), Vector2(1, 0.22)]
        for d in dirs:
            shots.append({"pos": plane + Vector2(26, 0), "vel": d.normalized() * 720.0, "life": 1.6})
        SoundManager.play("shoot", randf_range(0.95, 1.05))
        spawn_particle(plane + Vector2(28, 0), Vector2(40, 0), 0.08, Color(1, 0.9, 0.5), 3.5)
    # shots
    for i in range(shots.size() - 1, -1, -1):
        var s: Dictionary = shots[i]
        s["pos"] = (s["pos"] as Vector2) + (s["vel"] as Vector2) * delta
        s["life"] = float(s["life"]) - delta
        var dead := float(s["life"]) <= 0.0 or (s["pos"] as Vector2).x > 1290.0
        if not dead:
            for e in enemies:
                if (s["pos"] as Vector2).distance_to(e["pos"]) < float(e["r"]) + 5.0:
                    e["hp"] = float(e["hp"]) - 12.0
                    e["flash"] = 0.08
                    SoundManager.play("hit", 1.2)
                    dead = true
                    break
        if dead:
            shots.remove_at(i)
    # enemy shots
    for i in range(eshots.size() - 1, -1, -1):
        var s2: Dictionary = eshots[i]
        s2["pos"] = (s2["pos"] as Vector2) + (s2["vel"] as Vector2) * delta
        if (s2["pos"] as Vector2).x < -20.0 or (s2["pos"] as Vector2).y < 80.0 or (s2["pos"] as Vector2).y > 700.0:
            eshots.remove_at(i)
            continue
        if hurt_t <= 0.0 and (s2["pos"] as Vector2).distance_to(plane) < 20.0:
            eshots.remove_at(i)
            _hurt_plane("Shot down by flak fire.")
            if finished:
                queue_redraw()
                return
    # enemies move/fire/die
    for i in range(enemies.size() - 1, -1, -1):
        var e: Dictionary = enemies[i]
        var ep: Vector2 = e["pos"]
        e["t"] = float(e["t"]) + delta
        if float(e["flash"]) > 0.0:
            e["flash"] = float(e["flash"]) - delta
        match str(e["kind"]):
            "diver":
                ep.x -= float(e["speed"]) * delta
                ep.y += (plane.y - ep.y) * 0.35 * delta
            "weaver":
                ep.x -= float(e["speed"]) * delta
                ep.y += sin(float(e["t"]) * 3.2) * 130.0 * delta
            "gunner", "carrier":
                ep.x -= float(e["speed"]) * delta
                if ep.x < 1010.0:
                    ep.x = 1010.0
                    ep.y += sin(float(e["t"]) * 1.3) * 36.0 * delta
                e["fire_t"] = float(e["fire_t"]) - delta
                if float(e["fire_t"]) <= 0.0 and ep.x < 1200.0:
                    e["fire_t"] = randf_range(1.5, 2.6)
                    var dir := (plane - ep).normalized()
                    eshots.append({"pos": ep + Vector2(-20, 0), "vel": dir * 300.0})
                    SoundManager.play("shoot", 0.7)
            "boss":
                ep.x = move_toward(ep.x, 1060.0 if float(e["maxhp"]) > 1000.0 else 1100.0, 26.0 * delta)
                ep.y = 360.0 + sin(float(e["t"]) * 0.7) * 130.0
                e["fire_t"] = float(e["fire_t"]) - delta
                if float(e["fire_t"]) <= 0.0:
                    e["fire_t"] = 1.05 if float(e["maxhp"]) > 1000.0 else 1.5
                    for k in range(3):
                        var dir2 := (plane - ep).normalized().rotated(-0.16 + 0.16 * k)
                        eshots.append({"pos": ep + Vector2(-60, 0), "vel": dir2 * 320.0})
                    SoundManager.play("missile", 0.8)
        e["pos"] = ep
        if ep.x < -50.0:
            enemies.remove_at(i)
            continue
        if hurt_t <= 0.0 and ep.distance_to(plane) < float(e["r"]) + 15.0 and str(e["kind"]) != "boss":
            enemies.remove_at(i)
            spawn_explosion(ep, Color(1, 0.55, 0.25), 16, 220.0)
            _hurt_plane("Mid-air collision.")
            if finished:
                queue_redraw()
                return
            continue
        if float(e["hp"]) <= 0.0:
            var was_boss := str(e["kind"]) == "boss"
            _c_add_score(int(e["score"]), ep)
            spawn_explosion(ep, e["color"], 30 if was_boss else 14, 260.0)
            SoundManager.play("explosion")
            if str(e["kind"]) == "carrier" or randf() < 0.10:
                pods.append({"pos": ep, "t": 0.0})
            enemies.remove_at(i)
            if was_boss:
                boss = {}
                boss_out = false
            _update_info()
    # pods
    for i in range(pods.size() - 1, -1, -1):
        var p: Dictionary = pods[i]
        var pp: Vector2 = p["pos"]
        pp.x -= 65.0 * delta
        p["pos"] = pp
        p["t"] = float(p["t"]) + delta
        if pp.distance_to(plane) < 30.0:
            pods.remove_at(i)
            weapon = mini(3, weapon + 1)
            SoundManager.play("pickup")
            add_floater(plane, "GUN LV %d" % weapon, ACCENT2)
            _update_info()
        elif pp.x < -30.0:
            pods.remove_at(i)
    queue_redraw()

func _hurt_plane(msg: String) -> void:
    lives -= 1
    hurt_t = 1.6
    weapon = maxi(1, weapon - 1)
    SoundManager.play("hurt")
    spawn_explosion(plane, Color(1, 0.6, 0.3), 14, 200.0)
    _c_flash(0.7)
    _c_shake(8.0)
    _update_info()
    if lives <= 0:
        _c_lose(msg)

func smoke_exercise() -> Dictionary:
    _spawn_enemy("diver", plane.y)
    enemies[enemies.size() - 1]["pos"] = plane + Vector2(120, 0)
    enemies[enemies.size() - 1]["hp"] = 10.0
    for i in range(20):
        _process(0.1)
    return {"ok": score > 0, "enemies": enemies.size(), "stage_t": snappedf(stage_t, 0.1)}

func _draw() -> void:
    # sky gradient + sun
    for i in range(8):
        var t := float(i) / 8.0
        draw_rect(Rect2(0, t * VH, VW, VH / 8.0 + 2.0), Color(0.10, 0.23, 0.45).lerp(Color(0.55, 0.35, 0.35), t))
    draw_circle(Vector2(1130, 130), 34.0, Color(1, 0.75, 0.45, 0.85))
    # parallax clouds
    for c in clouds:
        var cp: Vector2 = c["pos"]
        var s := float(c["s"])
        draw_circle(cp, 22.0 * s, Color(1, 1, 1, 0.16))
        draw_circle(cp + Vector2(24 * s, 4 * s), 16.0 * s, Color(1, 1, 1, 0.13))
        draw_circle(cp + Vector2(-24 * s, 5 * s), 15.0 * s, Color(1, 1, 1, 0.12))
    # sea below
    draw_rect(Rect2(0, 690, VW, 30), Color(0.08, 0.25, 0.45))
    for i in range(10):
        var wx := fmod(float(i * 160) - scroll, 1320.0)
        draw_line(Vector2(wx, 700), Vector2(wx + 50, 700), Color(0.6, 0.85, 1, 0.4), 2.0)
    # pods
    for p in pods:
        var pp: Vector2 = p["pos"]
        draw_circle(pp, 13.0, ACCENT2)
        draw_circle(pp, 13.0, Color.WHITE, false, 2.0)
        draw_string(ThemeDB.fallback_font, pp + Vector2(0, 6), "W", HORIZONTAL_ALIGNMENT_CENTER, -1, 15, Color(0, 0, 0, 0.8))
    # enemy shots
    for s in eshots:
        draw_circle(s["pos"], 5.0, Color(1, 0.45, 0.3))
    # shots
    for s in shots:
        draw_line((s["pos"] as Vector2) - Vector2(12, 0), s["pos"], Color(1, 0.9, 0.45), 3.5)
    # enemies
    for e in enemies:
        var ep: Vector2 = e["pos"]
        var col: Color = e["color"]
        if float(e["flash"]) > 0.0:
            col = Color.WHITE
        if str(e["kind"]) == "boss":
            var r := float(e["r"])
            draw_rect(Rect2(ep - Vector2(r, r * 0.62), Vector2(r * 2, r * 1.24)), col)
            draw_rect(Rect2(ep - Vector2(r, r * 0.62), Vector2(r * 2, r * 1.24)), col.darkened(0.5), false, 3.0)
            for k in range(4):
                draw_circle(ep + Vector2(-r + 26 + k * (r * 2 - 52) / 3.0, 0), 11.0, Color(0.2, 0.1, 0.25))
            draw_circle(ep + Vector2(-r - 8, 0), 13.0, Color(1, 0.7, 0.3))
            var frac := clampf(float(e["hp"]) / float(e["maxhp"]), 0.0, 1.0)
            draw_rect(Rect2(ep.x - r, ep.y - r - 26, r * 2, 8), Color(0, 0, 0, 0.6))
            draw_rect(Rect2(ep.x - r, ep.y - r - 26, r * 2 * frac, 8), Color(0.95, 0.3, 0.35))
        else:
            draw_colored_polygon(PackedVector2Array([ep + Vector2(-20, 0), ep + Vector2(6, -11), ep + Vector2(20, -4), ep + Vector2(20, 4), ep + Vector2(6, 11)]), col)
            draw_circle(ep + Vector2(4, 0), 4.0, Color(0.1, 0.15, 0.25))
            draw_line(ep + Vector2(-16, -8), ep + Vector2(-24, -16), col.darkened(0.3), 3.0)
            draw_line(ep + Vector2(-16, 8), ep + Vector2(-24, 16), col.darkened(0.3), 3.0)
    # plane (kestrel)
    var blink := hurt_t > 0.0 and int(elapsed * 14.0) % 2 == 0
    if not blink:
        draw_colored_polygon(PackedVector2Array([plane + Vector2(30, 0), plane + Vector2(4, -8), plane + Vector2(-14, -20), plane + Vector2(-8, -4), plane + Vector2(-22, -10), plane + Vector2(-20, 0), plane + Vector2(-22, 10), plane + Vector2(-8, 4), plane + Vector2(-14, 20), plane + Vector2(4, 8)]), Color(0.92, 0.94, 0.97))
        draw_colored_polygon(PackedVector2Array([plane + Vector2(30, 0), plane + Vector2(4, -8), plane + Vector2(4, 8)]), ACCENT)
        draw_circle(plane + Vector2(10, -2), 4.0, Color(0.2, 0.5, 0.85))
        draw_circle(plane + Vector2(-24, 0), 3.5, Color(1, 0.6, 0.2, 0.9))
    _c_draw_fx()

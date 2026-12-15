extends Node2D
## Noctivore — auto-attack arena survival. Move only; weapons auto-fire.
## XP gems, level-up choices, survive the moon timer, kill the boss.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 3
const GAME_TITLE := "Noctivore"
const ACCENT := Color(1.000, 0.200, 0.330)
const ACCENT2 := Color(1.000, 0.910, 0.840)
const ARENA := Rect2(50, 105, 1180, 575)
const ARENAS := {
    1: {"duration": 90.0, "boss_hp": 700.0, "spawn": 1.15, "tint": Color(0.10, 0.05, 0.09)},
    2: {"duration": 120.0, "boss_hp": 1100.0, "spawn": 0.95, "tint": Color(0.05, 0.09, 0.05)},
    3: {"duration": 150.0, "boss_hp": 1600.0, "spawn": 0.8, "tint": Color(0.09, 0.05, 0.03)},
}

var player := Vector2(640, 390)
var hp: float = 100.0
var max_hp: float = 100.0
var speed: float = 250.0
var enemies: Array = []
var gems: Array = []
var shots: Array = []
var spawn_t: float = 0.0
var fire_t: float = 0.0
var fire_rate: float = 2.2
var damage: float = 26.0
var projectiles: int = 1
var magnet: float = 90.0
var xp: int = 0
var plevel: int = 1
var xp_next: int = 5
var time_left: float = 90.0
var boss: Dictionary = {}
var boss_out: bool = false
var choosing: bool = false
var choice_buttons: Array = []
var hurt_t: float = 0.0
var kills: int = 0
var touch_id: int = -1
var touch_pos := Vector2.ZERO
var touch_origin := Vector2.ZERO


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
    var cfg: Dictionary = ARENAS[level]
    time_left = float(cfg["duration"])
    player = Vector2(640, 390)
    hp = 100.0
    max_hp = 100.0
    speed = 250.0
    fire_rate = 2.2
    damage = 26.0
    projectiles = 1
    magnet = 90.0
    xp = 0
    plevel = 1
    xp_next = 5
    kills = 0
    enemies = []
    gems = []
    shots = []
    boss = {}
    boss_out = false
    choosing = false
    _c_banner("SURVIVE THE NIGHT", 1.8)
    _update_info()

func _update_info() -> void:
    var t := "BOSS!" if boss_out else "☾ %02d:%02d" % [int(time_left) / 60, int(time_left) % 60]
    _c_set_info("%s   HP %d   LV %d" % [t, int(maxf(hp, 0.0)), plevel])
    _c_set_sub("Kills %d • XP %d/%d" % [kills, xp, xp_next])

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        if choosing and t.pressed:
            _tap_choice(get_canvas_transform().affine_inverse() * t.position)
        if t.pressed and t.position.x < 700.0 and not choosing:
            touch_id = t.index
            touch_origin = t.position
            touch_pos = t.position
        elif not t.pressed and t.index == touch_id:
            touch_id = -1
    if event is InputEventScreenDrag:
        var dr := event as InputEventScreenDrag
        if dr.index == touch_id:
            touch_pos = dr.position
    if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and choosing:
        _tap_choice(get_global_mouse_position())

func _tap_choice(p: Vector2) -> void:
    for b in choice_buttons:
        if (b["rect"] as Rect2).has_point(p):
            _apply_choice(str(b["id"]))
            return

func _apply_choice(id: String) -> void:
    match id:
        "dmg":
            damage *= 1.3
        "rate":
            fire_rate *= 1.25
        "speed":
            speed *= 1.12
        "hp":
            max_hp += 25.0
            hp = minf(max_hp, hp + 40.0)
        "magnet":
            magnet *= 1.5
        "multi":
            projectiles += 1
    choosing = false
    choice_buttons = []
    SoundManager.play("levelup")
    _update_info()
    queue_redraw()

func _open_choices() -> void:
    choosing = true
    var all := [
        {"id": "dmg", "label": "🦷 DAMAGE +30%"},
        {"id": "rate", "label": "⚡ FIRE RATE +25%"},
        {"id": "speed", "label": "🐾 SPEED +12%"},
        {"id": "hp", "label": "❤ MAX HP +25, HEAL 40"},
        {"id": "magnet", "label": "🧲 MAGNET +50%"},
        {"id": "multi", "label": "✦ +1 PROJECTILE"},
    ]
    all.shuffle()
    choice_buttons = []
    for i in range(3):
        var c: Dictionary = all[i]
        c["rect"] = Rect2(340 + i * 210, 300, 196, 110)
        choice_buttons.append(c)
    SoundManager.play("levelup", 0.8)

func _move_dir() -> Vector2:
    var v := _c_keys()
    if v != Vector2.ZERO:
        return v.normalized()
    if touch_id >= 0:
        var d := touch_pos - touch_origin
        if d.length() > 12.0:
            return d.normalized() * minf(1.0, d.length() / 60.0)
    return Vector2.ZERO

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished or choosing:
        queue_redraw()
        return
    elapsed += delta
    var cfg: Dictionary = ARENAS[level]
    if not boss_out:
        time_left -= delta
        if time_left <= 0.0:
            boss_out = true
            boss = {"pos": Vector2(640, 170), "hp": float(cfg["boss_hp"]), "maxhp": float(cfg["boss_hp"]), "r": 44.0, "boss": true, "flash": 0.0}
            enemies.append(boss)
            _c_banner("THE NOCTIVORE RISES", 2.0)
            SoundManager.play("alarm")
    # player
    var mv := _move_dir()
    player += mv * speed * delta
    player.x = clampf(player.x, ARENA.position.x + 16.0, ARENA.end.x - 16.0)
    player.y = clampf(player.y, ARENA.position.y + 16.0, ARENA.end.y - 16.0)
    if hurt_t > 0.0:
        hurt_t -= delta
    # spawns
    spawn_t -= delta
    var spawn_rate := float(cfg["spawn"]) * clampf(1.0 - elapsed / 420.0, 0.45, 1.0)
    if spawn_t <= 0.0 and not (boss_out and enemies.size() > 14):
        spawn_t = spawn_rate
        var side := randi() % 4
        var p := Vector2.ZERO
        match side:
            0: p = Vector2(randf_range(ARENA.position.x, ARENA.end.x), ARENA.position.y + 8)
            1: p = Vector2(randf_range(ARENA.position.x, ARENA.end.x), ARENA.end.y - 8)
            2: p = Vector2(ARENA.position.x + 8, randf_range(ARENA.position.y, ARENA.end.y))
            3: p = Vector2(ARENA.end.x - 8, randf_range(ARENA.position.y, ARENA.end.y))
        var tough := elapsed > 60.0 and randf() < 0.3
        enemies.append({"pos": p, "hp": 88.0 if tough else 34.0, "maxhp": 88.0 if tough else 34.0, "r": 21.0 if tough else 15.0, "speed": randf_range(66.0, 96.0), "flash": 0.0, "boss": false})
    # auto-fire at nearest
    fire_t -= delta
    if fire_t <= 0.0 and enemies.size() > 0:
        fire_t = 1.0 / fire_rate
        var sorted := enemies.duplicate()
        sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["pos"] as Vector2).distance_squared_to(player) < (b["pos"] as Vector2).distance_squared_to(player))
        for i in range(mini(projectiles, sorted.size())):
            var tgt: Dictionary = sorted[i]
            var dir := ((tgt["pos"] as Vector2) - player).normalized()
            shots.append({"pos": player, "vel": dir * 560.0, "life": 0.9})
        SoundManager.play("slash", randf_range(0.9, 1.1))
    # shots
    for i in range(shots.size() - 1, -1, -1):
        var s: Dictionary = shots[i]
        s["pos"] = (s["pos"] as Vector2) + (s["vel"] as Vector2) * delta
        s["life"] = float(s["life"]) - delta
        var hit := false
        for e in enemies:
            if (s["pos"] as Vector2).distance_to(e["pos"]) < float(e["r"]) + 6.0:
                e["hp"] = float(e["hp"]) - damage
                e["flash"] = 0.09
                SoundManager.play("bite", 1.2)
                spawn_particle(s["pos"], Vector2(randf_range(-50, 50), randf_range(-50, 50)), 0.2, ACCENT, 2.5)
                hit = true
                break
        if hit or float(s["life"]) <= 0.0:
            shots.remove_at(i)
    # enemies chase + touch damage + deaths
    for i in range(enemies.size() - 1, -1, -1):
        var e: Dictionary = enemies[i]
        var ep: Vector2 = e["pos"]
        var dir := (player - ep).normalized()
        var spd := 46.0 if bool(e["boss"]) else float(e.get("speed", 80.0))
        ep += dir * spd * delta
        e["pos"] = ep
        if float(e["flash"]) > 0.0:
            e["flash"] = float(e["flash"]) - delta
        if ep.distance_to(player) < float(e["r"]) + 15.0 and hurt_t <= 0.0:
            hp -= 14.0 if bool(e["boss"]) else 9.0
            hurt_t = 0.55
            SoundManager.play("hurt")
            _c_flash(0.65)
            _c_shake(5.0)
            _update_info()
            if hp <= 0.0:
                _c_lose("The night claimed another hunter on arena %d." % level)
                queue_redraw()
                return
        if float(e["hp"]) <= 0.0:
            var was_boss := bool(e["boss"])
            spawn_explosion(ep, ACCENT if not was_boss else ACCENT2, 20 if was_boss else 10, 200.0)
            SoundManager.play("explosion", 0.9)
            enemies.remove_at(i)
            kills += 1
            _c_add_score(300 if was_boss else 40, ep)
            var drops := 5 if was_boss else 1
            for k in range(drops):
                gems.append({"pos": ep + Vector2(randf_range(-16, 16), randf_range(-16, 16))})
            if was_boss:
                _c_win("The Noctivore is slain. Dawn breaks over arena %d." % level, "Kills %d" % kills)
                queue_redraw()
                return
    # gems magnet + collect
    for i in range(gems.size() - 1, -1, -1):
        var g: Dictionary = gems[i]
        var gp: Vector2 = g["pos"]
        var d := gp.distance_to(player)
        if d < magnet:
            gp = gp.move_toward(player, (240.0 if d < magnet * 0.5 else 90.0) * delta)
            g["pos"] = gp
        if d < 24.0:
            gems.remove_at(i)
            xp += 1
            SoundManager.play("xp", randf_range(0.95, 1.15))
            if xp >= xp_next:
                xp -= xp_next
                plevel += 1
                xp_next = int(float(xp_next) * 1.55) + 2
                _open_choices()
            _update_info()
    if int(elapsed * 2.0) != int((elapsed - delta) * 2.0) and not boss_out:
        _update_info()
    queue_redraw()

func smoke_exercise() -> Dictionary:
    # spawn a beast beside the player, let auto-fire kill it, eat the gem
    enemies.append({"pos": player + Vector2(70, 0), "hp": 10.0, "maxhp": 10.0, "r": 15.0, "speed": 0.0, "flash": 0.0, "boss": false})
    for i in range(30):
        _process(0.1)
        if choosing:
            _apply_choice("dmg")
    if gems.size() > 0:
        player = gems[0]["pos"]
        _process(0.1)
    return {"ok": kills >= 1, "kills": kills, "xp": xp, "enemies": enemies.size()}

func _draw() -> void:
    var cfg: Dictionary = ARENAS[level]
    draw_rect(Rect2(0, 0, VW, VH), cfg["tint"])
    draw_rect(ARENA, (cfg["tint"] as Color).lightened(0.25))
    draw_rect(ARENA, ACCENT, false, 2.0)
    # moon
    draw_circle(Vector2(1140, 60), 26.0, Color(0.95, 0.9, 0.75))
    draw_circle(Vector2(1128, 52), 22.0, (cfg["tint"] as Color))
    # grass tufts / bones deco
    for i in range(16):
        var gx := ARENA.position.x + float((i * 211) % 1130)
        var gy := ARENA.position.y + float((i * 137) % 520)
        draw_line(Vector2(gx, gy), Vector2(gx + 4, gy - 9), Color(0.4, 0.55, 0.35, 0.5), 2.0)
        draw_line(Vector2(gx + 7, gy), Vector2(gx + 7, gy - 7), Color(0.4, 0.55, 0.35, 0.5), 2.0)
    # gems
    for g in gems:
        var gp: Vector2 = g["pos"]
        draw_colored_polygon(PackedVector2Array([gp + Vector2(0, -7), gp + Vector2(6, 0), gp + Vector2(0, 7), gp + Vector2(-6, 0)]), Color(0.45, 0.95, 1.0))
    # shots
    for s in shots:
        draw_circle(s["pos"], 4.5, Color(1, 0.85, 0.4))
    # enemies
    for e in enemies:
        var ep: Vector2 = e["pos"]
        var r := float(e["r"])
        var col := Color(0.55, 0.2, 0.3) if not bool(e["boss"]) else Color(0.75, 0.1, 0.2)
        if float(e["flash"]) > 0.0:
            col = Color.WHITE
        draw_circle(ep, r, col)
        draw_circle(ep, r, col.darkened(0.5), false, 2.0)
        # ears/fangs
        draw_colored_polygon(PackedVector2Array([ep + Vector2(-r * 0.6, -r * 0.7), ep + Vector2(-r * 0.25, -r * 0.7), ep + Vector2(-r * 0.45, -r * 1.15)]), col)
        draw_colored_polygon(PackedVector2Array([ep + Vector2(r * 0.6, -r * 0.7), ep + Vector2(r * 0.25, -r * 0.7), ep + Vector2(r * 0.45, -r * 1.15)]), col)
        draw_circle(ep + Vector2(-r * 0.32, -r * 0.1), 3.0, Color(1, 0.9, 0.3))
        draw_circle(ep + Vector2(r * 0.32, -r * 0.1), 3.0, Color(1, 0.9, 0.3))
        if bool(e["boss"]) or float(e["hp"]) < float(e["maxhp"]):
            var frac := clampf(float(e["hp"]) / float(e["maxhp"]), 0.0, 1.0)
            draw_rect(Rect2(ep.x - r, ep.y - r - 12, r * 2, 5), Color(0, 0, 0, 0.6))
            draw_rect(Rect2(ep.x - r, ep.y - r - 12, r * 2 * frac, 5), Color(0.95, 0.3, 0.35))
    # player hunter
    var pcol := Color(0.92, 0.9, 0.85) if hurt_t <= 0.0 or int(elapsed * 12.0) % 2 == 0 else Color(1, 0.45, 0.4)
    draw_circle(player, 15.0, pcol)
    draw_circle(player, 15.0, ACCENT, false, 2.5)
    draw_circle(player + Vector2(0, -3), 6.5, Color(0.85, 0.65, 0.45))
    # hp bar
    var hr := Rect2(18, VH - 34, 240, 13)
    draw_rect(hr, Color(0, 0, 0, 0.55))
    draw_rect(Rect2(hr.position, Vector2(hr.size.x * clampf(hp / max_hp, 0.0, 1.0), hr.size.y)), Color(0.4, 0.95, 0.45))
    draw_string(ThemeDB.fallback_font, hr.position + Vector2(0, -5), "HP", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.6))
    # xp bar
    var xr := Rect2(1030, VH - 34, 230, 10)
    draw_rect(xr, Color(0, 0, 0, 0.55))
    draw_rect(Rect2(xr.position, Vector2(xr.size.x * clampf(float(xp) / float(xp_next), 0.0, 1.0), xr.size.y)), Color(0.45, 0.9, 1.0))
    # level-up choices
    if choosing:
        draw_rect(Rect2(0, 0, VW, VH), Color(0, 0, 0, 0.55))
        draw_string(ThemeDB.fallback_font, Vector2(640, 250), "LEVEL UP — CHOOSE", HORIZONTAL_ALIGNMENT_CENTER, -1, 34, Color(1, 0.9, 0.4))
        for b in choice_buttons:
            var r: Rect2 = b["rect"]
            draw_rect(r, Color(0.12, 0.14, 0.22, 0.97))
            draw_rect(r, ACCENT2, false, 2.5)
            draw_string(ThemeDB.fallback_font, r.position + Vector2(r.size.x / 2, 62), str(b["label"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 17, Color(0.95, 0.96, 1.0))
    _c_draw_fx()

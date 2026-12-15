extends Node2D
## Sentriarch — tower defense. 3 maps x 10 waves. Build pads beside a road,
## 3 turret types (gun/frost/mortar), upgrades, selling, leaks cost lives.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 3
const GAME_TITLE := "Sentriarch"
const ACCENT := Color(1.000, 0.690, 0.180)
const ACCENT2 := Color(0.340, 0.660, 1.000)
const TURRETS := {
    "gun": {"cost": 50, "range": 135.0, "rate": 0.42, "dmg": 12.0, "color": Color(1.0, 0.75, 0.3), "name": "GUN"},
    "frost": {"cost": 60, "range": 120.0, "rate": 0.70, "dmg": 4.0, "color": Color(0.45, 0.85, 1.0), "name": "FROST"},
    "mortar": {"cost": 90, "range": 165.0, "rate": 1.5, "dmg": 30.0, "color": Color(1.0, 0.45, 0.3), "name": "MORTAR"},
}
const PATHS := {
    1: [Vector2(-30, 300), Vector2(330, 300), Vector2(330, 520), Vector2(760, 520), Vector2(760, 240), Vector2(1310, 240)],
    2: [Vector2(-30, 160), Vector2(500, 160), Vector2(500, 580), Vector2(240, 580), Vector2(240, 360), Vector2(980, 360), Vector2(980, 620), Vector2(1310, 620)],
    3: [Vector2(-30, 640), Vector2(240, 640), Vector2(240, 150), Vector2(620, 150), Vector2(620, 470), Vector2(1020, 470), Vector2(1020, 180), Vector2(1310, 180)],
}
const PADS := {
    1: [Vector2(180, 220), Vector2(480, 380), Vector2(180, 440), Vector2(560, 590), Vector2(880, 420), Vector2(620, 160), Vector2(900, 160), Vector2(1050, 330), Vector2(480, 200), Vector2(1080, 560)],
    2: [Vector2(300, 260), Vector2(640, 260), Vector2(640, 480), Vector2(380, 470), Vector2(700, 620), Vector2(840, 260), Vector2(1120, 460), Vector2(1120, 640), Vector2(120, 260), Vector2(840, 470)],
    3: [Vector2(360, 300), Vector2(120, 300), Vector2(430, 620), Vector2(760, 300), Vector2(760, 600), Vector2(880, 620), Vector2(1140, 320), Vector2(420, 80), Vector2(880, 80), Vector2(1160, 560)],
}

var path: Array = []
var cumlen: Array = []
var total_len: float = 1.0
var turrets: Array = []
var enemies: Array = []
var shots: Array = []
var credits: int = 140
var lives: int = 20
var wave: int = 0
var wave_active: bool = false
var spawn_left: int = 0
var spawn_t: float = 0.0
var spawn_kind: String = "grunt"
var selected_pad: int = -1
var selected_turret: int = -1
var ui_buttons: Array = [] # {rect, action, label, enabled}
var kills: int = 0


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
    path = (PATHS[level] as Array).duplicate()
    cumlen = [0.0]
    total_len = 0.0
    for i in range(1, path.size()):
        total_len += (path[i] as Vector2).distance_to(path[i - 1])
        cumlen.append(total_len)
    turrets = []
    enemies = []
    shots = []
    credits = 130 + level * 20
    lives = 20
    wave = 0
    wave_active = false
    spawn_left = 0
    kills = 0
    selected_pad = -1
    selected_turret = -1
    _c_banner("MAP %d — BUILD YOUR LINE" % level, 1.8)
    _refresh_ui()

func _pos_at(dist: float) -> Vector2:
    if dist <= 0.0:
        return path[0]
    for i in range(1, cumlen.size()):
        if dist <= float(cumlen[i]):
            var seg := float(cumlen[i]) - float(cumlen[i - 1])
            var t := 0.0 if seg <= 0.0 else (dist - float(cumlen[i - 1])) / seg
            return (path[i - 1] as Vector2).lerp(path[i], t)
    return path[path.size() - 1]

func _wave_comp(w: int) -> Dictionary:
    # returns spawn plan: list of [kind, count, gap]
    var plan := []
    plan.append(["grunt", 4 + w * 2, 0.9])
    if w >= 2:
        plan.append(["runner", 2 + w, 0.55])
    if w >= 4:
        plan.append(["brute", w - 2, 1.6])
    if w >= 6:
        plan.append(["runner", 4 + w, 0.4])
    if w == 10:
        plan.append(["boss", 1, 1.0])
    return {"plan": plan}

func _enemy_stats(kind: String) -> Dictionary:
    var scale := 1.0 + float(wave - 1) * 0.16 + float(level - 1) * 0.35
    match kind:
        "runner":
            return {"hp": 22.0 * scale, "speed": 105.0, "r": 13.0, "reward": 7, "color": Color(1.0, 0.55, 0.65)}
        "brute":
            return {"hp": 130.0 * scale, "speed": 42.0, "r": 22.0, "reward": 18, "color": Color(0.6, 0.3, 0.85)}
        "boss":
            return {"hp": 1500.0 * (1.0 + float(level - 1) * 0.4), "speed": 30.0, "r": 30.0, "reward": 250, "color": Color(0.9, 0.15, 0.3)}
    return {"hp": 40.0 * scale, "speed": 62.0, "r": 16.0, "reward": 9, "color": Color(0.95, 0.4, 0.25)}

func _start_wave() -> void:
    if wave_active or finished:
        return
    wave += 1
    wave_active = true
    var plan: Array = _wave_comp(wave)["plan"]
    spawn_left = 0
    for entry in plan:
        spawn_left += int(entry[1])
    spawn_t = 0.5
    _c_banner("WAVE %d/10" % wave, 1.4)
    SoundManager.play("alarm", 0.8)
    _refresh_ui()

func _spawn_next() -> void:
    var plan: Array = _wave_comp(wave)["plan"]
    var idx := 0
    var remaining := spawn_left
    # pick kind by draining the plan in order
    var spawned_total := 0
    for entry in plan:
        spawned_total += int(entry[1])
    var nth := spawned_total - remaining
    var acc := 0
    var kind := "grunt"
    var gap := 0.9
    for entry in plan:
        acc += int(entry[1])
        if nth < acc:
            kind = str(entry[0])
            gap = float(entry[2])
            break
    var st := _enemy_stats(kind)
    enemies.append({"kind": kind, "dist": 0.0, "hp": float(st["hp"]), "maxhp": float(st["hp"]), "speed": float(st["speed"]), "r": float(st["r"]), "reward": int(st["reward"]), "color": st["color"], "slow_t": 0.0, "flash": 0.0})
    spawn_left -= 1
    spawn_t = gap

func _refresh_ui() -> void:
    ui_buttons = []
    _c_set_info("WAVE %d/10   ♥ %d   ⚙ %d cr" % [wave, lives, credits])
    if not wave_active and wave < 10 and not finished:
        _c_set_sub("Tap START WAVE when your line is ready")
    elif wave_active:
        _c_set_sub("Enemies left: %d" % (enemies.size() + spawn_left))
    # bottom bar buttons
    var bx := 30.0
    if not wave_active and not finished:
        ui_buttons.append({"rect": Rect2(bx, 656, 190, 48), "action": "start", "label": "▶ START WAVE", "enabled": true})
        bx += 202.0
    if selected_pad >= 0:
        var pp: Vector2 = PADS[level][selected_pad]
        var occupant := _turret_at(pp)
        if occupant == -1:
            for kind in ["gun", "frost", "mortar"]:
                var cost := int(TURRETS[kind]["cost"])
                ui_buttons.append({"rect": Rect2(bx, 656, 180, 48), "action": "build:" + kind, "label": "%s %dcr" % [TURRETS[kind]["name"], cost], "enabled": credits >= cost})
                bx += 192.0
        else:
            var t: Dictionary = turrets[occupant]
            var up_cost := int(float(TURRETS[str(t["kind"])]["cost"]) * 0.8) * int(t["lvl"])
            ui_buttons.append({"rect": Rect2(bx, 656, 200, 48), "action": "upgrade", "label": "⬆ UPGRADE %dcr" % up_cost, "enabled": credits >= up_cost and int(t["lvl"]) < 3})
            bx += 212.0
            ui_buttons.append({"rect": Rect2(bx, 656, 150, 48), "action": "sell", "label": "SELL", "enabled": true})
            bx += 162.0
    if selected_turret >= 0 and selected_pad < 0:
        pass

func _turret_at(p: Vector2) -> int:
    for i in range(turrets.size()):
        if (turrets[i]["pos"] as Vector2).distance_to(p) < 4.0:
            return i
    return -1

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    var pressed := false
    var mpos := Vector2.ZERO
    if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
        pressed = true
        mpos = get_global_mouse_position()
    elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
        pressed = true
        mpos = get_canvas_transform().affine_inverse() * (event as InputEventScreenTouch).position
    if not pressed or finished:
        return
    for b in ui_buttons:
        if (b["rect"] as Rect2).has_point(mpos) and bool(b["enabled"]):
            _do_action(str(b["action"]))
            return
    # pad selection
    var pads: Array = PADS[level]
    for i in range(pads.size()):
        if mpos.distance_to(pads[i]) < 30.0:
            selected_pad = i
            selected_turret = _turret_at(pads[i])
            SoundManager.play("ui")
            _refresh_ui()
            queue_redraw()
            return
    selected_pad = -1
    selected_turret = -1
    _refresh_ui()
    queue_redraw()

func _do_action(action: String) -> void:
    if action == "start":
        _start_wave()
        return
    if action.begins_with("build:"):
        var kind := action.trim_prefix("build:")
        var cost := int(TURRETS[kind]["cost"])
        if credits < cost or selected_pad < 0:
            return
        credits -= cost
        var pp: Vector2 = PADS[level][selected_pad]
        turrets.append({"kind": kind, "pos": pp, "lvl": 1, "cd": 0.0, "angle": -PI / 2.0})
        selected_turret = turrets.size() - 1
        SoundManager.play("build")
        spawn_explosion(pp, ACCENT, 8, 120.0)
    elif action == "upgrade" and selected_turret >= 0:
        var t: Dictionary = turrets[selected_turret]
        var cost := int(float(TURRETS[str(t["kind"])]["cost"]) * 0.8) * int(t["lvl"])
        if credits >= cost and int(t["lvl"]) < 3:
            credits -= cost
            t["lvl"] = int(t["lvl"]) + 1
            SoundManager.play("build", 1.2)
    elif action == "sell" and selected_turret >= 0:
        var t2: Dictionary = turrets[selected_turret]
        var refund := int(float(TURRETS[str(t2["kind"])]["cost"]) * 0.6) * int(t2["lvl"])
        credits += refund
        turrets.remove_at(selected_turret)
        selected_turret = -1
        SoundManager.play("coin")
    _refresh_ui()
    queue_redraw()

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    if wave_active and spawn_left > 0:
        spawn_t -= delta
        if spawn_t <= 0.0:
            _spawn_next()
    # enemies march
    for i in range(enemies.size() - 1, -1, -1):
        var e: Dictionary = enemies[i]
        var sp := float(e["speed"])
        if float(e["slow_t"]) > 0.0:
            e["slow_t"] = float(e["slow_t"]) - delta
            sp *= 0.45
        e["dist"] = float(e["dist"]) + sp * delta
        if float(e["flash"]) > 0.0:
            e["flash"] = float(e["flash"]) - delta
        if float(e["dist"]) >= total_len:
            enemies.remove_at(i)
            lives -= 1
            SoundManager.play("hurt", 0.9)
            _c_flash(0.5)
            _c_set_sub("⚠ LEAK! %d lives left" % lives)
            if lives <= 0:
                _c_lose("The road fell on wave %d of 10." % wave)
                queue_redraw()
                return
    # turrets fire
    for t in turrets:
        t["cd"] = float(t["cd"]) - delta
        var st: Dictionary = TURRETS[str(t["kind"])]
        var rng := float(st["range"]) * (1.0 + 0.12 * float(int(t["lvl"]) - 1))
        var target: Dictionary = {}
        var best := -1.0
        for e in enemies:
            var ep := _pos_at(float(e["dist"]))
            if (t["pos"] as Vector2).distance_to(ep) <= rng and float(e["dist"]) > best:
                best = float(e["dist"])
                target = e
        if not target.is_empty():
            t["angle"] = (t["pos"] as Vector2).angle_to_point(_pos_at(float(target["dist"])))
            if float(t["cd"]) <= 0.0:
                t["cd"] = float(st["rate"])
                var tp := _pos_at(float(target["dist"]))
                shots.append({"from": t["pos"], "to": tp, "kind": str(t["kind"]), "t": 0.0, "dur": 0.16, "target": target, "dmg": float(st["dmg"]) * (1.0 + 0.45 * float(int(t["lvl"]) - 1))})
                SoundManager.play("shoot", randf_range(0.9, 1.1))
    # shots resolve quickly
    for i in range(shots.size() - 1, -1, -1):
        var s: Dictionary = shots[i]
        s["t"] = float(s["t"]) + delta
        if float(s["t"]) >= float(s["dur"]):
            var tgt: Dictionary = s["target"]
            if enemies.has(tgt):
                _damage_enemy(tgt, float(s["dmg"]), str(s["kind"]), s["to"])
            shots.remove_at(i)
    # wave end
    if wave_active and spawn_left <= 0 and enemies.is_empty():
        wave_active = false
        credits += 25 + wave * 2
        SoundManager.play("coin")
        if wave >= 10:
            _c_win("All 10 waves broken. The throne road holds.")
        else:
            _c_banner("WAVE CLEARED  +%dcr" % (25 + wave * 2), 1.4)
        _refresh_ui()
    elif wave_active:
        _c_set_info("WAVE %d/10   ♥ %d   ⚙ %d cr" % [wave, lives, credits])
        _c_set_sub("Enemies left: %d" % (enemies.size() + spawn_left))
    queue_redraw()

func _damage_enemy(e: Dictionary, dmg: float, kind: String, at: Vector2) -> void:
    e["hp"] = float(e["hp"]) - dmg
    e["flash"] = 0.1
    if kind == "frost":
        e["slow_t"] = 1.4
        SoundManager.play("frost", 1.3)
    if kind == "mortar":
        spawn_explosion(at, Color(1, 0.55, 0.25), 12, 170.0)
        for other in enemies.duplicate():
            if other != e and _pos_at(float(other["dist"])).distance_to(at) < 52.0:
                other["hp"] = float(other["hp"]) - dmg * 0.5
                _maybe_kill(other)
    else:
        spawn_particle(at, Vector2(randf_range(-40, 40), randf_range(-40, 40)), 0.25, Color(1, 0.9, 0.6), 2.5)
    _maybe_kill(e)

func _maybe_kill(e: Dictionary) -> void:
    if float(e["hp"]) <= 0.0 and enemies.has(e):
        enemies.erase(e)
        kills += 1
        credits += int(e["reward"])
        _c_add_score(int(e["reward"]) * 10, _pos_at(float(e["dist"])))
        spawn_explosion(_pos_at(float(e["dist"])), e["color"], 12, 170.0)
        if str(e["kind"]) == "boss":
            SoundManager.play("explosion")
        _refresh_ui()

func smoke_exercise() -> Dictionary:
    # build a gun on pad 0, force-start wave 1, and fast-forward combat
    selected_pad = 0
    credits = 500
    _do_action("build:gun")
    _start_wave()
    for i in range(6):
        _spawn_next()
    var e0: Dictionary = enemies[0]
    _damage_enemy(e0, 99999.0, "gun", _pos_at(0.0))
    return {"ok": turrets.size() == 1 and kills >= 1 and score > 0, "kills": kills, "credits": credits}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.10, 0.13, 0.09))
    # road
    var pts := PackedVector2Array()
    for p in path:
        pts.append(p)
    draw_polyline(pts, Color(0.42, 0.36, 0.28), 46.0)
    draw_polyline(pts, Color(0.55, 0.48, 0.38), 38.0)
    draw_polyline(pts, Color(0.95, 0.9, 0.7, 0.35), 3.0)
    # throne at end + spawn gate
    var endp: Vector2 = path[path.size() - 1]
    draw_rect(Rect2(endp.x - 46, endp.y - 30, 40, 60), Color(0.85, 0.7, 0.3))
    draw_rect(Rect2(endp.x - 46, endp.y - 42, 40, 14), ACCENT)
    var startp: Vector2 = path[0]
    draw_rect(Rect2(startp.x + 6, startp.y - 30, 26, 60), Color(0.3, 0.1, 0.12))
    # build pads
    var pads: Array = PADS[level]
    for i in range(pads.size()):
        var pp: Vector2 = pads[i]
        var col := Color(1, 1, 1, 0.16)
        if i == selected_pad:
            col = Color(1, 0.9, 0.3, 0.5)
        draw_circle(pp, 26.0, col)
        draw_circle(pp, 26.0, Color(1, 1, 1, 0.4), false, 2.0)
        if i == selected_pad and selected_turret >= 0:
            var t: Dictionary = turrets[selected_turret]
            var st: Dictionary = TURRETS[str(t["kind"])]
            var rng := float(st["range"]) * (1.0 + 0.12 * float(int(t["lvl"]) - 1))
            var rc := Color(1, 1, 1, 0.07)
            draw_circle(pp, rng, rc)
            draw_circle(pp, rng, Color(1, 1, 1, 0.25), false, 1.5)
    # turrets
    for t in turrets:
        var tp: Vector2 = t["pos"]
        var st2: Dictionary = TURRETS[str(t["kind"])]
        draw_circle(tp, 19.0, Color(0.2, 0.22, 0.28))
        draw_circle(tp, 19.0, st2["color"], false, 3.0)
        var ang := float(t["angle"])
        draw_line(tp, tp + Vector2(cos(ang), sin(ang)) * 24.0, st2["color"], 6.0)
        draw_circle(tp, 8.0, st2["color"])
        for k in range(int(t["lvl"])):
            draw_circle(tp + Vector2(-10 + k * 10, 24), 3.0, Color(1, 0.9, 0.3))
    # enemies
    for e in enemies:
        var ep := _pos_at(float(e["dist"]))
        var col: Color = e["color"]
        if float(e["flash"]) > 0.0:
            col = Color.WHITE
        if float(e["slow_t"]) > 0.0:
            col = col.lerp(Color(0.5, 0.85, 1.0), 0.5)
        draw_circle(ep, float(e["r"]), col)
        draw_circle(ep, float(e["r"]), col.darkened(0.5), false, 2.0)
        draw_circle(ep + Vector2(-float(e["r"]) * 0.3, -float(e["r"]) * 0.3), 3.0, Color(0, 0, 0, 0.6))
        draw_circle(ep + Vector2(float(e["r"]) * 0.3, -float(e["r"]) * 0.3), 3.0, Color(0, 0, 0, 0.6))
        var frac := clampf(float(e["hp"]) / float(e["maxhp"]), 0.0, 1.0)
        var bw := float(e["r"]) * 2.0
        draw_rect(Rect2(ep.x - bw / 2.0, ep.y - float(e["r"]) - 12, bw, 5), Color(0, 0, 0, 0.6))
        draw_rect(Rect2(ep.x - bw / 2.0, ep.y - float(e["r"]) - 12, bw * frac, 5), Color(0.4, 0.95, 0.4))
    # shots (tracers)
    for s in shots:
        var sc: Color = ACCENT if str(s["kind"]) == "gun" else (Color(0.5, 0.85, 1) if str(s["kind"]) == "frost" else Color(1, 0.55, 0.25))
        draw_line(s["from"], s["to"], sc, 3.0)
        draw_circle(s["to"], 4.0, sc)
    # bottom UI bar
    draw_rect(Rect2(0, 648, VW, 72), Color(0.05, 0.06, 0.1, 0.92))
    for b in ui_buttons:
        var r: Rect2 = b["rect"]
        var en := bool(b["enabled"])
        draw_rect(r, Color(0.16, 0.2, 0.3) if en else Color(0.1, 0.11, 0.14))
        draw_rect(r, ACCENT if en else Color(0.4, 0.4, 0.45), false, 2.0)
        var lc := Color(0.95, 0.95, 1.0) if en else Color(0.5, 0.5, 0.55)
        draw_string(ThemeDB.fallback_font, r.position + Vector2(r.size.x / 2, 31), str(b["label"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 18, lc)
    _c_draw_fx()

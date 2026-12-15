extends Node2D
## Ricovex — one shot, many walls: bank energy through rotating mirrors into every crystal.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 12
const GAME_TITLE := "Ricovex"
const ACCENT := Color(0.600, 1.000, 0.850)
const ACCENT2 := Color(1.000, 0.700, 0.400)
const ROOM := Rect2(90.0, 96.0, 1100.0, 540.0)
const MAX_BOUNCES := 14

var shooter := Vector2(170.0, 560.0)
var targets: Array = []   # {pos, alive}
var mirrors: Array = []   # {c: Vector2 center, dir: Vector2 unit along segment, len, rotator: bool}
var shots_left := 3
var aiming := false
var aim_dir := Vector2.RIGHT
var proj_active := false
var proj := Vector2.ZERO
var proj_dir := Vector2.RIGHT
var bounces := 0
var proj_trail: Array = []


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
    aiming = false
    proj_active = false
    bounces = 0
    proj_trail = []
    shots_left = 2 + mini(3, level / 3)
    shooter = Vector2(170.0, 560.0 - float(level % 3) * 60.0)
    var rng := RandomNumberGenerator.new()
    rng.seed = 5200 + level * 61
    targets = []
    var nt := 2 + level / 2
    for i in range(nt):
        var p := Vector2(rng.randf_range(620.0, 1120.0), rng.randf_range(170.0, 580.0))
        targets.append({"pos": p, "alive": true})
    mirrors = []
    var nm := 1 + level / 3
    for i in range(nm):
        var c := Vector2(rng.randf_range(380.0, 900.0), rng.randf_range(200.0, 540.0))
        var d := Vector2(0.7071, -0.7071) if i % 2 == 0 else Vector2(0.7071, 0.7071)
        mirrors.append({"c": c, "dir": d, "len": 120.0, "rotator": level >= 6 and i == 0})
    _c_banner("ROOM %d" % level, 1.1)
    _upd()

func _upd() -> void:
    var left := 0
    for t in targets:
        if bool(t["alive"]):
            left += 1
    _c_set_info("CRYSTALS %d   •   SHOTS %d" % [left, shots_left])
    _c_set_sub("Drag to aim — the tracer shows your first bounce — release to fire")

func _seg_intersect(o: Vector2, d: Vector2, a: Vector2, b: Vector2) -> float:
    # returns t along ray (in px) or -1 — standard r×s form
    var s := b - a
    var rxs := d.x * s.y - d.y * s.x
    if absf(rxs) < 0.00001:
        return -1.0
    var qp := a - o
    var t := (qp.x * s.y - qp.y * s.x) / rxs
    var u := (qp.x * d.y - qp.y * d.x) / rxs
    if t > 1.0 and u >= 0.0 and u <= 1.0:
        return t
    return -1.0

func _ray_hit(o: Vector2, d: Vector2) -> Dictionary:
    var best := {"dist": 100000.0, "kind": "", "idx": -1}
    # walls
    var cs := [ROOM.position, Vector2(ROOM.position.x + ROOM.size.x, ROOM.position.y), Vector2(ROOM.position.x + ROOM.size.x, ROOM.position.y + ROOM.size.y), Vector2(ROOM.position.x, ROOM.position.y + ROOM.size.y)]
    for i in range(4):
        var a: Vector2 = cs[i]
        var b: Vector2 = cs[(i + 1) % 4]
        var t := _seg_intersect(o, d, a, b)
        if t > 0.0 and t < float(best["dist"]):
            best = {"dist": t, "kind": "wall", "idx": i}
    # mirrors
    for i in range(mirrors.size()):
        var m: Dictionary = mirrors[i]
        var half: Vector2 = (m["dir"] as Vector2) * (float(m["len"]) * 0.5)
        var t2 := _seg_intersect(o, d, (m["c"] as Vector2) - half, (m["c"] as Vector2) + half)
        if t2 > 0.0 and t2 < float(best["dist"]):
            best = {"dist": t2, "kind": "mirror", "idx": i}
    # targets (circle approx via centre distance along ray)
    for i in range(targets.size()):
        var tg: Dictionary = targets[i]
        if not bool(tg["alive"]):
            continue
        var to_c: Vector2 = (tg["pos"] as Vector2) - o
        var proj_len := to_c.dot(d)
        if proj_len <= 0.0:
            continue
        var closest := o + d * proj_len
        if closest.distance_to(tg["pos"]) < 23.0:
            var t3 := proj_len - sqrt(maxf(0.0, 529.0 - closest.distance_squared_to(tg["pos"])))
            if t3 > 0.0 and t3 < float(best["dist"]):
                best = {"dist": t3, "kind": "target", "idx": i}
    return best

func _reflect_wall(d: Vector2, idx: int) -> Vector2:
    if idx == 0 or idx == 2:
        return Vector2(d.x, -d.y)
    return Vector2(-d.x, d.y)

func _trace(o: Vector2, d: Vector2, max_pts: int) -> Array:
    var pts: Array = [o]
    var co := o
    var cd := d
    for i in range(max_pts):
        var hit := _ray_hit(co, cd)
        if hit["kind"] == "":
            pts.append(co + cd * 400.0)
            break
        var p := co + cd * float(hit["dist"])
        pts.append(p)
        if hit["kind"] == "target":
            break
        if hit["kind"] == "wall":
            cd = _reflect_wall(cd, int(hit["idx"]))
        else:
            var m: Dictionary = mirrors[int(hit["idx"])]
            var md: Vector2 = m["dir"]
            cd = (2.0 * cd.dot(md) * md - cd).normalized()
        co = p + cd * 1.5
    return pts

func _fire() -> void:
    if proj_active or shots_left <= 0 or finished:
        return
    shots_left -= 1
    proj = shooter
    proj_dir = aim_dir
    proj_active = true
    bounces = 0
    proj_trail = [shooter]
    SoundManager.play("shoot")
    _upd()

func _end_shot() -> void:
    proj_active = false
    var left := 0
    for t in targets:
        if bool(t["alive"]):
            left += 1
    if left == 0:
        _c_add_score(150 + shots_left * 60)
        _c_win("Every crystal shattered — shots to spare: %d." % shots_left)
    elif shots_left <= 0:
        _c_lose("Quiver empty — %d crystals still glow." % left)

func _step_projectile(delta: float) -> void:
    var remain := 950.0 * delta
    var guard := 0
    while remain > 0.0 and proj_active and guard < 8:
        guard += 1
        var hit := _ray_hit(proj, proj_dir)
        var hd := float(hit["dist"])
        if hd > remain:
            proj += proj_dir * remain
            remain = 0.0
            break
        proj += proj_dir * hd
        remain -= hd
        proj_trail.append(proj)
        if hit["kind"] == "target":
            var tg: Dictionary = targets[int(hit["idx"])]
            tg["alive"] = false
            _c_add_score(150, proj)
            SoundManager.play("target")
            spawn_explosion(proj, ACCENT, 14, 200.0)
            proj += proj_dir * 2.0
            continue
        if hit["kind"] == "wall":
            proj_dir = _reflect_wall(proj_dir, int(hit["idx"]))
            bounces += 1
            SoundManager.play("bounce", 1.0)
            spawn_particle(proj, Vector2.ZERO, 0.2, Color(0.7, 1.0, 0.9), 3.0)
        elif hit["kind"] == "mirror":
            var m: Dictionary = mirrors[int(hit["idx"])]
            var md: Vector2 = m["dir"]
            proj_dir = (2.0 * proj_dir.dot(md) * md - proj_dir).normalized()
            bounces += 1
            SoundManager.play("mirror")
            if bool(m["rotator"]):
                m["dir"] = md.rotated(PI * 0.25)
                add_floater(proj, "MIRROR TURNED", ACCENT2)
            proj += proj_dir * 2.0
        else:
            proj_active = false
            break
        proj += proj_dir * 1.5
        if bounces > MAX_BOUNCES:
            proj_active = false
            break
    if not proj_active:
        _end_shot()

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if finished or proj_active:
        return
    var pos := Vector2.ZERO
    var has_pos := false
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        pos = t.position
        has_pos = true
        if t.pressed:
            aiming = true
        else:
            if aiming:
                aiming = false
                _fire()
    if event is InputEventScreenDrag:
        pos = (event as InputEventScreenDrag).position
        has_pos = true
    if event is InputEventMouseButton:
        var m := event as InputEventMouseButton
        if m.button_index == MOUSE_BUTTON_LEFT:
            pos = m.position
            has_pos = true
            if m.pressed:
                aiming = true
            elif aiming:
                aiming = false
                _fire()
    if event is InputEventMouseMotion:
        pos = (event as InputEventMouseMotion).position
        has_pos = true
    if has_pos and pos.distance_to(shooter) > 24.0:
        aim_dir = (pos - shooter).normalized()

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    if proj_active:
        _step_projectile(delta)
    if proj_trail.size() > 26:
        proj_trail.pop_front()
    queue_redraw()

func smoke_exercise() -> Dictionary:
    var before := score
    mirrors = []
    targets = [{"pos": shooter + Vector2(320.0, 0.0), "alive": true}]
    aim_dir = Vector2.RIGHT
    _fire()
    for i in range(14):
        _process(0.06)
        if score > before:
            break
    return {"ok": score > before, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.03, 0.04, 0.08))
    draw_rect(ROOM, Color(0.05, 0.065, 0.11))
    draw_rect(ROOM, Color(0.6, 1.0, 0.85, 0.5), false, 3.0)
    # aim preview
    if aiming and not proj_active and not finished:
        var pts := _trace(shooter, aim_dir, 4)
        for i in range(1, pts.size()):
            draw_line(pts[i - 1], pts[i], Color(0.6, 1.0, 0.85, 0.4), 2.0)
            draw_circle(pts[i], 3.5, Color(0.6, 1.0, 0.85, 0.55))
    # mirrors
    for m in mirrors:
        var c: Vector2 = m["c"]
        var half: Vector2 = (m["dir"] as Vector2) * (float(m["len"]) * 0.5)
        var col := ACCENT2 if bool(m["rotator"]) else Color(0.75, 0.85, 1.0)
        draw_line(c - half, c + half, col, 7.0)
        draw_line(c - half, c + half, Color(1, 1, 1, 0.5), 2.0)
        draw_circle(c, 5.0, col)
        if bool(m["rotator"]):
            draw_arc(c, 16.0, elapsed * 1.5, elapsed * 1.5 + PI * 1.3, 16, ACCENT2, 2.0)
    # targets
    for t in targets:
        if not bool(t["alive"]):
            continue
        var p: Vector2 = t["pos"]
        var pts := PackedVector2Array([p + Vector2(0, -21), p + Vector2(15, 0), p + Vector2(0, 21), p + Vector2(-15, 0)])
        draw_colored_polygon(pts, ACCENT)
        draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(1, 1, 1, 0.7), 2.0, true)
        draw_circle(p, 4.0, Color(1, 1, 1, 0.9))
    # projectile trail + head
    if proj_trail.size() > 1:
        draw_polyline(PackedVector2Array(proj_trail), Color(0.6, 1.0, 0.85, 0.35), 3.0)
    if proj_active:
        draw_circle(proj, 7.0, Color(0.85, 1.0, 0.95))
        draw_circle(proj, 13.0, Color(0.6, 1.0, 0.85, 0.3))
    # shooter
    draw_circle(shooter, 19.0, Color(0.55, 0.65, 0.8))
    draw_circle(shooter, 11.0, ACCENT)
    draw_line(shooter, shooter + aim_dir * 30.0, Color(0.9, 0.95, 1.0), 5.0)
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "drag to aim • release to fire • gold mirrors turn 45° when struck (room 6+)", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

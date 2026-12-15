extends Node2D
## Sprintwraith — auto-runner: jump, double-jump, dash spectral through ghost walls.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 8
const GAME_TITLE := "Sprintwraith"
const ACCENT := Color(0.800, 0.850, 1.000)
const ACCENT2 := Color(0.650, 0.400, 1.000)
const GRAV := 2100.0

var px := 0.0            # world x of the wraith
var py := 470.0
var vy := 0.0
var on_ground := false
var jumps := 0
var lives := 3
var speed := 250.0
var level_len := 2800.0
var dashing := false
var dash_meter := 1.0
var plats: Array = []     # {x,y,w} tops
var spikes: Array = []    # {x,y}
var walls: Array = []     # {x,y,h} spectral walls standing on a platform
var wisps: Array = []     # {x,y,taken}
var start_py := 470.0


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
    lives = 3
    speed = 245.0 + float(level) * 16.0
    level_len = 2500.0 + float(level) * 320.0
    px = 0.0
    plats = []
    spikes = []
    walls = []
    wisps = []
    var rng := RandomNumberGenerator.new()
    rng.seed = 7000 + level * 131
    var x := -100.0
    var top := 520.0
    while x < level_len + 400.0:
        var w := rng.randf_range(340.0, 560.0)
        plats.append({"x": x, "y": top, "w": w})
        # wisps above this platform
        var nw := rng.randi_range(1, 3)
        for i in range(nw):
            wisps.append({"x": x + 60.0 + float(i) * 110.0 + rng.randf_range(-20.0, 20.0), "y": top - rng.randf_range(74.0, 120.0), "taken": false})
        if x > 300.0 and rng.randf() < 0.55:
            spikes.append({"x": x + w * rng.randf_range(0.35, 0.7), "y": top})
        if x > 500.0 and rng.randf() < 0.4:
            walls.append({"x": x + w * rng.randf_range(0.55, 0.8), "y": top, "h": rng.randf_range(120.0, 170.0)})
        x += w + rng.randf_range(90.0, 150.0)
        top = clampf(top + rng.randf_range(-110.0, 110.0), 330.0, 590.0)
    py = 470.0
    vy = 0.0
    dash_meter = 1.0
    _c_banner("RUN %d" % level, 1.1)
    _upd()

func _upd() -> void:
    _c_set_info("DIST %d%%   •   LIVES %d" % [int(clampf(px / level_len, 0.0, 1.0) * 100.0), lives])
    _c_set_sub("Tap / SPACE jump ×2 — hold SHIFT or the DASH pad to turn spectral")

func _plat_top_at(wx: float, feet_y: float) -> float:
    var best := -1.0
    for p in plats:
        var x0 := float(p["x"])
        var x1 := x0 + float(p["w"])
        if wx >= x0 - 6.0 and wx <= x1 + 6.0:
            var t := float(p["y"])
            if t >= feet_y - 4.0 and (best < 0.0 or t < best):
                best = t
    return best

func _jump() -> void:
    if finished:
        return
    if on_ground:
        vy = -880.0
        jumps = 1
        on_ground = false
        SoundManager.play("jump", 1.0)
    elif jumps < 2:
        vy = -800.0
        jumps = 2
        SoundManager.play("jump", 1.25)
        spawn_explosion(Vector2(300.0, py + 20.0), Color(0.75, 0.6, 1.0, 0.6), 6, 90.0)

func _die(why: String) -> void:
    lives -= 1
    SoundManager.play("hurt")
    _c_flash()
    if lives <= 0:
        _c_lose(why)
        return
    # respawn: back up to a safe platform start
    var back := px - 320.0
    var best: Dictionary = plats[0]
    for p in plats:
        if float(p["x"]) <= back and float(p["x"]) + float(p["w"]) >= back - 200.0:
            best = p
    px = float(best["x"]) + 30.0
    py = float(best["y"]) - 44.0
    vy = 0.0
    add_floater(Vector2(300, py - 60), "%d LIVES" % lives, Color(1, 0.7, 0.7))
    _upd()

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        if t.pressed:
            if t.position.x > VW - 300.0 and t.position.y > VH - 190.0:
                dashing = true
            else:
                _jump()
        else:
            dashing = false
    if event is InputEventMouseButton:
        var m := event as InputEventMouseButton
        if m.button_index == MOUSE_BUTTON_LEFT:
            if m.pressed:
                if m.position.x > VW - 300.0 and m.position.y > VH - 190.0:
                    dashing = true
                else:
                    _jump()
            else:
                dashing = false
        if m.button_index == MOUSE_BUTTON_RIGHT:
            dashing = m.pressed
    if event is InputEventKey:
        var k := event as InputEventKey
        if k.keycode == KEY_SPACE and k.pressed and not k.echo:
            _jump()
        if k.keycode == KEY_SHIFT:
            dashing = k.pressed

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    if dashing and dash_meter > 0.0:
        dash_meter = maxf(0.0, dash_meter - delta * 0.45)
    else:
        dash_meter = minf(1.0, dash_meter + delta * 0.3)
        if dash_meter <= 0.05:
            dashing = false
    var spectral := dashing and dash_meter > 0.0
    px += speed * delta
    vy += GRAV * delta
    var prev_feet := py + 22.0
    py += vy * delta
    on_ground = false
    if vy >= 0.0:
        var top := _plat_top_at(px, prev_feet)
        if top > 0.0 and py + 22.0 >= top and py + 22.0 <= top + 46.0:
            py = top - 22.0
            vy = 0.0
            on_ground = true
            jumps = 0
    if py > VH + 120.0:
        _die("The wraith fell into the dark.")
        queue_redraw()
        return
    # spikes
    for s in spikes:
        if absf(float(s["x"]) - px) < 26.0 and absf(float(s["y"]) - (py + 22.0)) < 26.0:
            _die("Spikes claimed the wraith.")
            queue_redraw()
            return
    # spectral walls
    for w in walls:
        var wx := float(w["x"])
        var wy := float(w["y"])
        var wh := float(w["h"])
        if absf(wx - px) < 20.0 and py + 22.0 > wy - wh and py - 22.0 < wy:
            if not spectral:
                _die("A spectral wall barred the way — dash through it.")
                queue_redraw()
                return
    # wisps
    for wsp in wisps:
        if not bool(wsp["taken"]) and Vector2(float(wsp["x"]), float(wsp["y"])).distance_to(Vector2(px, py)) < 46.0:
            wsp["taken"] = true
            _c_add_score(50, Vector2(300.0, py - 40.0))
            SoundManager.play("coin")
    if px >= level_len:
        _c_add_score(200 + lives * 50)
        _c_win("The gate is reached — run complete.")
        queue_redraw()
        return
    if int(px) % 400 < int(speed * delta) + 1:
        _upd()
    queue_redraw()

func smoke_exercise() -> Dictionary:
    var before := score
    for wsp in wisps:
        if not bool(wsp["taken"]):
            wsp["x"] = px + 4.0
            wsp["y"] = py
            break
    _jump()
    _process(0.05)
    _process(0.05)
    return {"ok": score > before, "px": int(px), "score": score}

func _sx(wx: float) -> float:
    return wx - px + 300.0

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.035, 0.03, 0.085))
    # moon + parallax rooftops silhouette
    draw_circle(Vector2(1080, 120), 44.0, Color(0.85, 0.88, 1.0, 0.75))
    for i in range(9):
        var bx := fmod(float(i) * 220.0 - px * 0.25, VW + 220.0) - 110.0
        draw_rect(Rect2(bx, 250.0 + float(i % 3) * 46.0, 130, 470), Color(0.05, 0.045, 0.11))
    # platforms
    for p in plats:
        var x0 := _sx(float(p["x"]))
        var x1 := _sx(float(p["x"]) + float(p["w"]))
        if x1 < -60.0 or x0 > VW + 60.0:
            continue
        draw_rect(Rect2(x0, float(p["y"]), x1 - x0, VH - float(p["y"]) + 40.0), Color(0.10, 0.085, 0.19))
        draw_rect(Rect2(x0, float(p["y"]), x1 - x0, 7), ACCENT2.darkened(0.15))
    # goal gate
    var gx := _sx(level_len)
    if gx > -80.0 and gx < VW + 80.0:
        draw_rect(Rect2(gx, 190, 12, 500), ACCENT)
        draw_arc(Vector2(gx + 6, 190), 30.0, 0, TAU, 24, ACCENT, 3.5)
    for s in spikes:
        var sx := _sx(float(s["x"]))
        if sx < -40.0 or sx > VW + 40.0:
            continue
        var base := float(s["y"])
        for k in range(3):
            var bx := sx - 18.0 + float(k) * 13.0
            draw_line(Vector2(bx, base), Vector2(bx + 6.0, base - 26.0), Color(0.85, 0.85, 0.95), 3.0)
            draw_line(Vector2(bx + 12.0, base), Vector2(bx + 6.0, base - 26.0), Color(0.85, 0.85, 0.95), 3.0)
    for w in walls:
        var wx := _sx(float(w["x"]))
        if wx < -40.0 or wx > VW + 40.0:
            continue
        var wy := float(w["y"])
        var wh := float(w["h"])
        var a := 0.4 + 0.18 * sin(elapsed * 3.0)
        draw_rect(Rect2(wx - 9, wy - wh, 18, wh), Color(0.65, 0.45, 1.0, a))
        draw_rect(Rect2(wx - 9, wy - wh, 18, wh), Color(0.8, 0.65, 1.0, 0.5), false, 2.0)
    for wsp in wisps:
        if bool(wsp["taken"]):
            continue
        var wx2 := _sx(float(wsp["x"]))
        if wx2 < -30.0 or wx2 > VW + 30.0:
            continue
        draw_circle(Vector2(wx2, float(wsp["y"]) + sin(elapsed * 3.0 + float(wsp["x"])) * 4.0), 9.0, Color(0.75, 0.9, 1.0, 0.9))
        draw_circle(Vector2(wx2, float(wsp["y"])), 4.0, Color(1, 1, 1))
    # wraith
    var spectral := dashing and dash_meter > 0.0
    var wc := Color(0.85, 0.88, 1.0, 0.45) if spectral else Color(0.88, 0.9, 1.0)
    draw_circle(Vector2(300, py), 21.0, wc)
    draw_rect(Rect2(300 - 21, py, 42, 26), wc)
    draw_circle(Vector2(293, py - 4), 4.5, Color(0.08, 0.06, 0.16))
    draw_circle(Vector2(308, py - 4), 4.5, Color(0.08, 0.06, 0.16))
    if spectral:
        draw_arc(Vector2(300, py), 30.0, 0, TAU, 24, Color(0.7, 0.5, 1.0, 0.7), 2.5)
    # dash meter + button
    draw_rect(Rect2(VW - 270, VH - 120, 190, 15), Color(1, 1, 1, 0.15))
    draw_rect(Rect2(VW - 270, VH - 120, 190.0 * dash_meter, 15), ACCENT)
    draw_string(ThemeDB.fallback_font, Vector2(VW - 270, VH - 128), "DASH — hold pad / SHIFT", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.55))
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "auto-run • tap jump, again mid-air = double jump • dash passes ghost walls only", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

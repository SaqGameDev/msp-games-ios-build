extends Node2D
## Pyrewing — vertical shmup. Auto-cannon, charge beam, wing-drone pickups, boss.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 6
const GAME_TITLE := "Pyrewing"
const ACCENT := Color(1.000, 0.500, 0.220)
const ACCENT2 := Color(1.000, 0.850, 0.450)

var ship := Vector2(640, 560)
var lives := 3
var kills := 0
var quota := 18
var enemies: Array = []
var bullets: Array = []
var ebullets: Array = []
var pickups: Array = []
var drones := 0
var fire_t := 0.0
var spawn_t := 0.0
var charge := 0.0
var charging := false
var beam_t := 0.0
var boss = null
var touch_move := Vector2.ZERO
var touch_active := false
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

func _start_level() -> void:
    rng.seed = 33000 + level * 157
    ship = Vector2(640, 560)
    lives = 3
    kills = 0
    quota = 12 + level * 4
    enemies = []
    bullets = []
    ebullets = []
    pickups = []
    drones = 0
    fire_t = 0.0
    spawn_t = 0.6
    charge = 0.0
    charging = false
    beam_t = 0.0
    boss = null
    if level >= GAME_TOTAL:
        boss = {"pos": Vector2(640, 170), "hp": 260, "maxhp": 260, "t": 0.0}
    _c_banner("STAGE %d" % level, 1.2)
    _upd()

func _upd() -> void:
    if boss != null:
        _c_set_info("CINDER THRONE %d HP" % int(boss["hp"]))
    else:
        _c_set_info("KILLS %d/%d   HULL %d" % [kills, quota, lives])
    _c_set_sub("Hold FIRE to charge the Pyre Beam • drones: %d" % drones)

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        if t.position.x > VW * 0.55:
            charging = t.pressed
            if not t.pressed and charge > 0.55:
                _fire_beam()
            if not t.pressed:
                charge = 0.0
        else:
            touch_active = t.pressed
            touch_move = t.position
    if event is InputEventScreenDrag and (event as InputEventScreenDrag).position.x < VW * 0.55:
        touch_active = true
        touch_move = (event as InputEventScreenDrag).position

func _fire_beam() -> void:
    beam_t = 0.28
    SoundManager.play("charge", 1.4)
    _c_shake(5.0)
    var dmg := 26.0 * charge
    for e in enemies:
        if absf((e["pos"] as Vector2).x - ship.x) < 34.0:
            e["hp"] = float(e["hp"]) - dmg
    if boss != null and absf((boss["pos"] as Vector2).x - ship.x) < 120.0:
        boss["hp"] = float(boss["hp"]) - dmg * 1.6
    charge = 0.0

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    var mv := _c_keys()
    if touch_active:
        ship = ship.lerp(touch_move + Vector2(0, -70), delta * 10.0)
    else:
        ship += mv * 430.0 * SaveManager.touch_sensitivity * delta
    ship.x = clampf(ship.x, 40.0, VW - 40.0)
    ship.y = clampf(ship.y, 220.0, VH - 50.0)
    charging = charging or Input.is_physical_key_pressed(KEY_SPACE)
    if charging:
        charge = minf(1.6, charge + delta * 0.9)
    elif charge > 0.55:
        _fire_beam()
    elif charge > 0.0:
        charge = 0.0
    beam_t = maxf(0.0, beam_t - delta)
    fire_t -= delta
    if fire_t <= 0.0:
        fire_t = 0.16
        bullets.append({"pos": ship + Vector2(0, -26), "vel": Vector2(0, -760)})
        for d in range(drones):
            var off := -34.0 if d == 0 else 34.0
            bullets.append({"pos": ship + Vector2(off, -10), "vel": Vector2(0, -720)})
        SoundManager.play("shoot", randf_range(0.96, 1.05))
    spawn_t -= delta
    if spawn_t <= 0.0 and boss == null:
        spawn_t = randf_range(0.7, 1.25) - float(level) * 0.05
        var kind := rng.randi_range(0, 2)
        enemies.append({"pos": Vector2(randf_range(70.0, VW - 70.0), -30.0), "hp": 2.0 + float(kind) * 2.0, "kind": kind, "t": randf() * TAU, "spd": randf_range(80.0, 120.0) + float(level) * 9.0})
    for i in range(bullets.size() - 1, -1, -1):
        var b: Dictionary = bullets[i]
        b["pos"] = (b["pos"] as Vector2) + (b["vel"] as Vector2) * delta
        if (b["pos"] as Vector2).y < -20.0:
            bullets.remove_at(i)
        else:
            bullets[i] = b
    var dead_bullets := {}
    for i in range(enemies.size() - 1, -1, -1):
        var e: Dictionary = enemies[i]
        var p: Vector2 = e["pos"]
        p.y += float(e["spd"]) * delta
        p.x += sin(elapsed * 1.6 + float(e["t"])) * 36.0 * delta
        e["pos"] = p
        if p.y > VH + 30.0:
            enemies.remove_at(i)
            continue
        if rng.randf() < delta * 0.25 and p.y > 60.0:
            ebullets.append({"pos": p + Vector2(0, 16), "vel": Vector2(0, 300)})
        for bi in range(bullets.size()):
            if dead_bullets.has(bi):
                continue
            if (bullets[bi]["pos"] as Vector2).distance_to(p) < 26.0:
                dead_bullets[bi] = true
                e["hp"] = float(e["hp"]) - 1.0
                SoundManager.play("hit", 1.1)
        enemies[i] = e
        if float(e["hp"]) <= 0.0:
            enemies.remove_at(i)
            _kill_enemy(p, int(e["kind"]))
            if finished:
                queue_redraw()
                return
        if p.distance_to(ship) < 34.0:
            enemies.remove_at(i)
            _hurt()
            if finished:
                queue_redraw()
                return
    for bi in range(bullets.size() - 1, -1, -1):
        if dead_bullets.has(bi):
            bullets.remove_at(bi)
    if boss != null:
        var bp: Vector2 = boss["pos"]
        bp.x = 640.0 + sin(elapsed * 0.55) * 240.0
        boss["pos"] = bp
        boss["t"] = float(boss["t"]) + delta
        if float(boss["t"]) > 1.1:
            boss["t"] = 0.0
            for k in range(3):
                ebullets.append({"pos": bp + Vector2((k - 1) * 46.0, 40), "vel": Vector2((k - 1) * 60.0, 290)})
        for bi in range(bullets.size() - 1, -1, -1):
            if (bullets[bi]["pos"] as Vector2).distance_to(bp) < 95.0:
                bullets.remove_at(bi)
                boss["hp"] = float(boss["hp"]) - 1.0
                SoundManager.play("hit", 0.9)
        if beam_t > 0.0 and absf(bp.x - ship.x) < 120.0:
            pass # beam damage applied at fire time
        if float(boss["hp"]) <= 0.0:
            spawn_explosion(bp, ACCENT2, 40, 320.0)
            _c_add_score(1500, bp)
            boss = null
            _c_win("The Cinder Throne falls. The fire sky is free.")
            queue_redraw()
            return
    for i in range(ebullets.size() - 1, -1, -1):
        var eb: Dictionary = ebullets[i]
        eb["pos"] = (eb["pos"] as Vector2) + (eb["vel"] as Vector2) * delta
        if (eb["pos"] as Vector2).distance_to(ship) < 24.0:
            ebullets.remove_at(i)
            _hurt()
            if finished:
                queue_redraw()
                return
        elif (eb["pos"] as Vector2).y > VH + 20.0:
            ebullets.remove_at(i)
        else:
            ebullets[i] = eb
    for i in range(pickups.size() - 1, -1, -1):
        var pk: Dictionary = pickups[i]
        pk["pos"] = (pk["pos"] as Vector2) + Vector2(0, 130) * delta
        if (pk["pos"] as Vector2).distance_to(ship) < 40.0:
            pickups.remove_at(i)
            drones = mini(2, drones + 1)
            _c_add_score(75, ship + Vector2(0, -44))
            SoundManager.play("pickup")
            _upd()
        elif (pk["pos"] as Vector2).y > VH + 20.0:
            pickups.remove_at(i)
        else:
            pickups[i] = pk
    queue_redraw()

func _kill_enemy(p: Vector2, kind: int) -> void:
    kills += 1
    _c_add_score(100 + kind * 40, p)
    SoundManager.play("explosion", randf_range(0.9, 1.1))
    spawn_explosion(p, ACCENT2 if kind > 0 else ACCENT, 14, 180.0)
    if rng.randf() < 0.16 and drones < 2:
        pickups.append({"pos": p})
    if boss == null and kills >= quota:
        _c_add_score(300)
        _c_win("Stage cleared — %d kills." % kills)
    _upd()

func _hurt() -> void:
    lives -= 1
    SoundManager.play("hurt")
    _c_flash()
    _c_shake(9.0)
    drones = maxi(0, drones - 1)
    if lives <= 0:
        spawn_explosion(ship, ACCENT2, 30, 260.0)
        _c_lose("Shot down at %d kills." % kills)
    _upd()

func smoke_exercise() -> Dictionary:
    var before := score
    enemies.append({"pos": ship + Vector2(0, -190), "hp": 1.0, "kind": 0, "t": 0.0, "spd": 0.0})
    for i in range(30):
        _process(0.05)
        if score > before or finished:
            break
    return {"ok": score > before, "kills": kills, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.06, 0.025, 0.02))
    for i in range(16):
        var ey := fmod(float(i) * 97.0 + elapsed * 190.0, VH)
        draw_circle(Vector2(fmod(float(i) * 173.0, VW), ey), 2.6, Color(1, 0.65, 0.3, 0.55))
    if beam_t > 0.0:
        draw_rect(Rect2(ship.x - 15, 90, 30, ship.y - 110), Color(1, 0.75, 0.3, 0.75))
        draw_rect(Rect2(ship.x - 5, 90, 10, ship.y - 110), Color(1, 1, 1, 0.9))
    for b in bullets:
        draw_rect(Rect2((b["pos"] as Vector2) + Vector2(-2, -9), Vector2(4, 14)), Color(1, 0.9, 0.55))
    for eb in ebullets:
        draw_circle(eb["pos"], 6.0, Color(1, 0.35, 0.3))
    for pk in pickups:
        var p: Vector2 = pk["pos"]
        draw_circle(p, 12.0, ACCENT)
        draw_string(ThemeDB.fallback_font, p + Vector2(0, 6), "D", HORIZONTAL_ALIGNMENT_CENTER, -1, 16, Color(0.05, 0.1, 0.1))
    for e in enemies:
        var p: Vector2 = e["pos"]
        var kind := int(e["kind"])
        var col: Color = [Color(0.9, 0.5, 0.3), Color(0.85, 0.35, 0.45), Color(0.7, 0.4, 0.9)][kind]
        draw_colored_polygon(PackedVector2Array([p + Vector2(0, 20), p + Vector2(18, -12), p + Vector2(0, -4), p + Vector2(-18, -12)]), col)
        draw_circle(p, 4.5, Color(1, 1, 1, 0.8))
    if boss != null:
        var bp: Vector2 = boss["pos"]
        draw_rect(Rect2(bp + Vector2(-110, -42), Vector2(220, 84)), Color(0.45, 0.2, 0.25))
        draw_rect(Rect2(bp + Vector2(-70, -58), Vector2(140, 20)), Color(0.6, 0.3, 0.3))
        draw_rect(Rect2(440, 92, 400, 10), Color(0, 0, 0, 0.5))
        draw_rect(Rect2(440, 92, 400.0 * float(boss["hp"]) / float(boss["maxhp"]), 10), Color(1, 0.4, 0.3))
    # player ship + drones
    for d in range(drones):
        var off := -40.0 if d == 0 else 40.0
        var dp := ship + Vector2(off, 14)
        draw_colored_polygon(PackedVector2Array([dp + Vector2(0, -13), dp + Vector2(10, 10), dp + Vector2(-10, 10)]), ACCENT)
    draw_colored_polygon(PackedVector2Array([ship + Vector2(0, -26), ship + Vector2(17, 16), ship + Vector2(0, 6), ship + Vector2(-17, 16)]), Color(0.95, 0.9, 0.85))
    draw_circle(ship + Vector2(0, -4), 5.5, ACCENT2)
    if charging:
        draw_arc(ship, 30.0, -PI * 0.5, -PI * 0.5 + charge / 1.6 * TAU, 24, ACCENT2, 4.0)
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 12), "move: stick / WASD • hold SPACE: beam", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

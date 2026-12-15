extends Node2D
## Bladeorbit — your orbiting blades are the only weapon; position is everything.

signal exit_to_menu
signal request_unlock
signal play_level(n: int)

const GAME_TOTAL := 3
const GAME_TITLE := "Bladeorbit"
const ACCENT := Color(0.900, 0.750, 1.000)
const ACCENT2 := Color(1.000, 0.350, 0.450)
const ARENA := Rect2(70.0, 105.0, 1140.0, 580.0)

var player := Vector2(640.0, 395.0)
var hp := 5
var invuln := 0.0
var blade_ang := 0.0
var blades := 2
var orbit_r := 80.0
var shards := 0
var enemies: Array = []   # {pos,hp,maxhp,speed,hit_cd,boss}
var pickups: Array = []   # {pos,t}
var spawn_t := 1.0
var time_left := 60.0
var boss_spawned := false
var boss_ref: Dictionary = {}
var kills := 0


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
    player = Vector2(640.0, 395.0)
    hp = 5
    invuln = 0.0
    blades = 2
    orbit_r = 80.0
    shards = 0
    enemies = []
    pickups = []
    spawn_t = 1.2
    time_left = 55.0 + float(level) * 15.0
    boss_spawned = false
    boss_ref = {}
    kills = 0
    _c_banner("ARENA %d" % level, 1.2)
    _upd()

func _upd() -> void:
    _c_set_info("❤ %d   •   BLADES %d   •   ⏱ %d" % [hp, blades, int(ceil(time_left))])
    _c_set_sub("Shards from the fallen add blades — survive, then cut the boss")

func _spawn_enemy(boss := false) -> Dictionary:
    var side := randi_range(0, 3)
    var p := Vector2.ZERO
    if side == 0:
        p = Vector2(ARENA.position.x + 20, randf_range(ARENA.position.y + 30, ARENA.position.y + ARENA.size.y - 30))
    elif side == 1:
        p = Vector2(ARENA.position.x + ARENA.size.x - 20, randf_range(ARENA.position.y + 30, ARENA.position.y + ARENA.size.y - 30))
    elif side == 2:
        p = Vector2(randf_range(ARENA.position.x + 30, ARENA.position.x + ARENA.size.x - 30), ARENA.position.y + 20)
    else:
        p = Vector2(randf_range(ARENA.position.x + 30, ARENA.position.x + ARENA.size.x - 30), ARENA.position.y + ARENA.size.y - 20)
    var e := {"pos": p, "hp": 34 if boss else 1 + level, "maxhp": 34 if boss else 1 + level, "speed": 46.0 if boss else randf_range(64.0, 96.0) + float(level) * 7.0, "hit_cd": 0.0, "boss": boss}
    enemies.append(e)
    if boss:
        boss_ref = e
        SoundManager.play("alarm")
        _c_banner("THE HOLLOW KING", 1.6)
    return e

func _blade_positions() -> Array:
    var out: Array = []
    for i in range(blades):
        var a := blade_ang + TAU * float(i) / float(blades)
        out.append(player + Vector2(cos(a), sin(a)) * orbit_r)
    return out

func _input(event: InputEvent) -> void:
    if _c_pause_input(event):
        return

func _process(delta: float) -> void:
    _c_fx_update(delta)
    if finished:
        queue_redraw()
        return
    elapsed += delta
    blade_ang += 3.4 * delta
    invuln = maxf(0.0, invuln - delta)
    # movement: keys or pointer hold (move toward pointer)
    var kv := _c_keys().normalized()
    var move := kv
    if move == Vector2.ZERO and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        var mp := get_global_mouse_position()
        if mp.distance_to(player) > 14.0:
            move = (mp - player).normalized()
    player += move * 265.0 * delta
    player.x = clampf(player.x, ARENA.position.x + 22.0, ARENA.position.x + ARENA.size.x - 22.0)
    player.y = clampf(player.y, ARENA.position.y + 22.0, ARENA.position.y + ARENA.size.y - 22.0)
    # timer / boss
    if not boss_spawned:
        time_left -= delta
        if time_left <= 0.0:
            boss_spawned = true
            _spawn_enemy(true)
        else:
            spawn_t -= delta
            if spawn_t <= 0.0:
                spawn_t = maxf(0.45, 1.25 - float(level) * 0.14 - elapsed * 0.004)
                _spawn_enemy(false)
    if int(elapsed) != int(elapsed - delta):
        _upd()
    # enemies
    var bpos := _blade_positions()
    for i in range(enemies.size() - 1, -1, -1):
        var e: Dictionary = enemies[i]
        var dir := (player - (e["pos"] as Vector2))
        var ep: Vector2 = (e["pos"] as Vector2) + dir.normalized() * float(e["speed"]) * delta
        e["pos"] = ep
        e["hit_cd"] = maxf(0.0, float(e["hit_cd"]) - delta)
        # blade hits
        if float(e["hit_cd"]) <= 0.0:
            for bp in bpos:
                if ep.distance_to(bp) < (44.0 if bool(e["boss"]) else 32.0):
                    e["hp"] = int(e["hp"]) - 1
                    e["hit_cd"] = 0.26
                    SoundManager.play("slash", randf_range(0.95, 1.15))
                    spawn_particle(ep, (ep - player).normalized() * 120.0, 0.3, Color(0.9, 0.75, 1.0), 3.0)
                    break
        if int(e["hp"]) <= 0:
            kills += 1
            _c_add_score(300 if bool(e["boss"]) else 40, ep)
            SoundManager.play("hit", 0.8)
            spawn_explosion(ep, Color(1.0, 0.4, 0.45) if bool(e["boss"]) else Color(0.85, 0.6, 1.0), 22 if bool(e["boss"]) else 10, 190.0)
            pickups.append({"pos": ep, "t": 9.0})
            if bool(e["boss"]):
                _c_add_score(200)
                _c_win("The Hollow King is cut down — arena %d is yours." % level)
                queue_redraw()
                return
            enemies.remove_at(i)
            continue
        # touch player
        if ep.distance_to(player) < (46.0 if bool(e["boss"]) else 32.0) and invuln <= 0.0:
            hp -= 1
            invuln = 1.1
            SoundManager.play("hurt")
            _c_flash()
            _c_shake(8.0)
            e["pos"] = ep + (ep - player).normalized() * 60.0
            _upd()
            if hp <= 0:
                _c_lose("The swarm closed in for the last time.")
                queue_redraw()
                return
        enemies[i] = e
    # pickups drift in
    for i in range(pickups.size() - 1, -1, -1):
        var pk: Dictionary = pickups[i]
        pk["t"] = float(pk["t"]) - delta
        var pp: Vector2 = pk["pos"]
        if pp.distance_to(player) < 120.0:
            pp = pp.move_toward(player, 260.0 * delta)
            pk["pos"] = pp
        if pp.distance_to(player) < 26.0:
            shards += 1
            SoundManager.play("shard")
            if shards % 4 == 0 and blades < 6:
                blades += 1
                orbit_r += 7.0
                SoundManager.play("upgrade")
                add_floater(player + Vector2(0, -52), "NEW BLADE!", ACCENT)
            pickups.remove_at(i)
            _upd()
            continue
        if float(pk["t"]) <= 0.0:
            pickups.remove_at(i)
            continue
        pickups[i] = pk
    queue_redraw()

func smoke_exercise() -> Dictionary:
    var before := score
    var e := _spawn_enemy(false)
    e["hp"] = 1
    var bp := _blade_positions()
    e["pos"] = bp[0]
    enemies[enemies.size() - 1] = e
    for i in range(8):
        _process(0.05)
        if score > before:
            break
    return {"ok": score > before, "kills": kills, "score": score}

func _draw() -> void:
    draw_rect(Rect2(0, 0, VW, VH), Color(0.05, 0.025, 0.05))
    draw_rect(ARENA, Color(0.085, 0.04, 0.075))
    draw_rect(ARENA, ACCENT.darkened(0.3), false, 3.0)
    for gx in range(int(ARENA.position.x) + 60, int(ARENA.position.x + ARENA.size.x), 95):
        draw_line(Vector2(gx, ARENA.position.y), Vector2(gx, ARENA.position.y + ARENA.size.y), Color(1, 1, 1, 0.04), 1.0)
    # orbit ring + blades
    draw_arc(player, orbit_r, 0, TAU, 48, Color(0.9, 0.75, 1.0, 0.28), 2.0)
    for bp in _blade_positions():
        var dir: Vector2 = (bp - player).normalized()
        var tip: Vector2 = bp + dir * 24.0
        var side := Vector2(-dir.y, dir.x) * 7.0
        draw_line(bp - dir * 14.0 + side, tip, Color(0.92, 0.85, 1.0), 4.0)
        draw_line(bp - dir * 14.0 - side, tip, Color(0.92, 0.85, 1.0), 4.0)
    # pickups
    for pk in pickups:
        var pp: Vector2 = pk["pos"]
        draw_circle(pp, 7.0, Color(1.0, 0.8, 0.4))
        draw_circle(pp, 3.0, Color(1, 1, 1))
    # enemies
    for e in enemies:
        var ep: Vector2 = e["pos"]
        var big := bool(e["boss"])
        var rad := 34.0 if big else 17.0
        draw_circle(ep, rad, Color(0.55, 0.2, 0.35) if not big else Color(0.7, 0.2, 0.25))
        draw_circle(ep + Vector2(-rad * 0.3, -rad * 0.25), rad * 0.3, Color(1, 0.5, 0.5, 0.7))
        draw_circle(ep + Vector2(rad * 0.3, -rad * 0.25), rad * 0.3, Color(1, 0.5, 0.5, 0.7))
        if big:
            var f := clampf(float(e["hp"]) / float(e["maxhp"]), 0.0, 1.0)
            draw_rect(Rect2(ep - Vector2(52, 58), Vector2(104, 8)), Color(0, 0, 0, 0.55))
            draw_rect(Rect2(ep - Vector2(52, 58), Vector2(104.0 * f, 8)), Color(0.95, 0.35, 0.3))
    # player
    var blink := invuln > 0.0 and int(elapsed * 12.0) % 2 == 0
    var pc := Color(0.9, 0.78, 1.0, 0.35) if blink else Color(0.92, 0.82, 1.0)
    draw_circle(player, 19.0, pc)
    draw_circle(player + Vector2(-6, -6), 5.0, Color(1, 1, 1, 0.7))
    draw_string(ThemeDB.fallback_font, Vector2(26, VH - 10), "move: WASD / arrows / hold pointer • blades do the fighting • shards add blades", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.35))
    _c_draw_fx()

extends "res://scripts/game_base.gd"
## Alien Invasion Shield - landscape defense arcade.
## Saucers hover over the city and fire energy beams at it.
## Rotate the shield arc with the LEFT and RIGHT pads (or
## drag) so its face meets each beam square-on: a beam that
## strikes within the tolerance angle reflects straight back
## and destroys the saucer. Miss, and the city takes damage.
## Clear three waves before the city falls.
const SHIELD_RADIUS: float = 292.0
const REFLECT_TOLERANCE: float = 0.24
const CITY_MAX_HP: int = 100
const BEAM_DAMAGE: int = 12
var wave: int = 1
var city_hp: int = CITY_MAX_HP
var shield_angle: float = -PI * 0.5
var rotate_dir: int = 0
var saucers: Array = []
var beams: Array = []
var spawned_in_wave: int = 0
var destroyed_in_wave: int = 0
var total_destroyed: int = 0
var next_id: int = 1
var spawn_t: float = 0.8
var state: String = "play"
var transition_t: float = -1.0
var shield_flash: float = 0.0
var city_shake: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
func meta() -> Dictionary:
    return {"title": "Alien Invasion Shield", "tagline": "Angle the shield. Bounce their beams back!", "howto": ["Hold LEFT or RIGHT pads to rotate the shield.", "Or drag across the sky to aim it directly.", "Meet each beam square-on to reflect it back.", "Clear 3 waves before the city falls!"], "bg": Color(0.05, 0.07, 0.18), "accent": Color(0.45, 0.95, 0.90), "accent2": Color(0.72, 0.52, 0.98)}
func reflect_angle(incoming: float, normal: float) -> float:
    return wrapf(2.0 * normal - incoming + PI, -PI, PI)
func angle_difference(a: float, b: float) -> float:
    return absf(wrapf(a - b, -PI, PI))
func ideal_normal(center: Vector2, saucer_pos: Vector2) -> float:
    return (saucer_pos - center).angle()
func reflect_success(shield: float, ideal: float) -> bool:
    return angle_difference(shield, ideal) <= REFLECT_TOLERANCE
func clamp_shield(angle: float) -> float:
    return clampf(angle, -PI * 0.92, -PI * 0.08)
func wave_saucer_count(wave_number: int) -> int:
    return 3 + wave_number * 2
func wave_concurrent(wave_number: int) -> int:
    return mini(4, 1 + wave_number)
func wave_fire_interval(wave_number: int) -> float:
    return maxf(1.7, 3.4 - float(wave_number) * 0.55)
func beam_speed(wave_number: int) -> float:
    return 400.0 + float(wave_number) * 70.0
func city_hp_after(current: int) -> int:
    return maxi(0, current - BEAM_DAMAGE)
func start_game() -> void:
    wave = 1
    city_hp = CITY_MAX_HP
    shield_angle = -PI * 0.5
    rotate_dir = 0
    total_destroyed = 0
    next_id = 1
    particles = []
    state = "play"
    transition_t = -1.0
    _start_wave()
    msg = "Wave 1: line the shield up with the saucer!"
    msg_t = 3.6
    _update_hud()
func _city_center() -> Vector2:
    return Vector2(W * 0.5, top_pad + 500.0)
func _start_wave() -> void:
    saucers = []
    beams = []
    spawned_in_wave = 0
    destroyed_in_wave = 0
    spawn_t = 0.7
    shield_flash = 0.0
    _update_hud()
func _left_pad() -> Rect2:
    return Rect2(36.0, H - 196.0, 190.0, 76.0)
func _right_pad() -> Rect2:
    return Rect2(W - 226.0, H - 196.0, 190.0, 76.0)
func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("WAVE %d/3   CITY %d%%   SAUCERS DOWN %d/%d" % [wave, city_hp, destroyed_in_wave, wave_saucer_count(wave)])
func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)
func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-190.0, 190.0), rng.randf_range(-260.0, 60.0)), "t": 0.0, "col": col})
func _spawn_saucer() -> void:
    var center: Vector2 = _city_center()
    var angle: float = rng.randf_range(-PI * 0.82, -PI * 0.18)
    var dist: float = rng.randf_range(430.0, 500.0)
    var pos: Vector2 = center + Vector2(cos(angle), sin(angle)) * dist
    pos.x = clampf(pos.x, 130.0, W - 130.0)
    pos.y = clampf(pos.y, top_pad + 128.0, top_pad + 230.0)
    saucers.append({"id": next_id, "pos": pos, "base_x": pos.x, "phase": rng.randf_range(0.0, TAU), "fire_t": rng.randf_range(1.6, 2.6), "charge": 0.0})
    next_id += 1
    spawned_in_wave += 1
    _sfx("power", 0.7)
func _saucer_by_id(id: int) -> Dictionary:
    for entry in saucers:
        var saucer: Dictionary = entry
        if int(saucer["id"]) == id:
            return saucer
    return {}
func _fire_beam(saucer: Dictionary) -> void:
    var center: Vector2 = _city_center()
    var pos: Vector2 = saucer["pos"]
    var ideal: float = ideal_normal(center, pos)
    var intercept: Vector2 = center + Vector2(cos(ideal), sin(ideal)) * SHIELD_RADIUS
    var incoming: float = (intercept - pos).angle()
    beams.append({"pos": pos + Vector2(0.0, 22.0), "vel": Vector2(cos(incoming), sin(incoming)) * beam_speed(wave), "state": "incoming", "saucer_id": int(saucer["id"]), "ideal": ideal, "intercept": intercept, "incoming": incoming})
    _sfx("hit", 1.35)
func _destroy_saucer(id: int, at_pos: Vector2) -> void:
    var kept: Array = []
    var found: bool = false
    for entry in saucers:
        var saucer: Dictionary = entry
        if int(saucer["id"]) == id:
            found = true
        else:
            kept.append(saucer)
    if not found:
        return
    saucers = kept
    destroyed_in_wave += 1
    total_destroyed += 1
    if ctx != null:
        ctx.add_score(150)
    _sfx("good", 1.05)
    _sfx("coin", 1.15)
    _burst(at_pos, Color(0.72, 0.95, 0.90), 30)
    _burst(at_pos, Color(0.99, 0.80, 0.40), 18)
    msg = "Reflected! Saucer destroyed. %d of %d this wave." % [destroyed_in_wave, wave_saucer_count(wave)]
    msg_t = 2.4
    if destroyed_in_wave >= wave_saucer_count(wave):
        beams = []
        state = "celebrate"
        transition_t = 2.0
        msg = "Wave %d cleared! The city breathes again." % wave
        msg_t = 2.8
        _sfx("win", 1.1)
    _update_hud()
func _city_hit(at_pos: Vector2) -> void:
    city_hp = city_hp_after(city_hp)
    city_shake = 0.55
    _sfx("hurt", 0.7)
    _sfx("hit", 0.65)
    _burst(at_pos, Color(0.99, 0.58, 0.32), 28)
    if city_hp <= 0:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "THE CITY HAS FALLEN TO THE INVASION")
    else:
        msg = "Beam through! City integrity %d%%." % city_hp
        msg_t = 2.6
    _update_hud()
func _next_wave() -> void:
    transition_t = -1.0
    if wave >= 3:
        state = "over"
        var bonus: int = city_hp * 8 + 400
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 260.0), Color(0.45, 0.95, 0.90), 48)
        if ctx != null:
            ctx.add_score(bonus)
            ctx.end_game(true, "INVASION REPELLED! CITY BONUS +%d" % bonus)
        _update_hud()
        return
    wave += 1
    city_hp = mini(CITY_MAX_HP, city_hp + 18)
    state = "play"
    _start_wave()
    msg = "Wave %d: faster beams, more saucers. Repairs +18." % wave
    msg_t = 3.4
    _sfx("power", 1.05)
    _update_hud()
func _update_saucers(delta: float) -> void:
    for i in range(saucers.size()):
        var saucer: Dictionary = saucers[i]
        var pos: Vector2 = saucer["pos"]
        var sway: float = sin(time * (0.7 + float(wave) * 0.16) + float(saucer["phase"])) * 46.0
        pos.x = clampf(float(saucer["base_x"]) + sway, 110.0, W - 110.0)
        pos.y += sin(time * 2.2 + float(saucer["phase"])) * 9.0 * delta
        saucer["pos"] = pos
        saucer["fire_t"] = float(saucer["fire_t"]) - delta
        if float(saucer["fire_t"]) < 0.85:
            saucer["charge"] = clampf(1.0 - float(saucer["fire_t"]) / 0.85, 0.0, 1.0)
        if float(saucer["fire_t"]) <= 0.0 and state == "play":
            _fire_beam(saucer)
            saucer["fire_t"] = wave_fire_interval(wave) * rng.randf_range(0.85, 1.2)
            saucer["charge"] = 0.0
        saucers[i] = saucer
func _update_beams(delta: float) -> void:
    var center: Vector2 = _city_center()
    var kept: Array = []
    for entry in beams:
        var beam: Dictionary = entry
        var pos: Vector2 = beam["pos"]
        var vel: Vector2 = beam["vel"]
        pos += vel * delta
        beam["pos"] = pos
        var beam_state: String = str(beam["state"])
        var remove: bool = false
        if beam_state == "incoming":
            var intercept: Vector2 = beam["intercept"]
            var reached: bool = pos.distance_to(center) <= SHIELD_RADIUS + 8.0
            if reached:
                var ideal: float = float(beam["ideal"])
                if reflect_success(shield_angle, ideal):
                    var out_angle: float = reflect_angle(float(beam["incoming"]), shield_angle)
                    beam["state"] = "reflected"
                    beam["vel"] = Vector2(cos(out_angle), sin(out_angle)) * beam_speed(wave) * 1.25
                    beam["pos"] = intercept
                    shield_flash = 1.0
                    _sfx("power", 1.3)
                    _burst(intercept, Color(0.45, 0.95, 0.90), 16)
                else:
                    beam["state"] = "through"
                    shield_flash = 0.5
                    _sfx("bad", 0.85)
                    msg = "Shield angle off! The beam slips past."
                    msg_t = 2.0
        elif beam_state == "through":
            if pos.y >= center.y - 26.0:
                _city_hit(pos)
                remove = true
        elif beam_state == "reflected":
            var saucer: Dictionary = _saucer_by_id(int(beam["saucer_id"]))
            if saucer.is_empty():
                remove = true
            else:
                var target: Vector2 = saucer["pos"]
                var homing: Vector2 = (target - pos).normalized() * beam_speed(wave) * 1.25
                beam["vel"] = homing
                if pos.distance_to(target) < 52.0:
                    _destroy_saucer(int(beam["saucer_id"]), target)
                    remove = true
            if pos.y < top_pad - 40.0 or pos.x < -40.0 or pos.x > W + 40.0:
                remove = true
        if not remove:
            kept.append(beam)
    beams = kept
func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shield_flash > 0.0:
        shield_flash = maxf(0.0, shield_flash - delta * 2.4)
    if city_shake > 0.0:
        city_shake -= delta
    if state == "play":
        if rotate_dir != 0:
            shield_angle = clamp_shield(shield_angle + float(rotate_dir) * 1.55 * delta)
        if spawned_in_wave < wave_saucer_count(wave) and saucers.size() < wave_concurrent(wave):
            spawn_t -= delta
            if spawn_t <= 0.0:
                _spawn_saucer()
                spawn_t = 1.1
        _update_saucers(delta)
        _update_beams(delta)
    if state == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_wave()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 360.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.95:
            kept.append(d)
    particles = kept
    queue_redraw()
func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        if _left_pad().has_point(p):
            rotate_dir = -1
            _sfx("tap", 0.9)
            return
        if _right_pad().has_point(p):
            rotate_dir = 1
            _sfx("tap", 1.0)
            return
        var center: Vector2 = _city_center()
        shield_angle = clamp_shield((p - center).angle())
        rotate_dir = 0
    elif event is InputEventScreenDrag:
        var p2: Vector2 = press_pos(event)
        if _left_pad().has_point(p2) or _right_pad().has_point(p2):
            return
        var center2: Vector2 = _city_center()
        shield_angle = clamp_shield((p2 - center2).angle())
    elif is_release(event):
        rotate_dir = 0
func smoke_exercise() -> Dictionary:
    var reflect_ok: bool = absf(reflect_angle(PI * 0.5, -PI * 0.5) - (-PI * 0.5)) < 0.0001
    reflect_ok = reflect_ok and absf(reflect_angle(PI, 0.0) - 0.0) < 0.0001
    reflect_ok = reflect_ok and absf(reflect_angle(PI * 0.75, 0.0) - PI * 0.25) < 0.0001
    reflect_ok = reflect_ok and absf(reflect_angle(PI * 0.25, -PI * 0.5) - (-PI * 0.25)) < 0.0001
    var center: Vector2 = Vector2(640.0, 592.0)
    var ideal_ok: bool = absf(ideal_normal(center, Vector2(640.0, 200.0)) - (-PI * 0.5)) < 0.0001
    ideal_ok = ideal_ok and absf(ideal_normal(center, Vector2(932.0, 592.0)) - 0.0) < 0.0001
    var tol_ok: bool = reflect_success(-PI * 0.5, -PI * 0.5 + 0.24)
    tol_ok = tol_ok and not reflect_success(-PI * 0.5, -PI * 0.5 + 0.25)
    tol_ok = tol_ok and absf(angle_difference(PI - 0.1, -PI + 0.1) - 0.2) < 0.0001
    var clamp_ok: bool = absf(clamp_shield(0.0) - (-PI * 0.08)) < 0.0001
    clamp_ok = clamp_ok and absf(clamp_shield(-PI) - (-PI * 0.92)) < 0.0001
    var wave_ok: bool = wave_saucer_count(1) == 5 and wave_saucer_count(2) == 7 and wave_saucer_count(3) == 9
    wave_ok = wave_ok and wave_concurrent(1) == 2 and wave_concurrent(3) == 4
    wave_ok = wave_ok and beam_speed(1) == 470.0 and beam_speed(3) == 610.0
    wave_ok = wave_ok and city_hp_after(100) == 88 and city_hp_after(5) == 0
    var ok: bool = reflect_ok and ideal_ok and tol_ok and clamp_ok and wave_ok
    return {"ok": ok, "reflect_up": reflect_angle(PI * 0.5, -PI * 0.5), "tolerance": REFLECT_TOLERANCE, "waves_ok": wave_ok}
func _draw_cards() -> void:
    var y: float = top_pad + 52.0
    var cards: Array = [
        [Rect2(40.0, y, 300.0, 44.0), "WAVE %d / 3" % wave, Color(0.30, 0.24, 0.56, 0.97)],
        [Rect2(356.0, y, 430.0, 44.0), "", Color(0.16, 0.40, 0.46, 0.97)],
        [Rect2(802.0, y, 438.0, 44.0), "SAUCERS %d / %d" % [destroyed_in_wave, wave_saucer_count(wave)], Color(0.44, 0.24, 0.52, 0.97)]]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.42), 13)
        rr(rect, col, 13)
        rr_outline(rect, Color(0.45, 0.95, 0.90, 0.55), 13, 3)
        if str(e[1]) != "":
            txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 31.0, 25, Color.WHITE, rect.size.x - 18.0)
    txt_left("CITY", 376.0, y + 30.0, 23, Color.WHITE)
    var bar: Rect2 = Rect2(452.0, y + 13.0, 300.0, 20.0)
    rr(bar, Color(1, 1, 1, 0.20), 10)
    var fill_col: Color = Color(0.52, 0.95, 0.62) if city_hp > 36 else Color(0.95, 0.45, 0.38)
    rr(Rect2(bar.position.x, bar.position.y, bar.size.x * clampf(float(city_hp) / float(CITY_MAX_HP), 0.0, 1.0), bar.size.y), fill_col, 10)
    rr_outline(bar, Color(1, 1, 1, 0.55), 10, 2)
    txt("%d%%" % city_hp, bar.position.x + 150.0, y + 29.0, 19, Color(0.08, 0.12, 0.18), 90.0)
func _draw_city() -> void:
    var center: Vector2 = _city_center()
    var shake: float = 0.0
    if city_shake > 0.0:
        shake = sin(time * 74.0) * 5.0 * city_shake
    var ground_y: float = center.y + 34.0
    rr(Rect2(0.0, ground_y, W, H - ground_y), Color(0.10, 0.12, 0.24), 0)
    var heights: Array = [86.0, 132.0, 104.0, 158.0, 118.0, 176.0, 128.0, 150.0, 96.0, 140.0, 110.0, 84.0]
    for i in range(heights.size()):
        var bw: float = 88.0
        var bx: float = 56.0 + float(i) * 98.0 + shake
        var bh: float = float(heights[i])
        var building: Rect2 = Rect2(bx, ground_y - bh, bw, bh)
        var shade: float = 0.16 + float(i % 3) * 0.045
        rr(building, Color(shade, shade + 0.03, shade + 0.13), 7)
        rr_outline(building, Color(0.45, 0.95, 0.90, 0.22), 7, 2)
        for wy in range(int(bh / 30.0)):
            for wx in range(3):
                var lit: bool = (i * 7 + wy * 3 + wx) % 4 != 0
                var win_col: Color = Color(0.99, 0.84, 0.46, 0.92) if lit else Color(0.20, 0.24, 0.38)
                if city_hp <= 36 and (i + wy) % 3 == 0:
                    win_col = Color(0.30, 0.20, 0.20)
                rr(Rect2(bx + 13.0 + float(wx) * 24.0, ground_y - bh + 14.0 + float(wy) * 29.0, 14.0, 17.0), win_col, 3)
        if i % 3 == 1:
            draw_line(Vector2(bx + bw * 0.5, ground_y - bh), Vector2(bx + bw * 0.5, ground_y - bh - 26.0), Color(0.55, 0.60, 0.72), 4.0)
            var blink: float = 0.45 + sin(time * 4.0 + float(i)) * 0.45
            circ(Vector2(bx + bw * 0.5, ground_y - bh - 30.0), 5.0, Color(0.98, 0.40, 0.38, blink))
func _draw_shield() -> void:
    var center: Vector2 = _city_center()
    draw_arc(center, SHIELD_RADIUS, -PI * 0.92, -PI * 0.08, 72, Color(0.45, 0.95, 0.90, 0.16), 5.0, true)
    var half: float = 0.30
    var glow: float = 0.55 + shield_flash * 0.45
    draw_arc(center, SHIELD_RADIUS + 10.0, shield_angle - half, shield_angle + half, 40, Color(0.45, 0.95, 0.90, 0.22 * glow), 26.0, true)
    draw_arc(center, SHIELD_RADIUS, shield_angle - half, shield_angle + half, 40, Color(0.55, 0.99, 0.95, glow), 13.0, true)
    draw_arc(center, SHIELD_RADIUS - 12.0, shield_angle - half, shield_angle + half, 40, Color(1, 1, 1, 0.55 * glow), 4.0, true)
    var face: Vector2 = center + Vector2(cos(shield_angle), sin(shield_angle)) * SHIELD_RADIUS
    circ(face, 13.0 + shield_flash * 8.0, Color(0.85, 1.0, 0.98, 0.9))
    for entry in saucers:
        var saucer: Dictionary = entry
        if float(saucer["charge"]) <= 0.05:
            continue
        var pos: Vector2 = saucer["pos"]
        var ideal: float = ideal_normal(center, pos)
        var marker: Vector2 = center + Vector2(cos(ideal), sin(ideal)) * SHIELD_RADIUS
        var aligned: bool = reflect_success(shield_angle, ideal)
        var marker_col: Color = Color(0.62, 0.98, 0.62) if aligned else Color(0.99, 0.72, 0.36)
        ring(marker, 24.0 + sin(time * 8.0) * 3.0, marker_col, 4.5)
        txt("HERE" if aligned else "AIM", marker.x, marker.y - 34.0, 21, marker_col, 110.0)
func _draw_saucer(saucer: Dictionary) -> void:
    var pos: Vector2 = saucer["pos"]
    var charge: float = float(saucer["charge"])
    if charge > 0.05:
        var center: Vector2 = _city_center()
        var ideal: float = ideal_normal(center, pos)
        var intercept: Vector2 = center + Vector2(cos(ideal), sin(ideal)) * SHIELD_RADIUS
        draw_line(pos + Vector2(0.0, 24.0), intercept, Color(0.98, 0.45, 0.42, 0.16 + charge * 0.30), 3.5)
    circ(pos + Vector2(0.0, -16.0), 30.0, Color(0.62, 0.92, 0.98, 0.85))
    circ(pos + Vector2(0.0, -18.0), 17.0, Color(0.52, 0.86, 0.52))
    circ(pos + Vector2(-6.0, -22.0), 4.5, Color(0.10, 0.18, 0.12))
    circ(pos + Vector2(6.0, -22.0), 4.5, Color(0.10, 0.18, 0.12))
    var hull: PackedVector2Array = PackedVector2Array([pos + Vector2(-72.0, 8.0), pos + Vector2(-42.0, -14.0), pos + Vector2(42.0, -14.0), pos + Vector2(72.0, 8.0), pos + Vector2(42.0, 24.0), pos + Vector2(-42.0, 24.0)])
    draw_colored_polygon(hull, Color(0.58, 0.62, 0.78))
    var belly: PackedVector2Array = PackedVector2Array([pos + Vector2(-42.0, 24.0), pos + Vector2(42.0, 24.0), pos + Vector2(22.0, 36.0), pos + Vector2(-22.0, 36.0)])
    draw_colored_polygon(belly, Color(0.40, 0.44, 0.62))
    for i in range(5):
        var lx: float = pos.x + float(i - 2) * 26.0
        var blink: float = 0.45 + sin(time * 6.0 + float(i) * 1.3) * 0.45
        circ(Vector2(lx, pos.y + 12.0), 7.0, Color(0.99, 0.72, 0.36, blink))
    var cannon_col: Color = Color(0.98, 0.45, 0.42) if charge > 0.6 else Color(0.30, 0.32, 0.46)
    circ(pos + Vector2(0.0, 36.0), 11.0 + charge * 7.0, cannon_col)
func _draw_beams() -> void:
    for entry in beams:
        var beam: Dictionary = entry
        var pos: Vector2 = beam["pos"]
        var vel: Vector2 = beam["vel"]
        var tail: Vector2 = pos - vel.normalized() * 54.0
        var col: Color = Color(0.98, 0.45, 0.42)
        if str(beam["state"]) == "reflected":
            col = Color(0.52, 0.98, 0.92)
        draw_line(tail, pos, Color(col.r, col.g, col.b, 0.35), 15.0)
        draw_line(tail, pos, col, 7.0)
        circ(pos, 11.0, Color(1, 1, 1, 0.95))
        circ(pos, 7.0, col)
func _draw_pads() -> void:
    var pads: Array = [[_left_pad(), "< LEFT", rotate_dir == -1], [_right_pad(), "RIGHT >", rotate_dir == 1]]
    for entry in pads:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var active: bool = bool(e[2])
        var col: Color = Color(0.20, 0.62, 0.62) if active else Color(0.20, 0.30, 0.54)
        rr(Rect2(rect.position.x, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.45), 20)
        rr(rect, col, 20)
        rr_outline(rect, Color(0.45, 0.95, 0.90, 0.75), 20, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 49.0, 32, Color.WHITE, rect.size.x - 18.0)
    txt("hold pads or drag the sky to aim the shield", W * 0.5, H - 150.0, 23, Color(0.86, 0.92, 1.0), 700.0)
func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.10, 0.13, 0.36), Color(0.04, 0.05, 0.16))
    for i in range(42):
        var px: float = 30.0 + float((i * 197) % 1220)
        var py: float = top_pad - 60.0 + float((i * 89) % 430)
        var twinkle: float = 0.30 + sin(time * 2.8 + float(i) * 1.35) * 0.28
        circ(Vector2(px, py), 2.8, Color(1, 1, 1, twinkle))
    circ(Vector2(108.0, top_pad - 28.0), 27.0, Color(0.92, 0.93, 0.98, 0.95))
    circ(Vector2(97.0, top_pad - 36.0), 23.0, Color(0.10, 0.13, 0.36))
    txt("ALIEN INVASION SHIELD", W * 0.5, top_pad + 38.0, 38, Color.WHITE, W - 80.0)
    _draw_cards()
    _draw_city()
    _draw_shield()
    for entry in saucers:
        var saucer: Dictionary = entry
        _draw_saucer(saucer)
    _draw_beams()
    _draw_pads()
    for i in range(3):
        var cx: float = W * 0.5 + (float(i) - 1.0) * 54.0
        var done: bool = i < wave - 1 or state == "over"
        var col: Color = Color(0.99, 0.86, 0.42) if done else Color(1, 1, 1, 0.28)
        if i == wave - 1 and state != "over":
            col = Color(0.45, 0.95, 0.90)
        star(Vector2(cx, H - 122.0), 14.0, col)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(246.0, H - 108.0, W - 492.0, 58.0)
    rr(pill, Color(0.10, 0.13, 0.34, 0.97), 14)
    rr_outline(pill, Color(0.45, 0.95, 0.90, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Green ring means your angle will reflect."
    txt(line, W * 0.5, H - 70.0, 24, Color.WHITE, pill.size.x - 36.0)

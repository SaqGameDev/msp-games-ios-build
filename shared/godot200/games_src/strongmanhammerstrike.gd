extends "res://scripts/game_base.gd"
## Strongman Hammer Strike - portrait carnival timing game.
## Tap once to start the power meter sweeping, tap again to
## swing the hammer. The puck rockets up the tower by your
## meter value; stop the meter in the golden zone near the
## top to ring the bell. Ten swings over three rounds, the
## meter sweeps faster and the golden zone narrows each
## round. Ring the bell three times in total to win.
const TOTAL_SWINGS: int = 10
const BELLS_TO_WIN: int = 3
const PUCK_TRAVEL: float = 560.0
var round_i: int = 1
var swing_in_round: int = 0
var swings_done: int = 0
var bells: int = 0
var best_power: float = 0.0
var state: String = "ready"
var meter: float = 0.0
var meter_dir: float = 1.0
var swing_power: float = 0.0
var swing_t: float = 0.0
var bell_flash: float = 0.0
var hammer_flash: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
func meta() -> Dictionary:
    return {"title": "Strongman Hammer Strike", "tagline": "Stop the meter in the gold. Ring that bell!", "howto": ["Tap to start the power meter sweeping.", "Tap again to swing the hammer.", "Stop in the golden zone to ring the bell.", "Ring it 3 times in 10 swings to win!"], "bg": Color(0.16, 0.10, 0.30), "accent": Color(0.99, 0.80, 0.30), "accent2": Color(0.95, 0.42, 0.38)}
func swings_per_round(round_number: int) -> int:
    if round_number <= 1:
        return 3
    if round_number == 2:
        return 3
    return 4
func meter_speed(round_number: int) -> float:
    return 0.50 + float(maxi(round_number, 1) - 1) * 0.28
func golden_threshold(round_number: int) -> float:
    return 0.87 + float(clampi(round_number, 1, 3)) * 0.03
func in_golden_zone(power: float, round_number: int) -> bool:
    return clampf(power, 0.0, 1.0) >= golden_threshold(round_number)
func puck_height(power: float) -> float:
    return clampf(power, 0.0, 1.0) * PUCK_TRAVEL
func points_for(power: float) -> int:
    return int(round(clampf(power, 0.0, 1.0) * 100.0))
func start_game() -> void:
    round_i = 1
    swing_in_round = 0
    swings_done = 0
    bells = 0
    best_power = 0.0
    state = "ready"
    meter = 0.0
    meter_dir = 1.0
    swing_power = 0.0
    swing_t = 0.0
    bell_flash = 0.0
    hammer_flash = 0.0
    particles = []
    msg = "Step right up! Tap SWING to start the meter."
    msg_t = 3.4
    _update_hud()
func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("ROUND %d/3   BELLS %d/%d   SWING %d/%d" % [round_i, bells, BELLS_TO_WIN, mini(swings_done + 1, TOTAL_SWINGS), TOTAL_SWINGS])
func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)
func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-260.0, 260.0), rng.randf_range(-360.0, -40.0)), "t": 0.0, "col": col})
func _button_rect() -> Rect2:
    return Rect2(W * 0.5 - 230.0, H - 252.0, 460.0, 98.0)
func _tower_x() -> float:
    return W * 0.44
func _track_bottom() -> float:
    return H - 380.0
func _track_top() -> float:
    return _track_bottom() - PUCK_TRAVEL
func _puck_pos() -> Vector2:
    var lift: float = 0.0
    if state == "swing":
        var phase: float = clampf(swing_t / 1.35, 0.0, 1.0)
        if phase < 0.38:
            var up: float = phase / 0.38
            lift = puck_height(swing_power) * (1.0 - pow(1.0 - up, 2.0))
        elif phase < 0.58:
            lift = puck_height(swing_power)
        else:
            var down: float = (phase - 0.58) / 0.42
            lift = puck_height(swing_power) * (1.0 - down * down)
    return Vector2(_tower_x(), _track_bottom() - lift)
func _begin_meter() -> void:
    state = "sweep"
    meter = 0.0
    meter_dir = 1.0
    _sfx("power", 0.85)
    msg = "Meter sweeping... tap SWING in the golden zone!"
    msg_t = 2.6
func _do_swing() -> void:
    swing_power = meter
    state = "swing"
    swing_t = 0.0
    hammer_flash = 1.0
    swings_done += 1
    swing_in_round += 1
    best_power = maxf(best_power, swing_power)
    var pts: int = points_for(swing_power)
    var rang: bool = in_golden_zone(swing_power, round_i)
    if rang:
        bells += 1
        pts += 150
        bell_flash = 1.0
        _sfx("hit", 1.2)
        _sfx("coin", 1.25)
        _burst(Vector2(_tower_x(), _track_top() - 44.0), Color(0.99, 0.85, 0.38), 42)
        _burst(Vector2(_tower_x(), _track_top() - 44.0), Color(0.95, 0.45, 0.42), 24)
        msg = "DING DING! Bell %d of %d! +%d points" % [bells, BELLS_TO_WIN, pts]
    elif swing_power >= 0.75:
        _sfx("hit", 0.95)
        _burst(_puck_pos(), Color(0.99, 0.80, 0.42), 18)
        msg = "So close to the bell! +%d points" % pts
    elif swing_power >= 0.45:
        _sfx("hit", 0.8)
        msg = "A solid thump halfway up. +%d points" % pts
    else:
        _sfx("bad", 0.85)
        msg = "The crowd winces... +%d points" % pts
    if ctx != null:
        ctx.add_score(pts)
    msg_t = 2.8
    _update_hud()
func _after_swing() -> void:
    if swings_done >= TOTAL_SWINGS:
        state = "over"
        if bells >= BELLS_TO_WIN:
            var bonus: int = bells * 100 + int(round(best_power * 100.0))
            if ctx != null:
                ctx.add_score(bonus)
                ctx.end_game(true, "STRONGMAN CHAMPION! BONUS +%d" % bonus)
        else:
            if ctx != null:
                ctx.end_game(false, "ONLY %d BELLS - NEEDED %d" % [bells, BELLS_TO_WIN])
        _update_hud()
        return
    if swing_in_round >= swings_per_round(round_i):
        round_i += 1
        swing_in_round = 0
        msg = "Round %d: faster meter, narrower gold!" % round_i
        msg_t = 3.0
        _sfx("power", 1.1)
    state = "ready"
    meter = 0.0
    meter_dir = 1.0
    _update_hud()
func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if bell_flash > 0.0:
        bell_flash = maxf(0.0, bell_flash - delta * 1.4)
    if hammer_flash > 0.0:
        hammer_flash = maxf(0.0, hammer_flash - delta * 2.2)
    if state == "sweep":
        meter += meter_dir * meter_speed(round_i) * delta
        if meter >= 1.0:
            meter = 1.0
            meter_dir = -1.0
        elif meter <= 0.0:
            meter = 0.0
            meter_dir = 1.0
    elif state == "swing":
        swing_t += delta
        if swing_t >= 1.35:
            _after_swing()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 640.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.1:
            kept.append(d)
    particles = kept
    queue_redraw()
func handle_input(event: InputEvent) -> void:
    if not is_press(event):
        return
    var p: Vector2 = press_pos(event)
    if p.y < top_pad + 110.0:
        return
    if state == "ready":
        _begin_meter()
    elif state == "sweep":
        _do_swing()
func smoke_exercise() -> Dictionary:
    var height_ok: bool = absf(puck_height(0.0) - 0.0) < 0.0001
    height_ok = height_ok and absf(puck_height(0.5) - 280.0) < 0.0001
    height_ok = height_ok and absf(puck_height(1.0) - 560.0) < 0.0001
    height_ok = height_ok and absf(puck_height(1.4) - 560.0) < 0.0001
    height_ok = height_ok and absf(puck_height(-0.2) - 0.0) < 0.0001
    var gold_ok: bool = in_golden_zone(0.90, 1) and not in_golden_zone(0.899, 1)
    gold_ok = gold_ok and in_golden_zone(0.93, 2) and not in_golden_zone(0.92, 2)
    gold_ok = gold_ok and in_golden_zone(0.96, 3) and not in_golden_zone(0.95, 3)
    gold_ok = gold_ok and in_golden_zone(1.0, 3) and not in_golden_zone(0.0, 1)
    var pts_ok: bool = points_for(0.0) == 0 and points_for(0.5) == 50
    pts_ok = pts_ok and points_for(1.0) == 100 and points_for(0.9) == 90
    pts_ok = pts_ok and points_for(1.7) == 100 and points_for(-0.3) == 0
    var rounds_ok: bool = swings_per_round(1) == 3 and swings_per_round(2) == 3
    rounds_ok = rounds_ok and swings_per_round(3) == 4
    rounds_ok = rounds_ok and swings_per_round(1) + swings_per_round(2) + swings_per_round(3) == TOTAL_SWINGS
    rounds_ok = rounds_ok and absf(meter_speed(1) - 0.50) < 0.0001
    rounds_ok = rounds_ok and absf(meter_speed(2) - 0.78) < 0.0001
    rounds_ok = rounds_ok and absf(meter_speed(3) - 1.06) < 0.0001
    var ok: bool = height_ok and gold_ok and pts_ok and rounds_ok
    return {"ok": ok, "height_half": puck_height(0.5), "gold_r3": golden_threshold(3), "points_full": points_for(1.0)}
func _draw_cards() -> void:
    var y: float = top_pad + 52.0
    var cards: Array = [
        [Rect2(36.0, y, 196.0, 46.0), "ROUND %d / 3" % round_i, Color(0.42, 0.20, 0.46, 0.97)],
        [Rect2(248.0, y, 224.0, 46.0), "BELLS %d / %d" % [bells, BELLS_TO_WIN], Color(0.55, 0.34, 0.14, 0.97)],
        [Rect2(488.0, y, 196.0, 46.0), "SWING %d / %d" % [mini(swings_done + 1, TOTAL_SWINGS), TOTAL_SWINGS], Color(0.20, 0.34, 0.52, 0.97)]]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.42), 13)
        rr(rect, col, 13)
        rr_outline(rect, Color(0.99, 0.80, 0.42, 0.55), 13, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 32.0, 25, Color.WHITE, rect.size.x - 16.0)
func _draw_fairground() -> void:
    circ(Vector2(96.0, top_pad + 150.0), 34.0, Color(0.96, 0.94, 0.88, 0.95))
    circ(Vector2(82.0, top_pad + 140.0), 29.0, Color(0.22, 0.15, 0.38))
    for i in range(36):
        var px: float = 24.0 + float((i * 173) % 672)
        var py: float = top_pad + 118.0 + float((i * 97) % 420)
        var tw: float = 0.28 + sin(time * 2.6 + float(i) * 1.4) * 0.24
        circ(Vector2(px, py), 2.6, Color(1, 1, 1, tw))
    for s in range(3):
        var x0: float = float(s) * 250.0 - 30.0
        var sag: float = 46.0
        for i in range(11):
            var t: float = float(i) / 10.0
            var lx: float = x0 + t * 280.0
            var ly: float = top_pad + 112.0 + sin(t * PI) * sag
            var bulb_cols: Array = [Color(0.99, 0.80, 0.38), Color(0.95, 0.45, 0.42), Color(0.45, 0.90, 0.80), Color(0.85, 0.60, 0.98)]
            var bc: Color = bulb_cols[(i + s) % 4]
            var glow: float = 0.55 + sin(time * 4.0 + float(i + s * 3)) * 0.35
            circ(Vector2(lx, ly), 9.0, Color(bc.r, bc.g, bc.b, glow * 0.35))
            circ(Vector2(lx, ly), 5.0, Color(bc.r, bc.g, bc.b, glow))
    var ground_y: float = H - 330.0
    rr(Rect2(0.0, ground_y, W, H - ground_y), Color(0.24, 0.16, 0.30), 0)
    rr(Rect2(0.0, ground_y, W, 18.0), Color(0.36, 0.24, 0.40), 0)
    var tent: PackedVector2Array = PackedVector2Array([Vector2(8.0, ground_y), Vector2(88.0, ground_y - 150.0), Vector2(168.0, ground_y)])
    draw_colored_polygon(tent, Color(0.42, 0.20, 0.36, 0.85))
    var tent2: PackedVector2Array = PackedVector2Array([Vector2(548.0, ground_y), Vector2(632.0, ground_y - 132.0), Vector2(716.0, ground_y)])
    draw_colored_polygon(tent2, Color(0.20, 0.30, 0.48, 0.85))
    star(Vector2(88.0, ground_y - 158.0), 13.0, Color(0.99, 0.85, 0.42))
    star(Vector2(632.0, ground_y - 140.0), 12.0, Color(0.99, 0.85, 0.42))
func _draw_tower() -> void:
    var tx: float = _tower_x()
    var bottom: float = _track_bottom()
    var top: float = _track_top()
    rr(Rect2(tx - 96.0, bottom + 26.0, 192.0, 40.0), Color(0.40, 0.24, 0.16), 10)
    rr(Rect2(tx - 76.0, bottom + 8.0, 152.0, 26.0), Color(0.55, 0.34, 0.20), 9)
    circ(Vector2(tx, bottom + 20.0), 17.0, Color(0.85, 0.30, 0.28))
    ring(Vector2(tx, bottom + 20.0), 17.0, Color(0.99, 0.85, 0.50), 3.5)
    draw_line(Vector2(tx - 58.0, bottom + 30.0), Vector2(tx - 30.0, top - 8.0), Color(0.62, 0.40, 0.24), 13.0)
    draw_line(Vector2(tx + 58.0, bottom + 30.0), Vector2(tx + 30.0, top - 8.0), Color(0.62, 0.40, 0.24), 13.0)
    for i in range(9):
        var t: float = float(i) / 8.0
        var ly: float = bottom - t * PUCK_TRAVEL
        var half_w: float = lerpf(56.0, 31.0, t)
        var rung_col: Color = Color(0.99, 0.85, 0.42) if in_golden_zone(t, round_i) else Color(0.90, 0.86, 0.78, 0.65)
        draw_line(Vector2(tx - half_w, ly), Vector2(tx + half_w, ly), rung_col, 4.0)
        if i % 2 == 0:
            txt("%d" % int(t * 100.0), tx - half_w - 34.0, ly + 7.0, 20, Color(1, 1, 1, 0.75), 58.0)
    var gold_y: float = bottom - puck_height(golden_threshold(round_i))
    rr(Rect2(tx - 44.0, top - 6.0, 88.0, gold_y - top + 6.0), Color(0.99, 0.80, 0.30, 0.20 + bell_flash * 0.35), 10)
    rr(Rect2(tx - 14.0, top - 4.0, 28.0, PUCK_TRAVEL + 14.0), Color(0.30, 0.32, 0.42), 12)
    rr(Rect2(tx - 6.0, top, 12.0, PUCK_TRAVEL), Color(0.72, 0.76, 0.86), 6)
    var bell_c: Vector2 = Vector2(tx, top - 52.0)
    var sway: float = sin(time * 22.0) * 7.0 * bell_flash
    draw_line(Vector2(tx - 52.0, top - 96.0), Vector2(tx + 52.0, top - 96.0), Color(0.55, 0.34, 0.20), 11.0)
    draw_line(Vector2(tx, top - 96.0), bell_c + Vector2(sway, -22.0), Color(0.85, 0.80, 0.70), 4.0)
    var dome: PackedVector2Array = PackedVector2Array([bell_c + Vector2(sway - 34.0, 22.0), bell_c + Vector2(sway - 26.0, -12.0), bell_c + Vector2(sway - 10.0, -30.0), bell_c + Vector2(sway + 10.0, -30.0), bell_c + Vector2(sway + 26.0, -12.0), bell_c + Vector2(sway + 34.0, 22.0)])
    draw_colored_polygon(dome, Color(0.99, 0.80, 0.30))
    rr(Rect2(bell_c.x + sway - 38.0, bell_c.y + 18.0, 76.0, 12.0), Color(0.85, 0.62, 0.18), 6)
    circ(bell_c + Vector2(sway, 38.0), 8.0, Color(0.72, 0.50, 0.14))
    if bell_flash > 0.05:
        ring(bell_c, 58.0 + (1.0 - bell_flash) * 46.0, Color(0.99, 0.88, 0.45, bell_flash * 0.8), 5.0)
    txt("RING ME!", tx, top - 112.0, 24, Color(0.99, 0.88, 0.50), 220.0)
    var puck: Vector2 = _puck_pos()
    rr(Rect2(puck.x - 30.0, puck.y - 17.0, 60.0, 34.0), Color(0.88, 0.32, 0.30), 12)
    rr(Rect2(puck.x - 30.0, puck.y - 17.0, 60.0, 12.0), Color(0.99, 0.55, 0.48), 6)
    ring(puck, 13.0, Color(0.99, 0.88, 0.50), 4.0)
func _draw_strongman() -> void:
    var base: Vector2 = Vector2(128.0, H - 372.0)
    var bob: float = sin(time * 2.2) * 3.0
    draw_line(base + Vector2(-16.0, 58.0), base + Vector2(-24.0, 108.0), Color(0.24, 0.24, 0.42), 17.0)
    draw_line(base + Vector2(16.0, 58.0), base + Vector2(28.0, 108.0), Color(0.24, 0.24, 0.42), 17.0)
    rr(Rect2(base.x - 44.0, base.y + 102.0, 42.0, 16.0), Color(0.16, 0.12, 0.12), 7)
    rr(Rect2(base.x + 8.0, base.y + 102.0, 42.0, 16.0), Color(0.16, 0.12, 0.12), 7)
    rr(Rect2(base.x - 34.0, base.y - 6.0 + bob, 68.0, 72.0), Color(0.90, 0.36, 0.34), 20)
    for i in range(3):
        rr(Rect2(base.x - 34.0, base.y + 8.0 + bob + float(i) * 22.0, 68.0, 10.0), Color(0.96, 0.93, 0.86), 5)
    circ(base + Vector2(0.0, -38.0 + bob), 27.0, Color(0.96, 0.76, 0.58))
    draw_arc(base + Vector2(0.0, -44.0 + bob), 27.0, PI, TAU, 24, Color(0.24, 0.16, 0.12), 13.0, true)
    circ(base + Vector2(-9.0, -38.0 + bob), 3.6, Color(0.14, 0.12, 0.12))
    circ(base + Vector2(9.0, -38.0 + bob), 3.6, Color(0.14, 0.12, 0.12))
    draw_arc(base + Vector2(0.0, -30.0 + bob), 11.0, 0.25, PI - 0.25, 16, Color(0.55, 0.30, 0.20), 3.5, true)
    draw_arc(base + Vector2(-6.0, -24.0 + bob), 13.0, 0.15, PI - 0.4, 16, Color(0.24, 0.16, 0.12), 6.0, true)
    var shoulder: Vector2 = base + Vector2(30.0, 6.0 + bob)
    var arm_ang: float = -0.7 + sin(time * 2.2) * 0.08
    if state == "sweep":
        arm_ang = -2.25 + sin(time * 7.0) * 0.10
    elif state == "swing":
        var phase: float = clampf(swing_t / 1.35, 0.0, 1.0)
        if phase < 0.30:
            arm_ang = lerpf(-2.35, 0.55, phase / 0.30)
        else:
            arm_ang = lerpf(0.55, -0.7, clampf((phase - 0.30) / 0.55, 0.0, 1.0))
    var hand: Vector2 = shoulder + Vector2(cos(arm_ang), sin(arm_ang)) * 62.0
    draw_line(shoulder, hand, Color(0.96, 0.76, 0.58), 19.0)
    circ(shoulder + Vector2(cos(arm_ang), sin(arm_ang)) * 26.0, 17.0, Color(0.96, 0.76, 0.58))
    var hammer_end: Vector2 = hand + Vector2(cos(arm_ang), sin(arm_ang)) * 74.0
    draw_line(hand, hammer_end, Color(0.55, 0.36, 0.20), 10.0)
    var perp: Vector2 = Vector2(-sin(arm_ang), cos(arm_ang))
    draw_line(hammer_end - perp * 27.0, hammer_end + perp * 27.0, Color(0.42, 0.44, 0.52), 30.0)
    draw_line(hammer_end - perp * 27.0, hammer_end + perp * 27.0, Color(0.62, 0.65, 0.74), 12.0)
    draw_line(base + Vector2(-30.0, 6.0 + bob), base + Vector2(-66.0, 40.0 + bob), Color(0.96, 0.76, 0.58), 17.0)
    circ(base + Vector2(-52.0, 24.0 + bob), 16.0, Color(0.96, 0.76, 0.58))
func _draw_meter() -> void:
    var mx: float = W - 118.0
    var top: float = _track_top()
    var bottom: float = _track_bottom()
    var mh: float = bottom - top
    txt("POWER", mx + 30.0, top - 66.0, 23, Color.WHITE, 130.0)
    rr(Rect2(mx - 8.0, top - 52.0, 76.0, mh + 92.0), Color(0.12, 0.10, 0.28, 0.92), 18)
    rr_outline(Rect2(mx - 8.0, top - 52.0, 76.0, mh + 92.0), Color(0.99, 0.80, 0.42, 0.6), 18, 3)
    rr(Rect2(mx + 8.0, top, 44.0, mh), Color(0.22, 0.20, 0.36), 12)
    var gold_h: float = (1.0 - golden_threshold(round_i)) * mh
    var pulse: float = 0.75 + sin(time * 6.0) * 0.25
    rr(Rect2(mx + 8.0, top, 44.0, gold_h), Color(0.99, 0.80, 0.30, pulse), 10)
    star(Vector2(mx + 30.0, top + gold_h * 0.5), 13.0, Color(0.55, 0.36, 0.08))
    var shown: float = meter
    if state == "swing" or state == "over":
        shown = swing_power
    var fill_h: float = shown * mh
    var fill_col: Color = Color(0.99, 0.80, 0.30) if in_golden_zone(shown, round_i) else Color(0.45, 0.90, 0.80)
    if shown > 0.01:
        rr(Rect2(mx + 13.0, bottom - fill_h, 34.0, fill_h), fill_col, 9)
    var needle_y: float = bottom - fill_h
    draw_line(Vector2(mx - 2.0, needle_y), Vector2(mx + 62.0, needle_y), Color.WHITE, 5.0)
    txt("%d%%" % int(round(shown * 100.0)), mx + 30.0, bottom + 34.0, 27, Color(0.99, 0.88, 0.50), 110.0)
func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.24, 0.16, 0.44), Color(0.10, 0.08, 0.26))
    _draw_fairground()
    txt("STRONGMAN HAMMER STRIKE", W * 0.5, top_pad + 38.0, 37, Color.WHITE, W - 60.0)
    _draw_cards()
    _draw_tower()
    _draw_strongman()
    _draw_meter()
    for i in range(BELLS_TO_WIN):
        var cx: float = W * 0.5 + (float(i) - 1.0) * 56.0
        var col: Color = Color(0.99, 0.85, 0.42) if i < bells else Color(1, 1, 1, 0.26)
        star(Vector2(cx, H - 282.0), 16.0, col)
    var btn: Rect2 = _button_rect()
    var label: String = "TAP: START METER"
    var btn_col: Color = Color(0.85, 0.36, 0.32)
    if state == "sweep":
        label = "SWING!"
        btn_col = Color(0.22, 0.72, 0.42)
    elif state == "swing":
        label = "WHAM!"
        btn_col = Color(0.45, 0.42, 0.55)
    elif state == "over":
        label = "SHOW OVER"
        btn_col = Color(0.40, 0.38, 0.48)
    rr(Rect2(btn.position.x, btn.position.y + 7.0, btn.size.x, btn.size.y), Color(0, 0, 0, 0.42), 24)
    rr(btn, btn_col, 24)
    rr_outline(btn, Color(0.99, 0.88, 0.50, 0.85), 24, 4)
    txt(label, btn.get_center().x, btn.get_center().y + 17.0, 42, Color.WHITE, btn.size.x - 24.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 1.1
        circ(ppos, 6.5 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(50.0, H - 118.0, W - 100.0, 54.0)
    rr(pill, Color(0.10, 0.08, 0.30, 0.96), 15)
    rr_outline(pill, Color(0.99, 0.80, 0.42, 0.65), 15, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Golden zone: %d%% power and up this round." % int(round(golden_threshold(round_i) * 100.0))
    txt(line, W * 0.5, H - 82.0, 25, Color.WHITE, pill.size.x - 32.0)

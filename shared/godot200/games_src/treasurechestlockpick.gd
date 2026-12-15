extends "res://scripts/game_base.gd"
## Treasure Chest Lockpick - portrait dial-timing puzzle.
## Three treasure chests, three tumblers each. The lock dial
## needle sweeps around on its own; tap LOCK to stop it
## inside the golden notch and set the tumbler. Miss and you
## take a strike and the chest's tumblers reset. Six strikes
## jam the locks for good. Each chest spins faster with a
## narrower notch. Open all three chests to win.
const MAX_STRIKES: int = 6
const DIALS_PER_CHEST: int = 3
var chest_i: int = 1
var dial_i: int = 0
var strikes: int = 0
var state: String = "play"
var state_t: float = 0.0
var needle: float = 0.0
var needle_dir: float = 1.0
var notches: Array = []
var last_hit: bool = false
var chest_open: float = 0.0
var shake: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
func meta() -> Dictionary:
    return {"title": "Treasure Chest Lockpick", "tagline": "Stop the needle in the golden notch.", "howto": ["The dial needle sweeps on its own.", "Tap LOCK to stop it in the golden notch.", "Set 3 tumblers to open each chest.", "Six strikes jam the locks. Open all 3!"], "bg": Color(0.10, 0.14, 0.26), "accent": Color(0.99, 0.80, 0.32), "accent2": Color(0.45, 0.90, 0.78)}
func angle_gap(a: float, b: float) -> float:
    return absf(wrapf(a - b, -PI, PI))
func angle_in_notch(angle: float, notch: float, width: float) -> bool:
    return angle_gap(angle, notch) <= width * 0.5
func notch_width(chest_number: int) -> float:
    return 0.85 - float(clampi(chest_number, 1, 3)) * 0.15
func needle_speed(chest_number: int) -> float:
    return 1.15 + float(clampi(chest_number, 1, 3)) * 0.45
func points_for_stop(gap: float, width: float) -> int:
    if gap > width * 0.5:
        return 0
    var closeness: float = 1.0 - gap / (width * 0.5)
    return 100 + int(round(closeness * 100.0))
func start_game() -> void:
    chest_i = 1
    strikes = 0
    particles = []
    _start_chest()
    msg = "Chest 1: stop the needle in the gold!"
    msg_t = 3.2
    _update_hud()
func _start_chest() -> void:
    dial_i = 0
    state = "play"
    state_t = 0.0
    chest_open = 0.0
    shake = 0.0
    _new_notches()
    needle = rng.randf_range(0.0, TAU)
    needle_dir = 1.0
    _update_hud()
func _new_notches() -> void:
    notches = []
    for i in range(DIALS_PER_CHEST):
        notches.append(rng.randf_range(0.0, TAU))
func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("CHEST %d/3   TUMBLER %d/3   STRIKES %d/%d" % [chest_i, mini(dial_i + 1, DIALS_PER_CHEST), strikes, MAX_STRIKES])
func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)
func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-250.0, 250.0), rng.randf_range(-380.0, -60.0)), "t": 0.0, "col": col})
func _dial_center() -> Vector2:
    return Vector2(W * 0.5, top_pad + 618.0)
func _lock_rect() -> Rect2:
    return Rect2(W * 0.5 - 220.0, H - 252.0, 440.0, 98.0)
func _try_lock() -> void:
    if state != "play":
        return
    var notch: float = float(notches[dial_i])
    var width: float = notch_width(chest_i)
    var gap: float = angle_gap(needle, notch)
    last_hit = angle_in_notch(needle, notch, width)
    state = "pause"
    state_t = 0.85
    if last_hit:
        var pts: int = points_for_stop(gap, width)
        if ctx != null:
            ctx.add_score(pts)
        _sfx("coin", 1.05 + float(dial_i) * 0.12)
        _sfx("good", 1.0)
        var c: Vector2 = _dial_center()
        _burst(c + Vector2(sin(needle), -cos(needle)) * 138.0, Color(0.99, 0.85, 0.42), 24)
        if gap <= width * 0.16:
            msg = "Dead centre! Tumbler clicks. +%d points" % pts
        else:
            msg = "Tumbler set! +%d points" % pts
    else:
        strikes += 1
        shake = 0.6
        _sfx("hurt", 0.85)
        _sfx("bad", 0.9)
        msg = "CLANG! Strike %d of %d - tumblers reset." % [strikes, MAX_STRIKES]
    msg_t = 2.6
    _update_hud()
func _resolve_pause() -> void:
    if not last_hit:
        if strikes >= MAX_STRIKES:
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "THE LOCKS JAM SHUT - %d STRIKES" % strikes)
            _update_hud()
            return
        dial_i = 0
        _new_notches()
        needle_dir = -needle_dir
        state = "play"
        _update_hud()
        return
    dial_i += 1
    if dial_i >= DIALS_PER_CHEST:
        state = "open"
        state_t = 1.8
        var bonus: int = 250 * chest_i
        if ctx != null:
            ctx.add_score(bonus)
        _sfx("power", 1.15)
        _sfx("coin", 1.3)
        _burst(Vector2(W * 0.5, top_pad + 300.0), Color(0.99, 0.85, 0.42), 46)
        _burst(Vector2(W * 0.5, top_pad + 300.0), Color(0.55, 0.95, 0.85), 26)
        msg = "Chest %d springs open! Bonus +%d" % [chest_i, bonus]
        msg_t = 2.8
    else:
        needle_dir = -needle_dir
        state = "play"
    _update_hud()
func _after_open() -> void:
    if chest_i >= 3:
        state = "over"
        var bonus: int = (MAX_STRIKES - strikes) * 60
        if ctx != null:
            ctx.add_score(bonus)
            ctx.end_game(true, "ALL THREE CHESTS OPEN! BONUS +%d" % bonus)
        _update_hud()
        return
    chest_i += 1
    _start_chest()
    msg = "Chest %d: faster needle, narrower notch!" % chest_i
    msg_t = 3.0
    _sfx("power", 1.0)
    _update_hud()
func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake > 0.0:
        shake = maxf(0.0, shake - delta)
    if state == "play":
        needle = wrapf(needle + needle_dir * needle_speed(chest_i) * delta, 0.0, TAU)
    elif state == "pause":
        state_t -= delta
        if state_t <= 0.0:
            _resolve_pause()
    elif state == "open":
        chest_open = minf(1.0, chest_open + delta * 2.2)
        state_t -= delta
        if state_t <= 0.0:
            _after_open()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 620.0 * delta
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
    _try_lock()
func smoke_exercise() -> Dictionary:
    var notch_ok: bool = angle_in_notch(0.0, 0.0, 0.5)
    notch_ok = notch_ok and angle_in_notch(0.25, 0.0, 0.5)
    notch_ok = notch_ok and not angle_in_notch(0.26, 0.0, 0.5)
    notch_ok = notch_ok and angle_in_notch(0.1, TAU - 0.1, 0.5)
    notch_ok = notch_ok and not angle_in_notch(1.0, TAU - 0.1, 0.5)
    notch_ok = notch_ok and angle_in_notch(PI, PI + 0.2, 0.5)
    notch_ok = notch_ok and absf(angle_gap(0.1, TAU - 0.1) - 0.2) < 0.0001
    var width_ok: bool = absf(notch_width(1) - 0.70) < 0.0001
    width_ok = width_ok and absf(notch_width(2) - 0.55) < 0.0001
    width_ok = width_ok and absf(notch_width(3) - 0.40) < 0.0001
    width_ok = width_ok and absf(needle_speed(1) - 1.60) < 0.0001
    width_ok = width_ok and absf(needle_speed(3) - 2.50) < 0.0001
    var pts_ok: bool = points_for_stop(0.0, 0.5) == 200
    pts_ok = pts_ok and points_for_stop(0.25, 0.5) == 100
    pts_ok = pts_ok and points_for_stop(0.125, 0.5) == 150
    pts_ok = pts_ok and points_for_stop(0.30, 0.5) == 0
    var ok: bool = notch_ok and width_ok and pts_ok
    return {"ok": ok, "width_chest1": notch_width(1), "speed_chest3": needle_speed(3), "centre_points": points_for_stop(0.0, 0.5)}
func _draw_cards_hud() -> void:
    var y: float = top_pad + 52.0
    var hud: Array = [
        [Rect2(36.0, y, 196.0, 46.0), "CHEST %d / 3" % chest_i, Color(0.42, 0.28, 0.16, 0.97)],
        [Rect2(248.0, y, 224.0, 46.0), "TUMBLER %d / 3" % [mini(dial_i + 1, DIALS_PER_CHEST)], Color(0.20, 0.36, 0.44, 0.97)],
        [Rect2(488.0, y, 196.0, 46.0), "STRIKES %d / %d" % [strikes, MAX_STRIKES], Color(0.50, 0.22, 0.26, 0.97)]]
    for entry in hud:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.42), 13)
        rr(rect, col, 13)
        rr_outline(rect, Color(0.99, 0.80, 0.42, 0.55), 13, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 32.0, 25, Color.WHITE, rect.size.x - 16.0)
func _draw_cave() -> void:
    for i in range(7):
        var sx: float = 30.0 + float(i) * 108.0
        var len_h: float = 70.0 + float((i * 53) % 90)
        var spike: PackedVector2Array = PackedVector2Array([Vector2(sx, top_pad + 100.0), Vector2(sx + 34.0, top_pad + 100.0 + len_h), Vector2(sx + 68.0, top_pad + 100.0)])
        draw_colored_polygon(spike, Color(0.16, 0.20, 0.36, 0.9))
    for i in range(26):
        var px: float = 24.0 + float((i * 167) % 672)
        var py: float = top_pad + 150.0 + float((i * 131) % 700)
        var tw: float = 0.25 + sin(time * 2.8 + float(i) * 1.7) * 0.22
        circ(Vector2(px, py), 3.0, Color(0.75, 0.92, 1.0, tw))
    var floor_y: float = H - 330.0
    rr(Rect2(0.0, floor_y, W, H - floor_y), Color(0.20, 0.16, 0.26), 0)
    rr(Rect2(0.0, floor_y, W, 16.0), Color(0.32, 0.26, 0.38), 0)
    for i in range(9):
        var gx: float = 52.0 + float(i) * 80.0
        var gem_cols: Array = [Color(0.95, 0.45, 0.50), Color(0.45, 0.90, 0.80), Color(0.85, 0.60, 0.98), Color(0.99, 0.82, 0.42)]
        var gc: Color = gem_cols[i % 4]
        var gem: PackedVector2Array = PackedVector2Array([Vector2(gx, floor_y + 44.0), Vector2(gx + 13.0, floor_y + 62.0), Vector2(gx, floor_y + 82.0), Vector2(gx - 13.0, floor_y + 62.0)])
        draw_colored_polygon(gem, Color(gc.r, gc.g, gc.b, 0.75))
    for side in range(2):
        var torch_x: float = 62.0 if side == 0 else W - 62.0
        draw_line(Vector2(torch_x, top_pad + 330.0), Vector2(torch_x, top_pad + 430.0), Color(0.45, 0.30, 0.18), 12.0)
        var flame: float = sin(time * 10.0 + float(side) * 2.4) * 4.0
        circ(Vector2(torch_x + flame, top_pad + 308.0), 34.0, Color(0.99, 0.62, 0.28, 0.28))
        circ(Vector2(torch_x + flame, top_pad + 306.0), 19.0, Color(0.99, 0.72, 0.32, 0.9))
        circ(Vector2(torch_x + flame, top_pad + 312.0), 10.0, Color(0.99, 0.88, 0.50))
func _draw_chest() -> void:
    var cx: float = W * 0.5
    var shake_x: float = sin(time * 70.0) * 6.0 * shake
    cx += shake_x
    var body: Rect2 = Rect2(cx - 190.0, top_pad + 268.0, 380.0, 168.0)
    rr(Rect2(body.position.x - 14.0, body.position.y + body.size.y - 8.0, body.size.x + 28.0, 26.0), Color(0, 0, 0, 0.4), 13)
    if chest_open > 0.05:
        var glow_y: float = body.position.y - chest_open * 26.0
        circ(Vector2(cx, glow_y), 120.0 * chest_open, Color(0.99, 0.85, 0.42, 0.30 * chest_open))
        for i in range(11):
            var coin_x: float = cx - 140.0 + float(i) * 28.0
            var coin_y: float = body.position.y - 6.0 - chest_open * (18.0 + float((i * 37) % 34))
            circ(Vector2(coin_x, coin_y), 15.0, Color(0.99, 0.82, 0.36))
            ring(Vector2(coin_x, coin_y), 10.0, Color(0.82, 0.60, 0.18), 3.0)
        star(Vector2(cx, body.position.y - 52.0 * chest_open), 20.0, Color(0.99, 0.90, 0.55), time * 1.4)
    var lid_lift: float = chest_open * 92.0
    var lid: Rect2 = Rect2(cx - 190.0, top_pad + 196.0 - lid_lift, 380.0, 84.0)
    rr(lid, Color(0.48, 0.30, 0.17), 34)
    rr(Rect2(lid.position.x, lid.position.y, lid.size.x, 30.0), Color(0.60, 0.39, 0.22), 15)
    for i in range(4):
        var plank_x: float = lid.position.x + 52.0 + float(i) * 92.0
        draw_line(Vector2(plank_x, lid.position.y + 12.0), Vector2(plank_x, lid.position.y + lid.size.y - 8.0), Color(0, 0, 0, 0.22), 5.0)
    rr(body, Color(0.42, 0.26, 0.15), 20)
    for i in range(3):
        var plank_y: float = body.position.y + 44.0 + float(i) * 52.0
        draw_line(Vector2(body.position.x + 14.0, plank_y), Vector2(body.position.x + body.size.x - 14.0, plank_y), Color(0, 0, 0, 0.25), 5.0)
    for band_x in [cx - 150.0, cx + 118.0]:
        var bx: float = float(band_x)
        rr(Rect2(bx, lid.position.y + 4.0, 32.0, lid.size.y - 6.0), Color(0.72, 0.56, 0.24), 8)
        rr(Rect2(bx, body.position.y + 4.0, 32.0, body.size.y - 8.0), Color(0.72, 0.56, 0.24), 8)
        for i in range(3):
            circ(Vector2(bx + 16.0, body.position.y + 34.0 + float(i) * 54.0), 6.0, Color(0.45, 0.34, 0.14))
    rr_outline(body, Color(0.24, 0.15, 0.09), 20, 4)
    rr_outline(lid, Color(0.24, 0.15, 0.09), 34, 4)
    var lock_c: Vector2 = Vector2(cx, body.position.y + 34.0)
    rr(Rect2(lock_c.x - 38.0, lock_c.y - 30.0, 76.0, 84.0), Color(0.85, 0.66, 0.26), 16)
    rr_outline(Rect2(lock_c.x - 38.0, lock_c.y - 30.0, 76.0, 84.0), Color(0.55, 0.40, 0.12), 16, 4)
    circ(lock_c + Vector2(0.0, 2.0), 13.0, Color(0.30, 0.22, 0.10))
    rr(Rect2(lock_c.x - 6.0, lock_c.y + 6.0, 12.0, 26.0), Color(0.30, 0.22, 0.10), 6)
    for i in range(3):
        var pip_x: float = cx + (float(i) - 1.0) * 64.0
        var pip_y: float = body.position.y + body.size.y - 30.0
        var set_done: bool = i < dial_i or state == "open" or (state == "over" and chest_i >= 3)
        var pip_col: Color = Color(0.55, 0.98, 0.65) if set_done else Color(0.30, 0.24, 0.20)
        if i == dial_i and state != "open" and not set_done:
            pip_col = Color(0.99, 0.85, 0.42)
        circ(Vector2(pip_x, pip_y), 17.0, pip_col)
        ring(Vector2(pip_x, pip_y), 17.0, Color(0.99, 0.88, 0.55, 0.8), 3.0)
        txt(str(i + 1), pip_x, pip_y + 8.0, 23, Color(0.18, 0.12, 0.06), 34.0)
func _draw_dial() -> void:
    var c: Vector2 = _dial_center()
    circ(c + Vector2(0.0, 8.0), 162.0, Color(0, 0, 0, 0.42))
    circ(c, 158.0, Color(0.24, 0.22, 0.34))
    ring(c, 158.0, Color(0.85, 0.66, 0.26), 8.0)
    circ(c, 132.0, Color(0.16, 0.17, 0.28))
    for i in range(24):
        var ang: float = float(i) * TAU / 24.0
        var dirv: Vector2 = Vector2(sin(ang), -cos(ang))
        var tick_len: float = 20.0 if i % 6 == 0 else 11.0
        draw_line(c + dirv * (132.0 - tick_len), c + dirv * 130.0, Color(0.80, 0.84, 0.95, 0.65), 4.0)
    if dial_i < DIALS_PER_CHEST and state != "open":
        var notch: float = float(notches[dial_i])
        var width: float = notch_width(chest_i)
        var pulse: float = 0.80 + sin(time * 6.0) * 0.20
        draw_arc(c, 116.0, notch - width * 0.5 - PI * 0.5, notch + width * 0.5 - PI * 0.5, 40, Color(0.99, 0.80, 0.30, pulse), 30.0, true)
        var notch_p: Vector2 = c + Vector2(sin(notch), -cos(notch)) * 116.0
        star(notch_p, 15.0, Color(0.55, 0.36, 0.08))
        txt("GOLD", notch_p.x, notch_p.y - 30.0, 20, Color(0.99, 0.88, 0.50), 90.0)
    var needle_dirv: Vector2 = Vector2(sin(needle), -cos(needle))
    var needle_col: Color = Color(0.95, 0.45, 0.42)
    if state == "pause":
        needle_col = Color(0.55, 0.98, 0.65) if last_hit else Color(0.98, 0.38, 0.34)
    draw_line(c - needle_dirv * 34.0, c + needle_dirv * 126.0, needle_col, 11.0)
    var tip: PackedVector2Array = PackedVector2Array([c + needle_dirv * 142.0, c + needle_dirv * 112.0 + Vector2(-needle_dirv.y, needle_dirv.x) * 15.0, c + needle_dirv * 112.0 - Vector2(-needle_dirv.y, needle_dirv.x) * 15.0])
    draw_colored_polygon(tip, needle_col)
    circ(c, 27.0, Color(0.85, 0.66, 0.26))
    ring(c, 27.0, Color(0.55, 0.40, 0.12), 4.0)
    circ(c, 10.0, Color(0.35, 0.26, 0.10))
    for i in range(MAX_STRIKES):
        var sx: float = W * 0.5 + (float(i) - 2.5) * 44.0
        var used: bool = i < strikes
        var scol: Color = Color(0.98, 0.42, 0.38) if used else Color(1, 1, 1, 0.22)
        txt("X", sx, c.y + 196.0, 30, scol, 40.0)
func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.16, 0.20, 0.38), Color(0.07, 0.09, 0.20))
    _draw_cave()
    txt("TREASURE CHEST LOCKPICK", W * 0.5, top_pad + 38.0, 37, Color.WHITE, W - 60.0)
    _draw_cards_hud()
    _draw_chest()
    _draw_dial()
    var btn: Rect2 = _lock_rect()
    var label: String = "LOCK!"
    var btn_col: Color = Color(0.85, 0.62, 0.16)
    if state == "pause":
        label = "CLICK!" if last_hit else "CLANG!"
        btn_col = Color(0.22, 0.72, 0.42) if last_hit else Color(0.80, 0.32, 0.30)
    elif state == "open":
        label = "TREASURE!"
        btn_col = Color(0.22, 0.72, 0.42)
    elif state == "over":
        label = "LOCKED OUT"
        btn_col = Color(0.42, 0.40, 0.50)
    rr(Rect2(btn.position.x, btn.position.y + 7.0, btn.size.x, btn.size.y), Color(0, 0, 0, 0.42), 24)
    rr(btn, btn_col, 24)
    rr_outline(btn, Color(0.99, 0.88, 0.50, 0.85), 24, 4)
    txt(label, btn.get_center().x, btn.get_center().y + 17.0, 44, Color.WHITE, btn.size.x - 24.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 1.1
        circ(ppos, 6.5 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(50.0, H - 118.0, W - 100.0, 54.0)
    rr(pill, Color(0.08, 0.12, 0.30, 0.96), 15)
    rr_outline(pill, Color(0.99, 0.80, 0.42, 0.65), 15, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Centre of the gold scores 200. Miss resets tumblers."
    txt(line, W * 0.5, H - 82.0, 25, Color.WHITE, pill.size.x - 32.0)

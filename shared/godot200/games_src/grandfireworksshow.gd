extends "res://scripts/game_base.gd"
## Grand Fireworks Show - landscape timing spectacle.
## Shells launch from the harbour barges, each trailing its
## requested colour, and rise toward a glowing ring in the
## burst zone. Tap a shell while it is inside its ring:
## dead centre is PERFECT, near the edge is GOOD, and a
## mistimed tap or a shell that sails past fizzles and
## cools the crowd. Three shows, faster every time. Fill
## the finale meter with perfects and keep the crowd hot.
const PERFECT_DIST: float = 26.0
const GOOD_DIST: float = 64.0
const FINALE_GOAL: int = 12
const COLOR_NAMES: Array = ["RED", "GOLD", "TEAL", "VIOLET", "PINK", "GREEN"]
var show_i: int = 1
var crowd: int = 100
var perfects: int = 0
var goods: int = 0
var fizzles: int = 0
var shells: Array = []
var spawned: int = 0
var spawn_t: float = 0.6
var state: String = "play"
var state_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var bursts: Array = []
func meta() -> Dictionary:
    return {"title": "Grand Fireworks Show", "tagline": "Tap each shell inside its glowing ring!", "howto": ["Shells rise from the barges in bright colours.", "Tap a shell inside its ring to burst it.", "Centre is PERFECT, edge is GOOD, else fizzle.", "Survive 3 shows and keep the crowd cheering!"], "bg": Color(0.05, 0.07, 0.20), "accent": Color(0.99, 0.80, 0.36), "accent2": Color(0.95, 0.50, 0.72)}
func burst_grade(dist: float) -> String:
    if dist <= PERFECT_DIST:
        return "PERFECT"
    if dist <= GOOD_DIST:
        return "GOOD"
    return "FIZZLE"
func points_for_grade(grade: String) -> int:
    if grade == "PERFECT":
        return 200
    if grade == "GOOD":
        return 100
    return 0
func crowd_delta(grade: String) -> int:
    if grade == "PERFECT":
        return 8
    if grade == "GOOD":
        return 4
    return -18
func shell_speed(show_number: int) -> float:
    return 165.0 + float(clampi(show_number, 1, 3)) * 45.0
func shells_for_show(show_number: int) -> int:
    return 6 + clampi(show_number, 1, 3) * 2
func spawn_interval(show_number: int) -> float:
    return 1.75 - float(clampi(show_number, 1, 3)) * 0.25
func shell_color(idx: int) -> Color:
    var palette: Array = [Color(0.98, 0.42, 0.40), Color(0.99, 0.82, 0.36), Color(0.42, 0.92, 0.86), Color(0.80, 0.58, 0.98), Color(0.98, 0.55, 0.78), Color(0.55, 0.95, 0.58)]
    var col: Color = palette[absi(idx) % palette.size()]
    return col
func start_game() -> void:
    show_i = 1
    crowd = 100
    perfects = 0
    goods = 0
    fizzles = 0
    particles = []
    bursts = []
    _start_show()
    msg = "Show 1: tap each shell inside its ring!"
    msg_t = 3.4
    _update_hud()
func _start_show() -> void:
    shells = []
    spawned = 0
    spawn_t = 0.7
    state = "play"
    state_t = 0.0
    _update_hud()
func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("SHOW %d/3   CROWD %d%%   FINALE %d/%d   SHELLS %d/%d" % [show_i, crowd, mini(perfects, FINALE_GOAL), FINALE_GOAL, spawned, shells_for_show(show_i)])
func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)
func _band_y() -> float:
    return top_pad + 196.0
func _launch_y() -> float:
    return H - 118.0
func _spawn_shell() -> void:
    var barges: Array = [250.0, 500.0, 780.0, 1030.0]
    var bx: float = float(barges[rng.randi_range(0, barges.size() - 1)])
    bx += rng.randf_range(-46.0, 46.0)
    var col_idx: int = rng.randi_range(0, COLOR_NAMES.size() - 1)
    shells.append({"pos": Vector2(bx, _launch_y()), "col_idx": col_idx, "trail_t": 0.0, "phase": rng.randf_range(0.0, TAU)})
    spawned += 1
    _sfx("power", 0.65)
    _update_hud()
func _explode(pos: Vector2, col: Color, count: int, speed: float) -> void:
    for i in range(count):
        var ang: float = float(i) * TAU / float(count) + rng.randf_range(-0.08, 0.08)
        var vel: Vector2 = Vector2(cos(ang), sin(ang)) * speed * rng.randf_range(0.55, 1.05)
        particles.append({"pos": pos, "vel": vel, "t": 0.0, "col": col, "life": rng.randf_range(0.85, 1.35)})
    bursts.append({"pos": pos, "t": 0.0, "col": col})
func _apply_grade(grade: String, pos: Vector2, col_idx: int) -> void:
    var pts: int = points_for_grade(grade)
    crowd = clampi(crowd + crowd_delta(grade), 0, 100)
    if grade == "PERFECT":
        perfects += 1
        _explode(pos, shell_color(col_idx), 44, 300.0)
        _explode(pos, Color(1, 1, 1), 18, 190.0)
        _sfx("coin", 1.2)
        _sfx("hit", 1.25)
        msg = "PERFECT %s burst! +%d - finale %d/%d" % [str(COLOR_NAMES[col_idx]), pts, mini(perfects, FINALE_GOAL), FINALE_GOAL]
    elif grade == "GOOD":
        goods += 1
        _explode(pos, shell_color(col_idx), 30, 235.0)
        _sfx("good", 1.0)
        _sfx("hit", 1.0)
        msg = "Good %s burst! +%d points" % [str(COLOR_NAMES[col_idx]), pts]
    else:
        fizzles += 1
        _explode(pos, Color(0.62, 0.62, 0.68), 14, 110.0)
        _sfx("bad", 0.85)
        _sfx("hurt", 0.8)
        msg = "Fizzle... the crowd cools to %d%%." % crowd
    if ctx != null and pts > 0:
        ctx.add_score(pts)
    msg_t = 2.4
    if crowd <= 0 and state == "play":
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "THE CROWD DRIFTS HOME - SHOW OVER")
    _update_hud()
func _tap_at(p: Vector2) -> void:
    if state != "play":
        return
    var best_i: int = -1
    var best_dist: float = 96.0
    for i in range(shells.size()):
        var shell: Dictionary = shells[i]
        var pos: Vector2 = shell["pos"]
        var d: float = p.distance_to(pos)
        if d < best_dist:
            best_dist = d
            best_i = i
    if best_i < 0:
        _sfx("tap", 0.7)
        return
    var chosen: Dictionary = shells[best_i]
    var pos2: Vector2 = chosen["pos"]
    var ring_center: Vector2 = Vector2(pos2.x, _band_y())
    var grade: String = burst_grade(pos2.distance_to(ring_center))
    shells.remove_at(best_i)
    _apply_grade(grade, pos2, int(chosen["col_idx"]))
func _show_finished() -> void:
    if show_i >= 3:
        state = "over"
        var bonus: int = crowd * 5 + mini(perfects, FINALE_GOAL) * 50
        if perfects >= FINALE_GOAL:
            bonus += 500
        if ctx != null:
            ctx.add_score(bonus)
            ctx.end_game(true, "GRAND FINALE! CROWD BONUS +%d" % bonus)
        for i in range(5):
            var bx: float = 200.0 + float(i) * 220.0
            _explode(Vector2(bx, _band_y() + rng.randf_range(-50.0, 50.0)), shell_color(i), 40, 290.0)
        _sfx("win")
    else:
        state = "between"
        state_t = 2.0
        _sfx("power", 1.15)
        msg = "Show %d complete! The barges reload..." % show_i
        msg_t = 2.6
    _update_hud()
func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "play":
        if spawned < shells_for_show(show_i):
            spawn_t -= delta
            if spawn_t <= 0.0:
                _spawn_shell()
                spawn_t = spawn_interval(show_i)
        var kept_shells: Array = []
        for entry in shells:
            var shell: Dictionary = entry
            var pos: Vector2 = shell["pos"]
            pos.y -= shell_speed(show_i) * delta
            pos.x += sin(time * 3.2 + float(shell["phase"])) * 7.0 * delta
            shell["pos"] = pos
            shell["trail_t"] = float(shell["trail_t"]) + delta
            if float(shell["trail_t"]) > 0.05:
                shell["trail_t"] = 0.0
                particles.append({"pos": pos + Vector2(rng.randf_range(-5.0, 5.0), 14.0), "vel": Vector2(rng.randf_range(-24.0, 24.0), rng.randf_range(30.0, 80.0)), "t": 0.0, "col": shell_color(int(shell["col_idx"])), "life": 0.45})
            if pos.y < _band_y() - GOOD_DIST - 34.0:
                _apply_grade("FIZZLE", pos, int(shell["col_idx"]))
                if state != "play":
                    kept_shells = []
                    break
            else:
                kept_shells.append(shell)
        if state == "play":
            shells = kept_shells
            if spawned >= shells_for_show(show_i) and shells.is_empty():
                _show_finished()
    elif state == "between":
        state_t -= delta
        if state_t <= 0.0:
            show_i += 1
            crowd = mini(100, crowd + 12)
            _start_show()
            msg = "Show %d: faster shells! Crowd +12." % show_i
            msg_t = 3.0
            _update_hud()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 300.0 * delta
        vel *= 1.0 - 0.55 * delta
        d["vel"] = vel
        var pos2: Vector2 = d["pos"]
        d["pos"] = pos2 + vel * delta
        if float(d["t"]) < float(d["life"]):
            kept.append(d)
    particles = kept
    var kept_bursts: Array = []
    for entry2 in bursts:
        var b: Dictionary = entry2
        b["t"] = float(b["t"]) + delta
        if float(b["t"]) < 0.55:
            kept_bursts.append(b)
    bursts = kept_bursts
    queue_redraw()
func handle_input(event: InputEvent) -> void:
    if is_press(event):
        _tap_at(press_pos(event))
func smoke_exercise() -> Dictionary:
    var grade_ok: bool = burst_grade(0.0) == "PERFECT"
    grade_ok = grade_ok and burst_grade(26.0) == "PERFECT"
    grade_ok = grade_ok and burst_grade(26.5) == "GOOD"
    grade_ok = grade_ok and burst_grade(64.0) == "GOOD"
    grade_ok = grade_ok and burst_grade(64.5) == "FIZZLE"
    grade_ok = grade_ok and burst_grade(300.0) == "FIZZLE"
    var pts_ok: bool = points_for_grade("PERFECT") == 200
    pts_ok = pts_ok and points_for_grade("GOOD") == 100
    pts_ok = pts_ok and points_for_grade("FIZZLE") == 0
    pts_ok = pts_ok and crowd_delta("PERFECT") == 8
    pts_ok = pts_ok and crowd_delta("GOOD") == 4
    pts_ok = pts_ok and crowd_delta("FIZZLE") == -18
    var show_ok: bool = absf(shell_speed(1) - 210.0) < 0.0001
    show_ok = show_ok and absf(shell_speed(2) - 255.0) < 0.0001
    show_ok = show_ok and absf(shell_speed(3) - 300.0) < 0.0001
    show_ok = show_ok and shells_for_show(1) == 8
    show_ok = show_ok and shells_for_show(2) == 10
    show_ok = show_ok and shells_for_show(3) == 12
    show_ok = show_ok and absf(spawn_interval(1) - 1.50) < 0.0001
    show_ok = show_ok and absf(spawn_interval(3) - 1.00) < 0.0001
    var ok: bool = grade_ok and pts_ok and show_ok
    return {"ok": ok, "grade_centre": burst_grade(0.0), "speed_show3": shell_speed(3), "shells_show3": shells_for_show(3)}
func _draw_cards_hud() -> void:
    var y: float = top_pad + 52.0
    var hud: Array = [
        [Rect2(40.0, y, 252.0, 44.0), "SHOW %d / 3" % show_i, Color(0.34, 0.22, 0.52, 0.97)],
        [Rect2(308.0, y, 400.0, 44.0), "", Color(0.18, 0.36, 0.48, 0.97)],
        [Rect2(724.0, y, 252.0, 44.0), "", Color(0.48, 0.26, 0.42, 0.97)],
        [Rect2(992.0, y, 248.0, 44.0), "SHELLS %d / %d" % [spawned, shells_for_show(show_i)], Color(0.22, 0.40, 0.34, 0.97)]]
    for entry in hud:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.42), 13)
        rr(rect, col, 13)
        rr_outline(rect, Color(0.99, 0.80, 0.42, 0.5), 13, 3)
        if str(e[1]) != "":
            txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 31.0, 25, Color.WHITE, rect.size.x - 16.0)
    txt_left("CROWD", 326.0, y + 30.0, 22, Color.WHITE)
    var crowd_bar: Rect2 = Rect2(414.0, y + 13.0, 220.0, 19.0)
    rr(crowd_bar, Color(1, 1, 1, 0.20), 9)
    var crowd_col: Color = Color(0.55, 0.95, 0.62) if crowd > 35 else Color(0.98, 0.45, 0.40)
    rr(Rect2(crowd_bar.position.x, crowd_bar.position.y, crowd_bar.size.x * clampf(float(crowd) / 100.0, 0.0, 1.0), crowd_bar.size.y), crowd_col, 9)
    txt("%d%%" % crowd, crowd_bar.position.x + 110.0, y + 29.0, 18, Color(0.08, 0.12, 0.18), 90.0)
    txt_left("FINALE", 740.0, y + 30.0, 22, Color.WHITE)
    var fin_bar: Rect2 = Rect2(830.0, y + 13.0, 102.0, 19.0)
    rr(fin_bar, Color(1, 1, 1, 0.20), 9)
    rr(Rect2(fin_bar.position.x, fin_bar.position.y, fin_bar.size.x * clampf(float(perfects) / float(FINALE_GOAL), 0.0, 1.0), fin_bar.size.y), Color(0.99, 0.82, 0.38), 9)
    txt("%d/%d" % [mini(perfects, FINALE_GOAL), FINALE_GOAL], 886.0, y + 29.0, 17, Color(0.16, 0.10, 0.04), 80.0)
func _draw_harbour() -> void:
    for i in range(70):
        var px: float = 24.0 + float((i * 211) % 1232)
        var py: float = top_pad - 40.0 + float((i * 83) % 400)
        var tw: float = 0.28 + sin(time * 2.7 + float(i) * 1.35) * 0.24
        circ(Vector2(px, py), 2.6, Color(1, 1, 1, tw))
    circ(Vector2(1164.0, top_pad + 6.0), 30.0, Color(0.94, 0.95, 0.98, 0.95))
    circ(Vector2(1151.0, top_pad - 3.0), 25.0, Color(0.09, 0.11, 0.30))
    var band_y: float = _band_y()
    rr(Rect2(60.0, band_y - GOOD_DIST, W - 120.0, GOOD_DIST * 2.0), Color(0.99, 0.85, 0.45, 0.07), 20)
    for i in range(26):
        var dx: float = 80.0 + float(i) * 46.0
        draw_line(Vector2(dx, band_y), Vector2(dx + 26.0, band_y), Color(0.99, 0.88, 0.50, 0.45), 3.5)
    txt("BURST ZONE", 140.0, band_y - GOOD_DIST - 14.0, 21, Color(0.99, 0.88, 0.50, 190.0))
    var shore_y: float = H - 104.0
    var heights: Array = [64.0, 96.0, 74.0, 118.0, 84.0, 104.0, 70.0, 92.0, 122.0, 78.0, 100.0, 66.0]
    for i in range(heights.size()):
        var bw: float = 94.0
        var bx: float = 18.0 + float(i) * 104.0
        var bh: float = float(heights[i])
        rr(Rect2(bx, shore_y - bh, bw, bh), Color(0.10, 0.12, 0.24), 6)
        for wy in range(int(bh / 26.0)):
            for wx in range(3):
                var lit: bool = (i * 5 + wy * 3 + wx) % 4 != 0
                var win_col: Color = Color(0.99, 0.84, 0.46, 0.85) if lit else Color(0.18, 0.22, 0.36)
                rr(Rect2(bx + 13.0 + float(wx) * 27.0, shore_y - bh + 12.0 + float(wy) * 25.0, 15.0, 16.0), win_col, 3)
    rr(Rect2(0.0, shore_y, W, H - shore_y), Color(0.07, 0.16, 0.30), 0)
    for i in range(30):
        var rx: float = 30.0 + float((i * 173) % 1220)
        var ry: float = shore_y + 14.0 + float((i * 37) % 66)
        var shimmer: float = 0.16 + sin(time * 3.4 + float(i) * 1.9) * 0.12
        draw_line(Vector2(rx, ry), Vector2(rx + 34.0, ry), Color(0.65, 0.85, 1.0, shimmer), 3.0)
    for entry in bursts:
        var b: Dictionary = entry
        var bpos: Vector2 = b["pos"]
        var bcol: Color = b["col"]
        var bt: float = float(b["t"]) / 0.55
        ring(Vector2(bpos.x, shore_y + 34.0), 26.0 + bt * 60.0, Color(bcol.r, bcol.g, bcol.b, (1.0 - bt) * 0.35), 4.0)
    var barges: Array = [250.0, 500.0, 780.0, 1030.0]
    for entry2 in barges:
        var bx2: float = float(entry2)
        var bob: float = sin(time * 1.8 + bx2 * 0.01) * 3.0
        var hull: PackedVector2Array = PackedVector2Array([Vector2(bx2 - 78.0, shore_y + 18.0 + bob), Vector2(bx2 + 78.0, shore_y + 18.0 + bob), Vector2(bx2 + 56.0, shore_y + 46.0 + bob), Vector2(bx2 - 56.0, shore_y + 46.0 + bob)])
        draw_colored_polygon(hull, Color(0.32, 0.22, 0.16))
        rr(Rect2(bx2 - 70.0, shore_y + 8.0 + bob, 140.0, 14.0), Color(0.48, 0.34, 0.22), 6)
        for m in range(3):
            var mx: float = bx2 - 40.0 + float(m) * 40.0
            rr(Rect2(mx - 11.0, shore_y - 30.0 + bob, 22.0, 40.0), Color(0.42, 0.45, 0.55), 6)
            circ(Vector2(mx, shore_y - 30.0 + bob), 11.0, Color(0.20, 0.22, 0.30))
        circ(Vector2(bx2 + 62.0, shore_y - 6.0 + bob), 5.0, Color(0.99, 0.72, 0.36, 0.6 + sin(time * 5.0 + bx2) * 0.35))
func _draw_shells() -> void:
    var band_y: float = _band_y()
    for entry in shells:
        var shell: Dictionary = entry
        var pos: Vector2 = shell["pos"]
        var col: Color = shell_color(int(shell["col_idx"]))
        var ring_center: Vector2 = Vector2(pos.x, band_y)
        var dist: float = pos.distance_to(ring_center)
        var grade: String = burst_grade(dist)
        var ring_col: Color = Color(col.r, col.g, col.b, 0.55)
        if grade == "PERFECT":
            ring_col = Color(1, 1, 1, 0.95)
        elif grade == "GOOD":
            ring_col = Color(col.r, col.g, col.b, 0.95)
        ring(ring_center, GOOD_DIST, ring_col, 5.0)
        ring(ring_center, PERFECT_DIST, Color(1, 1, 1, 0.55 if grade != "PERFECT" else 0.95), 3.5)
        draw_line(Vector2(pos.x, pos.y + 18.0), Vector2(pos.x, band_y + GOOD_DIST), Color(col.r, col.g, col.b, 0.20), 3.0)
        circ(pos, 30.0, Color(col.r, col.g, col.b, 0.28))
        circ(pos, 21.0, col)
        circ(pos + Vector2(-7.0, -7.0), 7.0, Color(1, 1, 1, 0.85))
        star(pos, 12.0, Color(1, 1, 1, 0.9), time * 2.4)
        var tag: Rect2 = Rect2(pos.x - 52.0, pos.y + 30.0, 104.0, 30.0)
        rr(tag, Color(0.08, 0.10, 0.26, 0.88), 9)
        rr_outline(tag, Color(col.r, col.g, col.b, 0.9), 9, 2)
        txt(str(COLOR_NAMES[int(shell["col_idx"])]), pos.x, pos.y + 52.0, 20, Color.WHITE, 98.0)
        if grade == "PERFECT":
            txt("NOW!", ring_center.x, ring_center.y - GOOD_DIST - 16.0, 26, Color(1, 1, 1), 120.0)
func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.11, 0.14, 0.36), Color(0.04, 0.06, 0.18))
    _draw_harbour()
    txt("GRAND FIREWORKS SHOW", W * 0.5, top_pad + 38.0, 38, Color.WHITE, W - 120.0)
    _draw_cards_hud()
    _draw_shells()
    for entry in bursts:
        var b: Dictionary = entry
        var bpos: Vector2 = b["pos"]
        var bcol: Color = b["col"]
        var bt: float = float(b["t"]) / 0.55
        ring(bpos, 24.0 + bt * 120.0, Color(bcol.r, bcol.g, bcol.b, (1.0 - bt) * 0.75), 6.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / float(pd["life"])
        circ(ppos, 5.5 * a + 1.6, Color(pcol.r, pcol.g, pcol.b, a))
    for i in range(3):
        var cx: float = W * 0.5 + (float(i) - 1.0) * 54.0
        var col: Color = Color(0.99, 0.85, 0.42) if i < show_i - 1 or state == "over" else Color(1, 1, 1, 0.26)
        if i == show_i - 1 and state != "over":
            col = Color(0.95, 0.55, 0.78)
        star(Vector2(cx, H - 128.0), 14.0, col)
    var pill: Rect2 = Rect2(W * 0.5 - 360.0, H - 108.0, 720.0, 56.0)
    rr(pill, Color(0.08, 0.10, 0.30, 0.96), 15)
    rr_outline(pill, Color(0.99, 0.80, 0.42, 0.65), 15, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "White ring centre = PERFECT. Do not tap too early!"
    txt(line, W * 0.5, H - 71.0, 25, Color.WHITE, pill.size.x - 36.0)

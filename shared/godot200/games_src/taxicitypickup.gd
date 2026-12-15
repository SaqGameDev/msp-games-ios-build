extends "res://scripts/game_base.gd"
## Taxi City Pickup — landscape driving management. Tap a neighbouring
## street cell (or swipe) to drive the taxi around the city blocks.
## Pick up the waiting passenger, then drive them to the matching flag.
## Fares grow with trip distance. Deliver 6 fares in a 100-second shift
## to win early; 4 or more when the clock runs out also wins.

const COLS: int = 9
const ROWS: int = 6
const SHIFT_TIME: float = 100.0
const QUOTA: int = 6
const BUILDINGS: Array = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(6, 2), Vector2i(1, 4), Vector2i(7, 4), Vector2i(5, 0)]
const RIDER_COLS: Array = [Color(0.95, 0.45, 0.75), Color(0.35, 0.85, 0.90), Color(0.99, 0.62, 0.28), Color(0.62, 0.90, 0.45),
    Color(0.78, 0.62, 0.98), Color(0.98, 0.85, 0.35)]

var taxi: Vector2i = Vector2i(4, 5)
var facing: Vector2i = Vector2i(0, -1)
var passenger: Vector2i = Vector2i(0, 0)
var destination: Vector2i = Vector2i(8, 5)
var rider_col: int = 0
var carrying: bool = false
var fare: int = 0
var delivered: int = 0
var earned: int = 0
var time_left: float = SHIFT_TIME
var last_whole: int = 100
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var press_start: Vector2 = Vector2.ZERO
var has_press: bool = false
var bump_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Taxi City Pickup", "tagline": "Six fares before the shift clock runs out!",
        "howto": ["Tap a street next to the taxi, or swipe.", "Drive to the passenger to pick them up.",
            "Then drive to their matching flag.", "Longer trips pay bigger fares!"],
        "bg": Color(0.13, 0.18, 0.34), "accent": Color(0.99, 0.82, 0.25), "accent2": Color(0.45, 0.88, 0.95)}

func start_game() -> void:
    taxi = Vector2i(4, 5)
    facing = Vector2i(0, -1)
    carrying = false
    delivered = 0
    earned = 0
    time_left = SHIFT_TIME
    last_whole = int(SHIFT_TIME)
    state = "play"
    particles = []
    has_press = false
    bump_t = 0.0
    rider_col = 0
    _spawn_rider()
    msg = "New fare waiting - drive to the passenger!"
    msg_t = 3.2
    _update_hud()

func _cell_size() -> float:
    return minf((W - 400.0) / float(COLS), (H - top_pad - 150.0) / float(ROWS))

func _origin() -> Vector2:
    var cs: float = _cell_size()
    return Vector2(36.0, top_pad + 26.0 + maxf(0.0, (H - top_pad - 150.0 - cs * float(ROWS)) * 0.5))

func _cell_rect(c: int, r: int) -> Rect2:
    var cs: float = _cell_size()
    var o: Vector2 = _origin()
    return Rect2(o.x + float(c) * cs, o.y + float(r) * cs, cs, cs)

func _panel_rect() -> Rect2:
    var cs: float = _cell_size()
    var o: Vector2 = _origin()
    var x: float = o.x + cs * float(COLS) + 26.0
    return Rect2(x, o.y, W - x - 30.0, cs * float(ROWS))

func _is_building(cell: Vector2i) -> bool:
    for b in BUILDINGS:
        var bc: Vector2i = b
        if bc == cell:
            return true
    return false

func _free_cells() -> Array:
    var out: Array = []
    for r in range(ROWS):
        for c in range(COLS):
            var cell: Vector2i = Vector2i(c, r)
            if not _is_building(cell):
                out.append(cell)
    return out

func _bfs_path_from(start: Vector2i, goal: Vector2i) -> Array:
    var prev: Dictionary = {}
    var queue: Array = [start]
    prev[start.y * COLS + start.x] = -1
    var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
    var found: bool = start == goal
    while queue.size() > 0 and not found:
        var cur: Vector2i = queue.pop_front()
        for d in dirs:
            var dir: Vector2i = d
            var nxt: Vector2i = cur + dir
            if nxt.x < 0 or nxt.y < 0 or nxt.x >= COLS or nxt.y >= ROWS:
                continue
            if _is_building(nxt):
                continue
            var ni: int = nxt.y * COLS + nxt.x
            if prev.has(ni):
                continue
            prev[ni] = cur.y * COLS + cur.x
            if nxt == goal:
                found = true
                break
            queue.append(nxt)
    var path: Array = []
    if not found:
        return path
    var cur_i: int = goal.y * COLS + goal.x
    var start_i: int = start.y * COLS + start.x
    while cur_i != start_i and cur_i >= 0:
        var p_i: int = int(prev[cur_i])
        if p_i < 0:
            break
        path.push_front(Vector2i(cur_i % COLS, cur_i / COLS) - Vector2i(p_i % COLS, p_i / COLS))
        cur_i = p_i
    return path

func _spawn_rider() -> void:
    var free: Array = _free_cells()
    passenger = taxi
    destination = taxi
    var guard: int = 0
    while guard < 200:
        guard += 1
        var p_cell: Vector2i = free[rng.randi_range(0, free.size() - 1)]
        var d_cell: Vector2i = free[rng.randi_range(0, free.size() - 1)]
        if p_cell == taxi or d_cell == p_cell:
            continue
        var trip: int = _bfs_path_from(p_cell, d_cell).size()
        if trip < 5:
            continue
        passenger = p_cell
        destination = d_cell
        fare = 60 + trip * 18
        return
    passenger = Vector2i(0, 0)
    destination = Vector2i(8, 5)
    fare = 60 + _bfs_path_from(passenger, destination).size() * 18

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("FARES %d/%d   TIME %d   $%d" % [delivered, QUOTA, maxi(0, int(ceil(time_left))), earned])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-210, 210), rng.randf_range(-330, -70)), "t": 0.0, "col": col})

func try_move(dir: Vector2i) -> bool:
    if state != "play":
        return false
    var target: Vector2i = taxi + dir
    if target.x < 0 or target.y < 0 or target.x >= COLS or target.y >= ROWS:
        bump_t = 0.25
        _sfx("ui", 0.65)
        return false
    if _is_building(target):
        bump_t = 0.25
        _sfx("hit", 0.7)
        msg = "City block in the way!"
        msg_t = 1.4
        return false
    taxi = target
    facing = dir
    _sfx("tap", 0.85)
    var center: Vector2 = _cell_rect(taxi.x, taxi.y).get_center()
    if not carrying and taxi == passenger:
        carrying = true
        _sfx("pop", 1.15)
        _burst(center, Color(0.99, 0.85, 0.40), 16)
        msg = "Passenger aboard! Drive to the flag - fare $%d." % fare
        msg_t = 2.6
    elif carrying and taxi == destination:
        carrying = false
        delivered += 1
        earned += fare
        if ctx != null:
            ctx.add_score(fare)
        var col: Color = RIDER_COLS[rider_col]
        _burst(center, col, 28)
        _sfx("coin", 1.0 + float(delivered) * 0.05)
        if delivered >= QUOTA:
            state = "over"
            if ctx != null:
                ctx.add_score(int(time_left) * 5)
                ctx.end_game(true, "SHIFT STAR - %d FARES, $%d EARNED!" % [ delivered, earned])
            _sfx("win")
        else:
            msg = "Fare paid $%d! %d of %d done." % [fare, delivered, QUOTA]
            msg_t = 2.4
            rider_col = (rider_col + 1) % RIDER_COLS.size()
            _spawn_rider()
    _update_hud()
    return true

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    for r in range(ROWS):
        for c in range(COLS):
            if _cell_rect(c, r).has_point(p):
                var d: Vector2i = Vector2i(c, r) - taxi
                if absi(d.x) + absi(d.y) == 1:
                    return try_move(d)
                if d == Vector2i.ZERO:
                    return false
                msg = "The taxi drives one street at a time!"
                msg_t = 1.6
                _sfx("ui", 0.7)
                return false
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if bump_t > 0.0:
        bump_t -= delta
    if state == "play":
        time_left -= delta
        var whole: int = int(ceil(time_left))
        if whole != last_whole:
            last_whole = whole
            _update_hud()
            if whole == 10:
                msg = "10 seconds left on the shift!"
                msg_t = 2.0
                _sfx("ui", 1.2)
        if time_left <= 0.0:
            time_left = 0.0
            state = "over"
            _update_hud()
            if delivered >= 4:
                _sfx("win")
                if ctx != null:
                    ctx.end_game(true, "SHIFT DONE - %d FARES, $%d EARNED!" % [ delivered, earned])
            else:
                _sfx("lose")
                if ctx != null:
                    ctx.end_game(false, "SHIFT OVER - ONLY %d FARES" % delivered)
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 540.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.9:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        press_start = press_pos(event)
        has_press = true
    elif is_release(event) and has_press:
        has_press = false
        var delta_p: Vector2 = press_pos(event) - press_start
        if delta_p.length() > 44.0:
            if absf(delta_p.x) > absf(delta_p.y):
                try_move(Vector2i(1 if delta_p.x > 0.0 else -1, 0))
            else:
                try_move(Vector2i(0, 1 if delta_p.y > 0.0 else -1))
        else:
            tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    var before: int = delivered
    var steps: int = 0
    while delivered <= before and steps < 90 and state == "play":
        var goal: Vector2i = destination if carrying else passenger
        var path: Array = _bfs_path_from(taxi, goal)
        if path.is_empty():
            break
        var step: Vector2i = path[0]
        if not try_move(step):
            break
        steps += 1
    return {"ok": delivered > before, "delivered": delivered, "earned": earned, "steps": steps}

func _draw_person(center: Vector2, cs: float, col: Color) -> void:
    var bob: float = sin(time * 5.0) * 3.0
    var c: Vector2 = center + Vector2(0, bob)
    circ(c + Vector2(0, cs * 0.34), cs * 0.20, Color(0, 0, 0, 0.25))
    # legs, body, head, waving arm
    draw_line(c + Vector2(-cs * 0.08, cs * 0.12), c + Vector2(-cs * 0.13, cs * 0.34), Color(0.22, 0.26, 0.40), 7.0)
    draw_line(c + Vector2(cs * 0.08, cs * 0.12), c + Vector2(cs * 0.13, cs * 0.34), Color(0.22, 0.26, 0.40), 7.0)
    rr(Rect2(c.x - cs * 0.16, c.y - cs * 0.14, cs * 0.32, cs * 0.30), col, 9)
    circ(c + Vector2(0, -cs * 0.28), cs * 0.15, Color(0.98, 0.80, 0.62))
    var wave: float = sin(time * 7.0) * cs * 0.10
    draw_line(c + Vector2(cs * 0.15, -cs * 0.08), c + Vector2(cs * 0.34, -cs * 0.34 + wave), Color(0.98, 0.80, 0.62), 7.0)
    draw_line(c + Vector2(-cs * 0.15, -cs * 0.08), c + Vector2(-cs * 0.28, cs * 0.10), Color(0.98, 0.80, 0.62), 7.0)

func _draw_flag(center: Vector2, cs: float, col: Color) -> void:
    var base: Vector2 = center + Vector2(-cs * 0.10, cs * 0.36)
    circ(base + Vector2(cs * 0.10, 0), cs * 0.22, Color(0, 0, 0, 0.22))
    draw_line(base, base + Vector2(0, -cs * 0.72), Color(0.92, 0.92, 0.95), 6.0)
    var flap: float = sin(time * 6.0) * cs * 0.05
    var flag: PackedVector2Array = PackedVector2Array([ base + Vector2(0, -cs * 0.72), base + Vector2(cs * 0.48, -cs * 0.60 + flap),
        base + Vector2(0, -cs * 0.44)])
    draw_colored_polygon(flag, col)
    circ(base + Vector2(0, -cs * 0.74), 6.0, Color(0.99, 0.85, 0.40))

func _draw_taxi(center: Vector2, cs: float) -> void:
    var f: Vector2 = Vector2(facing)
    var perp: Vector2 = Vector2(-f.y, f.x)
    var shake: float = sin(time * 42.0) * 2.0 if bump_t > 0.0 else 0.0
    var c: Vector2 = center + perp * shake
    circ(c + Vector2(0, cs * 0.30), cs * 0.36, Color(0, 0, 0, 0.28))
    var body: PackedVector2Array = PackedVector2Array([ c + f * cs * 0.44 - perp * cs * 0.30, c + f * cs * 0.44 + perp * cs * 0.30,
        c - f * cs * 0.44 + perp * cs * 0.30, c - f * cs * 0.44 - perp * cs * 0.30])
    draw_colored_polygon(body, Color(0.99, 0.80, 0.22))
    var cab: PackedVector2Array = PackedVector2Array([ c + f * cs * 0.20 - perp * cs * 0.26, c + f * cs * 0.20 + perp * cs * 0.26,
        c - f * cs * 0.24 + perp * cs * 0.26, c - f * cs * 0.24 - perp * cs * 0.26])
    draw_colored_polygon(cab, Color(0.30, 0.48, 0.66))
    var glass: PackedVector2Array = PackedVector2Array([ c + f * cs * 0.16 - perp * cs * 0.20, c + f * cs * 0.16 + perp * cs * 0.20,
        c + f * cs * 0.02 + perp * cs * 0.20, c + f * cs * 0.02 - perp * cs * 0.20])
    draw_colored_polygon(glass, Color(0.78, 0.90, 1.0))
    if carrying:
        var col: Color = RIDER_COLS[rider_col]
        circ(c - f * cs * 0.12, cs * 0.13, col)
        circ(c - f * cs * 0.12, cs * 0.09, Color(0.98, 0.80, 0.62))
    # checker stripe
    for i in range(4):
        var along: float = -0.36 + float(i) * 0.24
        var sq_col: Color = Color(0.16, 0.16, 0.20) if i % 2 == 0 else Color(0.96, 0.96, 0.96)
        var sq: PackedVector2Array = PackedVector2Array([ c + f * cs * along + perp * cs * 0.24,
            c + f * cs * (along + 0.22) + perp * cs * 0.24, c + f * cs * (along + 0.22) + perp * cs * 0.31,
            c + f * cs * along + perp * cs * 0.31])
        draw_colored_polygon(sq, sq_col)
    for s1 in [-1.0, 1.0]:
        var side: float = s1
        circ(c + f * cs * 0.28 + perp * side * cs * 0.32, cs * 0.11, Color(0.15, 0.15, 0.18))
        circ(c - f * cs * 0.28 + perp * side * cs * 0.32, cs * 0.11, Color(0.15, 0.15, 0.18))
    # roof sign
    var sign_c: Vector2 = c - f * cs * 0.02
    rr(Rect2(sign_c.x - 30, sign_c.y - 15, 60, 30), Color(0.16, 0.16, 0.20) if carrying else Color(0.99, 0.92, 0.55), 7)
    txt("TAXI", sign_c.x, sign_c.y + 8, 21, Color(0.99, 0.85, 0.40) if carrying else Color(0.20, 0.18, 0.10), 60)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.20, 0.28, 0.50), Color(0.36, 0.44, 0.66))
    var cs: float = _cell_size()
    var o: Vector2 = _origin()
    rr(Rect2(o.x - 16, o.y - 16, cs * COLS + 32, cs * ROWS + 32), Color(0.52, 0.56, 0.62), 18)
    rr_outline(Rect2(o.x - 16, o.y - 16, cs * COLS + 32, cs * ROWS + 32), Color(0.99, 0.82, 0.25), 18, 4)
    for r in range(ROWS):
        for c in range(COLS):
            var rect: Rect2 = _cell_rect(c, r)
            var inner: Rect2 = Rect2(rect.position.x + 2, rect.position.y + 2, cs - 4, cs - 4)
            if _is_building(Vector2i(c, r)):
                var hue_i: int = (c * 3 + r * 5) % 4
                var bcols: Array = [Color(0.62, 0.50, 0.58), Color(0.50, 0.58, 0.70), Color(0.66, 0.58, 0.46),
                    Color(0.52, 0.66, 0.60)]
                var bcol: Color = bcols[hue_i]
                rr(Rect2(inner.position.x + 3, inner.position.y + 6, inner.size.x, inner.size.y), Color(0, 0, 0, 0.25), 10)
                rr(inner, bcol, 10)
                rr(Rect2(inner.position.x + 8, inner.position.y + 8, inner.size.x - 16, cs * 0.20),
                    Color(bcol.r * 0.75, bcol.g * 0.75, bcol.b * 0.75), 7)
                for wy in range(2):
                    for wx in range(3):
                        var lit: bool = (c + r + wx * 2 + wy) % 3 != 0
                        rr(Rect2(inner.position.x + 12 + float(wx) * cs * 0.30,
                            inner.position.y + cs * 0.40 + float(wy) * cs * 0.28, cs * 0.20, cs * 0.18),
                            Color(0.99, 0.88, 0.55) if lit
                            else Color(0.34, 0.42, 0.55), 4)
            else:
                rr(inner, Color(0.30, 0.32, 0.40), 8)
                rr(Rect2(rect.get_center().x - 3, rect.position.y + 8, 6, cs * 0.26), Color(0.99, 0.85, 0.45, 0.75), 3)
                rr(Rect2(rect.get_center().x - 3, rect.position.y + cs * 0.66, 6, cs * 0.26), Color(0.99, 0.85, 0.45, 0.75), 3)
                rr(Rect2(rect.position.x + 8, rect.get_center().y - 3, cs * 0.26, 6), Color(1, 1, 1, 0.35), 3)
    var col: Color = RIDER_COLS[rider_col]
    # destination flag (dim until passenger aboard)
    var drect: Rect2 = _cell_rect(destination.x, destination.y)
    var dalpha: float = 1.0 if carrying else 0.45
    ring(drect.get_center(), cs * 0.42 + sin(time * 4.0) * 3.0, Color(col.r, col.g, col.b, dalpha), 4.0)
    _draw_flag(drect.get_center(), cs, Color(col.r, col.g, col.b, dalpha))
    if not carrying:
        var prect: Rect2 = _cell_rect(passenger.x, passenger.y)
        ring(prect.get_center(), cs * 0.44 + sin(time * 5.0) * 4.0, col, 5.0)
        _draw_person(prect.get_center(), cs, col)
        var bubble: Rect2 = Rect2(prect.get_center().x - 44, prect.position.y - 8, 88, 36)
        rr(bubble, Color(1, 1, 1, 0.95), 12)
        txt("$%d" % fare, bubble.get_center().x, bubble.get_center().y + 9, 25, Color(0.16, 0.30, 0.18), 86)
    if state == "play":
        var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
        for d in dirs:
            var dir: Vector2i = d
            var n: Vector2i = taxi + dir
            if n.x < 0 or n.y < 0 or n.x >= COLS or n.y >= ROWS:
                continue
            if _is_building(n):
                continue
            var nrect: Rect2 = _cell_rect(n.x, n.y)
            var npulse: float = 0.55 + sin(time * 5.0) * 0.25
            rr_outline(Rect2(nrect.position.x + 5, nrect.position.y + 5, cs - 10, cs - 10), Color(0.45, 0.95, 0.55, npulse), 12, 4)
    _draw_taxi(_cell_rect(taxi.x, taxi.y).get_center(), cs)
    # dispatch panel
    var panel: Rect2 = _panel_rect()
    rr(panel, Color(0.10, 0.14, 0.28, 0.94), 18)
    rr_outline(panel, Color(0.99, 0.82, 0.25), 18, 3)
    var px: float = panel.get_center().x
    txt("DISPATCH", px, panel.position.y + 44, 32, Color(0.99, 0.85, 0.40), panel.size.x - 20.0)
    txt("%d" % maxi(0, int(ceil(time_left))), px, panel.position.y + 128,
        84, Color(0.95, 0.45, 0.38) if time_left < 15.0 else Color.WHITE, panel.size.x - 20.0)
    txt("SECONDS LEFT", px, panel.position.y + 162, 22, Color(1, 1, 1, 0.75), panel.size.x - 20.0)
    var tbar: Rect2 = Rect2(panel.position.x + 24, panel.position.y + 182, panel.size.x - 48.0, 24)
    rr(tbar, Color(0, 0, 0, 0.55), 10)
    var tfrac: float = clampf(time_left / SHIFT_TIME, 0.0, 1.0)
    rr(Rect2(tbar.position.x, tbar.position.y, tbar.size.x * tfrac, tbar.size.y), Color(0.45, 0.90, 0.55) if time_left > 20.0
        else Color(0.95, 0.45, 0.38), 10)
    for i in range(QUOTA):
        var pip: Vector2 = Vector2(px - 125.0 + float(i) * 50.0, panel.position.y + 252.0)
        var pcol: Color = Color(0.55, 0.95, 0.65) if i < delivered else Color(1, 1, 1, 0.25)
        circ(pip, 19, pcol)
        txt("$", pip.x, pip.y + 10, 28, Color(0.12, 0.20, 0.14), 38)
    txt("EARNED $%d" % earned, px, panel.position.y + 316, 34, Color(0.62, 0.95, 0.70), panel.size.x - 20.0)
    var status: String = "TO THE FLAG!" if carrying else "PICK UP RIDER"
    rr(Rect2(panel.position.x + 24, panel.position.y + 340, panel.size.x - 48.0, 54), Color(col.r, col.g, col.b, 0.85), 14)
    txt(status, px, panel.position.y + 376, 28, Color(0.12, 0.14, 0.20), panel.size.x - 56.0)
    txt("FARE $%d" % fare, px, panel.position.y + panel.size.y - 24, 28, Color.WHITE, panel.size.x - 20.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol2: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a + 2.0, Color(pcol2.r, pcol2.g, pcol2.b, a))
    var pill: Rect2 = Rect2(50, H - 76, W - 100, 52)
    rr(pill, Color(0.10, 0.14, 0.28, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Green outlines = where the taxi can drive."
    txt(line, W * 0.5, H - 42, 25, Color.WHITE, W - 130.0)

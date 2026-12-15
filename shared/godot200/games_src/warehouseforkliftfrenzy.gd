extends "res://scripts/game_base.gd"
## Warehouse Forklift Frenzy — landscape grid driving. Tap a neighbouring
## cell (or swipe) to drive the forklift around the shelves. Drive onto a
## coloured crate to pick it up (one at a time), then onto the matching
## coloured shelf target to deliver it. Deliver all 6 crates before the
## generous move/fuel budget runs out.

const COLS: int = 10
const ROWS: int = 6
const FUEL_MAX: int = 150
const CRATE_COLS: Array = [Color(0.92, 0.36, 0.32), Color(0.30, 0.58, 0.95), Color(0.36, 0.82, 0.46)]
const CRATE_NAMES: Array = ["RED", "BLUE", "GREEN"]
const CRATE_LETTERS: Array = ["R", "B", "G"]
const SHELVES: Array = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(6, 1), Vector2i(7, 1), Vector2i(2, 4), Vector2i(3, 4), Vector2i(6, 4), Vector2i(7, 4)]
# [cell, colour] - two crates and two targets of each colour
const CRATE_DEFS: Array = [[Vector2i(0, 0), 0], [Vector2i(9, 0), 1], [Vector2i(0, 2), 2], [Vector2i(9, 3), 0], [Vector2i(1, 5), 1], [Vector2i(8, 5), 2]]
const TARGET_DEFS: Array = [[Vector2i(9, 5), 0], [Vector2i(0, 3), 0], [Vector2i(9, 1), 1], [Vector2i(0, 5), 1], [Vector2i(5, 0), 2],
    [Vector2i(4, 5), 2]]

var lift: Vector2i = Vector2i(5, 3)
var facing: Vector2i = Vector2i(-1, 0)
var crates: Array = []       # {cell, col, state} state: wait/carry/done
var targets: Array = []      # {cell, col, filled}
var carrying: int = -1
var delivered: int = 0
var fuel: int = FUEL_MAX
var moves: int = 0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var press_start: Vector2 = Vector2.ZERO
var has_press: bool = false
var bump_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Warehouse Forklift Frenzy", "tagline": "Shift every crate to its matching shelf!",
        "howto": ["Tap a cell next to the forklift, or swipe.", "Drive onto a crate to pick it up.",
            "Deliver it to the shelf of the same colour.", "All 6 crates before the fuel runs out!"],
        "bg": Color(0.24, 0.20, 0.16), "accent": Color(0.99, 0.74, 0.25), "accent2": Color(0.45, 0.88, 0.60)}

func start_game() -> void:
    lift = Vector2i(5, 3)
    facing = Vector2i(-1, 0)
    crates = []
    for def in CRATE_DEFS:
        var d: Array = def
        var cell: Vector2i = d[0]
        crates.append({"cell": cell, "col": int(d[1]), "state": "wait"})
    targets = []
    for def in TARGET_DEFS:
        var d2: Array = def
        var cell2: Vector2i = d2[0]
        targets.append({"cell": cell2, "col": int(d2[1]), "filled": false})
    carrying = -1
    delivered = 0
    fuel = FUEL_MAX
    moves = 0
    state = "play"
    particles = []
    has_press = false
    bump_t = 0.0
    msg = "Pick up a crate, then find its matching shelf!"
    msg_t = 3.4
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

func _is_shelf(cell: Vector2i) -> bool:
    for s in SHELVES:
        var sc: Vector2i = s
        if sc == cell:
            return true
    return false

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("DELIVERED %d/6   FUEL %d" % [delivered, fuel])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-210, 210), rng.randf_range(-330, -70)), "t": 0.0, "col": col})

func try_move(dir: Vector2i) -> bool:
    if state != "play":
        return false
    var target: Vector2i = lift + dir
    if target.x < 0 or target.y < 0 or target.x >= COLS or target.y >= ROWS:
        bump_t = 0.25
        _sfx("ui", 0.65)
        return false
    if _is_shelf(target):
        bump_t = 0.25
        _sfx("hit", 0.7)
        msg = "Shelf in the way - drive around!"
        msg_t = 1.5
        return false
    lift = target
    facing = dir
    moves += 1
    fuel -= 1
    _sfx("tap", 0.8)
    var center: Vector2 = _cell_rect(lift.x, lift.y).get_center()
    # pick up a waiting crate
    if carrying < 0:
        for i in range(crates.size()):
            var crate: Dictionary = crates[i]
            var cell: Vector2i = crate["cell"]
            if String(crate["state"]) == "wait" and cell == lift:
                crate["state"] = "carry"
                crates[i] = crate
                carrying = i
                _sfx("power", 1.0)
                _burst(center, Color(0.99, 0.85, 0.40), 12)
                msg = "%s crate loaded! Find a %s shelf." % [ String(CRATE_NAMES[int(crate["col"])]), String(CRATE_NAMES[int(crate["col"])])]
                msg_t = 2.4
                break
    else:
        for i in range(crates.size()):
            var crate2: Dictionary = crates[i]
            var cell2: Vector2i = crate2["cell"]
            if i != carrying and String(crate2["state"]) == "wait" and cell2 == lift:
                msg = "Forks full - deliver this crate first!"
                msg_t = 1.8
    # deliver onto a matching target
    if carrying >= 0:
        var held: Dictionary = crates[carrying]
        for j in range(targets.size()):
            var tgt: Dictionary = targets[j]
            var tcell: Vector2i = tgt["cell"]
            if tcell == lift and not bool(tgt["filled"]):
                if int(tgt["col"]) == int(held["col"]):
                    tgt["filled"] = true
                    targets[j] = tgt
                    held["state"] = "done"
                    crates[carrying] = held
                    carrying = -1
                    delivered += 1
                    if ctx != null:
                        ctx.add_score(150)
                    var col: Color = CRATE_COLS[int(held["col"])]
                    _burst(center, col, 26)
                    _sfx("coin", 1.0 + float(delivered) * 0.05)
                    msg = "Delivered! %d of 6 shelved. +150" % delivered
                    msg_t = 2.2
                else:
                    msg = "That is a %s shelf - no drop here." % String(CRATE_NAMES[int(tgt["col"])])
                    msg_t = 1.8
                    _sfx("ui", 0.75)
                break
    _update_hud()
    if delivered >= 6:
        state = "over"
        if ctx != null:
            ctx.add_score(fuel * 2)
            ctx.end_game(true, "WAREHOUSE CLEARED - ALL 6 CRATES SHELVED!")
        _sfx("win")
    elif fuel <= 0:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "OUT OF FUEL - %d CRATES STILL WAITING" % ( 6 - delivered))
    return true

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    for r in range(ROWS):
        for c in range(COLS):
            if _cell_rect(c, r).has_point(p):
                var d: Vector2i = Vector2i(c, r) - lift
                if absi(d.x) + absi(d.y) == 1:
                    return try_move(d)
                if d == Vector2i.ZERO:
                    return false
                msg = "The forklift drives one cell at a time!"
                msg_t = 1.6
                _sfx("ui", 0.7)
                return false
    return false

func _bfs_path(goal: Vector2i) -> Array:
    # shortest path of step directions; shelves block, all else passable
    var prev: Dictionary = {}
    var queue: Array = [lift]
    prev[lift.y * COLS + lift.x] = -1
    var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
    var found: bool = lift == goal
    while queue.size() > 0 and not found:
        var cur: Vector2i = queue.pop_front()
        for d in dirs:
            var dir: Vector2i = d
            var nxt: Vector2i = cur + dir
            if nxt.x < 0 or nxt.y < 0 or nxt.x >= COLS or nxt.y >= ROWS:
                continue
            if _is_shelf(nxt):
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
    var start_i: int = lift.y * COLS + lift.x
    while cur_i != start_i and cur_i >= 0:
        var p_i: int = int(prev[cur_i])
        if p_i < 0:
            break
        path.push_front(Vector2i(cur_i % COLS, cur_i / COLS) - Vector2i(p_i % COLS, p_i / COLS))
        cur_i = p_i
    return path

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if bump_t > 0.0:
        bump_t -= delta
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
    while delivered <= before and steps < 120 and state == "play":
        var goal: Vector2i = Vector2i(-1, -1)
        var best_len: int = 9999
        if carrying < 0:
            for i in range(crates.size()):
                var crate: Dictionary = crates[i]
                if String(crate["state"]) != "wait":
                    continue
                var cell: Vector2i = crate["cell"]
                var plen: int = _bfs_path(cell).size()
                if plen < best_len:
                    best_len = plen
                    goal = cell
        else:
            var held: Dictionary = crates[carrying]
            for j in range(targets.size()):
                var tgt: Dictionary = targets[j]
                if bool(tgt["filled"]) or int(tgt["col"]) != int(held["col"]):
                    continue
                var tcell: Vector2i = tgt["cell"]
                var plen2: int = _bfs_path(tcell).size()
                if plen2 < best_len:
                    best_len = plen2
                    goal = tcell
        if goal.x < 0:
            break
        var path: Array = _bfs_path(goal)
        if path.is_empty():
            break
        var step: Vector2i = path[0]
        if not try_move(step):
            break
        steps += 1
    return {"ok": delivered > before, "delivered": delivered, "fuel": fuel, "moves": moves}

func _draw_crate(center: Vector2, size: float, col_i: int) -> void:
    var col: Color = CRATE_COLS[col_i]
    var rect: Rect2 = Rect2(center.x - size * 0.5, center.y - size * 0.5, size, size)
    rr(Rect2(rect.position.x + 3, rect.position.y + 5, size, size), Color(0, 0, 0, 0.28), 8)
    rr(rect, col, 8)
    rr_outline(rect, Color(0, 0, 0, 0.35), 8, 3)
    draw_line(rect.position, rect.position + rect.size, Color(0, 0, 0, 0.30), 4.0)
    draw_line(rect.position + Vector2(size, 0), rect.position + Vector2(0, size), Color(0, 0, 0, 0.30), 4.0)
    circ(center, size * 0.24, Color(1, 1, 1, 0.92))
    txt(String(CRATE_LETTERS[col_i]), center.x, center.y + size * 0.13, int(size * 0.34), Color(0.16, 0.14, 0.12), size)

func _draw_lift(center: Vector2, cs: float) -> void:
    var f: Vector2 = Vector2(facing)
    var perp: Vector2 = Vector2(-f.y, f.x)
    var shake: float = sin(time * 42.0) * 2.0 if bump_t > 0.0 else 0.0
    var c: Vector2 = center + perp * shake
    circ(c + Vector2(0, cs * 0.30), cs * 0.34, Color(0, 0, 0, 0.22))
    # forks reaching forward
    for s1 in [-1.0, 1.0]:
        var side: float = s1
        var fork: PackedVector2Array = PackedVector2Array([ c + f * cs * 0.28 + perp * side * cs * 0.20,
            c + f * cs * 0.62 + perp * side * cs * 0.20, c + f * cs * 0.62 + perp * side * cs * 0.30, c + f * cs * 0.28 + perp * side * cs * 0.30])
        draw_colored_polygon(fork, Color(0.62, 0.66, 0.72))
    # body
    var body: PackedVector2Array = PackedVector2Array([ c + f * cs * 0.30 - perp * cs * 0.30, c + f * cs * 0.30 + perp * cs * 0.30,
        c - f * cs * 0.40 + perp * cs * 0.30, c - f * cs * 0.40 - perp * cs * 0.30])
    draw_colored_polygon(body, Color(0.99, 0.74, 0.22))
    var stripe: PackedVector2Array = PackedVector2Array([ c - f * cs * 0.30 - perp * cs * 0.30,
        c - f * cs * 0.30 + perp * cs * 0.30, c - f * cs * 0.40 + perp * cs * 0.30, c - f * cs * 0.40 - perp * cs * 0.30])
    draw_colored_polygon(stripe, Color(0.20, 0.20, 0.24))
    # mast + cage
    var mast: PackedVector2Array = PackedVector2Array([ c + f * cs * 0.34 - perp * cs * 0.34, c + f * cs * 0.34 + perp * cs * 0.34,
        c + f * cs * 0.22 + perp * cs * 0.34, c + f * cs * 0.22 - perp * cs * 0.34])
    draw_colored_polygon(mast, Color(0.30, 0.32, 0.38))
    var cage: PackedVector2Array = PackedVector2Array([ c + f * cs * 0.14 - perp * cs * 0.24, c + f * cs * 0.14 + perp * cs * 0.24,
        c - f * cs * 0.22 + perp * cs * 0.24, c - f * cs * 0.22 - perp * cs * 0.24])
    draw_colored_polygon(cage, Color(0.34, 0.48, 0.62))
    circ(c - f * cs * 0.04, cs * 0.13, Color(0.98, 0.80, 0.62))
    circ(c - f * cs * 0.04, cs * 0.14, Color(0.99, 0.62, 0.20))
    circ(c - f * cs * 0.04, cs * 0.09, Color(0.98, 0.80, 0.62))
    for s2 in [-1.0, 1.0]:
        var side2: float = s2
        circ(c + f * cs * 0.20 + perp * side2 * cs * 0.32, cs * 0.11, Color(0.15, 0.15, 0.18))
        circ(c - f * cs * 0.30 + perp * side2 * cs * 0.32, cs * 0.11, Color(0.15, 0.15, 0.18))
    # beacon
    circ(c - f * cs * 0.34, cs * 0.07, Color(0.99, 0.82, 0.30) if int(time * 3.0) % 2 == 0
        else Color(0.95, 0.50, 0.20))
    if carrying >= 0:
        var held: Dictionary = crates[carrying]
        _draw_crate(c + f * cs * 0.52, cs * 0.52, int(held["col"]))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.42, 0.38, 0.34), Color(0.58, 0.52, 0.44))
    var cs: float = _cell_size()
    var o: Vector2 = _origin()
    # warehouse floor slab
    rr(Rect2(o.x - 16, o.y - 16, cs * COLS + 32, cs * ROWS + 32), Color(0.66, 0.63, 0.58), 18)
    rr_outline(Rect2(o.x - 16, o.y - 16, cs * COLS + 32, cs * ROWS + 32), Color(0.99, 0.74, 0.25), 18, 4)
    for r in range(ROWS):
        for c in range(COLS):
            var rect: Rect2 = _cell_rect(c, r)
            var inner: Rect2 = Rect2(rect.position.x + 2, rect.position.y + 2, cs - 4, cs - 4)
            var shade: Color = Color(0.74, 0.71, 0.66) if (c + r) % 2 == 0 else Color(0.69, 0.66, 0.61)
            rr(inner, shade, 8)
            if r == 2 or r == 3:
                rr(Rect2(rect.get_center().x - 3, rect.position.y + 8, 6, cs * 0.30), Color(0.99, 0.85, 0.45, 0.55), 3)
    # shelf targets
    for j in range(targets.size()):
        var tgt: Dictionary = targets[j]
        var tcell: Vector2i = tgt["cell"]
        var trect: Rect2 = _cell_rect(tcell.x, tcell.y)
        var tcol: Color = CRATE_COLS[int(tgt["col"])]
        var tin: Rect2 = Rect2(trect.position.x + 6, trect.position.y + 6, cs - 12, cs - 12)
        if bool(tgt["filled"]):
            rr(tin, Color(tcol.r, tcol.g, tcol.b, 0.55), 10)
            _draw_crate(trect.get_center(), cs * 0.58, int(tgt["col"]))
        else:
            rr(tin, Color(tcol.r, tcol.g, tcol.b, 0.20), 10)
            var pulse: float = 0.65 + sin(time * 4.5) * 0.30
            rr_outline(tin, Color(tcol.r, tcol.g, tcol.b, pulse), 10, 5)
            txt(String(CRATE_LETTERS[int(tgt["col"])]), trect.get_center().x, trect.get_center().y + 14, 38, Color(tcol.r, tcol.g, tcol.b, 0.95), cs)
            txt("SHELF", trect.get_center().x, trect.position.y + cs - 10, 17, Color(0.25, 0.23, 0.20), cs)
    # shelf obstacles stacked with boxes
    for s in SHELVES:
        var sc: Vector2i = s
        var srect: Rect2 = _cell_rect(sc.x, sc.y)
        var sinner: Rect2 = Rect2(srect.position.x + 4, srect.position.y + 4, cs - 8, cs - 8)
        rr(sinner, Color(0.36, 0.42, 0.55), 10)
        for lvl in range(2):
            var by: float = sinner.position.y + 8.0 + float(lvl) * (cs * 0.46)
            rr(Rect2(sinner.position.x + 8, by, cs * 0.36, cs * 0.34), Color(0.80, 0.62, 0.40), 5)
            rr(Rect2(sinner.position.x + cs * 0.50, by, cs * 0.36, cs * 0.34), Color(0.72, 0.54, 0.34), 5)
            rr(Rect2(sinner.position.x + 4, by + cs * 0.36, cs - 16, 6), Color(0.99, 0.74, 0.25), 3)
    # waiting crates
    for i in range(crates.size()):
        var crate: Dictionary = crates[i]
        if String(crate["state"]) != "wait":
            continue
        var cell: Vector2i = crate["cell"]
        var crect: Rect2 = _cell_rect(cell.x, cell.y)
        var bob: float = sin(time * 3.0 + float(i) * 1.3) * 3.0
        ring(crect.get_center(), cs * 0.44 + sin(time * 4.0) * 3.0, Color(1, 1, 1, 0.55), 3.0)
        _draw_crate(crect.get_center() + Vector2(0, bob), cs * 0.62, int(crate["col"]))
    # reachable neighbours
    if state == "play":
        var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
        for d in dirs:
            var dir: Vector2i = d
            var n: Vector2i = lift + dir
            if n.x < 0 or n.y < 0 or n.x >= COLS or n.y >= ROWS:
                continue
            if _is_shelf(n):
                continue
            var nrect: Rect2 = _cell_rect(n.x, n.y)
            var npulse: float = 0.55 + sin(time * 5.0) * 0.25
            rr_outline(Rect2(nrect.position.x + 5, nrect.position.y + 5, cs - 10, cs - 10), Color(0.45, 0.95, 0.55, npulse), 12, 4)
    _draw_lift(_cell_rect(lift.x, lift.y).get_center(), cs)
    # manifest panel
    var panel: Rect2 = _panel_rect()
    rr(panel, Color(0.18, 0.16, 0.14, 0.92), 18)
    rr_outline(panel, Color(0.99, 0.74, 0.25), 18, 3)
    var px: float = panel.get_center().x
    txt("MANIFEST", px, panel.position.y + 44, 32, Color(0.99, 0.80, 0.40), panel.size.x - 20.0)
    for i in range(6):
        var crate2: Dictionary = crates[i]
        var row_y: float = panel.position.y + 92.0 + float(i) * 52.0
        var done: bool = String(crate2["state"]) == "done"
        var held_now: bool = i == carrying
        var row_col: Color = Color(1, 1, 1, 0.10)
        if held_now:
            row_col = Color(0.99, 0.80, 0.35, 0.35)
        elif done:
            row_col = Color(0.45, 0.90, 0.55, 0.28)
        rr(Rect2(panel.position.x + 18, row_y - 30, panel.size.x - 36, 44), row_col, 10)
        _draw_crate(Vector2(panel.position.x + 48, row_y - 8), 34.0, int(crate2["col"]))
        var status: String = "WAITING"
        if done:
            status = "SHELVED"
        elif held_now:
            status = "ON FORKS"
        txt_left("%s  %s" % [String(CRATE_NAMES[int(crate2["col"])]), status], panel.position.x + 76, row_y + 2, 25, Color.WHITE)
    var gy: float = panel.position.y + panel.size.y - 64.0
    txt_left("FUEL", panel.position.x + 20, gy + 8, 24, Color.WHITE)
    var bar: Rect2 = Rect2(panel.position.x + 92, gy - 16, panel.size.x - 112.0, 28)
    rr(bar, Color(0, 0, 0, 0.55), 10)
    var frac: float = clampf(float(fuel) / float(FUEL_MAX), 0.0, 1.0)
    rr(Rect2(bar.position.x, bar.position.y, bar.size.x * frac, bar.size.y), Color(0.45, 0.90, 0.55) if fuel > 30 else Color(0.95, 0.45, 0.38), 10)
    txt(str(fuel), bar.get_center().x, gy + 5, 22, Color.WHITE, 120)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(50, H - 76, W - 100, 52)
    rr(pill, Color(0.16, 0.14, 0.12, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Green outlines = where the forklift can drive."
    txt(line, W * 0.5, H - 42, 25, Color.WHITE, W - 130.0)

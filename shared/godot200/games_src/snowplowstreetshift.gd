extends "res://scripts/game_base.gd"
## Snowplow Street Shift — portrait route clearing. Tap a neighbouring
## street cell (or swipe) to drive the plow; driving over snow clears
## it. Buildings block the way. Clear every street in three snowy
## layouts before the fuel budget runs out. Budgets are generous:
## snow cells plus plenty of backtracking room.

const COLS: int = 6
const ROWS: int = 8
# # = building, . = snowy street, S = plow start (street)
const LAYOUTS: Array = [
    ["......",
     ".##...",
     ".##.#.",
     "......",
     ".#.##.",
     ".#....",
     "...##.",
     "..S..."],
    ["......",
     ".##.#.",
     "......",
     ".#.##.",
     "....#.",
     ".##...",
     ".#.#..",
     "..S..."],
    ["......",
     ".#..#.",
     "..##..",
     ".#..#.",
     "......",
     ".##.#.",
     "...#..",
     "..S..."],
]

var level: int = 0
var grid: Array = []         # 0 building, 1 snow, 2 cleared
var plow: Vector2i = Vector2i.ZERO
var facing: Vector2i = Vector2i(0, -1)
var total_snow: int = 0
var cleared: int = 0
var fuel: int = 0
var fuel_max: int = 0
var moves: int = 0
var state: String = "play"
var state_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var press_start: Vector2 = Vector2.ZERO
var has_press: bool = false
var bump_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Snowplow Street Shift",
        "tagline": "Clear every snowy street before fuel runs out!",
        "howto": ["Tap a street cell next to the plow to drive.",
            "Or swipe in the direction you want to go.",
            "Driving over snow clears that street cell.",
            "Three layouts. Mind the fuel gauge!"],
        "bg": Color(0.16, 0.26, 0.42), "accent": Color(0.99, 0.62, 0.28),
        "accent2": Color(0.70, 0.88, 1.0)}

func start_game() -> void:
    level = 0
    moves = 0
    particles = []
    has_press = false
    bump_t = 0.0
    _load_layout()
    msg = "Shift 1 - tap a neighbouring street to plow!"
    msg_t = 3.2
    _update_hud()

func _load_layout() -> void:
    grid = []
    total_snow = 0
    cleared = 0
    var rows: Array = LAYOUTS[level]
    for r in range(ROWS):
        var row: String = String(rows[r])
        for c in range(COLS):
            var ch: String = row.substr(c, 1)
            if ch == "#":
                grid.append(0)
            elif ch == "S":
                grid.append(2)
                plow = Vector2i(c, r)
                total_snow += 1
                cleared += 1
            else:
                grid.append(1)
                total_snow += 1
    facing = Vector2i(0, -1)
    fuel_max = total_snow + 34 + level * 6
    fuel = fuel_max
    state = "play"
    _update_hud()

func _cell_size() -> float:
    return minf((W - 72.0) / float(COLS), (H - top_pad - 300.0) / float(ROWS))

func _origin() -> Vector2:
    var cs: float = _cell_size()
    return Vector2((W - cs * float(COLS)) * 0.5, top_pad + 86.0)

func _cell_rect(c: int, r: int) -> Rect2:
    var cs: float = _cell_size()
    var o: Vector2 = _origin()
    return Rect2(o.x + float(c) * cs, o.y + float(r) * cs, cs, cs)

func _idx(c: int, r: int) -> int:
    return r * COLS + c

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("SHIFT %d/3   CLEARED %d/%d   FUEL %d" % [level + 1,
            cleared, total_snow, fuel])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-200, 200),
            rng.randf_range(-300, -60)), "t": 0.0, "col": col})

func try_move(dir: Vector2i) -> bool:
    if state != "play":
        return false
    var target: Vector2i = plow + dir
    if target.x < 0 or target.y < 0 or target.x >= COLS or target.y >= ROWS:
        bump_t = 0.25
        _sfx("ui", 0.65)
        return false
    if int(grid[_idx(target.x, target.y)]) == 0:
        bump_t = 0.25
        _sfx("hit", 0.7)
        msg = "Building in the way!"
        msg_t = 1.4
        return false
    plow = target
    facing = dir
    moves += 1
    fuel -= 1
    var cell: int = int(grid[_idx(plow.x, plow.y)])
    if cell == 1:
        grid[_idx(plow.x, plow.y)] = 2
        cleared += 1
        if ctx != null:
            ctx.add_score(15)
        var rect: Rect2 = _cell_rect(plow.x, plow.y)
        _burst(rect.get_center(), Color(0.95, 0.98, 1.0), 12)
        _sfx("pop", 0.95 + float(cleared % 5) * 0.05)
    else:
        _sfx("tap", 0.75)
    _update_hud()
    if cleared >= total_snow:
        if ctx != null:
            ctx.add_score(200 + fuel * 3)
        level += 1
        if level >= 3:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.end_game(true, "ALL STREETS CLEAR - SHIFT COMPLETE!")
        else:
            state = "pause"
            state_t = 1.6
            _sfx("good")
            msg = "Streets clear! Fuel bonus +%d. Next shift..." % (200 + fuel * 3)
            msg_t = 2.6
    elif fuel <= 0:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "OUT OF FUEL - %d STREETS STILL SNOWY" % (
                total_snow - cleared))
    return true

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    for r in range(ROWS):
        for c in range(COLS):
            if _cell_rect(c, r).has_point(p):
                var d: Vector2i = Vector2i(c, r) - plow
                if absi(d.x) + absi(d.y) == 1:
                    return try_move(d)
                if d == Vector2i.ZERO:
                    return false
                msg = "Plow drives one cell at a time!"
                msg_t = 1.6
                _sfx("ui", 0.7)
                return false
    return false

func _bfs_next_step() -> Vector2i:
    # shortest path (through streets) to the nearest snowy cell
    var prev: Dictionary = {}
    var queue: Array = [plow]
    prev[_idx(plow.x, plow.y)] = -1
    var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
    var goal: int = -1
    while queue.size() > 0:
        var cur: Vector2i = queue.pop_front()
        if int(grid[_idx(cur.x, cur.y)]) == 1:
            goal = _idx(cur.x, cur.y)
            break
        for d in dirs:
            var dir: Vector2i = d
            var nxt: Vector2i = cur + dir
            if nxt.x < 0 or nxt.y < 0 or nxt.x >= COLS or nxt.y >= ROWS:
                continue
            if int(grid[_idx(nxt.x, nxt.y)]) == 0:
                continue
            var ni: int = _idx(nxt.x, nxt.y)
            if prev.has(ni):
                continue
            prev[ni] = _idx(cur.x, cur.y)
            queue.append(nxt)
    if goal < 0:
        return Vector2i.ZERO
    var cur_i: int = goal
    var start_i: int = _idx(plow.x, plow.y)
    while int(prev[cur_i]) != start_i and int(prev[cur_i]) >= 0:
        cur_i = int(prev[cur_i])
    var step_cell: Vector2i = Vector2i(cur_i % COLS, cur_i / COLS)
    return step_cell - plow

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if bump_t > 0.0:
        bump_t -= delta
    if state == "pause":
        state_t -= delta
        if state_t <= 0.0:
            _load_layout()
            msg = "Shift %d - %d snowy streets, fuel %d" % [level + 1,
                total_snow - cleared, fuel]
            msg_t = 2.6
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 540.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.85:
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
    var before: int = cleared
    var steps: int = 0
    while cleared <= before and steps < 30 and state == "play":
        var step: Vector2i = _bfs_next_step()
        if step == Vector2i.ZERO:
            break
        if not try_move(step):
            break
        steps += 1
    return {"ok": cleared > before, "cleared": cleared, "total": total_snow,
        "fuel": fuel}

func _draw_plow(center: Vector2, cs: float) -> void:
    var f: Vector2 = Vector2(facing)
    var perp: Vector2 = Vector2(-f.y, f.x)
    var shake: float = sin(time * 40.0) * 2.0 if bump_t > 0.0 else 0.0
    var c: Vector2 = center + perp * shake
    # blade at the front
    var blade: PackedVector2Array = PackedVector2Array([
        c + f * cs * 0.42 - perp * cs * 0.40,
        c + f * cs * 0.52,
        c + f * cs * 0.42 + perp * cs * 0.40,
        c + f * cs * 0.30 + perp * cs * 0.34,
        c + f * cs * 0.30 - perp * cs * 0.34])
    draw_colored_polygon(blade, Color(0.85, 0.88, 0.92))
    # body
    var body: PackedVector2Array = PackedVector2Array([
        c + f * cs * 0.30 - perp * cs * 0.30,
        c + f * cs * 0.30 + perp * cs * 0.30,
        c - f * cs * 0.38 + perp * cs * 0.30,
        c - f * cs * 0.38 - perp * cs * 0.30])
    draw_colored_polygon(body, Color(0.98, 0.58, 0.22))
    # cab
    var cab: PackedVector2Array = PackedVector2Array([
        c + f * cs * 0.22 - perp * cs * 0.24,
        c + f * cs * 0.22 + perp * cs * 0.24,
        c - f * cs * 0.10 + perp * cs * 0.24,
        c - f * cs * 0.10 - perp * cs * 0.24])
    draw_colored_polygon(cab, Color(0.30, 0.45, 0.62))
    var glass: PackedVector2Array = PackedVector2Array([
        c + f * cs * 0.18 - perp * cs * 0.18,
        c + f * cs * 0.18 + perp * cs * 0.18,
        c + f * cs * 0.04 + perp * cs * 0.18,
        c + f * cs * 0.04 - perp * cs * 0.18])
    draw_colored_polygon(glass, Color(0.78, 0.90, 1.0))
    # wheels and beacon
    for s1 in [-1.0, 1.0]:
        var side: float = s1
        circ(c + f * cs * 0.20 + perp * side * cs * 0.32, cs * 0.10,
            Color(0.16, 0.16, 0.20))
        circ(c - f * cs * 0.26 + perp * side * cs * 0.32, cs * 0.10,
            Color(0.16, 0.16, 0.20))
    circ(c - f * cs * 0.02, cs * 0.08,
        Color(0.99, 0.80, 0.30) if int(time * 3.0) % 2 == 0 else Color(0.95, 0.50, 0.20))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.30, 0.44, 0.66), Color(0.55, 0.68, 0.85))
    # falling snow backdrop
    for i in range(40):
        var sx: float = fmod(float(i) * 97.0 + time * 22.0, W)
        var sy: float = fmod(float(i) * 149.0 + time * 46.0, H)
        circ(Vector2(sx, sy), 3.0, Color(1, 1, 1, 0.65))
    var cs: float = _cell_size()
    var o: Vector2 = _origin()
    rr(Rect2(o.x - 18, o.y - 18, cs * COLS + 36, cs * ROWS + 36),
        Color(0.88, 0.93, 1.0), 20)
    rr_outline(Rect2(o.x - 18, o.y - 18, cs * COLS + 36, cs * ROWS + 36),
        Color(0.45, 0.60, 0.82), 20, 4)
    var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
    for r in range(ROWS):
        for c in range(COLS):
            var rect: Rect2 = _cell_rect(c, r)
            var inner: Rect2 = Rect2(rect.position.x + 3, rect.position.y + 3,
                cs - 6, cs - 6)
            var cell: int = int(grid[_idx(c, r)])
            if cell == 0:
                rr(inner, Color(0.52, 0.46, 0.55), 12)
                rr(Rect2(inner.position.x + 8, inner.position.y + 8,
                    inner.size.x - 16, inner.size.y * 0.34),
                    Color(0.92, 0.95, 1.0), 10)
                for wy in range(2):
                    for wx in range(2):
                        var lit: bool = (c * 3 + r * 5 + wx + wy * 2) % 3 != 0
                        rr(Rect2(inner.position.x + 14 + float(wx) * (cs * 0.42),
                            inner.position.y + cs * 0.52 + float(wy) * (cs * 0.24),
                            cs * 0.24, cs * 0.16),
                            Color(0.99, 0.86, 0.50) if lit else Color(0.35, 0.40, 0.50), 4)
            elif cell == 1:
                rr(inner, Color(0.96, 0.98, 1.0), 12)
                var seed_v: int = c * 7 + r * 13
                for k in range(4):
                    var px: float = inner.position.x + 16.0 + fmod(float(seed_v + k * 29),
                        cs - 34.0)
                    var py: float = inner.position.y + 16.0 + fmod(float(seed_v * 3 + k * 41),
                        cs - 34.0)
                    star(Vector2(px, py), 7, Color(0.72, 0.85, 1.0))
                circ(inner.get_center() + Vector2(-cs * 0.2, cs * 0.22), cs * 0.14,
                    Color(0.90, 0.94, 1.0))
                circ(inner.get_center() + Vector2(cs * 0.22, cs * 0.26), cs * 0.11,
                    Color(0.90, 0.94, 1.0))
            else:
                rr(inner, Color(0.30, 0.33, 0.40), 12)
                rr(Rect2(inner.get_center().x - 4, inner.position.y + 10, 8, cs * 0.28),
                    Color(0.99, 0.85, 0.45, 0.85), 3)
                rr(Rect2(inner.get_center().x - 4, inner.position.y + cs * 0.62, 8, cs * 0.28),
                    Color(0.99, 0.85, 0.45, 0.85), 3)
                rr_outline(inner, Color(1, 1, 1, 0.20), 12, 2)
    # highlight reachable neighbours
    if state == "play":
        for d in dirs:
            var dir: Vector2i = d
            var n: Vector2i = plow + dir
            if n.x < 0 or n.y < 0 or n.x >= COLS or n.y >= ROWS:
                continue
            if int(grid[_idx(n.x, n.y)]) == 0:
                continue
            var rect2: Rect2 = _cell_rect(n.x, n.y)
            var pulse: float = 0.55 + sin(time * 5.0) * 0.25
            rr_outline(Rect2(rect2.position.x + 5, rect2.position.y + 5, cs - 10, cs - 10),
                Color(0.40, 0.95, 0.55, pulse), 12, 4)
    var plow_rect: Rect2 = _cell_rect(plow.x, plow.y)
    _draw_plow(plow_rect.get_center(), cs)
    # fuel gauge + progress
    var gy: float = o.y + cs * ROWS + 42.0
    txt_left("FUEL", 60, gy + 8, 26, Color.WHITE)
    rr(Rect2(150, gy - 18, W - 230, 30), Color(0, 0, 0, 0.45), 12)
    var frac: float = clampf(float(fuel) / float(maxi(fuel_max, 1)), 0.0, 1.0)
    rr(Rect2(150, gy - 18, (W - 230.0) * frac, 30),
        Color(0.45, 0.90, 0.55) if fuel > 14 else Color(0.95, 0.45, 0.38), 12)
    txt(str(fuel), 150 + (W - 230.0) * 0.5, gy + 5, 24, Color.WHITE, 200)
    for i in range(3):
        var pip: Vector2 = Vector2(W * 0.5 - 52.0 + float(i) * 52.0, gy + 58.0)
        var pc: Color = Color(1, 1, 1, 0.30)
        if i < level or state == "over":
            pc = Color(0.55, 0.95, 0.65)
        elif i == level:
            pc = Color(0.99, 0.80, 0.40)
        circ(pip, 17, pc)
        txt(str(i + 1), pip.x, pip.y + 9, 26, Color(0.16, 0.26, 0.42), 36)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.85
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(50, H - 118, W - 100, 52)
    rr(pill, Color(0.12, 0.22, 0.40, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Green outlines = where the plow can drive."
    txt(line, W * 0.5, H - 84, 25, Color.WHITE, W - 130.0)

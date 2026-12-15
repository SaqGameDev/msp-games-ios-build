extends "res://scripts/game_base.gd"
## Mars Rover Survey — landscape exploration driving. Tap a neighbouring
## cell (or swipe) to drive the rover over a 10x6 Martian plain. Craters
## block the way, deep dust costs extra energy, and driving onto or next
## to a marked rock sample photographs it. Photograph all 6 samples
## before the generous energy budget runs out.

const COLS: int = 10
const ROWS: int = 6
const SAMPLE_GOAL: int = 6
const ENERGY_MAX: int = 85
# # = crater (blocked), ~ = deep dust (costs 3), . = firm ground, S = start
const LAYOUT: Array = [
    "..~...#...",
    ".##..~..#.",
    "...#......",
    "~..#..##~.",
    "..~....#..",
    "S....~....",
]
const SAMPLE_CELLS: Array = [
    Vector2i(4, 0), Vector2i(9, 1), Vector2i(6, 2),
    Vector2i(1, 3), Vector2i(8, 4), Vector2i(6, 5),
]

var grid: Array = []          # 0 firm, 1 crater, 2 dust
var rover: Vector2i = Vector2i.ZERO
var facing: Vector2i = Vector2i(1, 0)
var photographed: Array = []  # bool per sample
var photo_count: int = 0
var energy: int = ENERGY_MAX
var moves: int = 0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var press_start: Vector2 = Vector2.ZERO
var has_press: bool = false
var bump_t: float = 0.0
var flash_t: float = 0.0
var flash_cell: Vector2i = Vector2i(-1, -1)

func meta() -> Dictionary:
    return {"title": "Mars Rover Survey",
        "tagline": "Photograph all 6 rock samples on the red plain!",
        "howto": ["Tap a highlighted cell next to the rover, or swipe.",
            "Craters block you. Deep dust costs 3 energy, firm ground 1.",
            "Drive onto or beside a glowing rock to photograph it.",
            "Photograph all 6 samples before energy runs out!"],
        "bg": Color(0.32, 0.14, 0.10), "accent": Color(0.99, 0.62, 0.30),
        "accent2": Color(0.55, 0.90, 1.0)}

func start_game() -> void:
    grid = []
    for r in range(ROWS):
        var row: String = String(LAYOUT[r])
        for c in range(COLS):
            var ch: String = row.substr(c, 1)
            if ch == "#":
                grid.append(1)
            elif ch == "~":
                grid.append(2)
            else:
                grid.append(0)
                if ch == "S":
                    rover = Vector2i(c, r)
    facing = Vector2i(1, 0)
    photographed = []
    for i in range(SAMPLE_GOAL):
        photographed.append(false)
    photo_count = 0
    energy = ENERGY_MAX
    moves = 0
    state = "play"
    particles = []
    has_press = false
    bump_t = 0.0
    flash_t = 0.0
    flash_cell = Vector2i(-1, -1)
    msg = "Drive to a glowing rock sample to photograph it!"
    msg_t = 3.4
    _update_hud()

func _cell_size() -> float:
    return minf((W - 150.0) / float(COLS), (H - top_pad - 176.0) / float(ROWS))

func _origin() -> Vector2:
    var cs: float = _cell_size()
    return Vector2((W - cs * float(COLS)) * 0.5, top_pad + 18.0)

func _cell_rect(c: int, r: int) -> Rect2:
    var cs: float = _cell_size()
    var o: Vector2 = _origin()
    return Rect2(o.x + float(c) * cs, o.y + float(r) * cs, cs, cs)

func _idx(c: int, r: int) -> int:
    return r * COLS + c

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("SAMPLES %d/%d   ENERGY %d" % [photo_count, SAMPLE_GOAL, energy])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-210, 210),
            rng.randf_range(-320, -60)), "t": 0.0, "col": col})

func _check_samples() -> void:
    for i in range(SAMPLE_GOAL):
        if bool(photographed[i]):
            continue
        var cell: Vector2i = SAMPLE_CELLS[i]
        var d: Vector2i = cell - rover
        if absi(d.x) + absi(d.y) <= 1:
            photographed[i] = true
            photo_count += 1
            flash_t = 0.55
            flash_cell = cell
            if ctx != null:
                ctx.add_score(150)
            var rect: Rect2 = _cell_rect(cell.x, cell.y)
            _burst(rect.get_center(), Color(0.65, 0.92, 1.0), 24)
            _burst(rect.get_center(), Color(0.99, 0.85, 0.40), 14)
            _sfx("power", 0.95 + float(photo_count) * 0.06)
            msg = "Sample %d photographed! +%d  (%d left)" % [photo_count, 150,
                SAMPLE_GOAL - photo_count]
            msg_t = 2.4

func try_move(dir: Vector2i) -> bool:
    if state != "play":
        return false
    var target: Vector2i = rover + dir
    if target.x < 0 or target.y < 0 or target.x >= COLS or target.y >= ROWS:
        bump_t = 0.25
        _sfx("ui", 0.65)
        return false
    var cell: int = int(grid[_idx(target.x, target.y)])
    if cell == 1:
        bump_t = 0.25
        _sfx("hit", 0.7)
        msg = "Crater in the way - drive around it!"
        msg_t = 1.6
        return false
    var cost: int = 3 if cell == 2 else 1
    rover = target
    facing = dir
    moves += 1
    energy -= cost
    var rect: Rect2 = _cell_rect(rover.x, rover.y)
    _burst(rect.get_center() + Vector2(0, rect.size.y * 0.3),
        Color(0.92, 0.55, 0.34), 7 if cell == 2 else 4)
    if cell == 2:
        _sfx("tap", 0.6)
        msg = "Deep dust! That cost 3 energy."
        msg_t = 1.5
    else:
        _sfx("tap", 0.85)
    _check_samples()
    _update_hud()
    if photo_count >= SAMPLE_GOAL:
        state = "over"
        if ctx != null:
            ctx.add_score(300 + maxi(energy, 0) * 4)
            ctx.end_game(true, "SURVEY COMPLETE - ALL 6 SAMPLES!")
        _sfx("win")
    elif energy <= 0:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "ENERGY OUT - %d SAMPLES PHOTOGRAPHED" % photo_count)
    return true

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    for r in range(ROWS):
        for c in range(COLS):
            if _cell_rect(c, r).has_point(p):
                var d: Vector2i = Vector2i(c, r) - rover
                if absi(d.x) + absi(d.y) == 1:
                    return try_move(d)
                if d == Vector2i.ZERO:
                    return false
                msg = "The rover drives one cell at a time!"
                msg_t = 1.6
                _sfx("ui", 0.7)
                return false
    return false

func _bfs_next_step() -> Vector2i:
    # shortest path (avoiding craters) to a cell on/beside a live sample
    var prev: Dictionary = {}
    var queue: Array = [rover]
    prev[_idx(rover.x, rover.y)] = -1
    var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
    var goal: int = -1
    while queue.size() > 0:
        var cur: Vector2i = queue.pop_front()
        var near_sample: bool = false
        for i in range(SAMPLE_GOAL):
            if bool(photographed[i]):
                continue
            var cell: Vector2i = SAMPLE_CELLS[i]
            var d: Vector2i = cell - cur
            if absi(d.x) + absi(d.y) <= 1:
                near_sample = true
        if near_sample and cur != rover:
            goal = _idx(cur.x, cur.y)
            break
        for dd in dirs:
            var dir: Vector2i = dd
            var nxt: Vector2i = cur + dir
            if nxt.x < 0 or nxt.y < 0 or nxt.x >= COLS or nxt.y >= ROWS:
                continue
            if int(grid[_idx(nxt.x, nxt.y)]) == 1:
                continue
            var ni: int = _idx(nxt.x, nxt.y)
            if prev.has(ni):
                continue
            prev[ni] = _idx(cur.x, cur.y)
            queue.append(nxt)
    if goal < 0:
        return Vector2i.ZERO
    var cur_i: int = goal
    var start_i: int = _idx(rover.x, rover.y)
    while int(prev[cur_i]) != start_i and int(prev[cur_i]) >= 0:
        cur_i = int(prev[cur_i])
    var step_cell: Vector2i = Vector2i(cur_i % COLS, cur_i / COLS)
    return step_cell - rover

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if bump_t > 0.0:
        bump_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 520.0 * delta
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
    var before: int = photo_count
    var steps: int = 0
    while photo_count <= before and steps < 40 and state == "play":
        var step: Vector2i = _bfs_next_step()
        if step == Vector2i.ZERO:
            break
        if not try_move(step):
            break
        steps += 1
    return {"ok": photo_count > before, "photographed": photo_count,
        "energy": energy, "steps": steps}

func _draw_rover(center: Vector2, cs: float) -> void:
    var f: Vector2 = Vector2(facing)
    var perp: Vector2 = Vector2(-f.y, f.x)
    var shake: float = sin(time * 42.0) * 2.5 if bump_t > 0.0 else 0.0
    var bob: float = sin(time * 3.2) * 1.5
    var c: Vector2 = center + perp * shake + Vector2(0, bob)
    circ(c + Vector2(0, cs * 0.34), cs * 0.34, Color(0, 0, 0, 0.25))
    # six wheels
    for s1 in [-1.0, 1.0]:
        var side: float = s1
        for k in range(3):
            var along: float = (float(k) - 1.0) * cs * 0.30
            var wp: Vector2 = c + f * along + perp * side * cs * 0.36
            circ(wp, cs * 0.13, Color(0.16, 0.15, 0.18))
            circ(wp, cs * 0.06, Color(0.75, 0.78, 0.82))
    # chassis
    var body: PackedVector2Array = PackedVector2Array([
        c + f * cs * 0.40 - perp * cs * 0.28,
        c + f * cs * 0.40 + perp * cs * 0.28,
        c - f * cs * 0.40 + perp * cs * 0.28,
        c - f * cs * 0.40 - perp * cs * 0.28])
    draw_colored_polygon(body, Color(0.92, 0.90, 0.86))
    # solar panel deck
    var deck: PackedVector2Array = PackedVector2Array([
        c + f * cs * 0.10 - perp * cs * 0.24,
        c + f * cs * 0.10 + perp * cs * 0.24,
        c - f * cs * 0.36 + perp * cs * 0.24,
        c - f * cs * 0.36 - perp * cs * 0.24])
    draw_colored_polygon(deck, Color(0.20, 0.34, 0.66))
    for k in range(3):
        var a1: Vector2 = c + f * (cs * 0.02 - float(k) * cs * 0.13) - perp * cs * 0.24
        var a2: Vector2 = c + f * (cs * 0.02 - float(k) * cs * 0.13) + perp * cs * 0.24
        draw_line(a1, a2, Color(0.55, 0.75, 1.0), 3.0)
    # camera mast + head, blinking light
    var mast_base: Vector2 = c + f * cs * 0.28
    var mast_top: Vector2 = mast_base + Vector2(0, -cs * 0.34)
    draw_line(mast_base, mast_top, Color(0.55, 0.55, 0.60), 7.0)
    rr(Rect2(mast_top.x - cs * 0.17, mast_top.y - cs * 0.12, cs * 0.34, cs * 0.20),
        Color(0.96, 0.94, 0.90), 6)
    circ(mast_top + Vector2(-cs * 0.08, -cs * 0.02), cs * 0.055, Color(0.12, 0.20, 0.34))
    circ(mast_top + Vector2(cs * 0.08, -cs * 0.02), cs * 0.055, Color(0.12, 0.20, 0.34))
    var blink: Color = Color(0.45, 0.98, 0.60) if int(time * 2.0) % 2 == 0 \
        else Color(0.20, 0.55, 0.32)
    circ(c - f * cs * 0.34 + Vector2(0, -cs * 0.10), cs * 0.06, blink)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.55, 0.26, 0.16), Color(0.78, 0.42, 0.24))
    # distant mesas + stars in the thin sky
    for i in range(36):
        var sx: float = fmod(float(i) * 131.0, W)
        var sy: float = fmod(float(i) * 47.0, top_pad + 8.0)
        circ(Vector2(sx, sy), 2.2, Color(1, 1, 1, 0.55))
    var cs: float = _cell_size()
    var o: Vector2 = _origin()
    rr(Rect2(o.x - 16, o.y - 16, cs * COLS + 32, cs * ROWS + 32),
        Color(0.66, 0.34, 0.20), 20)
    rr_outline(Rect2(o.x - 16, o.y - 16, cs * COLS + 32, cs * ROWS + 32),
        Color(0.45, 0.20, 0.12), 20, 4)
    for r in range(ROWS):
        for c in range(COLS):
            var rect: Rect2 = _cell_rect(c, r)
            var inner: Rect2 = Rect2(rect.position.x + 3, rect.position.y + 3,
                cs - 6, cs - 6)
            var cell: int = int(grid[_idx(c, r)])
            var shade: float = 0.03 * float((c * 3 + r * 7) % 3)
            if cell == 1:
                rr(inner, Color(0.58 + shade, 0.30, 0.18), 12)
                circ(inner.get_center(), cs * 0.36, Color(0.40, 0.19, 0.11))
                circ(inner.get_center(), cs * 0.27, Color(0.30, 0.13, 0.08))
                ring(inner.get_center(), cs * 0.36, Color(0.85, 0.52, 0.32), 5.0)
                circ(inner.get_center() + Vector2(-cs * 0.10, -cs * 0.08), cs * 0.07,
                    Color(0.48, 0.24, 0.14))
            elif cell == 2:
                rr(inner, Color(0.88, 0.58, 0.34), 12)
                for k in range(3):
                    var wy: float = inner.position.y + cs * (0.28 + float(k) * 0.24)
                    draw_line(Vector2(inner.position.x + 10, wy),
                        Vector2(inner.position.x + cs - 16, wy - 6),
                        Color(0.76, 0.44, 0.24), 5.0)
                txt("~", inner.get_center().x, inner.get_center().y + 12, 34,
                    Color(0.62, 0.32, 0.16), 50)
            else:
                rr(inner, Color(0.74 + shade, 0.40 + shade, 0.24), 12)
                var seed_v: int = c * 11 + r * 17
                for k in range(3):
                    var px: float = inner.position.x + 14.0 + fmod(
                        float(seed_v + k * 31), cs - 30.0)
                    var py: float = inner.position.y + 14.0 + fmod(
                        float(seed_v * 2 + k * 43), cs - 30.0)
                    circ(Vector2(px, py), 4.5, Color(0.60, 0.30, 0.17))
    # rock samples
    for i in range(SAMPLE_GOAL):
        var cell: Vector2i = SAMPLE_CELLS[i]
        var rect2: Rect2 = _cell_rect(cell.x, cell.y)
        var ctr: Vector2 = rect2.get_center()
        var done: bool = bool(photographed[i])
        if not done:
            var pulse: float = 0.55 + sin(time * 4.5 + float(i)) * 0.30
            ring(ctr, cs * 0.40, Color(0.55, 0.92, 1.0, pulse), 5.0)
            star(ctr + Vector2(cs * 0.30, -cs * 0.32), 11,
                Color(0.99, 0.88, 0.45, pulse))
        var rock: PackedVector2Array = PackedVector2Array([
            ctr + Vector2(-cs * 0.30, cs * 0.22),
            ctr + Vector2(-cs * 0.18, -cs * 0.16),
            ctr + Vector2(cs * 0.04, -cs * 0.30),
            ctr + Vector2(cs * 0.30, -cs * 0.08),
            ctr + Vector2(cs * 0.26, cs * 0.22)])
        draw_colored_polygon(rock,
            Color(0.52, 0.50, 0.52) if done else Color(0.68, 0.60, 0.58))
        var facet: PackedVector2Array = PackedVector2Array([
            ctr + Vector2(-cs * 0.18, -cs * 0.16),
            ctr + Vector2(cs * 0.04, -cs * 0.30),
            ctr + Vector2(cs * 0.06, cs * 0.05),
            ctr + Vector2(-cs * 0.12, cs * 0.10)])
        draw_colored_polygon(facet,
            Color(0.62, 0.60, 0.62) if done else Color(0.85, 0.76, 0.70))
        if done:
            txt("OK", ctr.x, ctr.y + cs * 0.42, 24, Color(0.55, 0.98, 0.65), 70)
    # camera flash
    if flash_t > 0.0 and flash_cell.x >= 0:
        var fr: Rect2 = _cell_rect(flash_cell.x, flash_cell.y)
        var fa: float = clampf(flash_t / 0.55, 0.0, 1.0) * 0.75
        circ(fr.get_center(), cs * (0.75 - fa * 0.25), Color(1, 1, 1, fa))
    # highlight reachable neighbours
    if state == "play":
        var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
        for dd in dirs:
            var dir: Vector2i = dd
            var n: Vector2i = rover + dir
            if n.x < 0 or n.y < 0 or n.x >= COLS or n.y >= ROWS:
                continue
            if int(grid[_idx(n.x, n.y)]) == 1:
                continue
            var rect3: Rect2 = _cell_rect(n.x, n.y)
            var pulse2: float = 0.55 + sin(time * 5.0) * 0.25
            rr_outline(Rect2(rect3.position.x + 5, rect3.position.y + 5, cs - 10, cs - 10),
                Color(0.50, 0.98, 0.60, pulse2), 12, 4)
    var rover_rect: Rect2 = _cell_rect(rover.x, rover.y)
    _draw_rover(rover_rect.get_center(), cs)
    # energy gauge + sample pips
    var gy: float = o.y + cs * ROWS + 44.0
    txt_left("ENERGY", 56, gy + 8, 26, Color.WHITE)
    rr(Rect2(190, gy - 18, W - 560, 30), Color(0, 0, 0, 0.45), 12)
    var frac: float = clampf(float(energy) / float(ENERGY_MAX), 0.0, 1.0)
    rr(Rect2(190, gy - 18, (W - 560.0) * frac, 30),
        Color(0.50, 0.92, 0.60) if energy > 18 else Color(0.95, 0.45, 0.38), 12)
    txt(str(maxi(energy, 0)), 190 + (W - 560.0) * 0.5, gy + 5, 24, Color.WHITE, 200)
    for i in range(SAMPLE_GOAL):
        var pip: Vector2 = Vector2(W - 330.0 + float(i) * 52.0, gy - 3.0)
        var done2: bool = bool(photographed[i])
        circ(pip, 19, Color(0.55, 0.98, 0.65) if done2 else Color(1, 1, 1, 0.30))
        txt(str(i + 1), pip.x, pip.y + 9, 26, Color(0.32, 0.14, 0.10), 40)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(W * 0.5 - 430, H - 64, 860, 50)
    rr(pill, Color(0.30, 0.12, 0.08, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Green outlines = where the rover can drive. Dust costs 3."
    txt(line, W * 0.5, H - 31, 25, Color.WHITE, 840)

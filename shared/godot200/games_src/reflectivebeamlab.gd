extends "res://scripts/game_base.gd"
## Reflective Beam Lab — landscape 1280x720. A laser emitter fires into a
## grid of rotatable mirrors. Tap a mirror to flip it between / and \ and
## steer the live beam around stone blocks until every sensor glows.
## Three hand-built chambers, a move counter with a par bonus, and a
## five-minute lab clock: solve all three before it runs out to win.

const COLS: int = 8
const ROWS: int = 5
const CELL: float = 88.0
const LEVELS: int = 3
const TIME_LIMIT: float = 300.0
# Directions: 0 east, 1 south, 2 west, 3 north.
const DIR_X: Array = [1, 0, -1, 0]
const DIR_Y: Array = [0, 1, 0, -1]
const SLASH_MAP: Array = [3, 2, 1, 0]     # / mirror: E->N S->W W->S N->E
const BACK_MAP: Array = [1, 0, 3, 2]      # \ mirror: E->S S->E W->N N->W
# Each level: emitter row, mirrors [col,row,solution 0=/ 1=\], targets, walls.
# Verified by hand: solution orientations light every target, the flipped
# starting layout lights none (level 3 lights only the first sensor).
const LEVEL_DATA: Array = [
    {"emitter": 2, "name": "CHAMBER 1 - FIRST LIGHT",
        "mirrors": [[2, 2, 1], [2, 4, 1], [7, 4, 0]],
        "targets": [[2, 3], [4, 4], [7, 1]],
        "walls": [[4, 1], [5, 2], [2, 0], [0, 4], [5, 0]]},
    {"emitter": 1, "name": "CHAMBER 2 - THE SERPENT",
        "mirrors": [[3, 1, 1], [3, 3, 0], [1, 3, 1], [1, 0, 0], [7, 0, 1]],
        "targets": [[3, 2], [2, 3], [5, 0], [7, 3]],
        "walls": [[5, 2], [6, 3], [4, 4], [0, 4], [6, 1], [2, 4]]},
    {"emitter": 4, "name": "CHAMBER 3 - GRAND CIRCUIT",
        "mirrors": [[6, 4, 0], [6, 1, 1], [2, 1, 0], [2, 3, 1], [7, 3, 0]],
        "targets": [[3, 4], [6, 2], [4, 1], [2, 2], [5, 3], [7, 1]],
        "walls": [[4, 2], [0, 0], [5, 2], [0, 3], [3, 0], [0, 2]]},
]

var level_i: int = 0
var emitter_row: int = 2
var mirrors: Array = []       # {col, row, orient, solution}
var targets: Array = []       # {col, row, lit}
var walls: Array = []         # Vector2i cells
var beam_points: Array = []   # Vector2 polyline of the traced beam
var lit_count: int = 0
var moves: int = 0
var total_moves: int = 0
var time_left: float = TIME_LIMIT
var state: String = "play"    # play | celebrate | over
var state_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var flip_anim: float = 0.0
var flip_idx: int = -1

func meta() -> Dictionary:
    return {"title": "Reflective Beam Lab",
        "tagline": "Bend the beam, light every sensor!",
        "howto": ["Tap a mirror to flip it between / and \\.",
            "The laser beam retraces instantly around the blocks.",
            "Light every round sensor to clear the chamber.",
            "Solve all 3 chambers before the lab clock runs out!"],
        "bg": Color(0.07, 0.10, 0.24), "accent": Color(0.45, 0.95, 1.0),
        "accent2": Color(0.99, 0.62, 0.38)}

func start_game() -> void:
    level_i = 0
    total_moves = 0
    time_left = TIME_LIMIT
    state = "play"
    particles = []
    _load_level(0)
    msg = "Chamber 1: tap mirrors to steer the beam to the sensors!"
    msg_t = 3.2
    _update_hud()

func _board_origin() -> Vector2:
    return Vector2(W * 0.5 - float(COLS) * CELL * 0.5, top_pad + 52.0)

func _cell_center(col: int, row: int) -> Vector2:
    var o: Vector2 = _board_origin()
    return o + Vector2((float(col) + 0.5) * CELL, (float(row) + 0.5) * CELL)

func _load_level(i: int) -> void:
    level_i = i
    var data: Dictionary = LEVEL_DATA[i]
    emitter_row = int(data["emitter"])
    mirrors = []
    var mlist: Array = data["mirrors"]
    for m in mlist:
        var ma: Array = m
        var sol: int = int(ma[2])
        # Start every mirror flipped away from its solution.
        mirrors.append({"col": int(ma[0]), "row": int(ma[1]),
            "orient": 1 - sol, "solution": sol})
    targets = []
    var tlist: Array = data["targets"]
    for t in tlist:
        var ta: Array = t
        targets.append({"col": int(ta[0]), "row": int(ta[1]), "lit": false})
    walls = []
    var wlist: Array = data["walls"]
    for w in wlist:
        var wa: Array = w
        walls.append(Vector2i(int(wa[0]), int(wa[1])))
    moves = 0
    flip_idx = -1
    trace_beam()

func _mirror_at(col: int, row: int) -> int:
    for i in range(mirrors.size()):
        var m: Dictionary = mirrors[i]
        if int(m["col"]) == col and int(m["row"]) == row:
            return i
    return -1

func _is_wall(col: int, row: int) -> bool:
    for w in walls:
        var wc: Vector2i = w
        if wc.x == col and wc.y == row:
            return true
    return false

func trace_beam() -> int:
    # Walk the beam cell by cell; mirrors turn it, walls stop it,
    # sensors it passes through light up. Pure: no scoring side effects.
    for t in targets:
        var td: Dictionary = t
        td["lit"] = false
    beam_points = []
    var o: Vector2 = _board_origin()
    var start: Vector2 = Vector2(o.x - 58.0, _cell_center(0, emitter_row).y)
    beam_points.append(start)
    var col: int = 0
    var row: int = emitter_row
    var dir: int = 0
    var visited: Dictionary = {}
    var guard: int = 0
    while col >= 0 and col < COLS and row >= 0 and row < ROWS and guard < 200:
        guard += 1
        var key: String = "%d,%d,%d" % [col, row, dir]
        if visited.has(key):
            break
        visited[key] = true
        var center: Vector2 = _cell_center(col, row)
        if _is_wall(col, row):
            var edge: Vector2 = center - Vector2(float(int(DIR_X[dir])),
                float(int(DIR_Y[dir]))) * CELL * 0.5
            beam_points.append(edge)
            break
        beam_points.append(center)
        for t2 in targets:
            var td2: Dictionary = t2
            if int(td2["col"]) == col and int(td2["row"]) == row:
                td2["lit"] = true
        var mi: int = _mirror_at(col, row)
        if mi >= 0:
            var m: Dictionary = mirrors[mi]
            if int(m["orient"]) == 0:
                dir = int(SLASH_MAP[dir])
            else:
                dir = int(BACK_MAP[dir])
        col += int(DIR_X[dir])
        row += int(DIR_Y[dir])
        if col < 0 or col >= COLS or row < 0 or row >= ROWS:
            var exit_p: Vector2 = center + Vector2(float(int(DIR_X[dir])),
                float(int(DIR_Y[dir]))) * CELL * 0.62
            beam_points.append(exit_p)
    lit_count = 0
    for t3 in targets:
        var td3: Dictionary = t3
        if bool(td3["lit"]):
            lit_count += 1
    return lit_count

func _par() -> int:
    return mirrors.size()

func flip_mirror(i: int) -> void:
    if state != "play" or i < 0 or i >= mirrors.size():
        return
    var m: Dictionary = mirrors[i]
    m["orient"] = 1 - int(m["orient"])
    moves += 1
    total_moves += 1
    flip_idx = i
    flip_anim = 0.22
    _sfx("tap", 0.95 + float(i % 4) * 0.07)
    trace_beam()
    _update_hud()
    if lit_count >= targets.size():
        _level_solved()
    elif lit_count > 0:
        msg = "Sensor lit! %d of %d glowing." % [lit_count, targets.size()]
        msg_t = 1.6
        _sfx("pop", 1.0 + float(lit_count) * 0.08)

func _level_solved() -> void:
    var bonus: int = maxi(0, (_par() + 2 - moves)) * 40
    var pts: int = 300 + level_i * 150 + bonus
    _add(pts)
    _sfx("coin", 1.1)
    for t in targets:
        var td: Dictionary = t
        _burst(_cell_center(int(td["col"]), int(td["row"])),
            Color(0.55, 1.0, 0.70), 14)
    if level_i + 1 >= LEVELS:
        state = "over"
        _add(int(time_left) * 2)
        _update_hud()
        if ctx != null:
            ctx.end_game(true, "ALL CHAMBERS LIT IN %d MOVES!" % total_moves)
        return
    state = "celebrate"
    state_t = 1.7
    msg = "Chamber solved! +%d points (par %d, you used %d)" % [pts, _par(), moves]
    msg_t = 2.6
    _update_hud()

func _reset_level() -> void:
    if state != "play":
        return
    for m in mirrors:
        var md: Dictionary = m
        md["orient"] = 1 - int(md["solution"])
    moves = 0
    trace_beam()
    _sfx("ui", 0.8)
    msg = "Mirrors reset to their starting angles."
    msg_t = 1.8
    _update_hud()

func _reset_rect() -> Rect2:
    return Rect2(W - 252.0, H - 196.0, 212.0, 72.0)

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    if _reset_rect().has_point(p):
        _reset_level()
        return true
    var o: Vector2 = _board_origin()
    var col: int = int(floor((p.x - o.x) / CELL))
    var row: int = int(floor((p.y - o.y) / CELL))
    if col >= 0 and col < COLS and row >= 0 and row < ROWS:
        var mi: int = _mirror_at(col, row)
        if mi >= 0:
            flip_mirror(mi)
            return true
        _sfx("ui", 0.65)
        msg = "Only the round mirror tiles rotate."
        msg_t = 1.4
        return false
    return false

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("CHAMBER %d/%d   SENSORS %d/%d   MOVES %d   %ds" % [
        level_i + 1, LEVELS, lit_count, targets.size(), moves,
        int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-230, 230),
            rng.randf_range(-320, -50)), "t": 0.0, "col": col})

func process_game(delta: float) -> void:
    time += delta
    delta = minf(delta, 0.05)
    if msg_t > 0.0:
        msg_t -= delta
    if flip_anim > 0.0:
        flip_anim -= delta
    if state == "play":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            state = "over"
            _update_hud()
            if ctx != null:
                ctx.end_game(false, "LAB CLOCK EXPIRED - CHAMBER %d" % (level_i + 1))
            return
        _update_hud()
    elif state == "celebrate":
        state_t -= delta
        if state_t <= 0.0:
            state = "play"
            _load_level(level_i + 1)
            var data: Dictionary = LEVEL_DATA[level_i]
            msg = "%s - %d sensors to light!" % [String(data["name"]),
                targets.size()]
            msg_t = 2.6
            _sfx("power", 1.0)
            _update_hud()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 620.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.0:
            kept.append(d)
    particles = kept

func smoke_exercise() -> Dictionary:
    # Apply the verified solution, confirm every sensor lights, then put
    # the mirrors back so the real game continues untouched.
    for m in mirrors:
        var md: Dictionary = m
        md["orient"] = int(md["solution"])
    var lit: int = trace_beam()
    var ok: bool = lit == targets.size() and targets.size() > 0
    for m2 in mirrors:
        var md2: Dictionary = m2
        md2["orient"] = 1 - int(md2["solution"])
    trace_beam()
    _update_hud()
    return {"ok": ok, "lit": lit, "targets": targets.size(),
        "level": level_i + 1}

func _draw_mirror(m: Dictionary, idx: int) -> void:
    var c: Vector2 = _cell_center(int(m["col"]), int(m["row"]))
    var orient: int = int(m["orient"])
    var squash: float = 1.0
    if idx == flip_idx and flip_anim > 0.0:
        squash = 0.55 + 0.45 * absf(sin(flip_anim / 0.22 * PI))
    rr(Rect2(c.x - 36, c.y - 36, 72, 72), Color(0.13, 0.20, 0.42), 16)
    rr_outline(Rect2(c.x - 36, c.y - 36, 72, 72),
        Color(0.50, 0.85, 1.0, 0.85), 16, 3)
    circ(c, 9, Color(0.99, 0.80, 0.38))
    var a: Vector2
    var b: Vector2
    if orient == 0:  # / rises to the right
        a = c + Vector2(-27.0 * squash, 27.0)
        b = c + Vector2(27.0 * squash, -27.0)
    else:            # \ falls to the right
        a = c + Vector2(-27.0 * squash, -27.0)
        b = c + Vector2(27.0 * squash, 27.0)
    draw_line(a, b, Color(0.35, 0.55, 0.80), 15.0)
    draw_line(a, b, Color(0.85, 0.97, 1.0), 9.0)
    draw_line(a + Vector2(0, -3), b + Vector2(0, -3),
        Color(1, 1, 1, 0.9), 3.0)
    circ(a, 6, Color(0.99, 0.80, 0.38))
    circ(b, 6, Color(0.99, 0.80, 0.38))

func _draw_sensor(t: Dictionary) -> void:
    var c: Vector2 = _cell_center(int(t["col"]), int(t["row"]))
    var lit: bool = bool(t["lit"])
    if lit:
        var pulse: float = 30.0 + sin(time * 6.0) * 4.0
        circ(c, pulse + 12.0, Color(0.45, 1.0, 0.65, 0.28))
        circ(c, 27, Color(0.30, 0.92, 0.52))
        ring(c, 27, Color(0.85, 1.0, 0.88), 4.0)
        star(c, 15, Color(1.0, 0.98, 0.75), time * 1.5)
    else:
        circ(c, 27, Color(0.22, 0.16, 0.20))
        ring(c, 27, Color(0.96, 0.45, 0.42), 4.0)
        circ(c, 10, Color(0.55, 0.25, 0.28))
        var blink: float = 0.5 + 0.5 * sin(time * 3.2 + c.x * 0.01)
        circ(c, 5, Color(1.0, 0.45, 0.40, 0.35 + 0.55 * blink))
    # little mounting feet
    rr(Rect2(c.x - 16, c.y + 26, 32, 8), Color(0.40, 0.46, 0.62), 3)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.06, 0.09, 0.22), Color(0.11, 0.17, 0.36))
    # lab wall: riveted panels, pipes, a window onto the night
    for i in range(6):
        var px: float = 40.0 + float(i) * 208.0
        rr_outline(Rect2(px, top_pad + 14, 188, H - top_pad - 90),
            Color(0.45, 0.65, 0.95, 0.16), 14, 3)
        circ(Vector2(px + 14, top_pad + 30), 4, Color(0.6, 0.75, 0.95, 0.5))
        circ(Vector2(px + 174, top_pad + 30), 4, Color(0.6, 0.75, 0.95, 0.5))
    draw_line(Vector2(0, top_pad + 30), Vector2(W, top_pad + 30),
        Color(0.30, 0.42, 0.66), 10.0)
    draw_line(Vector2(0, top_pad + 30), Vector2(W, top_pad + 30),
        Color(0.55, 0.72, 0.95, 0.55), 3.0)
    # left bench: flasks and a sparking coil
    rr(Rect2(28, H - 168, 208, 20), Color(0.36, 0.26, 0.40), 6)
    var flask_cols: Array = [Color(0.45, 0.95, 0.80), Color(0.99, 0.62, 0.42),
        Color(0.72, 0.55, 0.98)]
    for i2 in range(3):
        var fx: float = 66.0 + float(i2) * 62.0
        var fc: Color = flask_cols[i2]
        var bob: float = sin(time * 2.4 + float(i2) * 2.1) * 3.0
        var pts: PackedVector2Array = PackedVector2Array([
            Vector2(fx - 8, H - 212 + bob), Vector2(fx + 8, H - 212 + bob),
            Vector2(fx + 22, H - 170), Vector2(fx - 22, H - 170)])
        draw_colored_polygon(pts, Color(fc.r, fc.g, fc.b, 0.85))
        circ(Vector2(fx, H - 222 + bob), 6, Color(1, 1, 1, 0.75))
    txt("OPTICS LAB", 132, top_pad + 78, 30, Color(0.65, 0.90, 1.0), 230)
    txt("tap a mirror", 132, top_pad + 112, 24, Color(1, 1, 1, 0.75), 230)
    txt("to flip it", 132, top_pad + 140, 24, Color(1, 1, 1, 0.75), 230)
    # legend on the left
    circ(Vector2(58, top_pad + 190), 15, Color(0.30, 0.92, 0.52))
    txt_left("sensor lit", 84, top_pad + 198, 23, Color.WHITE)
    circ(Vector2(58, top_pad + 236), 15, Color(0.22, 0.16, 0.20))
    ring(Vector2(58, top_pad + 236), 15, Color(0.96, 0.45, 0.42), 3.0)
    txt_left("sensor dark", 84, top_pad + 244, 23, Color.WHITE)
    rr(Rect2(43, top_pad + 268, 30, 30), Color(0.42, 0.34, 0.30), 5)
    txt_left("stone block", 84, top_pad + 290, 23, Color.WHITE)
    # the bench grid
    var o: Vector2 = _board_origin()
    var board: Rect2 = Rect2(o.x - 14, o.y - 14, float(COLS) * CELL + 28,
        float(ROWS) * CELL + 28)
    rr(Rect2(board.position.x, board.position.y + 8, board.size.x,
        board.size.y), Color(0, 0, 0, 0.45), 20)
    rr(board, Color(0.10, 0.15, 0.32), 20)
    rr_outline(board, Color(0.45, 0.80, 1.0, 0.8), 20, 4)
    for r in range(ROWS):
        for c in range(COLS):
            var cell: Rect2 = Rect2(o.x + float(c) * CELL + 3,
                o.y + float(r) * CELL + 3, CELL - 6, CELL - 6)
            var cc: Color = Color(0.14, 0.21, 0.42) if (r + c) % 2 == 0 \
                else Color(0.12, 0.18, 0.37)
            rr(cell, cc, 10)
    # stone blocks with hazard stripes
    for w in walls:
        var wc: Vector2i = w
        var cpos: Vector2 = _cell_center(wc.x, wc.y)
        var wr: Rect2 = Rect2(cpos.x - 38, cpos.y - 38, 76, 76)
        rr(Rect2(wr.position.x, wr.position.y + 5, 76, 76),
            Color(0, 0, 0, 0.4), 10)
        rr(wr, Color(0.46, 0.38, 0.34), 10)
        rr(Rect2(wr.position.x, wr.position.y, 76, 20),
            Color(0.58, 0.48, 0.42), 8)
        for s in range(3):
            var sx: float = wr.position.x + 10.0 + float(s) * 24.0
            draw_line(Vector2(sx, wr.position.y + 66),
                Vector2(sx + 14, wr.position.y + 44),
                Color(0.99, 0.78, 0.30, 0.85), 7.0)
        rr_outline(wr, Color(0.24, 0.18, 0.16), 10, 3)
    for t in targets:
        var td: Dictionary = t
        _draw_sensor(td)
    for i3 in range(mirrors.size()):
        var md: Dictionary = mirrors[i3]
        _draw_mirror(md, i3)
    # emitter device on the left edge of the board
    var ec: Vector2 = Vector2(o.x - 62.0, _cell_center(0, emitter_row).y)
    rr(Rect2(ec.x - 34, ec.y - 34, 68, 68), Color(0.30, 0.22, 0.46), 14)
    rr_outline(Rect2(ec.x - 34, ec.y - 34, 68, 68),
        Color(0.99, 0.62, 0.38), 14, 3)
    circ(ec + Vector2(20, 0), 15, Color(0.99, 0.45, 0.35))
    circ(ec + Vector2(20, 0), 8, Color(1.0, 0.90, 0.70))
    var blink2: float = 0.5 + 0.5 * sin(time * 5.0)
    circ(ec + Vector2(-16, -20), 6, Color(0.55, 1.0, 0.65, 0.4 + 0.6 * blink2))
    txt("LASER", ec.x, ec.y + 56, 20, Color(0.99, 0.75, 0.55), 110)
    # the beam itself: glow pass, core pass, travelling sparks
    if beam_points.size() >= 2:
        for pass_i in range(3):
            var widths: Array = [17.0, 8.0, 3.5]
            var cols: Array = [Color(1.0, 0.42, 0.32, 0.22),
                Color(1.0, 0.55, 0.38, 0.75), Color(1.0, 0.95, 0.82)]
            var bw: float = float(widths[pass_i])
            var bc: Color = cols[pass_i]
            for i4 in range(beam_points.size() - 1):
                var p1: Vector2 = beam_points[i4]
                var p2: Vector2 = beam_points[i4 + 1]
                draw_line(p1, p2, bc, bw)
                circ(p1, bw * 0.5, bc)
        var total_len: float = 0.0
        for i5 in range(beam_points.size() - 1):
            var q1: Vector2 = beam_points[i5]
            var q2: Vector2 = beam_points[i5 + 1]
            total_len += q1.distance_to(q2)
        if total_len > 1.0:
            for s2 in range(5):
                var dist: float = fposmod(time * 520.0 + float(s2) *
                    total_len / 5.0, total_len)
                var acc: float = 0.0
                for i6 in range(beam_points.size() - 1):
                    var r1: Vector2 = beam_points[i6]
                    var r2: Vector2 = beam_points[i6 + 1]
                    var seg: float = r1.distance_to(r2)
                    if dist <= acc + seg and seg > 0.0:
                        var sp: Vector2 = r1.lerp(r2, (dist - acc) / seg)
                        circ(sp, 6.5, Color(1.0, 0.98, 0.85))
                        break
                    acc += seg
    # right panel: chamber, sensors, moves, clock bar, reset
    var data: Dictionary = LEVEL_DATA[level_i]
    txt("CHAMBER %d/3" % (level_i + 1), W - 146, top_pad + 78, 30,
        Color(0.65, 0.90, 1.0), 260)
    txt(String(data["name"]).substr(11), W - 146, top_pad + 110, 21,
        Color(1, 1, 1, 0.75), 260)
    for i7 in range(targets.size()):
        var td2: Dictionary = targets[i7]
        var pip: Vector2 = Vector2(W - 226.0 + float(i7) * 40.0, top_pad + 150)
        var pc: Color = Color(0.35, 0.95, 0.55) if bool(td2["lit"]) \
            else Color(0.45, 0.28, 0.32)
        circ(pip, 15, pc)
        ring(pip, 15, Color(1, 1, 1, 0.6), 2.5)
    txt("SENSORS %d/%d" % [lit_count, targets.size()], W - 146,
        top_pad + 196, 26, Color.WHITE, 260)
    txt("MOVES %d  (par %d)" % [moves, _par()], W - 146, top_pad + 234, 26,
        Color(0.99, 0.85, 0.50), 260)
    var tfrac: float = clampf(time_left / TIME_LIMIT, 0.0, 1.0)
    rr(Rect2(W - 252, top_pad + 258, 212, 18), Color(0, 0, 0, 0.45), 9)
    rr(Rect2(W - 252, top_pad + 258, 212.0 * tfrac, 18),
        Color(0.45, 0.95, 1.0) if time_left > 45.0 else Color(0.96, 0.42, 0.38), 9)
    txt("LAB CLOCK %ds" % int(ceil(maxf(time_left, 0.0))), W - 146,
        top_pad + 306, 24, Color(1, 1, 1, 0.85), 260)
    var rb: Rect2 = _reset_rect()
    rr(Rect2(rb.position.x, rb.position.y + 6, rb.size.x, rb.size.y),
        Color(0, 0, 0, 0.4), 18)
    rr(rb, Color(0.24, 0.36, 0.62), 18)
    rr_outline(rb, Color(0.65, 0.88, 1.0, 0.85), 18, 3)
    txt("RESET", rb.get_center().x, rb.get_center().y + 15, 38,
        Color.WHITE, rb.size.x - 16.0)
    if state == "celebrate":
        rr(Rect2(W * 0.5 - 320, H * 0.40, 640, 112),
            Color(0.07, 0.16, 0.20, 0.96), 20)
        rr_outline(Rect2(W * 0.5 - 320, H * 0.40, 640, 112),
            Color(0.45, 1.0, 0.65), 20, 4)
        txt("CHAMBER LIT!", W * 0.5, H * 0.40 + 54, 48,
            Color(0.65, 1.0, 0.75), 600)
        txt("Every sensor is glowing", W * 0.5, H * 0.40 + 92, 27,
            Color.WHITE, 600)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 1.0
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(230, H - 42, W - 460, 38)
    rr(pill, Color(0.05, 0.08, 0.22, 0.94), 12)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Mirrors turn the beam 90 degrees. Blocks stop it cold."
    txt(line, W * 0.5, H - 16, 23, Color.WHITE, W - 500.0)

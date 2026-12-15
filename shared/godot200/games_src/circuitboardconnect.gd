extends "res://scripts/game_base.gd"
## Circuit Board Connect — landscape. Rotate wire tiles so current
## flows from battery to every lamp. 3 boards, BFS connectivity live.

const COLS: int = 6
const ROWS: int = 4
# bits: N=1 E=2 S=4 W=8. Tile codes: .=blank -=straight L=elbow
# T=tee +=cross B=battery(end E) *=lamp(end W) ^=lamp(end S)
const BOARDS: Array = [
    ["......",
     "B--L..",
     "...|..",
     "...L-*"],
    ["..L--*",
     "..|...",
     "B-T-L.",
     "....L*"],
    ["..L--*",
     "..|.|.",
     "B-T-T.",
     "....L*"],
]
# solution rotations per board, row-major strings of digits
const SOLUTIONS: Array = [
    ["000000",
     "000200",
     "000000",
     "000000"],
    ["001000",
     "000000",
     "003020",
     "000000"],
    ["001000",
     "000000",
     "003020",
     "000000"],
]
var level: int = 0
var cells: Array = []
var powered: Array = []
var lamps_lit: int = 0
var lamps_total: int = 0
var moves: int = 0
var time_left: float = 300.0
var state: String = "play"
var state_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Circuit Board Connect",
        "tagline": "Rotate the wires, light every lamp!",
        "howto": ["Tap a wire tile to rotate it 90 degrees.",
            "Current flows from the battery through joined wires.",
            "Light every lamp on the board to complete it.",
            "Three boards before the bench timer runs out!"],
        "bg": Color(0.08, 0.24, 0.22), "accent": Color(1.0, 0.89, 0.47),
        "accent2": Color(0.47, 1.0, 0.75)}

func start_game() -> void:
    level = 0
    moves = 0
    time_left = 300.0
    particles = []
    _load_board()
    msg = "Board 1 - rotate wires to reach the lamp!"
    msg_t = 3.0
    _update_hud()

func _base_mask(code: String) -> int:
    match code:
        "-": return 10
        "|": return 5
        "L": return 3
        "T": return 7
        "+": return 15
        "B": return 2
        "*": return 8
        "^": return 4
    return 0

func _load_board() -> void:
    cells = []
    lamps_total = 0
    var rows: Array = BOARDS[level]
    var sols: Array = SOLUTIONS[level]
    for r in range(ROWS):
        var row: String = String(rows[r])
        var srow: String = String(sols[r])
        for c in range(COLS):
            var code: String = row.substr(c, 1)
            if code == ".":
                # decoy wire tile
                var decoys: Array = ["-", "L", "T"]
                code = String(decoys[rng.randi_range(0, 2)])
                cells.append({"code": code, "sol": -1,
                    "rot": rng.randi_range(0, 3), "fixed": false})
            else:
                var sol: int = int(srow.substr(c, 1))
                var fixed: bool = code == "B" or code == "*" or code == "^"
                if code == "*" or code == "^":
                    lamps_total += 1
                var rot: int = sol
                if not fixed:
                    rot = (sol + rng.randi_range(1, 3)) % 4
                cells.append({"code": code, "sol": sol, "rot": rot, "fixed": fixed})
    state = "play"
    _compute_power()
    _update_hud()

func _mask_of(cell: Dictionary) -> int:
    var m: int = _base_mask(String(cell["code"]))
    var rot: int = int(cell["rot"])
    for i in range(rot):
        m = ((m << 1) & 15) | (m >> 3)
    return m

func _compute_power() -> void:
    powered = []
    for i in range(COLS * ROWS):
        powered.append(false)
    var start: int = -1
    for i in range(cells.size()):
        var cell: Dictionary = cells[i]
        if String(cell["code"]) == "B":
            start = i
    if start < 0:
        return
    var queue: Array = [start]
    powered[start] = true
    var dirs: Array = [[0, -1, 1, 4], [1, 0, 2, 8], [0, 1, 4, 1], [-1, 0, 8, 2]]
    while queue.size() > 0:
        var idx: int = int(queue.pop_front())
        var cx: int = idx % COLS
        var cy: int = idx / COLS
        var cell2: Dictionary = cells[idx]
        var mask: int = _mask_of(cell2)
        for d in dirs:
            var dd: Array = d
            if mask & int(dd[2]) == 0:
                continue
            var nx: int = cx + int(dd[0])
            var ny: int = cy + int(dd[1])
            if nx < 0 or ny < 0 or nx >= COLS or ny >= ROWS:
                continue
            var nidx: int = ny * COLS + nx
            if bool(powered[nidx]):
                continue
            var ncell: Dictionary = cells[nidx]
            if _mask_of(ncell) & int(dd[3]) != 0:
                powered[nidx] = true
                queue.append(nidx)
    lamps_lit = 0
    for i in range(cells.size()):
        var cell3: Dictionary = cells[i]
        var code: String = String(cell3["code"])
        if (code == "*" or code == "^") and bool(powered[i]):
            lamps_lit += 1

func _cell_size() -> float:
    return minf((W - 300.0) / float(COLS), (H - top_pad - 150.0) / float(ROWS))

func _board_origin() -> Vector2:
    var cs: float = _cell_size()
    return Vector2((W - cs * float(COLS)) * 0.5, top_pad + 62.0)

func _cell_rect(c: int, r: int) -> Rect2:
    var cs: float = _cell_size()
    var o: Vector2 = _board_origin()
    return Rect2(o.x + float(c) * cs, o.y + float(r) * cs, cs, cs)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("BOARD %d/3   LAMPS %d/%d   MOVES %d   %ds" % [
            level + 1, lamps_lit, lamps_total, moves, int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func rotate_cell(idx: int) -> bool:
    if state != "play" or idx < 0 or idx >= cells.size():
        return false
    var cell: Dictionary = cells[idx]
    if bool(cell["fixed"]):
        _sfx("ui", 0.7)
        return false
    cell["rot"] = (int(cell["rot"]) + 1) % 4
    cells[idx] = cell
    moves += 1
    var before: int = lamps_lit
    _compute_power()
    _sfx("tap", 0.95 + float(moves % 5) * 0.04)
    if lamps_lit > before:
        _sfx("coin", 1.1)
        msg = "A lamp lights up!"
        msg_t = 1.8
    _update_hud()
    if lamps_lit >= lamps_total and lamps_total > 0:
        if ctx != null:
            ctx.add_score(300)
        level += 1
        if level >= 3:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.end_game(true, "ALL BOARDS POWERED - %d MOVES!" % moves)
        else:
            state = "pause"
            state_t = 1.5
            _sfx("good")
            msg = "Board complete! Next one coming up..."
            msg_t = 2.4
    return true

func tap_at(p: Vector2) -> bool:
    for r in range(ROWS):
        for c in range(COLS):
            if _cell_rect(c, r).has_point(p):
                return rotate_cell(r * COLS + c)
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "play":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "BENCH TIMER OUT - BOARD %d" % (level + 1))
        _update_hud()
    elif state == "pause":
        state_t -= delta
        if state_t <= 0.0:
            _load_board()
            msg = "Board %d - %d lamps to light!" % [level + 1, lamps_total]
            msg_t = 2.4
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 500.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.9:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    for i in range(cells.size()):
        var cell: Dictionary = cells[i]
        if int(cell["sol"]) >= 0:
            cell["rot"] = int(cell["sol"])
            cells[i] = cell
    _compute_power()
    return {"ok": lamps_total > 0 and lamps_lit == lamps_total,
        "lamps": lamps_lit, "total": lamps_total}

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.07, 0.20, 0.19), Color(0.10, 0.30, 0.27))
    # bench backdrop traces
    for i in range(8):
        var yy: float = 60.0 + float(i) * 88.0
        draw_line(Vector2(0, yy), Vector2(W * 0.16, yy), Color(0.47, 1.0, 0.75, 0.16), 5.0)
        draw_line(Vector2(W * 0.84, yy + 30), Vector2(W, yy + 30), Color(0.47, 1.0, 0.75, 0.16), 5.0)
        circ(Vector2(W * 0.16, yy), 7, Color(0.47, 1.0, 0.75, 0.30))
        circ(Vector2(W * 0.84, yy + 30), 7, Color(0.47, 1.0, 0.75, 0.30))
    var cs: float = _cell_size()
    var o: Vector2 = _board_origin()
    rr(Rect2(o.x - 22, o.y - 22, cs * COLS + 44, cs * ROWS + 44), Color(0.09, 0.36, 0.28), 22)
    rr_outline(Rect2(o.x - 22, o.y - 22, cs * COLS + 44, cs * ROWS + 44),
        Color(0.47, 1.0, 0.75, 0.65), 22, 4)
    for r in range(ROWS):
        for c in range(COLS):
            var idx: int = r * COLS + c
            var cell: Dictionary = cells[idx]
            var rect: Rect2 = _cell_rect(c, r)
            var center: Vector2 = rect.get_center()
            var is_powered: bool = bool(powered[idx])
            rr(Rect2(rect.position.x + 4, rect.position.y + 4, cs - 8, cs - 8),
                Color(0.12, 0.44, 0.34) if is_powered else Color(0.10, 0.34, 0.27), 14)
            var code: String = String(cell["code"])
            var mask: int = _mask_of(cell)
            var wire_col: Color = Color(1.0, 0.89, 0.47) if is_powered else Color(0.72, 0.78, 0.72)
            var dirs: Array = [[0, -1, 1], [1, 0, 2], [0, 1, 4], [-1, 0, 8]]
            for d in dirs:
                var dd: Array = d
                if mask & int(dd[2]) != 0:
                    var endp: Vector2 = center + Vector2(float(dd[0]), float(dd[1])) * cs * 0.5
                    draw_line(center, endp, wire_col, 15.0)
                    draw_line(center, endp, Color(1, 1, 1, 0.55) if is_powered else Color(0, 0, 0, 0.18), 5.0)
            circ(center, 13, wire_col)
            if code == "B":
                rr(Rect2(center.x - 34, center.y - 24, 58, 48), Color(0.24, 0.28, 0.38), 8)
                rr(Rect2(center.x + 24, center.y - 11, 12, 22), Color(0.80, 0.84, 0.90), 3)
                txt("+", center.x - 6, center.y + 13, 38, Color(1.0, 0.89, 0.47), 50)
            elif code == "*" or code == "^":
                if is_powered:
                    circ(center, 46 + sin(time * 6.0) * 4.0, Color(1.0, 0.94, 0.62, 0.35))
                circ(center, 30, Color(1.0, 0.94, 0.68) if is_powered else Color(0.55, 0.58, 0.55))
                ring(center, 30, Color(1.0, 0.84, 0.35) if is_powered else Color(0.75, 0.78, 0.75), 5.0)
                star(center, 15, Color(0.95, 0.72, 0.25) if is_powered else Color(0.70, 0.72, 0.70))
            elif not bool(cell["fixed"]):
                circ(rect.position + Vector2(cs - 20, 20), 9, Color(1, 1, 1, 0.35))
    # timer bar
    var tfrac: float = clampf(time_left / 300.0, 0.0, 1.0)
    rr(Rect2(W * 0.5 - 260, H - 74, 520, 16), Color(0, 0, 0, 0.4), 8)
    rr(Rect2(W * 0.5 - 260, H - 74, 520.0 * tfrac, 16),
        Color(0.47, 1.0, 0.75) if time_left > 45.0 else Color(0.95, 0.45, 0.40), 8)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill := Rect2(W * 0.5 - 330, top_pad - 64, 660, 48)
    rr(pill, Color(0.05, 0.18, 0.16, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Gold wires carry current. Tap tiles to rotate."
    txt(line, W * 0.5, top_pad - 33, 26, Color.WHITE, 640)

extends "res://scripts/game_base.gd"
## Stained Glass Window - portrait glass coloring.
## Three arched windows, four glass colors, golden-dot
## clue panes. Edge neighbors must never share a color.
## Built from fixed valid solutions; CHECK when full.

const MAX_CHECKS: int = 8
const COLOR_NAMES: Array = ["Ruby", "Sapphire", "Emerald", "Amber"]

var windows: Array = []
var window_idx: int = 0
var panes: Array = []
var selected_color: int = 0
var checks: int = 0
var conflict_cells: Array = []
var state: String = "play"
var transition_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var shake_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Stained Glass Window", "tagline": "Fill every pane - no neighbors may match!", "howto": ["Pick a glass color from the palette.", "Tap panes to fill them with that color.", "Edge neighbors must never share a color.", "Fill the window, then press CHECK to glow."], "bg": Color(0.14, 0.14, 0.32), "accent": Color(0.95, 0.45, 0.40), "accent2": Color(0.98, 0.80, 0.35)}

func _window_data() -> Array:
    return [
        {"name": "Chapel Dawn", "cols": 4, "rows": 4, "solution": [
            0, 1, 2, 0, 1, 2, 3, 1,
            2, 3, 0, 2, 0, 1, 2, 3
        ]},
        {"name": "Harbor Chapel", "cols": 5, "rows": 4, "solution": [
            0, 1, 0, 2, 1, 2, 3, 1, 3, 0,
            1, 0, 2, 0, 3, 3, 2, 3, 1, 2
        ]},
        {"name": "Cathedral Rose", "cols": 5, "rows": 5, "solution": [
            0, 2, 1, 3, 0, 1, 3, 0, 2, 1,
            2, 0, 3, 1, 2, 3, 1, 2, 0, 3,
            0, 2, 1, 3, 0
        ]}
    ]

func glass_color(idx: int) -> Color:
    match idx:
        0:
            return Color(0.90, 0.28, 0.34)
        1:
            return Color(0.28, 0.50, 0.95)
        2:
            return Color(0.26, 0.80, 0.48)
        3:
            return Color(0.98, 0.72, 0.24)
    return Color.WHITE

func start_game() -> void:
    windows = _window_data()
    window_idx = 0
    selected_color = 0
    state = "play"
    transition_t = -1.0
    particles = []
    shake_t = 0.0
    _start_window()
    msg = "Window 1: Chapel Dawn. No matching neighbors!"
    msg_t = 3.6
    _update_hud()

func _current() -> Dictionary:
    if windows.is_empty():
        return {"name": "", "cols": 4, "rows": 4, "solution": []}
    var d: Dictionary = windows[window_idx]
    return d

func _cols() -> int:
    var d: Dictionary = _current()
    return int(d["cols"])

func _rows() -> int:
    var d: Dictionary = _current()
    return int(d["rows"])

func _solution() -> Array:
    var d: Dictionary = _current()
    var a: Array = d["solution"]
    return a

func is_clue(idx: int) -> bool:
    return idx % 4 == 0

func clue_count(total: int) -> int:
    var count: int = 0
    for i in range(total):
        if is_clue(i):
            count += 1
    return count

func starting_panes(solution: Array) -> Array:
    var out: Array = []
    for i in range(solution.size()):
        if is_clue(i):
            out.append(int(solution[i]))
        else:
            out.append(-1)
    return out

func filled_count(grid: Array) -> int:
    var total: int = 0
    for v in grid:
        if int(v) >= 0:
            total += 1
    return total

func conflict_pairs(grid: Array, cols: int, rows: int) -> Array:
    var out: Array = []
    for row in range(rows):
        for col in range(cols):
            var idx: int = row * cols + col
            var value: int = int(grid[idx])
            if value < 0:
                continue
            if col + 1 < cols and int(grid[idx + 1]) == value:
                out.append([idx, idx + 1])
            if row + 1 < rows and int(grid[idx + cols]) == value:
                out.append([idx, idx + cols])
    return out

func conflict_count(grid: Array, cols: int, rows: int) -> int:
    return conflict_pairs(grid, cols, rows).size()

func is_valid_grid(grid: Array, cols: int, rows: int) -> bool:
    if grid.size() != cols * rows:
        return false
    if filled_count(grid) != grid.size():
        return false
    return conflict_count(grid, cols, rows) == 0

func _start_window() -> void:
    panes = starting_panes(_solution())
    checks = 0
    conflict_cells = []
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("WINDOW %d/3   PANES %d/%d   CHECKS %d/%d" % [window_idx + 1, filled_count(panes), panes.size(), checks, MAX_CHECKS])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-140.0, 140.0), rng.randf_range(-240.0, -50.0)), "t": 0.0, "col": col})

func _cell_size() -> float:
    var by_width: float = 540.0 / float(_cols())
    var by_height: float = 430.0 / float(_rows())
    return minf(by_width, by_height)

func _grid_origin() -> Vector2:
    var cell: float = _cell_size()
    var grid_w: float = cell * float(_cols())
    return Vector2((W - grid_w) * 0.5, top_pad + 222.0)

func _cell_rect(row: int, col: int) -> Rect2:
    var o: Vector2 = _grid_origin()
    var cell: float = _cell_size()
    return Rect2(o.x + float(col) * cell, o.y + float(row) * cell, cell, cell)

func _palette_center(i: int) -> Vector2:
    return Vector2(126.0 + float(i) * 156.0, top_pad + 772.0)

func _clear_rect() -> Rect2:
    return Rect2(70.0, top_pad + 872.0, 250.0, 72.0)

func _check_rect() -> Rect2:
    return Rect2(350.0, top_pad + 872.0, 300.0, 72.0)

func _fill_pane(row: int, col: int) -> void:
    var idx: int = row * _cols() + col
    if is_clue(idx):
        msg = "Golden-dot panes are set by the glazier."
        msg_t = 1.8
        _sfx("tap", 0.75)
        return
    conflict_cells = []
    if int(panes[idx]) == selected_color:
        panes[idx] = -1
        msg = "Pane lifted out. Pick a color and refill."
        msg_t = 1.8
        _sfx("tap", 0.7)
        _update_hud()
        return
    panes[idx] = selected_color
    var rect: Rect2 = _cell_rect(row, col)
    _burst(rect.get_center(), glass_color(selected_color), 6)
    _sfx("pop", 0.85 + float(selected_color) * 0.09)
    if filled_count(panes) >= panes.size():
        msg = "Window full! Press CHECK to test the glow."
    else:
        msg = "%s glass set. %d of %d panes filled." % [str(COLOR_NAMES[selected_color]), filled_count(panes), panes.size()]
    msg_t = 1.8
    _update_hud()

func _press_check() -> void:
    checks += 1
    if is_valid_grid(panes, _cols(), _rows()):
        var points: int = maxi(300, 700 + panes.size() * 10 - checks * 40)
        var d: Dictionary = _current()
        state = "celebrate"
        transition_t = 2.2
        conflict_cells = []
        _sfx("good", 1.1)
        _sfx("coin", 1.2)
        _burst(Vector2(W * 0.5, top_pad + 460.0), Color(0.98, 0.80, 0.35), 38)
        if ctx != null:
            ctx.add_score(points)
        msg = "%s glows in the sunlight! +%d" % [str(d["name"]), points]
        msg_t = 2.6
        _update_hud()
        return
    _sfx("bad", 0.85)
    shake_t = 0.45
    var pairs: Array = conflict_pairs(panes, _cols(), _rows())
    conflict_cells = []
    for entry in pairs:
        var pair: Array = entry
        conflict_cells.append(int(pair[0]))
        conflict_cells.append(int(pair[1]))
    if checks >= MAX_CHECKS:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "THE GLASS CRACKED!")
        _update_hud()
        return
    var filled: int = filled_count(panes)
    if filled < panes.size():
        msg = "%d panes still empty. Fill them all first!" % (panes.size() - filled)
    else:
        msg = "%d neighbor pair(s) share a color - marked with X." % pairs.size()
    msg_t = 3.0
    _update_hud()

func _next_window() -> void:
    transition_t = -1.0
    if window_idx >= windows.size() - 1:
        state = "over"
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 460.0), Color(0.95, 0.45, 0.40), 44)
        if ctx != null:
            ctx.add_score(500)
            ctx.end_game(true, "MASTER GLAZIER - ALL 3 WINDOWS!")
        _update_hud()
        return
    window_idx += 1
    state = "play"
    _start_window()
    var d: Dictionary = _current()
    msg = "Window %d: %s. Bigger glass, same rule." % [window_idx + 1, str(d["name"])]
    msg_t = 3.0
    _sfx("power", 1.0)
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if state == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_window()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 420.0 * delta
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
        if _check_rect().has_point(p):
            _press_check()
            return
        if _clear_rect().has_point(p):
            panes = starting_panes(_solution())
            conflict_cells = []
            msg = "Loose panes cleared. Clues remain set."
            msg_t = 2.0
            _sfx("ui", 0.8)
            _update_hud()
            return
        for i in range(4):
            if p.distance_to(_palette_center(i)) <= 58.0:
                selected_color = i
                _sfx("tap", 0.9 + float(i) * 0.08)
                msg = "%s glass in hand. Tap a pane." % str(COLOR_NAMES[i])
                msg_t = 1.8
                return
        var o: Vector2 = _grid_origin()
        var cell: float = _cell_size()
        var col: int = int(floor((p.x - o.x) / cell))
        var row: int = int(floor((p.y - o.y) / cell))
        if row >= 0 and row < _rows() and col >= 0 and col < _cols():
            _fill_pane(row, col)

func smoke_exercise() -> Dictionary:
    var data: Array = _window_data()
    var sizes: Array = [16, 20, 25]
    var clue_counts: Array = [4, 5, 7]
    var solutions_ok: bool = data.size() == 3
    for i in range(data.size()):
        var d: Dictionary = data[i]
        var cols: int = int(d["cols"])
        var rows: int = int(d["rows"])
        var solution: Array = d["solution"]
        if solution.size() != int(sizes[i]):
            solutions_ok = false
        if not is_valid_grid(solution, cols, rows):
            solutions_ok = false
        if conflict_count(solution, cols, rows) != 0:
            solutions_ok = false
        if clue_count(solution.size()) != int(clue_counts[i]):
            solutions_ok = false
        var start: Array = starting_panes(solution)
        if filled_count(start) != int(clue_counts[i]):
            solutions_ok = false
        for idx in range(solution.size()):
            if is_clue(idx) and int(start[idx]) != int(solution[idx]):
                solutions_ok = false
    var first: Dictionary = data[0]
    var broken: Array = []
    var sol1: Array = first["solution"]
    for v in sol1:
        broken.append(int(v))
    broken[1] = int(broken[0])
    var broken_ok: bool = conflict_count(broken, 4, 4) >= 1
    broken_ok = broken_ok and not is_valid_grid(broken, 4, 4)
    var empty: Array = starting_panes(sol1)
    var empty_ok: bool = not is_valid_grid(empty, 4, 4)
    var ok: bool = solutions_ok and broken_ok and empty_ok
    return {"ok": ok, "windows": data.size(), "solutions_valid": solutions_ok, "broken_conflicts": conflict_count(broken, 4, 4)}

func _draw_cards() -> void:
    var y: float = top_pad + 74.0
    var d: Dictionary = _current()
    var left: Rect2 = Rect2(40.0, y, 340.0, 88.0)
    var right: Rect2 = Rect2(400.0, y, 280.0, 88.0)
    rr(Rect2(left.position.x, y + 6.0, left.size.x, left.size.y), Color(0, 0, 0, 0.42), 20)
    rr(left, Color(0.42, 0.24, 0.48, 0.97), 20)
    rr_outline(left, Color(0.98, 0.80, 0.35, 0.80), 20, 3)
    txt(str(d["name"]).to_upper(), left.position.x + 170.0, y + 40.0, 30, Color.WHITE, 320.0)
    txt("WINDOW %d OF 3" % (window_idx + 1), left.position.x + 170.0, y + 72.0, 23, Color(0.95, 0.88, 1.0), 320.0)
    rr(Rect2(right.position.x, y + 6.0, right.size.x, right.size.y), Color(0, 0, 0, 0.42), 20)
    rr(right, Color(0.20, 0.38, 0.54, 0.97), 20)
    rr_outline(right, Color(0.72, 0.90, 1.0, 0.80), 20, 3)
    txt("PANES %d / %d" % [filled_count(panes), panes.size()], right.position.x + 140.0, y + 40.0, 30, Color.WHITE, 260.0)
    for i in range(MAX_CHECKS):
        var cx: float = right.position.x + 140.0 + (float(i) - 3.5) * 31.0
        var col: Color = Color(1, 1, 1, 0.25) if i < checks else Color(0.98, 0.80, 0.35)
        circ(Vector2(cx, y + 66.0), 9.0, col)

func _draw_window() -> void:
    var o: Vector2 = _grid_origin()
    var cell: float = _cell_size()
    var grid_w: float = cell * float(_cols())
    var grid_h: float = cell * float(_rows())
    var shake: float = 0.0
    if shake_t > 0.0:
        shake = sin(time * 70.0) * 5.0 * shake_t
    var frame: Rect2 = Rect2(o.x - 30.0 + shake, o.y - 58.0, grid_w + 60.0, grid_h + 88.0)
    circ(Vector2(W * 0.5 + shake, frame.position.y + 34.0), frame.size.x * 0.5, Color(0.36, 0.30, 0.48))
    rr(Rect2(frame.position.x, frame.position.y + 34.0, frame.size.x, frame.size.y - 34.0), Color(0.36, 0.30, 0.48), 18)
    circ(Vector2(W * 0.5 + shake, frame.position.y + 34.0), frame.size.x * 0.5 - 16.0, Color(0.20, 0.20, 0.40))
    rr(Rect2(frame.position.x + 16.0, frame.position.y + 34.0, frame.size.x - 32.0, frame.size.y - 50.0), Color(0.20, 0.20, 0.40), 14)
    var rose: Vector2 = Vector2(W * 0.5 + shake, frame.position.y + 30.0)
    for i in range(8):
        var ang: float = float(i) * TAU / 8.0 + time * 0.15
        circ(rose + Vector2(cos(ang), sin(ang)) * 30.0, 17.0, glass_color(i % 4))
    circ(rose, 19.0, Color(0.98, 0.80, 0.35))
    ring(rose, 50.0, Color(0.12, 0.12, 0.24), 6.0)
    var glow: float = 0.0
    if state == "celebrate" or state == "over":
        glow = 0.30 + sin(time * 4.0) * 0.12
    for row in range(_rows()):
        for col in range(_cols()):
            var idx: int = row * _cols() + col
            var rect: Rect2 = _cell_rect(row, col)
            rect.position.x += shake
            var inner: Rect2 = rect.grow(-4.0)
            var value: int = int(panes[idx])
            if value < 0:
                rr(inner, Color(0.86, 0.90, 0.98, 0.30), 9)
                var c: Vector2 = inner.get_center()
                txt("?", c.x, c.y + 11.0, 32, Color(1, 1, 1, 0.55), 50.0)
            else:
                var colr: Color = glass_color(value)
                if glow > 0.0:
                    rr(inner.grow(5.0), Color(colr.r, colr.g, colr.b, glow), 12)
                rr(inner, colr, 9)
                rr(Rect2(inner.position.x + 9.0, inner.position.y + 8.0, inner.size.x - 18.0, 15.0), Color(1, 1, 1, 0.30), 6)
                var c2: Vector2 = inner.get_center()
                circ(c2 + Vector2(-inner.size.x * 0.24, inner.size.y * 0.22), 7.0, Color(1, 1, 1, 0.35))
            rr_outline(inner, Color(0.12, 0.12, 0.24), 9, 4)
            if is_clue(idx):
                circ(inner.position + Vector2(17.0, 17.0), 8.0, Color(0.98, 0.80, 0.35))
                ring(inner.position + Vector2(17.0, 17.0), 8.0, Color(0.45, 0.32, 0.10), 2.5)
            if conflict_cells.has(idx):
                var c3: Vector2 = inner.get_center()
                var arm: float = inner.size.x * 0.30
                draw_line(c3 + Vector2(-arm, -arm), c3 + Vector2(arm, arm), Color(0.85, 0.15, 0.18), 4.5)
                draw_line(c3 + Vector2(arm, -arm), c3 + Vector2(-arm, arm), Color(0.85, 0.15, 0.18), 4.5)

func _draw_palette_and_buttons() -> void:
    txt("GLASS PALETTE", W * 0.5, top_pad + 724.0, 26, Color(0.92, 0.90, 1.0), W - 90.0)
    for i in range(4):
        var center: Vector2 = _palette_center(i)
        circ(center + Vector2(0.0, 5.0), 50.0, Color(0, 0, 0, 0.42))
        circ(center, 50.0, Color(0.24, 0.22, 0.44))
        circ(center, 43.0, glass_color(i))
        circ(center + Vector2(-14.0, -16.0), 11.0, Color(1, 1, 1, 0.55))
        if i == selected_color and state == "play":
            ring(center, 57.0 + sin(time * 5.0) * 2.5, Color(0.98, 0.80, 0.35), 5.0)
        txt(str(COLOR_NAMES[i]), center.x, center.y + 76.0, 22, Color.WHITE, 140.0)
    var clear_rect: Rect2 = _clear_rect()
    var check_rect: Rect2 = _check_rect()
    var clear_col: Color = Color(0.45, 0.38, 0.62)
    var check_col: Color = Color(0.26, 0.72, 0.45)
    if state != "play":
        clear_col = clear_col.darkened(0.35)
        check_col = check_col.darkened(0.35)
    rr(Rect2(clear_rect.position.x, clear_rect.position.y + 5.0, clear_rect.size.x, clear_rect.size.y), Color(0, 0, 0, 0.42), 18)
    rr(clear_rect, clear_col, 18)
    rr_outline(clear_rect, Color(1, 1, 1, 0.65), 18, 3)
    txt("CLEAR", clear_rect.position.x + clear_rect.size.x * 0.5, clear_rect.position.y + 48.0, 30, Color.WHITE, clear_rect.size.x - 20.0)
    rr(Rect2(check_rect.position.x, check_rect.position.y + 5.0, check_rect.size.x, check_rect.size.y), Color(0, 0, 0, 0.42), 18)
    rr(check_rect, check_col, 18)
    rr_outline(check_rect, Color(1, 1, 1, 0.70), 18, 3)
    txt("CHECK GLOW", check_rect.position.x + check_rect.size.x * 0.5, check_rect.position.y + 48.0, 31, Color.WHITE, check_rect.size.x - 20.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.22, 0.20, 0.46), Color(0.09, 0.09, 0.24))
    for i in range(8):
        var px: float = 48.0 + float(i) * 92.0
        var bob: float = sin(time * 2.0 + float(i) * 1.2) * 3.0
        rr(Rect2(px - 16.0, top_pad - 52.0 + bob, 32.0, 32.0), Color(glass_color(i % 4).r, glass_color(i % 4).g, glass_color(i % 4).b, 0.75), 7)
    txt("STAINED GLASS WINDOW", W * 0.5, top_pad + 48.0, 39, Color.WHITE, W - 56.0)
    _draw_cards()
    _draw_window()
    _draw_palette_and_buttons()
    for i in range(3):
        var cx: float = W * 0.5 + (float(i) - 1.0) * 56.0
        var done: bool = i < window_idx or state == "over"
        var col: Color = Color(0.98, 0.80, 0.35) if done else Color(1, 1, 1, 0.30)
        if i == window_idx and state != "over":
            col = Color(0.95, 0.45, 0.40)
        star(Vector2(cx, H - 140.0), 15.0, col)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.16, 0.16, 0.38, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.80, 0.35, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "No two edge neighbors may share a color."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 110.0)

extends "res://scripts/game_base.gd"
## Pixel Art Studio - portrait copy-the-pattern painting.
## A target picture sits at the top; recreate it pixel by
## pixel on the big grid below. Tap a palette color, then
## tap or drag across cells to paint. Press CHECK to see
## your match percentage - wrong cells flash red. A perfect
## copy earns a bonus that shrinks with every extra check.
## Copy all three patterns to win the studio showcase.

const GRID: int = 10
const CELL: float = 54.0
const COLORS: int = 6

var patterns: Array = []
var pattern_idx: int = 0
var grid: Array = []
var selected: int = 1
var moves: int = 0
var checks: int = 0
var last_match: int = -1
var wrong_cells: Array = []
var wrong_t: float = 0.0
var painting: bool = false
var state: String = "play"
var transition_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Pixel Art Studio", "tagline": "Copy the target picture, one pixel at a time!", "howto": ["Study the target picture at the top.", "Tap a color, then tap or drag to paint.", "The eraser clears pixels back to blank.", "Press CHECK - 100 percent completes it!"], "bg": Color(0.16, 0.14, 0.34), "accent": Color(0.98, 0.50, 0.62), "accent2": Color(0.42, 0.84, 0.98)}

func _pattern_data() -> Array:
    return [
        {"name": "Sweet Heart", "rows": [
            ".11....11.",
            "1111..1111",
            "1211111111",
            "1111111111",
            ".11111111.",
            "..111111..",
            "...1111...",
            "....11....",
            "....11....",
            ".........."
        ]},
        {"name": "Rocket Ship", "rows": [
            "....11....",
            "...1111...",
            "...1441...",
            "...1441...",
            "..111111..",
            "..111111..",
            ".11.11.11.",
            ".11.33.11.",
            "....33....",
            "...3..3..."
        ]},
        {"name": "Studio Cat", "rows": [
            ".33....33.",
            ".323..323.",
            ".33355333.",
            "3333333333",
            "3663333663",
            "3333223333",
            "3333333333",
            ".33333333.",
            "..33..33..",
            ".........."
        ]}
    ]

func palette_color(num: int) -> Color:
    match num:
        1:
            return Color(0.94, 0.32, 0.38)
        2:
            return Color(0.99, 0.68, 0.78)
        3:
            return Color(0.98, 0.70, 0.28)
        4:
            return Color(0.38, 0.68, 0.98)
        5:
            return Color(0.42, 0.84, 0.52)
        6:
            return Color(0.20, 0.18, 0.28)
    return Color(0.96, 0.95, 0.98)

func start_game() -> void:
    patterns = _pattern_data()
    pattern_idx = 0
    state = "play"
    transition_t = -1.0
    particles = []
    _start_pattern()
    msg = "Pattern 1: Sweet Heart. Paint the big grid to match!"
    msg_t = 3.6
    _update_hud()

func _current() -> Dictionary:
    if patterns.is_empty():
        return {"name": "", "rows": []}
    var d: Dictionary = patterns[pattern_idx]
    return d

func _rows() -> Array:
    var d: Dictionary = _current()
    var a: Array = d["rows"]
    return a

func target_grid(rows: Array) -> Array:
    var out: Array = []
    for r in range(GRID):
        var line: String = ""
        if r < rows.size():
            line = str(rows[r])
        for c in range(GRID):
            var num: int = 0
            if c < line.length():
                var ch: String = line.substr(c, 1)
                if ch != ".":
                    num = int(ch)
            out.append(num)
    return out

func pattern_valid(rows: Array) -> bool:
    if rows.size() != GRID:
        return false
    var painted: int = 0
    for r in range(GRID):
        var line: String = str(rows[r])
        if line.length() != GRID:
            return false
        for c in range(GRID):
            var ch: String = line.substr(c, 1)
            if ch == ".":
                continue
            var num: int = int(ch)
            if num < 1 or num > COLORS:
                return false
            painted += 1
    return painted > 12

func match_percent(mine: Array, target: Array) -> int:
    var total: int = mini(mine.size(), target.size())
    if total <= 0:
        return 0
    var same: int = 0
    for i in range(total):
        if int(mine[i]) == int(target[i]):
            same += 1
    return int(float(same) * 100.0 / float(total))

func wrong_list(mine: Array, target: Array) -> Array:
    var out: Array = []
    var total: int = mini(mine.size(), target.size())
    for i in range(total):
        if int(mine[i]) != int(target[i]):
            out.append(i)
    return out

func paint_cell(cells: Array, idx: int, color_num: int) -> bool:
    if idx < 0 or idx >= cells.size():
        return false
    if int(cells[idx]) == color_num:
        return false
    cells[idx] = color_num
    return true

func _start_pattern() -> void:
    grid = []
    for i in range(GRID * GRID):
        grid.append(0)
    selected = 1
    moves = 0
    checks = 0
    last_match = -1
    wrong_cells = []
    wrong_t = 0.0
    painting = false
    _update_hud()

func _grid_origin() -> Vector2:
    return Vector2((W - CELL * float(GRID)) * 0.5, top_pad + 372.0)

func _target_origin() -> Vector2:
    return Vector2(58.0, top_pad + 188.0)

func _check_rect() -> Rect2:
    return Rect2(292.0, top_pad + 258.0, 196.0, 78.0)

func _clear_rect() -> Rect2:
    return Rect2(504.0, top_pad + 258.0, 158.0, 78.0)

func _palette_y() -> float:
    return H - 228.0

func _swatch_rect(i: int) -> Rect2:
    return Rect2(56.0 + float(i) * 88.0, _palette_y(), 78.0, 70.0)

func _update_hud() -> void:
    if ctx != null:
        var match_text: String = "--"
        if last_match >= 0:
            match_text = "%d%%" % last_match
        ctx.set_hud("ART %d/3   MATCH %s   CHECKS %d" % [pattern_idx + 1, match_text, checks])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-300.0, -70.0)), "t": 0.0, "col": col})

func _paint_at(p: Vector2) -> void:
    var o: Vector2 = _grid_origin()
    var col: int = int(floor((p.x - o.x) / CELL))
    var row: int = int(floor((p.y - o.y) / CELL))
    if row < 0 or row >= GRID or col < 0 or col >= GRID:
        return
    var idx: int = row * GRID + col
    if paint_cell(grid, idx, selected):
        moves += 1
        wrong_cells = []
        wrong_t = 0.0
        _sfx("tap", 0.85 + float(selected) * 0.07)
        var center: Vector2 = Vector2(o.x + float(col) * CELL + CELL * 0.5, o.y + float(row) * CELL + CELL * 0.5)
        _burst(center, palette_color(selected), 3)

func _press_check() -> void:
    checks += 1
    var target: Array = target_grid(_rows())
    last_match = match_percent(grid, target)
    wrong_cells = wrong_list(grid, target)
    if last_match >= 100:
        _complete_pattern()
        return
    wrong_t = 1.4
    if last_match >= 85:
        msg = "%d%% match - so close! Red cells are wrong." % last_match
        _sfx("good", 0.9)
    elif last_match >= 55:
        msg = "%d%% match. Fix the flashing red cells." % last_match
        _sfx("ui", 0.9)
    else:
        msg = "%d%% match. Compare with the target again." % last_match
        _sfx("bad", 0.8)
    msg_t = 2.8
    _update_hud()

func _complete_pattern() -> void:
    var d: Dictionary = _current()
    var bonus: int = maxi(200, 560 - checks * 60)
    state = "celebrate"
    transition_t = 2.0
    wrong_cells = []
    wrong_t = 0.0
    _sfx("coin", 1.2)
    _sfx("good", 1.05)
    var o: Vector2 = _grid_origin()
    for i in range(6):
        var p: Vector2 = Vector2(o.x + 70.0 + float(i) * 82.0, o.y + 120.0 + float(i % 3) * 150.0)
        _burst(p, palette_color(i + 1), 12)
    if ctx != null:
        ctx.add_score(bonus)
    msg = "Perfect copy of %s! Bonus +%d." % [str(d["name"]), bonus]
    msg_t = 2.6
    _update_hud()

func _next_pattern() -> void:
    transition_t = -1.0
    if pattern_idx >= patterns.size() - 1:
        state = "over"
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 560.0), Color(0.98, 0.50, 0.62), 42)
        if ctx != null:
            ctx.add_score(400)
            ctx.end_game(true, "PIXEL MASTER - ALL 3 PICTURES COPIED!")
        _update_hud()
        return
    pattern_idx += 1
    state = "play"
    _start_pattern()
    var d: Dictionary = _current()
    msg = "Pattern %d: %s. Blank canvas, fresh pixels!" % [pattern_idx + 1, str(d["name"])]
    msg_t = 3.0
    _sfx("power", 0.95)
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if wrong_t > 0.0:
        wrong_t -= delta
    if state == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_pattern()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 470.0 * delta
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
    if is_release(event):
        painting = false
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        if _check_rect().has_point(p):
            _press_check()
            return
        if _clear_rect().has_point(p):
            _start_pattern()
            msg = "Canvas wiped clean. Start again!"
            msg_t = 2.0
            _sfx("ui", 0.75)
            _update_hud()
            return
        for i in range(COLORS + 1):
            if _swatch_rect(i).has_point(p):
                selected = i
                _sfx("ui", 0.9 + float(i) * 0.06)
                if selected == 0:
                    msg = "Eraser selected - tap pixels to clear them."
                else:
                    msg = "Color %d on your brush." % selected
                msg_t = 1.8
                return
        painting = true
        _paint_at(p)
    elif event is InputEventScreenDrag and painting:
        var drag: InputEventScreenDrag = event
        _paint_at(drag.position)

func smoke_exercise() -> Dictionary:
    var data: Array = _pattern_data()
    var valid: bool = data.size() == 3
    for entry in data:
        var d: Dictionary = entry
        var rows: Array = d["rows"]
        if not pattern_valid(rows):
            valid = false
    var first: Dictionary = data[0]
    var first_rows: Array = first["rows"]
    var target: Array = target_grid(first_rows)
    var perfect: int = match_percent(target, target)
    var altered: Array = target.duplicate()
    paint_cell(altered, 0, 5)
    var imperfect: int = match_percent(altered, target)
    var repaint_same: bool = paint_cell(altered, 0, 5)
    var ok: bool = valid and perfect == 100 and imperfect == 99 and not repaint_same
    ok = ok and wrong_list(altered, target).size() == 1
    return {"ok": ok, "patterns": data.size(), "perfect": perfect, "one_off": imperfect}

func _draw_cards() -> void:
    var y: float = top_pad + 74.0
    var d: Dictionary = _current()
    var match_text: String = "--%"
    if last_match >= 0:
        match_text = "%d%%" % last_match
    var cards: Array = [
        [Rect2(40.0, y, 280.0, 82.0), str(d["name"]).to_upper(), "pattern %d of 3" % (pattern_idx + 1), Color(0.42, 0.24, 0.52, 0.97)],
        [Rect2(340.0, y, 160.0, 82.0), match_text, "last check", Color(0.20, 0.48, 0.62, 0.97)],
        [Rect2(520.0, y, 160.0, 82.0), str(moves), "brush moves", Color(0.62, 0.34, 0.24, 0.97)]
    ]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[3]
        rr(Rect2(rect.position.x, rect.position.y + 6.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 20)
        rr(rect, col, 20)
        rr_outline(rect, Color(1, 1, 1, 0.60), 20, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 42.0, 32, Color.WHITE, rect.size.x - 20.0)
        txt(str(e[2]), rect.position.x + rect.size.x * 0.5, rect.position.y + 70.0, 21, Color(1, 1, 1, 0.88), rect.size.x - 20.0)

func _draw_target_and_buttons() -> void:
    var o: Vector2 = _target_origin()
    var mini: float = 15.0
    txt("TARGET", o.x + mini * 5.0, o.y - 14.0, 26, Color(0.85, 0.90, 1.0), 200.0)
    var frame: Rect2 = Rect2(o.x - 10.0, o.y - 10.0, mini * 10.0 + 20.0, mini * 10.0 + 20.0)
    rr(Rect2(frame.position.x, frame.position.y + 6.0, frame.size.x, frame.size.y), Color(0, 0, 0, 0.40), 18)
    rr(frame, Color(0.96, 0.95, 0.98), 18)
    rr_outline(frame, Color(0.98, 0.86, 0.42), 18, 4)
    var target: Array = target_grid(_rows())
    for r in range(GRID):
        for c in range(GRID):
            var num: int = int(target[r * GRID + c])
            var rect: Rect2 = Rect2(o.x + float(c) * mini + 1.0, o.y + float(r) * mini + 1.0, mini - 2.0, mini - 2.0)
            if num == 0:
                var checker: Color = Color(0.90, 0.90, 0.94) if (r + c) % 2 == 0 else Color(0.82, 0.82, 0.88)
                rr(rect, checker, 3)
            else:
                rr(rect, palette_color(num), 3)
    var panel: Rect2 = Rect2(292.0, top_pad + 172.0, 370.0, 70.0)
    rr(panel, Color(0.22, 0.20, 0.46, 0.96), 18)
    rr_outline(panel, Color(0.62, 0.72, 1.0, 0.65), 18, 3)
    txt("CHECKS USED: %d" % checks, panel.position.x + 185.0, panel.position.y + 32.0, 27, Color.WHITE, 350.0)
    txt("bonus shrinks with each check", panel.position.x + 185.0, panel.position.y + 58.0, 21, Color(0.82, 0.88, 1.0), 350.0)
    var check: Rect2 = _check_rect()
    rr(Rect2(check.position.x, check.position.y + 6.0, check.size.x, check.size.y), Color(0, 0, 0, 0.40), 20)
    rr(check, Color(0.30, 0.72, 0.42), 20)
    rr_outline(check, Color(0.85, 1.0, 0.85), 20, 4)
    txt("CHECK", check.position.x + 98.0, check.position.y + 52.0, 36, Color.WHITE, 180.0)
    var clear: Rect2 = _clear_rect()
    rr(Rect2(clear.position.x, clear.position.y + 6.0, clear.size.x, clear.size.y), Color(0, 0, 0, 0.40), 20)
    rr(clear, Color(0.52, 0.36, 0.62), 20)
    rr_outline(clear, Color(1, 1, 1, 0.65), 20, 3)
    txt("CLEAR", clear.position.x + 79.0, clear.position.y + 52.0, 32, Color.WHITE, 146.0)

func _draw_grid() -> void:
    var o: Vector2 = _grid_origin()
    var frame: Rect2 = Rect2(o.x - 16.0, o.y - 16.0, CELL * float(GRID) + 32.0, CELL * float(GRID) + 32.0)
    rr(Rect2(frame.position.x, frame.position.y + 8.0, frame.size.x, frame.size.y), Color(0, 0, 0, 0.42), 26)
    rr(frame, Color(0.24, 0.22, 0.48), 26)
    rr_outline(frame, Color(0.62, 0.72, 1.0, 0.75), 26, 4)
    var flash: float = 0.55 + sin(time * 14.0) * 0.45
    for r in range(GRID):
        for c in range(GRID):
            var idx: int = r * GRID + c
            var rect: Rect2 = Rect2(o.x + float(c) * CELL + 2.0, o.y + float(r) * CELL + 2.0, CELL - 4.0, CELL - 4.0)
            var num: int = int(grid[idx])
            if num == 0:
                var checker: Color = Color(0.94, 0.94, 0.97) if (r + c) % 2 == 0 else Color(0.84, 0.85, 0.92)
                rr(rect, checker, 7)
            else:
                rr(rect, palette_color(num), 7)
                circ(rect.position + Vector2(14.0, 12.0), 5.0, Color(1, 1, 1, 0.45))
            if wrong_t > 0.0 and wrong_cells.has(idx):
                rr(rect, Color(0.95, 0.26, 0.24, flash * 0.55), 7)
                rr_outline(rect, Color(0.95, 0.26, 0.24), 7, 5)
                draw_line(rect.position + Vector2(12.0, 12.0), rect.position + rect.size - Vector2(12.0, 12.0), Color.WHITE, 5.0)
                draw_line(rect.position + Vector2(rect.size.x - 12.0, 12.0), rect.position + Vector2(12.0, rect.size.y - 12.0), Color.WHITE, 5.0)

func _draw_palette() -> void:
    for i in range(COLORS + 1):
        var rect: Rect2 = _swatch_rect(i)
        var lift: float = 8.0 if i == selected else 0.0
        var draw_rect: Rect2 = Rect2(rect.position.x, rect.position.y - lift, rect.size.x, rect.size.y)
        rr(Rect2(draw_rect.position.x, draw_rect.position.y + 5.0, draw_rect.size.x, draw_rect.size.y), Color(0, 0, 0, 0.38), 16)
        if i == 0:
            rr(draw_rect, Color(0.98, 0.82, 0.88), 16)
            rr(Rect2(draw_rect.position.x, draw_rect.position.y + 38.0, draw_rect.size.x, 32.0), Color(0.62, 0.72, 0.98), 16)
            txt("ERASE", draw_rect.position.x + 39.0, draw_rect.position.y + 62.0, 20, Color.WHITE, 74.0)
        else:
            rr(draw_rect, palette_color(i), 16)
            circ(draw_rect.position + Vector2(17.0, 15.0), 6.0, Color(1, 1, 1, 0.55))
            txt(str(i), draw_rect.position.x + 39.0, draw_rect.position.y + 48.0, 34, Color.WHITE, 70.0)
        var outline_col: Color = Color(0.98, 0.86, 0.42) if i == selected else Color(1, 1, 1, 0.35)
        rr_outline(draw_rect, outline_col, 16, 5 if i == selected else 3)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.24, 0.20, 0.52), Color(0.10, 0.09, 0.28))
    for i in range(7):
        var px: float = 52.0 + float(i) * 104.0
        var bob: float = sin(time * 2.4 + float(i) * 1.3) * 4.0
        rr(Rect2(px, top_pad - 44.0 + bob, 22.0, 22.0), palette_color(i % COLORS + 1), 5)
    txt("PIXEL ART STUDIO", W * 0.5, top_pad + 48.0, 42, Color.WHITE, W - 60.0)
    _draw_cards()
    _draw_target_and_buttons()
    _draw_grid()
    _draw_palette()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        rr(Rect2(ppos.x - 5.0, ppos.y - 5.0, 10.0, 10.0), Color(pcol.r, pcol.g, pcol.b, a2), 3)
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.14, 0.12, 0.34, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.86, 0.42, 0.6), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Copy the target, then press CHECK."
    txt(line, W * 0.5, H - 70.0, 25, Color.WHITE, W - 100.0)

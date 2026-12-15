extends "res://scripts/game_base.gd"
## Color by Number Garden - portrait coloring pictures.
## Three garden pictures hide behind numbered cells. Pick a
## color from the palette, then tap every cell carrying its
## number. Right taps bloom with color; wrong taps cost a
## mistake. Three hints flash the cells you still need.
## Finish all three pictures to win the garden show.

const GRID: int = 12
const CELL: float = 48.0
const COLORS: int = 7

var pictures: Array = []
var pic_idx: int = 0
var filled: Array = []
var selected: int = 1
var mistakes: int = 0
var hints_left: int = 3
var hint_t: float = 0.0
var pop_idx: int = -1
var pop_t: float = 0.0
var wrong_idx: int = -1
var wrong_t: float = 0.0
var state: String = "play"
var transition_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Color by Number Garden", "tagline": "Match the numbers and watch the garden bloom!", "howto": ["Tap a color in the palette at the bottom.", "Tap cells showing that color's number.", "Wrong numbers cost a mistake - check first!", "Complete 3 pictures. Hints flash your cells."], "bg": Color(0.72, 0.90, 0.98), "accent": Color(0.94, 0.42, 0.58), "accent2": Color(0.36, 0.72, 0.38)}

func _picture_data() -> Array:
    return [
        {"name": "Rose Garden", "rows": [
            "............",
            "...111111...",
            "..11122111..",
            "..11222211..",
            "...111111...",
            ".....33.....",
            ".444.33.444.",
            "..44433444..",
            ".....33.....",
            "..5..33..5..",
            ".555.33.555.",
            "333333333333"
        ]},
        {"name": "Tulip Row", "rows": [
            "............",
            ".66...11..77",
            ".666..111.77",
            "..6....1....",
            "..3....3...3",
            ".433..433.43",
            "..3....3...3",
            "..3....3...3",
            ".5.3..5.3...",
            "555...555...",
            "333333333333",
            "444444444444"
        ]},
        {"name": "Sunflower", "rows": [
            "..7..22..7..",
            ".7772222777.",
            "..722111227.",
            ".7211111127.",
            ".7211111127.",
            "..722111227.",
            ".7772222777.",
            ".....33.....",
            ".444.33.444.",
            "..44433444..",
            ".....33.....",
            "333333333333"
        ]}
    ]

func palette_color(num: int) -> Color:
    match num:
        1:
            return Color(0.94, 0.42, 0.58)
        2:
            return Color(0.99, 0.82, 0.30)
        3:
            return Color(0.28, 0.62, 0.32)
        4:
            return Color(0.55, 0.84, 0.45)
        5:
            return Color(0.42, 0.68, 0.98)
        6:
            return Color(0.66, 0.46, 0.92)
        7:
            return Color(0.98, 0.58, 0.24)
    return Color.WHITE

func start_game() -> void:
    pictures = _picture_data()
    pic_idx = 0
    mistakes = 0
    hints_left = 3
    state = "play"
    transition_t = -1.0
    particles = []
    _start_picture()
    msg = "Picture 1: Rose Garden. Pick a color, tap its numbers!"
    msg_t = 3.6
    _update_hud()

func _current() -> Dictionary:
    if pictures.is_empty():
        return {"name": "", "rows": []}
    var d: Dictionary = pictures[pic_idx]
    return d

func _rows() -> Array:
    var d: Dictionary = _current()
    var a: Array = d["rows"]
    return a

func cell_number(rows: Array, row: int, col: int) -> int:
    if row < 0 or row >= rows.size():
        return 0
    var line: String = str(rows[row])
    if col < 0 or col >= line.length():
        return 0
    var ch: String = line.substr(col, 1)
    if ch == ".":
        return 0
    return int(ch)

func picture_valid(rows: Array) -> bool:
    if rows.size() != GRID:
        return false
    var numbered: int = 0
    for r in range(GRID):
        var line: String = str(rows[r])
        if line.length() != GRID:
            return false
        for c in range(GRID):
            var num: int = cell_number(rows, r, c)
            if num < 0 or num > COLORS:
                return false
            if num > 0:
                numbered += 1
    return numbered > 20

func count_numbered(rows: Array) -> int:
    var total: int = 0
    for r in range(rows.size()):
        for c in range(GRID):
            if cell_number(rows, r, c) > 0:
                total += 1
    return total

func judge_fill(cell_num: int, chosen: int) -> bool:
    return cell_num > 0 and cell_num == chosen

func _start_picture() -> void:
    filled = []
    for i in range(GRID * GRID):
        filled.append(false)
    selected = 1
    hint_t = 0.0
    pop_idx = -1
    wrong_idx = -1
    _update_hud()

func _filled_count() -> int:
    var total: int = 0
    for v in filled:
        if bool(v):
            total += 1
    return total

func _remaining_of(num: int) -> int:
    var rows: Array = _rows()
    var total: int = 0
    for r in range(GRID):
        for c in range(GRID):
            if cell_number(rows, r, c) == num and not bool(filled[r * GRID + c]):
                total += 1
    return total

func _grid_origin() -> Vector2:
    return Vector2((W - CELL * float(GRID)) * 0.5, top_pad + 196.0)

func _palette_y() -> float:
    return H - 252.0

func _swatch_rect(i: int) -> Rect2:
    return Rect2(44.0 + float(i) * 72.0, _palette_y(), 64.0, 88.0)

func _hint_rect() -> Rect2:
    return Rect2(556.0, _palette_y(), 120.0, 88.0)

func _update_hud() -> void:
    if ctx != null:
        var total: int = count_numbered(_rows())
        var pct: int = 0
        if total > 0:
            pct = int(float(_filled_count()) * 100.0 / float(total))
        ctx.set_hud("PICTURE %d/3   %d%% DONE   HINTS %d" % [pic_idx + 1, pct, hints_left])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-160.0, 160.0), rng.randf_range(-280.0, -60.0)), "t": 0.0, "col": col})

func _cell_center(row: int, col: int) -> Vector2:
    var o: Vector2 = _grid_origin()
    return Vector2(o.x + float(col) * CELL + CELL * 0.5, o.y + float(row) * CELL + CELL * 0.5)

func _tap_cell(row: int, col: int) -> void:
    var idx: int = row * GRID + col
    if bool(filled[idx]):
        return
    var num: int = cell_number(_rows(), row, col)
    if num == 0:
        msg = "That patch is sky - no number to color."
        msg_t = 1.8
        _sfx("ui", 0.85)
        return
    if judge_fill(num, selected):
        filled[idx] = true
        pop_idx = idx
        pop_t = 0.35
        _sfx("pop", 0.95 + float(selected) * 0.05)
        _burst(_cell_center(row, col), palette_color(num), 7)
        if ctx != null:
            ctx.add_score(15)
        if _filled_count() >= count_numbered(_rows()):
            _complete_picture()
        elif _remaining_of(selected) == 0:
            msg = "Color %d is all done - pick another!" % selected
            msg_t = 2.2
            _sfx("good", 1.1)
    else:
        mistakes += 1
        wrong_idx = idx
        wrong_t = 0.6
        msg = "That cell is %d, not %d. Look again!" % [num, selected]
        msg_t = 2.2
        _sfx("bad", 0.8)
        if ctx != null:
            ctx.add_score(-10)
    _update_hud()

func _use_hint() -> void:
    if hints_left <= 0:
        msg = "No hints left - trust your eyes!"
        msg_t = 2.0
        _sfx("bad", 0.75)
        return
    if _remaining_of(selected) == 0:
        msg = "Color %d has no cells left. Pick another first!" % selected
        msg_t = 2.2
        _sfx("ui", 0.85)
        return
    hints_left -= 1
    hint_t = 1.6
    msg = "Flashing every unfilled %d for you!" % selected
    msg_t = 2.2
    _sfx("power", 1.1)
    _update_hud()

func _complete_picture() -> void:
    var d: Dictionary = _current()
    var bonus: int = maxi(150, 420 - mistakes * 8)
    state = "reveal"
    transition_t = 2.2
    _sfx("coin", 1.15)
    _sfx("good", 1.0)
    for i in range(5):
        var p: Vector2 = _cell_center(2 + i * 2, 2 + i * 2)
        _burst(p, palette_color(i + 1), 12)
    if ctx != null:
        ctx.add_score(bonus)
    msg = "%s blooms! Bonus +%d. Admire it..." % [str(d["name"]), bonus]
    msg_t = 2.6
    _update_hud()

func _next_picture() -> void:
    transition_t = -1.0
    if pic_idx >= pictures.size() - 1:
        state = "over"
        var clean_bonus: int = maxi(0, 500 - mistakes * 20)
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 460.0), Color(0.94, 0.42, 0.58), 40)
        if ctx != null:
            ctx.add_score(clean_bonus)
            ctx.end_game(true, "GARDEN SHOW CHAMPION - 3 PICTURES!")
        _update_hud()
        return
    pic_idx += 1
    state = "play"
    _start_picture()
    var d: Dictionary = _current()
    msg = "Picture %d: %s. Fresh numbers await!" % [pic_idx + 1, str(d["name"])]
    msg_t = 3.0
    _sfx("power", 0.95)
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if hint_t > 0.0:
        hint_t -= delta
    if pop_t > 0.0:
        pop_t -= delta
    if wrong_t > 0.0:
        wrong_t -= delta
    if state == "reveal" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_picture()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 460.0 * delta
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
        if _hint_rect().has_point(p):
            _use_hint()
            return
        for i in range(COLORS):
            if _swatch_rect(i).has_point(p):
                selected = i + 1
                hint_t = 0.0
                _sfx("ui", 0.9 + float(selected) * 0.06)
                msg = "Color %d selected - %d cells to find." % [selected, _remaining_of(selected)]
                msg_t = 2.0
                _update_hud()
                return
        var o: Vector2 = _grid_origin()
        var col: int = int(floor((p.x - o.x) / CELL))
        var row: int = int(floor((p.y - o.y) / CELL))
        if row >= 0 and row < GRID and col >= 0 and col < GRID:
            _tap_cell(row, col)

func smoke_exercise() -> Dictionary:
    var data: Array = _picture_data()
    var valid: bool = data.size() == 3
    var totals: Array = []
    for entry in data:
        var d: Dictionary = entry
        var rows: Array = d["rows"]
        if not picture_valid(rows):
            valid = false
        totals.append(count_numbered(rows))
    var first: Dictionary = data[0]
    var first_rows: Array = first["rows"]
    var sample: int = cell_number(first_rows, 1, 3)
    var ok: bool = valid and sample == 1
    ok = ok and judge_fill(3, 3) and not judge_fill(3, 4) and not judge_fill(0, 1)
    return {"ok": ok, "pictures": data.size(), "totals": totals, "sample": sample}

func _draw_cards() -> void:
    var y: float = top_pad + 74.0
    var d: Dictionary = _current()
    var total: int = count_numbered(_rows())
    var pct: int = 0
    if total > 0:
        pct = int(float(_filled_count()) * 100.0 / float(total))
    var left: Rect2 = Rect2(40.0, y, 300.0, 88.0)
    var mid: Rect2 = Rect2(360.0, y, 150.0, 88.0)
    var right: Rect2 = Rect2(530.0, y, 150.0, 88.0)
    rr(Rect2(left.position.x, y + 6.0, left.size.x, left.size.y), Color(0, 0, 0, 0.22), 20)
    rr(left, Color(0.20, 0.42, 0.28, 0.97), 20)
    rr_outline(left, Color(0.85, 1.0, 0.80), 20, 3)
    txt(str(d["name"]).to_upper(), left.position.x + 150.0, y + 40.0, 30, Color.WHITE, 285.0)
    txt("picture %d of 3" % (pic_idx + 1), left.position.x + 150.0, y + 72.0, 23, Color(0.88, 1.0, 0.86), 285.0)
    rr(Rect2(mid.position.x, y + 6.0, mid.size.x, mid.size.y), Color(0, 0, 0, 0.22), 20)
    rr(mid, Color(0.94, 0.42, 0.58, 0.97), 20)
    rr_outline(mid, Color(1, 1, 1, 0.75), 20, 3)
    txt("%d%%" % pct, mid.position.x + 75.0, y + 48.0, 38, Color.WHITE, 140.0)
    txt("bloomed", mid.position.x + 75.0, y + 76.0, 21, Color(1, 1, 1, 0.9), 140.0)
    rr(Rect2(right.position.x, y + 6.0, right.size.x, right.size.y), Color(0, 0, 0, 0.22), 20)
    rr(right, Color(0.42, 0.34, 0.62, 0.97), 20)
    rr_outline(right, Color(1, 1, 1, 0.75), 20, 3)
    txt(str(mistakes), right.position.x + 75.0, y + 48.0, 38, Color.WHITE, 140.0)
    txt("mistakes", right.position.x + 75.0, y + 76.0, 21, Color(1, 1, 1, 0.9), 140.0)

func _draw_grid() -> void:
    var o: Vector2 = _grid_origin()
    var frame: Rect2 = Rect2(o.x - 16.0, o.y - 16.0, CELL * float(GRID) + 32.0, CELL * float(GRID) + 32.0)
    rr(Rect2(frame.position.x, frame.position.y + 8.0, frame.size.x, frame.size.y), Color(0, 0, 0, 0.28), 26)
    rr(frame, Color(0.99, 0.98, 0.94), 26)
    rr_outline(frame, Color(0.55, 0.78, 0.52), 26, 4)
    var rows: Array = _rows()
    var flash: float = 0.55 + sin(time * 14.0) * 0.45
    for r in range(GRID):
        for c in range(GRID):
            var idx: int = r * GRID + c
            var rect: Rect2 = Rect2(o.x + float(c) * CELL + 2.0, o.y + float(r) * CELL + 2.0, CELL - 4.0, CELL - 4.0)
            var num: int = cell_number(rows, r, c)
            if num == 0:
                var sky: Color = Color(0.86, 0.94, 1.0) if (r + c) % 2 == 0 else Color(0.80, 0.91, 0.99)
                rr(rect, sky, 8)
            elif bool(filled[idx]) or state == "reveal" or state == "over":
                var grow: float = 0.0
                if idx == pop_idx and pop_t > 0.0:
                    grow = pop_t * 14.0
                rr(rect.grow(grow), palette_color(num), 9)
                circ(rect.position + Vector2(13.0, 11.0), 4.5, Color(1, 1, 1, 0.45))
            else:
                rr(rect, Color(0.97, 0.96, 0.92), 8)
                rr_outline(rect, Color(0.78, 0.76, 0.70), 8, 2)
                var hinted: bool = hint_t > 0.0 and num == selected
                if hinted:
                    rr(rect, Color(1.0, 0.90, 0.35, flash * 0.75), 8)
                    rr_outline(rect, Color(0.98, 0.72, 0.16), 8, 4)
                var num_col: Color = Color(0.42, 0.40, 0.38)
                if num == selected:
                    num_col = palette_color(num).darkened(0.25)
                txt(str(num), rect.position.x + rect.size.x * 0.5, rect.position.y + 33.0, 27, num_col, 42.0)
            if idx == wrong_idx and wrong_t > 0.0:
                rr_outline(rect, Color(0.95, 0.30, 0.28, wrong_t + 0.3), 8, 5)

func _draw_palette() -> void:
    var total: int = count_numbered(_rows())
    var pct: float = 0.0
    if total > 0:
        pct = float(_filled_count()) / float(total)
    var bar: Rect2 = Rect2(72.0, _palette_y() - 44.0, W - 144.0, 24.0)
    rr(bar, Color(0.30, 0.42, 0.34, 0.35), 12)
    if pct > 0.01:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * pct, bar.size.y), Color(0.36, 0.72, 0.38), 12)
    rr_outline(bar, Color(0.36, 0.58, 0.38), 12, 3)
    for i in range(COLORS):
        var rect: Rect2 = _swatch_rect(i)
        var num: int = i + 1
        var left_count: int = _remaining_of(num)
        var lift: float = 8.0 if num == selected else 0.0
        var draw_rect: Rect2 = Rect2(rect.position.x, rect.position.y - lift, rect.size.x, rect.size.y)
        rr(Rect2(draw_rect.position.x, draw_rect.position.y + 5.0, draw_rect.size.x, draw_rect.size.y), Color(0, 0, 0, 0.25), 16)
        var body: Color = palette_color(num)
        if left_count == 0:
            body = body.lerp(Color(0.75, 0.75, 0.75), 0.55)
        rr(draw_rect, body, 16)
        var outline_col: Color = Color.WHITE if num == selected else Color(0, 0, 0, 0.18)
        rr_outline(draw_rect, outline_col, 16, 5 if num == selected else 3)
        circ(draw_rect.position + Vector2(16.0, 14.0), 6.0, Color(1, 1, 1, 0.55))
        txt(str(num), draw_rect.position.x + 32.0, draw_rect.position.y + 50.0, 36, Color.WHITE, 56.0)
        var left_text: String = "done" if left_count == 0 else "%d left" % left_count
        txt(left_text, draw_rect.position.x + 32.0, draw_rect.position.y + 78.0, 18, Color(1, 1, 1, 0.92), 62.0)
    var hint: Rect2 = _hint_rect()
    rr(Rect2(hint.position.x, hint.position.y + 5.0, hint.size.x, hint.size.y), Color(0, 0, 0, 0.25), 16)
    var hint_col: Color = Color(0.99, 0.82, 0.30) if hints_left > 0 else Color(0.72, 0.70, 0.66)
    rr(hint, hint_col, 16)
    rr_outline(hint, Color(0.72, 0.52, 0.12), 16, 4)
    star(hint.position + Vector2(60.0, 30.0), 16.0, Color(0.55, 0.38, 0.08))
    txt("HINT %d" % hints_left, hint.position.x + 60.0, hint.position.y + 72.0, 26, Color(0.40, 0.28, 0.06), 112.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.78, 0.93, 0.99), Color(0.72, 0.90, 0.74))
    circ(Vector2(66.0, top_pad - 26.0), 30.0, Color(0.99, 0.88, 0.42, 0.9))
    circ(Vector2(66.0, top_pad - 26.0), 42.0, Color(0.99, 0.88, 0.42, 0.30))
    for i in range(5):
        var fx: float = 150.0 + float(i) * 128.0
        var sway: float = sin(time * 2.0 + float(i) * 1.5) * 4.0
        star(Vector2(fx + sway, top_pad - 28.0), 13.0, palette_color(i + 1))
    txt("COLOR BY NUMBER GARDEN", W * 0.5, top_pad + 48.0, 38, Color(0.18, 0.38, 0.24), W - 60.0)
    _draw_cards()
    _draw_grid()
    _draw_palette()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.18, 0.38, 0.24, 0.97), 14)
    rr_outline(pill, Color(0.85, 1.0, 0.80, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Pick a color, then hunt its numbers."
    txt(line, W * 0.5, H - 70.0, 25, Color.WHITE, W - 100.0)

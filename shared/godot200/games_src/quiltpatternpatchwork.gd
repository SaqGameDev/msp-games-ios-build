extends "res://scripts/game_base.gd"
## Quilt Pattern Patchwork - portrait mirror quilting.
## Three quilts on a 6 by 6 patch grid. The left half is
## already sewn; mirror it onto the right half so the quilt
## is perfectly symmetrical. Pick a fabric from the basket,
## tap right-half patches to sew them, then press CHECK.
## Six failed checks per quilt and the seams give up.

const COLS: int = 6
const ROWS: int = 6
const HALF: int = 3
const CELL: float = 82.0
const MAX_CHECKS: int = 6
const FABRIC_NAMES: Array = ["Rose", "Teal", "Sunny", "Plum"]

var quilts: Array = []
var quilt_idx: int = 0
var player: Array = []
var selected_color: int = 0
var checks: int = 0
var state: String = "play"
var transition_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var shake_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Quilt Pattern Patchwork", "tagline": "Mirror the left half onto the right, patch by patch!", "howto": ["The left half of the quilt is already sewn.", "Pick a fabric, then tap right-half patches.", "Mirror each patch across the center line.", "Press CHECK when the quilt is symmetrical."], "bg": Color(0.94, 0.87, 0.76), "accent": Color(0.85, 0.38, 0.45), "accent2": Color(0.22, 0.58, 0.56)}

func _quilt_data() -> Array:
    return [
        {"name": "Rose Garden", "left": [[0, 1, 0], [1, 2, 1], [0, 2, 3], [0, 2, 3], [1, 2, 1], [0, 1, 0]]},
        {"name": "Harbor Lights", "left": [[3, 3, 0], [3, 0, 1], [0, 1, 2], [0, 1, 2], [3, 0, 1], [3, 3, 0]]},
        {"name": "Sunny Meadow", "left": [[1, 0, 2], [0, 3, 3], [2, 3, 0], [2, 3, 0], [0, 3, 3], [1, 0, 2]]}
    ]

func fabric_color(idx: int) -> Color:
    match idx:
        0:
            return Color(0.88, 0.38, 0.45)
        1:
            return Color(0.22, 0.62, 0.60)
        2:
            return Color(0.98, 0.78, 0.30)
        3:
            return Color(0.52, 0.36, 0.72)
    return Color.WHITE

func start_game() -> void:
    quilts = _quilt_data()
    quilt_idx = 0
    selected_color = 0
    state = "play"
    transition_t = -1.0
    particles = []
    shake_t = 0.0
    _start_quilt()
    msg = "Quilt 1: Rose Garden. Mirror the left half!"
    msg_t = 3.6
    _update_hud()

func _current() -> Dictionary:
    if quilts.is_empty():
        return {"name": "", "left": []}
    var d: Dictionary = quilts[quilt_idx]
    return d

func _left() -> Array:
    var d: Dictionary = _current()
    var a: Array = d["left"]
    return a

func mirror_col(col: int) -> int:
    return COLS - 1 - col

func expected_at(left: Array, row: int, col: int) -> int:
    var source_col: int = col
    if col >= HALF:
        source_col = mirror_col(col)
    var row_data: Array = left[row]
    return int(row_data[source_col])

func empty_player() -> Array:
    var out: Array = []
    for i in range(ROWS * HALF):
        out.append(-1)
    return out

func perfect_player(left: Array) -> Array:
    var out: Array = []
    for row in range(ROWS):
        for col in range(HALF, COLS):
            out.append(expected_at(left, row, col))
    return out

func count_correct(mine: Array, left: Array) -> int:
    var total: int = 0
    var idx: int = 0
    for row in range(ROWS):
        for col in range(HALF, COLS):
            if idx < mine.size() and int(mine[idx]) == expected_at(left, row, col):
                total += 1
            idx += 1
    return total

func filled_count(mine: Array) -> int:
    var total: int = 0
    for v in mine:
        if int(v) >= 0:
            total += 1
    return total

func is_complete(mine: Array, left: Array) -> bool:
    return count_correct(mine, left) == ROWS * HALF

func _start_quilt() -> void:
    player = empty_player()
    checks = 0
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("QUILT %d/3   SEWN %d/18   CHECKS %d/%d" % [quilt_idx + 1, filled_count(player), checks, MAX_CHECKS])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-140.0, 140.0), rng.randf_range(-240.0, -50.0)), "t": 0.0, "col": col})

func _grid_origin() -> Vector2:
    return Vector2((W - CELL * float(COLS)) * 0.5, top_pad + 214.0)

func _cell_rect(row: int, col: int) -> Rect2:
    var o: Vector2 = _grid_origin()
    return Rect2(o.x + float(col) * CELL, o.y + float(row) * CELL, CELL, CELL)

func _fabric_center(i: int) -> Vector2:
    return Vector2(126.0 + float(i) * 156.0, top_pad + 800.0)

func _check_rect() -> Rect2:
    return Rect2(170.0, top_pad + 892.0, 380.0, 72.0)

func _sew(row: int, col: int) -> void:
    var idx: int = row * HALF + (col - HALF)
    if int(player[idx]) == selected_color:
        player[idx] = -1
        msg = "Patch unpicked. Choose a fabric and sew again."
        msg_t = 1.8
        _sfx("tap", 0.7)
        _update_hud()
        return
    player[idx] = selected_color
    var rect: Rect2 = _cell_rect(row, col)
    _burst(rect.get_center(), fabric_color(selected_color), 6)
    _sfx("pop", 0.85 + float(selected_color) * 0.09)
    if filled_count(player) >= ROWS * HALF:
        msg = "All 18 patches sewn. Press CHECK!"
    else:
        msg = "%s patch sewn. %d of 18 done." % [str(FABRIC_NAMES[selected_color]), filled_count(player)]
    msg_t = 1.8
    _update_hud()

func _press_check() -> void:
    checks += 1
    var correct: int = count_correct(player, _left())
    if is_complete(player, _left()):
        var points: int = maxi(300, 900 - checks * 80)
        var d: Dictionary = _current()
        state = "celebrate"
        transition_t = 2.2
        _sfx("good", 1.1)
        _sfx("coin", 1.15)
        _burst(Vector2(W * 0.5, top_pad + 480.0), Color(0.98, 0.78, 0.30), 36)
        if ctx != null:
            ctx.add_score(points)
        msg = "%s is perfectly symmetrical! +%d" % [str(d["name"]), points]
        msg_t = 2.6
        _update_hud()
        return
    _sfx("bad", 0.85)
    shake_t = 0.45
    if checks >= MAX_CHECKS:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "THE SEAMS GAVE UP!")
        _update_hud()
        return
    var filled: int = filled_count(player)
    if filled < ROWS * HALF:
        msg = "%d patches still empty. Mirror every one!" % (ROWS * HALF - filled)
    else:
        msg = "%d of 18 patches mirror correctly. Keep sewing!" % correct
    msg_t = 3.0
    _update_hud()

func _next_quilt() -> void:
    transition_t = -1.0
    if quilt_idx >= quilts.size() - 1:
        state = "over"
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 480.0), Color(0.88, 0.38, 0.45), 44)
        if ctx != null:
            ctx.add_score(500)
            ctx.end_game(true, "MASTER QUILTER - ALL 3 QUILTS!")
        _update_hud()
        return
    quilt_idx += 1
    state = "play"
    _start_quilt()
    var d: Dictionary = _current()
    msg = "Quilt %d: %s. Fresh right half to mirror." % [quilt_idx + 1, str(d["name"])]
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
            _next_quilt()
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
        for i in range(4):
            if p.distance_to(_fabric_center(i)) <= 58.0:
                selected_color = i
                _sfx("tap", 0.9 + float(i) * 0.08)
                msg = "%s fabric in hand. Tap a right-half patch." % str(FABRIC_NAMES[i])
                msg_t = 1.8
                return
        var o: Vector2 = _grid_origin()
        var col: int = int(floor((p.x - o.x) / CELL))
        var row: int = int(floor((p.y - o.y) / CELL))
        if row >= 0 and row < ROWS and col >= HALF and col < COLS:
            _sew(row, col)
        elif row >= 0 and row < ROWS and col >= 0 and col < HALF:
            msg = "That half is sewn. Mirror it on the right!"
            msg_t = 1.8
            _sfx("tap", 0.75)

func smoke_exercise() -> Dictionary:
    var data: Array = _quilt_data()
    var shapes_ok: bool = data.size() == 3
    for entry in data:
        var d: Dictionary = entry
        var left: Array = d["left"]
        if left.size() != ROWS:
            shapes_ok = false
        for row_data in left:
            var row_arr: Array = row_data
            if row_arr.size() != HALF:
                shapes_ok = false
            for v in row_arr:
                var c: int = int(v)
                if c < 0 or c > 3:
                    shapes_ok = false
    var mirror_ok: bool = mirror_col(3) == 2 and mirror_col(4) == 1 and mirror_col(5) == 0
    mirror_ok = mirror_ok and mirror_col(0) == 5 and mirror_col(2) == 3
    var first: Dictionary = data[0]
    var left1: Array = first["left"]
    var spots_ok: bool = expected_at(left1, 0, 3) == 0 and expected_at(left1, 0, 4) == 1
    spots_ok = spots_ok and expected_at(left1, 0, 5) == 0 and expected_at(left1, 2, 3) == 3
    spots_ok = spots_ok and expected_at(left1, 2, 5) == 0 and expected_at(left1, 1, 4) == 2
    var perfect: Array = perfect_player(left1)
    var perfect_ok: bool = perfect.size() == 18 and count_correct(perfect, left1) == 18
    perfect_ok = perfect_ok and is_complete(perfect, left1)
    var flipped: Array = perfect.duplicate()
    flipped[0] = (int(flipped[0]) + 1) % 4
    var flipped_ok: bool = count_correct(flipped, left1) == 17 and not is_complete(flipped, left1)
    var empty_ok: bool = filled_count(empty_player()) == 0 and count_correct(empty_player(), left1) == 0
    var ok: bool = shapes_ok and mirror_ok and spots_ok and perfect_ok and flipped_ok and empty_ok
    return {"ok": ok, "quilts": data.size(), "perfect": count_correct(perfect, left1), "flipped": count_correct(flipped, left1)}

func _draw_cards() -> void:
    var y: float = top_pad + 74.0
    var d: Dictionary = _current()
    var left: Rect2 = Rect2(40.0, y, 340.0, 88.0)
    var right: Rect2 = Rect2(400.0, y, 280.0, 88.0)
    rr(Rect2(left.position.x, y + 6.0, left.size.x, left.size.y), Color(0, 0, 0, 0.20), 20)
    rr(left, Color(0.62, 0.30, 0.36, 0.97), 20)
    rr_outline(left, Color(1.0, 0.88, 0.72), 20, 3)
    txt(str(d["name"]).to_upper(), left.position.x + 170.0, y + 40.0, 31, Color.WHITE, 320.0)
    txt("QUILT %d OF 3" % (quilt_idx + 1), left.position.x + 170.0, y + 72.0, 23, Color(1.0, 0.88, 0.72), 320.0)
    rr(Rect2(right.position.x, y + 6.0, right.size.x, right.size.y), Color(0, 0, 0, 0.20), 20)
    rr(right, Color(0.20, 0.50, 0.48, 0.97), 20)
    rr_outline(right, Color(0.78, 0.95, 0.90), 20, 3)
    txt("SEWN %d / 18" % filled_count(player), right.position.x + 140.0, y + 40.0, 30, Color.WHITE, 260.0)
    for i in range(MAX_CHECKS):
        var cx: float = right.position.x + 140.0 + (float(i) - 2.5) * 36.0
        var col: Color = Color(1, 1, 1, 0.30) if i < checks else Color(0.98, 0.78, 0.30)
        circ(Vector2(cx, y + 66.0), 10.0, col)

func _draw_patch(rect: Rect2, color_idx: int, sewn: bool) -> void:
    var inner: Rect2 = rect.grow(-4.0)
    if color_idx < 0:
        rr(inner, Color(0.97, 0.93, 0.84), 10)
        rr_outline(inner, Color(0.65, 0.55, 0.45, 0.55), 10, 2)
        var c: Vector2 = inner.get_center()
        txt("?", c.x, c.y + 12.0, 34, Color(0.65, 0.55, 0.45, 0.65), 50.0)
        return
    var col: Color = fabric_color(color_idx)
    rr(Rect2(inner.position.x, inner.position.y + 3.0, inner.size.x, inner.size.y), Color(0, 0, 0, 0.16), 10)
    rr(inner, col, 10)
    rr(Rect2(inner.position.x + 8.0, inner.position.y + 7.0, inner.size.x - 16.0, 14.0), Color(1, 1, 1, 0.20), 6)
    var c2: Vector2 = inner.get_center()
    if color_idx == 0:
        circ(c2, 15.0, Color(1, 1, 1, 0.35))
        circ(c2, 7.0, Color(1, 1, 1, 0.55))
    elif color_idx == 1:
        draw_line(c2 + Vector2(-22.0, 14.0), c2 + Vector2(22.0, -14.0), Color(1, 1, 1, 0.40), 6.0)
        draw_line(c2 + Vector2(-22.0, -2.0), c2 + Vector2(8.0, -20.0), Color(1, 1, 1, 0.30), 6.0)
    elif color_idx == 2:
        star(c2, 19.0, Color(1, 1, 1, 0.45))
    else:
        ring(c2, 16.0, Color(1, 1, 1, 0.45), 5.0)
        circ(c2, 5.0, Color(1, 1, 1, 0.60))
    var stitch: Color = Color(1, 1, 1, 0.75) if sewn else Color(1, 1, 1, 0.45)
    var inset: Rect2 = inner.grow(-9.0)
    for k in range(4):
        var t: float = float(k) / 4.0
        var top_p: Vector2 = Vector2(inset.position.x + inset.size.x * t, inset.position.y)
        draw_line(top_p, top_p + Vector2(9.0, 0.0), stitch, 3.0)
        var bot_p: Vector2 = Vector2(inset.position.x + inset.size.x * t, inset.position.y + inset.size.y)
        draw_line(bot_p, bot_p + Vector2(9.0, 0.0), stitch, 3.0)
        var left_p: Vector2 = Vector2(inset.position.x, inset.position.y + inset.size.y * t)
        draw_line(left_p, left_p + Vector2(0.0, 9.0), stitch, 3.0)
        var right_p: Vector2 = Vector2(inset.position.x + inset.size.x, inset.position.y + inset.size.y * t)
        draw_line(right_p, right_p + Vector2(0.0, 9.0), stitch, 3.0)

func _draw_quilt() -> void:
    var o: Vector2 = _grid_origin()
    var shake: float = 0.0
    if shake_t > 0.0:
        shake = sin(time * 70.0) * 5.0 * shake_t
    var frame: Rect2 = Rect2(o.x - 22.0 + shake, o.y - 40.0, CELL * float(COLS) + 44.0, CELL * float(ROWS) + 66.0)
    draw_line(Vector2(frame.position.x - 14.0, o.y - 30.0), Vector2(frame.position.x + frame.size.x + 14.0, o.y - 30.0), Color(0.45, 0.32, 0.22), 10.0)
    circ(Vector2(frame.position.x - 18.0, o.y - 30.0), 13.0, Color(0.58, 0.40, 0.26))
    circ(Vector2(frame.position.x + frame.size.x + 18.0, o.y - 30.0), 13.0, Color(0.58, 0.40, 0.26))
    rr(Rect2(frame.position.x, frame.position.y + 7.0, frame.size.x, frame.size.y), Color(0, 0, 0, 0.20), 20)
    rr(frame, Color(0.98, 0.95, 0.88), 20)
    rr_outline(frame, Color(0.72, 0.58, 0.44), 20, 3)
    var left: Array = _left()
    for row in range(ROWS):
        for col in range(COLS):
            var rect: Rect2 = _cell_rect(row, col)
            rect.position.x += shake
            if col < HALF:
                _draw_patch(rect, expected_at(left, row, col), true)
            else:
                var idx: int = row * HALF + (col - HALF)
                _draw_patch(rect, int(player[idx]), true)
    var mid_x: float = o.x + CELL * float(HALF) + shake
    for k in range(12):
        var y0: float = o.y + float(k) * CELL * 0.5 + 6.0
        draw_line(Vector2(mid_x, y0), Vector2(mid_x, y0 + 26.0), Color(0.85, 0.38, 0.45), 5.0)
    txt("MIRROR LINE", W * 0.5, o.y + CELL * float(ROWS) + 34.0, 22, Color(0.62, 0.34, 0.38), 260.0)

func _draw_basket_and_check() -> void:
    txt("FABRIC BASKET", W * 0.5, top_pad + 762.0, 26, Color(0.42, 0.32, 0.26), W - 90.0)
    for i in range(4):
        var center: Vector2 = _fabric_center(i)
        circ(center + Vector2(0.0, 5.0), 52.0, Color(0, 0, 0, 0.22))
        circ(center, 52.0, Color(0.98, 0.95, 0.88))
        circ(center, 44.0, fabric_color(i))
        circ(center + Vector2(-14.0, -16.0), 11.0, Color(1, 1, 1, 0.45))
        if i == selected_color and state == "play":
            ring(center, 58.0 + sin(time * 5.0) * 2.5, Color(0.85, 0.38, 0.45), 5.0)
        txt(str(FABRIC_NAMES[i]), center.x, center.y + 78.0, 22, Color(0.42, 0.32, 0.26), 140.0)
    var rect: Rect2 = _check_rect()
    var col: Color = Color(0.22, 0.62, 0.45)
    if state != "play":
        col = col.darkened(0.35)
    rr(Rect2(rect.position.x, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.30), 18)
    rr(rect, col, 18)
    rr_outline(rect, Color(1, 1, 1, 0.70), 18, 3)
    txt("CHECK SYMMETRY", rect.position.x + rect.size.x * 0.5, rect.position.y + 48.0, 31, Color.WHITE, rect.size.x - 20.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.96, 0.90, 0.79), Color(0.87, 0.75, 0.60))
    for i in range(8):
        var px: float = 46.0 + float(i) * 92.0
        var bob: float = sin(time * 1.9 + float(i) * 1.2) * 3.0
        rr(Rect2(px - 17.0, top_pad - 52.0 + bob, 34.0, 34.0), Color(fabric_color(i % 4).r, fabric_color(i % 4).g, fabric_color(i % 4).b, 0.70), 8)
    txt("QUILT PATTERN PATCHWORK", W * 0.5, top_pad + 48.0, 38, Color(0.40, 0.28, 0.24), W - 56.0)
    _draw_cards()
    _draw_quilt()
    _draw_basket_and_check()
    for i in range(3):
        var cx: float = W * 0.5 + (float(i) - 1.0) * 56.0
        var done: bool = i < quilt_idx or state == "over"
        var col: Color = Color(0.85, 0.38, 0.45) if done else Color(0.55, 0.46, 0.38, 0.45)
        if i == quilt_idx and state != "over":
            col = Color(0.22, 0.58, 0.56)
        star(Vector2(cx, H - 140.0), 15.0, col)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.34, 0.26, 0.24, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.82, 0.55, 0.70), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Mirror the left half across the red line."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 110.0)

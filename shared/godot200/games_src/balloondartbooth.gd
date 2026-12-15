extends "res://scripts/game_base.gd"
## Balloon Dart Booth - portrait carnival game.
## Sixteen balloons on the booth board, one of them golden.
## Drag to move the crosshair - it wobbles as you aim, so time
## your throw - then release (or tap THROW) to fling a dart.
## Pop balloons for points, clear a whole row to earn two
## bonus darts, and clear the board or beat the score target
## before your darts run out.

const COLS: int = 4
const ROWS: int = 4
const GRID_X0: float = 140.0
const GRID_Y0: float = 356.0
const COL_GAP: float = 147.0
const ROW_GAP: float = 156.0
const BALLOON_R: float = 58.0
const POP_RADIUS: float = 64.0
const DARTS_START: int = 14
const TARGET_SCORE: int = 450
const ROW_BONUS_DARTS: int = 2

var balloons: Array = []
var darts_left: int = DARTS_START
var total_score: int = 0
var popped: int = 0
var row_bonus_given: Array = [false, false, false, false]
var aim_pos: Vector2 = Vector2(360.0, 590.0)
var dragging: bool = false
var state: String = "aim"
var dart_t: float = 0.0
var dart_from: Vector2 = Vector2(360.0, 1086.0)
var dart_to: Vector2 = Vector2(360.0, 590.0)
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var flash_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Balloon Dart Booth", "tagline": "Steady... steady... POP!", "howto": ["Drag to aim - the crosshair wobbles!", "Release or tap THROW to fling a dart.", "Clear a row for +2 bonus darts. Gold = 120.", "Clear the board or score 450 to win!"], "bg": Color(0.34, 0.14, 0.38), "accent": Color(0.96, 0.48, 0.62), "accent2": Color(0.99, 0.82, 0.40)}

func cell_center(col: int, row: int) -> Vector2:
    return Vector2(GRID_X0 + float(col) * COL_GAP, GRID_Y0 + float(row) * ROW_GAP)

func cell_from_pos(p: Vector2) -> Vector2i:
    var col: int = clampi(int(round((p.x - GRID_X0) / COL_GAP)), 0, COLS - 1)
    var row: int = clampi(int(round((p.y - GRID_Y0) / ROW_GAP)), 0, ROWS - 1)
    return Vector2i(col, row)

func pop_success(dist: float) -> bool:
    return dist <= POP_RADIUS

func balloon_value(kind: int) -> int:
    if kind == 2:
        return 120
    if kind == 1:
        return 60
    return 30

func row_is_complete(popped_in_row: int) -> bool:
    return popped_in_row >= COLS

func wobble_offset(t: float) -> Vector2:
    return Vector2(sin(t * 2.6) * 17.0, cos(t * 3.4) * 13.0)

func start_game() -> void:
    balloons = []
    var golden_cell: int = rng.randi_range(0, 15)
    var star_cells: Array = []
    while star_cells.size() < 3:
        var candidate: int = rng.randi_range(0, 15)
        if candidate != golden_cell and not star_cells.has(candidate):
            star_cells.append(candidate)
    for row in range(ROWS):
        for col in range(COLS):
            var index: int = row * COLS + col
            var kind: int = 0
            if index == golden_cell:
                kind = 2
            elif star_cells.has(index):
                kind = 1
            balloons.append({"col": col, "row": row, "kind": kind, "alive": true, "phase": rng.randf_range(0.0, TAU), "shade": rng.randi_range(0, 5)})
    darts_left = DARTS_START
    total_score = 0
    popped = 0
    row_bonus_given = [false, false, false, false]
    aim_pos = Vector2(360.0, 590.0)
    dragging = false
    state = "aim"
    dart_t = 0.0
    particles = []
    flash_t = 0.0
    msg = "Drag to aim, release to throw. Watch the wobble!"
    msg_t = 3.4
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("DARTS %d   POPPED %d/16   SCORE %d/%d" % [darts_left, popped, total_score, TARGET_SCORE])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-260.0, 260.0), rng.randf_range(-360.0, -40.0)), "t": 0.0, "col": col})

func _throw_rect() -> Rect2:
    return Rect2(W * 0.5 - 150.0, H - 262.0, 300.0, 98.0)

func _effective_aim() -> Vector2:
    return aim_pos + wobble_offset(time)

func _throw_dart() -> void:
    if state != "aim" or darts_left <= 0:
        return
    darts_left -= 1
    dart_from = Vector2(360.0, 1086.0)
    dart_to = _effective_aim()
    dart_t = 0.0
    state = "flying"
    dragging = false
    flash_t = 0.18
    _sfx("jump", 1.25)
    _update_hud()

func _resolve_dart() -> void:
    var best_i: int = -1
    var best_dist: float = 99999.0
    for i in range(balloons.size()):
        var balloon: Dictionary = balloons[i]
        if not bool(balloon["alive"]):
            continue
        var center: Vector2 = cell_center(int(balloon["col"]), int(balloon["row"]))
        var dist: float = dart_to.distance_to(center)
        if pop_success(dist) and dist < best_dist:
            best_dist = dist
            best_i = i
    if best_i < 0:
        _sfx("bad", 0.85)
        _burst(dart_to, Color(0.85, 0.80, 0.72), 10)
        msg = "Thud! Dart missed every balloon."
        msg_t = 2.2
        state = "aim"
        _check_end()
        return
    var hit: Dictionary = balloons[best_i]
    hit["alive"] = false
    balloons[best_i] = hit
    var kind: int = int(hit["kind"])
    var value: int = balloon_value(kind)
    total_score += value
    popped += 1
    if ctx != null:
        ctx.add_score(value)
    var center2: Vector2 = cell_center(int(hit["col"]), int(hit["row"]))
    _sfx("pop", 1.0 + float(kind) * 0.15)
    _burst(center2, Color(0.99, 0.72, 0.52), 26)
    if kind == 2:
        _sfx("coin", 1.15)
        msg = "GOLDEN BALLOON! +%d points!" % value
    elif kind == 1:
        _sfx("good", 1.05)
        msg = "Star balloon! +%d points." % value
    else:
        msg = "POP! +%d points. %d/16 down." % [value, popped]
    msg_t = 2.4
    var hit_row: int = int(hit["row"])
    var row_popped: int = 0
    for entry in balloons:
        var balloon2: Dictionary = entry
        if int(balloon2["row"]) == hit_row and not bool(balloon2["alive"]):
            row_popped += 1
    if row_is_complete(row_popped) and not bool(row_bonus_given[hit_row]):
        row_bonus_given[hit_row] = true
        darts_left += ROW_BONUS_DARTS
        _sfx("power", 1.1)
        msg = "Row cleared! +%d bonus darts. +%d pts" % [ROW_BONUS_DARTS, value]
        msg_t = 2.8
        _burst(Vector2(W * 0.5, center2.y), Color(0.62, 0.96, 0.72), 30)
    state = "aim"
    _update_hud()
    _check_end()

func _check_end() -> void:
    if popped >= COLS * ROWS:
        state = "over"
        var bonus: int = 300 + darts_left * 25
        _burst(Vector2(W * 0.5, 590.0), Color(0.99, 0.86, 0.42), 48)
        if ctx != null:
            ctx.add_score(bonus)
            ctx.end_game(true, "BOARD CLEARED! %d PTS +%d BONUS" % [total_score, bonus])
        _update_hud()
        return
    if darts_left <= 0:
        state = "over"
        if ctx != null:
            if total_score >= TARGET_SCORE:
                ctx.add_score(100)
                ctx.end_game(true, "TOP THROWER! %d PTS +100 BONUS" % total_score)
            else:
                ctx.end_game(false, "%d POINTS - NEEDED %d" % [total_score, TARGET_SCORE])
        _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
    if state == "flying":
        dart_t += delta / 0.34
        if dart_t >= 1.0:
            dart_t = 1.0
            _resolve_dart()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 600.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.0:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "aim":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        if _throw_rect().has_point(p):
            _throw_dart()
            return
        aim_pos = Vector2(clampf(p.x, 70.0, 650.0), clampf(p.y, 280.0, 930.0))
        dragging = true
        _sfx("tap", 0.9)
    elif event is InputEventScreenDrag:
        if dragging:
            var p2: Vector2 = press_pos(event)
            aim_pos = Vector2(clampf(p2.x, 70.0, 650.0), clampf(p2.y, 280.0, 930.0))
    elif is_release(event):
        if dragging:
            _throw_dart()

func smoke_exercise() -> Dictionary:
    var cell_ok: bool = cell_from_pos(Vector2(140.0, 356.0)) == Vector2i(0, 0)
    cell_ok = cell_ok and cell_from_pos(Vector2(581.0, 824.0)) == Vector2i(3, 3)
    cell_ok = cell_ok and cell_from_pos(Vector2(287.0, 512.0)) == Vector2i(1, 1)
    cell_ok = cell_ok and cell_from_pos(Vector2(0.0, 0.0)) == Vector2i(0, 0)
    cell_ok = cell_ok and cell_from_pos(Vector2(9999.0, 9999.0)) == Vector2i(3, 3)
    var center_ok: bool = absf(cell_center(3, 3).x - 581.0) < 0.0001
    center_ok = center_ok and absf(cell_center(3, 3).y - 824.0) < 0.0001
    center_ok = center_ok and absf(cell_center(0, 0).x - 140.0) < 0.0001
    var value_ok: bool = balloon_value(0) == 30 and balloon_value(1) == 60 and balloon_value(2) == 120
    var pop_ok: bool = pop_success(64.0) and not pop_success(65.0) and pop_success(0.0)
    var row_ok: bool = row_is_complete(4) and not row_is_complete(3) and row_is_complete(5)
    var wobble: Vector2 = wobble_offset(0.0)
    var wobble_ok: bool = absf(wobble.x - 0.0) < 0.0001 and absf(wobble.y - 13.0) < 0.0001
    var ok: bool = cell_ok and center_ok and value_ok and pop_ok and row_ok and wobble_ok
    return {"ok": ok, "golden_value": balloon_value(2), "pop_radius": POP_RADIUS, "darts": DARTS_START}

func _draw_balloon(balloon: Dictionary) -> void:
    var center: Vector2 = cell_center(int(balloon["col"]), int(balloon["row"]))
    var kind: int = int(balloon["kind"])
    if not bool(balloon["alive"]):
        circ(center, 13.0, Color(0.45, 0.36, 0.44))
        draw_line(center + Vector2(-16.0, -16.0), center + Vector2(16.0, 16.0), Color(0.72, 0.62, 0.72), 5.0)
        draw_line(center + Vector2(16.0, -16.0), center + Vector2(-16.0, 16.0), Color(0.72, 0.62, 0.72), 5.0)
        return
    var palette: Array = [Color(0.94, 0.42, 0.48), Color(0.42, 0.66, 0.96), Color(0.48, 0.88, 0.58), Color(0.98, 0.72, 0.36), Color(0.78, 0.54, 0.96), Color(0.44, 0.88, 0.90)]
    var col: Color = palette[int(balloon["shade"])]
    if kind == 2:
        col = Color(0.99, 0.80, 0.30)
        circ(center, 74.0, Color(0.99, 0.86, 0.42, 0.28 + sin(time * 5.0) * 0.10))
    var sway: float = sin(time * 2.2 + float(balloon["phase"])) * 4.0
    var p: Vector2 = center + Vector2(sway, sin(time * 2.8 + float(balloon["phase"])) * 3.0)
    draw_line(p + Vector2(0.0, BALLOON_R + 8.0), p + Vector2(sway * 1.6, BALLOON_R + 34.0), Color(0.90, 0.88, 0.92, 0.75), 3.0)
    circ(p + Vector2(0.0, 8.0), BALLOON_R, Color(0, 0, 0, 0.20))
    circ(p, BALLOON_R, col)
    circ(p + Vector2(0.0, 14.0), BALLOON_R * 0.78, Color(1, 1, 1, 0.13))
    circ(p + Vector2(-20.0, -22.0), 16.0, Color(1, 1, 1, 0.55))
    circ(p + Vector2(-24.0, -27.0), 8.0, Color(1, 1, 1, 0.85))
    var knot: PackedVector2Array = PackedVector2Array([p + Vector2(-9.0, BALLOON_R - 2.0), p + Vector2(9.0, BALLOON_R - 2.0), p + Vector2(0.0, BALLOON_R + 12.0)])
    draw_colored_polygon(knot, col)
    if kind == 2:
        star(p, 24.0, Color(0.99, 0.94, 0.62), time * 1.6)
        txt("120", p.x, p.y + 42.0, 24, Color(0.55, 0.38, 0.08), 80.0)
    elif kind == 1:
        star(p, 21.0, Color(1, 1, 1, 0.92), float(balloon["phase"]))
        txt("60", p.x, p.y + 42.0, 24, Color(0, 0, 0, 0.45), 70.0)
    else:
        txt("30", p.x, p.y + 40.0, 23, Color(1, 1, 1, 0.75), 70.0)

func _draw_dart(p: Vector2, angle: float) -> void:
    var dir: Vector2 = Vector2(cos(angle), sin(angle))
    var side: Vector2 = Vector2(-dir.y, dir.x)
    draw_line(p - dir * 52.0, p, Color(0.82, 0.85, 0.92), 7.0)
    var tip: PackedVector2Array = PackedVector2Array([p + dir * 16.0, p + side * 7.0, p - side * 7.0])
    draw_colored_polygon(tip, Color(0.55, 0.58, 0.68))
    var fin1: PackedVector2Array = PackedVector2Array([p - dir * 52.0, p - dir * 76.0 + side * 20.0, p - dir * 38.0 + side * 6.0])
    draw_colored_polygon(fin1, Color(0.94, 0.42, 0.48))
    var fin2: PackedVector2Array = PackedVector2Array([p - dir * 52.0, p - dir * 76.0 - side * 20.0, p - dir * 38.0 - side * 6.0])
    draw_colored_polygon(fin2, Color(0.42, 0.66, 0.96))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.52, 0.22, 0.52), Color(0.28, 0.12, 0.36))
    for i in range(10):
        var stripe_col: Color = Color(0.92, 0.44, 0.52) if i % 2 == 0 else Color(0.98, 0.94, 0.86)
        var awning: PackedVector2Array = PackedVector2Array([Vector2(float(i) * 72.0, top_pad + 56.0), Vector2(float(i + 1) * 72.0, top_pad + 56.0), Vector2(float(i + 1) * 72.0 - 8.0, top_pad + 112.0), Vector2(float(i) * 72.0 + 8.0, top_pad + 112.0)])
        draw_colored_polygon(awning, stripe_col)
        circ(Vector2(float(i) * 72.0 + 36.0, top_pad + 112.0), 12.0, stripe_col)
    txt("BALLOON DART BOOTH", W * 0.5, top_pad + 38.0, 42, Color.WHITE, W - 60.0)
    var cards: Array = [[Rect2(36.0, top_pad + 126.0, 200.0, 52.0), "DARTS %d" % darts_left], [Rect2(252.0, top_pad + 126.0, 216.0, 52.0), "POPPED %d/16" % popped], [Rect2(484.0, top_pad + 126.0, 200.0, 52.0), "SCORE %d/%d" % [total_score, TARGET_SCORE]]]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        rr(rect, Color(0.34, 0.16, 0.40, 0.97), 14)
        rr_outline(rect, Color(0.96, 0.56, 0.68, 0.70), 14, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 36.0, 26, Color.WHITE, rect.size.x - 14.0)
    var board: Rect2 = Rect2(44.0, 262.0, W - 88.0, 684.0)
    rr(Rect2(board.position.x, board.position.y + 8.0, board.size.x, board.size.y), Color(0, 0, 0, 0.38), 24)
    rr(board, Color(0.30, 0.20, 0.44), 24)
    for row in range(ROWS):
        var band_col: Color = Color(1, 1, 1, 0.05) if row % 2 == 0 else Color(0, 0, 0, 0.10)
        rr(Rect2(board.position.x + 14.0, GRID_Y0 + float(row) * ROW_GAP - 70.0, board.size.x - 28.0, 140.0), band_col, 18)
        if bool(row_bonus_given[row]):
            txt("+2", board.position.x + board.size.x - 42.0, GRID_Y0 + float(row) * ROW_GAP + 10.0, 27, Color(0.62, 0.98, 0.72), 64.0)
    for row2 in range(ROWS):
        for col2 in range(COLS):
            circ(cell_center(col2, row2), 7.0, Color(0.85, 0.82, 0.90, 0.65))
    rr_outline(board, Color(0.99, 0.82, 0.40, 0.75), 24, 5)
    for entry2 in balloons:
        var balloon: Dictionary = entry2
        _draw_balloon(balloon)
    if state == "aim":
        var eff: Vector2 = _effective_aim()
        var cell: Vector2i = cell_from_pos(eff)
        var nearest: Vector2 = cell_center(cell.x, cell.y)
        var on_target: bool = pop_success(eff.distance_to(nearest))
        var cross_col: Color = Color(0.55, 0.98, 0.62) if on_target else Color(1, 1, 1, 0.90)
        ring(eff, 34.0 + sin(time * 6.0) * 3.0, cross_col, 4.5)
        draw_line(eff + Vector2(-52.0, 0.0), eff + Vector2(-18.0, 0.0), cross_col, 4.5)
        draw_line(eff + Vector2(18.0, 0.0), eff + Vector2(52.0, 0.0), cross_col, 4.5)
        draw_line(eff + Vector2(0.0, -52.0), eff + Vector2(0.0, -18.0), cross_col, 4.5)
        draw_line(eff + Vector2(0.0, 18.0), eff + Vector2(0.0, 52.0), cross_col, 4.5)
        circ(eff, 5.0, cross_col)
    if state == "flying":
        var dp: Vector2 = dart_from.lerp(dart_to, dart_t)
        var angle: float = (dart_to - dart_from).angle()
        var scale_up: float = lerpf(0.7, 1.15, dart_t)
        _draw_dart(dp, angle)
        circ(dart_to, 8.0 * scale_up, Color(1, 1, 1, 0.35))
    rr(Rect2(0.0, 962.0, W, H - 962.0), Color(0.38, 0.24, 0.18), 0)
    rr(Rect2(0.0, 962.0, W, 20.0), Color(0.54, 0.36, 0.24), 0)
    txt("DARTS", 104.0, 1024.0, 25, Color(1, 1, 1, 0.88), 150.0)
    for i in range(mini(darts_left, 18)):
        var dx: float = 52.0 + float(i % 6) * 26.0
        var dy: float = 1052.0 + float(i / 6) * 34.0
        draw_line(Vector2(dx, dy + 14.0), Vector2(dx + 12.0, dy - 14.0), Color(0.85, 0.88, 0.94), 5.0)
        circ(Vector2(dx, dy + 16.0), 6.0, Color(0.94, 0.42, 0.48))
    txt("ROW = +2", 590.0, 1030.0, 26, Color(0.72, 0.98, 0.80), 190.0)
    txt("GOLD = 120", 590.0, 1072.0, 26, Color(0.99, 0.88, 0.52), 200.0)
    var tr: Rect2 = _throw_rect()
    var tcol: Color = Color(0.90, 0.40, 0.50)
    if flash_t > 0.0:
        tcol = Color(0.97, 0.56, 0.64)
    if state != "aim":
        tcol = Color(0.50, 0.38, 0.46)
    rr(Rect2(tr.position.x, tr.position.y + 7.0, tr.size.x, tr.size.y), Color(0, 0, 0, 0.42), 24)
    rr(tr, tcol, 24)
    rr_outline(tr, Color(1.0, 0.85, 0.72, 0.9), 24, 4)
    txt("THROW!", tr.get_center().x, tr.get_center().y + 19.0, 48, Color.WHITE, tr.size.x - 20.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 1.0
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(50.0, H - 118.0, W - 100.0, 54.0)
    rr(pill, Color(0.30, 0.14, 0.36, 0.97), 14)
    rr_outline(pill, Color(0.96, 0.56, 0.68, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Green crosshair means the dart will pop something."
    txt(line, W * 0.5, H - 82.0, 24, Color.WHITE, W - 132.0)

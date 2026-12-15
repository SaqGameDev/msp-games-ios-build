extends "res://scripts/game_base.gd"
## Serpent Scroll Keeper — portrait 720x1280. The library serpent must
## gather fifteen rune tablets in their written order: only the glowing
## next rune may be eaten, and biting a wrong rune costs a heart (the
## rune stays put). Swipe to steer, grow longer with every rune, and
## mind the walls and your own coils. Collect all 15 to win.

const COLS: int = 13
const ROWS: int = 15
const CELL: float = 48.0
const WIN_RUNES: int = 15
const START_HEARTS: int = 3
const RUNE_COLS: Array = [Color(0.98, 0.55, 0.42), Color(0.99, 0.80, 0.36),
    Color(0.55, 0.92, 0.60), Color(0.45, 0.80, 0.98), Color(0.85, 0.60, 0.98)]

var snake: Array = []        # Vector2i cells, head first
var dir: Vector2i = Vector2i(1, 0)
var next_dir: Vector2i = Vector2i(1, 0)
var runes: Array = []        # {pos: Vector2i, idx, taken}
var collected: int = 0
var hearts: int = START_HEARTS
var state: String = "play"   # play | over
var step_t: float = 0.0
var stun_t: float = 0.0
var flash_t: float = 0.0
var flash_cell: Vector2i = Vector2i(-1, -1)
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var press_start: Vector2 = Vector2.ZERO
var press_active: bool = false
var swiped: bool = false
var did_swipe: bool = false

func meta() -> Dictionary:
    return {"title": "Serpent Scroll Keeper",
        "tagline": "Fifteen runes, in order, no shortcuts!",
        "howto": ["Swipe to steer the serpent (or tap toward a side).",
            "Eat only the glowing next rune, in number order.",
            "Biting a wrong rune costs a heart - it stays put!",
            "Collect all 15 runes. Walls and your tail also bite."],
        "bg": Color(0.08, 0.20, 0.24), "accent": Color(0.99, 0.82, 0.40),
        "accent2": Color(0.45, 0.92, 0.62)}

func _board_origin() -> Vector2:
    return Vector2((W - float(COLS) * CELL) * 0.5, top_pad + 168.0)

func _cell_centre(cell: Vector2i) -> Vector2:
    var o: Vector2 = _board_origin()
    return o + Vector2((float(cell.x) + 0.5) * CELL, (float(cell.y) + 0.5) * CELL)

func start_game() -> void:
    collected = 0
    hearts = START_HEARTS
    state = "play"
    particles = []
    stun_t = 0.0
    flash_t = 0.0
    step_t = 0.0
    press_active = false
    _reset_snake()
    _place_runes()
    msg = "Rune 1 glows gold. Steer the serpent to it!"
    msg_t = 3.0
    _update_hud()

func _reset_snake() -> void:
    var length: int = mini(4 + collected, 11)
    var head: Vector2i = Vector2i(6, 7)
    dir = Vector2i(1, 0)
    next_dir = dir
    snake = []
    for i in range(length):
        snake.append(head - Vector2i(i, 0))
    step_t = 0.0

func _place_runes() -> void:
    runes = []
    var occupied: Array = []
    for cell in snake:
        var sc: Vector2i = cell
        occupied.append(sc)
    for idx in range(WIN_RUNES):
        var pos: Vector2i = Vector2i(1, 1)
        for attempt in range(300):
            var cand: Vector2i = Vector2i(rng.randi_range(0, COLS - 1),
                rng.randi_range(0, ROWS - 1))
            if not occupied.has(cand):
                pos = cand
                break
        occupied.append(pos)
        runes.append({"pos": pos, "idx": idx, "taken": false})

func _relocate_runes_on_snake() -> void:
    for r in runes:
        var rd: Dictionary = r
        if bool(rd["taken"]):
            continue
        var rp: Vector2i = rd["pos"]
        if snake.has(rp):
            for attempt in range(300):
                var cand: Vector2i = Vector2i(rng.randi_range(0, COLS - 1),
                    rng.randi_range(0, ROWS - 1))
                var clash: bool = snake.has(cand)
                for r2 in runes:
                    var rd2: Dictionary = r2
                    var rp2: Vector2i = rd2["pos"]
                    if not bool(rd2["taken"]) and rp2 == cand:
                        clash = true
                if not clash:
                    rd["pos"] = cand
                    break

func _step_interval() -> float:
    return lerpf(0.34, 0.185, clampf(float(collected) / float(WIN_RUNES), 0.0, 1.0))

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("RUNES %d/%d   NEXT #%d" % [collected, WIN_RUNES,
        mini(collected + 1, WIN_RUNES)])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p,
            "vel": Vector2(rng.randf_range(-230, 230), rng.randf_range(-330, -40)),
            "t": 0.0, "col": col})

func set_direction(d: Vector2i) -> void:
    if state != "play":
        return
    if d == Vector2i.ZERO:
        return
    # No instant reversals into your own neck.
    if snake.size() > 1 and d == -dir:
        return
    next_dir = d

func _lose_heart(reason: String, cell: Vector2i) -> void:
    hearts -= 1
    flash_cell = cell
    flash_t = 0.6
    _sfx("hurt", 0.88)
    _burst(_cell_centre(cell), Color(0.97, 0.48, 0.44), 18)
    if hearts <= 0:
        state = "over"
        msg = reason
        msg_t = 3.0
        _update_hud()
        if ctx != null:
            ctx.end_game(false, "SCROLL LOST - %d RUNES KEPT" % collected)
        return
    msg = reason + "  %d heart%s left." % [hearts, "" if hearts == 1 else "s"]
    msg_t = 2.4
    _update_hud()

func step_snake() -> void:
    if state != "play" or snake.is_empty():
        return
    dir = next_dir
    var head: Vector2i = snake[0]
    var new_head: Vector2i = head + dir
    # Walls
    if new_head.x < 0 or new_head.x >= COLS or new_head.y < 0 or new_head.y >= ROWS:
        _lose_heart("Bonk! The library wall wins.", head)
        if state == "play":
            stun_t = 0.7
            _reset_snake()
            _relocate_runes_on_snake()
        return
    # Rune check before moving: wrong runes block and bite.
    for r in runes:
        var rd: Dictionary = r
        if bool(rd["taken"]):
            continue
        var rp: Vector2i = rd["pos"]
        if rp != new_head:
            continue
        var idx: int = int(rd["idx"])
        if idx != collected:
            _lose_heart("Wrong rune! #%d comes before #%d." % [collected + 1, idx + 1],
                new_head)
            if state == "play":
                stun_t = 0.85
            return
        # The correct next rune: eat, grow, celebrate.
        rd["taken"] = true
        collected += 1
        snake.insert(0, new_head)
        var col: Color = RUNE_COLS[idx % RUNE_COLS.size()]
        _burst(_cell_centre(new_head), col, 22)
        _burst(_cell_centre(new_head), Color(0.99, 0.86, 0.45), 12)
        _add(80 + idx * 10)
        _sfx("coin", 0.95 + float(idx) * 0.035)
        if collected >= WIN_RUNES:
            state = "over"
            _add(hearts * 100)
            _burst(_cell_centre(new_head), Color(0.99, 0.86, 0.45), 40)
            _update_hud()
            if ctx != null:
                ctx.end_game(true, "ALL 15 RUNES - SCROLL RESTORED!")
            return
        msg = "Rune #%d kept! Now find #%d." % [idx + 1, collected + 1]
        msg_t = 2.0
        _update_hud()
        return
    # Self collision (the tail tip vacates, so it is safe to chase it)
    var body_to_check: int = snake.size() - 1
    for i in range(body_to_check):
        var cell: Vector2i = snake[i]
        if cell == new_head:
            _lose_heart("You bit your own coils!", new_head)
            if state == "play":
                stun_t = 0.7
                _reset_snake()
                _relocate_runes_on_snake()
            return
    snake.insert(0, new_head)
    snake.pop_back()

func process_game(delta: float) -> void:
    time += delta
    delta = minf(delta, 0.05)
    if msg_t > 0.0:
        msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
    if state == "play":
        if stun_t > 0.0:
            stun_t -= delta
            step_t = 0.0
        else:
            step_t += delta
            var interval: float = _step_interval()
            while step_t >= interval and state == "play" and stun_t <= 0.0:
                step_t -= interval
                step_snake()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 600.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.95:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        press_start = press_pos(event)
        press_active = true
        swiped = false
        did_swipe = false
    elif event is InputEventScreenDrag:
        if not press_active:
            return
        var p: Vector2 = press_pos(event)
        var d: Vector2 = p - press_start
        if not swiped and d.length() > 42.0:
            swiped = true
            if absf(d.x) > absf(d.y):
                set_direction(Vector2i(1, 0) if d.x > 0.0 else Vector2i(-1, 0))
            else:
                set_direction(Vector2i(0, 1) if d.y > 0.0 else Vector2i(0, -1))
            press_start = p
            swiped = false
            did_swipe = true
    elif is_release(event):
        if press_active and not did_swipe:
            # Tap fallback: steer toward the tapped side of the head.
            var p2: Vector2 = press_pos(event)
            if p2.distance_to(press_start) < 40.0 and not snake.is_empty():
                var head: Vector2i = snake[0]
                var hp: Vector2 = _cell_centre(head)
                var d2: Vector2 = p2 - hp
                if absf(d2.x) > absf(d2.y):
                    set_direction(Vector2i(1, 0) if d2.x > 0.0 else Vector2i(-1, 0))
                else:
                    set_direction(Vector2i(0, 1) if d2.y > 0.0 else Vector2i(0, -1))
        press_active = false

func smoke_exercise() -> Dictionary:
    if collected >= WIN_RUNES:
        return {"ok": false, "reason": "already complete"}
    var target: Dictionary = {}
    for r in runes:
        var rd: Dictionary = r
        if int(rd["idx"]) == collected and not bool(rd["taken"]):
            target = rd
            break
    if target.is_empty():
        return {"ok": false, "reason": "next rune missing"}
    var rp: Vector2i = target["pos"]
    var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0),
        Vector2i(0, 1), Vector2i(0, -1)]
    var placed: bool = false
    for dv in dirs:
        var d: Vector2i = dv
        var head: Vector2i = rp - d
        var tail: Vector2i = rp - d * 4
        if head.x < 0 or head.x >= COLS or head.y < 0 or head.y >= ROWS:
            continue
        if tail.x < 0 or tail.x >= COLS or tail.y < 0 or tail.y >= ROWS:
            continue
        snake = []
        for i in range(4):
            snake.append(head - d * i)
        dir = d
        next_dir = d
        placed = true
        break
    if not placed:
        return {"ok": false, "reason": "no room beside rune"}
    state = "play"
    stun_t = 0.0
    var before: int = collected
    step_snake()
    return {"ok": collected == before + 1, "collected": collected,
        "snake_length": snake.size()}

func _draw_heart(c: Vector2, s: float, col: Color) -> void:
    circ(c + Vector2(-s * 0.34, -s * 0.18), s * 0.38, col)
    circ(c + Vector2(s * 0.34, -s * 0.18), s * 0.38, col)
    var pts: PackedVector2Array = PackedVector2Array([
        c + Vector2(-s * 0.68, -s * 0.05), c + Vector2(s * 0.68, -s * 0.05),
        c + Vector2(0, s * 0.85)])
    draw_colored_polygon(pts, col)

func _draw_rune_glyph(c: Vector2, idx: int, s: float, col: Color) -> void:
    var kind: int = idx % 5
    if kind == 0:
        star(c, s, col, float(idx) * 0.4)
    elif kind == 1:
        var dia: PackedVector2Array = PackedVector2Array([
            c + Vector2(0, -s), c + Vector2(s * 0.72, 0),
            c + Vector2(0, s), c + Vector2(-s * 0.72, 0)])
        draw_colored_polygon(dia, col)
        circ(c, s * 0.28, Color(0.14, 0.18, 0.24))
    elif kind == 2:
        circ(c, s * 0.85, col)
        circ(c + Vector2(s * 0.38, -s * 0.22), s * 0.68, Color(0.24, 0.28, 0.36))
    elif kind == 3:
        draw_line(c + Vector2(-s * 0.7, s * 0.7), c + Vector2(0, -s * 0.85), col, 6.0)
        draw_line(c + Vector2(0, -s * 0.85), c + Vector2(s * 0.7, s * 0.7), col, 6.0)
        draw_line(c + Vector2(-s * 0.42, s * 0.12), c + Vector2(s * 0.42, s * 0.12),
            col, 5.0)
    else:
        ring(c, s * 0.78, col, 6.0)
        circ(c, s * 0.30, col)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.07, 0.19, 0.24), Color(0.12, 0.28, 0.30))
    # library shelves of books along both edges
    for side in range(2):
        var sx: float = 6.0 if side == 0 else W - 38.0
        rr(Rect2(sx, top_pad + 150, 32, ROWS * CELL + 24), Color(0.34, 0.22, 0.14), 6)
        for i in range(18):
            var by: float = top_pad + 162.0 + float(i) * 41.0
            var bcols: Array = [Color(0.72, 0.32, 0.30), Color(0.30, 0.55, 0.72),
                Color(0.42, 0.68, 0.42), Color(0.82, 0.62, 0.30),
                Color(0.58, 0.42, 0.78)]
            var bc: Color = bcols[(i + side * 2) % 5]
            rr(Rect2(sx + 5, by, 22, 34), bc, 3)
            rr(Rect2(sx + 5, by + 6, 22, 4), Color(0.99, 0.86, 0.50, 0.8), 2)
    # hearts and the scroll order strip
    for h in range(START_HEARTS):
        var hc: Color = Color(0.97, 0.40, 0.46) if h < hearts else Color(0.30, 0.38, 0.42, 0.8)
        _draw_heart(Vector2(56.0 + float(h) * 54.0, top_pad + 40.0), 32.0, hc)
    txt("RUNES %d / %d" % [collected, WIN_RUNES], W - 118.0, top_pad + 54.0,
        32, Color(0.99, 0.88, 0.55), 220)
    var strip: Rect2 = Rect2(44, top_pad + 76, W - 88, 74)
    rr(strip, Color(0.94, 0.87, 0.70), 14)
    rr_outline(strip, Color(0.58, 0.42, 0.24), 14, 3)
    circ(Vector2(strip.position.x + 8, strip.get_center().y), 16,
        Color(0.72, 0.54, 0.34))
    circ(Vector2(strip.position.x + strip.size.x - 8, strip.get_center().y), 16,
        Color(0.72, 0.54, 0.34))
    for idx in range(WIN_RUNES):
        var cx: float = strip.position.x + 44.0 + float(idx) * ((strip.size.x - 88.0) / 14.0)
        var cy: float = strip.get_center().y - 8.0
        var col: Color = RUNE_COLS[idx % RUNE_COLS.size()]
        if idx < collected:
            circ(Vector2(cx, cy), 17, Color(0.55, 0.88, 0.58))
            draw_line(Vector2(cx - 8, cy), Vector2(cx - 2, cy + 7),
                Color(0.14, 0.36, 0.20), 4.0)
            draw_line(Vector2(cx - 2, cy + 7), Vector2(cx + 9, cy - 8),
                Color(0.14, 0.36, 0.20), 4.0)
        elif idx == collected:
            var pulse: float = 1.0 + sin(time * 6.0) * 0.14
            circ(Vector2(cx, cy), 20.0 * pulse, Color(0.99, 0.84, 0.38))
            _draw_rune_glyph(Vector2(cx, cy), idx, 11.0, Color(0.40, 0.28, 0.10))
        else:
            circ(Vector2(cx, cy), 16, Color(col.r, col.g, col.b, 0.55))
            _draw_rune_glyph(Vector2(cx, cy), idx, 9.0,
                Color(1, 1, 1, 0.75))
        txt(str(idx + 1), cx, cy + 34.0, 19, Color(0.42, 0.32, 0.20), 36)
    # parchment board with chequered tiles and wooden frame
    var o: Vector2 = _board_origin()
    var board: Rect2 = Rect2(o.x, o.y, float(COLS) * CELL, float(ROWS) * CELL)
    rr(Rect2(board.position.x - 14, board.position.y - 14,
        board.size.x + 28, board.size.y + 28), Color(0.40, 0.27, 0.16), 16)
    for y in range(ROWS):
        for x in range(COLS):
            var tile_col: Color = Color(0.90, 0.83, 0.66) if (x + y) % 2 == 0 \
                else Color(0.84, 0.76, 0.58)
            draw_rect(Rect2(o.x + float(x) * CELL, o.y + float(y) * CELL,
                CELL, CELL), tile_col)
    rr_outline(board, Color(0.58, 0.42, 0.24), 8, 4)
    if flash_t > 0.0 and flash_cell.x >= 0:
        var fc: Vector2 = _cell_centre(flash_cell)
        circ(fc, 34, Color(0.95, 0.36, 0.32, clampf(flash_t, 0.0, 0.55)))
    # rune tablets
    for r in runes:
        var rd: Dictionary = r
        if bool(rd["taken"]):
            continue
        var rp: Vector2i = rd["pos"]
        var idx2: int = int(rd["idx"])
        var c: Vector2 = _cell_centre(rp)
        var col2: Color = RUNE_COLS[idx2 % RUNE_COLS.size()]
        var is_next: bool = idx2 == collected
        if is_next:
            var pulse2: float = 1.0 + sin(time * 6.0) * 0.10
            circ(c, 30.0 * pulse2, Color(0.99, 0.84, 0.38, 0.45))
            ring(c, 29.0 * pulse2, Color(0.99, 0.80, 0.32), 5.0)
            var bob: float = sin(time * 5.0) * 4.0
            var tri: PackedVector2Array = PackedVector2Array([
                c + Vector2(-11, -46 + bob), c + Vector2(11, -46 + bob),
                c + Vector2(0, -32 + bob)])
            draw_colored_polygon(tri, Color(0.99, 0.80, 0.32))
        rr(Rect2(c.x - 19, c.y - 21, 38, 42),
            Color(0.30, 0.34, 0.42) if is_next else Color(0.38, 0.40, 0.46, 0.92), 8)
        rr_outline(Rect2(c.x - 19, c.y - 21, 38, 42),
            Color(0.99, 0.84, 0.42) if is_next else Color(0.62, 0.64, 0.70), 8, 3)
        _draw_rune_glyph(c + Vector2(0, -6), idx2, 11.0,
            col2 if is_next else Color(col2.r, col2.g, col2.b, 0.75))
        txt(str(idx2 + 1), c.x, c.y + 17.0, 19,
            Color(1.0, 0.92, 0.66) if is_next else Color(1, 1, 1, 0.8), 38)
    # serpent body, tail to head so the head draws on top
    for i2 in range(snake.size() - 1, -1, -1):
        var cell: Vector2i = snake[i2]
        var c2: Vector2 = _cell_centre(cell)
        var frac: float = float(i2) / float(maxi(snake.size() - 1, 1))
        var body_col: Color = Color(0.24, 0.72, 0.42).lerp(
            Color(0.16, 0.48, 0.34), frac)
        if stun_t > 0.0 and int(time * 10.0) % 2 == 0:
            body_col = body_col.lightened(0.35)
        var rad: float = lerpf(21.0, 12.0, frac)
        circ(c2 + Vector2(0, 4), rad, Color(0, 0, 0, 0.22))
        circ(c2, rad, body_col)
        circ(c2 + Vector2(0, rad * 0.34), rad * 0.58, body_col.lightened(0.30))
        if i2 % 2 == 0 and i2 > 0:
            circ(c2 + Vector2(0, -rad * 0.42), rad * 0.30,
                Color(0.99, 0.84, 0.42, 0.85))
    if not snake.is_empty():
        var head: Vector2i = snake[0]
        var hp: Vector2 = _cell_centre(head)
        var fwd: Vector2 = Vector2(float(dir.x), float(dir.y))
        var side_v: Vector2 = Vector2(-fwd.y, fwd.x)
        # forked tongue flicks
        if int(time * 2.2) % 2 == 0:
            var tongue_base: Vector2 = hp + fwd * 20.0
            draw_line(tongue_base, tongue_base + fwd * 14.0,
                Color(0.92, 0.34, 0.40), 4.0)
            draw_line(tongue_base + fwd * 14.0,
                tongue_base + fwd * 22.0 + side_v * 6.0,
                Color(0.92, 0.34, 0.40), 3.0)
            draw_line(tongue_base + fwd * 14.0,
                tongue_base + fwd * 22.0 - side_v * 6.0,
                Color(0.92, 0.34, 0.40), 3.0)
        for sgn in range(2):
            var s: float = -1.0 if sgn == 0 else 1.0
            var eye: Vector2 = hp + fwd * 7.0 + side_v * s * 10.0 + Vector2(0, -4)
            circ(eye, 7.0, Color.WHITE)
            circ(eye + fwd * 2.5, 3.6, Color(0.10, 0.14, 0.12))
        circ(hp + fwd * 14.0 + side_v * 6.0, 2.4, Color(0.12, 0.34, 0.22))
        circ(hp + fwd * 14.0 - side_v * 6.0, 2.4, Color(0.12, 0.34, 0.22))
        star(hp + Vector2(0, -17), 8.5, Color(0.99, 0.84, 0.42), time * 0.8)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(50, H - 118, W - 100, 54)
    rr(pill, Color(0.06, 0.16, 0.20, 0.95), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Only the gold-ringed rune is safe to eat."
    txt(line, W * 0.5, H - 84, 26, Color.WHITE, W - 140.0)
    txt("SWIPE TO STEER", W * 0.5, H - 34, 24, Color(1, 1, 1, 0.65), 400)

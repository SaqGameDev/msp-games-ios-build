extends "res://scripts/game_base.gd"
## Bingo Hall Caller — portrait bingo. A 5x5 card with column
## ranges B 1-15, I 16-30, N 31-45, G 46-60, O 61-75 and a FREE
## centre. The caller draws a new ball every 2.2 seconds; tap the
## matching cell to daub it. Any called number may be daubed, but
## if a called number is on your card and still undaubed when the
## next ball arrives, that is a miss. 5 misses loses, and the
## caller stops after 40 balls. Complete any row, column or
## diagonal to shout BINGO. Simulated play only: no real-money
## gambling and no prizes.

const CALL_INTERVAL: float = 2.2
const MAX_CALLS: int = 40
const MAX_MISSES: int = 5
const LETTERS: Array = ["B", "I", "N", "G", "O"]
const COL_COLS: Array = [Color(0.30, 0.56, 0.96), Color(0.92, 0.38, 0.36), Color(0.98, 0.78, 0.30), Color(0.42, 0.80, 0.48), Color(0.66, 0.46, 0.90)]
const CELL: float = 104.0
const GRID_X: float = 100.0
const GRID_Y: float = 584.0

var card: Array = []
var marked: Array = []
var called: Array = []
var call_pool: Array = []
var pool_idx: int = 0
var current_call: int = 0
var recent: Array = []
var calls_made: int = 0
var misses: int = 0
var daubed: int = 0
var call_timer: float = 0.0
var ball_pop_t: float = 0.0
var win_line: Array = []
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Bingo Hall Caller", "tagline": "Daub the called numbers, complete a line!", "howto": ["The caller draws a ball every few seconds.", "Tap the matching cell on your card to daub it.", "Undaubed card numbers count as misses. 5 loses!", "Complete any line to win. Simulated play only."], "bg": Color(0.30, 0.16, 0.42), "accent": Color(0.98, 0.78, 0.30), "accent2": Color(0.92, 0.38, 0.36)}

func start_game() -> void:
    misses = 0
    daubed = 0
    calls_made = 0
    pool_idx = 0
    current_call = 0
    recent = []
    called = []
    win_line = []
    particles = []
    state = "play"
    _build_card()
    _build_pool()
    call_timer = CALL_INTERVAL
    _draw_next_ball()
    msg = "Eyes down! Daub each called number on your card."
    msg_t = 3.6
    _update_hud()

func _build_card() -> void:
    card = []
    marked = []
    for i in range(25):
        card.append(0)
        marked.append(false)
    for col in range(5):
        var nums: Array = []
        for n in range(col * 15 + 1, col * 15 + 16):
            nums.append(n)
        _shuffle(nums)
        for row in range(5):
            card[row * 5 + col] = int(nums[row])
    card[12] = 0
    marked[12] = true

func _build_pool() -> void:
    call_pool = []
    for n in range(1, 76):
        call_pool.append(n)
    _shuffle(call_pool)

func _shuffle(a: Array) -> void:
    for i in range(a.size() - 1, 0, -1):
        var j: int = rng.randi_range(0, i)
        var tmp: int = int(a[i])
        a[i] = a[j]
        a[j] = tmp

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("BALLS %d/%d   MISSES %d/%d   DAUBED %d" % [calls_made, MAX_CALLS, misses, MAX_MISSES, daubed])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-190.0, 190.0), rng.randf_range(-340.0, -70.0)), "t": 0.0, "col": col})

func _letter_for(n: int) -> String:
    if n <= 0:
        return "-"
    return str(LETTERS[int((n - 1) / 15)])

func _cell_center(idx: int) -> Vector2:
    var col: int = idx % 5
    var row: int = int(idx / 5)
    return Vector2(GRID_X + float(col) * CELL + CELL * 0.5, GRID_Y + float(row) * CELL + CELL * 0.5)

func _cell_rect(idx: int) -> Rect2:
    var col: int = idx % 5
    var row: int = int(idx / 5)
    return Rect2(GRID_X + float(col) * CELL + 4.0, GRID_Y + float(row) * CELL + 4.0, CELL - 8.0, CELL - 8.0)

func _find_on_card(n: int) -> int:
    for i in range(25):
        if int(card[i]) == n:
            return i
    return -1

func _lines() -> Array:
    var out: Array = []
    for r in range(5):
        out.append([r * 5, r * 5 + 1, r * 5 + 2, r * 5 + 3, r * 5 + 4])
    for c in range(5):
        out.append([c, c + 5, c + 10, c + 15, c + 20])
    out.append([0, 6, 12, 18, 24])
    out.append([4, 8, 12, 16, 20])
    return out

func _check_bingo() -> Array:
    for line in _lines():
        var cells: Array = line
        var full: bool = true
        for idx in cells:
            if not bool(marked[int(idx)]):
                full = false
        if full:
            return cells
    return []

func _set_marked(idx: int, value: bool) -> void:
    if idx >= 0 and idx < 25:
        marked[idx] = value

func _draw_next_ball() -> void:
    if state != "play":
        return
    if current_call > 0:
        var on_card: int = _find_on_card(current_call)
        if on_card >= 0 and not bool(marked[on_card]):
            misses += 1
            _sfx("bad", 0.85)
            msg = "Missed %s-%d on your card! Miss %d/%d." % [_letter_for(current_call), current_call, misses, MAX_MISSES]
            msg_t = 2.6
            if misses >= MAX_MISSES:
                _lose("TOO MANY MISSES - %d DAUBED" % daubed)
                return
    if calls_made >= MAX_CALLS:
        _lose("CALLER DONE - NO LINE IN %d BALLS" % MAX_CALLS)
        return
    current_call = int(call_pool[pool_idx])
    pool_idx += 1
    calls_made += 1
    called.append(current_call)
    recent.push_front(current_call)
    while recent.size() > 6:
        recent.pop_back()
    ball_pop_t = 0.45
    _sfx("pop", 1.05)
    _update_hud()

func _lose(why: String) -> void:
    state = "over"
    _sfx("lose")
    _update_hud()
    if ctx != null:
        ctx.end_game(false, why)

func _win(line: Array) -> void:
    state = "over"
    win_line = line
    var gained: int = 500 + (MAX_CALLS - calls_made) * 15
    _sfx("win")
    for idx in line:
        _burst(_cell_center(int(idx)), Color(0.98, 0.82, 0.35), 16)
    _burst(Vector2(W * 0.5, 300.0), Color(0.92, 0.42, 0.40), 30)
    if ctx != null:
        ctx.add_score(gained)
        ctx.end_game(true, "BINGO! LINE IN %d BALLS" % calls_made)
    _update_hud()

func daub_cell(idx: int) -> bool:
    if state != "play" or idx < 0 or idx >= 25:
        return false
    if bool(marked[idx]):
        msg = "Already daubed - watch for the next ball!"
        msg_t = 1.8
        _sfx("click", 0.8)
        return false
    var n: int = int(card[idx])
    if not called.has(n):
        msg = "%s-%d has not been called yet!" % [_letter_for(n), n]
        msg_t = 2.0
        _sfx("bad", 0.75)
        return false
    _set_marked(idx, true)
    daubed += 1
    _sfx("good", 1.1)
    _burst(_cell_center(idx), Color(0.94, 0.40, 0.38), 12)
    if ctx != null:
        ctx.add_score(25)
    var line: Array = _check_bingo()
    _update_hud()
    if line.size() == 5:
        _win(line)
        return true
    msg = "Daubed %s-%d! %d marked so far." % [_letter_for(n), n, daubed]
    msg_t = 2.0
    return true

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if ball_pop_t > 0.0:
        ball_pop_t -= delta
    if state == "play":
        call_timer -= delta
        if call_timer <= 0.0:
            call_timer = CALL_INTERVAL
            _draw_next_ball()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 540.0 * delta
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
        for idx in range(25):
            if _cell_rect(idx).grow(3.0).has_point(p):
                daub_cell(idx)
                return

func smoke_exercise() -> Dictionary:
    var saved: Array = marked.duplicate()
    for idx in range(5):
        _set_marked(idx, true)
    var line: Array = _check_bingo()
    var ranges_ok: bool = true
    for col in range(5):
        for row in range(5):
            var idx: int = row * 5 + col
            if idx != 12:
                var n: int = int(card[idx])
                if n < col * 15 + 1 or n > col * 15 + 15:
                    ranges_ok = false
    marked = saved
    var cleared: bool = _check_bingo().size() == 0 or saved.size() == 25
    return {"ok": line.size() == 5 and ranges_ok and cleared, "line": line.size(), "calls": calls_made, "misses": misses}

func _draw_ball(center: Vector2, radius: float, n: int, big: bool) -> void:
    var col_idx: int = clampi(int((n - 1) / 15), 0, 4) if n > 0 else 2
    var col: Color = COL_COLS[col_idx]
    circ(center + Vector2(0.0, radius * 0.10), radius, Color(0, 0, 0, 0.35))
    circ(center, radius, Color(0.98, 0.97, 0.94))
    ring(center, radius * 0.97, col, radius * 0.16)
    circ(center + Vector2(-radius * 0.34, -radius * 0.40), radius * 0.20, Color(1, 1, 1, 0.85))
    if big:
        txt(_letter_for(n), center.x, center.y - radius * 0.18, 44, col, radius * 1.5)
        txt(str(n), center.x, center.y + radius * 0.48, 62, Color(0.20, 0.14, 0.30), radius * 1.6)
    else:
        txt(_letter_for(n) + str(n), center.x, center.y + radius * 0.34, 27, Color(0.20, 0.14, 0.30), radius * 1.9)

func _draw_caller() -> void:
    txt("THE CALLER SAYS", W * 0.5, top_pad + 36.0, 32, Color(0.99, 0.90, 0.70), W - 80.0)
    var bc: Vector2 = Vector2(W * 0.5, top_pad + 138.0)
    for k in range(12):
        var ang: float = float(k) * TAU / 12.0 + time * 0.25
        var tip: Vector2 = bc + Vector2(cos(ang), sin(ang)) * 118.0
        draw_line(bc + Vector2(cos(ang), sin(ang)) * 90.0, tip, Color(0.98, 0.82, 0.38, 0.55), 7.0)
    var pop: float = 1.0 + ball_pop_t * 0.35
    _draw_ball(bc, 78.0 * pop, current_call, true)
    var frac: float = clampf(call_timer / CALL_INTERVAL, 0.0, 1.0)
    var bar: Rect2 = Rect2(150.0, top_pad + 230.0, W - 300.0, 16.0)
    rr(bar, Color(0, 0, 0, 0.40), 8)
    rr(Rect2(bar.position.x, bar.position.y, bar.size.x * frac, bar.size.y), Color(0.98, 0.78, 0.30), 8)
    txt("next ball", W * 0.5, top_pad + 270.0, 24, Color(0.92, 0.86, 0.98), 240.0)
    txt("RECENT", 96.0, top_pad + 292.0, 24, Color(0.92, 0.86, 0.98), 150.0)
    for i in range(recent.size()):
        var bx: float = 196.0 + float(i) * 76.0
        _draw_ball(Vector2(bx, top_pad + 282.0), 31.0, int(recent[i]), false)
    for k in range(MAX_MISSES):
        var px: float = W * 0.5 + (float(k) - 2.0) * 58.0
        var py: float = top_pad + 340.0
        var used: bool = k < misses
        circ(Vector2(px, py), 21.0, Color(0.92, 0.36, 0.34) if used else Color(1, 1, 1, 0.22))
        ring(Vector2(px, py), 21.0, Color.WHITE, 3.5)
        if used:
            draw_line(Vector2(px - 10.0, py - 10.0), Vector2(px + 10.0, py + 10.0), Color.WHITE, 5.0)
            draw_line(Vector2(px + 10.0, py - 10.0), Vector2(px - 10.0, py + 10.0), Color.WHITE, 5.0)
    txt("MISSES", W * 0.5 - 196.0, top_pad + 350.0, 25, Color(0.99, 0.90, 0.70), 130.0)

func _draw_card() -> void:
    var panel: Rect2 = Rect2(GRID_X - 22.0, GRID_Y - 86.0, CELL * 5.0 + 44.0, CELL * 5.0 + 108.0)
    rr(Rect2(panel.position.x, panel.position.y + 9.0, panel.size.x, panel.size.y), Color(0, 0, 0, 0.40), 26)
    rr(panel, Color(0.97, 0.95, 0.90), 26)
    rr_outline(panel, Color(0.98, 0.78, 0.30), 26, 5)
    for col in range(5):
        var hx: float = GRID_X + float(col) * CELL + CELL * 0.5
        var hcol: Color = COL_COLS[col]
        circ(Vector2(hx, GRID_Y - 42.0), 34.0, hcol)
        ring(Vector2(hx, GRID_Y - 42.0), 34.0, Color(0.30, 0.18, 0.40), 4.0)
        txt(str(LETTERS[col]), hx, GRID_Y - 28.0, 42, Color.WHITE, 64.0)
    for idx in range(25):
        var rect: Rect2 = _cell_rect(idx)
        var center: Vector2 = rect.get_center()
        var col: int = idx % 5
        var hcol: Color = COL_COLS[col]
        var base: Color = Color(1.0, 0.99, 0.96) if (idx + int(idx / 5)) % 2 == 0 else Color(0.93, 0.90, 0.96)
        rr(rect, base, 16)
        rr_outline(rect, Color(hcol.r, hcol.g, hcol.b, 0.55), 16, 3)
        if idx == 12:
            star(center + Vector2(0.0, -14.0), 30.0, Color(0.98, 0.78, 0.30), sin(time * 2.0) * 0.12)
            txt("FREE", center.x, center.y + 40.0, 28, Color(0.55, 0.36, 0.10), 100.0)
        else:
            txt(str(int(card[idx])), center.x, center.y + 17.0, 46, Color(0.22, 0.16, 0.34), 100.0)
        if bool(marked[idx]) and idx != 12:
            circ(center, 44.0, Color(0.92, 0.34, 0.34, 0.72))
            circ(center + Vector2(-13.0, -15.0), 15.0, Color(1, 1, 1, 0.35))
            txt(str(int(card[idx])), center.x, center.y + 16.0, 42, Color.WHITE, 100.0)
        if win_line.has(idx):
            var pulse: float = 0.60 + sin(time * 8.0) * 0.40
            rr_outline(rect.grow(3.0), Color(0.98, 0.82, 0.30, pulse), 18, 8)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.44, 0.24, 0.58), Color(0.24, 0.12, 0.36))
    for k in range(7):
        var lx: float = 26.0 + float(k) * 112.0
        var sway: float = sin(time * 1.6 + float(k) * 1.4) * 8.0
        circ(Vector2(lx + sway, top_pad - 26.0), 13.0, Color(0.99, 0.85, 0.45, 0.90))
        circ(Vector2(lx + sway, top_pad - 26.0), 24.0, Color(0.99, 0.85, 0.45, 0.22))
    var curtain_l: PackedVector2Array = PackedVector2Array([Vector2(0.0, top_pad - 60.0), Vector2(66.0, top_pad - 60.0), Vector2(30.0, 470.0), Vector2(0.0, 470.0)])
    draw_colored_polygon(curtain_l, Color(0.62, 0.18, 0.30, 0.85))
    var curtain_r: PackedVector2Array = PackedVector2Array([Vector2(W, top_pad - 60.0), Vector2(W - 66.0, top_pad - 60.0), Vector2(W - 30.0, 470.0), Vector2(W, 470.0)])
    draw_colored_polygon(curtain_r, Color(0.62, 0.18, 0.30, 0.85))
    _draw_caller()
    _draw_card()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.16, 0.08, 0.26, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Daub called numbers. Any full line wins!"
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 100.0)

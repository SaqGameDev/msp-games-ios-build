extends "res://scripts/game_base.gd"
## Checkers Capture Chain — landscape jump puzzles. One red
## king against a row of black checkers on an 8x8 board. Your
## red piece is a king, so it may jump in all four diagonal
## directions. Tap the red piece, then tap a highlighted landing
## square to jump over and capture the black piece between.
## Each board is built so one unbroken chain captures every
## black piece. A wrong tap, or a jump that leaves you stuck
## with black pieces remaining, is a strike and resets the
## board. 3 strikes loses; clear all 6 boards to win.
##
## Chains verified by reasoning and script before writing:
## every jump moves two squares diagonally over an adjacent
## black piece onto an empty dark square.
## Squares are indexed row-major: idx = row * 8 + col.

const SQ: float = 62.0
const BX: float = 64.0
const MAX_STRIKES: int = 3
# name, red start, black squares, solution landings in order
const BOARDS: Array = [
["FIRST CHAIN", 49, [42, 28, 14], [35, 21, 7]],
["THE ZIGZAG", 55, [46, 28, 26, 42], [37, 19, 33, 51]],
["UP THE STAIRS", 58, [51, 37, 21, 19, 33], [44, 30, 12, 26, 40]],
["DOWN THE STAIRS", 8, [17, 19, 21, 37, 51], [26, 12, 30, 44, 58]],
["THE LONG WAY", 1, [10, 12, 14, 30, 44, 42], [19, 5, 23, 37, 51, 33]],
["THE FULL LOOP", 49, [42, 44, 46, 30, 28, 26, 10], [35, 53, 39, 21, 35, 17, 3]]]

var board_idx: int = 0
var solved: int = 0
var strikes: int = 0
var red_pos: int = 49
var blacks: Array = []
var captured: int = 0
var moves_made: int = 0
var selected: bool = true
var hint_sq: int = -1
var last_from: int = -1
var last_to: int = -1
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Checkers Capture Chain", "tagline": "One chain captures them all!", "howto": ["Tap your red king, then a glowing landing square.", "Jump over a black piece to capture it.", "Chain every jump: capture all in one run.", "Wrong tap or getting stuck is a strike!"], "bg": Color(0.30, 0.20, 0.16), "accent": Color(0.92, 0.36, 0.32), "accent2": Color(0.98, 0.82, 0.42)}

func start_game() -> void:
    solved = 0
    strikes = 0
    state = "play"
    particles = []
    _load_board(0)
    msg = "Board 1: chain all 3 jumps in one run!"
    msg_t = 3.6
    _update_hud()

func _board_def() -> Array:
    var def: Array = BOARDS[board_idx]
    return def

func _load_board(idx: int) -> void:
    board_idx = idx
    var def: Array = _board_def()
    red_pos = int(def[1])
    var start_blacks: Array = def[2]
    blacks = start_blacks.duplicate()
    captured = 0
    moves_made = 0
    selected = true
    hint_sq = -1
    last_from = -1
    last_to = -1

func _total_blacks() -> int:
    var def: Array = _board_def()
    var start_blacks: Array = def[2]
    return start_blacks.size()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("BOARD %d/6   CAPTURED %d/%d   STRIKES %d/%d" % [board_idx + 1, captured, _total_blacks(), strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-210.0, 210.0), rng.randf_range(-360.0, -80.0)), "t": 0.0, "col": col})

func _board_y() -> float:
    return top_pad + 40.0

func _sq_center(sq: int) -> Vector2:
    var col: int = sq % 8
    var row: int = int(sq / 8)
    return Vector2(BX + float(col) * SQ + SQ * 0.5, _board_y() + float(row) * SQ + SQ * 0.5)

func _sq_rect(sq: int) -> Rect2:
    var col: int = sq % 8
    var row: int = int(sq / 8)
    return Rect2(BX + float(col) * SQ, _board_y() + float(row) * SQ, SQ, SQ)

func legal_jumps() -> Array:
    var out: Array = []
    var row: int = int(red_pos / 8)
    var col: int = red_pos % 8
    var dirs: Array = [[-2, -2], [-2, 2], [2, -2], [2, 2]]
    for d in dirs:
        var dd: Array = d
        var r2: int = row + int(dd[0])
        var c2: int = col + int(dd[1])
        if r2 < 0 or r2 > 7 or c2 < 0 or c2 > 7:
            continue
        var mid: int = (row + int(dd[0]) / 2) * 8 + col + int(dd[1]) / 2
        var land: int = r2 * 8 + c2
        if blacks.has(mid) and not blacks.has(land):
            out.append(land)
    return out

func _strike(why: String) -> void:
    strikes += 1
    _sfx("bad", 0.9)
    if strikes >= MAX_STRIKES:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "CHAIN BROKEN - %d BOARDS CLEARED" % solved)
    else:
        msg = why + " Strike %d/%d - board reset." % [strikes, MAX_STRIKES]
        msg_t = 3.2
        _load_board(board_idx)
    _update_hud()

func _board_cleared() -> void:
    solved += 1
    _sfx("coin", 1.2)
    _burst(_sq_center(red_pos), Color(0.98, 0.82, 0.42), 28)
    if ctx != null:
        ctx.add_score(200)
    if solved >= BOARDS.size():
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.add_score(400)
            ctx.end_game(true, "CHAIN MASTER - ALL 6 BOARDS CLEARED!")
        _update_hud()
        return
    var next_idx: int = board_idx + 1
    _load_board(next_idx)
    msg = "Board clear! Board %d: capture all %d." % [board_idx + 1, _total_blacks()]
    msg_t = 3.4
    _update_hud()

func do_jump(landing: int) -> bool:
    if state != "play":
        return false
    if not legal_jumps().has(landing):
        return false
    var mid_row: int = int((int(red_pos / 8) + int(landing / 8)) / 2)
    var mid_col: int = int(((red_pos % 8) + (landing % 8)) / 2)
    var mid: int = mid_row * 8 + mid_col
    _burst(_sq_center(mid), Color(0.30, 0.28, 0.34), 16)
    _burst(_sq_center(landing), Color(0.94, 0.42, 0.38), 10)
    blacks.erase(mid)
    last_from = red_pos
    last_to = landing
    red_pos = landing
    captured += 1
    moves_made += 1
    hint_sq = -1
    selected = true
    _sfx("pop", 1.0 + float(captured) * 0.07)
    if ctx != null:
        ctx.add_score(50)
    if blacks.size() == 0:
        _board_cleared()
        return true
    if legal_jumps().size() == 0:
        _strike("Stuck with %d black pieces left!" % blacks.size())
        return true
    msg = "Captured %d/%d - keep the chain going!" % [captured, _total_blacks()]
    msg_t = 2.2
    _update_hud()
    return true

func show_hint() -> bool:
    if state != "play":
        return false
    var def: Array = _board_def()
    var solution: Array = def[3]
    var expected: int = int(def[1])
    if moves_made > 0 and moves_made <= solution.size():
        expected = int(solution[moves_made - 1])
    if moves_made < solution.size() and red_pos == expected:
        hint_sq = int(solution[moves_made])
        msg = "Hint: jump to the golden square!"
        msg_t = 3.0
        _sfx("click", 1.1)
        return true
    hint_sq = -1
    msg = "Off the chain - RESET to try the board again."
    msg_t = 3.0
    _sfx("click", 0.85)
    return false

func reset_board() -> bool:
    if state != "play":
        return false
    _load_board(board_idx)
    msg = "Board reset. Capture all %d in one chain." % _total_blacks()
    msg_t = 2.6
    _sfx("click", 0.9)
    _update_hud()
    return true

func _panel_rect() -> Rect2:
    return Rect2(620.0, top_pad + 20.0, W - 656.0, H - top_pad - 84.0)

func _hint_rect() -> Rect2:
    var panel: Rect2 = _panel_rect()
    return Rect2(panel.position.x + 28.0, panel.position.y + panel.size.y - 118.0, 268.0, 78.0)

func _reset_rect() -> Rect2:
    var panel: Rect2 = _panel_rect()
    return Rect2(panel.position.x + 324.0, panel.position.y + panel.size.y - 118.0, 268.0, 78.0)

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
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
        if _hint_rect().grow(6.0).has_point(p):
            show_hint()
            return
        if _reset_rect().grow(6.0).has_point(p):
            reset_board()
            return
        for sq in range(64):
            if _sq_rect(sq).has_point(p):
                if sq == red_pos:
                    selected = true
                    _sfx("click", 1.05)
                    return
                if selected and legal_jumps().has(sq):
                    do_jump(sq)
                    return
                _strike("That is not a capture jump!")
                return

func smoke_exercise() -> Dictionary:
    state = "play"
    solved = 0
    strikes = 0
    _load_board(0)
    var def: Array = _board_def()
    var solution: Array = def[3]
    var all_jumped: bool = true
    for landing in solution:
        if not do_jump(int(landing)):
            all_jumped = false
    return {"ok": all_jumped and solved == 1 and board_idx == 1, "solved": solved, "board": board_idx + 1, "strikes": strikes}

func _draw_checker(center: Vector2, red: bool) -> void:
    circ(center + Vector2(0.0, 6.0), 27.0, Color(0, 0, 0, 0.38))
    var body: Color = Color(0.88, 0.30, 0.28) if red else Color(0.18, 0.17, 0.22)
    circ(center, 27.0, body)
    var rim: Color = Color(0.55, 0.14, 0.14) if red else Color(0.62, 0.60, 0.66)
    ring(center, 27.0, rim, 4.5)
    ring(center, 19.0, Color(1, 1, 1, 0.38 if red else 0.30), 3.5)
    circ(center + Vector2(-9.0, -11.0), 7.0, Color(1, 1, 1, 0.55 if red else 0.32))
    if red:
        var crown: PackedVector2Array = PackedVector2Array([center + Vector2(-13.0, 8.0), center + Vector2(-13.0, -6.0), center + Vector2(-6.0, 2.0), center + Vector2(0.0, -11.0), center + Vector2(6.0, 2.0), center + Vector2(13.0, -6.0), center + Vector2(13.0, 8.0)])
        draw_colored_polygon(crown, Color(0.99, 0.84, 0.42))
        draw_line(center + Vector2(-13.0, 11.0), center + Vector2(13.0, 11.0), Color(0.99, 0.84, 0.42), 4.0)

func _draw_board() -> void:
    txt("CAPTURE EVERY BLACK PIECE IN ONE CHAIN", BX + SQ * 4.0, top_pad + 26.0, 28, Color(0.99, 0.92, 0.82), 580.0)
    var frame: Rect2 = Rect2(BX - 16.0, _board_y() - 16.0, SQ * 8.0 + 32.0, SQ * 8.0 + 32.0)
    rr(Rect2(frame.position.x, frame.position.y + 8.0, frame.size.x, frame.size.y), Color(0, 0, 0, 0.40), 18)
    rr(frame, Color(0.32, 0.20, 0.14), 18)
    rr_outline(frame, Color(0.98, 0.82, 0.42), 18, 4)
    for sq in range(64):
        var rect: Rect2 = _sq_rect(sq)
        var row: int = int(sq / 8)
        var col: int = sq % 8
        var dark: bool = (row + col) % 2 == 1
        var base: Color = Color(0.48, 0.30, 0.22) if dark else Color(0.93, 0.84, 0.68)
        rr(rect, base, 3)
        if sq == last_from or sq == last_to:
            rr(rect, Color(0.98, 0.82, 0.35, 0.38), 3)
    if selected and state == "play":
        var jumps: Array = legal_jumps()
        for landing in jumps:
            var land: int = int(landing)
            var center: Vector2 = _sq_center(land)
            var pulse: float = 0.55 + sin(time * 7.0) * 0.35
            circ(center, 24.0, Color(0.55, 0.95, 0.58, 0.34))
            ring(center, 24.0, Color(0.55, 0.98, 0.60, pulse), 5.0)
            circ(center, 7.0, Color(0.85, 1.0, 0.86, 0.95))
            var mid_row: int = int((int(red_pos / 8) + int(land / 8)) / 2)
            var mid_col: int = int(((red_pos % 8) + (land % 8)) / 2)
            var mid_center: Vector2 = _sq_center(mid_row * 8 + mid_col)
            draw_line(_sq_center(red_pos), center, Color(0.98, 0.88, 0.50, 0.55), 5.0)
            ring(mid_center, 31.0, Color(0.98, 0.62, 0.40, 0.75), 4.0)
    if hint_sq >= 0:
        var hcenter: Vector2 = _sq_center(hint_sq)
        var hpulse: float = 0.65 + sin(time * 9.0) * 0.35
        ring(hcenter, 30.0, Color(0.99, 0.84, 0.35, hpulse), 8.0)
        star(hcenter + Vector2(0.0, -34.0), 13.0, Color(0.99, 0.84, 0.35))
    for sq in blacks:
        _draw_checker(_sq_center(int(sq)), false)
    _draw_checker(_sq_center(red_pos), true)
    if selected:
        ring(_sq_center(red_pos), 32.0, Color(0.98, 0.82, 0.30, 0.85), 5.0)

func _draw_panel() -> void:
    var panel: Rect2 = _panel_rect()
    rr(Rect2(panel.position.x, panel.position.y + 7.0, panel.size.x, panel.size.y), Color(0, 0, 0, 0.34), 22)
    rr(panel, Color(0.24, 0.16, 0.13, 0.97), 22)
    rr_outline(panel, Color(0.98, 0.82, 0.42), 22, 4)
    var cx: float = panel.get_center().x
    txt("BOARD %d OF 6" % (board_idx + 1), cx, panel.position.y + 48.0, 30, Color(0.98, 0.82, 0.42), panel.size.x - 40.0)
    txt(str(_board_def()[0]), cx, panel.position.y + 98.0, 44, Color.WHITE, panel.size.x - 36.0)
    txt("CAPTURE ALL %d IN ONE CHAIN" % _total_blacks(), cx, panel.position.y + 142.0, 31, Color(0.98, 0.72, 0.55), panel.size.x - 40.0)
    for k in range(6):
        var px: float = cx + (float(k) - 2.5) * 56.0
        var done: bool = k < solved
        circ(Vector2(px, panel.position.y + 186.0), 19.0, Color(0.88, 0.36, 0.32) if done else Color(1, 1, 1, 0.22))
        ring(Vector2(px, panel.position.y + 186.0), 19.0, Color.WHITE, 3.5)
        if done:
            star(Vector2(px, panel.position.y + 186.0), 11.0, Color(0.99, 0.88, 0.45))
        else:
            txt(str(k + 1), px, panel.position.y + 195.0, 24, Color.WHITE, 36.0)
    txt("CHAIN", cx - 170.0, panel.position.y + 252.0, 28, Color(0.99, 0.92, 0.82), 140.0)
    for k in range(_total_blacks()):
        var px2: float = cx - 60.0 + float(k) * 52.0
        var taken: bool = k < captured
        circ(Vector2(px2, panel.position.y + 242.0), 18.0, Color(0.30, 0.28, 0.34) if taken else Color(0.18, 0.17, 0.22))
        ring(Vector2(px2, panel.position.y + 242.0), 18.0, Color(0.98, 0.82, 0.42) if taken else Color(1, 1, 1, 0.55), 3.5)
        if taken:
            draw_line(Vector2(px2 - 8.0, panel.position.y + 234.0), Vector2(px2 + 8.0, panel.position.y + 250.0), Color(0.98, 0.82, 0.42), 4.5)
            draw_line(Vector2(px2 + 8.0, panel.position.y + 234.0), Vector2(px2 - 8.0, panel.position.y + 250.0), Color(0.98, 0.82, 0.42), 4.5)
    txt("STRIKES", cx - 150.0, panel.position.y + 310.0, 27, Color(0.99, 0.92, 0.82), 170.0)
    for k in range(MAX_STRIKES):
        var px3: float = cx + 30.0 + float(k) * 58.0
        var used: bool = k < strikes
        circ(Vector2(px3, panel.position.y + 300.0), 20.0, Color(0.92, 0.36, 0.34) if used else Color(1, 1, 1, 0.22))
        ring(Vector2(px3, panel.position.y + 300.0), 20.0, Color.WHITE, 3.5)
        if used:
            draw_line(Vector2(px3 - 9.0, panel.position.y + 291.0), Vector2(px3 + 9.0, panel.position.y + 309.0), Color.WHITE, 5.0)
            draw_line(Vector2(px3 + 9.0, panel.position.y + 291.0), Vector2(px3 - 9.0, panel.position.y + 309.0), Color.WHITE, 5.0)
    txt("Your red king jumps in every direction.", cx, panel.position.y + 362.0, 27, Color(0.94, 0.88, 0.80), panel.size.x - 70.0)
    var hint_btn: Rect2 = _hint_rect()
    rr(Rect2(hint_btn.position.x, hint_btn.position.y + 6.0, hint_btn.size.x, hint_btn.size.y), Color(0, 0, 0, 0.35), 20)
    rr(hint_btn, Color(0.88, 0.64, 0.24), 20)
    rr_outline(hint_btn, Color.WHITE, 20, 4)
    txt("HINT", hint_btn.get_center().x, hint_btn.get_center().y + 15.0, 40, Color.WHITE, 240.0)
    var reset_btn: Rect2 = _reset_rect()
    rr(Rect2(reset_btn.position.x, reset_btn.position.y + 6.0, reset_btn.size.x, reset_btn.size.y), Color(0, 0, 0, 0.35), 20)
    rr(reset_btn, Color(0.44, 0.34, 0.28), 20)
    rr_outline(reset_btn, Color.WHITE, 20, 4)
    txt("RESET", reset_btn.get_center().x, reset_btn.get_center().y + 15.0, 40, Color.WHITE, 240.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.46, 0.32, 0.24), Color(0.26, 0.17, 0.13))
    for k in range(9):
        var lx: float = 40.0 + float(k) * 152.0
        draw_line(Vector2(lx, top_pad), Vector2(lx - 60.0, H), Color(0, 0, 0, 0.10), 10.0)
    _draw_board()
    _draw_panel()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 62.0, 560.0, 48.0)
    rr(pill, Color(0.20, 0.12, 0.10, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Tap a glowing square to jump and capture!"
    txt(line, pill.get_center().x, H - 30.0, 24, Color.WHITE, pill.size.x - 36.0)

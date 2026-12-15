extends "res://scripts/game_base.gd"
## Reversi Garden Stones — portrait Reversi (Othello) on an 8x8
## garden board. You play the dark stones. Tap a highlighted
## square to place a stone and flip every line of pale stones
## trapped between yours. The garden keeper (AI) answers after a
## short pause, greedily taking the most flips and loving
## corners. If a side has no legal move it passes; the game
## ends when the board is full or neither side can move.
## Most stones wins. Your score is built from flips and the
## final stone difference.

const CELL: float = 80.0
const BOARD_X: float = 40.0
const EMPTY: int = 0
const BLACK: int = 1
const WHITE: int = 2

var board: Array = []
var turn: int = BLACK
var ai_timer: float = -1.0
var last_move: int = -1
var flip_anim: Dictionary = {}
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Reversi Garden Stones", "tagline": "Flip the garden to your colour!", "howto": ["Tap a glowing square to place a dark stone.", "Trap pale stones in a line to flip them dark.", "Corners are safe. No move means you pass.", "Finish with more stones than the keeper!"], "bg": Color(0.18, 0.36, 0.24), "accent": Color(0.55, 0.86, 0.52), "accent2": Color(0.98, 0.82, 0.45)}

func start_game() -> void:
    board = _initial_board()
    turn = BLACK
    ai_timer = -1.0
    last_move = -1
    flip_anim = {}
    particles = []
    state = "play"
    msg = "Your move! Tap a glowing square."
    msg_t = 3.6
    _update_hud()

func _initial_board() -> Array:
    var b: Array = []
    for i in range(64):
        b.append(EMPTY)
    b[27] = WHITE
    b[28] = BLACK
    b[35] = BLACK
    b[36] = WHITE
    return b

func _board_y() -> float:
    return top_pad + 224.0

func _cell_center(idx: int) -> Vector2:
    var col: int = idx % 8
    var row: int = int(idx / 8)
    return Vector2(BOARD_X + float(col) * CELL + CELL * 0.5, _board_y() + float(row) * CELL + CELL * 0.5)

func _cell_rect(idx: int) -> Rect2:
    var col: int = idx % 8
    var row: int = int(idx / 8)
    return Rect2(BOARD_X + float(col) * CELL, _board_y() + float(row) * CELL, CELL, CELL)

func _count(b: Array, player: int) -> int:
    var n: int = 0
    for v in b:
        if int(v) == player:
            n += 1
    return n

func _update_hud() -> void:
    if ctx != null:
        var who: String = "YOUR MOVE" if turn == BLACK else "KEEPER THINKING"
        ctx.set_hud("YOU %d   KEEPER %d   %s" % [_count(board, BLACK), _count(board, WHITE), who])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-320.0, -70.0)), "t": 0.0, "col": col})

func flips_for(b: Array, idx: int, player: int) -> Array:
    var out: Array = []
    if idx < 0 or idx >= 64 or int(b[idx]) != EMPTY:
        return out
    var opponent: int = WHITE if player == BLACK else BLACK
    var row: int = int(idx / 8)
    var col: int = idx % 8
    var dirs: Array = [[-1, -1], [-1, 0], [-1, 1], [0, -1], [0, 1], [1, -1], [1, 0], [1, 1]]
    for d in dirs:
        var dd: Array = d
        var line: Array = []
        var r2: int = row + int(dd[0])
        var c2: int = col + int(dd[1])
        while r2 >= 0 and r2 < 8 and c2 >= 0 and c2 < 8 and int(b[r2 * 8 + c2]) == opponent:
            line.append(r2 * 8 + c2)
            r2 += int(dd[0])
            c2 += int(dd[1])
        if line.size() > 0 and r2 >= 0 and r2 < 8 and c2 >= 0 and c2 < 8 and int(b[r2 * 8 + c2]) == player:
            for cell in line:
                out.append(int(cell))
    return out

func legal_moves(b: Array, player: int) -> Array:
    var out: Array = []
    for idx in range(64):
        if int(b[idx]) == EMPTY and flips_for(b, idx, player).size() > 0:
            out.append(idx)
    return out

func apply_on_board(b: Array, idx: int, player: int) -> int:
    var flips: Array = flips_for(b, idx, player)
    if flips.size() == 0:
        return 0
    b[idx] = player
    for cell in flips:
        b[int(cell)] = player
    return flips.size()

func _finish() -> void:
    state = "over"
    ai_timer = -1.0
    var mine: int = _count(board, BLACK)
    var theirs: int = _count(board, WHITE)
    var diff: int = mine - theirs
    if diff > 0:
        _sfx("win")
        _burst(Vector2(W * 0.5, _board_y() + 240.0), Color(0.55, 0.95, 0.58), 36)
        if ctx != null:
            ctx.add_score(diff * 20 + 300)
            ctx.end_game(true, "GARDEN YOURS - %d TO %d STONES" % [mine, theirs])
    elif diff == 0:
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "DEAD HEAT - %d STONES EACH" % mine)
    else:
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "KEEPER WINS - %d TO %d STONES" % [theirs, mine])
    _update_hud()

func _advance_turn(next_player: int) -> void:
    if state != "play":
        return
    var other: int = WHITE if next_player == BLACK else BLACK
    if legal_moves(board, next_player).size() > 0:
        turn = next_player
        if turn == WHITE:
            ai_timer = 0.6
    elif legal_moves(board, other).size() > 0:
        turn = other
        if next_player == BLACK:
            msg = "No legal move - you pass. Keeper plays again."
            ai_timer = 0.6
        else:
            msg = "Keeper has no move and passes. Your turn!"
            ai_timer = -1.0
        msg_t = 3.0
        _sfx("click", 0.85)
    else:
        _finish()
        return
    _update_hud()

func _place(idx: int, player: int) -> bool:
    var flips: Array = flips_for(board, idx, player)
    if flips.size() == 0:
        return false
    apply_on_board(board, idx, player)
    last_move = idx
    flip_anim[idx] = 0.0
    for cell in flips:
        flip_anim[int(cell)] = 0.0
    var col: Color = Color(0.30, 0.30, 0.38) if player == BLACK else Color(0.96, 0.94, 0.88)
    _burst(_cell_center(idx), col, 12)
    _burst(_cell_center(idx), Color(0.62, 0.92, 0.55), 8)
    if player == BLACK:
        _sfx("good", 1.05)
        if ctx != null:
            ctx.add_score(flips.size() * 5)
        msg = "Flipped %d stone%s!" % [flips.size(), "s" if flips.size() != 1 else ""]
        msg_t = 2.0
    else:
        _sfx("pop", 0.9)
        msg = "Keeper flips %d. Your move!" % flips.size()
        msg_t = 2.0
    _advance_turn(WHITE if player == BLACK else BLACK)
    return true

func player_move(idx: int) -> bool:
    if state != "play" or turn != BLACK:
        return false
    if not legal_moves(board, BLACK).has(idx):
        msg = "That square traps no pale stones."
        msg_t = 2.0
        _sfx("bad", 0.75)
        return false
    return _place(idx, BLACK)

func _ai_move() -> void:
    if state != "play" or turn != WHITE:
        return
    var moves: Array = legal_moves(board, WHITE)
    if moves.size() == 0:
        _advance_turn(BLACK)
        return
    var best_score: int = -1
    var best: Array = []
    for idx in moves:
        var cell: int = int(idx)
        var score: int = flips_for(board, cell, WHITE).size() * 10
        if cell == 0 or cell == 7 or cell == 56 or cell == 63:
            score += 60
        if score > best_score:
            best_score = score
            best = [cell]
        elif score == best_score:
            best.append(cell)
    var chosen: int = int(best[rng.randi_range(0, best.size() - 1)])
    _place(chosen, WHITE)

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "play" and ai_timer > 0.0:
        ai_timer -= delta
        if ai_timer <= 0.0:
            ai_timer = -1.0
            _ai_move()
    var done_keys: Array = []
    for key in flip_anim.keys():
        var t: float = float(flip_anim[key]) + delta
        flip_anim[key] = t
        if t > 0.45:
            done_keys.append(key)
    for key in done_keys:
        flip_anim.erase(key)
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
    if state != "play" or turn != BLACK:
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        for idx in range(64):
            if _cell_rect(idx).has_point(p):
                player_move(idx)
                return

func smoke_exercise() -> Dictionary:
    var test_board: Array = _initial_board()
    var opening: int = legal_moves(test_board, BLACK).size()
    var flipped: int = apply_on_board(test_board, 19, BLACK)
    var mine: int = _count(test_board, BLACK)
    var theirs: int = _count(test_board, WHITE)
    return {"ok": opening == 4 and flipped == 1 and mine == 4 and theirs == 1, "opening_moves": opening, "flipped": flipped, "black": mine, "white": theirs}

func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
    var pts: PackedVector2Array = PackedVector2Array()
    for k in range(40):
        var ang: float = float(k) * TAU / 40.0
        pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
    draw_colored_polygon(pts, col)

func _draw_stone(idx: int) -> void:
    var value: int = int(board[idx])
    if value == EMPTY:
        return
    var center: Vector2 = _cell_center(idx)
    var width_factor: float = 1.0
    if flip_anim.has(idx):
        var t: float = clampf(float(flip_anim[idx]) / 0.45, 0.0, 1.0)
        width_factor = absf(cos(t * PI))
        width_factor = maxf(width_factor, 0.12)
    _ellipse(center + Vector2(0.0, 5.0), 31.0 * width_factor, 29.0, Color(0, 0, 0, 0.35))
    var body: Color = Color(0.16, 0.16, 0.22) if value == BLACK else Color(0.97, 0.95, 0.90)
    var rim: Color = Color(0.45, 0.48, 0.58) if value == BLACK else Color(0.72, 0.68, 0.58)
    _ellipse(center, 33.5 * width_factor, 32.5, rim)
    _ellipse(center, 32.0 * width_factor, 31.0, body)
    _ellipse(center + Vector2(0.0, -3.0), 26.0 * width_factor, 24.0, Color(body.r + 0.07, body.g + 0.07, body.b + 0.07))
    circ(center + Vector2(-11.0 * width_factor, -13.0), 7.0, Color(1, 1, 1, 0.60 if value == BLACK else 0.85))
    if idx == last_move:
        ring(center, 35.0, Color(0.98, 0.82, 0.42, 0.90), 4.0)

func _draw_score_cards() -> void:
    var y: float = top_pad + 112.0
    var mine_card: Rect2 = Rect2(40.0, y, 300.0, 88.0)
    var their_card: Rect2 = Rect2(380.0, y, 300.0, 88.0)
    rr(Rect2(mine_card.position.x, y + 6.0, 300.0, 88.0), Color(0, 0, 0, 0.32), 20)
    rr(mine_card, Color(0.16, 0.16, 0.22, 0.97), 20)
    rr_outline(mine_card, Color(0.98, 0.82, 0.42) if turn == BLACK and state == "play" else Color(1, 1, 1, 0.45), 20, 5 if turn == BLACK else 3)
    circ(Vector2(96.0, y + 44.0), 27.0, Color(0.08, 0.08, 0.12))
    ring(Vector2(96.0, y + 44.0), 27.0, Color(0.62, 0.66, 0.78), 4.0)
    circ(Vector2(87.0, y + 34.0), 6.0, Color(1, 1, 1, 0.65))
    txt("YOU", 176.0, y + 40.0, 28, Color(0.92, 0.94, 0.98), 130.0)
    txt(str(_count(board, BLACK)), 272.0, y + 62.0, 52, Color.WHITE, 110.0)
    rr(Rect2(their_card.position.x, y + 6.0, 300.0, 88.0), Color(0, 0, 0, 0.32), 20)
    rr(their_card, Color(0.95, 0.93, 0.87, 0.97), 20)
    rr_outline(their_card, Color(0.98, 0.82, 0.42) if turn == WHITE and state == "play" else Color(0.55, 0.50, 0.42, 0.7), 20, 5 if turn == WHITE else 3)
    circ(Vector2(436.0, y + 44.0), 27.0, Color(0.99, 0.98, 0.94))
    ring(Vector2(436.0, y + 44.0), 27.0, Color(0.72, 0.68, 0.58), 4.0)
    circ(Vector2(427.0, y + 34.0), 6.0, Color(1, 1, 1, 0.9))
    txt("KEEPER", 530.0, y + 40.0, 28, Color(0.30, 0.28, 0.24), 150.0)
    txt(str(_count(board, WHITE)), 626.0, y + 62.0, 52, Color(0.22, 0.20, 0.18), 100.0)

func _draw_board() -> void:
    var by: float = _board_y()
    var frame: Rect2 = Rect2(BOARD_X - 18.0, by - 18.0, CELL * 8.0 + 36.0, CELL * 8.0 + 36.0)
    rr(Rect2(frame.position.x, frame.position.y + 9.0, frame.size.x, frame.size.y), Color(0, 0, 0, 0.40), 24)
    rr(frame, Color(0.24, 0.42, 0.28), 24)
    rr_outline(frame, Color(0.98, 0.82, 0.42), 24, 4)
    for idx in range(64):
        var rect: Rect2 = _cell_rect(idx)
        var row: int = int(idx / 8)
        var col: int = idx % 8
        var base: Color = Color(0.34, 0.62, 0.38) if (row + col) % 2 == 0 else Color(0.29, 0.56, 0.34)
        rr(rect.grow(-2.0), base, 8)
        if (idx * 7 + row * 3) % 11 == 0:
            circ(rect.position + Vector2(16.0, 62.0), 4.0, Color(0.55, 0.86, 0.52, 0.65))
            circ(rect.position + Vector2(24.0, 58.0), 3.0, Color(0.55, 0.86, 0.52, 0.55))
    var moves: Array = []
    if state == "play" and turn == BLACK:
        moves = legal_moves(board, BLACK)
    for idx in moves:
        var cell: int = int(idx)
        var center: Vector2 = _cell_center(cell)
        var pulse: float = 0.55 + sin(time * 7.0 + float(cell)) * 0.35
        circ(center, 25.0, Color(0.98, 0.88, 0.45, 0.30))
        ring(center, 25.0, Color(0.98, 0.88, 0.45, pulse), 4.5)
        txt(str(flips_for(board, cell, BLACK).size()), center.x, center.y + 11.0, 30, Color(0.99, 0.94, 0.72), 50.0)
    for idx in range(64):
        _draw_stone(idx)
    var corners: Array = [Vector2(BOARD_X - 8.0, by - 8.0), Vector2(BOARD_X + CELL * 8.0 + 8.0, by - 8.0), Vector2(BOARD_X - 8.0, by + CELL * 8.0 + 8.0), Vector2(BOARD_X + CELL * 8.0 + 8.0, by + CELL * 8.0 + 8.0)]
    for c in corners:
        var center2: Vector2 = c
        for k in range(5):
            var ang: float = float(k) * TAU / 5.0
            circ(center2 + Vector2(cos(ang), sin(ang)) * 10.0, 8.0, Color(0.96, 0.62, 0.72))
        circ(center2, 6.0, Color(0.99, 0.86, 0.42))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.30, 0.54, 0.36), Color(0.16, 0.34, 0.23))
    for k in range(8):
        var lx: float = 30.0 + float(k) * 96.0
        var sway: float = sin(time * 1.8 + float(k) * 1.7) * 7.0
        circ(Vector2(lx + sway, top_pad - 30.0), 15.0, Color(0.55, 0.86, 0.52, 0.50))
        circ(Vector2(lx + 34.0 - sway, H - 24.0), 13.0, Color(0.55, 0.86, 0.52, 0.35))
    txt("FLIP THE GARDEN DARK", W * 0.5, top_pad + 48.0, 38, Color(0.97, 0.99, 0.92), W - 60.0)
    txt("Numbers on glowing squares = stones flipped", W * 0.5, top_pad + 88.0, 26, Color(0.86, 0.96, 0.86), W - 60.0)
    _draw_score_cards()
    _draw_board()
    var mine: int = _count(board, BLACK)
    var theirs: int = _count(board, WHITE)
    var total: int = maxi(mine + theirs, 1)
    var bar: Rect2 = Rect2(60.0, _board_y() + CELL * 8.0 + 44.0, W - 120.0, 30.0)
    rr(bar, Color(0.95, 0.93, 0.87), 15)
    rr(Rect2(bar.position.x, bar.position.y, bar.size.x * float(mine) / float(total), bar.size.y), Color(0.16, 0.16, 0.22), 15)
    rr_outline(bar, Color(0.98, 0.82, 0.42), 15, 3)
    txt("STONE BALANCE", W * 0.5, bar.position.y + 58.0, 24, Color(0.92, 0.98, 0.90), 300.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.10, 0.24, 0.16, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Trap pale stones in a line to flip them."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 100.0)

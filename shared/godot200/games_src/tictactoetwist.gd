extends "res://scripts/game_base.gd"
## Tic Tac Toe Twist — portrait vanishing-marks tic tac toe.
## Each side may hold only three marks on the 3x3 board:
## placing a fourth mark removes your oldest one first, so
## lines melt away as fast as they form. Your oldest mark
## pulses pale as a warning that it is next to vanish. Three
## in a row after the removal wins the round; first to three
## round wins takes the match. The rival simulates every
## placement including the vanishing rule: it takes a win,
## blocks yours, then favours centre and corners. Cells are
## indexed row-major from the top-left.

const EMPTY: int = 0
const PLAYER: int = 1
const RIVAL: int = 2
const CELL: float = 192.0
const BOARD_X: float = 72.0
const LINES: Array = [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]]

var board: Array = []
var player_order: Array = []
var rival_order: Array = []
var turn: int = PLAYER
var round_num: int = 1
var wins_player: int = 0
var wins_rival: int = 0
var starter: int = PLAYER
var win_line: Array = []
var ai_timer: float = -1.0
var round_timer: float = -1.0
var last_cell: int = -1
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Tic Tac Toe Twist", "tagline": "Only three marks each - the oldest vanishes!", "howto": ["Tap a square to place your X.", "A 4th mark removes your oldest X.", "Pale pulsing mark vanishes next - plan!", "Three in a row wins. First to 3 rounds."], "bg": Color(0.20, 0.24, 0.52), "accent": Color(0.36, 0.84, 0.92), "accent2": Color(0.98, 0.56, 0.42)}

func start_game() -> void:
    round_num = 1
    wins_player = 0
    wins_rival = 0
    starter = PLAYER
    particles = []
    state = "play"
    _start_round()
    msg = "Round 1: tap a square to place your X!"
    msg_t = 3.6
    _update_hud()

func _empty_board() -> Array:
    var b: Array = []
    for i in range(9):
        b.append(EMPTY)
    return b

func _start_round() -> void:
    board = _empty_board()
    player_order = []
    rival_order = []
    win_line = []
    last_cell = -1
    round_timer = -1.0
    turn = starter
    ai_timer = 0.7 if turn == RIVAL else -1.0
    _update_hud()

func _board_y() -> float:
    return top_pad + 300.0

func _cell_center(idx: int) -> Vector2:
    var row: int = int(idx / 3)
    var col: int = idx % 3
    return Vector2(BOARD_X + float(col) * CELL + CELL * 0.5, _board_y() + float(row) * CELL + CELL * 0.5)

func winning_line(b: Array, player: int) -> Array:
    for line_v in LINES:
        var line: Array = line_v
        var ok: bool = true
        for idx_v in line:
            if int(b[int(idx_v)]) != player:
                ok = false
        if ok:
            return line.duplicate()
    return []

func place_mark(b_in: Array, order_in: Array, cell: int, player: int) -> Dictionary:
    var b: Array = b_in.duplicate()
    var order: Array = order_in.duplicate()
    if cell < 0 or cell > 8 or int(b[cell]) != EMPTY:
        return {"ok": false, "board": b, "order": order, "removed": -1, "line": []}
    var removed: int = -1
    if order.size() >= 3:
        removed = int(order.pop_front())
        b[removed] = EMPTY
    b[cell] = player
    order.append(cell)
    return {"ok": true, "board": b, "order": order, "removed": removed, "line": winning_line(b, player)}

func ai_choose(b: Array, p_order: Array, r_order: Array) -> int:
    for cell in range(9):
        if int(b[cell]) == EMPTY:
            var r: Dictionary = place_mark(b, r_order, cell, RIVAL)
            var line: Array = r["line"]
            if line.size() == 3:
                return cell
    for cell in range(9):
        if int(b[cell]) == EMPTY:
            var r: Dictionary = place_mark(b, p_order, cell, PLAYER)
            var line: Array = r["line"]
            if line.size() == 3:
                return cell
    if int(b[4]) == EMPTY:
        return 4
    var corners: Array = [0, 2, 6, 8]
    var open_corners: Array = []
    for c in corners:
        if int(b[int(c)]) == EMPTY:
            open_corners.append(int(c))
    if not open_corners.is_empty() and rng.randf() < 0.8:
        return int(open_corners[rng.randi_range(0, open_corners.size() - 1)])
    var open_cells: Array = []
    for cell in range(9):
        if int(b[cell]) == EMPTY:
            open_cells.append(cell)
    if open_cells.is_empty():
        return -1
    return int(open_cells[rng.randi_range(0, open_cells.size() - 1)])

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("ROUND %d   YOU %d - %d RIVAL   FIRST TO 3" % [round_num, wins_player, wins_rival])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-180.0, 180.0), rng.randf_range(-330.0, -70.0)), "t": 0.0, "col": col})

func _place(cell: int, player: int) -> bool:
    if state != "play" or round_timer > 0.0:
        return false
    var order: Array = player_order if player == PLAYER else rival_order
    var r: Dictionary = place_mark(board, order, cell, player)
    if not bool(r["ok"]):
        if player == PLAYER:
            msg = "That square is taken - pick an empty one."
            msg_t = 2.0
            _sfx("bad", 0.8)
        return false
    board = r["board"]
    if player == PLAYER:
        player_order = r["order"]
    else:
        rival_order = r["order"]
    last_cell = cell
    var removed: int = int(r["removed"])
    if removed >= 0:
        _burst(_cell_center(removed), Color(0.85, 0.88, 1.0), 10)
        _sfx("pop", 0.7)
    _burst(_cell_center(cell), Color(0.36, 0.84, 0.92) if player == PLAYER else Color(0.98, 0.56, 0.42), 12)
    _sfx("tap", 1.1 if player == PLAYER else 0.9)
    var line: Array = r["line"]
    if line.size() == 3:
        win_line = line
        if player == PLAYER:
            wins_player += 1
            _sfx("coin", 1.2)
            if ctx != null:
                ctx.add_score(250)
            msg = "Three in a row! You take round %d." % round_num
        else:
            wins_rival += 1
            _sfx("bad", 0.85)
            msg = "Rival lines up three and takes the round."
        msg_t = 2.6
        round_timer = 2.0
        _update_hud()
        return true
    turn = RIVAL if player == PLAYER else PLAYER
    if turn == RIVAL:
        ai_timer = 0.6
        msg = "Your oldest X vanished! Rival thinking..." if removed >= 0 else "Rival is choosing a square..."
    else:
        msg = "Rival's oldest O vanished! Your X." if removed >= 0 else "Your X - watch the pale mark!"
    msg_t = 2.4
    _update_hud()
    return true

func _finish_round() -> void:
    round_timer = -1.0
    if wins_player >= 3:
        state = "over"
        _sfx("win")
        _burst(Vector2(W * 0.5, _board_y() + 280.0), Color(0.36, 0.84, 0.92), 38)
        if ctx != null:
            ctx.add_score(500)
            ctx.end_game(true, "MATCH WON %d-%d - TWIST MASTER!" % [wins_player, wins_rival])
        _update_hud()
        return
    if wins_rival >= 3:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "MATCH LOST %d-%d TO THE RIVAL" % [wins_player, wins_rival])
        _update_hud()
        return
    round_num += 1
    starter = RIVAL if starter == PLAYER else PLAYER
    _start_round()
    msg = "Round %d: rival places first." % round_num if starter == RIVAL else "Round %d: your X first!" % round_num
    msg_t = 3.0
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "play" and round_timer > 0.0:
        round_timer -= delta
        if round_timer <= 0.0:
            _finish_round()
    elif state == "play" and ai_timer > 0.0:
        ai_timer -= delta
        if ai_timer <= 0.0:
            ai_timer = -1.0
            var cell: int = ai_choose(board, player_order, rival_order)
            if cell >= 0:
                _place(cell, RIVAL)
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 520.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.95:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play" or turn != PLAYER or round_timer > 0.0:
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        var col: int = int(floor((p.x - BOARD_X) / CELL))
        var row: int = int(floor((p.y - _board_y()) / CELL))
        if col >= 0 and col < 3 and row >= 0 and row < 3:
            _place(row * 3 + col, PLAYER)

func smoke_exercise() -> Dictionary:
    var b: Array = _empty_board()
    var order: Array = []
    for cell in [0, 1, 3]:
        var r: Dictionary = place_mark(b, order, cell, PLAYER)
        b = r["board"]
        order = r["order"]
    var fourth: Dictionary = place_mark(b, order, 4, PLAYER)
    var b2: Array = fourth["board"]
    var order2: Array = fourth["order"]
    var removal_ok: bool = int(fourth["removed"]) == 0 and int(b2[0]) == EMPTY and order2 == [1, 3, 4]
    var win_board: Array = [PLAYER, PLAYER, PLAYER, EMPTY, RIVAL, EMPTY, RIVAL, EMPTY, EMPTY]
    var win_ok: bool = winning_line(win_board, PLAYER).size() == 3 and winning_line(win_board, RIVAL).is_empty()
    var block_board: Array = [PLAYER, PLAYER, EMPTY, EMPTY, RIVAL, EMPTY, EMPTY, EMPTY, EMPTY]
    var block_cell: int = ai_choose(block_board, [0, 1], [4])
    var vanish_win: Dictionary = place_mark([PLAYER, PLAYER, EMPTY, RIVAL, EMPTY, EMPTY, PLAYER, EMPTY, RIVAL], [0, 1, 6], 2, PLAYER)
    var vanish_line: Array = vanish_win["line"]
    var vanish_ok: bool = int(vanish_win["removed"]) == 0 and vanish_line.is_empty()
    return {"ok": removal_ok and win_ok and block_cell == 2 and vanish_ok, "removal": removal_ok, "win": win_ok, "ai_blocks": block_cell, "vanish_breaks_line": vanish_ok}

func _draw_mark(center: Vector2, player: int, alpha: float, scale_v: float) -> void:
    var r: float = 56.0 * scale_v
    if player == PLAYER:
        var c: Color = Color(0.36, 0.84, 0.92, alpha)
        draw_line(center + Vector2(-r, -r), center + Vector2(r, r), Color(0, 0, 0, 0.30 * alpha), 26.0)
        draw_line(center + Vector2(-r, -r), center + Vector2(r, r), c, 22.0)
        draw_line(center + Vector2(r, -r), center + Vector2(-r, r), c, 22.0)
        circ(center, 13.0, Color(1, 1, 1, 0.75 * alpha))
    else:
        var c2: Color = Color(0.98, 0.56, 0.42, alpha)
        ring(center + Vector2(0.0, 5.0), r, Color(0, 0, 0, 0.30 * alpha), 22.0)
        ring(center, r, c2, 22.0)
        circ(center + Vector2(-r * 0.4, -r * 0.45), 9.0, Color(1, 1, 1, 0.65 * alpha))

func _draw_score_cards() -> void:
    var y: float = top_pad + 88.0
    var mine_card: Rect2 = Rect2(40.0, y, 300.0, 84.0)
    var their_card: Rect2 = Rect2(380.0, y, 300.0, 84.0)
    rr(Rect2(mine_card.position.x, y + 6.0, 300.0, 84.0), Color(0, 0, 0, 0.32), 20)
    rr(mine_card, Color(0.12, 0.36, 0.46, 0.97), 20)
    rr_outline(mine_card, Color(0.98, 0.84, 0.42) if turn == PLAYER and state == "play" else Color(1, 1, 1, 0.45), 20, 5 if turn == PLAYER else 3)
    _draw_mark(Vector2(92.0, y + 42.0), PLAYER, 1.0, 0.42)
    txt("YOU", 168.0, y + 38.0, 28, Color.WHITE, 120.0)
    for k in range(3):
        circ(Vector2(138.0 + float(k) * 44.0, y + 64.0), 12.0, Color(0.98, 0.84, 0.42) if k < wins_player else Color(1, 1, 1, 0.25))
    txt("R%d" % round_num, 292.0, y + 58.0, 38, Color.WHITE, 90.0)
    rr(Rect2(their_card.position.x, y + 6.0, 300.0, 84.0), Color(0, 0, 0, 0.32), 20)
    rr(their_card, Color(0.48, 0.24, 0.20, 0.97), 20)
    rr_outline(their_card, Color(0.98, 0.84, 0.42) if turn == RIVAL and state == "play" else Color(1, 1, 1, 0.45), 20, 5 if turn == RIVAL else 3)
    _draw_mark(Vector2(432.0, y + 42.0), RIVAL, 1.0, 0.42)
    txt("RIVAL", 522.0, y + 38.0, 28, Color.WHITE, 130.0)
    for k in range(3):
        circ(Vector2(478.0 + float(k) * 44.0, y + 64.0), 12.0, Color(0.98, 0.84, 0.42) if k < wins_rival else Color(1, 1, 1, 0.25))
    txt("%d-%d" % [wins_player, wins_rival], 630.0, y + 58.0, 38, Color.WHITE, 100.0)

func _draw_board() -> void:
    var by: float = _board_y()
    var frame: Rect2 = Rect2(BOARD_X - 20.0, by - 20.0, CELL * 3.0 + 40.0, CELL * 3.0 + 40.0)
    rr(Rect2(frame.position.x, frame.position.y + 9.0, frame.size.x, frame.size.y), Color(0, 0, 0, 0.40), 28)
    rr(frame, Color(0.16, 0.20, 0.46), 28)
    rr_outline(frame, Color(0.62, 0.72, 1.0), 28, 4)
    var oldest_p: int = int(player_order[0]) if player_order.size() >= 3 else -1
    var oldest_r: int = int(rival_order[0]) if rival_order.size() >= 3 else -1
    for idx in range(9):
        var row: int = int(idx / 3)
        var col: int = idx % 3
        var cell_r: Rect2 = Rect2(BOARD_X + float(col) * CELL + 8.0, by + float(row) * CELL + 8.0, CELL - 16.0, CELL - 16.0)
        rr(cell_r, Color(0.92, 0.93, 0.98) if (row + col) % 2 == 0 else Color(0.80, 0.84, 0.96), 20)
        var center: Vector2 = _cell_center(idx)
        var value: int = int(board[idx])
        if value != EMPTY:
            var is_oldest: bool = idx == oldest_p or idx == oldest_r
            var alpha: float = 0.38 + sin(time * 6.0) * 0.22 if is_oldest else 1.0
            var pop: float = 1.0
            if idx == last_cell:
                pop = 1.0 + sin(time * 7.0) * 0.04
            _draw_mark(center, value, alpha, pop)
            if is_oldest:
                ring(center, 78.0, Color(0.98, 0.84, 0.42, 0.45 + sin(time * 6.0) * 0.30), 5.0)
                txt("NEXT OUT", center.x, center.y + 84.0, 19, Color(0.55, 0.38, 0.08), 150.0)
        elif turn == PLAYER and state == "play" and round_timer <= 0.0:
            circ(center, 9.0, Color(0.36, 0.44, 0.78, 0.35 + sin(time * 4.0 + float(idx)) * 0.15))
    if win_line.size() == 3:
        var p1: Vector2 = _cell_center(int(win_line[0]))
        var p2: Vector2 = _cell_center(int(win_line[2]))
        draw_line(p1, p2, Color(1, 1, 1, 0.88), 12.0)
        for idx_v in win_line:
            var pulse: float = 0.65 + sin(time * 9.0) * 0.35
            ring(_cell_center(int(idx_v)), 82.0, Color(1, 1, 1, pulse), 7.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.30, 0.34, 0.68), Color(0.16, 0.18, 0.42))
    for k in range(7):
        var lx: float = 40.0 + float(k) * 108.0
        var sway: float = sin(time * 2.0 + float(k) * 1.5) * 6.0
        circ(Vector2(lx + sway, top_pad - 34.0), 12.0, Color(0.98, 0.88, 0.50, 0.75))
        circ(Vector2(lx + sway, top_pad - 34.0), 22.0, Color(0.98, 0.88, 0.50, 0.20))
    txt("THREE MARKS EACH - OLDEST VANISHES", W * 0.5, top_pad + 50.0, 36, Color.WHITE, W - 50.0)
    _draw_score_cards()
    txt("Pale pulsing mark is next to vanish!", W * 0.5, top_pad + 238.0, 28, Color(0.99, 0.90, 0.60), W - 80.0)
    _draw_board()
    var banner_y: float = _board_y() + CELL * 3.0 + 84.0
    if state == "play" and round_timer > 0.0:
        txt("ROUND OVER", W * 0.5, banner_y, 42, Color(0.99, 0.90, 0.60), W - 80.0)
    elif state == "play" and turn == PLAYER:
        _draw_mark(Vector2(W * 0.5 - 190.0, banner_y - 14.0), PLAYER, 1.0, 0.42)
        txt("YOUR X - TAP A SQUARE", W * 0.5 + 30.0, banner_y, 34, Color.WHITE, 470.0)
    elif state == "play":
        _draw_mark(Vector2(W * 0.5 - 190.0, banner_y - 14.0), RIVAL, 1.0, 0.42)
        txt("RIVAL IS PLACING...", W * 0.5 + 30.0, banner_y, 34, Color.WHITE, 470.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.10, 0.12, 0.34, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Three in a row takes the round. First to 3!"
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 100.0)

extends "res://scripts/game_base.gd"
## Four in a Row Falls — portrait Connect Four, best of three
## rounds. Tap a column and your red disc tumbles down to the
## lowest free slot. Connect four discs horizontally,
## vertically or diagonally to take the round; first to win
## 2 rounds takes the match. The rival plays yellow: it takes
## a winning drop when it sees one, blocks your four when it
## must, and otherwise favours the centre columns. A full
## board with no four is a drawn round and is replayed.
## Squares are indexed row-major from the top: idx = row * 7 + col.

const COLS: int = 7
const ROWS: int = 6
const CELL: float = 92.0
const BOARD_X: float = 38.0
const EMPTY: int = 0
const PLAYER: int = 1
const RIVAL: int = 2
const COL_WEIGHTS: Array = [1, 2, 4, 6, 4, 2, 1]

var board: Array = []
var turn: int = PLAYER
var round_num: int = 1
var wins_player: int = 0
var wins_rival: int = 0
var starter: int = PLAYER
var win_line: Array = []
var ai_timer: float = -1.0
var round_timer: float = -1.0
var anim_active: bool = false
var anim_col: int = 0
var anim_row: int = 0
var anim_player: int = PLAYER
var anim_y: float = 0.0
var anim_vy: float = 0.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Four in a Row Falls", "tagline": "Drop discs, connect four, win the match!", "howto": ["Tap a column to drop your red disc.", "Connect 4 across, down or diagonally.", "The rival blocks your fours - set traps!", "Best of 3 rounds: first to 2 round wins."], "bg": Color(0.16, 0.30, 0.58), "accent": Color(0.92, 0.36, 0.32), "accent2": Color(0.98, 0.82, 0.35)}

func start_game() -> void:
    round_num = 1
    wins_player = 0
    wins_rival = 0
    starter = PLAYER
    particles = []
    state = "play"
    _start_round()
    msg = "Round 1: tap a column to drop your disc!"
    msg_t = 3.6
    _update_hud()

func _empty_board() -> Array:
    var b: Array = []
    for i in range(COLS * ROWS):
        b.append(EMPTY)
    return b

func _start_round() -> void:
    board = _empty_board()
    win_line = []
    anim_active = false
    round_timer = -1.0
    turn = starter
    ai_timer = 0.7 if turn == RIVAL else -1.0
    _update_hud()

func _board_y() -> float:
    return top_pad + 262.0

func _cell_center(row: int, col: int) -> Vector2:
    return Vector2(BOARD_X + float(col) * CELL + CELL * 0.5, _board_y() + float(row) * CELL + CELL * 0.5)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("ROUND %d   YOU %d - %d RIVAL   FIRST TO 2" % [round_num, wins_player, wins_rival])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-190.0, 190.0), rng.randf_range(-340.0, -70.0)), "t": 0.0, "col": col})

func landing_row(b: Array, col: int) -> int:
    if col < 0 or col >= COLS:
        return -1
    for row in range(ROWS - 1, -1, -1):
        if int(b[row * COLS + col]) == EMPTY:
            return row
    return -1

func drop_on_board(b: Array, col: int, player: int) -> int:
    var row: int = landing_row(b, col)
    if row < 0:
        return -1
    b[row * COLS + col] = player
    return row

func winning_line(b: Array, player: int) -> Array:
    var dirs: Array = [[0, 1], [1, 0], [1, 1], [1, -1]]
    for row in range(ROWS):
        for col in range(COLS):
            if int(b[row * COLS + col]) != player:
                continue
            for d in dirs:
                var dd: Array = d
                var cells: Array = [row * COLS + col]
                for step in range(1, 4):
                    var r2: int = row + int(dd[0]) * step
                    var c2: int = col + int(dd[1]) * step
                    if r2 < 0 or r2 >= ROWS or c2 < 0 or c2 >= COLS:
                        cells = []
                        break
                    if int(b[r2 * COLS + c2]) != player:
                        cells = []
                        break
                    cells.append(r2 * COLS + c2)
                if cells.size() == 4:
                    return cells
    return []

func _board_full(b: Array) -> bool:
    for v in b:
        if int(v) == EMPTY:
            return false
    return true

func ai_choose(b: Array) -> int:
    for col in range(COLS):
        var row: int = landing_row(b, col)
        if row >= 0:
            var test: Array = b.duplicate()
            test[row * COLS + col] = RIVAL
            if winning_line(test, RIVAL).size() == 4:
                return col
    for col in range(COLS):
        var row: int = landing_row(b, col)
        if row >= 0:
            var test: Array = b.duplicate()
            test[row * COLS + col] = PLAYER
            if winning_line(test, PLAYER).size() == 4:
                return col
    var total_weight: int = 0
    for col in range(COLS):
        if landing_row(b, col) >= 0:
            total_weight += int(COL_WEIGHTS[col])
    if total_weight <= 0:
        return -1
    var roll: int = rng.randi_range(1, total_weight)
    for col in range(COLS):
        if landing_row(b, col) >= 0:
            roll -= int(COL_WEIGHTS[col])
            if roll <= 0:
                return col
    return 3

func drop_disc(col: int, player: int) -> bool:
    if state != "play" or anim_active or round_timer > 0.0:
        return false
    var row: int = landing_row(board, col)
    if row < 0:
        if player == PLAYER:
            msg = "That column is full - pick another!"
            msg_t = 2.0
            _sfx("bad", 0.75)
        return false
    anim_active = true
    anim_col = col
    anim_row = row
    anim_player = player
    anim_y = _board_y() - 58.0
    anim_vy = 0.0
    _sfx("click", 1.1)
    return true

func player_drop(col: int) -> bool:
    if state != "play" or turn != PLAYER:
        return false
    return drop_disc(col, PLAYER)

func _land_disc() -> void:
    anim_active = false
    board[anim_row * COLS + anim_col] = anim_player
    var center: Vector2 = _cell_center(anim_row, anim_col)
    var col: Color = Color(0.92, 0.36, 0.32) if anim_player == PLAYER else Color(0.98, 0.82, 0.35)
    _burst(center + Vector2(0.0, 30.0), col, 10)
    _sfx("pop", 0.95)
    var line: Array = winning_line(board, anim_player)
    if line.size() == 4:
        win_line = line
        if anim_player == PLAYER:
            wins_player += 1
            _sfx("coin", 1.2)
            if ctx != null:
                ctx.add_score(300)
            msg = "Four in a row! You take round %d." % round_num
        else:
            wins_rival += 1
            _sfx("bad", 0.85)
            msg = "Rival connects four and takes the round."
        msg_t = 2.4
        round_timer = 1.9
        _update_hud()
        return
    if _board_full(board):
        msg = "Board full, no four - round drawn, replay it!"
        msg_t = 2.4
        _sfx("click", 0.85)
        round_timer = 1.9
        _update_hud()
        return
    turn = RIVAL if anim_player == PLAYER else PLAYER
    if turn == RIVAL:
        ai_timer = 0.55
        msg = "Rival is choosing a column..."
    else:
        msg = "Your drop! Connect four reds."
    msg_t = 2.0
    _update_hud()

func _finish_round() -> void:
    round_timer = -1.0
    if wins_player >= 2:
        state = "over"
        _sfx("win")
        _burst(Vector2(W * 0.5, _board_y() + 220.0), Color(0.94, 0.42, 0.38), 36)
        if ctx != null:
            ctx.add_score(500)
            ctx.end_game(true, "MATCH WON %d-%d - FOUR IN A ROW!" % [wins_player, wins_rival])
        _update_hud()
        return
    if wins_rival >= 2:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "MATCH LOST %d-%d TO THE RIVAL" % [wins_player, wins_rival])
        _update_hud()
        return
    if wins_player + wins_rival >= round_num:
        round_num += 1
    starter = RIVAL if starter == PLAYER else PLAYER
    _start_round()
    if starter == RIVAL:
        msg = "Round %d: rival drops first this time." % round_num
    else:
        msg = "Round %d: your drop first!" % round_num
    msg_t = 3.0
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if anim_active:
        anim_vy += 2800.0 * delta
        anim_y += anim_vy * delta
        var target_y: float = _cell_center(anim_row, anim_col).y
        if anim_y >= target_y:
            anim_y = target_y
            _land_disc()
    elif state == "play" and round_timer > 0.0:
        round_timer -= delta
        if round_timer <= 0.0:
            _finish_round()
    elif state == "play" and ai_timer > 0.0:
        ai_timer -= delta
        if ai_timer <= 0.0:
            ai_timer = -1.0
            var col: int = ai_choose(board)
            if col >= 0:
                drop_disc(col, RIVAL)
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
    if state != "play" or turn != PLAYER or anim_active:
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        if p.y < _board_y() - 110.0 or p.y > _board_y() + CELL * float(ROWS) + 30.0:
            return
        var col: int = int(floor((p.x - BOARD_X) / CELL))
        if col >= 0 and col < COLS:
            player_drop(col)

func smoke_exercise() -> Dictionary:
    var test_board: Array = _empty_board()
    for i in range(4):
        drop_on_board(test_board, 3, PLAYER)
    var line: Array = winning_line(test_board, PLAYER)
    var full_board: Array = _empty_board()
    for i in range(ROWS):
        drop_on_board(full_board, 0, PLAYER if i % 2 == 0 else RIVAL)
    var rejected: int = drop_on_board(full_board, 0, PLAYER)
    var block_board: Array = _empty_board()
    for i in range(3):
        drop_on_board(block_board, 2, PLAYER)
    var block_col: int = ai_choose(block_board)
    return {"ok": line.size() == 4 and rejected == -1 and block_col == 2, "line": line.size(), "full_rejected": rejected == -1, "ai_blocks": block_col}

func _draw_disc(center: Vector2, player: int, radius: float) -> void:
    circ(center + Vector2(0.0, 5.0), radius, Color(0, 0, 0, 0.35))
    var body: Color = Color(0.90, 0.32, 0.30) if player == PLAYER else Color(0.98, 0.80, 0.30)
    circ(center, radius, body)
    var rim: Color = Color(0.58, 0.16, 0.15) if player == PLAYER else Color(0.78, 0.58, 0.14)
    ring(center, radius, rim, 4.5)
    ring(center, radius * 0.68, Color(1, 1, 1, 0.40), 3.5)
    circ(center + Vector2(-radius * 0.34, -radius * 0.38), radius * 0.20, Color(1, 1, 1, 0.65))
    star(center, radius * 0.30, Color(1, 1, 1, 0.50))

func _draw_score_cards() -> void:
    var y: float = top_pad + 88.0
    var mine_card: Rect2 = Rect2(40.0, y, 300.0, 84.0)
    var their_card: Rect2 = Rect2(380.0, y, 300.0, 84.0)
    rr(Rect2(mine_card.position.x, y + 6.0, 300.0, 84.0), Color(0, 0, 0, 0.32), 20)
    rr(mine_card, Color(0.42, 0.18, 0.18, 0.97), 20)
    rr_outline(mine_card, Color(0.98, 0.82, 0.42) if turn == PLAYER and state == "play" else Color(1, 1, 1, 0.45), 20, 5 if turn == PLAYER else 3)
    _draw_disc(Vector2(92.0, y + 42.0), PLAYER, 26.0)
    txt("YOU", 168.0, y + 38.0, 28, Color.WHITE, 120.0)
    for k in range(2):
        circ(Vector2(150.0 + float(k) * 52.0, y + 64.0), 13.0, Color(0.98, 0.82, 0.42) if k < wins_player else Color(1, 1, 1, 0.25))
    txt("R%d" % round_num, 292.0, y + 58.0, 40, Color.WHITE, 90.0)
    rr(Rect2(their_card.position.x, y + 6.0, 300.0, 84.0), Color(0, 0, 0, 0.32), 20)
    rr(their_card, Color(0.48, 0.40, 0.14, 0.97), 20)
    rr_outline(their_card, Color(0.98, 0.82, 0.42) if turn == RIVAL and state == "play" else Color(1, 1, 1, 0.45), 20, 5 if turn == RIVAL else 3)
    _draw_disc(Vector2(432.0, y + 42.0), RIVAL, 26.0)
    txt("RIVAL", 522.0, y + 38.0, 28, Color.WHITE, 130.0)
    for k in range(2):
        circ(Vector2(490.0 + float(k) * 52.0, y + 64.0), 13.0, Color(0.98, 0.82, 0.42) if k < wins_rival else Color(1, 1, 1, 0.25))
    txt("%d-%d" % [wins_player, wins_rival], 630.0, y + 58.0, 40, Color.WHITE, 100.0)

func _draw_board() -> void:
    var by: float = _board_y()
    for col in range(COLS):
        var cx: float = BOARD_X + float(col) * CELL + CELL * 0.5
        var full: bool = landing_row(board, col) < 0
        var bob: float = sin(time * 5.0 + float(col) * 0.9) * 4.0
        var acol: Color = Color(1, 1, 1, 0.28) if full else Color(0.98, 0.88, 0.50, 0.95)
        if turn == RIVAL or state != "play":
            acol = Color(1, 1, 1, 0.35)
        var tri: PackedVector2Array = PackedVector2Array([Vector2(cx - 20.0, by - 62.0 + bob), Vector2(cx + 20.0, by - 62.0 + bob), Vector2(cx, by - 30.0 + bob)])
        draw_colored_polygon(tri, acol)
    var frame: Rect2 = Rect2(BOARD_X - 18.0, by - 18.0, CELL * float(COLS) + 36.0, CELL * float(ROWS) + 36.0)
    rr(Rect2(frame.position.x, frame.position.y + 9.0, frame.size.x, frame.size.y), Color(0, 0, 0, 0.40), 26)
    rr(frame, Color(0.14, 0.34, 0.78), 26)
    rr_outline(frame, Color(0.62, 0.82, 1.0), 26, 4)
    for row in range(ROWS):
        for col in range(COLS):
            var center: Vector2 = _cell_center(row, col)
            circ(center + Vector2(0.0, 4.0), 39.0, Color(0.08, 0.20, 0.48))
            circ(center, 38.0, Color(0.10, 0.16, 0.34))
            var value: int = int(board[row * COLS + col])
            if value != EMPTY:
                _draw_disc(center, value, 37.0)
    if anim_active:
        var ax: float = BOARD_X + float(anim_col) * CELL + CELL * 0.5
        _draw_disc(Vector2(ax, anim_y), anim_player, 38.0)
    if win_line.size() == 4:
        var first: int = int(win_line[0])
        var last: int = int(win_line[3])
        var p1: Vector2 = _cell_center(int(first / COLS), first % COLS)
        var p2: Vector2 = _cell_center(int(last / COLS), last % COLS)
        draw_line(p1, p2, Color(1, 1, 1, 0.85), 10.0)
        for idx in win_line:
            var cell: int = int(idx)
            var center: Vector2 = _cell_center(int(cell / COLS), cell % COLS)
            var pulse: float = 0.65 + sin(time * 9.0) * 0.35
            ring(center, 41.0, Color(1, 1, 1, pulse), 7.0)
    rr(Rect2(BOARD_X - 30.0, by + CELL * float(ROWS) + 18.0, CELL * float(COLS) + 60.0, 26.0), Color(0.10, 0.24, 0.56), 12)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.28, 0.46, 0.82), Color(0.14, 0.26, 0.52))
    for k in range(7):
        var lx: float = 40.0 + float(k) * 108.0
        var sway: float = sin(time * 2.0 + float(k) * 1.5) * 6.0
        circ(Vector2(lx + sway, top_pad - 34.0), 12.0, Color(0.98, 0.88, 0.50, 0.75))
        circ(Vector2(lx + sway, top_pad - 34.0), 22.0, Color(0.98, 0.88, 0.50, 0.20))
    txt("CONNECT FOUR REDS", W * 0.5, top_pad + 50.0, 40, Color.WHITE, W - 60.0)
    _draw_score_cards()
    _draw_board()
    var banner_y: float = _board_y() + CELL * float(ROWS) + 96.0
    if state == "play" and round_timer > 0.0:
        txt("ROUND OVER", W * 0.5, banner_y, 42, Color(0.99, 0.90, 0.60), W - 80.0)
    elif state == "play" and turn == PLAYER:
        _draw_disc(Vector2(W * 0.5 - 170.0, banner_y - 14.0), PLAYER, 24.0)
        txt("YOUR DROP - TAP A COLUMN", W * 0.5 + 30.0, banner_y, 34, Color.WHITE, 480.0)
    elif state == "play":
        _draw_disc(Vector2(W * 0.5 - 170.0, banner_y - 14.0), RIVAL, 24.0)
        txt("RIVAL IS DROPPING...", W * 0.5 + 30.0, banner_y, 34, Color.WHITE, 480.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.08, 0.16, 0.36, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Four in a line takes the round. First to 2!"
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 100.0)

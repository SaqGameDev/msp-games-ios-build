extends "res://scripts/game_base.gd"
## Chess Mate Puzzles — landscape. Six crafted positions, White
## to move and mate: four mate-in-1 and two mate-in-2. Tap a
## white piece to see its legal destinations, then tap a square.
## Real move generation and check detection run underneath: a
## move only counts when the black king is truly checkmated.
## In mate-in-2 puzzles the key move must leave Black with no
## reply that avoids mate next move; Black then plays the
## scripted reply and you deliver mate. A legal move that is
## not the solution is a strike and resets the puzzle.
## 3 strikes loses; solve all 6 to win.
##
## Positions verified by brute force (python move generator)
## before writing: every mate-in-1 mates, both mate-in-2 keys
## are unique and every black reply allows a mating move.
## Squares are indexed row-major from a8: idx = row * 8 + col.

const SQ: float = 62.0
const BX: float = 64.0
const MAX_STRIKES: int = 3
const FILES: String = "abcdefgh"
# name, mate_in, pieces [square, letter], key_from, key_to, reply_from, reply_to, hint
const PUZZLES: Array = [
["BACK RANK", 1, [[6, "k"], [13, "p"], [14, "p"], [15, "p"], [56, "R"], [60, "K"]], 56, 0, -1, -1, "Rook to the back rank: a8."],
["QUEEN CORNER", 1, [[7, "k"], [15, "p"], [21, "K"], [28, "Q"]], 28, 4, -1, -1, "Queen to e8. No flight square!"],
["KNIGHT NET", 1, [[0, "k"], [8, "p"], [9, "p"], [16, "N"], [25, "N"], [60, "K"]], 25, 10, -1, -1, "Knight from b5 to c7 seals it."],
["THE DECOY", 2, [[6, "k"], [13, "p"], [14, "p"], [15, "p"], [4, "r"], [51, "Q"], [59, "R"], [63, "R"], [20, "N"], [34, "B"], [22, "B"], [57, "K"]], 51, 3, 4, 3, "Offer the queen on d8. Rook takes..."],
["SMOTHERED", 2, [[7, "k"], [5, "r"], [14, "p"], [15, "p"], [20, "Q"], [23, "N"], [62, "K"]], 20, 6, 5, 6, "Queen to g8, then the knight mates."],
["ANASTASIA", 1, [[15, "k"], [14, "p"], [12, "N"], [24, "R"], [62, "K"]], 24, 31, -1, -1, "Rook to h5. Knight covers g6, g8."]]

var board: Array = []
var puzzle_idx: int = 0
var solved: int = 0
var strikes: int = 0
var stage: int = 0
var selected: int = -1
var dests: Array = []
var last_from: int = -1
var last_to: int = -1
var hint_shown: bool = false
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Chess Mate Puzzles", "tagline": "White to move and mate!", "howto": ["Tap a white piece, then tap its destination.", "Dots show legal moves. Rings show captures.", "Mate in 1, or find the key in mate in 2.", "Wrong move is a strike. Solve all 6 puzzles!"], "bg": Color(0.22, 0.30, 0.24), "accent": Color(0.98, 0.82, 0.42), "accent2": Color(0.55, 0.78, 0.52)}

func start_game() -> void:
    solved = 0
    strikes = 0
    state = "play"
    particles = []
    _load_puzzle(0)
    msg = "Puzzle 1: White to move and mate in 1!"
    msg_t = 3.6
    _update_hud()

func _puzzle() -> Array:
    var def: Array = PUZZLES[puzzle_idx]
    return def

func _mate_in() -> int:
    return int(_puzzle()[1])

func _load_puzzle(idx: int) -> void:
    puzzle_idx = idx
    stage = 0
    selected = -1
    dests = []
    last_from = -1
    last_to = -1
    hint_shown = false
    board = []
    for i in range(64):
        board.append("")
    var pieces: Array = _puzzle()[2]
    for entry in pieces:
        var e: Array = entry
        board[int(e[0])] = str(e[1])

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("PUZZLE %d/6   SOLVED %d   STRIKES %d/%d" % [puzzle_idx + 1, solved, strikes, MAX_STRIKES])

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

func _sq_name(sq: int) -> String:
    return FILES[sq % 8] + str(8 - int(sq / 8))

func _is_white(p: String) -> bool:
    return p != "" and p == p.to_upper()

func _is_black(p: String) -> bool:
    return p != "" and p == p.to_lower()

func _inside(row: int, col: int) -> bool:
    return row >= 0 and row < 8 and col >= 0 and col < 8

func _pseudo_moves(b: Array, sq: int) -> Array:
    var out: Array = []
    var p: String = str(b[sq])
    if p == "":
        return out
    var white: bool = _is_white(p)
    var row: int = int(sq / 8)
    var col: int = sq % 8
    var kind: String = p.to_upper()
    if kind == "P":
        var dir: int = -1 if white else 1
        var start_row: int = 6 if white else 1
        if _inside(row + dir, col) and str(b[(row + dir) * 8 + col]) == "":
            out.append((row + dir) * 8 + col)
            if row == start_row and str(b[(row + dir * 2) * 8 + col]) == "":
                out.append((row + dir * 2) * 8 + col)
        for dc in [-1, 1]:
            var r2: int = row + dir
            var c2: int = col + int(dc)
            if _inside(r2, c2):
                var t: String = str(b[r2 * 8 + c2])
                if t != "" and _is_white(t) != white:
                    out.append(r2 * 8 + c2)
        return out
    if kind == "N" or kind == "K":
        var jumps: Array = [[-2, -1], [-2, 1], [-1, -2], [-1, 2], [1, -2], [1, 2], [2, -1], [2, 1]]
        if kind == "K":
            jumps = [[-1, -1], [-1, 0], [-1, 1], [0, -1], [0, 1], [1, -1], [1, 0], [1, 1]]
        for jump in jumps:
            var j: Array = jump
            var r2: int = row + int(j[0])
            var c2: int = col + int(j[1])
            if _inside(r2, c2):
                var t: String = str(b[r2 * 8 + c2])
                if t == "" or _is_white(t) != white:
                    out.append(r2 * 8 + c2)
        return out
    var dirs: Array = []
    if kind == "R" or kind == "Q":
        dirs.append([-1, 0])
        dirs.append([1, 0])
        dirs.append([0, -1])
        dirs.append([0, 1])
    if kind == "B" or kind == "Q":
        dirs.append([-1, -1])
        dirs.append([-1, 1])
        dirs.append([1, -1])
        dirs.append([1, 1])
    for d in dirs:
        var dd: Array = d
        var r2: int = row + int(dd[0])
        var c2: int = col + int(dd[1])
        while _inside(r2, c2):
            var t: String = str(b[r2 * 8 + c2])
            if t == "":
                out.append(r2 * 8 + c2)
            else:
                if _is_white(t) != white:
                    out.append(r2 * 8 + c2)
                break
            r2 += int(dd[0])
            c2 += int(dd[1])
    return out

func _attacked(b: Array, target: int, by_white: bool) -> bool:
    for sq in range(64):
        var p: String = str(b[sq])
        if p == "" or _is_white(p) != by_white:
            continue
        if p.to_upper() == "P":
            var dir: int = -1 if by_white else 1
            var row: int = int(sq / 8)
            var col: int = sq % 8
            for dc in [-1, 1]:
                var c2: int = col + int(dc)
                if _inside(row + dir, c2) and (row + dir) * 8 + c2 == target:
                    return true
        elif _pseudo_moves(b, sq).has(target):
            return true
    return false

func _king_sq(b: Array, white: bool) -> int:
    var want: String = "K" if white else "k"
    for sq in range(64):
        if str(b[sq]) == want:
            return sq
    return -1

func _in_check(b: Array, white: bool) -> bool:
    var ksq: int = _king_sq(b, white)
    if ksq < 0:
        return false
    return _attacked(b, ksq, not white)

func _apply_move(b: Array, from_sq: int, to_sq: int) -> Array:
    var nb: Array = b.duplicate()
    var p: String = str(nb[from_sq])
    nb[from_sq] = ""
    if p == "P" and int(to_sq / 8) == 0:
        p = "Q"
    if p == "p" and int(to_sq / 8) == 7:
        p = "q"
    nb[to_sq] = p
    return nb

func _legal_moves(b: Array, white: bool) -> Array:
    var out: Array = []
    for sq in range(64):
        var p: String = str(b[sq])
        if p == "" or _is_white(p) != white:
            continue
        for to_sq in _pseudo_moves(b, sq):
            var nb: Array = _apply_move(b, sq, int(to_sq))
            if not _in_check(nb, white):
                out.append([sq, int(to_sq)])
    return out

func _legal_dests(b: Array, from_sq: int) -> Array:
    var out: Array = []
    for mv in _legal_moves(b, true):
        var m: Array = mv
        if int(m[0]) == from_sq:
            out.append(int(m[1]))
    return out

func _is_checkmate_black(b: Array) -> bool:
    return _in_check(b, false) and _legal_moves(b, false).size() == 0

func _has_mating_move(b: Array) -> bool:
    for mv in _legal_moves(b, true):
        var m: Array = mv
        if _is_checkmate_black(_apply_move(b, int(m[0]), int(m[1]))):
            return true
    return false

func _is_valid_key(b: Array) -> bool:
    var replies: Array = _legal_moves(b, false)
    if replies.size() == 0:
        return false
    for mv in replies:
        var m: Array = mv
        var after: Array = _apply_move(b, int(m[0]), int(m[1]))
        if not _has_mating_move(after):
            return false
    return true

func _strike(why: String) -> void:
    strikes += 1
    _sfx("bad", 0.9)
    selected = -1
    dests = []
    if strikes >= MAX_STRIKES:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "OUT OF STRIKES - %d PUZZLES SOLVED" % solved)
    else:
        msg = why + " Strike %d/%d - puzzle reset." % [strikes, MAX_STRIKES]
        msg_t = 3.2
        _load_puzzle(puzzle_idx)
    _update_hud()

func _solved_puzzle() -> void:
    solved += 1
    selected = -1
    dests = []
    var gained: int = 500 if _mate_in() == 2 else 300
    _sfx("coin", 1.2)
    var ksq: int = _king_sq(board, false)
    if ksq >= 0:
        _burst(_sq_center(ksq), Color(0.98, 0.82, 0.42), 26)
    if ctx != null:
        ctx.add_score(gained)
    if solved >= PUZZLES.size():
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.add_score(400)
            ctx.end_game(true, "CHECKMATE MASTER - ALL 6 SOLVED!")
        _update_hud()
        return
    var next_idx: int = puzzle_idx + 1
    _load_puzzle(next_idx)
    msg = "Checkmate! +%d. Puzzle %d: mate in %d." % [gained, puzzle_idx + 1, _mate_in()]
    msg_t = 3.4
    _update_hud()

func try_move(from_sq: int, to_sq: int) -> bool:
    if state != "play":
        return false
    if from_sq < 0 or from_sq >= 64 or to_sq < 0 or to_sq >= 64:
        return false
    if not _is_white(str(board[from_sq])):
        return false
    if not _legal_dests(board, from_sq).has(to_sq):
        return false
    var nb: Array = _apply_move(board, from_sq, to_sq)
    if _is_checkmate_black(nb):
        board = nb
        last_from = from_sq
        last_to = to_sq
        _solved_puzzle()
        return true
    if _mate_in() == 2 and stage == 0 and _is_valid_key(nb):
        board = nb
        stage = 1
        selected = -1
        dests = []
        var def: Array = _puzzle()
        var reply_from: int = int(def[4])
        var reply_to: int = int(def[5])
        var replies: Array = _legal_moves(board, false)
        var chosen: Array = []
        for mv in replies:
            var m: Array = mv
            if int(m[0]) == reply_from and int(m[1]) == reply_to:
                chosen = m
        if chosen.size() == 0 and replies.size() > 0:
            var first: Array = replies[0]
            chosen = first
        if chosen.size() == 2:
            board = _apply_move(board, int(chosen[0]), int(chosen[1]))
            last_from = int(chosen[0])
            last_to = int(chosen[1])
            msg = "Key move! Black replies %s-%s. Mate now!" % [_sq_name(int(chosen[0])), _sq_name(int(chosen[1]))]
        else:
            msg = "Key move! Now deliver checkmate."
        msg_t = 3.4
        _sfx("good", 1.1)
        _burst(_sq_center(to_sq), Color(0.55, 0.90, 0.58), 14)
        _update_hud()
        return true
    var why: String = "Not mate - the king escapes!"
    if _mate_in() == 2 and stage == 0:
        why = "That is not the key move."
    elif _mate_in() == 2 and stage == 1:
        why = "Not mate - finish it in one!"
    _strike(why)
    return false

func show_hint() -> bool:
    if state != "play":
        return false
    hint_shown = true
    msg = "Hint: " + str(_puzzle()[6])
    msg_t = 4.0
    _sfx("click", 1.1)
    return true

func reset_puzzle() -> bool:
    if state != "play":
        return false
    _load_puzzle(puzzle_idx)
    msg = "Puzzle reset. White to move, mate in %d." % _mate_in()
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
            reset_puzzle()
            return
        for sq in range(64):
            if _sq_rect(sq).has_point(p):
                if selected >= 0 and dests.has(sq):
                    try_move(selected, sq)
                    return
                if _is_white(str(board[sq])):
                    selected = sq
                    dests = _legal_dests(board, sq)
                    _sfx("click", 1.05)
                    return
                selected = -1
                dests = []
                return

func smoke_exercise() -> Dictionary:
    state = "play"
    solved = 0
    strikes = 0
    _load_puzzle(0)
    var test_board: Array = _apply_move(board, 56, 0)
    var mate: bool = _is_checkmate_black(test_board)
    var moved: bool = try_move(56, 0)
    return {"ok": mate and moved and solved == 1, "solved": solved, "puzzle": puzzle_idx + 1, "strikes": strikes}

func _draw_piece(sq: int) -> void:
    var p: String = str(board[sq])
    if p == "":
        return
    var center: Vector2 = _sq_center(sq)
    var white: bool = _is_white(p)
    var kind: String = p.to_upper()
    var radius: float = 21.0 if kind == "P" else 26.0
    circ(center + Vector2(0.0, 5.0), radius, Color(0, 0, 0, 0.35))
    var body: Color = Color(0.98, 0.96, 0.90) if white else Color(0.16, 0.15, 0.20)
    circ(center, radius, body)
    var rim: Color = Color(0.35, 0.28, 0.18) if white else Color(0.85, 0.82, 0.78)
    if kind == "K":
        rim = Color(0.98, 0.78, 0.30)
    ring(center, radius, rim, 4.0)
    circ(center + Vector2(-radius * 0.34, -radius * 0.38), radius * 0.24, Color(1, 1, 1, 0.55 if white else 0.28))
    var ink: Color = Color(0.18, 0.14, 0.10) if white else Color(0.97, 0.95, 0.90)
    var size: int = 34 if kind == "P" else 40
    txt(kind, center.x, center.y + float(size) * 0.36, size, ink, 56.0)
    if kind == "K":
        star(center + Vector2(0.0, -radius - 2.0), 9.0, Color(0.98, 0.78, 0.30))

func _draw_board() -> void:
    txt("WHITE TO MOVE - FIND THE MATE", BX + SQ * 4.0, top_pad + 26.0, 29, Color(0.95, 0.97, 0.90), 560.0)
    var frame: Rect2 = Rect2(BX - 16.0, _board_y() - 16.0, SQ * 8.0 + 32.0, SQ * 8.0 + 32.0)
    rr(Rect2(frame.position.x, frame.position.y + 8.0, frame.size.x, frame.size.y), Color(0, 0, 0, 0.38), 18)
    rr(frame, Color(0.36, 0.24, 0.16), 18)
    rr_outline(frame, Color(0.98, 0.82, 0.42), 18, 4)
    var ksq: int = _king_sq(board, false)
    var king_in_check: bool = _in_check(board, false)
    for sq in range(64):
        var rect: Rect2 = _sq_rect(sq)
        var row: int = int(sq / 8)
        var col: int = sq % 8
        var light: bool = (row + col) % 2 == 0
        var base: Color = Color(0.93, 0.86, 0.70) if light else Color(0.42, 0.60, 0.42)
        rr(rect, base, 3)
        if sq == last_from or sq == last_to:
            rr(rect, Color(0.98, 0.82, 0.35, 0.45), 3)
        if sq == ksq and king_in_check:
            var pulse: float = 0.45 + sin(time * 9.0) * 0.30
            rr(rect, Color(0.94, 0.30, 0.28, pulse), 3)
        if col == 0:
            var ink1: Color = Color(0.42, 0.60, 0.42) if light else Color(0.93, 0.86, 0.70)
            txt_left(str(8 - row), rect.position.x + 5.0, rect.position.y + 20.0, 19, ink1)
        if row == 7:
            var ink2: Color = Color(0.42, 0.60, 0.42) if light else Color(0.93, 0.86, 0.70)
            txt(FILES[col], rect.position.x + SQ - 13.0, rect.position.y + SQ - 6.0, 19, ink2, 24.0)
    for sq in range(64):
        _draw_piece(sq)
    if selected >= 0:
        rr_outline(_sq_rect(selected).grow(-2.0), Color(0.98, 0.82, 0.30), 8, 6)
        for to_sq in dests:
            var dest: int = int(to_sq)
            var center: Vector2 = _sq_center(dest)
            if str(board[dest]) != "":
                ring(center, 29.0, Color(0.94, 0.34, 0.30, 0.92), 6.0)
            else:
                circ(center, 11.0, Color(0.20, 0.42, 0.24, 0.72))
                circ(center, 5.0, Color(0.85, 0.98, 0.86, 0.9))

func _draw_panel() -> void:
    var panel: Rect2 = _panel_rect()
    rr(Rect2(panel.position.x, panel.position.y + 7.0, panel.size.x, panel.size.y), Color(0, 0, 0, 0.32), 22)
    rr(panel, Color(0.14, 0.24, 0.18, 0.97), 22)
    rr_outline(panel, Color(0.98, 0.82, 0.42), 22, 4)
    var cx: float = panel.get_center().x
    txt("PUZZLE %d OF 6" % (puzzle_idx + 1), cx, panel.position.y + 48.0, 30, Color(0.98, 0.82, 0.42), panel.size.x - 40.0)
    txt(str(_puzzle()[0]), cx, panel.position.y + 98.0, 44, Color.WHITE, panel.size.x - 36.0)
    var mate_text: String = "MATE IN %d" % _mate_in()
    if _mate_in() == 2 and stage == 1:
        mate_text = "KEY FOUND - MATE IN 1 NOW"
    txt(mate_text, cx, panel.position.y + 142.0, 32, Color(0.62, 0.94, 0.66), panel.size.x - 40.0)
    for k in range(6):
        var px: float = cx + (float(k) - 2.5) * 56.0
        var done: bool = k < solved
        circ(Vector2(px, panel.position.y + 186.0), 19.0, Color(0.42, 0.84, 0.48) if done else Color(1, 1, 1, 0.22))
        ring(Vector2(px, panel.position.y + 186.0), 19.0, Color.WHITE, 3.5)
        if done:
            star(Vector2(px, panel.position.y + 186.0), 11.0, Color(0.98, 0.88, 0.45))
        else:
            txt(str(k + 1), px, panel.position.y + 195.0, 24, Color.WHITE, 36.0)
    txt("STRIKES", cx - 150.0, panel.position.y + 246.0, 27, Color(0.95, 0.97, 0.90), 170.0)
    for k in range(MAX_STRIKES):
        var px2: float = cx + 30.0 + float(k) * 58.0
        var used: bool = k < strikes
        circ(Vector2(px2, panel.position.y + 236.0), 20.0, Color(0.92, 0.36, 0.34) if used else Color(1, 1, 1, 0.22))
        ring(Vector2(px2, panel.position.y + 236.0), 20.0, Color.WHITE, 3.5)
        if used:
            draw_line(Vector2(px2 - 9.0, panel.position.y + 227.0), Vector2(px2 + 9.0, panel.position.y + 245.0), Color.WHITE, 5.0)
            draw_line(Vector2(px2 + 9.0, panel.position.y + 227.0), Vector2(px2 - 9.0, panel.position.y + 245.0), Color.WHITE, 5.0)
    if hint_shown:
        rr(Rect2(panel.position.x + 36.0, panel.position.y + 272.0, panel.size.x - 72.0, 64.0), Color(0.98, 0.82, 0.42, 0.20), 14)
        txt(str(_puzzle()[6]), cx, panel.position.y + 314.0, 27, Color(0.99, 0.92, 0.72), panel.size.x - 90.0)
    else:
        txt("Tap a white piece to see its moves.", cx, panel.position.y + 306.0, 27, Color(0.88, 0.94, 0.88), panel.size.x - 70.0)
    var legend_y: float = panel.position.y + 380.0
    circ(Vector2(cx - 150.0, legend_y), 24.0, Color(0.98, 0.96, 0.90))
    ring(Vector2(cx - 150.0, legend_y), 24.0, Color(0.35, 0.28, 0.18), 4.0)
    txt("Q", cx - 150.0, legend_y + 14.0, 38, Color(0.18, 0.14, 0.10), 50.0)
    txt("you", cx - 96.0, legend_y + 11.0, 27, Color.WHITE, 80.0)
    circ(Vector2(cx + 40.0, legend_y), 24.0, Color(0.16, 0.15, 0.20))
    ring(Vector2(cx + 40.0, legend_y), 24.0, Color(0.98, 0.78, 0.30), 4.0)
    txt("K", cx + 40.0, legend_y + 14.0, 38, Color(0.97, 0.95, 0.90), 50.0)
    txt("mate him", cx + 130.0, legend_y + 11.0, 27, Color.WHITE, 150.0)
    var hint_btn: Rect2 = _hint_rect()
    rr(Rect2(hint_btn.position.x, hint_btn.position.y + 6.0, hint_btn.size.x, hint_btn.size.y), Color(0, 0, 0, 0.35), 20)
    rr(hint_btn, Color(0.88, 0.64, 0.24), 20)
    rr_outline(hint_btn, Color.WHITE, 20, 4)
    txt("HINT", hint_btn.get_center().x, hint_btn.get_center().y + 15.0, 40, Color.WHITE, 240.0)
    var reset_btn: Rect2 = _reset_rect()
    rr(Rect2(reset_btn.position.x, reset_btn.position.y + 6.0, reset_btn.size.x, reset_btn.size.y), Color(0, 0, 0, 0.35), 20)
    rr(reset_btn, Color(0.36, 0.48, 0.42), 20)
    rr_outline(reset_btn, Color.WHITE, 20, 4)
    txt("RESET", reset_btn.get_center().x, reset_btn.get_center().y + 15.0, 40, Color.WHITE, 240.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.34, 0.48, 0.38), Color(0.18, 0.28, 0.22))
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
    rr(pill, Color(0.12, 0.20, 0.15, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "White to move. Deliver checkmate!"
    txt(line, pill.get_center().x, H - 30.0, 24, Color.WHITE, pill.size.x - 36.0)

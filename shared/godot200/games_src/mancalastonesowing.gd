extends "res://scripts/game_base.gd"
## Mancala Stone Sowing — landscape Kalah against a greedy rival.
## Six pits per side, four stones each, stores at the ends. Tap
## one of your bottom pits to sow its stones counter-clockwise,
## skipping the rival store. Last stone in your store earns an
## extra turn; last stone in an empty pit on your side captures
## that stone plus every stone in the opposite pit. When one
## side empties, the remaining stones are swept to their store
## and the fuller store wins. Board layout: 0-5 your pits left
## to right, 6 your store, 7-12 rival pits right to left, 13
## the rival store, so the opposite of pit i is pit 12 - i.

const PLAYER: int = 1
const RIVAL: int = 2
const PIT_W: float = 112.0
const PIT_H: float = 132.0
const PIT_X0: float = 272.0
const PIT_STEP: float = 124.0
const TOP_Y: float = 218.0
const BOT_Y: float = 382.0
const STONE_OFFS: Array = [Vector2(-26, -30), Vector2(4, -36), Vector2(28, -22), Vector2(-34, -4), Vector2(-6, -8), Vector2(24, 2), Vector2(-24, 20), Vector2(6, 16), Vector2(30, 28), Vector2(-2, 34), Vector2(-36, 34), Vector2(38, -38)]

var board: Array = []
var turn: int = PLAYER
var state: String = "play"
var anim_active: bool = false
var anim_seq: Array = []
var anim_idx: int = 0
var anim_timer: float = 0.0
var anim_player: int = PLAYER
var anim_result: Dictionary = {}
var anim_from: int = -1
var last_pit: int = -1
var ai_timer: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Mancala Stone Sowing", "tagline": "Sow stones, capture pits, fill your store!", "howto": ["Tap a bottom pit to sow its stones.", "Last stone in your store: extra turn.", "Land in an empty pit to capture opposite.", "Empty a side to end - fuller store wins."], "bg": Color(0.36, 0.22, 0.12), "accent": Color(0.96, 0.62, 0.24), "accent2": Color(0.42, 0.78, 0.62)}

func start_game() -> void:
    board = _initial_board()
    turn = PLAYER
    state = "play"
    anim_active = false
    anim_seq = []
    anim_result = {}
    last_pit = -1
    ai_timer = -1.0
    particles = []
    msg = "Your move: tap one of your bottom pits!"
    msg_t = 3.6
    _update_hud()

func _initial_board() -> Array:
    return [4, 4, 4, 4, 4, 4, 0, 4, 4, 4, 4, 4, 4, 0]

func _own_store(player: int) -> int:
    return 6 if player == PLAYER else 13

func _side_sum(b: Array, player: int) -> int:
    var total: int = 0
    var lo: int = 0 if player == PLAYER else 7
    for i in range(lo, lo + 6):
        total += int(b[i])
    return total

func sow(b_in: Array, pit: int, player: int) -> Dictionary:
    var b: Array = b_in.duplicate()
    var seq: Array = []
    var stones: int = int(b[pit])
    if stones <= 0:
        return {"board": b, "seq": seq, "extra": false, "captured": 0, "last": pit, "over": false}
    b[pit] = 0
    var idx: int = pit
    var skip: int = 13 if player == PLAYER else 6
    while stones > 0:
        idx = (idx + 1) % 14
        if idx == skip:
            continue
        b[idx] = int(b[idx]) + 1
        seq.append(idx)
        stones -= 1
    var store: int = _own_store(player)
    var extra: bool = idx == store
    var captured: int = 0
    var lo: int = 0 if player == PLAYER else 7
    if idx >= lo and idx < lo + 6 and int(b[idx]) == 1:
        var opp: int = 12 - idx
        if int(b[opp]) > 0:
            captured = int(b[opp]) + 1
            b[store] = int(b[store]) + captured
            b[idx] = 0
            b[opp] = 0
    var over: bool = false
    if _side_sum(b, PLAYER) == 0 or _side_sum(b, RIVAL) == 0:
        over = true
        b[6] = int(b[6]) + _side_sum(b, PLAYER)
        b[13] = int(b[13]) + _side_sum(b, RIVAL)
        for i in range(14):
            if i != 6 and i != 13:
                b[i] = 0
    return {"board": b, "seq": seq, "extra": extra, "captured": captured, "last": idx, "over": over}

func ai_choose(b: Array) -> int:
    var best_pit: int = -1
    var best_score: float = -100000.0
    for pit in range(7, 13):
        if int(b[pit]) <= 0:
            continue
        var r: Dictionary = sow(b, pit, RIVAL)
        var rb: Array = r["board"]
        var gain: int = int(rb[13]) - int(b[13])
        var score: float = float(gain) * 6.0 + float(int(r["captured"])) * 9.0 + rng.randf_range(0.0, 2.5)
        if bool(r["extra"]):
            score += 120.0
        if bool(r["over"]) and int(rb[13]) > int(rb[6]):
            score += 400.0
        if score > best_score:
            best_score = score
            best_pit = pit
    return best_pit

func _pit_rect(idx: int) -> Rect2:
    if idx == 6:
        return Rect2(1052.0, TOP_Y, 118.0, PIT_H * 2.0 + 32.0)
    if idx == 13:
        return Rect2(110.0, TOP_Y, 118.0, PIT_H * 2.0 + 32.0)
    if idx < 6:
        return Rect2(PIT_X0 + float(idx) * PIT_STEP, BOT_Y, PIT_W, PIT_H)
    var col: int = 12 - idx
    return Rect2(PIT_X0 + float(col) * PIT_STEP, TOP_Y, PIT_W, PIT_H)

func _pit_center(idx: int) -> Vector2:
    var r: Rect2 = _pit_rect(idx)
    return r.position + r.size * 0.5

func _update_hud() -> void:
    if ctx != null and board.size() == 14:
        ctx.set_hud("YOUR STORE %d   -   RIVAL STORE %d   FIRST TO FILL MOST" % [int(board[6]), int(board[13])])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-300.0, -60.0)), "t": 0.0, "col": col})

func _begin_sow(pit: int, player: int) -> bool:
    if state != "play" or anim_active or int(board[pit]) <= 0:
        return false
    anim_result = sow(board, pit, player)
    anim_seq = anim_result["seq"]
    anim_idx = 0
    anim_timer = 0.05
    anim_player = player
    anim_from = pit
    anim_active = true
    board[pit] = 0
    _sfx("tap", 1.05)
    return true

func _finish_sow() -> void:
    anim_active = false
    board = anim_result["board"]
    last_pit = int(anim_result["last"])
    var captured: int = int(anim_result["captured"])
    if captured > 0:
        _burst(_pit_center(last_pit), Color(0.98, 0.82, 0.40), 18)
        _sfx("coin", 1.15)
        if anim_player == PLAYER and ctx != null:
            ctx.add_score(captured * 15)
    _update_hud()
    if bool(anim_result["over"]):
        _end_match()
        return
    if bool(anim_result["extra"]):
        turn = anim_player
        if anim_player == PLAYER:
            msg = "Last stone in your store - sow again!"
            _sfx("good", 1.1)
        else:
            msg = "Rival landed in its store and sows again..."
            ai_timer = 0.75
        msg_t = 2.6
        return
    turn = RIVAL if anim_player == PLAYER else PLAYER
    if turn == RIVAL:
        ai_timer = 0.7
        msg = "Capture! Rival is thinking..." if captured > 0 else "Rival is choosing a pit..."
    else:
        msg = "Rival captured your stones! Your move." if captured > 0 else "Your move: tap a bottom pit."
    msg_t = 2.4

func _end_match() -> void:
    state = "over"
    var mine: int = int(board[6])
    var theirs: int = int(board[13])
    _burst(_pit_center(6), Color(0.98, 0.82, 0.40), 34)
    if mine > theirs:
        _sfx("win")
        if ctx != null:
            ctx.add_score(300 + mine * 10)
            ctx.end_game(true, "STORE WON %d-%d - MASTER SOWER!" % [mine, theirs])
    elif theirs > mine:
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "STORE LOST %d-%d TO THE RIVAL" % [mine, theirs])
    else:
        _sfx("good")
        if ctx != null:
            ctx.add_score(150)
            ctx.end_game(true, "DEAD EVEN %d-%d - SHARED HONOURS!" % [mine, theirs])
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if anim_active:
        anim_timer -= delta
        if anim_timer <= 0.0:
            if anim_idx < anim_seq.size():
                var idx: int = int(anim_seq[anim_idx])
                board[idx] = int(board[idx]) + 1
                last_pit = idx
                _burst(_pit_center(idx), Color(0.98, 0.86, 0.55), 3)
                _sfx("pop", 0.9 + float(anim_idx) * 0.05)
                anim_idx += 1
                anim_timer = 0.22
            else:
                _finish_sow()
    elif state == "play" and ai_timer > 0.0:
        ai_timer -= delta
        if ai_timer <= 0.0:
            ai_timer = -1.0
            var pit: int = ai_choose(board)
            if pit >= 0:
                _begin_sow(pit, RIVAL)
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 520.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.9:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play" or turn != PLAYER or anim_active:
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        for pit in range(6):
            if _pit_rect(pit).has_point(p):
                if int(board[pit]) <= 0:
                    msg = "That pit is empty - pick one with stones."
                    msg_t = 2.0
                    _sfx("bad", 0.8)
                else:
                    _begin_sow(pit, PLAYER)
                return

func smoke_exercise() -> Dictionary:
    var start: Array = _initial_board()
    var extra_r: Dictionary = sow(start, 2, PLAYER)
    var extra_ok: bool = bool(extra_r["extra"]) and int(extra_r["last"]) == 6
    var cap_board: Array = [1, 0, 2, 0, 0, 0, 0, 2, 0, 0, 0, 5, 0, 0]
    var cap_r: Dictionary = sow(cap_board, 0, PLAYER)
    var cap_b: Array = cap_r["board"]
    var cap_ok: bool = int(cap_r["captured"]) == 6 and int(cap_b[6]) == 6 and int(cap_b[11]) == 0
    var skip_board: Array = [0, 0, 0, 0, 0, 0, 3, 0, 0, 2, 0, 0, 8, 0]
    var skip_r: Dictionary = sow(skip_board, 12, RIVAL)
    var skip_b: Array = skip_r["board"]
    var skip_ok: bool = int(skip_b[6]) == 3 and int(skip_r["last"]) == 7
    var total: int = 0
    for v in cap_b:
        total += int(v)
    return {"ok": extra_ok and cap_ok and skip_ok and total == 10, "extra_turn": extra_ok, "capture": int(cap_r["captured"]), "skips_store": skip_ok}

func _draw_stones(center: Vector2, count: int, tall: bool) -> void:
    var shown: int = mini(count, 12)
    for i in range(shown):
        var off: Vector2 = STONE_OFFS[i]
        if tall:
            off = Vector2(off.x * 0.8, off.y * 2.1)
        var cols: Array = [Color(0.96, 0.62, 0.24), Color(0.42, 0.78, 0.62), Color(0.92, 0.40, 0.36), Color(0.98, 0.84, 0.42)]
        var c: Color = cols[i % 4]
        circ(center + off + Vector2(0.0, 3.0), 13.0, Color(0, 0, 0, 0.35))
        circ(center + off, 13.0, c)
        circ(center + off + Vector2(-4.0, -5.0), 4.0, Color(1, 1, 1, 0.65))

func _draw_pit(idx: int) -> void:
    var r: Rect2 = _pit_rect(idx)
    var is_store: bool = idx == 6 or idx == 13
    var mine: bool = idx < 7
    var base: Color = Color(0.48, 0.30, 0.16) if mine else Color(0.36, 0.26, 0.34)
    if is_store:
        base = Color(0.58, 0.36, 0.14) if mine else Color(0.30, 0.34, 0.44)
    rr(Rect2(r.position.x, r.position.y + 7.0, r.size.x, r.size.y), Color(0, 0, 0, 0.40), 34)
    rr(r, base, 34)
    var inner: Rect2 = Rect2(r.position.x + 9.0, r.position.y + 9.0, r.size.x - 18.0, r.size.y - 18.0)
    rr(inner, Color(0, 0, 0, 0.28), 28)
    var tappable: bool = mine and not is_store and turn == PLAYER and state == "play" and not anim_active and int(board[idx]) > 0
    var edge: Color = Color(0.98, 0.84, 0.42) if tappable else Color(1, 1, 1, 0.30)
    rr_outline(r, edge, 34, 5 if tappable else 3)
    if idx == last_pit:
        var pulse: float = 0.55 + sin(time * 8.0) * 0.35
        rr_outline(Rect2(r.position.x - 5.0, r.position.y - 5.0, r.size.x + 10.0, r.size.y + 10.0), Color(1, 1, 1, pulse), 38, 5)
    var center: Vector2 = _pit_center(idx)
    _draw_stones(center + Vector2(0.0, -6.0), int(board[idx]), is_store)
    var count_y: float = r.position.y + r.size.y - 16.0
    circ(Vector2(center.x, count_y - 12.0), 19.0, Color(0.12, 0.08, 0.06, 0.92))
    txt(str(int(board[idx])), center.x, count_y - 3.0, 26, Color.WHITE, 60.0)
    if is_store:
        txt("YOUR STORE" if mine else "RIVAL", center.x, r.position.y + 34.0, 21, Color(1, 1, 1, 0.92), 116.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.48, 0.32, 0.18), Color(0.24, 0.15, 0.09))
    for k in range(9):
        var lx: float = 80.0 + float(k) * 140.0
        circ(Vector2(lx, top_pad - 30.0), 10.0, Color(0.98, 0.84, 0.48, 0.70))
        circ(Vector2(lx, top_pad - 30.0), 20.0, Color(0.98, 0.84, 0.48, 0.18))
    txt("SOW THE STONES, FILL YOUR STORE", W * 0.5, top_pad + 48.0, 38, Color.WHITE, W - 80.0)
    var tray: Rect2 = Rect2(88.0, TOP_Y - 24.0, W - 176.0, PIT_H * 2.0 + 80.0)
    rr(Rect2(tray.position.x, tray.position.y + 9.0, tray.size.x, tray.size.y), Color(0, 0, 0, 0.42), 36)
    rr(tray, Color(0.62, 0.42, 0.22), 36)
    rr_outline(tray, Color(0.90, 0.68, 0.38), 36, 4)
    for i in range(14):
        _draw_pit(i)
    txt("RIVAL PITS", W * 0.5, TOP_Y - 34.0 + 24.0, 22, Color(1, 1, 1, 0.75), 300.0)
    var banner_y: float = BOT_Y + PIT_H + 52.0
    if state == "play" and turn == PLAYER and not anim_active:
        txt("YOUR SOW - TAP A GLOWING PIT", W * 0.5, banner_y, 32, Color(0.99, 0.90, 0.60), 700.0)
    elif state == "play":
        txt("STONES ARE SOWING..." if anim_active else "RIVAL IS SOWING...", W * 0.5, banner_y, 32, Color.WHITE, 700.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(180.0, H - 104.0, W - 360.0, 56.0)
    rr(pill, Color(0.16, 0.10, 0.06, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Empty a side to end it. Fuller store wins!"
    txt(line, W * 0.5, H - 67.0, 26, Color.WHITE, W - 400.0)

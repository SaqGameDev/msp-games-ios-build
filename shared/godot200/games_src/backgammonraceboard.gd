extends "res://scripts/game_base.gd"
## Backgammon Race Board — landscape simplified race variant.
## Eighteen points and eight checkers per side keep the board
## readable while every core rule stays: roll two dice (doubles
## move four times), tap a checker then a glowing destination,
## land on a lone rival checker to hit it to the bar, re-enter
## from the bar before anything else moves, and bear off once
## every checker is home. You race from point 0 up to 17 and
## off; the rival races the other way. First to bear off all
## eight checkers wins. State points hold signed counts:
## positive is yours, negative is the rival's.

const PLAYER: int = 1
const RIVAL: int = 2
const POINTS: int = 18
const CHECKERS: int = 8
const COL_STEP: float = 106.0
const COL_X0: float = 118.0
const TOP_Y: float = 200.0
const BOT_Y: float = 545.0
const POINT_H: float = 168.0

var game_state: Dictionary = {}
var dice: Array = []
var turn: int = PLAYER
var phase: String = "roll"
var selected_from: int = -99
var ai_timer: float = -1.0
var pass_timer: float = -1.0
var last_roll: Array = [3, 5]
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Backgammon Race Board", "tagline": "Roll, hit, re-enter and bear off first!", "howto": ["18 points, 8 checkers each. Tap ROLL.", "Tap a checker, then a glowing point.", "Hit lone rivals to the bar; re-enter first.", "Simulated play only - no real-money gambling."], "bg": Color(0.34, 0.20, 0.12), "accent": Color(0.96, 0.84, 0.58), "accent2": Color(0.36, 0.24, 0.16)}

func start_game() -> void:
    game_state = initial_state()
    dice = []
    turn = PLAYER
    phase = "roll"
    selected_from = -99
    ai_timer = -1.0
    pass_timer = -1.0
    state = "play"
    particles = []
    msg = "Your roll: tap the ROLL button!"
    msg_t = 3.6
    _update_hud()

func initial_state() -> Dictionary:
    var pts: Array = []
    for i in range(POINTS):
        pts.append(0)
    pts[0] = 3
    pts[4] = 2
    pts[8] = 3
    pts[17] = -3
    pts[13] = -2
    pts[9] = -3
    return {"points": pts, "bar_p": 0, "bar_r": 0, "off_p": 0, "off_r": 0}

func _clone_state(s: Dictionary) -> Dictionary:
    var pts: Array = s["points"]
    return {"points": pts.duplicate(), "bar_p": int(s["bar_p"]), "bar_r": int(s["bar_r"]), "off_p": int(s["off_p"]), "off_r": int(s["off_r"])}

func _all_home(s: Dictionary, player: int) -> bool:
    if player == PLAYER and int(s["bar_p"]) > 0:
        return false
    if player == RIVAL and int(s["bar_r"]) > 0:
        return false
    var pts: Array = s["points"]
    for i in range(POINTS):
        var v: int = int(pts[i])
        if player == PLAYER and v > 0 and i < 12:
            return false
        if player == RIVAL and v < 0 and i > 5:
            return false
    return true

func legal_moves(s: Dictionary, dice_list: Array, player: int) -> Array:
    var moves: Array = []
    var pts: Array = s["points"]
    var seen_dice: Array = []
    for d in dice_list:
        var die: int = int(d)
        if seen_dice.has(die):
            continue
        seen_dice.append(die)
        var bar: int = int(s["bar_p"]) if player == PLAYER else int(s["bar_r"])
        if bar > 0:
            var entry: int = die - 1 if player == PLAYER else POINTS - die
            var ev: int = int(pts[entry])
            var blocked: bool = ev <= -2 if player == PLAYER else ev >= 2
            if not blocked:
                var hit: bool = ev == -1 if player == PLAYER else ev == 1
                moves.append({"from": -1, "to": entry, "die": die, "hit": hit})
            continue
        var home: bool = _all_home(s, player)
        for i in range(POINTS):
            var v: int = int(pts[i])
            var mine: bool = v > 0 if player == PLAYER else v < 0
            if not mine:
                continue
            var dest: int = i + die if player == PLAYER else i - die
            if dest >= 0 and dest < POINTS:
                var dv: int = int(pts[dest])
                var blocked2: bool = dv <= -2 if player == PLAYER else dv >= 2
                if not blocked2:
                    var hit2: bool = dv == -1 if player == PLAYER else dv == 1
                    moves.append({"from": i, "to": dest, "die": die, "hit": hit2})
            elif home:
                moves.append({"from": i, "to": POINTS if player == PLAYER else -1, "die": die, "hit": false})
    return moves

func apply_move(s_in: Dictionary, move: Dictionary, player: int) -> Dictionary:
    var s: Dictionary = _clone_state(s_in)
    var pts: Array = s["points"]
    var from_i: int = int(move["from"])
    var to_i: int = int(move["to"])
    var sign_v: int = 1 if player == PLAYER else -1
    if from_i == -1:
        if player == PLAYER:
            s["bar_p"] = int(s["bar_p"]) - 1
        else:
            s["bar_r"] = int(s["bar_r"]) - 1
    else:
        pts[from_i] = int(pts[from_i]) - sign_v
    if to_i < 0 or to_i >= POINTS:
        if player == PLAYER:
            s["off_p"] = int(s["off_p"]) + 1
        else:
            s["off_r"] = int(s["off_r"]) + 1
    else:
        if bool(move["hit"]):
            pts[to_i] = 0
            if player == PLAYER:
                s["bar_r"] = int(s["bar_r"]) + 1
            else:
                s["bar_p"] = int(s["bar_p"]) + 1
        pts[to_i] = int(pts[to_i]) + sign_v
    s["points"] = pts
    return s

func ai_choose_move(s: Dictionary, dice_list: Array) -> Dictionary:
    var moves: Array = legal_moves(s, dice_list, RIVAL)
    var best: Dictionary = {}
    var best_score: float = -100000.0
    for m in moves:
        var move: Dictionary = m
        var score: float = rng.randf_range(0.0, 2.0)
        var to_i: int = int(move["to"])
        if bool(move["hit"]):
            score += 120.0
        if to_i < 0:
            score += 90.0
        if int(move["from"]) == -1:
            score += 60.0
        score += float(int(move["die"])) * 2.0
        if to_i >= 0 and to_i < POINTS:
            var pts: Array = s["points"]
            if int(pts[to_i]) == -1:
                score += 25.0
            var after: Dictionary = apply_move(s, move, RIVAL)
            var apts: Array = after["points"]
            if int(apts[to_i]) == -1 and to_i > 5:
                score -= 14.0
        if score > best_score:
            best_score = score
            best = move
    return best

func _col_x(col: int) -> float:
    var gap: float = 54.0 if col >= 5 else 0.0
    return COL_X0 + float(col) * COL_STEP + gap

func _point_col(idx: int) -> int:
    return idx if idx < 9 else 17 - idx

func _point_is_top(idx: int) -> bool:
    return idx >= 9

func _point_center(idx: int) -> Vector2:
    var cx: float = _col_x(_point_col(idx)) + 52.0
    var cy: float = TOP_Y + 44.0 if _point_is_top(idx) else BOT_Y - 44.0
    return Vector2(cx, cy)

func _bar_rect() -> Rect2:
    return Rect2(_col_x(5) - 56.0, TOP_Y, 50.0, BOT_Y - TOP_Y)

func _roll_rect() -> Rect2:
    return Rect2(W - 286.0, BOT_Y + 21.0, 226.0, 44.0)

func _update_hud() -> void:
    if ctx != null and not game_state.is_empty():
        ctx.set_hud("BORNE OFF YOU %d/%d   -   RIVAL %d/%d   BAR %d-%d" % [int(game_state["off_p"]), CHECKERS, int(game_state["off_r"]), CHECKERS, int(game_state["bar_p"]), int(game_state["bar_r"])])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-300.0, -60.0)), "t": 0.0, "col": col})

func _roll_dice(player: int) -> void:
    var a: int = rng.randi_range(1, 6)
    var b: int = rng.randi_range(1, 6)
    last_roll = [a, b]
    dice = [a, a, a, a] if a == b else [a, b]
    phase = "move"
    selected_from = -99
    _sfx("pop", 1.1)
    var who: String = "You rolled" if player == PLAYER else "Rival rolled"
    msg = "%s %d and %d%s." % [who, a, b, " - doubles, four moves!" if a == b else ""]
    msg_t = 2.8
    if legal_moves(game_state, dice, player).is_empty():
        msg = "%s %d-%d but no legal move - turn passes!" % [who, a, b]
        msg_t = 2.8
        pass_timer = 1.2
    elif player == RIVAL:
        ai_timer = 0.75

func _end_turn() -> void:
    dice = []
    selected_from = -99
    if int(game_state["off_p"]) >= CHECKERS:
        state = "over"
        phase = "over"
        _sfx("win")
        _burst(Vector2(W * 0.5, 380.0), Color(0.98, 0.84, 0.42), 36)
        if ctx != null:
            ctx.add_score(500)
            ctx.end_game(true, "ALL EIGHT BORNE OFF - RACE WON!")
        return
    if int(game_state["off_r"]) >= CHECKERS:
        state = "over"
        phase = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "RIVAL BORE OFF ALL EIGHT FIRST")
        return
    turn = RIVAL if turn == PLAYER else PLAYER
    phase = "roll"
    if turn == RIVAL:
        ai_timer = 0.8
        msg = "Rival is rolling..."
    else:
        msg = "Your roll: tap the ROLL button!"
    msg_t = 2.6
    _update_hud()

func _do_move(move: Dictionary, player: int) -> void:
    game_state = apply_move(game_state, move, player)
    dice.erase(int(move["die"]))
    selected_from = -99
    var to_i: int = int(move["to"])
    if to_i >= 0 and to_i < POINTS:
        _burst(_point_center(to_i), Color(0.98, 0.84, 0.42), 10)
    if bool(move["hit"]):
        _sfx("hit", 1.1)
        msg = "Hit! A checker goes to the bar!" if player == PLAYER else "Rival hit your checker to the bar!"
        msg_t = 2.4
        if player == PLAYER and ctx != null:
            ctx.add_score(60)
    elif to_i < 0 or to_i >= POINTS:
        _sfx("coin", 1.15)
        msg = "Checker borne off!" if player == PLAYER else "Rival bore a checker off."
        msg_t = 2.2
        if player == PLAYER and ctx != null:
            ctx.add_score(80)
    else:
        _sfx("tap", 1.0)
    _update_hud()
    if int(game_state["off_p"]) >= CHECKERS or int(game_state["off_r"]) >= CHECKERS:
        _end_turn()
        return
    if dice.is_empty() or legal_moves(game_state, dice, player).is_empty():
        if not dice.is_empty():
            msg = "No legal move for the rest - turn passes."
            msg_t = 2.4
            pass_timer = 1.0
            phase = "pass"
            return
        _end_turn()
        return
    if player == RIVAL:
        ai_timer = 0.75

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "play" and pass_timer > 0.0:
        pass_timer -= delta
        if pass_timer <= 0.0:
            pass_timer = -1.0
            _end_turn()
    elif state == "play" and turn == RIVAL and ai_timer > 0.0:
        ai_timer -= delta
        if ai_timer <= 0.0:
            ai_timer = -1.0
            if phase == "roll":
                _roll_dice(RIVAL)
            elif phase == "move":
                var move: Dictionary = ai_choose_move(game_state, dice)
                if move.is_empty():
                    _end_turn()
                else:
                    _do_move(move, RIVAL)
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
    if state != "play" or turn != PLAYER:
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        if phase == "roll":
            if _roll_rect().has_point(p):
                _roll_dice(PLAYER)
            return
        if phase != "move":
            return
        var moves: Array = legal_moves(game_state, dice, PLAYER)
        if selected_from != -99:
            for m in moves:
                var move: Dictionary = m
                if int(move["from"]) != selected_from:
                    continue
                var to_i: int = int(move["to"])
                var target: Rect2
                if to_i >= POINTS:
                    target = Rect2(28.0, TOP_Y, 84.0, 180.0)
                else:
                    var c: Vector2 = _point_center(to_i)
                    target = Rect2(c.x - 56.0, TOP_Y if _point_is_top(to_i) else BOT_Y - POINT_H, 112.0, POINT_H)
                if target.has_point(p):
                    _do_move(move, PLAYER)
                    return
        if _bar_rect().has_point(p) and int(game_state["bar_p"]) > 0:
            selected_from = -1
            _sfx("tap", 1.1)
            return
        for idx in range(POINTS):
            var c2: Vector2 = _point_center(idx)
            var r: Rect2 = Rect2(c2.x - 56.0, TOP_Y if _point_is_top(idx) else BOT_Y - POINT_H, 112.0, POINT_H)
            if r.has_point(p):
                var pts: Array = game_state["points"]
                if int(pts[idx]) > 0 and int(game_state["bar_p"]) == 0:
                    selected_from = idx
                    _sfx("tap", 1.1)
                elif int(game_state["bar_p"]) > 0:
                    msg = "Re-enter from the bar first - tap it!"
                    msg_t = 2.2
                    _sfx("bad", 0.8)
                return

func smoke_exercise() -> Dictionary:
    var bar_state: Dictionary = initial_state()
    bar_state["bar_p"] = 1
    var bar_moves: Array = legal_moves(bar_state, [3], PLAYER)
    var bar_ok: bool = bar_moves.size() == 1 and int(bar_moves[0]["from"]) == -1 and int(bar_moves[0]["to"]) == 2
    var hit_state: Dictionary = initial_state()
    var hpts: Array = hit_state["points"]
    for i in range(POINTS):
        hpts[i] = 0
    hpts[5] = 1
    hpts[7] = -1
    hit_state["points"] = hpts
    var hit_moves: Array = legal_moves(hit_state, [2], PLAYER)
    var hit_ok: bool = hit_moves.size() == 1 and bool(hit_moves[0]["hit"])
    var after_hit: Dictionary = apply_move(hit_state, hit_moves[0], PLAYER)
    hit_ok = hit_ok and int(after_hit["bar_r"]) == 1
    var off_state: Dictionary = initial_state()
    var opts: Array = off_state["points"]
    for i in range(POINTS):
        opts[i] = 0
    opts[17] = 1
    opts[0] = -2
    off_state["points"] = opts
    var off_moves: Array = legal_moves(off_state, [4], PLAYER)
    var off_ok: bool = off_moves.size() == 1 and int(off_moves[0]["to"]) == POINTS
    var blocked_state: Dictionary = initial_state()
    var bpts: Array = blocked_state["points"]
    for i in range(POINTS):
        bpts[i] = 0
    bpts[5] = 1
    bpts[7] = -2
    blocked_state["points"] = bpts
    var blocked_ok: bool = legal_moves(blocked_state, [2], PLAYER).is_empty()
    return {"ok": bar_ok and hit_ok and off_ok and blocked_ok, "bar_entry": bar_ok, "hit": hit_ok, "bear_off": off_ok, "blocked": blocked_ok}

func _draw_checker(center: Vector2, mine: bool, radius: float) -> void:
    circ(center + Vector2(0.0, 4.0), radius, Color(0, 0, 0, 0.38))
    var body: Color = Color(0.97, 0.90, 0.74) if mine else Color(0.30, 0.20, 0.14)
    circ(center, radius, body)
    ring(center, radius, Color(0.62, 0.46, 0.26) if mine else Color(0.72, 0.56, 0.36), 4.0)
    ring(center, radius * 0.62, Color(0.78, 0.62, 0.38, 0.8) if mine else Color(0.85, 0.70, 0.48, 0.8), 3.0)
    circ(center + Vector2(-radius * 0.32, -radius * 0.36), radius * 0.18, Color(1, 1, 1, 0.55))

func _draw_die(center: Vector2, value: int, used: bool) -> void:
    var r: Rect2 = Rect2(center.x - 27.0, center.y - 27.0, 54.0, 54.0)
    rr(Rect2(r.position.x, r.position.y + 5.0, 54.0, 54.0), Color(0, 0, 0, 0.35), 12)
    rr(r, Color(0.75, 0.72, 0.66) if used else Color(0.99, 0.97, 0.92), 12)
    rr_outline(r, Color(0.45, 0.32, 0.20), 12, 3)
    var spots: Dictionary = {1: [Vector2(0, 0)], 2: [Vector2(-14, -14), Vector2(14, 14)], 3: [Vector2(-15, -15), Vector2(0, 0), Vector2(15, 15)], 4: [Vector2(-14, -14), Vector2(14, -14), Vector2(-14, 14), Vector2(14, 14)], 5: [Vector2(-15, -15), Vector2(15, -15), Vector2(0, 0), Vector2(-15, 15), Vector2(15, 15)], 6: [Vector2(-14, -16), Vector2(14, -16), Vector2(-14, 0), Vector2(14, 0), Vector2(-14, 16), Vector2(14, 16)]}
    var arr: Array = spots[value]
    for off_v in arr:
        var off: Vector2 = off_v
        circ(center + off, 6.5, Color(0.72, 0.20, 0.18) if not used else Color(0.45, 0.42, 0.40))

func _draw() -> void:
    if ctx == null or game_state.is_empty():
        return
    grad_bg(Color(0.46, 0.30, 0.18), Color(0.26, 0.16, 0.10))
    for k in range(9):
        var lx: float = 80.0 + float(k) * 140.0
        circ(Vector2(lx, top_pad - 30.0), 10.0, Color(0.98, 0.84, 0.48, 0.70))
        circ(Vector2(lx, top_pad - 30.0), 20.0, Color(0.98, 0.84, 0.48, 0.18))
    txt("RACE HOME AND BEAR OFF ALL EIGHT", W * 0.5, top_pad + 48.0, 37, Color.WHITE, W - 80.0)
    var board_r: Rect2 = Rect2(112.0, TOP_Y - 18.0, W - 224.0, BOT_Y - TOP_Y + 36.0)
    rr(Rect2(board_r.position.x, board_r.position.y + 9.0, board_r.size.x, board_r.size.y), Color(0, 0, 0, 0.42), 26)
    rr(board_r, Color(0.78, 0.60, 0.38), 26)
    rr_outline(board_r, Color(0.42, 0.28, 0.16), 26, 5)
    var pts: Array = game_state["points"]
    var moves_now: Array = legal_moves(game_state, dice, PLAYER) if turn == PLAYER and phase == "move" else []
    for idx in range(POINTS):
        var col: int = _point_col(idx)
        var cx: float = _col_x(col) + 52.0
        var top: bool = _point_is_top(idx)
        var tri_col: Color = Color(0.62, 0.30, 0.20) if idx % 2 == 0 else Color(0.92, 0.80, 0.58)
        var tri: PackedVector2Array
        if top:
            tri = PackedVector2Array([Vector2(cx - 50.0, TOP_Y), Vector2(cx + 50.0, TOP_Y), Vector2(cx, TOP_Y + POINT_H)])
        else:
            tri = PackedVector2Array([Vector2(cx - 50.0, BOT_Y), Vector2(cx + 50.0, BOT_Y), Vector2(cx, BOT_Y - POINT_H)])
        draw_colored_polygon(tri, tri_col)
        txt(str(idx + 1), cx, TOP_Y - 24.0 + 18.0 if top else BOT_Y + 32.0, 19, Color(1, 1, 1, 0.75), 60.0)
        var v: int = int(pts[idx])
        var count: int = absi(v)
        var shown: int = mini(count, 5)
        for s in range(shown):
            var cy: float = TOP_Y + 34.0 + float(s) * 40.0 if top else BOT_Y - 34.0 - float(s) * 40.0
            _draw_checker(Vector2(cx, cy), v > 0, 27.0)
        if count > 5:
            var ly: float = TOP_Y + 34.0 + 4.0 * 40.0 if top else BOT_Y - 34.0 - 4.0 * 40.0
            txt(str(count), cx, ly + 9.0, 26, Color(0.20, 0.12, 0.06) if v > 0 else Color.WHITE, 50.0)
        if idx == selected_from:
            var pulse: float = 0.55 + sin(time * 8.0) * 0.35
            ring(_point_center(idx), 44.0, Color(1, 1, 1, pulse), 6.0)
    for m in moves_now:
        var move: Dictionary = m
        if int(move["from"]) != selected_from:
            continue
        var to_i: int = int(move["to"])
        if to_i >= 0 and to_i < POINTS:
            var pulse2: float = 0.60 + sin(time * 8.0) * 0.35
            ring(_point_center(to_i), 40.0, Color(0.45, 0.95, 0.60, pulse2), 7.0)
            star(_point_center(to_i), 15.0, Color(0.45, 0.95, 0.60, pulse2), time)
        elif to_i >= POINTS:
            var pulse3: float = 0.60 + sin(time * 8.0) * 0.35
            rr_outline(Rect2(24.0, TOP_Y - 4.0, 80.0, 198.0), Color(0.45, 0.95, 0.60, pulse3), 18, 6)
    var bar_r: Rect2 = _bar_rect()
    rr(bar_r, Color(0.42, 0.28, 0.16), 14)
    rr_outline(bar_r, Color(0.98, 0.84, 0.42) if selected_from == -1 else Color(1, 1, 1, 0.35), 14, 5 if selected_from == -1 else 3)
    txt("BAR", bar_r.position.x + 26.0, TOP_Y + 30.0, 19, Color.WHITE, 52.0)
    for s in range(mini(int(game_state["bar_r"]), 4)):
        _draw_checker(Vector2(bar_r.position.x + 26.0, TOP_Y + 72.0 + float(s) * 46.0), false, 21.0)
    for s in range(mini(int(game_state["bar_p"]), 4)):
        _draw_checker(Vector2(bar_r.position.x + 26.0, BOT_Y - 40.0 - float(s) * 46.0), true, 21.0)
    var tray_p: Rect2 = Rect2(28.0, TOP_Y, 72.0, 190.0)
    rr(tray_p, Color(0.36, 0.24, 0.14, 0.95), 16)
    rr_outline(tray_p, Color(0.98, 0.84, 0.42, 0.8), 16, 3)
    txt("OFF", 64.0, TOP_Y + 34.0, 21, Color.WHITE, 68.0)
    txt("%d" % int(game_state["off_p"]), 64.0, TOP_Y + 92.0, 44, Color(0.99, 0.90, 0.60), 68.0)
    txt("YOU", 64.0, TOP_Y + 132.0, 20, Color(1, 1, 1, 0.85), 68.0)
    var tray_r: Rect2 = Rect2(W - 100.0, BOT_Y - 190.0, 72.0, 190.0)
    rr(tray_r, Color(0.24, 0.16, 0.12, 0.95), 16)
    rr_outline(tray_r, Color(1, 1, 1, 0.45), 16, 3)
    txt("OFF", W - 64.0, BOT_Y - 156.0, 21, Color.WHITE, 68.0)
    txt("%d" % int(game_state["off_r"]), W - 64.0, BOT_Y - 98.0, 44, Color.WHITE, 68.0)
    txt("RIVAL", W - 64.0, BOT_Y - 58.0, 20, Color(1, 1, 1, 0.85), 68.0)
    var roll_r: Rect2 = _roll_rect()
    var can_roll: bool = turn == PLAYER and phase == "roll" and state == "play"
    rr(roll_r, Color(0.72, 0.30, 0.20) if can_roll else Color(0.45, 0.38, 0.32), 16)
    rr_outline(roll_r, Color(1, 1, 1, 0.65), 16, 3)
    txt("ROLL DICE", roll_r.position.x + roll_r.size.x * 0.5, roll_r.position.y + 33.0, 28, Color.WHITE, 210.0)
    _draw_die(Vector2(roll_r.position.x - 150.0, roll_r.position.y + 21.0), int(last_roll[0]), not dice.has(int(last_roll[0])))
    _draw_die(Vector2(roll_r.position.x - 74.0, roll_r.position.y + 21.0), int(last_roll[1]), not dice.has(int(last_roll[1])))
    var status: String = "YOUR ROLL" if can_roll else ("TAP A CHECKER" if turn == PLAYER and phase == "move" and selected_from == -99 else ("TAP A GLOWING POINT" if turn == PLAYER and phase == "move" else "RIVAL IS RACING..."))
    txt(status, 330.0, BOT_Y + 48.0, 30, Color(0.99, 0.90, 0.60), 520.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(180.0, H - 104.0, W - 360.0, 56.0)
    rr(pill, Color(0.20, 0.12, 0.07, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Hit lone checkers. Bear off all eight first!"
    txt(line, W * 0.5, H - 67.0, 26, Color.WHITE, W - 400.0)

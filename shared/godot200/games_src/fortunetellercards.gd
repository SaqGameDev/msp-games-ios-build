extends "res://scripts/game_base.gd"
## Fortune Teller Cards - portrait memory matching game.
## Twelve cards lie face down on Madame Zara's table: four
## cosmic symbols, three copies of each. Flip three cards at
## a time; three of a kind stay revealed, anything else
## turns back over. Clear the whole table within the move
## limit to complete a reading. Three readings, and the
## spirits allow fewer moves each time.
const COLS: int = 4
const ROWS: int = 3
const SYMBOL_NAMES: Array = ["SUN", "MOON", "STAR", "COMET"]
var reading: int = 1
var moves: int = 0
var matched_sets: int = 0
var cards: Array = []
var selected: Array = []
var state: String = "play"
var state_t: float = 0.0
var pending_lose: bool = false
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
func meta() -> Dictionary:
    return {"title": "Fortune Teller Cards", "tagline": "Three of a kind reveals your fate.", "howto": ["Tap cards to flip three at a time.", "Three matching symbols stay revealed.", "Mismatches flip back - remember them!", "Clear 3 readings within the move limit."], "bg": Color(0.14, 0.08, 0.28), "accent": Color(0.85, 0.62, 0.98), "accent2": Color(0.99, 0.82, 0.42)}
func is_match(a: int, b: int, c: int) -> bool:
    return a == b and b == c
func build_deck() -> Array:
    var deck: Array = []
    for sym in range(4):
        for copy_i in range(3):
            deck.append(sym)
    return deck
func count_symbol(deck: Array, sym: int) -> int:
    var n: int = 0
    for entry in deck:
        if int(entry) == sym:
            n += 1
    return n
func move_limit(reading_number: int) -> int:
    return 14 - clampi(reading_number, 1, 3) * 2
func match_points(moves_used: int, limit: int) -> int:
    return 150 + maxi(0, limit - moves_used) * 5
func start_game() -> void:
    reading = 1
    particles = []
    _start_reading()
    msg = "Reading 1: the spirits are patient... for now."
    msg_t = 3.2
    _update_hud()
func _start_reading() -> void:
    moves = 0
    matched_sets = 0
    selected = []
    state = "play"
    state_t = 0.0
    pending_lose = false
    var deck: Array = build_deck()
    for i in range(deck.size() - 1, 0, -1):
        var j: int = rng.randi_range(0, i)
        var tmp: int = int(deck[i])
        deck[i] = deck[j]
        deck[j] = tmp
    cards = []
    for i in range(deck.size()):
        cards.append({"sym": int(deck[i]), "face": false, "matched": false, "pop": 0.0})
    _update_hud()
func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("READING %d/3   MOVES %d/%d   SETS %d/4" % [reading, moves, move_limit(reading), matched_sets])
func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)
func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-210.0, 210.0), rng.randf_range(-300.0, -30.0)), "t": 0.0, "col": col})
func _card_rect(i: int) -> Rect2:
    var cw: float = 150.0
    var ch: float = 196.0
    var gap: float = 16.0
    var x0: float = W * 0.5 - (cw * float(COLS) + gap * float(COLS - 1)) * 0.5
    var y0: float = top_pad + 138.0
    var col: int = i % COLS
    var row: int = int(i / COLS)
    return Rect2(x0 + float(col) * (cw + gap), y0 + float(row) * (ch + gap), cw, ch)
func _flip_card(i: int) -> void:
    if state != "play" or i < 0 or i >= cards.size():
        return
    var card: Dictionary = cards[i]
    if bool(card["face"]) or bool(card["matched"]):
        return
    card["face"] = true
    card["pop"] = 1.0
    cards[i] = card
    selected.append(i)
    _sfx("tap", 0.95 + float(selected.size()) * 0.12)
    if selected.size() < 3:
        msg = "%s... the spirits lean closer." % str(SYMBOL_NAMES[int(card["sym"])])
        msg_t = 1.6
        return
    moves += 1
    var a: Dictionary = cards[int(selected[0])]
    var b: Dictionary = cards[int(selected[1])]
    var c: Dictionary = cards[int(selected[2])]
    if is_match(int(a["sym"]), int(b["sym"]), int(c["sym"])):
        for idx in selected:
            var mc: Dictionary = cards[int(idx)]
            mc["matched"] = true
            mc["pop"] = 1.0
            cards[int(idx)] = mc
            _burst(_card_rect(int(idx)).get_center(), Color(0.99, 0.85, 0.45), 16)
        matched_sets += 1
        var pts: int = match_points(moves, move_limit(reading))
        if ctx != null:
            ctx.add_score(pts)
        _sfx("good", 1.05)
        _sfx("coin", 1.1)
        selected = []
        if matched_sets >= 4:
            _reading_cleared()
        else:
            msg = "Three %ss! Fate smiles. +%d points" % [str(SYMBOL_NAMES[int(a["sym"])]), pts]
            msg_t = 2.6
            if moves >= move_limit(reading):
                _lose()
    else:
        _sfx("bad", 0.9)
        state = "peek"
        state_t = 1.0
        pending_lose = moves >= move_limit(reading)
        msg = "The spirits shake their heads..."
        msg_t = 1.8
    _update_hud()
func _reading_cleared() -> void:
    var bonus: int = 200 + (move_limit(reading) - moves) * 25
    if ctx != null:
        ctx.add_score(bonus)
    if reading >= 3:
        state = "over"
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 420.0), Color(0.85, 0.62, 0.98), 44)
        _burst(Vector2(W * 0.5, top_pad + 420.0), Color(0.99, 0.85, 0.45), 32)
        if ctx != null:
            ctx.end_game(true, "YOUR FORTUNE IS GOLDEN! +%d" % bonus)
    else:
        state = "between"
        state_t = 1.9
        _sfx("power", 1.1)
        msg = "Reading %d complete! Bonus +%d. The table reshuffles..." % [reading, bonus]
        msg_t = 2.6
    _update_hud()
func _lose() -> void:
    state = "over"
    _sfx("lose")
    if ctx != null:
        ctx.end_game(false, "THE SPIRITS GROW SILENT - OUT OF MOVES")
    _update_hud()
func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    for i in range(cards.size()):
        var card: Dictionary = cards[i]
        if float(card["pop"]) > 0.0:
            card["pop"] = maxf(0.0, float(card["pop"]) - delta * 2.6)
            cards[i] = card
    if state == "peek":
        state_t -= delta
        if state_t <= 0.0:
            for idx in selected:
                var card2: Dictionary = cards[int(idx)]
                card2["face"] = false
                cards[int(idx)] = card2
            selected = []
            if pending_lose:
                pending_lose = false
                _lose()
            else:
                state = "play"
                msg = "Remember where they hid. %d moves left." % (move_limit(reading) - moves)
                msg_t = 2.2
            _update_hud()
    elif state == "between":
        state_t -= delta
        if state_t <= 0.0:
            reading += 1
            _start_reading()
            msg = "Reading %d: only %d moves this time!" % [reading, move_limit(reading)]
            msg_t = 3.0
            _update_hud()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 560.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.05:
            kept.append(d)
    particles = kept
    queue_redraw()
func handle_input(event: InputEvent) -> void:
    if not is_press(event) or state != "play":
        return
    var p: Vector2 = press_pos(event)
    for i in range(cards.size()):
        if _card_rect(i).has_point(p):
            _flip_card(i)
            return
func smoke_exercise() -> Dictionary:
    var match_ok: bool = is_match(0, 0, 0) and is_match(3, 3, 3)
    match_ok = match_ok and not is_match(0, 0, 1)
    match_ok = match_ok and not is_match(1, 2, 3)
    match_ok = match_ok and not is_match(2, 2, 1)
    var deck: Array = build_deck()
    var deck_ok: bool = deck.size() == 12
    for sym in range(4):
        deck_ok = deck_ok and count_symbol(deck, sym) == 3
    deck_ok = deck_ok and count_symbol(deck, 9) == 0
    var limit_ok: bool = move_limit(1) == 12 and move_limit(2) == 10
    limit_ok = limit_ok and move_limit(3) == 8
    var pts_ok: bool = match_points(4, 12) == 190
    pts_ok = pts_ok and match_points(12, 12) == 150
    pts_ok = pts_ok and match_points(20, 12) == 150
    var ok: bool = match_ok and deck_ok and limit_ok and pts_ok
    return {"ok": ok, "deck_size": deck.size(), "suns": count_symbol(deck, 0), "limit_r3": move_limit(3)}
func _draw_cards_hud() -> void:
    var y: float = top_pad + 52.0
    var hud: Array = [
        [Rect2(36.0, y, 212.0, 46.0), "READING %d / 3" % reading, Color(0.36, 0.20, 0.52, 0.97)],
        [Rect2(262.0, y, 196.0, 46.0), "MOVES %d / %d" % [moves, move_limit(reading)], Color(0.48, 0.22, 0.42, 0.97)],
        [Rect2(472.0, y, 212.0, 46.0), "SETS %d / 4" % matched_sets, Color(0.22, 0.30, 0.54, 0.97)]]
    for entry in hud:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.42), 13)
        rr(rect, col, 13)
        rr_outline(rect, Color(0.85, 0.62, 0.98, 0.55), 13, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 32.0, 25, Color.WHITE, rect.size.x - 16.0)
func _draw_tent() -> void:
    for i in range(40):
        var px: float = 20.0 + float((i * 181) % 680)
        var py: float = top_pad + 110.0 + float((i * 103) % 640)
        var tw: float = 0.20 + sin(time * 2.4 + float(i) * 1.6) * 0.18
        circ(Vector2(px, py), 2.4, Color(1, 1, 1, tw))
    for side in range(2):
        var x_edge: float = 0.0 if side == 0 else W
        var dir: float = 1.0 if side == 0 else -1.0
        for i in range(5):
            var cx: float = x_edge + dir * (14.0 + float(i) * 13.0)
            var sway: float = sin(time * 1.6 + float(i)) * 3.0
            rr(Rect2(minf(cx, cx + dir * 22.0), top_pad + 96.0, 22.0, H - top_pad - 250.0), Color(0.38 + float(i % 2) * 0.09, 0.14, 0.40), 10)
            circ(Vector2(cx + dir * 11.0 + sway, top_pad + 150.0 + float(i) * 150.0), 4.0, Color(0.99, 0.82, 0.42, 0.8))
    var table_y: float = H - 300.0
    rr(Rect2(0.0, table_y, W, H - table_y), Color(0.30, 0.16, 0.42), 0)
    rr(Rect2(0.0, table_y, W, 22.0), Color(0.48, 0.26, 0.62), 0)
    for i in range(8):
        var fx: float = 44.0 + float(i) * 92.0
        star(Vector2(fx, table_y + 62.0), 11.0, Color(0.99, 0.82, 0.42, 0.55), time * 0.4)
        circ(Vector2(fx + 44.0, table_y + 104.0), 5.0, Color(0.85, 0.62, 0.98, 0.6))
    var ball_c: Vector2 = Vector2(104.0, H - 196.0)
    var pulse: float = 0.5 + sin(time * 3.0) * 0.22
    circ(ball_c, 58.0, Color(0.62, 0.80, 0.98, 0.30 + pulse * 0.25))
    circ(ball_c, 46.0, Color(0.55, 0.72, 0.98, 0.75))
    circ(ball_c + Vector2(-15.0, -16.0), 14.0, Color(1, 1, 1, 0.65))
    star(ball_c + Vector2(10.0, 8.0), 13.0, Color(0.99, 0.88, 0.50, 0.9), time * 0.8)
    rr(Rect2(ball_c.x - 40.0, ball_c.y + 42.0, 80.0, 18.0), Color(0.55, 0.36, 0.18), 8)
    for side2 in range(2):
        var candle_x: float = 596.0 + float(side2) * 52.0
        rr(Rect2(candle_x - 13.0, H - 232.0, 26.0, 74.0), Color(0.94, 0.90, 0.80), 7)
        var flame: float = sin(time * 9.0 + float(side2) * 2.0) * 3.0
        circ(Vector2(candle_x + flame, H - 250.0), 15.0, Color(0.99, 0.72, 0.32, 0.35))
        circ(Vector2(candle_x + flame, H - 248.0), 8.0, Color(0.99, 0.85, 0.45))
        circ(Vector2(candle_x + flame, H - 244.0), 4.0, Color(1, 1, 1, 0.9))
func _draw_symbol(sym: int, c: Vector2, r: float) -> void:
    if sym == 0:
        for i in range(8):
            var ang: float = float(i) * TAU / 8.0 + time * 0.25
            draw_line(c + Vector2(cos(ang), sin(ang)) * r * 0.78, c + Vector2(cos(ang), sin(ang)) * r * 1.22, Color(0.95, 0.62, 0.16), 6.0)
        circ(c, r * 0.72, Color(0.99, 0.80, 0.30))
        circ(c + Vector2(-r * 0.22, -r * 0.10), r * 0.09, Color(0.55, 0.34, 0.08))
        circ(c + Vector2(r * 0.22, -r * 0.10), r * 0.09, Color(0.55, 0.34, 0.08))
        draw_arc(c + Vector2(0.0, r * 0.08), r * 0.34, 0.3, PI - 0.3, 18, Color(0.55, 0.34, 0.08), 4.0, true)
    elif sym == 1:
        circ(c, r * 0.92, Color(0.42, 0.52, 0.92))
        circ(c + Vector2(r * 0.42, -r * 0.30), r * 0.78, Color(0.97, 0.94, 0.86))
        star(c + Vector2(r * 0.62, r * 0.52), r * 0.30, Color(0.99, 0.82, 0.42))
        star(c + Vector2(-r * 0.72, r * 0.66), r * 0.20, Color(0.85, 0.62, 0.98))
    elif sym == 2:
        star(c, r * 1.12, Color(0.85, 0.55, 0.98), sin(time * 1.8) * 0.08)
        star(c, r * 0.62, Color(0.95, 0.78, 1.0))
        circ(c, r * 0.20, Color(1, 1, 1))
    else:
        for i in range(4):
            var t: float = float(i) / 3.0
            var tail_p: Vector2 = c + Vector2(-r * (0.35 + t * 0.85), r * (0.30 + t * 0.75))
            circ(tail_p, r * (0.34 - t * 0.20), Color(0.45, 0.90, 0.85, 0.85 - t * 0.45))
        circ(c + Vector2(r * 0.34, -r * 0.34), r * 0.52, Color(0.55, 0.95, 0.88))
        circ(c + Vector2(r * 0.20, -r * 0.48), r * 0.18, Color(1, 1, 1, 0.85))
        star(c + Vector2(r * 0.72, r * 0.42), r * 0.24, Color(0.99, 0.82, 0.42))
func _draw_card(i: int) -> void:
    var rect: Rect2 = _card_rect(i)
    var card: Dictionary = cards[i]
    var pop: float = float(card["pop"])
    var grow: float = pop * 7.0
    var draw_rect: Rect2 = Rect2(rect.position.x - grow, rect.position.y - grow, rect.size.x + grow * 2.0, rect.size.y + grow * 2.0)
    rr(Rect2(draw_rect.position.x, draw_rect.position.y + 6.0, draw_rect.size.x, draw_rect.size.y), Color(0, 0, 0, 0.42), 18)
    if bool(card["face"]) or bool(card["matched"]):
        var face_col: Color = Color(0.98, 0.96, 0.88)
        if bool(card["matched"]):
            face_col = Color(0.99, 0.94, 0.72)
        rr(draw_rect, face_col, 18)
        var edge: Color = Color(0.99, 0.80, 0.30) if bool(card["matched"]) else Color(0.62, 0.42, 0.88)
        rr_outline(draw_rect, edge, 18, 5 if bool(card["matched"]) else 4)
        _draw_symbol(int(card["sym"]), draw_rect.get_center() + Vector2(0.0, -16.0), 46.0)
        txt(str(SYMBOL_NAMES[int(card["sym"])]), draw_rect.get_center().x, draw_rect.position.y + draw_rect.size.y - 24.0, 27, Color(0.30, 0.18, 0.48), draw_rect.size.x - 18.0)
        if bool(card["matched"]):
            star(draw_rect.position + Vector2(24.0, 24.0), 12.0, Color(0.99, 0.80, 0.30))
            star(draw_rect.position + Vector2(draw_rect.size.x - 24.0, 24.0), 12.0, Color(0.99, 0.80, 0.30))
    else:
        rr(draw_rect, Color(0.30, 0.16, 0.52), 18)
        rr_outline(draw_rect, Color(0.85, 0.62, 0.98, 0.85), 18, 4)
        rr(Rect2(draw_rect.position.x + 12.0, draw_rect.position.y + 12.0, draw_rect.size.x - 24.0, draw_rect.size.y - 24.0), Color(0.38, 0.22, 0.62), 14)
        var c: Vector2 = draw_rect.get_center()
        ring(c, 40.0, Color(0.99, 0.82, 0.42, 0.85), 3.5)
        var eye: PackedVector2Array = PackedVector2Array([c + Vector2(-32.0, 0.0), c + Vector2(0.0, -20.0), c + Vector2(32.0, 0.0), c + Vector2(0.0, 20.0)])
        draw_colored_polygon(eye, Color(0.97, 0.94, 0.86))
        circ(c, 11.0, Color(0.36, 0.20, 0.60))
        circ(c, 5.0, Color(0.10, 0.06, 0.20))
        star(c + Vector2(0.0, -62.0), 11.0, Color(0.99, 0.82, 0.42, 0.9))
        star(c + Vector2(0.0, 62.0), 11.0, Color(0.99, 0.82, 0.42, 0.9))
        circ(c + Vector2(-44.0, -52.0), 4.0, Color(0.85, 0.62, 0.98))
        circ(c + Vector2(44.0, 52.0), 4.0, Color(0.85, 0.62, 0.98))
func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.20, 0.12, 0.40), Color(0.09, 0.06, 0.22))
    _draw_tent()
    txt("FORTUNE TELLER CARDS", W * 0.5, top_pad + 38.0, 38, Color.WHITE, W - 60.0)
    _draw_cards_hud()
    for i in range(cards.size()):
        _draw_card(i)
    for i in range(3):
        var cx: float = W * 0.5 + (float(i) - 1.0) * 56.0
        var col: Color = Color(0.85, 0.62, 0.98) if i < reading - 1 or state == "over" else Color(1, 1, 1, 0.26)
        if i == reading - 1 and state != "over":
            col = Color(0.99, 0.85, 0.45)
        star(Vector2(cx, H - 262.0), 15.0, col)
    txt("Flip 3 - three of a kind stays!", W * 0.5, H - 210.0, 25, Color(0.94, 0.88, 1.0), W - 280.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 1.05
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(50.0, H - 118.0, W - 100.0, 54.0)
    rr(pill, Color(0.12, 0.08, 0.32, 0.96), 15)
    rr_outline(pill, Color(0.85, 0.62, 0.98, 0.65), 15, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Sun, Moon, Star and Comet each hide three times."
    txt(line, W * 0.5, H - 82.0, 25, Color.WHITE, pill.size.x - 32.0)

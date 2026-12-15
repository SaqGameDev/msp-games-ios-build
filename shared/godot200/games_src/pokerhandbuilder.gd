extends "res://scripts/game_base.gd"
## Poker Hand Builder - ten rounds of five-card draw, simulated.
## Each round you are dealt 5 cards. Tap cards to mark them for
## discard, then tap DRAW to replace the marked cards once. Your
## final hand is scored from the points table. Reach 600 points
## over 10 rounds to win. Simulated play only.

const ROUNDS: int = 10
const TARGET: int = 600
const RANK_NAMES: Array = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const CAT_NAMES: Array = ["High Card", "Pair", "Two Pair", "Three of a Kind", "Straight", "Flush", "Full House", "Four of a Kind", "Straight Flush"]
const CAT_POINTS: Array = [10, 30, 60, 100, 150, 180, 240, 360, 600]

var deck: Array = []
var hand: Array = []
var marked: Array = [false, false, false, false, false]
var round_no: int = 1
var total: int = 0
var last_cat: String = ""
var last_points: int = 0
var state: String = "pick"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var deal_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Poker Hand Builder", "tagline": "Build the best hand over 10 rounds!", "howto": ["Tap cards to mark them for discard.", "Tap DRAW once to replace marked cards.", "Hands score from the table. Reach 600 to win.", "Simulated play only - no real-money gambling."], "bg": Color(0.08, 0.24, 0.16), "accent": Color(0.98, 0.78, 0.34), "accent2": Color(0.88, 0.34, 0.30)}

func start_game() -> void:
    round_no = 1
    total = 0
    last_cat = ""
    last_points = 0
    particles = []
    _deal_round()
    msg = "Round 1: mark discards, then tap DRAW."
    msg_t = 3.6
    _update_hud()

func _deal_round() -> void:
    deck = []
    for i in range(52):
        deck.append(i)
    deck.shuffle()
    hand = []
    for i in range(5):
        hand.append(int(deck.pop_back()))
    marked = [false, false, false, false, false]
    state = "pick"
    deal_t = 0.45

func suit_of(card: int) -> int:
    return card / 13

func rank_of(card: int) -> int:
    return card % 13 + 1

func is_red(card: int) -> bool:
    var s: int = suit_of(card)
    return s == 1 or s == 2

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("ROUND %d/%d   TOTAL %d / %d" % [mini(round_no, ROUNDS), ROUNDS, total, TARGET])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _say(text: String) -> void:
    msg = text
    msg_t = 3.0

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-190.0, 190.0), rng.randf_range(-340.0, -80.0)), "t": 0.0, "col": col})

func evaluate_hand(cards: Array) -> Dictionary:
    var values: Array = []
    var suits: Array = []
    var counts: Dictionary = {}
    for c in cards:
        var card: int = int(c)
        var v: int = rank_of(card)
        if v == 1:
            v = 14
        values.append(v)
        suits.append(suit_of(card))
        counts[v] = int(counts.get(v, 0)) + 1
    values.sort()
    var flush: bool = true
    for i in range(1, suits.size()):
        if int(suits[i]) != int(suits[0]):
            flush = false
    var unique: Array = []
    for v in values:
        if not unique.has(int(v)):
            unique.append(int(v))
    var straight: bool = false
    if unique.size() == 5:
        if int(unique[4]) - int(unique[0]) == 4:
            straight = true
        if unique == [2, 3, 4, 5, 14]:
            straight = true
    var groups: Array = []
    for key in counts.keys():
        groups.append(int(counts[key]))
    groups.sort()
    groups.reverse()
    var cat: int = 0
    if straight and flush:
        cat = 8
    elif groups.size() > 0 and int(groups[0]) == 4:
        cat = 7
    elif groups.size() > 1 and int(groups[0]) == 3 and int(groups[1]) == 2:
        cat = 6
    elif flush:
        cat = 5
    elif straight:
        cat = 4
    elif groups.size() > 0 and int(groups[0]) == 3:
        cat = 3
    elif groups.size() > 1 and int(groups[0]) == 2 and int(groups[1]) == 2:
        cat = 2
    elif groups.size() > 0 and int(groups[0]) == 2:
        cat = 1
    return {"cat": str(CAT_NAMES[cat]), "points": int(CAT_POINTS[cat]), "rank": cat}

func toggle_mark(i: int) -> bool:
    if state != "pick" or i < 0 or i > 4:
        return false
    marked[i] = not bool(marked[i])
    _sfx("click", 1.25 if bool(marked[i]) else 0.95)
    return true

func do_draw() -> bool:
    if state != "pick":
        return false
    var swapped: int = 0
    for i in range(5):
        if bool(marked[i]) and deck.size() > 0:
            hand[i] = int(deck.pop_back())
            swapped += 1
    marked = [false, false, false, false, false]
    var result: Dictionary = evaluate_hand(hand)
    last_cat = str(result["cat"])
    last_points = int(result["points"])
    total += last_points
    state = "result"
    deal_t = 0.4
    if last_points >= 150:
        _sfx("coin", 1.2)
        _burst(Vector2(W * 0.5, 430.0), Color(0.98, 0.82, 0.40), 34)
        _burst(Vector2(W * 0.5, 430.0), Color(0.45, 0.95, 0.60), 18)
    elif last_points >= 60:
        _sfx("good", 1.1)
        _burst(Vector2(W * 0.5, 430.0), Color(0.98, 0.82, 0.40), 18)
    else:
        _sfx("pop", 0.9)
    if ctx != null:
        ctx.add_score(last_points)
    if swapped == 0:
        _say("Stood pat: %s for %d points!" % [last_cat, last_points])
    else:
        _say("Drew %d: %s for %d points!" % [swapped, last_cat, last_points])
    _update_hud()
    return true

func next_round() -> bool:
    if state != "result":
        return false
    if round_no >= ROUNDS:
        state = "over"
        if total >= TARGET:
            _sfx("win")
            if ctx != null:
                ctx.add_score(300)
                ctx.end_game(true, "HAND BUILDER CHAMPION - %d POINTS!" % total)
        else:
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "FINISHED ON %d - NEEDED %d" % [total, TARGET])
        return true
    round_no += 1
    last_cat = ""
    last_points = 0
    _deal_round()
    _say("Round %d: mark discards, then DRAW." % round_no)
    _update_hud()
    return true

func _card_rect(i: int) -> Rect2:
    var lift: float = 30.0 if bool(marked[i]) else 0.0
    return Rect2(26.0 + float(i) * 136.0, top_pad + 272.0 - lift, 124.0, 176.0)

func _button_rect() -> Rect2:
    return Rect2(180.0, 1012.0, 360.0, 96.0)

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if deal_t > 0.0:
        deal_t -= delta
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 540.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.9:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if not is_press(event):
        return
    var p: Vector2 = press_pos(event)
    if state == "pick":
        for i in range(5):
            if _card_rect(i).grow(5.0).has_point(p):
                toggle_mark(i)
                return
        if _button_rect().grow(8.0).has_point(p):
            do_draw()
    elif state == "result":
        if _button_rect().grow(8.0).has_point(p):
            next_round()

func smoke_exercise() -> Dictionary:
    var full_house: Dictionary = evaluate_hand([12, 25, 38, 1, 14])
    var flush_hand: Dictionary = evaluate_hand([1, 4, 8, 10, 12])
    round_no = 1
    total = 0
    deck = [20, 21, 22, 23, 24, 26, 27, 28, 29, 30]
    hand = [0, 5, 9, 17, 33]
    marked = [true, false, true, false, false]
    state = "pick"
    var drew: bool = do_draw()
    var ok: bool = str(full_house["cat"]) == "Full House" and int(full_house["points"]) == 240
    ok = ok and str(flush_hand["cat"]) == "Flush" and int(flush_hand["points"]) == 180
    ok = ok and drew and hand.size() == 5
    return {"ok": ok, "full_house": str(full_house["cat"]), "flush": str(flush_hand["cat"]), "hand_size": hand.size()}

func _draw_suit(c: Vector2, s: float, suit: int, col: Color) -> void:
    if suit == 2:
        var pts: PackedVector2Array = PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.72, 0), c + Vector2(0, s), c + Vector2(-s * 0.72, 0)])
        draw_colored_polygon(pts, col)
    elif suit == 1:
        circ(c + Vector2(-s * 0.44, -s * 0.28), s * 0.46, col)
        circ(c + Vector2(s * 0.44, -s * 0.28), s * 0.46, col)
        var heart: PackedVector2Array = PackedVector2Array([c + Vector2(-s * 0.88, -s * 0.12), c + Vector2(s * 0.88, -s * 0.12), c + Vector2(0, s)])
        draw_colored_polygon(heart, col)
    elif suit == 3:
        circ(c + Vector2(0, -s * 0.48), s * 0.50, col)
        circ(c + Vector2(-s * 0.54, s * 0.22), s * 0.50, col)
        circ(c + Vector2(s * 0.54, s * 0.22), s * 0.50, col)
        var stem: PackedVector2Array = PackedVector2Array([c + Vector2(-s * 0.16, s * 0.30), c + Vector2(s * 0.16, s * 0.30), c + Vector2(s * 0.34, s), c + Vector2(-s * 0.34, s)])
        draw_colored_polygon(stem, col)
    else:
        var spade: PackedVector2Array = PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.88, s * 0.38), c + Vector2(-s * 0.88, s * 0.38)])
        draw_colored_polygon(spade, col)
        circ(c + Vector2(-s * 0.44, s * 0.30), s * 0.46, col)
        circ(c + Vector2(s * 0.44, s * 0.30), s * 0.46, col)
        var stem2: PackedVector2Array = PackedVector2Array([c + Vector2(-s * 0.16, s * 0.55), c + Vector2(s * 0.16, s * 0.55), c + Vector2(s * 0.34, s), c + Vector2(-s * 0.34, s)])
        draw_colored_polygon(stem2, col)

func _draw_card(rect: Rect2, card: int, is_marked: bool) -> void:
    rr(Rect2(rect.position.x + 4.0, rect.position.y + 8.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.38), 16)
    if is_marked:
        var pulse: float = 0.65 + sin(time * 8.0) * 0.30
        rr(rect.grow(7.0), Color(0.92, 0.32, 0.28, pulse), 20)
    rr(rect, Color(0.99, 0.98, 0.95), 16)
    rr_outline(rect, Color(0.85, 0.25, 0.22) if is_marked else Color(0.55, 0.58, 0.62), 16, 5 if is_marked else 2)
    var suit: int = suit_of(card)
    var rank: int = rank_of(card)
    var col: Color = Color(0.82, 0.20, 0.22) if is_red(card) else Color(0.13, 0.15, 0.22)
    var label: String = str(RANK_NAMES[rank - 1])
    txt(label, rect.position.x + 26.0, rect.position.y + 42.0, 38, col, 52.0)
    _draw_suit(Vector2(rect.position.x + 26.0, rect.position.y + 70.0), 14.0, suit, col)
    txt(label, rect.position.x + rect.size.x - 26.0, rect.position.y + rect.size.y - 18.0, 38, col, 52.0)
    _draw_suit(Vector2(rect.position.x + rect.size.x - 26.0, rect.position.y + rect.size.y - 70.0), 14.0, suit, col)
    if rank >= 11:
        circ(rect.get_center(), 42.0, Color(0.98, 0.88, 0.62))
        ring(rect.get_center(), 42.0, Color(0.85, 0.62, 0.24), 5.0)
        txt(label, rect.get_center().x, rect.get_center().y + 27.0, 72, col, 96.0)
        _draw_suit(rect.get_center() + Vector2(0, 58.0), 17.0, suit, col)
    elif rank == 1:
        _draw_suit(rect.get_center(), 46.0, suit, col)
        star(rect.get_center() + Vector2(0, -64.0), 12.0, Color(0.98, 0.78, 0.32))
    else:
        _draw_suit(rect.get_center(), 37.0, suit, col)
        _draw_suit(rect.get_center() + Vector2(-33.0, -52.0), 15.0, suit, col)
        _draw_suit(rect.get_center() + Vector2(33.0, 52.0), 15.0, suit, col)
    if is_marked:
        var badge: Rect2 = Rect2(rect.position.x + 8.0, rect.position.y + rect.size.y - 44.0, rect.size.x - 16.0, 36.0)
        rr(badge, Color(0.85, 0.25, 0.22), 10)
        txt("DISCARD", badge.get_center().x, badge.get_center().y + 10.0, 26, Color.WHITE, 112.0)

func _draw_chip(c: Vector2, r: float, col: Color, label: String) -> void:
    circ(c + Vector2(3.0, 5.0), r, Color(0, 0, 0, 0.35))
    circ(c, r, col)
    for k in range(8):
        var ang: float = float(k) * TAU / 8.0 + 0.4
        circ(c + Vector2(cos(ang), sin(ang)) * r * 0.86, r * 0.16, Color.WHITE)
    ring(c, r * 0.66, Color(1, 1, 1, 0.85), 4.0)
    txt(label, c.x, c.y + r * 0.34, int(r * 0.85), Color.WHITE, r * 1.5)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.14, 0.42, 0.28), Color(0.05, 0.20, 0.13))
    var felt: Rect2 = Rect2(14.0, top_pad + 40.0, W - 28.0, H - top_pad - 158.0)
    rr(Rect2(felt.position.x, felt.position.y + 8.0, felt.size.x, felt.size.y), Color(0, 0, 0, 0.35), 34)
    rr(felt, Color(0.10, 0.48, 0.30), 34)
    rr_outline(felt, Color(0.48, 0.33, 0.20), 34, 10)
    rr_outline(felt.grow(-22.0), Color(1, 1, 1, 0.20), 26, 4)
    txt("BUILD YOUR HAND", W * 0.5, top_pad + 92.0, 40, Color(0.99, 0.93, 0.78), W - 90.0)
    for k in range(ROUNDS):
        var px: float = W * 0.5 + (float(k) - 4.5) * 52.0
        var done: bool = k < round_no - 1 or (k == round_no - 1 and state == "result")
        circ(Vector2(px, top_pad + 130.0), 17.0, Color(0.98, 0.78, 0.34) if done else Color(1, 1, 1, 0.22))
        txt(str(k + 1), px, top_pad + 139.0, 24, Color(0.30, 0.22, 0.08) if done else Color(1, 1, 1, 0.65), 36.0)
    var bar: Rect2 = Rect2(70.0, top_pad + 166.0, W - 140.0, 34.0)
    rr(bar, Color(0, 0, 0, 0.35), 14)
    var fill_w: float = bar.size.x * clampf(float(total) / float(TARGET), 0.0, 1.0)
    if fill_w > 6.0:
        rr(Rect2(bar.position.x, bar.position.y, fill_w, bar.size.y), Color(0.98, 0.78, 0.34), 14)
    rr_outline(bar, Color(1, 1, 1, 0.55), 14, 3)
    txt("%d / %d POINTS" % [total, TARGET], W * 0.5, bar.get_center().y + 11.0, 27, Color.WHITE, 320.0)
    _draw_chip(Vector2(54.0, top_pad + 238.0), 26.0, Color(0.85, 0.28, 0.26), "25")
    _draw_chip(Vector2(W - 54.0, top_pad + 238.0), 26.0, Color(0.22, 0.42, 0.85), "50")
    if state == "result" and last_cat != "":
        var banner: Rect2 = Rect2(90.0, top_pad + 212.0, W - 180.0, 62.0)
        rr(banner, Color(0.98, 0.78, 0.34), 18)
        rr_outline(banner, Color.WHITE, 18, 4)
        txt("%s  +%d" % [last_cat.to_upper(), last_points], W * 0.5, banner.get_center().y + 14.0, 38, Color(0.32, 0.22, 0.06), W - 210.0)
    elif state == "pick":
        txt("TAP CARDS TO DISCARD", W * 0.5, top_pad + 232.0, 30, Color(0.88, 0.98, 0.90), W - 160.0)
    for i in range(5):
        if i < hand.size():
            var rect: Rect2 = _card_rect(i)
            if deal_t > 0.0:
                var drop: float = deal_t * 130.0 * (1.0 - float(i) * 0.08)
                rect.position.y -= drop
            _draw_card(rect, int(hand[i]), bool(marked[i]))
    var panel: Rect2 = Rect2(44.0, 636.0, W - 88.0, 322.0)
    rr(Rect2(panel.position.x, panel.position.y + 7.0, panel.size.x, panel.size.y), Color(0, 0, 0, 0.32), 22)
    rr(panel, Color(0.06, 0.28, 0.18, 0.96), 22)
    rr_outline(panel, Color(0.98, 0.78, 0.34, 0.75), 22, 4)
    txt("POINTS TABLE", W * 0.5, panel.position.y + 44.0, 32, Color(0.99, 0.90, 0.70), 360.0)
    for row in range(9):
        var cat: int = 8 - row
        var col_idx: int = row / 5
        var row_in_col: int = row % 5
        var x: float = panel.position.x + 26.0 + float(col_idx) * 318.0
        var y: float = panel.position.y + 66.0 + float(row_in_col) * 50.0
        var row_rect: Rect2 = Rect2(x, y, 292.0, 42.0)
        var hot: bool = state == "result" and last_cat == str(CAT_NAMES[cat])
        rr(row_rect, Color(0.98, 0.78, 0.34) if hot else Color(1, 1, 1, 0.10), 11)
        var tcol: Color = Color(0.32, 0.22, 0.06) if hot else Color(0.94, 0.98, 0.94)
        txt_left(str(CAT_NAMES[cat]), x + 16.0, y + 30.0, 25, tcol)
        txt(str(int(CAT_POINTS[cat])), x + 252.0, y + 30.0, 27, tcol, 64.0)
    var btn: Rect2 = _button_rect()
    var bcol: Color = Color(0.88, 0.36, 0.28) if state == "pick" else Color(0.30, 0.72, 0.42)
    rr(Rect2(btn.position.x, btn.position.y + 8.0, btn.size.x, btn.size.y), Color(0, 0, 0, 0.40), 26)
    rr(btn, bcol, 26)
    rr_outline(btn, Color.WHITE, 26, 5)
    var blabel: String = "DRAW"
    if state == "result":
        blabel = "FINISH" if round_no >= ROUNDS else "NEXT ROUND"
    txt(blabel, btn.get_center().x, btn.get_center().y + 17.0, 46, Color.WHITE, 340.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.04, 0.16, 0.10, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Simulated play only - no real-money gambling."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 100.0)

extends "res://scripts/game_base.gd"
## Rummy Set Collector — portrait card race against a rival.
## You each hold seven cards. On your turn draw from the deck
## or take the top discard, then tap one card to discard back
## to seven. Win by holding a meld of three (a set of one rank
## or a run of three in one suit) plus a pair, or two melds.
## The rival keeps cards that pair or nearly run and sheds its
## least useful card. Forty total turns caps the round: then
## whoever holds more meld-and-pair cards takes it. Cards are
## integers 0-51: rank = card % 13 (0 is Ace), suit = card / 13
## in S, H, D, C order.

const RANK_LABELS: Array = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUIT_LETTERS: Array = ["S", "H", "D", "C"]
const TURN_CAP: int = 40
const CARD_W: float = 104.0
const CARD_H: float = 150.0

var deck: Array = []
var discard_pile: Array = []
var hand: Array = []
var rival_hand: Array = []
var phase: String = "draw"
var turn_count: int = 0
var state: String = "play"
var rival_timer: float = -1.0
var rival_step: int = 0
var last_drawn: int = -1
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Rummy Set Collector", "tagline": "Draw, discard, complete your melds first!", "howto": ["Draw from the deck or the discard pile.", "Tap a card to discard back to seven.", "Win with a meld of 3 plus a pair.", "Simulated play only - no real-money gambling."], "bg": Color(0.12, 0.38, 0.24), "accent": Color(0.92, 0.36, 0.32), "accent2": Color(0.98, 0.84, 0.42)}

func start_game() -> void:
    deck = []
    for i in range(52):
        deck.append(i)
    _shuffle(deck)
    hand = []
    rival_hand = []
    for i in range(7):
        hand.append(int(deck.pop_back()))
        rival_hand.append(int(deck.pop_back()))
    discard_pile = [int(deck.pop_back())]
    _sort_hand(hand)
    phase = "draw"
    turn_count = 0
    state = "play"
    rival_timer = -1.0
    rival_step = 0
    last_drawn = -1
    particles = []
    msg = "Your turn: tap the deck or the discard!"
    msg_t = 3.6
    _update_hud()

func _shuffle(a: Array) -> void:
    for i in range(a.size() - 1, 0, -1):
        var j: int = rng.randi_range(0, i)
        var tmp: int = int(a[i])
        a[i] = int(a[j])
        a[j] = tmp

func _sort_hand(h: Array) -> void:
    for i in range(h.size()):
        for j in range(h.size() - 1):
            var a: int = int(h[j])
            var b: int = int(h[j + 1])
            var ka: int = (a % 13) * 4 + int(a / 13)
            var kb: int = (b % 13) * 4 + int(b / 13)
            if ka > kb:
                h[j] = b
                h[j + 1] = a

func is_meld3(cards: Array) -> bool:
    if cards.size() != 3:
        return false
    var r0: int = int(cards[0]) % 13
    var r1: int = int(cards[1]) % 13
    var r2: int = int(cards[2]) % 13
    if r0 == r1 and r1 == r2:
        return true
    var s0: int = int(int(cards[0]) / 13)
    var s1: int = int(int(cards[1]) / 13)
    var s2: int = int(int(cards[2]) / 13)
    if s0 != s1 or s1 != s2:
        return false
    var ranks: Array = [r0, r1, r2]
    ranks.sort()
    if int(ranks[1]) == int(ranks[0]) + 1 and int(ranks[2]) == int(ranks[1]) + 1:
        return true
    return int(ranks[0]) == 0 and int(ranks[1]) == 11 and int(ranks[2]) == 12

func _has_pair(cards: Array) -> bool:
    for i in range(cards.size()):
        for j in range(i + 1, cards.size()):
            if int(cards[i]) % 13 == int(cards[j]) % 13:
                return true
    return false

func meld_card_count(h: Array) -> int:
    var best: int = 2 if _has_pair(h) else 0
    for i in range(h.size()):
        for j in range(i + 1, h.size()):
            for k in range(j + 1, h.size()):
                if not is_meld3([int(h[i]), int(h[j]), int(h[k])]):
                    continue
                var rest: Array = []
                for m in range(h.size()):
                    if m != i and m != j and m != k:
                        rest.append(int(h[m]))
                var score: int = 3
                var rest_meld: bool = false
                for a in range(rest.size()):
                    for b in range(a + 1, rest.size()):
                        for c in range(b + 1, rest.size()):
                            if is_meld3([int(rest[a]), int(rest[b]), int(rest[c])]):
                                rest_meld = true
                if rest_meld:
                    score = 6
                elif _has_pair(rest):
                    score = 5
                if score > best:
                    best = score
    return best

func is_winning_hand(h: Array) -> bool:
    return h.size() == 7 and meld_card_count(h) >= 5

func _card_useful(h: Array, card: int) -> bool:
    for c in h:
        var other: int = int(c)
        if other % 13 == card % 13:
            return true
        if int(other / 13) == int(card / 13) and absi(other % 13 - card % 13) <= 2:
            return true
    return false

func _hand_value(h: Array) -> float:
    var value: float = float(meld_card_count(h)) * 12.0
    for i in range(h.size()):
        for j in range(i + 1, h.size()):
            var a: int = int(h[i])
            var b: int = int(h[j])
            if a % 13 == b % 13:
                value += 3.0
            elif int(a / 13) == int(b / 13) and absi(a % 13 - b % 13) <= 2:
                value += 1.6
    return value

func ai_discard_index(h: Array) -> int:
    var best_idx: int = 0
    var best_value: float = -100000.0
    for i in range(h.size()):
        var rest: Array = []
        for j in range(h.size()):
            if j != i:
                rest.append(int(h[j]))
        var value: float = _hand_value(rest) + rng.randf_range(0.0, 0.4)
        if is_winning_hand(rest):
            value += 1000.0
        if value > best_value:
            best_value = value
            best_idx = i
    return best_idx

func _draw_card() -> int:
    if deck.is_empty():
        var top: int = int(discard_pile.pop_back())
        deck = discard_pile.duplicate()
        discard_pile = [top]
        _shuffle(deck)
        msg = "Deck reshuffled from the discards!"
        msg_t = 2.4
    return int(deck.pop_back())

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("TURN %d/%d   MELD CARDS YOU %d - %d RIVAL" % [turn_count, TURN_CAP, meld_card_count(hand), meld_card_count(rival_hand)])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-320.0, -70.0)), "t": 0.0, "col": col})

func _deck_rect() -> Rect2:
    return Rect2(150.0, 520.0, CARD_W, CARD_H)

func _discard_rect() -> Rect2:
    return Rect2(466.0, 520.0, CARD_W, CARD_H)

func _sort_rect() -> Rect2:
    return Rect2(W * 0.5 - 110.0, 716.0, 220.0, 54.0)

func _hand_card_rect(i: int, count: int) -> Rect2:
    var step: float = 80.0
    var total_w: float = CARD_W + step * float(count - 1)
    var x: float = (W - total_w) * 0.5 + step * float(i)
    var y: float = 884.0
    if int(hand[i]) == last_drawn and phase == "discard":
        y -= 26.0
    return Rect2(x, y, CARD_W, CARD_H)

func _finish(won: bool, headline: String) -> void:
    state = "over"
    phase = "over"
    if won:
        _sfx("win")
        _burst(Vector2(W * 0.5, 640.0), Color(0.98, 0.84, 0.42), 36)
        if ctx != null:
            ctx.add_score(400)
            ctx.end_game(true, headline)
    else:
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, headline)
    _update_hud()

func _after_discard(player_turn: bool) -> void:
    turn_count += 1
    last_drawn = -1
    var h: Array = hand if player_turn else rival_hand
    if is_winning_hand(h):
        if player_turn:
            _finish(true, "MELD PLUS PAIR - YOU COLLECT THE SET!")
        else:
            _finish(false, "RIVAL COMPLETED ITS MELDS FIRST")
        return
    if turn_count >= TURN_CAP:
        var mine: int = meld_card_count(hand)
        var theirs: int = meld_card_count(rival_hand)
        if mine > theirs:
            _finish(true, "TIME! YOUR %d MELD CARDS BEAT %d" % [mine, theirs])
        elif theirs > mine:
            _finish(false, "TIME! RIVAL MELD CARDS %d BEAT YOUR %d" % [theirs, mine])
        else:
            _finish(true, "TIME! DEAD EVEN AT %d MELD CARDS" % mine)
        return
    if player_turn:
        phase = "rival"
        rival_step = 0
        rival_timer = 0.8
        msg = "Rival is drawing..."
    else:
        phase = "draw"
        msg = "Your turn: tap the deck or the discard!"
    msg_t = 2.6
    _update_hud()

func _player_draw(from_discard: bool) -> void:
    var card: int = int(discard_pile.pop_back()) if from_discard else _draw_card()
    hand.append(card)
    last_drawn = card
    phase = "discard"
    _sfx("pop", 1.1)
    msg = "Now tap a card to discard."
    msg_t = 2.6
    _update_hud()

func _player_discard(i: int) -> void:
    var card: int = int(hand[i])
    hand.remove_at(i)
    discard_pile.append(card)
    _sort_hand(hand)
    _sfx("tap", 0.95)
    _burst(Vector2(W * 0.5, 590.0), Color(0.98, 0.84, 0.42), 8)
    _after_discard(true)

func _rival_act() -> void:
    if rival_step == 0:
        var top: int = int(discard_pile[discard_pile.size() - 1])
        if _card_useful(rival_hand, top):
            rival_hand.append(int(discard_pile.pop_back()))
            msg = "Rival took the discard!"
        else:
            rival_hand.append(_draw_card())
            msg = "Rival drew from the deck."
        msg_t = 2.2
        _sfx("pop", 0.85)
        rival_step = 1
        rival_timer = 0.85
    else:
        var idx: int = ai_discard_index(rival_hand)
        var card: int = int(rival_hand[idx])
        rival_hand.remove_at(idx)
        discard_pile.append(card)
        _sfx("tap", 0.8)
        _after_discard(false)

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "play" and phase == "rival" and rival_timer > 0.0:
        rival_timer -= delta
        if rival_timer <= 0.0:
            rival_timer = -1.0
            _rival_act()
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
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        if _sort_rect().has_point(p):
            _sort_hand(hand)
            _sfx("ui", 1.1)
            msg = "Hand sorted by rank."
            msg_t = 1.8
            return
        if phase == "draw":
            if _deck_rect().has_point(p):
                _player_draw(false)
            elif _discard_rect().has_point(p) and not discard_pile.is_empty():
                _player_draw(true)
        elif phase == "discard":
            for i in range(hand.size() - 1, -1, -1):
                if _hand_card_rect(i, hand.size()).has_point(p):
                    _player_discard(i)
                    return

func smoke_exercise() -> Dictionary:
    var set_win: Array = [0, 13, 26, 1, 14, 5, 43]
    var run_win: Array = [0, 1, 2, 13, 26, 7, 47]
    var two_melds: Array = [4, 17, 30, 9, 10, 11, 40]
    var no_win: Array = [0, 15, 30, 45, 8, 23, 38]
    var meld_set: bool = is_meld3([3, 16, 29])
    var meld_run: bool = is_meld3([20, 21, 22])
    var meld_queen_ace: bool = is_meld3([11, 12, 0])
    var meld_no: bool = not is_meld3([0, 2, 15])
    var ok: bool = is_winning_hand(set_win) and is_winning_hand(run_win) and is_winning_hand(two_melds) and not is_winning_hand(no_win)
    ok = ok and meld_set and meld_run and meld_queen_ace and meld_no
    return {"ok": ok, "set_win": is_winning_hand(set_win), "run_win": is_winning_hand(run_win), "two_melds": is_winning_hand(two_melds), "no_win": not is_winning_hand(no_win), "meld_cards": meld_card_count(set_win)}

func _suit_color(suit: int) -> Color:
    return Color(0.80, 0.20, 0.20) if suit == 1 or suit == 2 else Color(0.14, 0.14, 0.20)

func _draw_suit(center: Vector2, suit: int, r: float) -> void:
    var c: Color = _suit_color(suit)
    if suit == 2:
        var pts: PackedVector2Array = PackedVector2Array([center + Vector2(0, -r), center + Vector2(r * 0.72, 0), center + Vector2(0, r), center + Vector2(-r * 0.72, 0)])
        draw_colored_polygon(pts, c)
    elif suit == 1:
        circ(center + Vector2(-r * 0.42, -r * 0.34), r * 0.52, c)
        circ(center + Vector2(r * 0.42, -r * 0.34), r * 0.52, c)
        var pts: PackedVector2Array = PackedVector2Array([center + Vector2(-r * 0.9, -r * 0.1), center + Vector2(r * 0.9, -r * 0.1), center + Vector2(0, r)])
        draw_colored_polygon(pts, c)
    elif suit == 3:
        circ(center + Vector2(0, -r * 0.48), r * 0.52, c)
        circ(center + Vector2(-r * 0.52, r * 0.22), r * 0.52, c)
        circ(center + Vector2(r * 0.52, r * 0.22), r * 0.52, c)
        draw_line(center + Vector2(0, r * 0.3), center + Vector2(0, r), c, 5.0)
    else:
        var pts: PackedVector2Array = PackedVector2Array([center + Vector2(0, -r), center + Vector2(r * 0.9, r * 0.35), center + Vector2(-r * 0.9, r * 0.35)])
        draw_colored_polygon(pts, c)
        circ(center + Vector2(-r * 0.42, r * 0.3), r * 0.46, c)
        circ(center + Vector2(r * 0.42, r * 0.3), r * 0.46, c)
        draw_line(center + Vector2(0, r * 0.4), center + Vector2(0, r), c, 5.0)

func _render_card(r: Rect2, card: int, face_up: bool, highlight: bool) -> void:
    rr(Rect2(r.position.x, r.position.y + 6.0, r.size.x, r.size.y), Color(0, 0, 0, 0.38), 14)
    if not face_up:
        rr(r, Color(0.62, 0.18, 0.22), 14)
        rr_outline(r, Color(1, 1, 1, 0.75), 14, 3)
        var inner: Rect2 = Rect2(r.position.x + 10.0, r.position.y + 10.0, r.size.x - 20.0, r.size.y - 20.0)
        rr_outline(inner, Color(0.98, 0.84, 0.42, 0.85), 10, 3)
        star(r.position + r.size * 0.5, 24.0, Color(0.98, 0.84, 0.42), 0.3)
        return
    rr(r, Color(0.99, 0.98, 0.95), 14)
    var edge: Color = Color(0.98, 0.84, 0.42) if highlight else Color(0.55, 0.55, 0.60)
    rr_outline(r, edge, 14, 5 if highlight else 3)
    var rank: int = card % 13
    var suit: int = int(card / 13)
    var c: Color = _suit_color(suit)
    var label: String = str(RANK_LABELS[rank]) + str(SUIT_LETTERS[suit])
    txt(label, r.position.x + 30.0, r.position.y + 36.0, 27, c, 56.0)
    txt(label, r.position.x + r.size.x - 30.0, r.position.y + r.size.y - 16.0, 27, c, 56.0)
    _draw_suit(r.position + r.size * 0.5, suit, 30.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.16, 0.48, 0.30), Color(0.08, 0.30, 0.18))
    for k in range(7):
        var lx: float = 40.0 + float(k) * 108.0
        circ(Vector2(lx, top_pad - 34.0), 12.0, Color(0.98, 0.88, 0.50, 0.75))
        circ(Vector2(lx, top_pad - 34.0), 22.0, Color(0.98, 0.88, 0.50, 0.20))
    txt("COLLECT A MELD AND A PAIR", W * 0.5, top_pad + 50.0, 38, Color.WHITE, W - 60.0)
    var card_y: float = top_pad + 84.0
    var mine_card: Rect2 = Rect2(40.0, card_y, 300.0, 76.0)
    var their_card: Rect2 = Rect2(380.0, card_y, 300.0, 76.0)
    rr(mine_card, Color(0.08, 0.34, 0.20, 0.97), 18)
    rr_outline(mine_card, Color(0.98, 0.84, 0.42) if phase != "rival" and state == "play" else Color(1, 1, 1, 0.45), 18, 5 if phase != "rival" else 3)
    txt("YOU - MELD %d" % meld_card_count(hand), 190.0, card_y + 50.0, 29, Color.WHITE, 280.0)
    rr(their_card, Color(0.40, 0.16, 0.16, 0.97), 18)
    rr_outline(their_card, Color(0.98, 0.84, 0.42) if phase == "rival" else Color(1, 1, 1, 0.45), 18, 5 if phase == "rival" else 3)
    txt("RIVAL - MELD %d" % meld_card_count(rival_hand), 530.0, card_y + 50.0, 29, Color.WHITE, 280.0)
    for i in range(rival_hand.size()):
        var rx: float = 92.0 + float(i) * 76.0
        _render_card(Rect2(rx, 318.0, 88.0, 126.0), 0, false, false)
    txt("RIVAL HAND", W * 0.5, 478.0, 24, Color(1, 1, 1, 0.80), 300.0)
    var deck_r: Rect2 = _deck_rect()
    _render_card(Rect2(deck_r.position.x + 6.0, deck_r.position.y - 6.0, CARD_W, CARD_H), 0, false, phase == "draw")
    _render_card(deck_r, 0, false, phase == "draw")
    txt("DECK %d" % deck.size(), deck_r.position.x + CARD_W * 0.5, deck_r.position.y + CARD_H + 36.0, 25, Color.WHITE, 160.0)
    var disc_r: Rect2 = _discard_rect()
    if discard_pile.size() > 1:
        var under: int = int(discard_pile[discard_pile.size() - 2])
        _render_card(Rect2(disc_r.position.x - 10.0, disc_r.position.y + 4.0, CARD_W, CARD_H), under, true, false)
    if not discard_pile.is_empty():
        _render_card(disc_r, int(discard_pile[discard_pile.size() - 1]), true, phase == "draw")
    txt("DISCARD", disc_r.position.x + CARD_W * 0.5, disc_r.position.y + CARD_H + 36.0, 25, Color.WHITE, 160.0)
    var sort_r: Rect2 = _sort_rect()
    rr(sort_r, Color(0.10, 0.30, 0.44, 0.97), 16)
    rr_outline(sort_r, Color(1, 1, 1, 0.60), 16, 3)
    txt("SORT HAND", W * 0.5, sort_r.position.y + 37.0, 27, Color.WHITE, 200.0)
    if state == "play" and phase == "draw":
        txt("TAP DECK OR DISCARD TO DRAW", W * 0.5, 838.0, 30, Color(0.99, 0.90, 0.60), 560.0)
    elif state == "play" and phase == "discard":
        txt("TAP A CARD TO DISCARD IT", W * 0.5, 838.0, 30, Color(0.99, 0.90, 0.60), 560.0)
    elif state == "play":
        txt("RIVAL IS PLAYING...", W * 0.5, 838.0, 30, Color.WHITE, 560.0)
    for i in range(hand.size()):
        var r: Rect2 = _hand_card_rect(i, hand.size())
        _render_card(r, int(hand[i]), true, int(hand[i]) == last_drawn and phase == "discard")
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.06, 0.24, 0.14, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Meld of 3 plus a pair wins. Simulated play only."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 100.0)

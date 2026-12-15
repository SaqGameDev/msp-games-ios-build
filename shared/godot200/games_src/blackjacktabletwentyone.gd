extends "res://scripts/game_base.gd"
## Blackjack Table Twenty-One - ten hands against the dealer.
## You start with 100 chips and bet a fixed 10 chips per hand.
## HIT for another card, STAND to hold. Dealer stands on all 17s.
## Blackjack pays 3-to-2, a normal win pays even money, a push
## returns your bet. Finish 10 hands with 160+ chips (or reach
## 200 early) to win; run out of chips and the table wins.
## Simulated play only.

const HANDS: int = 10
const BET: int = 10
const START_CHIPS: int = 100
const TARGET_CHIPS: int = 160
const EARLY_CHIPS: int = 200
const RANK_NAMES: Array = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]

var deck: Array = []
var player: Array = []
var dealer: Array = []
var chips: int = START_CHIPS
var hand_no: int = 1
var state: String = "play"
var result_text: String = ""
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var deal_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Blackjack Table Twenty-One", "tagline": "Beat the dealer, grow your stack!", "howto": ["10 hands, fixed bet of 10 chips each.", "HIT or STAND. Dealer stands on 17.", "Blackjack pays 3-to-2. Reach 160 chips to win.", "Simulated play only - no real-money gambling."], "bg": Color(0.07, 0.26, 0.18), "accent": Color(0.98, 0.78, 0.34), "accent2": Color(0.88, 0.34, 0.30)}

func start_game() -> void:
    chips = START_CHIPS
    hand_no = 1
    particles = []
    result_text = ""
    _deal_hand()
    if state == "play":
        msg = "Hand 1: bet 10 placed. HIT or STAND?"
        msg_t = 3.6
    _update_hud()

func suit_of(card: int) -> int:
    return card / 13

func rank_of(card: int) -> int:
    return card % 13 + 1

func is_red(card: int) -> bool:
    var s: int = suit_of(card)
    return s == 1 or s == 2

func hand_value(cards: Array) -> int:
    var total: int = 0
    var aces: int = 0
    for c in cards:
        var rank: int = rank_of(int(c))
        if rank == 1:
            aces += 1
            total += 11
        elif rank >= 11:
            total += 10
        else:
            total += rank
    while total > 21 and aces > 0:
        total -= 10
        aces -= 1
    return total

func is_blackjack(cards: Array) -> bool:
    return cards.size() == 2 and hand_value(cards) == 21

func is_bust(cards: Array) -> bool:
    return hand_value(cards) > 21

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("HAND %d/%d   CHIPS %d   TARGET %d" % [mini(hand_no, HANDS), HANDS, chips, TARGET_CHIPS])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _say(text: String) -> void:
    msg = text
    msg_t = 3.2

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-190.0, 190.0), rng.randf_range(-340.0, -80.0)), "t": 0.0, "col": col})

func _deal_hand() -> void:
    deck = []
    for i in range(52):
        deck.append(i)
    deck.shuffle()
    chips -= BET
    player = [int(deck.pop_back()), int(deck.pop_back())]
    dealer = [int(deck.pop_back()), int(deck.pop_back())]
    state = "play"
    result_text = ""
    deal_t = 0.45
    if is_blackjack(player) or is_blackjack(dealer):
        _resolve_hand()
    _update_hud()

func hit() -> bool:
    if state != "play":
        return false
    player.append(int(deck.pop_back()))
    deal_t = 0.3
    _sfx("click", 1.15)
    var value: int = hand_value(player)
    if value > 21:
        _resolve_hand()
    elif value == 21:
        _say("Twenty-one! Dealer plays...")
        _dealer_play()
    else:
        _say("You have %d. HIT or STAND?" % value)
    return true

func stand() -> bool:
    if state != "play":
        return false
    _sfx("click", 0.95)
    _dealer_play()
    return true

func _dealer_play() -> void:
    while hand_value(dealer) < 17 and deck.size() > 0:
        dealer.append(int(deck.pop_back()))
    _resolve_hand()

func _resolve_hand() -> void:
    if state == "reveal" or state == "over":
        return
    state = "reveal"
    var pv: int = hand_value(player)
    var dv: int = hand_value(dealer)
    var player_bj: bool = is_blackjack(player)
    var dealer_bj: bool = is_blackjack(dealer)
    if player_bj and dealer_bj:
        chips += BET
        result_text = "BOTH BLACKJACK - PUSH"
        _say("Both have blackjack. Bet returned.")
        _sfx("pop", 1.0)
        if ctx != null:
            ctx.add_score(25)
    elif player_bj:
        chips += BET + 15
        result_text = "BLACKJACK! +15"
        _say("Blackjack pays 3-to-2: +15 chips!")
        _sfx("coin", 1.25)
        _burst(Vector2(W * 0.5, 760.0), Color(0.98, 0.82, 0.40), 36)
        if ctx != null:
            ctx.add_score(150)
    elif dealer_bj:
        result_text = "DEALER BLACKJACK"
        _say("Dealer blackjack. Bet lost.")
        _sfx("bad", 0.9)
    elif pv > 21:
        result_text = "BUST AT %d" % pv
        _say("Bust at %d. Bet lost." % pv)
        _sfx("bad", 0.85)
    elif dv > 21:
        chips += BET * 2
        result_text = "DEALER BUSTS - YOU WIN +10"
        _say("Dealer busts at %d. You win 10!" % dv)
        _sfx("coin", 1.1)
        _burst(Vector2(W * 0.5, 760.0), Color(0.98, 0.82, 0.40), 24)
        if ctx != null:
            ctx.add_score(100)
    elif pv > dv:
        chips += BET * 2
        result_text = "%d BEATS %d - YOU WIN +10" % [pv, dv]
        _say("Your %d beats dealer's %d. +10!" % [pv, dv])
        _sfx("coin", 1.1)
        _burst(Vector2(W * 0.5, 760.0), Color(0.45, 0.95, 0.60), 24)
        if ctx != null:
            ctx.add_score(100)
    elif pv < dv:
        result_text = "%d LOSES TO %d" % [pv, dv]
        _say("Dealer's %d beats your %d. Bet lost." % [dv, pv])
        _sfx("bad", 0.9)
    else:
        chips += BET
        result_text = "PUSH AT %d" % pv
        _say("Push at %d. Bet returned." % pv)
        _sfx("pop", 1.0)
        if ctx != null:
            ctx.add_score(25)
    _update_hud()
    if chips >= EARLY_CHIPS:
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.add_score(300)
            ctx.end_game(true, "STACK DOUBLED - %d CHIPS!" % chips)
    elif chips <= 0:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "OUT OF CHIPS ON HAND %d" % hand_no)

func next_hand() -> bool:
    if state != "reveal":
        return false
    if hand_no >= HANDS:
        state = "over"
        if chips >= TARGET_CHIPS:
            _sfx("win")
            if ctx != null:
                ctx.add_score(300)
                ctx.end_game(true, "TABLE CHAMPION - %d CHIPS!" % chips)
        else:
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "FINISHED ON %d - NEEDED %d" % [chips, TARGET_CHIPS])
        return true
    hand_no += 1
    _deal_hand()
    if state == "play":
        _say("Hand %d: bet 10 placed. You have %d." % [hand_no, hand_value(player)])
    _update_hud()
    return true

func _hit_rect() -> Rect2:
    return Rect2(52.0, 1012.0, 292.0, 96.0)

func _stand_rect() -> Rect2:
    return Rect2(376.0, 1012.0, 292.0, 96.0)

func _next_rect() -> Rect2:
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
    if state == "play":
        if _hit_rect().grow(8.0).has_point(p):
            hit()
        elif _stand_rect().grow(8.0).has_point(p):
            stand()
    elif state == "reveal":
        if _next_rect().grow(8.0).has_point(p):
            next_hand()

func smoke_exercise() -> Dictionary:
    var bj: int = hand_value([0, 12])
    var soft: int = hand_value([0, 13, 8])
    var bust: bool = is_bust([9, 22, 4])
    var soft17: int = hand_value([0, 5])
    var ok: bool = bj == 21 and soft == 21 and bust and soft17 == 17
    ok = ok and is_blackjack([0, 12]) and not is_blackjack([0, 5, 4])
    return {"ok": ok, "blackjack": bj, "ace_ace_nine": soft, "bust": bust}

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

func _draw_card(rect: Rect2, card: int, face_up: bool) -> void:
    rr(Rect2(rect.position.x + 4.0, rect.position.y + 8.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.38), 14)
    if not face_up:
        rr(rect, Color(0.62, 0.18, 0.20), 14)
        rr(rect.grow(-8.0), Color(0.74, 0.24, 0.26), 10)
        rr_outline(rect, Color(0.95, 0.92, 0.88), 14, 3)
        for k in range(4):
            for j in range(3):
                var dx: float = rect.position.x + 24.0 + float(j) * 28.0
                var dy: float = rect.position.y + 28.0 + float(k) * 32.0
                var dia: PackedVector2Array = PackedVector2Array([Vector2(dx, dy - 10.0), Vector2(dx + 8.0, dy), Vector2(dx, dy + 10.0), Vector2(dx - 8.0, dy)])
                draw_colored_polygon(dia, Color(1, 1, 1, 0.35))
        star(rect.get_center(), 20.0, Color(0.98, 0.82, 0.40))
        return
    rr(rect, Color(0.99, 0.98, 0.95), 14)
    rr_outline(rect, Color(0.55, 0.58, 0.62), 14, 2)
    var suit: int = suit_of(card)
    var rank: int = rank_of(card)
    var col: Color = Color(0.82, 0.20, 0.22) if is_red(card) else Color(0.13, 0.15, 0.22)
    var label: String = str(RANK_NAMES[rank - 1])
    txt(label, rect.position.x + 23.0, rect.position.y + 38.0, 34, col, 46.0)
    _draw_suit(Vector2(rect.position.x + 23.0, rect.position.y + 62.0), 13.0, suit, col)
    txt(label, rect.position.x + rect.size.x - 23.0, rect.position.y + rect.size.y - 16.0, 34, col, 46.0)
    _draw_suit(Vector2(rect.position.x + rect.size.x - 23.0, rect.position.y + rect.size.y - 62.0), 13.0, suit, col)
    if rank >= 11:
        circ(rect.get_center(), 36.0, Color(0.98, 0.88, 0.62))
        ring(rect.get_center(), 36.0, Color(0.85, 0.62, 0.24), 5.0)
        txt(label, rect.get_center().x, rect.get_center().y + 24.0, 62, col, 84.0)
        _draw_suit(rect.get_center() + Vector2(0, 50.0), 15.0, suit, col)
    elif rank == 1:
        _draw_suit(rect.get_center(), 40.0, suit, col)
        star(rect.get_center() + Vector2(0, -56.0), 11.0, Color(0.98, 0.78, 0.32))
    else:
        _draw_suit(rect.get_center(), 32.0, suit, col)
        _draw_suit(rect.get_center() + Vector2(-29.0, -45.0), 13.0, suit, col)
        _draw_suit(rect.get_center() + Vector2(29.0, 45.0), 13.0, suit, col)

func _draw_hand(cards: Array, center_y: float, hide_hole: bool) -> void:
    var n: int = cards.size()
    if n == 0:
        return
    var step: float = 66.0
    if n > 5:
        step = 52.0
    var total_w: float = 108.0 + float(n - 1) * step
    var start_x: float = W * 0.5 - total_w * 0.5
    for i in range(n):
        var rect: Rect2 = Rect2(start_x + float(i) * step, center_y - 76.0, 108.0, 152.0)
        if deal_t > 0.0:
            rect.position.y -= deal_t * 90.0 * (1.0 - float(i) * 0.06)
        _draw_card(rect, int(cards[i]), not (hide_hole and i == 1))

func _draw_chip(c: Vector2, r: float, col: Color, label: String) -> void:
    circ(c + Vector2(3.0, 5.0), r, Color(0, 0, 0, 0.35))
    circ(c, r, col)
    for k in range(8):
        var ang: float = float(k) * TAU / 8.0 + 0.4
        circ(c + Vector2(cos(ang), sin(ang)) * r * 0.86, r * 0.16, Color.WHITE)
    ring(c, r * 0.66, Color(1, 1, 1, 0.85), 4.0)
    txt(label, c.x, c.y + r * 0.34, int(r * 0.85), Color.WHITE, r * 1.5)

func _value_badge(c: Vector2, text: String, good: bool) -> void:
    var rect: Rect2 = Rect2(c.x - 62.0, c.y - 30.0, 124.0, 60.0)
    rr(Rect2(rect.position.x, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 16)
    rr(rect, Color(0.30, 0.72, 0.42) if good else Color(0.10, 0.30, 0.20), 16)
    rr_outline(rect, Color(0.98, 0.82, 0.44), 16, 4)
    txt(text, c.x, c.y + 15.0, 38, Color.WHITE, 118.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.13, 0.44, 0.30), Color(0.05, 0.22, 0.15))
    var felt: Rect2 = Rect2(14.0, top_pad + 40.0, W - 28.0, H - top_pad - 158.0)
    rr(Rect2(felt.position.x, felt.position.y + 8.0, felt.size.x, felt.size.y), Color(0, 0, 0, 0.35), 34)
    rr(felt, Color(0.09, 0.50, 0.32), 34)
    rr_outline(felt, Color(0.48, 0.33, 0.20), 34, 10)
    draw_arc(Vector2(W * 0.5, 640.0), 300.0, PI * 0.15, PI * 0.85, 48, Color(1, 1, 1, 0.18), 5.0, true)
    draw_arc(Vector2(W * 0.5, 640.0), 252.0, PI * 0.15, PI * 0.85, 48, Color(0.98, 0.82, 0.44, 0.30), 4.0, true)
    txt("BLACKJACK PAYS 3 TO 2", W * 0.5, top_pad + 88.0, 36, Color(0.99, 0.93, 0.78), W - 90.0)
    txt("DEALER STANDS ON ALL 17s", W * 0.5, top_pad + 126.0, 27, Color(0.88, 0.98, 0.90), W - 120.0)
    for k in range(HANDS):
        var px: float = W * 0.5 + (float(k) - 4.5) * 52.0
        var done: bool = k < hand_no - 1 or (k == hand_no - 1 and state != "play")
        circ(Vector2(px, top_pad + 162.0), 17.0, Color(0.98, 0.78, 0.34) if done else Color(1, 1, 1, 0.22))
        txt(str(k + 1), px, top_pad + 171.0, 24, Color(0.30, 0.22, 0.08) if done else Color(1, 1, 1, 0.65), 36.0)
    var hide: bool = state == "play"
    txt("DEALER", W * 0.5, 372.0, 30, Color(0.88, 0.98, 0.90), 240.0)
    _draw_hand(dealer, 472.0, hide)
    if dealer.size() > 0:
        if hide:
            var shown: int = hand_value([int(dealer[0])])
            _value_badge(Vector2(W * 0.5 + 190.0, 472.0), str(shown) + " + ?", false)
        else:
            var dv: int = hand_value(dealer)
            _value_badge(Vector2(W * 0.5 + 190.0, 472.0), str(dv), dv <= 21 and dv >= 17)
    _draw_chip(Vector2(W * 0.5, 636.0), 44.0, Color(0.22, 0.42, 0.85), "10")
    txt("BET", W * 0.5, 712.0, 26, Color(0.88, 0.98, 0.90), 120.0)
    _draw_chip(Vector2(88.0, 636.0), 34.0, Color(0.85, 0.28, 0.26), "25")
    _draw_chip(Vector2(88.0, 624.0), 34.0, Color(0.16, 0.16, 0.18), "100")
    _draw_chip(Vector2(W - 88.0, 636.0), 34.0, Color(0.30, 0.72, 0.42), "25")
    _draw_chip(Vector2(W - 88.0, 624.0), 34.0, Color(0.55, 0.34, 0.80), "50")
    var stack_panel: Rect2 = Rect2(W * 0.5 - 170.0, 724.0, 340.0, 58.0)
    rr(stack_panel, Color(0, 0, 0, 0.32), 16)
    rr_outline(stack_panel, Color(0.98, 0.82, 0.44, 0.80), 16, 3)
    txt("YOUR STACK: %d CHIPS" % chips, W * 0.5, stack_panel.get_center().y + 12.0, 32, Color(0.99, 0.93, 0.78), 330.0)
    txt("YOU", W * 0.5, 824.0, 30, Color(0.88, 0.98, 0.90), 240.0)
    _draw_hand(player, 924.0, false)
    if player.size() > 0:
        var pv: int = hand_value(player)
        _value_badge(Vector2(W * 0.5 + 190.0, 924.0), str(pv), pv == 21)
    if state != "play" and result_text != "":
        var banner: Rect2 = Rect2(70.0, 788.0, W - 140.0, 56.0)
        rr(Rect2(banner.position.x, banner.position.y + 6.0, banner.size.x, banner.size.y), Color(0, 0, 0, 0.35), 18)
        rr(banner, Color(0.98, 0.78, 0.34), 18)
        rr_outline(banner, Color.WHITE, 18, 4)
        txt(result_text, W * 0.5, banner.get_center().y + 14.0, 36, Color(0.32, 0.22, 0.06), W - 170.0)
    if state == "play":
        var hb: Rect2 = _hit_rect()
        rr(Rect2(hb.position.x, hb.position.y + 8.0, hb.size.x, hb.size.y), Color(0, 0, 0, 0.40), 26)
        rr(hb, Color(0.30, 0.72, 0.42), 26)
        rr_outline(hb, Color.WHITE, 26, 5)
        txt("HIT", hb.get_center().x, hb.get_center().y + 18.0, 50, Color.WHITE, 260.0)
        var sb: Rect2 = _stand_rect()
        rr(Rect2(sb.position.x, sb.position.y + 8.0, sb.size.x, sb.size.y), Color(0, 0, 0, 0.40), 26)
        rr(sb, Color(0.85, 0.32, 0.28), 26)
        rr_outline(sb, Color.WHITE, 26, 5)
        txt("STAND", sb.get_center().x, sb.get_center().y + 18.0, 50, Color.WHITE, 260.0)
    elif state == "reveal":
        var nb: Rect2 = _next_rect()
        rr(Rect2(nb.position.x, nb.position.y + 8.0, nb.size.x, nb.size.y), Color(0, 0, 0, 0.40), 26)
        rr(nb, Color(0.22, 0.50, 0.85), 26)
        rr_outline(nb, Color.WHITE, 26, 5)
        var nlabel: String = "FINISH" if hand_no >= HANDS else "NEXT HAND"
        txt(nlabel, nb.get_center().x, nb.get_center().y + 17.0, 46, Color.WHITE, 340.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.04, 0.18, 0.12, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Simulated play only - no real-money gambling."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 100.0)

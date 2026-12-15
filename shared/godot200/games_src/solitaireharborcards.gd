extends "res://scripts/game_base.gd"
## Solitaire Harbor Cards - Klondike-lite patience by the docks.
## 52 cards, 7 tableau columns, stock/waste top-left, 4 foundations
## top-right. Tap the stock to draw one card to the waste; when the
## stock runs out, tap it again to recycle the waste (score penalty).
## Tap a face-up card or stack to select it, then tap a destination
## column or foundation. Tableau builds down in alternating colours,
## Kings fill empty columns, foundations build up in suit from Aces.
## Tapping a selected single card again tries an auto-move to a
## foundation. Get all 52 cards home to win.

const CW: float = 88.0
const CH: float = 124.0
const RANK_NAMES: Array = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]

var stock: Array = []
var waste: Array = []
var foundations: Array = [[], [], [], []]
var tableau: Array = [[], [], [], [], [], [], []]
var up: Array = [[], [], [], [], [], [], []]
var sel_kind: String = ""
var sel_col: int = -1
var sel_idx: int = -1
var moves: int = 0
var recycles: int = 0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Solitaire Harbor Cards", "tagline": "Klondike patience down by the docks!", "howto": ["Tap the stock to draw a card to the waste.", "Tap a card, then tap where it should go.", "Tableau: down in alternating colours. Kings fill gaps.", "Build all 4 foundations Ace to King to win."], "bg": Color(0.05, 0.20, 0.24), "accent": Color(0.98, 0.76, 0.34), "accent2": Color(0.36, 0.84, 0.78)}

func start_game() -> void:
    stock = []
    waste = []
    foundations = [[], [], [], []]
    tableau = [[], [], [], [], [], [], []]
    up = [[], [], [], [], [], [], []]
    sel_kind = ""
    sel_col = -1
    sel_idx = -1
    moves = 0
    recycles = 0
    state = "play"
    particles = []
    var deck: Array = []
    for i in range(52):
        deck.append(i)
    deck.shuffle()
    for col in range(7):
        for k in range(col + 1):
            tableau[col].append(int(deck.pop_back()))
            up[col].append(k == col)
    stock = deck
    msg = "Tap the stock, build down in alternating colours."
    msg_t = 3.6
    _update_hud()

func suit_of(card: int) -> int:
    return card / 13

func rank_of(card: int) -> int:
    return card % 13 + 1

func is_red(card: int) -> bool:
    var s: int = suit_of(card)
    return s == 1 or s == 2

func foundation_total() -> int:
    var total: int = 0
    for f in range(4):
        total += foundations[f].size()
    return total

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("HOME %d/52   MOVES %d   PASSES %d" % [foundation_total(), moves, recycles])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _say(text: String) -> void:
    msg = text
    msg_t = 2.8

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-320.0, -70.0)), "t": 0.0, "col": col})

func _col_x(col: int) -> float:
    return 25.0 + float(col) * 97.0

func _top_y() -> float:
    return top_pad + 62.0

func _tab_y() -> float:
    return top_pad + 226.0

func _stock_rect() -> Rect2:
    return Rect2(_col_x(0), _top_y(), CW, CH)

func _waste_rect() -> Rect2:
    return Rect2(_col_x(1), _top_y(), CW, CH)

func _found_rect(f: int) -> Rect2:
    return Rect2(_col_x(3 + f), _top_y(), CW, CH)

func _giveup_rect() -> Rect2:
    return Rect2(_col_x(2) + 2.0, _top_y() + 74.0, CW - 4.0, 46.0)

func _col_offset(col: int) -> float:
    var n: int = tableau[col].size()
    if n <= 1:
        return 36.0
    var room: float = (H - 150.0) - _tab_y() - CH
    var fit: float = room / float(n - 1)
    return clampf(fit, 17.0, 36.0)

func _card_rect(col: int, idx: int) -> Rect2:
    var off: float = _col_offset(col)
    return Rect2(_col_x(col), _tab_y() + float(idx) * off, CW, CH)

func _clear_sel() -> void:
    sel_kind = ""
    sel_col = -1
    sel_idx = -1

func _selected_cards() -> Array:
    var cards: Array = []
    if sel_kind == "waste" and waste.size() > 0:
        cards.append(int(waste[waste.size() - 1]))
    elif sel_kind == "tab" and sel_col >= 0 and sel_idx >= 0:
        for i in range(sel_idx, tableau[sel_col].size()):
            cards.append(int(tableau[sel_col][i]))
    return cards

func _remove_selected() -> void:
    if sel_kind == "waste":
        waste.pop_back()
    elif sel_kind == "tab":
        var col: int = sel_col
        while tableau[col].size() > sel_idx:
            tableau[col].pop_back()
            up[col].pop_back()
        if tableau[col].size() > 0 and not bool(up[col][up[col].size() - 1]):
            up[col][up[col].size() - 1] = true
            _sfx("pop", 1.25)
            if ctx != null:
                ctx.add_score(10)
            _say("A hidden card flips face-up! +10")
    _clear_sel()

func can_place_tableau(card: int, col: int) -> bool:
    if tableau[col].size() == 0:
        return rank_of(card) == 13
    var top_card: int = int(tableau[col][tableau[col].size() - 1])
    if not bool(up[col][up[col].size() - 1]):
        return false
    return rank_of(card) == rank_of(top_card) - 1 and is_red(card) != is_red(top_card)

func can_place_foundation(card: int, f: int) -> bool:
    if foundations[f].size() == 0:
        return rank_of(card) == 1
    var top_card: int = int(foundations[f][foundations[f].size() - 1])
    return suit_of(card) == suit_of(top_card) and rank_of(card) == rank_of(top_card) + 1

func try_move_to_tableau(col: int) -> bool:
    var cards: Array = _selected_cards()
    if cards.size() == 0:
        return false
    if sel_kind == "tab" and sel_col == col:
        return false
    if not can_place_tableau(int(cards[0]), col):
        _sfx("bad", 0.9)
        _say("Tableau builds down in alternating colours.")
        return false
    _remove_selected()
    for c in cards:
        tableau[col].append(int(c))
        up[col].append(true)
    moves += 1
    _sfx("click", 1.1)
    if ctx != null:
        ctx.add_score(5)
    _update_hud()
    return true

func try_move_to_foundation(f: int) -> bool:
    var cards: Array = _selected_cards()
    if cards.size() != 1:
        if cards.size() > 1:
            _say("Only the top card can go home.")
        return false
    var card: int = int(cards[0])
    if not can_place_foundation(card, f):
        _sfx("bad", 0.9)
        _say("Foundations build up in suit from the Ace.")
        return false
    _remove_selected()
    foundations[f].append(card)
    moves += 1
    _sfx("coin", 1.1)
    var rect: Rect2 = _found_rect(f)
    _burst(rect.get_center(), Color(0.98, 0.82, 0.40), 20)
    if ctx != null:
        ctx.add_score(15)
    _update_hud()
    if foundation_total() >= 52:
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.add_score(500)
            ctx.end_game(true, "ALL 52 CARDS HOME IN %d MOVES!" % moves)
    else:
        _say("%s goes home! %d of 52." % [str(RANK_NAMES[rank_of(card) - 1]), foundation_total()])
    return true

func auto_move_foundation() -> bool:
    for f in range(4):
        var cards: Array = _selected_cards()
        if cards.size() == 1 and can_place_foundation(int(cards[0]), f):
            return try_move_to_foundation(f)
    _sfx("bad", 0.85)
    _say("No foundation move for that card yet.")
    return false

func draw_stock() -> bool:
    if state != "play":
        return false
    _clear_sel()
    if stock.size() > 0:
        waste.append(int(stock.pop_back()))
        moves += 1
        _sfx("click", 1.0)
        _update_hud()
        return true
    if waste.size() > 0:
        var flipped: Array = []
        for i in range(waste.size() - 1, -1, -1):
            flipped.append(int(waste[i]))
        stock = flipped
        waste = []
        recycles += 1
        moves += 1
        _sfx("pop", 0.8)
        if ctx != null:
            ctx.add_score(-20)
        _say("Waste recycled into the stock. Pass %d, -20." % recycles)
        _update_hud()
        return true
    _say("Stock and waste are both empty.")
    return false

func select_waste() -> bool:
    if waste.size() == 0:
        return false
    sel_kind = "waste"
    sel_col = -1
    sel_idx = -1
    _sfx("click", 1.2)
    return true

func select_tableau(col: int, idx: int) -> bool:
    if col < 0 or col > 6 or idx < 0 or idx >= tableau[col].size():
        return false
    if not bool(up[col][idx]):
        return false
    sel_kind = "tab"
    sel_col = col
    sel_idx = idx
    _sfx("click", 1.2)
    return true

func give_up() -> void:
    if state != "play":
        return
    state = "over"
    _sfx("lose")
    if ctx != null:
        ctx.end_game(false, "SAILED AWAY WITH %d/52 HOME" % foundation_total())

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
        if float(d["t"]) < 0.9:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if not is_press(event):
        return
    var p: Vector2 = press_pos(event)
    if _giveup_rect().grow(6.0).has_point(p):
        give_up()
        return
    if _stock_rect().grow(5.0).has_point(p):
        draw_stock()
        return
    if _waste_rect().grow(5.0).has_point(p):
        if sel_kind == "waste":
            auto_move_foundation()
        elif waste.size() > 0:
            select_waste()
        return
    for f in range(4):
        if _found_rect(f).grow(5.0).has_point(p):
            if sel_kind != "":
                try_move_to_foundation(f)
            else:
                _say("Select a card first, then tap a foundation.")
            return
    for col in range(7):
        var n: int = tableau[col].size()
        if n == 0:
            var empty_rect: Rect2 = Rect2(_col_x(col), _tab_y(), CW, CH)
            if empty_rect.grow(5.0).has_point(p):
                if sel_kind != "":
                    try_move_to_tableau(col)
                else:
                    _say("Only a King can fill an empty column.")
                return
            continue
        for idx in range(n - 1, -1, -1):
            if _card_rect(col, idx).has_point(p):
                if sel_kind == "tab" and sel_col == col and sel_idx == idx:
                    if idx == n - 1:
                        auto_move_foundation()
                    else:
                        _clear_sel()
                        _sfx("click", 0.9)
                    return
                if sel_kind != "" and not (sel_kind == "tab" and sel_col == col):
                    if try_move_to_tableau(col):
                        return
                    if bool(up[col][idx]):
                        select_tableau(col, idx)
                    return
                if bool(up[col][idx]):
                    select_tableau(col, idx)
                else:
                    _say("That card is still face-down.")
                return
    _clear_sel()

func smoke_exercise() -> Dictionary:
    state = "play"
    foundations = [[], [], [], []]
    waste = [0]
    stock = []
    _clear_sel()
    var picked: bool = select_waste()
    var moved: bool = try_move_to_foundation(0)
    var home_after_ace: int = foundation_total()
    waste = [5]
    select_waste()
    var illegal: bool = try_move_to_foundation(0)
    var home_after_illegal: int = foundation_total()
    _clear_sel()
    var ok: bool = picked and moved and home_after_ace == 1 and not illegal and home_after_illegal == 1
    return {"ok": ok, "home": home_after_illegal, "illegal_rejected": not illegal}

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

func _draw_card(rect: Rect2, card: int, face_up: bool, selected: bool) -> void:
    rr(Rect2(rect.position.x + 3.0, rect.position.y + 6.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 12)
    if selected:
        var pulse: float = 0.65 + sin(time * 8.0) * 0.30
        rr(rect.grow(6.0), Color(0.98, 0.82, 0.36, pulse), 16)
    if not face_up:
        rr(rect, Color(0.10, 0.30, 0.52), 12)
        rr(rect.grow(-7.0), Color(0.14, 0.42, 0.66), 9)
        rr_outline(rect, Color(0.92, 0.96, 1.0), 12, 3)
        for k in range(3):
            var wy: float = rect.position.y + 34.0 + float(k) * 28.0
            for j in range(3):
                var wx: float = rect.position.x + 20.0 + float(j) * 24.0
                draw_arc(Vector2(wx, wy), 11.0, PI * 0.08, PI * 0.92, 16, Color(0.65, 0.90, 0.95, 0.85), 4.0, true)
        star(rect.get_center() + Vector2(0, -6.0), 17.0, Color(0.98, 0.82, 0.40))
        return
    rr(rect, Color(0.99, 0.98, 0.95), 12)
    rr_outline(rect, Color(0.55, 0.58, 0.62) if not selected else Color(0.98, 0.76, 0.24), 12, 4 if selected else 2)
    var suit: int = suit_of(card)
    var rank: int = rank_of(card)
    var col: Color = Color(0.82, 0.20, 0.22) if is_red(card) else Color(0.13, 0.15, 0.22)
    var label: String = str(RANK_NAMES[rank - 1])
    txt(label, rect.position.x + 19.0, rect.position.y + 30.0, 27, col, 38.0)
    _draw_suit(Vector2(rect.position.x + 19.0, rect.position.y + 50.0), 10.0, suit, col)
    txt(label, rect.position.x + rect.size.x - 19.0, rect.position.y + rect.size.y - 12.0, 27, col, 38.0)
    _draw_suit(Vector2(rect.position.x + rect.size.x - 19.0, rect.position.y + rect.size.y - 50.0), 10.0, suit, col)
    if rank >= 11:
        circ(rect.get_center(), 30.0, Color(0.98, 0.88, 0.62))
        ring(rect.get_center(), 30.0, Color(0.85, 0.62, 0.24), 4.0)
        txt(label, rect.get_center().x, rect.get_center().y + 20.0, 52, col, 70.0)
        _draw_suit(rect.get_center() + Vector2(0, 40.0), 13.0, suit, col)
    elif rank == 1:
        _draw_suit(rect.get_center(), 34.0, suit, col)
        star(rect.get_center() + Vector2(0, -46.0), 9.0, Color(0.98, 0.78, 0.32))
    else:
        _draw_suit(rect.get_center(), 27.0, suit, col)
        _draw_suit(rect.get_center() + Vector2(-24.0, -38.0), 11.0, suit, col)
        _draw_suit(rect.get_center() + Vector2(24.0, 38.0), 11.0, suit, col)

func _draw_slot(rect: Rect2, label: String) -> void:
    rr(rect, Color(0, 0, 0, 0.22), 12)
    rr_outline(rect, Color(1, 1, 1, 0.38), 12, 3)
    txt(label, rect.get_center().x, rect.get_center().y + 16.0, 42, Color(1, 1, 1, 0.40), 80.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.10, 0.38, 0.42), Color(0.04, 0.16, 0.22))
    for k in range(26):
        var sx: float = fmod(float(k) * 173.0, W)
        var sy: float = top_pad + fmod(float(k) * 97.0, 90.0)
        circ(Vector2(sx, sy), 2.4, Color(1, 1, 1, 0.45))
    circ(Vector2(W - 74.0, top_pad + 34.0), 27.0, Color(0.98, 0.94, 0.80))
    circ(Vector2(W - 86.0, top_pad + 26.0), 23.0, Color(0.10, 0.38, 0.42))
    var felt: Rect2 = Rect2(12.0, _top_y() - 14.0, W - 24.0, H - _top_y() - 112.0)
    rr(Rect2(felt.position.x, felt.position.y + 8.0, felt.size.x, felt.size.y), Color(0, 0, 0, 0.35), 26)
    rr(felt, Color(0.08, 0.42, 0.38), 26)
    rr_outline(felt, Color(0.55, 0.38, 0.22), 26, 8)
    for k in range(7):
        var wy: float = H - 168.0 + float(k % 2) * 16.0
        var wx: float = 60.0 + float(k) * 100.0
        draw_arc(Vector2(wx, wy), 34.0, PI * 0.08, PI * 0.92, 20, Color(0.55, 0.90, 0.92, 0.30), 5.0, true)
    txt("STOCK", _stock_rect().get_center().x, _top_y() - 18.0, 22, Color(0.85, 0.96, 0.95), 90.0)
    txt("WASTE", _waste_rect().get_center().x, _top_y() - 18.0, 22, Color(0.85, 0.96, 0.95), 90.0)
    txt("FOUNDATIONS", _col_x(3) + 189.0, _top_y() - 18.0, 22, Color(0.85, 0.96, 0.95), 300.0)
    if stock.size() > 0:
        _draw_card(_stock_rect(), 0, false, false)
        circ(Vector2(_stock_rect().position.x + CW - 8.0, _stock_rect().position.y + 8.0), 19.0, Color(0.98, 0.76, 0.34))
        txt(str(stock.size()), _stock_rect().position.x + CW - 8.0, _stock_rect().position.y + 17.0, 24, Color(0.25, 0.18, 0.08), 40.0)
    else:
        _draw_slot(_stock_rect(), "R")
        txt("RECYCLE", _stock_rect().get_center().x, _stock_rect().get_center().y + 44.0, 20, Color(1, 1, 1, 0.55), 86.0)
    if waste.size() > 1:
        var under: Rect2 = Rect2(_waste_rect().position.x - 7.0, _waste_rect().position.y + 4.0, CW, CH)
        _draw_card(under, int(waste[waste.size() - 2]), true, false)
    if waste.size() > 0:
        _draw_card(_waste_rect(), int(waste[waste.size() - 1]), true, sel_kind == "waste")
    else:
        _draw_slot(_waste_rect(), "-")
    var anchor_c: Vector2 = Vector2(_col_x(2) + CW * 0.5, _top_y() + 34.0)
    ring(anchor_c + Vector2(0, -16.0), 11.0, Color(0.98, 0.82, 0.44), 6.0)
    draw_line(anchor_c + Vector2(0, -6.0), anchor_c + Vector2(0, 26.0), Color(0.98, 0.82, 0.44), 7.0)
    draw_line(anchor_c + Vector2(-22.0, 2.0), anchor_c + Vector2(22.0, 2.0), Color(0.98, 0.82, 0.44), 6.0)
    draw_arc(anchor_c + Vector2(0, 8.0), 25.0, PI * 0.12, PI * 0.88, 24, Color(0.98, 0.82, 0.44), 7.0, true)
    var gb: Rect2 = _giveup_rect()
    rr(Rect2(gb.position.x, gb.position.y + 5.0, gb.size.x, gb.size.y), Color(0, 0, 0, 0.35), 14)
    rr(gb, Color(0.62, 0.30, 0.28), 14)
    rr_outline(gb, Color(1, 1, 1, 0.75), 14, 3)
    txt("GIVE UP", gb.get_center().x, gb.get_center().y + 9.0, 23, Color.WHITE, 86.0)
    for f in range(4):
        var fr: Rect2 = _found_rect(f)
        if foundations[f].size() > 0:
            _draw_card(fr, int(foundations[f][foundations[f].size() - 1]), true, false)
            circ(Vector2(fr.position.x + CW - 8.0, fr.position.y + 8.0), 17.0, Color(0.36, 0.84, 0.60))
            txt(str(foundations[f].size()), fr.position.x + CW - 8.0, fr.position.y + 16.0, 22, Color.WHITE, 36.0)
        else:
            _draw_slot(fr, "A")
            _draw_suit(fr.get_center() + Vector2(0, 38.0), 14.0, f, Color(1, 1, 1, 0.35))
    for col in range(7):
        var n: int = tableau[col].size()
        if n == 0:
            _draw_slot(Rect2(_col_x(col), _tab_y(), CW, CH), "K")
            continue
        for idx in range(n):
            var is_sel: bool = sel_kind == "tab" and sel_col == col and idx >= sel_idx
            _draw_card(_card_rect(col, idx), int(tableau[col][idx]), bool(up[col][idx]), is_sel)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.04, 0.12, 0.16, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Tap a card, then tap its destination."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 100.0)

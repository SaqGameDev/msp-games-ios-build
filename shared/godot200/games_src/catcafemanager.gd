extends "res://scripts/game_base.gd"
## Cat Cafe Manager - portrait management-lite. Each customer arrives
## wishing for a cat personality: QUIET, PLAYFUL, SLEEPY or CUDDLY.
## The four cafe cats wear personality labels that reshuffle for every
## customer. Tap the cat matching the wish to seat the customer.
## Seat 10 customers to win; a wrong cat or an empty patience bar is
## a strike, and 3 strikes loses.

const GOAL: int = 10
const MAX_STRIKES: int = 3
const PERSONALITIES: Array = ["QUIET", "PLAYFUL", "SLEEPY", "CUDDLY"]
const PERS_COLS: Array = [Color(0.55, 0.72, 0.96), Color(0.98, 0.62, 0.34), Color(0.72, 0.62, 0.96), Color(0.96, 0.55, 0.68)]
const CAT_NAMES: Array = ["MISO", "PEPPER", "BISCUIT", "NOODLE"]
const CAT_COLS: Array = [Color(0.96, 0.68, 0.38), Color(0.36, 0.34, 0.40), Color(0.97, 0.90, 0.78), Color(0.82, 0.62, 0.46)]
const SKINS: Array = [Color(0.98, 0.80, 0.64), Color(0.88, 0.64, 0.46), Color(0.66, 0.44, 0.30), Color(0.99, 0.86, 0.72)]
const HAIRS: Array = [Color(0.28, 0.20, 0.16), Color(0.55, 0.34, 0.20), Color(0.85, 0.66, 0.36), Color(0.40, 0.30, 0.55)]
const SHIRTS: Array = [Color(0.42, 0.72, 0.62), Color(0.92, 0.52, 0.48), Color(0.48, 0.62, 0.94), Color(0.96, 0.78, 0.38)]

var cats: Array = [0, 1, 2, 3]
var wish: int = 0
var seated: int = 0
var strikes: int = 0
var patience: float = 12.0
var patience_max: float = 12.0
var cust_skin: int = 0
var cust_hair: int = 0
var cust_shirt: int = 0
var happy_cat: int = -1
var happy_t: float = 0.0
var shake_cat: int = -1
var shake_t: float = 0.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Cat Cafe Manager",
        "tagline": "Match every guest with their purr-fect cat!",
        "howto": ["Each customer wishes for a cat personality.",
            "Cats wear QUIET, PLAYFUL, SLEEPY or CUDDLY labels.",
            "Tap the cat matching the wish to seat the guest.",
            "Seat 10 guests to win. 3 strikes loses."],
        "bg": Color(0.55, 0.40, 0.34), "accent": Color(0.96, 0.55, 0.68),
        "accent2": Color(0.98, 0.78, 0.38)}

func start_game() -> void:
    seated = 0
    strikes = 0
    happy_cat = -1
    happy_t = 0.0
    shake_cat = -1
    shake_t = 0.0
    state = "play"
    particles = []
    _new_customer()
    msg = "A guest arrived! Tap the cat matching their wish."
    msg_t = 3.6
    _update_hud()

func _new_customer() -> void:
    cats = [0, 1, 2, 3]
    cats.shuffle()
    wish = rng.randi_range(0, 3)
    cust_skin = rng.randi_range(0, 3)
    cust_hair = rng.randi_range(0, 3)
    cust_shirt = rng.randi_range(0, 3)
    patience_max = maxf(8.0, 12.5 - float(seated) * 0.4)
    patience = patience_max

func _cat_rect(i: int) -> Rect2:
    var cw: float = (W - 72.0 - 20.0) * 0.5
    var ch: float = 356.0
    var x: float = 36.0 + float(i % 2) * (cw + 20.0)
    var y: float = top_pad + 262.0 + float(i / 2) * (ch + 20.0)
    return Rect2(x, y, cw, ch)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("SEATED %d/%d   STRIKES %d/%d" % [seated, GOAL, strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170, 170), rng.randf_range(-310, -80)), "t": 0.0, "col": col})

func _strike(why: String) -> void:
    strikes += 1
    _sfx("bad", 0.9)
    msg = why + " Strike %d/%d" % [strikes, MAX_STRIKES]
    msg_t = 3.0
    _update_hud()
    if strikes >= MAX_STRIKES and state == "play":
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "CAFE CLOSED - %d GUESTS SEATED" % seated)

func choose_cat(i: int) -> bool:
    if state != "play" or i < 0 or i > 3:
        return false
    var rect: Rect2 = _cat_rect(i)
    if int(cats[i]) != wish:
        shake_cat = i
        shake_t = 0.7
        var wish_name: String = str(PERSONALITIES[wish])
        var cat_pers: String = str(PERSONALITIES[int(cats[i])])
        _burst(rect.get_center(), Color(0.94, 0.52, 0.30), 14)
        _strike("That cat is %s - guest wanted %s!" % [cat_pers, wish_name])
        if state == "play":
            _new_customer()
        return false
    seated += 1
    happy_cat = i
    happy_t = 1.4
    var gained: int = 120 + int(patience) * 5
    if ctx != null:
        ctx.add_score(gained)
    _sfx("good", 1.0 + float(mini(seated, 9)) * 0.04)
    var pcol: Color = PERS_COLS[wish]
    _burst(rect.get_center() + Vector2(0, -60), pcol, 18)
    _burst(rect.get_center() + Vector2(0, -60), Color(0.99, 0.88, 0.55), 10)
    var cat_name: String = str(CAT_NAMES[i])
    var wish_name2: String = str(PERSONALITIES[wish])
    msg = "Purr-fect! %s is %s. +%d  (%d/%d)" % [cat_name, wish_name2, gained, seated, GOAL]
    msg_t = 2.8
    _update_hud()
    if seated >= GOAL:
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.add_score(400)
            ctx.end_game(true, "FULL HOUSE - %d HAPPY GUESTS!" % seated)
        return true
    _new_customer()
    return true

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if happy_t > 0.0:
        happy_t -= delta
    if state == "play":
        patience -= delta
        if patience <= 0.0:
            _strike("The guest gave up waiting!")
            if state == "play":
                _new_customer()
    var kept: Array = []
    for p in particles:
        var pd: Dictionary = p
        pd["t"] = float(pd["t"]) + delta
        var vel: Vector2 = pd["vel"]
        vel.y += 520.0 * delta
        pd["vel"] = vel
        var pos: Vector2 = pd["pos"]
        pd["pos"] = pos + vel * delta
        if float(pd["t"]) < 0.9:
            kept.append(pd)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        for i in range(4):
            if _cat_rect(i).grow(4.0).has_point(p):
                choose_cat(i)
                return

func smoke_exercise() -> Dictionary:
    var before: int = seated
    cats = [0, 1, 2, 3]
    wish = 2
    patience = 99.0
    patience_max = 99.0
    var ok_pick: bool = choose_cat(2)
    return {"ok": ok_pick and seated > before, "seated": seated, "strikes": strikes}

func _draw_heart(p: Vector2, s: float, col: Color) -> void:
    circ(p + Vector2(-s * 0.42, -s * 0.22), s * 0.48, col)
    circ(p + Vector2(s * 0.42, -s * 0.22), s * 0.48, col)
    var tri: PackedVector2Array = PackedVector2Array([p + Vector2(-s * 0.86, -s * 0.05), p + Vector2(s * 0.86, -s * 0.05), p + Vector2(0, s * 0.95)])
    draw_colored_polygon(tri, col)

func _draw_pers_icon(pers: int, c: Vector2, s: float) -> void:
    if pers == 0:
        circ(c, s, Color(0.99, 0.90, 0.60))
        circ(c + Vector2(s * 0.45, -s * 0.3), s * 0.82, Color(0.99, 0.97, 0.92))
        star(c + Vector2(s * 1.15, -s * 0.8), s * 0.42, Color(0.99, 0.82, 0.40))
    elif pers == 1:
        circ(c, s, Color(0.94, 0.48, 0.42))
        draw_arc(c, s * 0.72, 0.4, PI * 1.5, 24, Color.WHITE, 5.0, true)
        draw_arc(c, s * 0.4, PI * 0.9, PI * 2.1, 20, Color(0.99, 0.85, 0.45), 5.0, true)
        circ(c + Vector2(-s * 0.35, -s * 0.4), s * 0.22, Color(1, 1, 1, 0.9))
    elif pers == 2:
        txt("Z", c.x - s * 0.5, c.y + s * 0.5, int(s * 1.5), Color(0.55, 0.48, 0.85), s * 2.0)
        txt("z", c.x + s * 0.55, c.y - s * 0.35, int(s * 1.1), Color(0.72, 0.62, 0.96), s * 1.6)
        txt("z", c.x + s * 1.1, c.y - s * 1.0, int(s * 0.8), Color(0.85, 0.78, 1.0), s * 1.2)
    else:
        _draw_heart(c, s * 1.05, Color(0.96, 0.45, 0.58))
        circ(c + Vector2(-s * 0.35, -s * 0.4), s * 0.2, Color(1, 1, 1, 0.85))

func _draw_cat(center: Vector2, i: int) -> void:
    var col: Color = CAT_COLS[i]
    var pers: int = int(cats[i])
    var bob: float = sin(time * 2.6 + float(i) * 1.9) * 4.0
    var happy: bool = i == happy_cat and happy_t > 0.0
    if happy:
        bob = -absf(sin(time * 9.0)) * 10.0
    var c: Vector2 = center + Vector2(0, bob)
    circ(center + Vector2(0, 92), 62, Color(0, 0, 0, 0.16))
    var wag: float = sin(time * 3.4 + float(i) * 2.0) * 14.0
    draw_arc(c + Vector2(58, 62), 46.0, -0.4, PI * 0.85, 26, col, 17.0, true)
    circ(c + Vector2(96, 30 + wag * 0.4), 13, col)
    circ(c + Vector2(-34, 58), 44, col)
    circ(c + Vector2(34, 58), 44, col)
    circ(c + Vector2(0, 34), 52, col)
    circ(c + Vector2(0, 62), 34, Color(1, 1, 1, 0.55))
    circ(c + Vector2(-30, 96), 17, col)
    circ(c + Vector2(30, 96), 17, col)
    draw_line(c + Vector2(-38, 100), c + Vector2(-22, 100), Color(0, 0, 0, 0.25), 4.0)
    draw_line(c + Vector2(22, 100), c + Vector2(38, 100), Color(0, 0, 0, 0.25), 4.0)
    for k in range(3):
        var sx: float = c.x - 30.0 + float(k) * 30.0
        draw_arc(Vector2(sx, c.y + 30), 15.0, PI * 1.15, PI * 1.85, 14, Color(col.r * 0.78, col.g * 0.75, col.b * 0.75), 6.0, true)
    var head: Vector2 = c + Vector2(0, -44)
    var ear_l: PackedVector2Array = PackedVector2Array([head + Vector2(-46, -26), head + Vector2(-54, -78), head + Vector2(-10, -48)])
    var ear_r: PackedVector2Array = PackedVector2Array([head + Vector2(46, -26), head + Vector2(54, -78), head + Vector2(10, -48)])
    draw_colored_polygon(ear_l, col)
    draw_colored_polygon(ear_r, col)
    var inner_l: PackedVector2Array = PackedVector2Array([head + Vector2(-40, -36), head + Vector2(-45, -64), head + Vector2(-18, -46)])
    var inner_r: PackedVector2Array = PackedVector2Array([head + Vector2(40, -36), head + Vector2(45, -64), head + Vector2(18, -46)])
    draw_colored_polygon(inner_l, Color(0.98, 0.74, 0.76))
    draw_colored_polygon(inner_r, Color(0.98, 0.74, 0.76))
    circ(head, 56, col)
    circ(head + Vector2(-24, 22), 26, Color(1, 1, 1, 0.45))
    circ(head + Vector2(24, 22), 26, Color(1, 1, 1, 0.45))
    for k in range(3):
        var fx: float = head.x - 18.0 + float(k) * 18.0
        draw_line(Vector2(fx, head.y - 52), Vector2(fx, head.y - 34), Color(col.r * 0.76, col.g * 0.73, col.b * 0.73), 6.0)
    if pers == 2 or happy:
        draw_arc(head + Vector2(-22, -8), 11.0, PI * 1.05, PI * 1.95, 16, Color(0.20, 0.16, 0.14), 5.0, true)
        draw_arc(head + Vector2(22, -8), 11.0, PI * 1.05, PI * 1.95, 16, Color(0.20, 0.16, 0.14), 5.0, true)
    else:
        circ(head + Vector2(-22, -10), 8, Color(0.20, 0.16, 0.14))
        circ(head + Vector2(22, -10), 8, Color(0.20, 0.16, 0.14))
        circ(head + Vector2(-19.5, -13), 3, Color.WHITE)
        circ(head + Vector2(24.5, -13), 3, Color.WHITE)
    var nose: PackedVector2Array = PackedVector2Array([head + Vector2(-8, 8), head + Vector2(8, 8), head + Vector2(0, 17)])
    draw_colored_polygon(nose, Color(0.96, 0.55, 0.62))
    draw_arc(head + Vector2(-8, 16), 9.0, 0.15, PI * 0.95, 14, Color(0.35, 0.25, 0.22), 4.0, true)
    draw_arc(head + Vector2(8, 16), 9.0, 0.05, PI * 0.85, 14, Color(0.35, 0.25, 0.22), 4.0, true)
    for k in range(3):
        var wy: float = head.y + 4.0 + float(k) * 10.0
        draw_line(Vector2(head.x - 34, wy), Vector2(head.x - 78, wy - 8.0 + float(k) * 8.0), Color(1, 1, 1, 0.8), 3.5)
        draw_line(Vector2(head.x + 34, wy), Vector2(head.x + 78, wy - 8.0 + float(k) * 8.0), Color(1, 1, 1, 0.8), 3.5)
    circ(head + Vector2(-38, 16), 10, Color(0.99, 0.70, 0.66, 0.55))
    circ(head + Vector2(38, 16), 10, Color(0.99, 0.70, 0.66, 0.55))
    var pcol: Color = PERS_COLS[pers]
    draw_arc(c + Vector2(0, -6), 34.0, PI * 0.15, PI * 0.85, 24, pcol, 11.0, true)
    circ(c + Vector2(0, 26), 13, Color(0.99, 0.82, 0.40))
    ring(c + Vector2(0, 26), 13, Color(0.78, 0.58, 0.22), 3.0)
    if happy:
        _draw_heart(head + Vector2(-66, -66 + sin(time * 5.0) * 5.0), 16.0, Color(0.96, 0.45, 0.58))
        _draw_heart(head + Vector2(68, -58 + cos(time * 4.0) * 5.0), 13.0, Color(0.98, 0.62, 0.72))

func _draw_cat_card(i: int) -> void:
    var rect: Rect2 = _cat_rect(i)
    var shake: float = 0.0
    if i == shake_cat and shake_t > 0.0:
        shake = sin(time * 44.0) * 6.0
    var dr: Rect2 = Rect2(rect.position.x + shake, rect.position.y, rect.size.x, rect.size.y)
    rr(Rect2(dr.position.x, dr.position.y + 7, dr.size.x, dr.size.y), Color(0, 0, 0, 0.28), 22)
    rr(dr, Color(0.99, 0.94, 0.86), 22)
    var pers: int = int(cats[i])
    var pcol: Color = PERS_COLS[pers]
    rr_outline(dr, pcol, 22, 5)
    circ(Vector2(dr.get_center().x, dr.position.y + dr.size.y - 62), 74, Color(0.72, 0.52, 0.38))
    circ(Vector2(dr.get_center().x, dr.position.y + dr.size.y - 70), 74, Color(0.82, 0.62, 0.46))
    circ(Vector2(dr.position.x + 52, dr.position.y + dr.size.y - 84), 20, Color.WHITE)
    circ(Vector2(dr.position.x + 52, dr.position.y + dr.size.y - 88), 14, Color(0.48, 0.32, 0.22))
    draw_arc(Vector2(dr.position.x + 74, dr.position.y + dr.size.y - 88), 10.0, -PI * 0.5, PI * 0.5, 16, Color.WHITE, 5.0, true)
    var steam: float = sin(time * 3.0 + float(i)) * 4.0
    draw_arc(Vector2(dr.position.x + 46 + steam, dr.position.y + dr.size.y - 118), 9.0, PI * 0.9, PI * 1.9, 14, Color(1, 1, 1, 0.7), 4.0, true)
    _draw_cat(Vector2(dr.get_center().x, dr.get_center().y - 6), i)
    var cat_name: String = str(CAT_NAMES[i])
    txt(cat_name, dr.get_center().x, dr.position.y + 44, 34, Color(0.42, 0.30, 0.22), dr.size.x - 30)
    var pill: Rect2 = Rect2(dr.get_center().x - 104, dr.position.y + dr.size.y - 58, 208, 46)
    rr(pill, pcol, 14)
    rr_outline(pill, Color(1, 1, 1, 0.85), 14, 3)
    _draw_pers_icon(pers, Vector2(pill.position.x + 34, pill.get_center().y), 13.0)
    var pers_name: String = str(PERSONALITIES[pers])
    txt(pers_name, pill.get_center().x + 18, pill.get_center().y + 12, 31, Color.WHITE, 160)

func _draw_customer() -> void:
    var card: Rect2 = Rect2(36, top_pad + 14, W - 72, 228)
    rr(Rect2(card.position.x, card.position.y + 7, card.size.x, card.size.y), Color(0, 0, 0, 0.28), 22)
    rr(card, Color(0.99, 0.95, 0.88), 22)
    rr_outline(card, Color(0.96, 0.55, 0.68), 22, 5)
    var skin: Color = SKINS[cust_skin]
    var hair: Color = HAIRS[cust_hair]
    var shirt: Color = SHIRTS[cust_shirt]
    var c: Vector2 = Vector2(card.position.x + 118, card.get_center().y + 6)
    var bob: float = sin(time * 2.8) * 3.0
    c = c + Vector2(0, bob)
    var body: PackedVector2Array = PackedVector2Array([c + Vector2(-58, 96), c + Vector2(-44, 34), c + Vector2(44, 34), c + Vector2(58, 96)])
    draw_colored_polygon(body, shirt)
    circ(c + Vector2(0, 44), 40, shirt)
    circ(c + Vector2(-52, 58), 17, shirt)
    circ(c + Vector2(52, 58), 17, shirt)
    circ(c + Vector2(-56, 86), 13, skin)
    circ(c + Vector2(56, 86), 13, skin)
    circ(c + Vector2(0, -18), 52, skin)
    circ(c + Vector2(-52, -14), 12, skin)
    circ(c + Vector2(52, -14), 12, skin)
    draw_arc(c + Vector2(0, -30), 52.0, PI * 0.95, PI * 2.05, 36, hair, 30.0, true)
    circ(c + Vector2(-40, -52), 22, hair)
    circ(c + Vector2(0, -64), 26, hair)
    circ(c + Vector2(40, -52), 22, hair)
    circ(c + Vector2(0, -84), 16, hair)
    var blink: bool = fmod(time, 3.4) < 0.14
    if blink:
        draw_line(c + Vector2(-28, -20), c + Vector2(-10, -20), Color(0.22, 0.17, 0.14), 5.0)
        draw_line(c + Vector2(10, -20), c + Vector2(28, -20), Color(0.22, 0.17, 0.14), 5.0)
    else:
        circ(c + Vector2(-19, -20), 6.5, Color(0.22, 0.17, 0.14))
        circ(c + Vector2(19, -20), 6.5, Color(0.22, 0.17, 0.14))
        circ(c + Vector2(-17, -22.5), 2.4, Color.WHITE)
        circ(c + Vector2(21, -22.5), 2.4, Color.WHITE)
    draw_arc(c + Vector2(0, 2), 18.0, PI * 0.15, PI * 0.85, 20, Color(0.55, 0.32, 0.26), 5.0, true)
    circ(c + Vector2(-34, 0), 11, Color(0.99, 0.70, 0.66, 0.65))
    circ(c + Vector2(34, 0), 11, Color(0.99, 0.70, 0.66, 0.65))
    txt("GUEST", c.x, card.position.y + 40, 27, Color(0.62, 0.46, 0.36), 160)
    var bubble: Rect2 = Rect2(card.position.x + 216, card.position.y + 34, card.size.x - 252, 118)
    rr(bubble, Color.WHITE, 20)
    rr_outline(bubble, Color(0.85, 0.72, 0.60), 20, 4)
    var tail: PackedVector2Array = PackedVector2Array([bubble.position + Vector2(6, 74), bubble.position + Vector2(-26, 96), bubble.position + Vector2(16, 104)])
    draw_colored_polygon(tail, Color.WHITE)
    var pcol: Color = PERS_COLS[wish]
    txt("I WANT A", bubble.get_center().x, bubble.position.y + 42, 29, Color(0.55, 0.42, 0.34), bubble.size.x - 30)
    _draw_pers_icon(wish, Vector2(bubble.position.x + 52, bubble.position.y + 84), 20.0)
    var wish_name: String = str(PERSONALITIES[wish])
    txt(wish_name + " CAT!", bubble.get_center().x + 30, bubble.position.y + 98, 44, pcol, bubble.size.x - 90)
    var frac: float = clampf(patience / patience_max, 0.0, 1.0)
    var bar: Rect2 = Rect2(card.position.x + 216, card.position.y + 176, card.size.x - 252, 22)
    rr(bar, Color(0, 0, 0, 0.18), 10)
    var bar_col: Color = Color(0.55, 0.88, 0.45) if frac > 0.3 else Color(0.94, 0.42, 0.34)
    if frac > 0.01:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * frac, bar.size.y), bar_col, 10)
    txt("PATIENCE", bar.get_center().x, bar.position.y - 10, 23, Color(0.62, 0.46, 0.36), 240)
    for k in range(GOAL):
        var hx: float = 64.0 + float(k) * 34.0
        var got: bool = k < seated
        circ(Vector2(hx, H - 140), 14, Color.WHITE if got else Color(1, 1, 1, 0.28))
        circ(Vector2(hx, H - 143), 9, Color(0.48, 0.32, 0.22) if got else Color(1, 1, 1, 0.28))
    for k in range(MAX_STRIKES):
        var sx: float = W - 150.0 + float(k) * 44.0
        var used: bool = k < strikes
        var xcol: Color = Color(0.94, 0.40, 0.34) if used else Color(1, 1, 1, 0.30)
        draw_line(Vector2(sx - 11, H - 151), Vector2(sx + 11, H - 129), xcol, 7.0)
        draw_line(Vector2(sx + 11, H - 151), Vector2(sx - 11, H - 129), xcol, 7.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.72, 0.55, 0.46), Color(0.53, 0.39, 0.33))
    for k in range(6):
        var lx: float = 60.0 + float(k) * 120.0
        draw_line(Vector2(lx, top_pad), Vector2(lx, top_pad + 54), Color(0.35, 0.26, 0.22), 5.0)
        var glow: float = 0.75 + sin(time * 2.0 + float(k) * 1.3) * 0.25
        circ(Vector2(lx, top_pad + 66), 17, Color(0.99, 0.85, 0.50, glow))
        circ(Vector2(lx, top_pad + 66), 30, Color(0.99, 0.85, 0.50, 0.16 * glow))
    for k in range(5):
        var px: float = 30.0 + float(k) * 165.0
        circ(Vector2(px, H - 170), 26, Color(0.45, 0.66, 0.42, 0.5))
        circ(Vector2(px + 30, H - 158), 20, Color(0.52, 0.72, 0.46, 0.5))
    _draw_customer()
    for i in range(4):
        _draw_cat_card(i)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36, H - 108, W - 72, 58)
    rr(pill, Color(0.34, 0.24, 0.20, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Tap the cat whose label matches the wish."
    txt(line, W * 0.5, H - 70, 26, Color.WHITE, W - 100.0)

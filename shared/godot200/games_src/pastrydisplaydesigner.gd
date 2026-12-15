extends "res://scripts/game_base.gd"
## Pastry Display Designer - portrait arrangement game. Six pastries
## sit on the display shelf. Tap two pastries to swap them. Round 1:
## sort by price, cheapest to priciest, left to right. Rounds 2 and 3:
## sort by appeal stars, most to fewest. Each round allows 8 swaps;
## running out is a strike and the round restarts. Finish 3 rounds to
## win; 3 strikes loses.

const ROUNDS: int = 3
const MAX_STRIKES: int = 3
const SWAP_LIMIT: int = 8
const NAMES: Array = ["CROISSANT", "DONUT", "ECLAIR", "CUPCAKE", "FRUIT TART", "MACARONS"]
const COLS: Array = [Color(0.92, 0.66, 0.36), Color(0.96, 0.58, 0.70), Color(0.55, 0.36, 0.26), Color(0.72, 0.55, 0.92), Color(0.94, 0.46, 0.42), Color(0.55, 0.82, 0.72)]

var order: Array = [0, 1, 2, 3, 4, 5]
var values: Array = [250, 375, 450, 525, 650, 800]
var round_no: int = 1
var strikes: int = 0
var swaps: int = 0
var selected: int = -1
var celebrate_t: float = 0.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Pastry Display Designer",
        "tagline": "Arrange the prettiest window in town!",
        "howto": ["Tap two pastries to swap their places.",
            "Round 1: cheapest to priciest, left to right.",
            "Rounds 2-3: most appeal stars to fewest.",
            "Sort in 8 swaps. Finish 3 rounds to win!"],
        "bg": Color(0.50, 0.36, 0.44), "accent": Color(0.96, 0.58, 0.70),
        "accent2": Color(0.99, 0.82, 0.40)}

func start_game() -> void:
    round_no = 1
    strikes = 0
    state = "play"
    particles = []
    celebrate_t = 0.0
    _setup_round()
    msg = "Round 1: sort by PRICE, cheapest first!"
    msg_t = 4.0
    _update_hud()

func _by_price() -> bool:
    return round_no == 1

func _setup_round() -> void:
    swaps = 0
    selected = -1
    if _by_price():
        values = [250, 375, 450, 525, 650, 800]
        values.shuffle()
    elif round_no == 2:
        values = [3, 4, 5, 6, 7, 8]
        values.shuffle()
    else:
        values = [2, 4, 5, 7, 8, 10]
        values.shuffle()
    order = [0, 1, 2, 3, 4, 5]
    order.shuffle()
    var guard: int = 0
    while _is_sorted() and guard < 24:
        order.shuffle()
        guard += 1

func _is_sorted() -> bool:
    for i in range(5):
        var a: int = int(values[int(order[i])])
        var b: int = int(values[int(order[i + 1])])
        if _by_price() and a > b:
            return false
        if not _by_price() and a < b:
            return false
    return true

func _slot_rect(i: int) -> Rect2:
    var sw: float = (W - 72.0 - 50.0) / 6.0
    var x: float = 36.0 + float(i) * (sw + 10.0)
    return Rect2(x, top_pad + 470.0, sw, 250.0)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("ROUND %d/%d   SWAPS %d/%d   STRIKES %d/%d" % [round_no, ROUNDS, swaps, SWAP_LIMIT, strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-190, 190), rng.randf_range(-330, -90)), "t": 0.0, "col": col})

func _complete_round() -> void:
    celebrate_t = 1.6
    var gained: int = 300 + (SWAP_LIMIT - swaps) * 40
    if ctx != null:
        ctx.add_score(gained)
    _sfx("power", 1.05)
    for i in range(6):
        var col: Color = COLS[int(order[i])]
        _burst(_slot_rect(i).get_center() + Vector2(0, -60), col, 10)
    if round_no >= ROUNDS:
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.add_score(500)
            ctx.end_game(true, "WINDOW PERFECT - ALL 3 ROUNDS SORTED!")
        return
    round_no += 1
    _setup_round()
    if _by_price():
        msg = "Sorted! +%d. Round %d: by PRICE." % [gained, round_no]
    else:
        msg = "Sorted! +%d. Round %d: by STARS, most first!" % [gained, round_no]
    msg_t = 4.0
    _update_hud()

func tap_pastry(i: int) -> bool:
    if state != "play" or i < 0 or i > 5:
        return false
    if selected < 0:
        selected = i
        _sfx("tap", 1.2)
        var pname: String = str(NAMES[int(order[i])])
        msg = "%s picked up - tap another to swap!" % pname
        msg_t = 2.4
        return true
    if selected == i:
        selected = -1
        _sfx("ui", 0.9)
        msg = "Put it back. Tap any pastry to pick it up."
        msg_t = 2.0
        return false
    var tmp: int = int(order[selected])
    order[selected] = int(order[i])
    order[i] = tmp
    selected = -1
    swaps += 1
    _sfx("pop", 1.0 + float(swaps) * 0.04)
    _burst(_slot_rect(i).get_center() + Vector2(0, -50), Color(0.99, 0.88, 0.60), 8)
    _update_hud()
    if _is_sorted():
        _complete_round()
        return true
    if swaps >= SWAP_LIMIT:
        strikes += 1
        _sfx("bad", 0.9)
        _update_hud()
        if strikes >= MAX_STRIKES:
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "DISPLAY CLOSED - REACHED ROUND %d" % round_no)
            return false
        msg = "Out of swaps! Strike %d/%d - round restarts." % [strikes, MAX_STRIKES]
        msg_t = 3.6
        _setup_round()
        _update_hud()
        return false
    var left: int = SWAP_LIMIT - swaps
    msg = "Swapped! %d swap%s left this round." % [left, "s" if left != 1 else ""]
    msg_t = 2.2
    return true

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if celebrate_t > 0.0:
        celebrate_t -= delta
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
        for i in range(6):
            if _slot_rect(i).grow(5.0).has_point(p):
                tap_pastry(i)
                return

func smoke_exercise() -> Dictionary:
    var before: int = round_no
    round_no = 1
    values = [100, 200, 300, 400, 500, 600]
    order = [1, 0, 2, 3, 4, 5]
    swaps = 0
    selected = -1
    var picked: bool = tap_pastry(0)
    var swapped: bool = tap_pastry(1)
    return {"ok": picked and swapped and round_no > before, "round": round_no, "swaps": swaps}

func _value_label(pastry: int) -> String:
    var v: int = int(values[pastry])
    if _by_price():
        var dollars: int = int(v / 100)
        var cents: int = v % 100
        return "$%d.%02d" % [dollars, cents]
    return "%d STARS" % v

func _draw_pastry(kind: int, c: Vector2, s: float) -> void:
    var col: Color = COLS[kind]
    circ(c + Vector2(0, 34 * s), 38 * s, Color(1, 1, 1, 0.9))
    circ(c + Vector2(0, 32 * s), 31 * s, Color(0.92, 0.88, 0.84))
    if kind == 0:
        draw_arc(c + Vector2(0, 6 * s), 34 * s, PI * 0.95, PI * 2.05, 32, col, 30 * s, true)
        circ(c + Vector2(-34 * s, 12 * s), 15 * s, col)
        circ(c + Vector2(34 * s, 12 * s), 15 * s, col)
        circ(c + Vector2(0, -20 * s), 19 * s, Color(0.96, 0.74, 0.44))
        for k in range(4):
            var ang: float = PI * (1.15 + float(k) * 0.24)
            var p1: Vector2 = c + Vector2(cos(ang), sin(ang)) * 20.0 * s
            var p2: Vector2 = c + Vector2(cos(ang), sin(ang)) * 46.0 * s
            draw_line(p1, p2, Color(0.78, 0.52, 0.26), 5.0 * s)
    elif kind == 1:
        circ(c, 40 * s, Color(0.90, 0.68, 0.44))
        circ(c + Vector2(0, -6 * s), 38 * s, col)
        circ(c + Vector2(-24 * s, 14 * s), 16 * s, col)
        circ(c + Vector2(24 * s, 14 * s), 16 * s, col)
        circ(c + Vector2(0, -2 * s), 14 * s, Color(0.98, 0.94, 0.88))
        ring(c + Vector2(0, -2 * s), 14 * s, Color(0.80, 0.58, 0.36), 4.0 * s)
        var sprinkles: Array = [Color(0.42, 0.72, 0.96), Color(0.99, 0.85, 0.40), Color(0.55, 0.88, 0.50), Color.WHITE]
        for k in range(12):
            var ang2: float = float(k) * 0.85 + 0.4
            var sp: Vector2 = c + Vector2(cos(ang2) * 27.0 * s, sin(ang2) * 24.0 * s - 6.0 * s)
            var scol: Color = sprinkles[k % 4]
            draw_line(sp, sp + Vector2(cos(ang2 + 1.2), sin(ang2 + 1.2)) * 9.0 * s, scol, 4.5 * s)
    elif kind == 2:
        rr(Rect2(c.x - 46 * s, c.y - 16 * s, 92 * s, 40 * s), Color(0.92, 0.70, 0.46), int(20.0 * s))
        rr(Rect2(c.x - 46 * s, c.y - 26 * s, 92 * s, 34 * s), col, int(17.0 * s))
        circ(c + Vector2(-30 * s, -24 * s), 12 * s, col)
        circ(c + Vector2(28 * s, -24 * s), 12 * s, col)
        draw_line(c + Vector2(-34 * s, -30 * s), c + Vector2(34 * s, -14 * s), Color(1, 1, 1, 0.75), 5.0 * s)
        circ(c + Vector2(0, -34 * s), 9 * s, Color(0.92, 0.36, 0.38))
        draw_line(c + Vector2(0, -42 * s), c + Vector2(6 * s, -52 * s), Color(0.40, 0.62, 0.34), 4.0 * s)
    elif kind == 3:
        var cup: PackedVector2Array = PackedVector2Array([c + Vector2(-34 * s, 2 * s), c + Vector2(34 * s, 2 * s), c + Vector2(26 * s, 42 * s), c + Vector2(-26 * s, 42 * s)])
        draw_colored_polygon(cup, Color(0.96, 0.62, 0.42))
        for k in range(4):
            var lx: float = c.x - 22.0 * s + float(k) * 15.0 * s
            draw_line(Vector2(lx, c.y + 6 * s), Vector2(lx * 0.99 + c.x * 0.01, c.y + 38 * s), Color(0.80, 0.46, 0.30), 5.0 * s)
        circ(c + Vector2(-24 * s, -4 * s), 19 * s, col)
        circ(c + Vector2(24 * s, -4 * s), 19 * s, col)
        circ(c + Vector2(0, -16 * s), 24 * s, col)
        circ(c + Vector2(0, -36 * s), 17 * s, Color(col.r * 1.08, col.g * 1.08, col.b * 1.08))
        circ(c + Vector2(0, -54 * s), 10 * s, Color(0.92, 0.36, 0.38))
        circ(c + Vector2(-3 * s, -58 * s), 3.5 * s, Color(1, 1, 1, 0.9))
        for k in range(8):
            var ang3: float = float(k) * 1.1
            var sp2: Vector2 = c + Vector2(cos(ang3) * 22.0 * s, -16.0 * s + sin(ang3) * 14.0 * s)
            circ(sp2, 3.2 * s, Color(0.99, 0.88, 0.50))
    elif kind == 4:
        var crust: PackedVector2Array = PackedVector2Array([c + Vector2(-44 * s, -6 * s), c + Vector2(44 * s, -6 * s), c + Vector2(34 * s, 34 * s), c + Vector2(-34 * s, 34 * s)])
        draw_colored_polygon(crust, Color(0.88, 0.64, 0.38))
        circ(c + Vector2(0, -8 * s), 40 * s, Color(0.99, 0.92, 0.72))
        circ(c + Vector2(0, -10 * s), 34 * s, Color(0.99, 0.95, 0.80))
        circ(c + Vector2(-20 * s, -16 * s), 13 * s, Color(0.92, 0.36, 0.38))
        circ(c + Vector2(18 * s, -20 * s), 13 * s, Color(0.96, 0.55, 0.34))
        circ(c + Vector2(0, 2 * s), 13 * s, Color(0.55, 0.42, 0.85))
        circ(c + Vector2(-24 * s, 4 * s), 10 * s, Color(0.98, 0.78, 0.34))
        circ(c + Vector2(24 * s, 2 * s), 10 * s, Color(0.92, 0.36, 0.38))
        circ(c + Vector2(-24 * s, -20 * s), 4 * s, Color(1, 1, 1, 0.9))
        circ(c + Vector2(14 * s, -24 * s), 4 * s, Color(1, 1, 1, 0.9))
        var leaf: PackedVector2Array = PackedVector2Array([c + Vector2(0, -30 * s), c + Vector2(18 * s, -44 * s), c + Vector2(22 * s, -26 * s)])
        draw_colored_polygon(leaf, Color(0.45, 0.72, 0.40))
    else:
        var mac_cols: Array = [Color(0.55, 0.82, 0.72), Color(0.96, 0.65, 0.75), Color(0.72, 0.62, 0.96)]
        for k in range(3):
            var my: float = c.y + 24.0 * s - float(k) * 30.0 * s
            var mx: float = c.x + (float(k % 2) * 16.0 - 8.0) * s
            var mc: Color = mac_cols[k]
            rr(Rect2(mx - 34 * s, my - 15 * s, 68 * s, 30 * s), mc, int(15.0 * s))
            rr(Rect2(mx - 34 * s, my - 4 * s, 68 * s, 9 * s), Color(0.99, 0.96, 0.90), int(4.0 * s))
            circ(Vector2(mx - 14 * s, my - 9 * s), 4 * s, Color(1, 1, 1, 0.8))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.68, 0.50, 0.58), Color(0.48, 0.35, 0.44))
    for k in range(7):
        var lx: float = 55.0 + float(k) * 102.0
        draw_line(Vector2(lx, top_pad), Vector2(lx, top_pad + 44), Color(0.35, 0.26, 0.30), 5.0)
        var glow: float = 0.75 + sin(time * 2.2 + float(k) * 1.2) * 0.25
        circ(Vector2(lx, top_pad + 56), 15, Color(0.99, 0.87, 0.55, glow))
        circ(Vector2(lx, top_pad + 56), 27, Color(0.99, 0.87, 0.55, 0.16 * glow))
    var goal_card: Rect2 = Rect2(36, top_pad + 78, W - 72, 132)
    rr(Rect2(goal_card.position.x, goal_card.position.y + 7, goal_card.size.x, goal_card.size.y), Color(0, 0, 0, 0.28), 20)
    rr(goal_card, Color(0.99, 0.95, 0.88), 20)
    rr_outline(goal_card, Color(0.96, 0.58, 0.70), 20, 5)
    txt("ROUND %d OF %d" % [round_no, ROUNDS], goal_card.get_center().x, goal_card.position.y + 44, 30, Color(0.66, 0.44, 0.50), 500)
    if _by_price():
        txt("SORT BY PRICE: CHEAPEST -> PRICIEST", goal_card.get_center().x, goal_card.position.y + 94, 36, Color(0.42, 0.28, 0.36), W - 110.0)
    else:
        txt("SORT BY STARS: MOST -> FEWEST", goal_card.get_center().x, goal_card.position.y + 94, 38, Color(0.42, 0.28, 0.36), W - 110.0)
        star(Vector2(goal_card.position.x + 52, goal_card.position.y + 82), 20, Color(0.99, 0.78, 0.30))
        star(Vector2(goal_card.position.x + goal_card.size.x - 52, goal_card.position.y + 82), 14, Color(0.99, 0.78, 0.30))
    var case_rect: Rect2 = Rect2(20, top_pad + 228, W - 40, 640)
    rr(Rect2(case_rect.position.x, case_rect.position.y + 8, case_rect.size.x, case_rect.size.y), Color(0, 0, 0, 0.30), 24)
    rr(case_rect, Color(0.88, 0.94, 0.96), 24)
    rr_outline(case_rect, Color(0.62, 0.50, 0.44), 24, 8)
    rr(Rect2(case_rect.position.x + 16, case_rect.position.y + 16, case_rect.size.x - 32, 168), Color(0.97, 0.92, 0.86), 16)
    for k in range(5):
        var jx: float = case_rect.position.x + 86.0 + float(k) * 136.0
        var jy: float = case_rect.position.y + 108.0
        var jar_cols: Array = [Color(0.96, 0.65, 0.75), Color(0.55, 0.82, 0.72), Color(0.99, 0.82, 0.45), Color(0.72, 0.62, 0.96), Color(0.94, 0.55, 0.42)]
        var jc: Color = jar_cols[k]
        rr(Rect2(jx - 38, jy - 52, 76, 96), Color(1, 1, 1, 0.65), 14)
        circ(Vector2(jx - 16, jy + 18), 17, jc)
        circ(Vector2(jx + 16, jy + 18), 17, jc)
        circ(Vector2(jx, jy - 8), 18, jc)
        circ(Vector2(jx - 18, jy - 28), 14, jc)
        circ(Vector2(jx + 18, jy - 28), 14, jc)
        rr(Rect2(jx - 42, jy - 68, 84, 20), Color(0.72, 0.52, 0.38), 8)
        circ(Vector2(jx, jy - 72), 10, Color(0.62, 0.44, 0.30))
    draw_line(Vector2(case_rect.position.x + 16, case_rect.position.y + 196), Vector2(case_rect.position.x + case_rect.size.x - 16, case_rect.position.y + 196), Color(0.72, 0.56, 0.44), 12.0)
    txt("TODAY'S DISPLAY - TAP TWO TO SWAP", W * 0.5, case_rect.position.y + 232, 28, Color(0.52, 0.40, 0.36), W - 90.0)
    for i in range(6):
        var rect: Rect2 = _slot_rect(i)
        var pastry: int = int(order[i])
        var is_sel: bool = i == selected
        var lift: float = -22.0 + sin(time * 5.0) * 4.0 if is_sel else 0.0
        var slot_col: Color = Color(0.99, 0.90, 0.72) if is_sel else Color(0.97, 0.93, 0.88)
        rr(rect, slot_col, 16)
        var border: Color = Color(0.99, 0.70, 0.30) if is_sel else Color(0.80, 0.70, 0.62)
        rr_outline(rect, border, 16, 6 if is_sel else 3)
        txt(str(i + 1), rect.get_center().x, rect.position.y + 36, 28, Color(0.66, 0.54, 0.46), 60)
        _draw_pastry(pastry, Vector2(rect.get_center().x, rect.position.y + 112 + lift), 0.82)
        var pname: String = str(NAMES[pastry])
        txt(pname, rect.get_center().x, rect.position.y + 188, 21, Color(0.46, 0.34, 0.30), rect.size.x + 16.0)
        var tag: Rect2 = Rect2(rect.position.x + 4, rect.position.y + 200, rect.size.x - 8, 40)
        var tag_col: Color = Color(0.42, 0.72, 0.48) if _by_price() else Color(0.94, 0.70, 0.26)
        rr(tag, tag_col, 10)
        txt(_value_label(pastry), tag.get_center().x, tag.get_center().y + 10, 25, Color.WHITE, tag.size.x + 8.0)
        if not _by_price():
            var v: int = int(values[pastry])
            var shown: int = mini(v, 5)
            for k in range(shown):
                var sx2: float = rect.get_center().x + (float(k) - float(shown - 1) * 0.5) * 17.0
                star(Vector2(sx2, rect.position.y + 166), 8, Color(0.99, 0.78, 0.30))
        if is_sel:
            txt("SWAP?", rect.get_center().x, rect.position.y - 12, 26, Color(0.99, 0.82, 0.40), 110)
    var shine: PackedVector2Array = PackedVector2Array([Vector2(case_rect.position.x + 90, case_rect.position.y + 20), Vector2(case_rect.position.x + 210, case_rect.position.y + 20), Vector2(case_rect.position.x + 60, case_rect.position.y + case_rect.size.y - 20), Vector2(case_rect.position.x + 20, case_rect.position.y + case_rect.size.y - 20)])
    draw_colored_polygon(shine, Color(1, 1, 1, 0.10))
    var arrow_y: float = top_pad + 762.0
    draw_line(Vector2(70, arrow_y), Vector2(W - 96, arrow_y), Color(0.99, 0.88, 0.60), 7.0)
    var arrow: PackedVector2Array = PackedVector2Array([Vector2(W - 96, arrow_y - 16), Vector2(W - 56, arrow_y), Vector2(W - 96, arrow_y + 16)])
    draw_colored_polygon(arrow, Color(0.99, 0.88, 0.60))
    if _by_price():
        txt("CHEAPEST", 128, arrow_y - 16, 25, Color(0.99, 0.92, 0.76), 190)
        txt("PRICIEST", W - 128, arrow_y - 16, 25, Color(0.99, 0.92, 0.76), 190)
    else:
        txt("MOST STARS", 140, arrow_y - 16, 25, Color(0.99, 0.92, 0.76), 220)
        txt("FEWEST", W - 118, arrow_y - 16, 25, Color(0.99, 0.92, 0.76), 170)
    for k in range(SWAP_LIMIT):
        var px: float = W * 0.5 + (float(k) - 3.5) * 52.0
        var left_pip: bool = k < SWAP_LIMIT - swaps
        circ(Vector2(px, H - 168), 16, Color(0.96, 0.58, 0.70) if left_pip else Color(1, 1, 1, 0.25))
        if left_pip:
            circ(Vector2(px - 5, H - 174), 5, Color(1, 1, 1, 0.85))
    txt("SWAPS LEFT", W * 0.5, H - 196, 24, Color(0.99, 0.90, 0.82), 300)
    for k in range(ROUNDS):
        var rx: float = 70.0 + float(k) * 52.0
        var done_round: bool = k < round_no - 1 or state == "over" and k < ROUNDS
        star(Vector2(rx, H - 140), 20, Color(0.99, 0.82, 0.40) if done_round else Color(1, 1, 1, 0.28))
    for k in range(MAX_STRIKES):
        var sx3: float = W - 150.0 + float(k) * 44.0
        var used: bool = k < strikes
        var xcol: Color = Color(0.94, 0.40, 0.34) if used else Color(1, 1, 1, 0.30)
        draw_line(Vector2(sx3 - 11, H - 151), Vector2(sx3 + 11, H - 129), xcol, 7.0)
        draw_line(Vector2(sx3 + 11, H - 151), Vector2(sx3 - 11, H - 129), xcol, 7.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36, H - 108, W - 72, 58)
    rr(pill, Color(0.32, 0.22, 0.30, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Tap two pastries to swap them into order."
    txt(line, W * 0.5, H - 70, 26, Color.WHITE, W - 100.0)

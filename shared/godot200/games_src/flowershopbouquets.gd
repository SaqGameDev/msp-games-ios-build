extends "res://scripts/game_base.gd"
## Flower Shop Bouquets — portrait arrangement. Each order card asks
## for an exact mix of PINK, WHITE and YELLOW stems (5-7 in total).
## Tap a flower bucket to add a stem to the vase, CLEAR to start the
## bouquet again, and TIE BOW when the mix matches the order exactly.
## A wrong tie is a strike. Complete 5 orders to win; 3 strikes and
## the shop closes for the day.

const QUOTA: int = 5
const MAX_STRIKES: int = 3
const MAX_STEMS: int = 10
const FLOWER_NAMES: Array = ["PINK", "WHITE", "YELLOW"]
const PETAL_COLS: Array = [
    Color(0.98, 0.55, 0.75), Color(0.99, 0.98, 0.95),
    Color(0.99, 0.85, 0.32),
]
const CENTER_COLS: Array = [
    Color(0.99, 0.85, 0.40), Color(0.99, 0.80, 0.35),
    Color(0.94, 0.58, 0.26),
]

var order: Array = [2, 2, 2]
var bouquet: Array = [0, 0, 0]
var stem_order: Array = []  # flower index per stem, in tap order
var orders_done: int = 0
var strikes: int = 0
var shake_t: float = 0.0
var happy_t: float = 0.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Flower Shop Bouquets",
        "tagline": "Tie each bouquet exactly to order!",
        "howto": ["Read the order card at the top.",
            "Tap PINK, WHITE or YELLOW buckets to add stems.",
            "CLEAR empties the vase. TIE BOW finishes.",
            "Complete 5 orders exactly. 3 strikes loses."],
        "bg": Color(0.98, 0.90, 0.92), "accent": Color(0.95, 0.45, 0.68),
        "accent2": Color(0.55, 0.85, 0.55)}

func start_game() -> void:
    orders_done = 0
    strikes = 0
    shake_t = 0.0
    happy_t = 0.0
    state = "play"
    particles = []
    _next_order()
    msg = "Tap the buckets to build the ordered bouquet!"
    msg_t = 3.4
    _update_hud()

func _next_order() -> void:
    bouquet = [0, 0, 0]
    stem_order = []
    var total: int = rng.randi_range(5, 7)
    order = [1, 1, 1]
    var left: int = total - 3
    while left > 0:
        var i: int = rng.randi_range(0, 2)
        order[i] = int(order[i]) + 1
        left -= 1

func _order_rect() -> Rect2:
    return Rect2(36.0, top_pad + 18.0, W - 72.0, 196.0)

func _bucket_rect(i: int) -> Rect2:
    var bw: float = (W - 72.0 - 36.0) / 3.0
    return Rect2(36.0 + float(i) * (bw + 18.0), H - 430.0, bw, 196.0)

func _clear_rect() -> Rect2:
    return Rect2(36.0, H - 212.0, (W - 72.0 - 20.0) * 0.42, 100.0)

func _tie_rect() -> Rect2:
    var cw: float = (W - 72.0 - 20.0) * 0.42
    return Rect2(36.0 + cw + 20.0, H - 212.0, W - 72.0 - cw - 20.0, 100.0)

func _bouquet_total() -> int:
    return int(bouquet[0]) + int(bouquet[1]) + int(bouquet[2])

func _order_total() -> int:
    return int(order[0]) + int(order[1]) + int(order[2])

func _matches() -> bool:
    return int(bouquet[0]) == int(order[0]) \
        and int(bouquet[1]) == int(order[1]) \
        and int(bouquet[2]) == int(order[2])

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("ORDERS %d/%d   STRIKES %d/%d" % [orders_done, QUOTA,
            strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-200, 200),
            rng.randf_range(-340, -90)), "t": 0.0, "col": col})

func _strike(reason: String) -> void:
    strikes += 1
    _sfx("bad", 0.9)
    msg = reason + "  Strikes %d/%d" % [strikes, MAX_STRIKES]
    msg_t = 2.8
    _update_hud()
    if strikes >= MAX_STRIKES and state == "play":
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "SHOP CLOSED - %d ORDERS TIED" % orders_done)

func add_flower(i: int) -> bool:
    if state != "play" or i < 0 or i > 2:
        return false
    if _bouquet_total() >= MAX_STEMS:
        msg = "The vase is full! CLEAR it or TIE BOW."
        msg_t = 2.2
        _sfx("ui", 0.75)
        return false
    bouquet[i] = int(bouquet[i]) + 1
    stem_order.append(i)
    var col: Color = PETAL_COLS[i]
    _burst(Vector2(W * 0.5, top_pad + 430.0), col, 8)
    _sfx("tap", 1.0 + float(i) * 0.09)
    if int(bouquet[i]) > int(order[i]):
        msg = "That is too many %s stems for this order!" \
            % String(FLOWER_NAMES[i])
    elif _matches():
        msg = "Perfect mix! Tap TIE BOW to finish."
        _sfx("coin", 1.15)
    else:
        msg = "%s stem added: %d of %d needed." % [String(FLOWER_NAMES[i]),
            int(bouquet[i]), int(order[i])]
    msg_t = 2.2
    return true

func clear_bouquet() -> bool:
    if state != "play" or _bouquet_total() == 0:
        return false
    bouquet = [0, 0, 0]
    stem_order = []
    _sfx("ui", 0.85)
    msg = "Vase emptied - start the bouquet again."
    msg_t = 2.0
    return true

func tie_bouquet() -> bool:
    if state != "play":
        return false
    if _matches():
        orders_done += 1
        happy_t = 1.2
        for i in range(3):
            var col: Color = PETAL_COLS[i]
            _burst(Vector2(W * 0.5, top_pad + 400.0), col, 14)
        if ctx != null:
            ctx.add_score(150)
        _sfx("coin", 1.0 + float(mini(orders_done, 5)) * 0.06)
        msg = "Beautiful bouquet! Order %d of %d done. +150" \
            % [orders_done, QUOTA]
        msg_t = 2.4
        _update_hud()
        if orders_done >= QUOTA:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.add_score(300)
                ctx.end_game(true, "SHOP STAR - EVERY BOUQUET PERFECT!")
            return true
        _next_order()
        return true
    shake_t = 0.7
    _burst(Vector2(W * 0.5, top_pad + 430.0), Color(0.96, 0.42, 0.36), 12)
    _strike("That mix does not match the order card!")
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if happy_t > 0.0:
        happy_t -= delta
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
        for i in range(3):
            if _bucket_rect(i).grow(7.0).has_point(p):
                add_flower(i)
                return
        if _clear_rect().grow(7.0).has_point(p):
            clear_bouquet()
            return
        if _tie_rect().grow(7.0).has_point(p):
            tie_bouquet()
            return

func smoke_exercise() -> Dictionary:
    var before: int = _bouquet_total()
    var needed: int = 0
    for i in range(3):
        if int(bouquet[i]) < int(order[i]):
            needed = i
            break
    var ok_add: bool = add_flower(needed)
    return {"ok": ok_add and _bouquet_total() > before,
        "stems": _bouquet_total(), "orders": orders_done}

func _draw_flower(i: int, center: Vector2, scale: float) -> void:
    var petal: Color = PETAL_COLS[i]
    var mid: Color = CENTER_COLS[i]
    for k in range(6):
        var ang: float = float(k) * TAU / 6.0 + sin(time * 1.6) * 0.05
        var ppos: Vector2 = center + Vector2(cos(ang), sin(ang)) * 21.0 * scale
        circ(ppos, 17.0 * scale, petal)
        if i == 1:
            ring(ppos, 17.0 * scale, Color(0.88, 0.84, 0.80), 2.5 * scale)
    circ(center, 14.0 * scale, mid)
    circ(center + Vector2(-4, -4) * scale, 5.0 * scale, Color(1, 1, 1, 0.55))

func _draw_leaf(center: Vector2, flip: float, scale: float) -> void:
    var leaf: PackedVector2Array = PackedVector2Array([
        center, center + Vector2(30.0 * flip, -16.0) * scale,
        center + Vector2(38.0 * flip, 8.0) * scale,
        center + Vector2(12.0 * flip, 14.0) * scale])
    draw_colored_polygon(leaf, Color(0.42, 0.80, 0.46))

func _draw_order_card() -> void:
    var rect: Rect2 = _order_rect()
    rr(Rect2(rect.position.x, rect.position.y + 7, rect.size.x, rect.size.y),
        Color(0, 0, 0, 0.20), 22)
    rr(rect, Color(1.0, 0.99, 0.96), 22)
    rr_outline(rect, Color(0.92, 0.58, 0.70), 22, 4)
    txt("ORDER %d OF %d  -  %d STEMS" % [mini(orders_done + 1, QUOTA), QUOTA,
        _order_total()], rect.get_center().x, rect.position.y + 42, 32,
        Color(0.62, 0.30, 0.42), rect.size.x - 40.0)
    for i in range(3):
        var cx: float = rect.position.x + rect.size.x * (0.20 + 0.30 * float(i))
        var cy: float = rect.position.y + 104.0
        _draw_flower(i, Vector2(cx - 44, cy), 0.92)
        txt("x %d" % int(order[i]), cx + 34, cy + 13, 40,
            Color(0.40, 0.24, 0.30), 100)
        txt(String(FLOWER_NAMES[i]), cx, cy + 68, 26,
            Color(0.55, 0.38, 0.44), 170)
        # progress tick under each flower
        var have: int = int(bouquet[i])
        var need: int = int(order[i])
        var pcol: Color = Color(0.62, 0.58, 0.58)
        var ptxt: String = "%d/%d" % [have, need]
        if have == need:
            pcol = Color(0.28, 0.74, 0.38)
            ptxt = "%d/%d OK" % [have, need]
        elif have > need:
            pcol = Color(0.92, 0.38, 0.32)
            ptxt = "%d/%d OVER" % [have, need]
        txt(ptxt, cx, rect.position.y + rect.size.y - 14, 25, pcol, 180)

func _draw_vase() -> void:
    var shake: float = sin(time * 42.0) * 5.0 if shake_t > 0.0 else 0.0
    var bounce: float = -absf(sin(time * 9.0)) * 10.0 if happy_t > 0.0 else 0.0
    var cx: float = W * 0.5 + shake
    var vase_top: float = top_pad + 490.0 + bounce
    # table
    rr(Rect2(60, vase_top + 168, W - 120, 26), Color(0.72, 0.52, 0.36), 10)
    rr(Rect2(96, vase_top + 194, 26, 40), Color(0.60, 0.42, 0.28), 8)
    rr(Rect2(W - 122, vase_top + 194, 26, 40), Color(0.60, 0.42, 0.28), 8)
    # stems and flower heads, fanned out
    var n: int = stem_order.size()
    for k in range(n):
        var spread: float = 0.0
        if n > 1:
            spread = (float(k) / float(n - 1) - 0.5) * 2.0
        var head: Vector2 = Vector2(cx + spread * 168.0,
            vase_top - 148.0 + absf(spread) * 56.0
            + sin(time * 1.8 + float(k) * 1.3) * 4.0)
        draw_line(Vector2(cx, vase_top + 26), head + Vector2(0, 26),
            Color(0.34, 0.70, 0.40), 8.0)
        if k % 2 == 0:
            _draw_leaf(Vector2(cx + spread * 74.0, vase_top - 52.0),
                1.0 if spread >= 0.0 else -1.0, 0.9)
        _draw_flower(int(stem_order[k]), head, 1.12)
    if n == 0:
        txt("Your bouquet will grow here", cx, vase_top - 96, 28,
            Color(0.62, 0.48, 0.52), 520)
        for k in range(3):
            var gx: float = cx - 90.0 + float(k) * 90.0
            ring(Vector2(gx, vase_top - 150.0), 34, Color(0.85, 0.68, 0.72, 0.7),
                4.0)
            txt("?", gx, vase_top - 138.0, 34, Color(0.85, 0.68, 0.72), 50)
    # glass vase
    var vase: PackedVector2Array = PackedVector2Array([
        Vector2(cx - 58, vase_top), Vector2(cx + 58, vase_top),
        Vector2(cx + 88, vase_top + 96), Vector2(cx + 66, vase_top + 168),
        Vector2(cx - 66, vase_top + 168), Vector2(cx - 88, vase_top + 96)])
    draw_colored_polygon(vase, Color(0.62, 0.86, 0.94, 0.82))
    var water: PackedVector2Array = PackedVector2Array([
        Vector2(cx - 74, vase_top + 72), Vector2(cx + 74, vase_top + 72),
        Vector2(cx + 66, vase_top + 168), Vector2(cx - 66, vase_top + 168)])
    draw_colored_polygon(water, Color(0.40, 0.74, 0.92, 0.75))
    rr(Rect2(cx - 64, vase_top - 12, 128, 22), Color(0.50, 0.80, 0.90), 10)
    draw_line(Vector2(cx - 44, vase_top + 24), Vector2(cx - 56, vase_top + 130),
        Color(1, 1, 1, 0.65), 9.0)
    # ribbon bow on the vase neck
    var bow_y: float = vase_top + 34.0
    var bow_l: PackedVector2Array = PackedVector2Array([
        Vector2(cx, bow_y), Vector2(cx - 52, bow_y - 24),
        Vector2(cx - 52, bow_y + 24)])
    var bow_r: PackedVector2Array = PackedVector2Array([
        Vector2(cx, bow_y), Vector2(cx + 52, bow_y - 24),
        Vector2(cx + 52, bow_y + 24)])
    draw_colored_polygon(bow_l, Color(0.94, 0.42, 0.62))
    draw_colored_polygon(bow_r, Color(0.94, 0.42, 0.62))
    circ(Vector2(cx, bow_y), 13, Color(0.86, 0.30, 0.52))

func _draw_bucket(i: int) -> void:
    var rect: Rect2 = _bucket_rect(i)
    var col: Color = PETAL_COLS[i]
    var over: bool = int(bouquet[i]) > int(order[i])
    var done: bool = int(bouquet[i]) == int(order[i])
    rr(Rect2(rect.position.x, rect.position.y + 7, rect.size.x, rect.size.y),
        Color(0, 0, 0, 0.20), 20)
    rr(rect, Color(1.0, 0.99, 0.96), 20)
    var edge: Color = Color(0.85, 0.70, 0.72)
    if done:
        edge = Color(0.42, 0.86, 0.50)
    elif over:
        edge = Color(0.95, 0.45, 0.40)
    rr_outline(rect, edge, 20, 5 if done or over else 3)
    # bucket trapezoid with flowers poking out
    var cx: float = rect.get_center().x
    var top_y: float = rect.position.y + 66.0
    for k in range(3):
        var fx: float = cx - 46.0 + float(k) * 46.0
        var fy: float = top_y - 26.0 + float(k % 2) * 14.0 \
            + sin(time * 2.0 + float(i * 3 + k)) * 3.0
        draw_line(Vector2(cx, top_y + 26), Vector2(fx, fy + 18),
            Color(0.34, 0.70, 0.40), 6.0)
        _draw_flower(i, Vector2(fx, fy), 0.78)
    var bucket: PackedVector2Array = PackedVector2Array([
        Vector2(cx - 66, top_y), Vector2(cx + 66, top_y),
        Vector2(cx + 50, top_y + 78), Vector2(cx - 50, top_y + 78)])
    draw_colored_polygon(bucket, Color(0.66, 0.72, 0.80))
    rr(Rect2(cx - 70, top_y - 10, 140, 20), Color(0.54, 0.60, 0.68), 9)
    rr(Rect2(cx - 50, top_y + 34, 100, 30), col, 9)
    txt(String(FLOWER_NAMES[i]), cx, top_y + 57, 25,
        Color(0.30, 0.20, 0.24) if i != 0 else Color.WHITE, 120)
    txt("TAP +1", cx, rect.position.y + rect.size.y - 14, 24,
        Color(0.55, 0.42, 0.46), rect.size.x - 16.0)

func _draw_buttons() -> void:
    var clear_r: Rect2 = _clear_rect()
    rr(Rect2(clear_r.position.x, clear_r.position.y + 6, clear_r.size.x,
        clear_r.size.y), Color(0, 0, 0, 0.22), 20)
    rr(clear_r, Color(0.72, 0.66, 0.70), 20)
    rr_outline(clear_r, Color(1, 1, 1, 0.9), 20, 4)
    txt("CLEAR", clear_r.get_center().x, clear_r.get_center().y + 13, 38,
        Color.WHITE, clear_r.size.x - 20.0)
    var tie_r: Rect2 = _tie_rect()
    var ready: bool = _matches()
    var body: Color = Color(0.94, 0.42, 0.62)
    if ready and int(time * 4.0) % 2 == 0:
        body = Color(0.42, 0.86, 0.50)
    rr(Rect2(tie_r.position.x, tie_r.position.y + 6, tie_r.size.x, tie_r.size.y),
        Color(0, 0, 0, 0.22), 20)
    rr(tie_r, body, 20)
    rr_outline(tie_r, Color(1, 1, 1, 0.95), 20, 4)
    txt("TIE BOW", tie_r.get_center().x, tie_r.get_center().y + 4, 42,
        Color.WHITE, tie_r.size.x - 24.0)
    txt("exact mix only!", tie_r.get_center().x, tie_r.get_center().y + 38, 24,
        Color(1, 1, 1, 0.92), tie_r.size.x - 24.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.99, 0.94, 0.92), Color(0.96, 0.84, 0.86))
    # awning stripes along the top of the shop
    for k in range(8):
        var ax: float = float(k) * W / 8.0
        var stripe: Color = Color(0.95, 0.55, 0.70) if k % 2 == 0 \
            else Color(1.0, 0.98, 0.95)
        rr(Rect2(ax, top_pad - 34, W / 8.0, 44), stripe, 6)
        circ(Vector2(ax + W / 16.0, top_pad + 10), W / 16.0, stripe)
    # hanging flower garlands at the sides
    for side in range(2):
        var gx: float = 26.0 if side == 0 else W - 26.0
        for k in range(6):
            var gy: float = top_pad + 280.0 + float(k) * 92.0
            _draw_flower((k + side) % 3,
                Vector2(gx + sin(time * 1.7 + float(k)) * 4.0, gy), 0.55)
    _draw_order_card()
    _draw_vase()
    for i in range(3):
        _draw_bucket(i)
    _draw_buttons()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36, H - 92, W - 72, 58)
    rr(pill, Color(0.52, 0.28, 0.38, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Build the exact mix, then tap TIE BOW."
    txt(line, W * 0.5, H - 55, 26, Color.WHITE, W - 110.0)

extends "res://scripts/game_base.gd"
## Pizza Delivery Map — landscape route optimisation. Tap the delivery
## stops in the order the scooter should visit them; the route line and
## running distance update live. UNDO removes the last stop, CLEAR starts
## the route again. When every stop is tapped the scooter returns to the
## pizzeria and the route is judged against par (a greedy nearest-stop
## route): within 1.35x par passes the round. Three rounds of 5, 6 and
## 7 stops; pass at least two to win.

const PIZZERIAS: Array = [Vector2(0.12, 0.82), Vector2(0.88, 0.85), Vector2(0.50, 0.88)]
const STOP_SETS: Array = [ [Vector2(0.25, 0.25), Vector2(0.48, 0.15), Vector2(0.72, 0.30),
        Vector2(0.85, 0.62), Vector2(0.45, 0.68)], [Vector2(0.15, 0.20), Vector2(0.38, 0.42), Vector2(0.60, 0.18),
        Vector2(0.82, 0.38), Vector2(0.25, 0.75), Vector2(0.55, 0.68)],
    [Vector2(0.12, 0.18), Vector2(0.35, 0.30), Vector2(0.62, 0.15), Vector2(0.88, 0.28), Vector2(0.20, 0.58), Vector2(0.78, 0.60),
        Vector2(0.50, 0.48)], ]
const PASS_FACTOR: float = 1.35
const KM_PER_PX: float = 1.0 / 95.0

var round_i: int = 0
var route: Array = []        # stop indices in tap order
var rounds_passed: int = 0
var round_results: Array = []  # bool per finished round
var par_px: float = 1.0
var state: String = "play"   # play / judged / over
var state_t: float = 0.0
var last_total_px: float = 0.0
var last_passed: bool = false
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Pizza Delivery Map", "tagline": "Plan the shortest pizza run in town!",
        "howto": ["Tap stops in delivery order.", "The line shows your route and distance.", "Beat 1.35x par to pass the round.",
            "Pass 2 of 3 rounds to win!"], "bg": Color(0.36, 0.16, 0.12), "accent": Color(0.98, 0.55, 0.30),
        "accent2": Color(0.99, 0.82, 0.40)}

func start_game() -> void:
    round_i = 0
    rounds_passed = 0
    round_results = []
    particles = []
    _load_round()
    msg = "Round 1 - tap the 5 stops in your delivery order!"
    msg_t = 3.4
    _update_hud()

func _load_round() -> void:
    route = []
    state = "play"
    last_total_px = 0.0
    par_px = _route_length_px(_greedy_order(), true)
    _update_hud()

func _map_rect() -> Rect2:
    var w: float = W - 430.0
    var h: float = H - top_pad - 130.0
    return Rect2(36.0, top_pad + 24.0, w, h)

func _panel_rect() -> Rect2:
    var m: Rect2 = _map_rect()
    var x: float = m.position.x + m.size.x + 24.0
    return Rect2(x, m.position.y, W - x - 30.0, m.size.y)

func _undo_rect() -> Rect2:
    var panel: Rect2 = _panel_rect()
    return Rect2(panel.position.x + 22, panel.position.y + panel.size.y - 168, panel.size.x - 44.0, 68)

func _clear_rect() -> Rect2:
    var panel: Rect2 = _panel_rect()
    return Rect2(panel.position.x + 22, panel.position.y + panel.size.y - 88, panel.size.x - 44.0, 68)

func _to_px(frac: Vector2) -> Vector2:
    var m: Rect2 = _map_rect()
    return Vector2(m.position.x + frac.x * m.size.x, m.position.y + frac.y * m.size.y)

func _pizzeria_px() -> Vector2:
    var frac: Vector2 = PIZZERIAS[mini(round_i, 2)]
    return _to_px(frac)

func _stop_count() -> int:
    var stops: Array = STOP_SETS[mini(round_i, 2)]
    return stops.size()

func _stop_px(i: int) -> Vector2:
    var stops: Array = STOP_SETS[mini(round_i, 2)]
    var frac: Vector2 = stops[i]
    return _to_px(frac)

func _greedy_order() -> Array:
    var remaining: Array = []
    for i in range(_stop_count()):
        remaining.append(i)
    var order: Array = []
    var cur: Vector2 = _pizzeria_px()
    while remaining.size() > 0:
        var best_i: int = -1
        var best_d: float = 1.0e9
        for idx in remaining:
            var si: int = int(idx)
            var d: float = cur.distance_to(_stop_px(si))
            if d < best_d:
                best_d = d
                best_i = si
        order.append(best_i)
        remaining.erase(best_i)
        cur = _stop_px(best_i)
    return order

func _route_length_px(order: Array, include_return: bool) -> float:
    var total: float = 0.0
    var cur: Vector2 = _pizzeria_px()
    for idx in order:
        var si: int = int(idx)
        total += cur.distance_to(_stop_px(si))
        cur = _stop_px(si)
    if include_return and order.size() > 0:
        total += cur.distance_to(_pizzeria_px())
    return total

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("ROUND %d/3   STOPS %d/%d   PASSED %d" % [round_i + 1, route.size(), _stop_count(), rounds_passed])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-210, 210), rng.randf_range(-330, -70)), "t": 0.0, "col": col})

func add_stop(i: int) -> bool:
    if state != "play":
        return false
    if i < 0 or i >= _stop_count() or route.has(i):
        return false
    route.append(i)
    _sfx("pop", 0.95 + float(route.size()) * 0.06)
    _burst(_stop_px(i), Color(0.98, 0.55, 0.30), 10)
    _update_hud()
    if route.size() >= _stop_count():
        _judge_route()
    else:
        msg = "Stop %d added - %d to go. Route %.1f km." % [route.size(), _stop_count() - route.size(),
            _route_length_px(route, false) * KM_PER_PX]
        msg_t = 2.0
    return true

func undo_stop() -> bool:
    if state != "play" or route.is_empty():
        return false
    route.pop_back()
    _sfx("ui", 0.85)
    msg = "Last stop removed."
    msg_t = 1.6
    _update_hud()
    return true

func clear_route() -> bool:
    if state != "play" or route.is_empty():
        return false
    route = []
    _sfx("ui", 0.7)
    msg = "Route cleared - tap stops to plan again."
    msg_t = 1.8
    _update_hud()
    return true

func _judge_route() -> void:
    last_total_px = _route_length_px(route, true)
    last_passed = last_total_px <= par_px * PASS_FACTOR
    round_results.append(last_passed)
    var ratio: float = last_total_px / maxf(par_px, 1.0)
    if last_passed:
        rounds_passed += 1
        var pts: int = 300 + int(300.0 / maxf(ratio, 0.5))
        if ctx != null:
            ctx.add_score(pts)
        _sfx("coin", 1.1)
        _burst(_pizzeria_px(), Color(0.55, 0.95, 0.65), 30)
        msg = "Route %.1f km vs par %.1f - PASSED! +%d" % [ last_total_px * KM_PER_PX, par_px * KM_PER_PX, pts]
    else:
        if ctx != null:
            ctx.add_score(50)
        _sfx("bad", 0.9)
        msg = "Route %.1f km vs par %.1f - too long, round failed." % [ last_total_px * KM_PER_PX, par_px * KM_PER_PX]
    msg_t = 3.4
    state = "judged"
    state_t = 2.6
    _update_hud()

func _advance() -> void:
    round_i += 1
    if round_i >= 3:
        state = "over"
        if rounds_passed >= 2:
            _sfx("win")
            if ctx != null:
                ctx.end_game(true, "PIZZA PRO - %d OF 3 ROUTES PASSED!" % rounds_passed)
        else:
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "COLD PIZZA - ONLY %d OF 3 PASSED" % rounds_passed)
    else:
        _load_round()
        msg = "Round %d - tap the %d stops in delivery order!" % [ round_i + 1, _stop_count()]
        msg_t = 3.0

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "judged":
        state_t -= delta
        if state_t <= 0.0:
            _advance()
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
    if _undo_rect().has_point(p):
        undo_stop()
        return
    if _clear_rect().has_point(p):
        clear_route()
        return
    var best_i: int = -1
    var best_d: float = 64.0
    for i in range(_stop_count()):
        var d: float = p.distance_to(_stop_px(i))
        if d < best_d:
            best_d = d
            best_i = i
    if best_i >= 0:
        if route.has(best_i):
            msg = "That stop is already on the route!"
            msg_t = 1.6
            _sfx("ui", 0.7)
        else:
            add_stop(best_i)

func smoke_exercise() -> Dictionary:
    var order: Array = _greedy_order()
    var added: int = 0
    for idx in order:
        var si: int = int(idx)
        if add_stop(si):
            added += 1
    var ok: bool = added == _stop_count() and state == "judged" and last_passed
    return {"ok": ok, "added": added, "passed": last_passed, "route_km": last_total_px * KM_PER_PX, "par_km": par_px * KM_PER_PX}

func _draw_house(center: Vector2, order_no: int) -> void:
    var on_route: bool = order_no > 0
    circ(center + Vector2(0, 30), 34, Color(0, 0, 0, 0.18))
    if not on_route:
        ring(center, 46.0 + sin(time * 4.5) * 4.0, Color(0.98, 0.55, 0.30), 4.0)
    rr(Rect2(center.x - 30, center.y - 8, 60, 44), Color(0.98, 0.94, 0.86), 6)
    var roof: PackedVector2Array = PackedVector2Array([ center + Vector2(-38, -6), center + Vector2(0, -40),
        center + Vector2(38, -6)])
    draw_colored_polygon(roof, Color(0.82, 0.36, 0.28))
    rr(Rect2(center.x - 10, center.y + 8, 20, 28), Color(0.45, 0.30, 0.20), 4)
    rr(Rect2(center.x - 24, center.y + 4, 14, 14), Color(0.99, 0.88, 0.55), 3)
    rr(Rect2(center.x + 10, center.y + 4, 14, 14), Color(0.99, 0.88, 0.55), 3)
    if on_route:
        circ(center + Vector2(30, -34), 19, Color(0.36, 0.82, 0.46))
        ring(center + Vector2(30, -34), 19, Color.WHITE, 3.0)
        txt(str(order_no), center.x + 30, center.y - 25, 26, Color.WHITE, 38)

func _draw_pizzeria(center: Vector2) -> void:
    circ(center + Vector2(0, 40), 52, Color(0, 0, 0, 0.20))
    ring(center, 58.0 + sin(time * 3.5) * 3.0, Color(0.99, 0.82, 0.40), 4.0)
    rr(Rect2(center.x - 52, center.y - 20, 104, 62), Color(0.96, 0.88, 0.74), 8)
    var roof: PackedVector2Array = PackedVector2Array([ center + Vector2(-62, -18), center + Vector2(0, -58),
        center + Vector2(62, -18)])
    draw_colored_polygon(roof, Color(0.55, 0.72, 0.38))
    rr(Rect2(center.x - 16, center.y + 4, 32, 38), Color(0.45, 0.30, 0.20), 5)
    rr(Rect2(center.x - 44, center.y - 8, 20, 20), Color(0.99, 0.88, 0.55), 4)
    rr(Rect2(center.x + 24, center.y - 8, 20, 20), Color(0.99, 0.88, 0.55), 4)
    # pizza sign
    var sign_c: Vector2 = center + Vector2(0, -72)
    circ(sign_c, 30, Color(0.99, 0.82, 0.45))
    ring(sign_c, 30, Color(0.85, 0.55, 0.25), 6.0)
    for k in range(5):
        var ang: float = float(k) * TAU / 5.0 + 0.4
        circ(sign_c + Vector2(cos(ang), sin(ang)) * 16.0, 7, Color(0.88, 0.32, 0.28))
    txt("PIZZA", center.x, center.y + 68, 26, Color(0.55, 0.24, 0.16), 140)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.55, 0.72, 0.55), Color(0.72, 0.84, 0.62))
    var m: Rect2 = _map_rect()
    rr(Rect2(m.position.x - 12, m.position.y - 12, m.size.x + 24, m.size.y + 24), Color(0.94, 0.90, 0.78), 18)
    rr_outline(Rect2(m.position.x - 12, m.position.y - 12, m.size.x + 24, m.size.y + 24), Color(0.82, 0.36, 0.28), 18, 4)
    # city blocks, park and river under the roads
    for bx in range(4):
        for by in range(3):
            var block: Rect2 = Rect2(m.position.x + 24.0 + float(bx) * (m.size.x - 48.0) / 4.0, m.position.y + 20.0 + float(by) *
                (m.size.y - 40.0) / 3.0, (m.size.x - 48.0) / 4.0 - 26.0, (m.size.y - 40.0) / 3.0 - 24.0)
            var bcol: Color = Color(0.88, 0.85, 0.72) if (bx + by) % 2 == 0 else Color(0.80, 0.86, 0.68)
            rr(block, bcol, 12)
    circ(m.position + Vector2(m.size.x * 0.90, m.size.y * 0.12), 54, Color(0.55, 0.82, 0.52, 0.8))
    circ(m.position + Vector2(m.size.x * 0.06, m.size.y * 0.42), 44, Color(0.55, 0.82, 0.52, 0.8))
    for i in range(14):
        var tx: float = m.position.x + fmod(float(i) * 173.0, m.size.x - 60.0) + 30.0
        var ty: float = m.position.y + fmod(float(i) * 211.0, m.size.y - 60.0) + 30.0
        circ(Vector2(tx, ty), 13, Color(0.42, 0.72, 0.42, 0.85))
        circ(Vector2(tx - 4, ty - 5), 8, Color(0.55, 0.82, 0.50, 0.9))
    # road grid
    for i in range(1, 4):
        var rx: float = m.position.x + m.size.x * float(i) / 4.0
        draw_line(Vector2(rx, m.position.y + 8), Vector2(rx, m.position.y + m.size.y - 8), Color(0.72, 0.70, 0.66), 16.0)
        draw_line(Vector2(rx, m.position.y + 8), Vector2(rx, m.position.y + m.size.y - 8), Color(1, 1, 1, 0.55), 3.0)
    for j in range(1, 3):
        var ry: float = m.position.y + m.size.y * float(j) / 3.0
        draw_line(Vector2(m.position.x + 8, ry), Vector2(m.position.x + m.size.x - 8, ry), Color(0.72, 0.70, 0.66), 16.0)
        draw_line(Vector2(m.position.x + 8, ry), Vector2(m.position.x + m.size.x - 8, ry), Color(1, 1, 1, 0.55), 3.0)
    # route polyline
    var points: Array = [_pizzeria_px()]
    for idx in route:
        points.append(_stop_px(int(idx)))
    if state == "judged" or state == "over":
        points.append(_pizzeria_px())
    var route_col: Color = Color(0.98, 0.45, 0.25)
    if state == "judged":
        route_col = Color(0.36, 0.82, 0.46) if last_passed else Color(0.90, 0.35, 0.32)
    for i in range(points.size() - 1):
        var a: Vector2 = points[i]
        var b: Vector2 = points[i + 1]
        draw_line(a, b, Color(1, 1, 1, 0.9), 13.0)
        draw_line(a, b, route_col, 8.0)
        var mid: Vector2 = (a + b) * 0.5
        var dir_v: Vector2 = (b - a).normalized()
        var perp: Vector2 = Vector2(-dir_v.y, dir_v.x)
        var arrow: PackedVector2Array = PackedVector2Array([ mid + dir_v * 16.0, mid - dir_v * 10.0 + perp * 10.0,
            mid - dir_v * 10.0 - perp * 10.0])
        draw_colored_polygon(arrow, route_col)
    _draw_pizzeria(_pizzeria_px())
    for i in range(_stop_count()):
        var order_no: int = 0
        for k in range(route.size()):
            if int(route[k]) == i:
                order_no = k + 1
        _draw_house(_stop_px(i), order_no)
    # planning panel
    var panel: Rect2 = _panel_rect()
    rr(panel, Color(0.30, 0.16, 0.13, 0.95), 18)
    rr_outline(panel, Color(0.99, 0.82, 0.40), 18, 3)
    var px: float = panel.get_center().x
    txt("ROUTE PLAN", px, panel.position.y + 44, 32, Color(0.99, 0.85, 0.45), panel.size.x - 20.0)
    for i in range(3):
        var pip: Vector2 = Vector2(px - 56.0 + float(i) * 56.0, panel.position.y + 88.0)
        var pcol: Color = Color(1, 1, 1, 0.25)
        if i < round_results.size():
            pcol = Color(0.55, 0.95, 0.65) if bool(round_results[i]) else Color(0.95, 0.45, 0.38)
        elif i == round_i:
            pcol = Color(0.99, 0.82, 0.40)
        circ(pip, 20, pcol)
        txt(str(i + 1), pip.x, pip.y + 10, 28, Color(0.30, 0.16, 0.13), 40)
    var live_km: float = _route_length_px(route, state == "judged") * KM_PER_PX
    txt("ROUTE  %.1f km" % live_km, px, panel.position.y + 152, 36, Color.WHITE, panel.size.x - 20.0)
    txt("PAR  %.1f km" % (par_px * KM_PER_PX), px, panel.position.y + 196, 30, Color(0.99, 0.85, 0.45), panel.size.x - 20.0)
    txt("PASS UNDER %.1f km" % (par_px * PASS_FACTOR * KM_PER_PX), px, panel.position.y + 236, 25, Color(1, 1, 1, 0.80),
        panel.size.x - 20.0)
    # efficiency meter against the pass line
    var meter: Rect2 = Rect2(panel.position.x + 24, panel.position.y + 258, panel.size.x - 48.0, 26)
    rr(meter, Color(0, 0, 0, 0.55), 10)
    var mfrac: float = clampf(live_km / maxf(par_px * PASS_FACTOR * KM_PER_PX, 0.1), 0.0, 1.0)
    var mcol: Color = Color(0.45, 0.90, 0.55) if mfrac < 0.8 else Color(0.95, 0.55, 0.35)
    rr(Rect2(meter.position.x, meter.position.y, meter.size.x * mfrac, meter.size.y), mcol, 10)
    txt("%d OF %d STOPS" % [route.size(), _stop_count()], px, panel.position.y + 322, 28, Color.WHITE, panel.size.x - 20.0)
    var undo_r: Rect2 = _undo_rect()
    var undo_on: bool = state == "play" and route.size() > 0
    rr(undo_r, Color(0.98, 0.62, 0.28) if undo_on
        else Color(1, 1, 1, 0.18), 16)
    txt("UNDO LAST", undo_r.get_center().x, undo_r.get_center().y + 12, 32,
        Color(0.24, 0.14, 0.08) if undo_on else Color(1, 1, 1, 0.55), undo_r.size.x - 16.0)
    var clear_r: Rect2 = _clear_rect()
    rr(clear_r, Color(0.90, 0.40, 0.34) if undo_on
        else Color(1, 1, 1, 0.18), 16)
    txt("CLEAR ROUTE", clear_r.get_center().x, clear_r.get_center().y + 12, 32, Color.WHITE if undo_on else Color(1, 1, 1, 0.55),
        clear_r.size.x - 16.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol2: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol2.r, pcol2.g, pcol2.b, a2))
    var pill: Rect2 = Rect2(50, H - 76, W - 100, 52)
    rr(pill, Color(0.30, 0.16, 0.13, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Tap houses in order - shorter route, happier pizza!"
    txt(line, W * 0.5, H - 42, 25, Color.WHITE, W - 130.0)

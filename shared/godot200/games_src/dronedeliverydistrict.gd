extends "res://scripts/game_base.gd"
## Drone Delivery District — landscape flying arcade. Tap anywhere and
## the drone steers smoothly to that point (drag to keep guiding it).
## Hover over the depot pad to load a package, then fly it to the lit
## balcony. Buildings are solid: hitting one bounces the drone and costs
## a heart. Deliver 5 packages before the battery runs out.

const QUOTA: int = 5
const BATTERY_TIME: float = 150.0
const MAX_SPEED: float = 360.0
const DRONE_R: float = 26.0
# [x_frac, width_frac, top_frac, balcony_side, balcony_y_frac]
const BUILDING_DEFS: Array = [ [0.22, 0.09, 0.42, -1, 0.55], [0.38, 0.10, 0.30, 1, 0.45], [0.54, 0.09, 0.50, -1, 0.62],
    [0.69, 0.10, 0.36, 1, 0.50], [0.85, 0.09, 0.46, -1, 0.58], ]
const BUILDING_COLS: Array = [Color(0.55, 0.48, 0.66), Color(0.48, 0.60, 0.72),
    Color(0.68, 0.55, 0.46), Color(0.50, 0.68, 0.60), Color(0.62, 0.50, 0.58)]

var drone: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var target: Vector2 = Vector2.ZERO
var loaded: bool = false
var delivered: int = 0
var hearts: int = 3
var battery: float = BATTERY_TIME
var balcony_order: Array = []
var order_i: int = 0
var invuln_t: float = 0.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Drone Delivery District", "tagline": "Five rooftop drops before the battery dies!",
        "howto": ["Tap where the drone should fly.", "Hover over the depot to load a package.", "Deliver to the glowing balcony.",
            "Buildings hurt - mind the walls!"], "bg": Color(0.16, 0.22, 0.42), "accent": Color(0.45, 0.88, 0.95),
        "accent2": Color(0.99, 0.80, 0.40)}

func start_game() -> void:
    drone = _depot_pos() + Vector2(0, -140)
    vel = Vector2.ZERO
    target = drone
    loaded = false
    delivered = 0
    hearts = 3
    battery = BATTERY_TIME
    balcony_order = [2, 0, 4, 1, 3]
    order_i = 0
    invuln_t = 0.0
    state = "play"
    particles = []
    msg = "Tap the depot pad to load your first package!"
    msg_t = 3.4
    _update_hud()

func _ground_y() -> float:
    return H - 92.0

func _depot_pos() -> Vector2:
    return Vector2(120.0, _ground_y() - 26.0)

func _building_rect(i: int) -> Rect2:
    var def: Array = BUILDING_DEFS[i]
    var top: float = top_pad + float(def[2]) * (H - top_pad - 110.0)
    return Rect2(float(def[0]) * W, top, float(def[1]) * W, _ground_y() - top)

func _balcony_pos(i: int) -> Vector2:
    var def: Array = BUILDING_DEFS[i]
    var rect: Rect2 = _building_rect(i)
    var side: int = int(def[3])
    var bx: float = rect.position.x - 40.0 if side < 0 else rect.position.x + rect.size.x + 40.0
    var by: float = top_pad + float(def[4]) * (H - top_pad - 110.0)
    return Vector2(bx, by)

func _lit_balcony() -> int:
    if order_i >= balcony_order.size():
        return -1
    return int(balcony_order[order_i])

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("DELIVERED %d/%d   HEARTS %d   BATTERY %d" % [delivered, QUOTA, hearts, maxi(0, int(ceil(battery)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220), rng.randf_range(-300, -60)), "t": 0.0, "col": col})

func set_target(p: Vector2) -> void:
    target = Vector2(clampf(p.x, 40.0, W - 40.0), clampf(p.y, top_pad + 36.0, _ground_y() - 30.0))

func _damage() -> void:
    if invuln_t > 0.0 or state != "play":
        return
    invuln_t = 1.2
    hearts -= 1
    _sfx("hurt", 0.9)
    _burst(drone, Color(0.98, 0.60, 0.30), 20)
    msg = "Building scrape! Hearts %d" % hearts
    msg_t = 2.0
    _update_hud()
    if hearts <= 0:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "DRONE DOWN - %d DELIVERED" % delivered)

func _collide_buildings() -> void:
    for i in range(BUILDING_DEFS.size()):
        var rect: Rect2 = _building_rect(i)
        var closest: Vector2 = Vector2( clampf(drone.x, rect.position.x, rect.position.x + rect.size.x),
            clampf(drone.y, rect.position.y, rect.position.y + rect.size.y))
        var diff: Vector2 = drone - closest
        var dist: float = diff.length()
        if dist >= DRONE_R:
            continue
        var normal: Vector2 = Vector2(0, -1)
        if dist > 0.01:
            normal = diff / dist
        drone = closest + normal * DRONE_R
        var vn: float = vel.dot(normal)
        if vn < 0.0:
            vel = vel - normal * vn * 1.55
            if vn < -55.0:
                _damage()
            else:
                _sfx("hit", 0.7)

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if invuln_t > 0.0:
        invuln_t -= delta
    if state == "play":
        battery -= delta
        if battery <= 0.0:
            battery = 0.0
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "BATTERY FLAT - %d DELIVERED" % delivered)
        # steering: desired velocity eases in as the target nears
        var to_target: Vector2 = target - drone
        var dist: float = to_target.length()
        var desired: Vector2 = Vector2.ZERO
        if dist > 4.0:
            desired = to_target.normalized() * minf(MAX_SPEED, 60.0 + dist * 2.2)
        var blend: float = clampf(delta * 3.2, 0.0, 1.0)
        vel = vel.lerp(desired, blend)
        drone += vel * delta
        drone.x = clampf(drone.x, 36.0, W - 36.0)
        drone.y = clampf(drone.y, top_pad + 34.0, _ground_y() - 28.0)
        _collide_buildings()
        # depot loading
        if not loaded and drone.distance_to(_depot_pos()) < 62.0:
            loaded = true
            _sfx("power", 1.05)
            _burst(drone + Vector2(0, 26), Color(0.99, 0.85, 0.40), 16)
            msg = "Package loaded! Fly to the glowing balcony."
            msg_t = 2.6
        # balcony delivery
        var lit: int = _lit_balcony()
        if loaded and lit >= 0 and drone.distance_to(_balcony_pos(lit)) < 54.0:
            loaded = false
            delivered += 1
            order_i += 1
            if ctx != null:
                ctx.add_score(200)
            _burst(_balcony_pos(lit), Color(0.55, 0.95, 0.65), 28)
            _sfx("coin", 1.0 + float(delivered) * 0.05)
            if delivered >= QUOTA:
                state = "over"
                if ctx != null:
                    ctx.add_score(int(battery) * 2)
                    ctx.end_game(true, "ALL 5 PACKAGES DELIVERED!")
                _sfx("win")
            else:
                msg = "Delivered! %d of %d. Back to the depot." % [ delivered, QUOTA]
                msg_t = 2.6
            _update_hud()
        if int(battery) != int(battery + delta):
            _update_hud()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var pvel: Vector2 = d["vel"]
        pvel.y += 480.0 * delta
        d["vel"] = pvel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + pvel * delta
        if float(d["t"]) < 0.9:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        set_target(press_pos(event))
        _sfx("tap", 1.1)
    elif event is InputEventScreenDrag:
        set_target(press_pos(event))

func _fly_toward(goal: Vector2, max_steps: int) -> int:
    set_target(goal)
    var steps: int = 0
    while steps < max_steps and state == "play":
        process_game(0.05)
        steps += 1
        if drone.distance_to(goal) < 26.0 and vel.length() < 90.0:
            break
    return steps

func smoke_exercise() -> Dictionary:
    var before: int = delivered
    var steps: int = 0
    var lane_y: float = top_pad + 58.0
    if not loaded:
        # load at the depot via the clear lane above every roof
        steps += _fly_toward(Vector2(drone.x, lane_y), 240)
        steps += _fly_toward(Vector2(_depot_pos().x, lane_y), 360)
        steps += _fly_toward(_depot_pos(), 240)
    var was_loaded: bool = loaded
    if loaded and delivered <= before:
        var lit: int = _lit_balcony()
        var balcony: Vector2 = _balcony_pos(lit)
        # climb to the clear lane above every roof, cross, then descend
        steps += _fly_toward(Vector2(drone.x, lane_y), 240)
        steps += _fly_toward(Vector2(balcony.x, lane_y), 360)
        var guard: int = 0
        set_target(balcony)
        while delivered <= before and guard < 300 and state == "play":
            process_game(0.05)
            guard += 1
        steps += guard
    return {"ok": delivered > before, "delivered": delivered, "loaded_first": was_loaded, "hearts": hearts, "steps": steps}

func _draw_building(i: int) -> void:
    var rect: Rect2 = _building_rect(i)
    var col: Color = BUILDING_COLS[i]
    rr(Rect2(rect.position.x + 5, rect.position.y + 6, rect.size.x, rect.size.y), Color(0, 0, 0, 0.25), 8)
    rr(rect, col, 8)
    rr(Rect2(rect.position.x - 4, rect.position.y - 10, rect.size.x + 8, 18), Color(col.r * 0.72, col.g * 0.72, col.b * 0.72), 6)
    var cols_n: int = maxi(2, int(rect.size.x / 44.0))
    var rows_n: int = maxi(2, int(rect.size.y / 56.0))
    for wy in range(rows_n):
        for wx in range(cols_n):
            var lit: bool = (i * 7 + wx * 3 + wy * 5) % 3 != 0
            rr(Rect2(rect.position.x + 14.0 + float(wx) * 44.0, rect.position.y + 22.0 + float(wy) * 56.0, 26, 32),
                Color(0.99, 0.88, 0.55) if lit else Color(0.30, 0.38, 0.52), 5)
    # balcony platform + rail
    var bp: Vector2 = _balcony_pos(i)
    var def: Array = BUILDING_DEFS[i]
    var side: int = int(def[3])
    var plat: Rect2 = Rect2(bp.x - 40, bp.y + 16, 80, 14)
    rr(plat, Color(0.36, 0.34, 0.40), 5)
    var strut_from: Vector2 = Vector2( rect.position.x if side < 0 else rect.position.x + rect.size.x, bp.y + 52)
    draw_line(Vector2(bp.x, bp.y + 30), strut_from, Color(0.36, 0.34, 0.40), 6.0)
    for k in range(5):
        var rx: float = bp.x - 36.0 + float(k) * 18.0
        draw_line(Vector2(rx, bp.y + 16), Vector2(rx, bp.y - 6), Color(0.85, 0.88, 0.92), 4.0)
    draw_line(Vector2(bp.x - 38, bp.y - 6), Vector2(bp.x + 38, bp.y - 6), Color(0.85, 0.88, 0.92), 4.0)
    # door onto the balcony
    var door_x: float = rect.position.x + 6.0 if side < 0 else rect.position.x + rect.size.x - 34.0
    rr(Rect2(door_x, bp.y - 44, 28, 60), Color(0.30, 0.24, 0.20), 5)
    if i == _lit_balcony() and state == "play":
        var pulse: float = 0.65 + sin(time * 5.0) * 0.35
        ring(bp, 52.0 + sin(time * 5.0) * 5.0, Color(0.55, 0.98, 0.62, pulse), 5.0)
        circ(bp + Vector2(0, -66), 24, Color(0.36, 0.82, 0.46, 0.95))
        txt("DROP", bp.x, bp.y - 57, 20, Color.WHITE, 70)
        star(bp + Vector2(0, -108 + sin(time * 4.0) * 5.0), 17, Color(0.99, 0.85, 0.40))

func _draw_drone() -> void:
    var tilt: float = clampf(vel.x * 0.00045, -0.28, 0.28)
    var f: Vector2 = Vector2(sin(tilt), -cos(tilt))
    var perp: Vector2 = Vector2(-f.y, f.x)
    var blink: bool = invuln_t > 0.0 and int(time * 10.0) % 2 == 0
    var body_col: Color = Color(0.95, 0.45, 0.40) if blink else Color(0.30, 0.36, 0.48)
    # arms + spinning rotors
    for s1 in [-1.0, 1.0]:
        var side: float = s1
        var hub: Vector2 = drone + perp * side * 44.0 + f * 6.0
        draw_line(drone, hub, body_col, 9.0)
        var spin: float = sin(time * 55.0 + side) * 34.0
        draw_line(hub - perp * spin, hub + perp * spin, Color(0.92, 0.95, 1.0, 0.85), 5.0)
        draw_line(hub - f * spin * 0.35, hub + f * spin * 0.35, Color(0.92, 0.95, 1.0, 0.45), 4.0)
        circ(hub, 8, Color(0.20, 0.24, 0.34))
        circ(hub + f * -10.0, 5, Color(0.55, 0.98, 0.62) if side < 0 else Color(0.98, 0.45, 0.40))
    var body: PackedVector2Array = PackedVector2Array([ drone + f * 20.0 - perp * 30.0, drone + f * 20.0 + perp * 30.0,
        drone - f * 18.0 + perp * 24.0, drone - f * 18.0 - perp * 24.0])
    draw_colored_polygon(body, body_col)
    circ(drone + f * 6.0, 13, Color(0.45, 0.88, 0.95))
    circ(drone + f * 10.0 + perp * 4.0, 5, Color(1, 1, 1, 0.85))
    # legs and package
    draw_line(drone - f * 14.0 - perp * 18.0, drone - f * 34.0 - perp * 22.0, body_col, 6.0)
    draw_line(drone - f * 14.0 + perp * 18.0, drone - f * 34.0 + perp * 22.0, body_col, 6.0)
    if loaded:
        var pkg: Vector2 = drone - f * 40.0
        rr(Rect2(pkg.x - 24, pkg.y - 18, 48, 38), Color(0.80, 0.62, 0.40), 6)
        rr_outline(Rect2(pkg.x - 24, pkg.y - 18, 48, 38), Color(0.55, 0.40, 0.24), 6, 3)
        draw_line(pkg + Vector2(-24, 0), pkg + Vector2(24, 0), Color(0.55, 0.40, 0.24), 4.0)
        draw_line(pkg + Vector2(0, -18), pkg + Vector2(0, 20), Color(0.55, 0.40, 0.24), 4.0)
        txt("PKG", pkg.x, pkg.y + 7, 17, Color(0.40, 0.28, 0.16), 48)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.30, 0.42, 0.72), Color(0.98, 0.72, 0.52))
    circ(Vector2(W * 0.90, top_pad + 66), 42, Color(0.99, 0.88, 0.55, 0.95))
    ring(Vector2(W * 0.90, top_pad + 66), 56, Color(0.99, 0.88, 0.55, 0.45), 5.0)
    for i in range(6):
        var cx: float = fmod(float(i) * 263.0 + time * 14.0, W + 220.0) - 110.0
        var cy: float = top_pad + 44.0 + fmod(float(i) * 67.0, 120.0)
        circ(Vector2(cx, cy), 30, Color(1, 1, 1, 0.75))
        circ(Vector2(cx + 34, cy + 6), 22, Color(1, 1, 1, 0.70))
        circ(Vector2(cx - 34, cy + 8), 20, Color(1, 1, 1, 0.65))
    # distant skyline
    for i in range(9):
        var bw: float = W / 9.0
        var bh: float = 120.0 + fmod(float(i) * 83.0, 150.0)
        rr(Rect2(float(i) * bw + 6, _ground_y() - bh, bw - 12, bh), Color(0.42, 0.46, 0.64, 0.55), 6)
    # ground + street
    rr(Rect2(0, _ground_y(), W, H - _ground_y()), Color(0.34, 0.36, 0.42), 0)
    rr(Rect2(0, _ground_y(), W, 8), Color(0.55, 0.58, 0.64), 0)
    var dash_x: float = 30.0 + fmod(time * 30.0, 90.0)
    while dash_x < W - 40.0:
        rr(Rect2(dash_x, _ground_y() + 26, 46, 7), Color(0.99, 0.85, 0.45, 0.8), 3)
        dash_x += 90.0
    for i in range(BUILDING_DEFS.size()):
        _draw_building(i)
    # depot pad
    var depot: Vector2 = _depot_pos()
    rr(Rect2(depot.x - 74, depot.y - 8, 148, 40), Color(0.24, 0.30, 0.42), 10)
    rr_outline(Rect2(depot.x - 74, depot.y - 8, 148, 40), Color(0.99, 0.85, 0.40) if not loaded else Color(1, 1, 1, 0.45), 10, 4)
    circ(depot + Vector2(0, 12), 17, Color(0.99, 0.85, 0.40))
    txt("H", depot.x, depot.y + 20, 24, Color(0.24, 0.30, 0.42), 34)
    txt("DEPOT", depot.x, depot.y - 24, 24, Color.WHITE, 150)
    if not loaded and state == "play":
        ring(depot, 66.0 + sin(time * 5.0) * 5.0, Color(0.99, 0.85, 0.40), 4.0)
    # target marker
    if state == "play" and drone.distance_to(target) > 30.0:
        ring(target, 22.0 + sin(time * 6.0) * 4.0, Color(1, 1, 1, 0.85), 4.0)
        circ(target, 5, Color(1, 1, 1, 0.9))
        var steps_n: int = 8
        for k in range(1, steps_n):
            var tp: Vector2 = drone.lerp(target, float(k) / float(steps_n))
            circ(tp, 4, Color(1, 1, 1, 0.35))
    _draw_drone()
    # battery gauge + pips
    var bar: Rect2 = Rect2(36, top_pad + 18, 300, 28)
    rr(Rect2(bar.position.x - 8, bar.position.y - 8, bar.size.x + 16, bar.size.y + 16), Color(0.10, 0.16, 0.30, 0.85), 12)
    rr(bar, Color(0, 0, 0, 0.55), 9)
    var bfrac: float = clampf(battery / BATTERY_TIME, 0.0, 1.0)
    rr(Rect2(bar.position.x, bar.position.y, bar.size.x * bfrac, bar.size.y), Color(0.45, 0.90, 0.55) if battery > 35.0
        else Color(0.95, 0.45, 0.38), 9)
    txt("BATTERY %d" % maxi(0, int(ceil(battery))), bar.get_center().x, bar.get_center().y + 8, 22, Color.WHITE, 280)
    for i in range(QUOTA):
        var pip: Vector2 = Vector2(W - 260.0 + float(i) * 52.0, top_pad + 32.0)
        circ(pip, 19, Color(0.55, 0.95, 0.65) if i < delivered
            else Color(1, 1, 1, 0.30))
        txt("P", pip.x, pip.y + 9, 24, Color(0.14, 0.24, 0.18), 38)
    for i in range(3):
        var hp: Vector2 = Vector2(W - 260.0 + float(i) * 52.0, top_pad + 82.0)
        var hcol: Color = Color(0.95, 0.42, 0.48) if i < hearts else Color(1, 1, 1, 0.25)
        circ(hp + Vector2(-8, -4), 10, hcol)
        circ(hp + Vector2(8, -4), 10, hcol)
        var tri: PackedVector2Array = PackedVector2Array([ hp + Vector2(-16, 0), hp + Vector2(16, 0), hp + Vector2(0, 18)])
        draw_colored_polygon(tri, hcol)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(50, H - 76, W - 100, 52)
    rr(pill, Color(0.10, 0.16, 0.30, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Tap to fly - depot loads, glowing balcony delivers."
    txt(line, W * 0.5, H - 42, 25, Color.WHITE, W - 130.0)

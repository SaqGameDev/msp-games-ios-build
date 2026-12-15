extends "res://scripts/game_base.gd"
## Duck Pond Hook - portrait carnival pond.
## Rubber ducks swim in three circular lanes at different speeds
## and directions. The hook hangs over one fixed point at the
## top of the pond: tap HOOK (or tap the pond) to drop it, and
## if a duck is inside the glowing ring when the hook reaches
## the water, you catch it and reveal its ticket value. The
## golden duck is fast and worth a fortune. Eight catches or
## ninety seconds - reach the ticket target to win.

const POND_CENTER: Vector2 = Vector2(360.0, 642.0)
const HOOK_POINT: Vector2 = Vector2(360.0, 362.0)
const HOOK_RADIUS: float = 66.0
const CATCHES_TOTAL: int = 8
const TIME_TOTAL: float = 90.0
const TARGET_TICKETS: int = 260
const LANE_RX: Array = [118.0, 202.0, 282.0]
const LANE_RY: Array = [214.0, 268.0, 302.0]
const LANE_SPEED: Array = [0.62, -0.46, 0.34]

var catches: int = 0
var tickets: int = 0
var time_left: float = TIME_TOTAL
var ducks: Array = []
var state: String = "play"
var hook_state: String = "ready"
var hook_t: float = 0.0
var hook_y: float = 310.0
var caught_duck: Dictionary = {}
var reveal_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var flash_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Duck Pond Hook", "tagline": "Time the hook. Catch the golden duck!", "howto": ["Ducks circle the pond in three lanes.", "Tap HOOK as a duck crosses the glowing ring.", "Catch it to reveal its ticket value.", "8 catches or 90 seconds - win 260 tickets!"], "bg": Color(0.08, 0.34, 0.48), "accent": Color(0.99, 0.82, 0.36), "accent2": Color(0.52, 0.92, 0.86)}

func duck_pos(center: Vector2, rx: float, ry: float, angle: float) -> Vector2:
    return center + Vector2(cos(angle) * rx, sin(angle) * ry)

func catch_success(dist: float) -> bool:
    return dist <= HOOK_RADIUS

func duck_value(kind: int) -> int:
    if kind == 3:
        return 150
    if kind == 2:
        return 80
    if kind == 1:
        return 50
    return 30

func lane_speed(lane: int) -> float:
    return float(LANE_SPEED[clampi(lane, 0, 2)])

func lane_radii(lane: int) -> Vector2:
    var safe_lane: int = clampi(lane, 0, 2)
    return Vector2(float(LANE_RX[safe_lane]), float(LANE_RY[safe_lane]))

func start_game() -> void:
    catches = 0
    tickets = 0
    time_left = TIME_TOTAL
    state = "play"
    hook_state = "ready"
    hook_t = 0.0
    hook_y = 310.0
    caught_duck = {}
    reveal_t = 0.0
    particles = []
    flash_t = 0.0
    ducks = []
    for lane in range(3):
        var count: int = 5 - lane
        for i in range(count):
            var angle: float = TAU * float(i) / float(count) + float(lane) * 0.7
            ducks.append(_make_duck(lane, angle, false))
    ducks.append(_make_duck(0, 2.4, true))
    msg = "Tap HOOK as a duck crosses the glowing ring!"
    msg_t = 3.4
    _update_hud()

func _make_duck(lane: int, angle: float, golden: bool) -> Dictionary:
    var kind: int = 0
    if golden:
        kind = 3
    else:
        var roll: float = rng.randf()
        if roll > 0.82:
            kind = 2
        elif roll > 0.48:
            kind = 1
    var speed_scale: float = rng.randf_range(0.92, 1.10)
    if golden:
        speed_scale = 1.55
    return {"lane": lane, "angle": angle, "kind": kind, "speed_scale": speed_scale, "phase": rng.randf_range(0.0, TAU)}

func _duck_screen_pos(duck: Dictionary) -> Vector2:
    var radii: Vector2 = lane_radii(int(duck["lane"]))
    return duck_pos(POND_CENTER, radii.x, radii.y, float(duck["angle"]))

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("CAUGHT %d/%d   TICKETS %d/%d   %ds" % [catches, CATCHES_TOTAL, tickets, TARGET_TICKETS, int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220.0, 220.0), rng.randf_range(-340.0, -50.0)), "t": 0.0, "col": col})

func _hook_rect() -> Rect2:
    return Rect2(W * 0.5 - 150.0, H - 262.0, 300.0, 98.0)

func _drop_hook() -> void:
    if state != "play" or hook_state != "ready":
        return
    hook_state = "dropping"
    hook_t = 0.0
    flash_t = 0.18
    _sfx("tap", 0.85)

func _resolve_hook() -> void:
    var best_i: int = -1
    var best_dist: float = 99999.0
    for i in range(ducks.size()):
        var duck: Dictionary = ducks[i]
        var dist: float = _duck_screen_pos(duck).distance_to(HOOK_POINT)
        if catch_success(dist) and dist < best_dist:
            best_dist = dist
            best_i = i
    if best_i >= 0:
        caught_duck = ducks[best_i]
        ducks.remove_at(best_i)
        var kind: int = int(caught_duck["kind"])
        var value: int = duck_value(kind)
        catches += 1
        tickets += value
        if ctx != null:
            ctx.add_score(value)
        hook_state = "lifting"
        reveal_t = 1.5
        _burst(HOOK_POINT, Color(0.99, 0.86, 0.42), 28)
        if kind == 3:
            _sfx("win", 1.2)
            msg = "GOLDEN DUCK! +%d tickets!" % value
        else:
            _sfx("coin", 1.05)
            msg = "Caught one! +%d tickets. %d/%d" % [value, tickets, TARGET_TICKETS]
        msg_t = 2.6
    else:
        hook_state = "lifting"
        reveal_t = 0.0
        _sfx("bad", 0.85)
        _burst(HOOK_POINT, Color(0.75, 0.92, 1.0), 14)
        msg = "Splash! No duck in the ring that time."
        msg_t = 2.2
    _update_hud()

func _finish() -> void:
    state = "over"
    _update_hud()
    if ctx == null:
        return
    if tickets >= TARGET_TICKETS:
        ctx.add_score(150)
        ctx.end_game(true, "POND CHAMPION! %d TICKETS +150" % tickets)
    else:
        ctx.end_game(false, "%d TICKETS - NEEDED %d" % [tickets, TARGET_TICKETS])

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
    if state == "play":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            _finish()
        for i in range(ducks.size()):
            var duck: Dictionary = ducks[i]
            var speed: float = lane_speed(int(duck["lane"])) * float(duck["speed_scale"])
            duck["angle"] = float(duck["angle"]) + speed * delta
            ducks[i] = duck
        if hook_state == "dropping":
            hook_t += delta / 0.45
            hook_y = lerpf(310.0, HOOK_POINT.y - 18.0, clampf(hook_t, 0.0, 1.0))
            if hook_t >= 1.0:
                _resolve_hook()
        elif hook_state == "lifting":
            hook_y -= 330.0 * delta
            if reveal_t > 0.0:
                reveal_t -= delta
            if hook_y <= 310.0:
                hook_y = 310.0
                hook_state = "ready"
                if not caught_duck.is_empty():
                    var was_golden: bool = int(caught_duck["kind"]) == 3
                    var lane: int = int(caught_duck["lane"])
                    caught_duck = {}
                    if catches < CATCHES_TOTAL:
                        ducks.append(_make_duck(lane, rng.randf_range(0.0, TAU), was_golden and rng.randf() < 0.5))
                if catches >= CATCHES_TOTAL and state == "play":
                    _finish()
        _update_hud()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 540.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.0:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        var p: Vector2 = press_pos(event)
        if _hook_rect().has_point(p) or p.y < H - 300.0:
            _drop_hook()

func smoke_exercise() -> Dictionary:
    var center: Vector2 = Vector2(360.0, 642.0)
    var east: Vector2 = duck_pos(center, 118.0, 128.0, 0.0)
    var south: Vector2 = duck_pos(center, 118.0, 128.0, PI * 0.5)
    var north: Vector2 = duck_pos(center, 282.0, 302.0, -PI * 0.5)
    var pos_ok: bool = absf(east.x - 478.0) < 0.0001 and absf(east.y - 642.0) < 0.0001
    pos_ok = pos_ok and absf(south.x - 360.0) < 0.0001 and absf(south.y - 770.0) < 0.0001
    pos_ok = pos_ok and absf(north.x - 360.0) < 0.0001 and absf(north.y - 340.0) < 0.0001
    var catch_ok: bool = catch_success(66.0) and not catch_success(67.0) and catch_success(0.0)
    var value_ok: bool = duck_value(0) == 30 and duck_value(1) == 50
    value_ok = value_ok and duck_value(2) == 80 and duck_value(3) == 150
    var lane_ok: bool = absf(lane_speed(0) - 0.62) < 0.0001
    lane_ok = lane_ok and absf(lane_speed(1) + 0.46) < 0.0001
    lane_ok = lane_ok and absf(lane_speed(2) - 0.34) < 0.0001
    var radii: Vector2 = lane_radii(1)
    lane_ok = lane_ok and absf(radii.x - 202.0) < 0.0001 and absf(radii.y - 268.0) < 0.0001
    var ok: bool = pos_ok and catch_ok and value_ok and lane_ok and CATCHES_TOTAL == 8
    return {"ok": ok, "golden_value": duck_value(3), "hook_radius": HOOK_RADIUS, "north_y": north.y}

func _draw_duck(duck: Dictionary, at: Vector2, scale_factor: float) -> void:
    var kind: int = int(duck["kind"])
    var angle: float = float(duck["angle"])
    var speed: float = lane_speed(int(duck["lane"]))
    var vel_x: float = -sin(angle) * speed
    var facing: float = 1.0 if vel_x >= 0.0 else -1.0
    if scale_factor > 1.05:
        facing = 1.0
    var bob: float = sin(time * 3.4 + float(duck["phase"])) * 4.0
    var p: Vector2 = at + Vector2(0.0, bob)
    var s: float = scale_factor
    var body: Color = Color(0.99, 0.82, 0.32)
    if kind == 1:
        body = Color(0.62, 0.88, 0.96)
    elif kind == 2:
        body = Color(0.98, 0.62, 0.72)
    elif kind == 3:
        body = Color(0.99, 0.72, 0.20)
        circ(p, 52.0 * s, Color(0.99, 0.86, 0.42, 0.30 + sin(time * 5.0) * 0.10))
    circ(p + Vector2(0.0, 24.0 * s), 34.0 * s, Color(0, 0, 0, 0.18))
    ring(p + Vector2(0.0, 22.0 * s), 38.0 * s, Color(1, 1, 1, 0.35), 3.0)
    var tail: PackedVector2Array = PackedVector2Array([p + Vector2(-facing * 30.0 * s, 2.0 * s), p + Vector2(-facing * 52.0 * s, -16.0 * s), p + Vector2(-facing * 44.0 * s, 12.0 * s)])
    draw_colored_polygon(tail, body)
    circ(p, 32.0 * s, body)
    circ(p + Vector2(facing * 6.0 * s, 8.0 * s), 23.0 * s, Color(1, 1, 1, 0.24))
    draw_arc(p + Vector2(-facing * 2.0 * s, 2.0 * s), 17.0 * s, 0.2, PI - 0.4, 22, Color(0, 0, 0, 0.18), 5.0 * s, true)
    circ(p + Vector2(facing * 28.0 * s, -24.0 * s), 20.0 * s, body)
    var beak: PackedVector2Array = PackedVector2Array([p + Vector2(facing * 42.0 * s, -28.0 * s), p + Vector2(facing * 66.0 * s, -20.0 * s), p + Vector2(facing * 42.0 * s, -12.0 * s)])
    draw_colored_polygon(beak, Color(0.97, 0.55, 0.24))
    circ(p + Vector2(facing * 33.0 * s, -29.0 * s), 5.0 * s, Color(0.16, 0.14, 0.18))
    circ(p + Vector2(facing * 35.0 * s, -31.0 * s), 2.0 * s, Color.WHITE)
    if kind == 3:
        star(p + Vector2(0.0, -58.0 * s), 13.0 * s, Color(0.99, 0.90, 0.48), time * 2.2)
    elif kind == 2:
        circ(p + Vector2(facing * 28.0 * s, -46.0 * s), 8.0 * s, Color(0.92, 0.42, 0.58))

func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
    var pts: PackedVector2Array = PackedVector2Array()
    for i in range(65):
        var ang: float = TAU * float(i) / 64.0
        pts.append(duck_pos(center, rx, ry, ang))
    draw_polyline(pts, col, width, true)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.14, 0.52, 0.66), Color(0.06, 0.30, 0.48))
    for i in range(10):
        var stripe_col: Color = Color(0.36, 0.78, 0.62) if i % 2 == 0 else Color(0.98, 0.94, 0.86)
        rr(Rect2(float(i) * 72.0, top_pad + 56.0, 72.0, 42.0), stripe_col, 0)
        circ(Vector2(float(i) * 72.0 + 36.0, top_pad + 98.0), 12.0, stripe_col)
    txt("DUCK POND HOOK", W * 0.5, top_pad + 38.0, 44, Color.WHITE, W - 60.0)
    var cards: Array = [[Rect2(36.0, top_pad + 72.0, 200.0, 52.0), "CAUGHT %d/%d" % [catches, CATCHES_TOTAL]], [Rect2(252.0, top_pad + 72.0, 216.0, 52.0), "TICKETS %d/%d" % [tickets, TARGET_TICKETS]], [Rect2(484.0, top_pad + 72.0, 200.0, 52.0), "%d SEC" % int(ceil(maxf(time_left, 0.0)))]]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        rr(rect, Color(0.07, 0.32, 0.46, 0.97), 14)
        rr_outline(rect, Color(0.99, 0.82, 0.36, 0.65), 14, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 36.0, 26, Color.WHITE, rect.size.x - 14.0)
    var tfrac: float = clampf(time_left / TIME_TOTAL, 0.0, 1.0)
    rr(Rect2(70.0, top_pad + 134.0, W - 140.0, 14.0), Color(0, 0, 0, 0.35), 7)
    var time_col: Color = Color(0.52, 0.92, 0.86) if time_left > 20.0 else Color(0.96, 0.46, 0.40)
    rr(Rect2(70.0, top_pad + 134.0, (W - 140.0) * tfrac, 14.0), time_col, 7)
    var pond_pts: PackedVector2Array = PackedVector2Array()
    for i in range(72):
        var ang: float = TAU * float(i) / 72.0
        pond_pts.append(duck_pos(POND_CENTER, 326.0, 344.0, ang))
    draw_colored_polygon(pond_pts, Color(0.16, 0.62, 0.82))
    var inner_pts: PackedVector2Array = PackedVector2Array()
    for i in range(72):
        var ang2: float = TAU * float(i) / 72.0
        inner_pts.append(duck_pos(POND_CENTER, 300.0, 318.0, ang2))
    draw_colored_polygon(inner_pts, Color(0.24, 0.72, 0.90))
    _draw_ellipse(POND_CENTER, 326.0, 344.0, Color(0.62, 0.44, 0.26), 16.0)
    _draw_ellipse(POND_CENTER, 326.0, 344.0, Color(0.80, 0.60, 0.36), 7.0)
    for lane in range(3):
        var radii: Vector2 = lane_radii(lane)
        _draw_ellipse(POND_CENTER, radii.x, radii.y, Color(1, 1, 1, 0.22), 3.5)
    for i in range(7):
        var lily: Vector2 = Vector2(110.0 + float((i * 167) % 500), 470.0 + float((i * 113) % 360))
        circ(lily, 24.0, Color(0.30, 0.72, 0.44))
        var notch: PackedVector2Array = PackedVector2Array([lily, lily + Vector2(26.0, -8.0), lily + Vector2(22.0, 12.0)])
        draw_colored_polygon(notch, Color(0.24, 0.72, 0.90))
        if i % 3 == 0:
            circ(lily + Vector2(-6.0, -6.0), 8.0, Color(0.98, 0.72, 0.82))
            circ(lily + Vector2(-6.0, -6.0), 3.5, Color(0.99, 0.88, 0.48))
    for i in range(14):
        var ripple: Vector2 = Vector2(90.0 + float((i * 211) % 540), 380.0 + float((i * 97) % 520))
        var ripple_r: float = 14.0 + sin(time * 2.2 + float(i) * 1.4) * 5.0
        ring(ripple, ripple_r, Color(1, 1, 1, 0.20), 3.0)
    var sorted: Array = ducks.duplicate()
    for a in range(sorted.size()):
        for b in range(a + 1, sorted.size()):
            var da: Dictionary = sorted[a]
            var db: Dictionary = sorted[b]
            if _duck_screen_pos(da).y > _duck_screen_pos(db).y:
                sorted[a] = db
                sorted[b] = da
    for entry2 in sorted:
        var duck: Dictionary = entry2
        var lane2: int = int(duck["lane"])
        var duck_scale: float = 0.78 + float(lane2) * 0.13
        if int(duck["kind"]) == 3:
            duck_scale = 0.92
        _draw_duck(duck, _duck_screen_pos(duck), duck_scale)
    var in_ring: bool = false
    for entry3 in ducks:
        var duck3: Dictionary = entry3
        if catch_success(_duck_screen_pos(duck3).distance_to(HOOK_POINT)):
            in_ring = true
    var ring_col: Color = Color(0.55, 0.98, 0.62) if in_ring and hook_state == "ready" else Color(0.99, 0.86, 0.42)
    ring(HOOK_POINT, HOOK_RADIUS, Color(ring_col.r, ring_col.g, ring_col.b, 0.35), 12.0)
    ring(HOOK_POINT, HOOK_RADIUS, ring_col, 4.5)
    txt("HOOK HERE" if not in_ring else "NOW!", HOOK_POINT.x, HOOK_POINT.y - HOOK_RADIUS - 14.0, 25, ring_col, 200.0)
    rr(Rect2(60.0, 272.0, W - 120.0, 24.0), Color(0.42, 0.30, 0.20), 12)
    rr(Rect2(84.0, 272.0, 24.0, 84.0), Color(0.52, 0.36, 0.22), 10)
    rr(Rect2(W - 108.0, 272.0, 24.0, 84.0), Color(0.52, 0.36, 0.22), 10)
    rr(Rect2(W * 0.5 - 46.0, 264.0, 92.0, 42.0), Color(0.72, 0.42, 0.28), 14)
    circ(Vector2(W * 0.5, 285.0), 14.0, Color(0.42, 0.28, 0.18))
    draw_line(Vector2(W * 0.5, 298.0), Vector2(W * 0.5, hook_y), Color(0.30, 0.30, 0.36), 5.0)
    draw_arc(Vector2(W * 0.5 + 12.0, hook_y + 16.0), 17.0, PI * 0.5, PI * 1.85, 24, Color(0.82, 0.86, 0.94), 8.0, true)
    circ(Vector2(W * 0.5, hook_y), 9.0, Color(0.98, 0.55, 0.42))
    if not caught_duck.is_empty() and hook_state == "lifting":
        var caught_pos: Vector2 = Vector2(W * 0.5, hook_y + 58.0)
        _draw_duck(caught_duck, caught_pos, 1.12)
        var value: int = duck_value(int(caught_duck["kind"]))
        rr(Rect2(W * 0.5 - 92.0, hook_y + 104.0, 184.0, 52.0), Color(0.10, 0.30, 0.44, 0.96), 14)
        rr_outline(Rect2(W * 0.5 - 92.0, hook_y + 104.0, 184.0, 52.0), Color(0.99, 0.86, 0.42), 14, 3)
        txt("+%d TICKETS" % value, W * 0.5, hook_y + 139.0, 28, Color(0.99, 0.90, 0.52), 172.0)
    for i in range(CATCHES_TOTAL):
        var pip: Vector2 = Vector2(W * 0.5 - 154.0 + float(i) * 44.0, H - 282.0)
        var pip_col: Color = Color(0.99, 0.82, 0.36) if i < catches else Color(1, 1, 1, 0.25)
        circ(pip, 15.0, pip_col)
        txt(str(i + 1), pip.x, pip.y + 8.0, 22, Color(0.08, 0.28, 0.42), 32.0)
    var hr: Rect2 = _hook_rect()
    var hcol: Color = Color(0.24, 0.72, 0.46)
    if flash_t > 0.0:
        hcol = Color(0.38, 0.88, 0.58)
    if hook_state != "ready" or state != "play":
        hcol = Color(0.34, 0.48, 0.44)
    rr(Rect2(hr.position.x, hr.position.y + 7.0, hr.size.x, hr.size.y), Color(0, 0, 0, 0.40), 24)
    rr(hr, hcol, 24)
    rr_outline(hr, Color(0.78, 1.0, 0.84, 0.9), 24, 4)
    txt("HOOK!" if hook_state == "ready" else "...", hr.get_center().x, hr.get_center().y + 19.0, 48, Color.WHITE, hr.size.x - 20.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 1.0
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(50.0, H - 118.0, W - 100.0, 54.0)
    rr(pill, Color(0.06, 0.28, 0.42, 0.97), 14)
    rr_outline(pill, Color(0.99, 0.82, 0.36, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Green ring means a duck is in range. Golden = 150!"
    txt(line, W * 0.5, H - 82.0, 24, Color.WHITE, W - 132.0)

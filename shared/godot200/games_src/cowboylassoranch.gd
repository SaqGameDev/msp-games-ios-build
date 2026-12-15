extends "res://scripts/game_base.gd"
## Cowboy Lasso Ranch - landscape timing arcade.
## Cattle wander the corral while the lasso ring sweeps in a
## looping path, pulsing wider and narrower. Tap to throw:
## steers inside the ring are caught, but a cactus inside
## snaps the rope and costs three seconds. Catch 12 in 60s.

const TIME_LIMIT: float = 60.0
const GOAL_CATCH: int = 12
const HERD_SIZE: int = 9
const CACTUS_PENALTY: float = 3.0

var steers: Array = []
var cacti: Array = []
var caught: int = 0
var time_left: float = TIME_LIMIT
var cooldown: float = 0.0
var throw_t: float = 0.0
var throw_center: Vector2 = Vector2.ZERO
var throw_radius: float = 0.0
var throw_good: bool = false
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Cowboy Lasso Ranch", "tagline": "Time the throw, rope the herd!", "howto": ["The lasso ring sweeps and pulses on its own.", "Tap anywhere to throw when steers are inside it.", "Golden steers score triple - cacti snap your rope!", "Catch 12 steers in 60 seconds to win."], "bg": Color(0.42, 0.24, 0.18), "accent": Color(0.98, 0.78, 0.38), "accent2": Color(0.55, 0.85, 0.55)}

func point_in_circle(p: Vector2, center: Vector2, radius: float) -> bool:
    return p.distance_to(center) <= radius

func catch_points(golden: bool) -> int:
    return 300 if golden else 100

func goal_reached(count: int) -> bool:
    return count >= GOAL_CATCH

func apply_penalty(remaining: float) -> float:
    return maxf(0.0, remaining - CACTUS_PENALTY)

func ring_radius(t: float) -> float:
    return 88.0 + sin(t * 2.3) * 34.0

func ring_center(t: float) -> Vector2:
    var cx: float = 700.0 + sin(t * 0.85) * 380.0
    var cy: float = 392.0 + sin(t * 1.55 + 1.2) * 128.0
    return Vector2(cx, cy)

func count_inside(points: Array, center: Vector2, radius: float) -> int:
    var total: int = 0
    for p in points:
        var pos: Vector2 = p
        if point_in_circle(pos, center, radius):
            total += 1
    return total

func start_game() -> void:
    caught = 0
    time_left = TIME_LIMIT
    cooldown = 0.0
    throw_t = 0.0
    state = "play"
    particles = []
    cacti = [Vector2(360.0, 300.0), Vector2(980.0, 470.0), Vector2(660.0, 520.0), Vector2(1080.0, 280.0)]
    steers = []
    for i in range(HERD_SIZE):
        steers.append(_make_steer(i < 2))
    msg = "The ring sweeps on its own - tap to throw!"
    msg_t = 3.6
    _update_hud()

func _ranch_rect() -> Rect2:
    return Rect2(190.0, top_pad + 124.0, W - 250.0, 392.0)

func _make_steer(golden: bool) -> Dictionary:
    var r: Rect2 = _ranch_rect()
    var pos: Vector2 = Vector2(rng.randf_range(r.position.x + 60.0, r.position.x + r.size.x - 60.0), rng.randf_range(r.position.y + 52.0, r.position.y + r.size.y - 52.0))
    var ang: float = rng.randf_range(0.0, TAU)
    var speed: float = rng.randf_range(42.0, 84.0)
    return {"pos": pos, "vel": Vector2(cos(ang), sin(ang)) * speed, "golden": golden, "phase": rng.randf_range(0.0, TAU)}

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("CAUGHT %d/%d   TIME %ds" % [caught, GOAL_CATCH, int(ceil(time_left))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-260.0, -50.0)), "t": 0.0, "col": col})

func _throw() -> void:
    if cooldown > 0.0:
        return
    var center: Vector2 = ring_center(time)
    var radius: float = ring_radius(time)
    throw_center = center
    throw_radius = radius
    throw_t = 0.55
    for c_entry in cacti:
        var cpos: Vector2 = c_entry
        if point_in_circle(cpos, center, radius):
            throw_good = false
            cooldown = 1.5
            time_left = apply_penalty(time_left)
            _sfx("bad", 0.8)
            _sfx("hurt", 0.9)
            _burst(cpos, Color(0.45, 0.80, 0.45), 18)
            msg = "Cactus in the loop - rope snapped! -3 seconds."
            msg_t = 2.6
            _update_hud()
            if time_left <= 0.0:
                _finish()
            return
    var caught_now: int = 0
    var points_now: int = 0
    var golden_now: int = 0
    for i in range(steers.size()):
        var s: Dictionary = steers[i]
        var pos: Vector2 = s["pos"]
        if point_in_circle(pos, center, radius):
            var golden: bool = bool(s["golden"])
            caught_now += 1
            points_now += catch_points(golden)
            if golden:
                golden_now += 1
            var col: Color = Color(0.98, 0.82, 0.35) if golden else Color(0.92, 0.80, 0.62)
            _burst(pos, col, 16)
            steers[i] = _make_steer(rng.randf() < 0.18)
    throw_good = caught_now > 0
    if caught_now > 0:
        caught += caught_now
        cooldown = 0.85
        _sfx("good", 1.1)
        _sfx("coin", 1.15)
        if ctx != null:
            ctx.add_score(points_now)
        if golden_now > 0:
            msg = "Roped %d steer(s), %d golden! +%d - caught %d/%d." % [caught_now, golden_now, points_now, caught, GOAL_CATCH]
        else:
            msg = "Roped %d steer(s)! +%d - caught %d/%d." % [caught_now, points_now, caught, GOAL_CATCH]
        msg_t = 2.6
        _update_hud()
        if goal_reached(caught):
            _finish()
    else:
        cooldown = 0.85
        _sfx("pop", 0.75)
        msg = "Empty loop - dust and tumbleweed. Wait for the herd!"
        msg_t = 2.2

func _finish() -> void:
    if state != "play":
        return
    state = "over"
    if goal_reached(caught):
        _sfx("win")
        _burst(Vector2(W * 0.55, top_pad + 280.0), Color(0.98, 0.82, 0.35), 46)
        var bonus: int = int(time_left) * 10
        if ctx != null:
            ctx.add_score(bonus)
            ctx.end_game(true, "RANCH SAVED - %d STEERS ROPED!" % caught)
    else:
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "ONLY %d OF %d STEERS CAUGHT" % [caught, GOAL_CATCH])
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if cooldown > 0.0:
        cooldown -= delta
    if throw_t > 0.0:
        throw_t -= delta
    if state == "play":
        time_left -= delta
        if time_left <= 10.0 and time_left + delta > 10.0:
            msg = "Ten seconds left, partner - throw true!"
            msg_t = 2.4
            _sfx("power", 1.2)
        var r: Rect2 = _ranch_rect()
        for i in range(steers.size()):
            var s: Dictionary = steers[i]
            var pos: Vector2 = s["pos"]
            var vel: Vector2 = s["vel"]
            vel = vel.rotated(sin(time * 1.7 + float(s["phase"])) * 0.35 * delta)
            pos += vel * delta
            if pos.x < r.position.x + 52.0:
                pos.x = r.position.x + 52.0
                vel.x = absf(vel.x)
            if pos.x > r.position.x + r.size.x - 52.0:
                pos.x = r.position.x + r.size.x - 52.0
                vel.x = -absf(vel.x)
            if pos.y < r.position.y + 46.0:
                pos.y = r.position.y + 46.0
                vel.y = absf(vel.y)
            if pos.y > r.position.y + r.size.y - 46.0:
                pos.y = r.position.y + r.size.y - 46.0
                vel.y = -absf(vel.y)
            s["pos"] = pos
            s["vel"] = vel
            steers[i] = s
        _update_hud()
        if time_left <= 0.0:
            time_left = 0.0
            _finish()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel2: Vector2 = d["vel"]
        vel2.y += 440.0 * delta
        d["vel"] = vel2
        var pos2: Vector2 = d["pos"]
        d["pos"] = pos2 + vel2 * delta
        if float(d["t"]) < 0.95:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        _throw()

func smoke_exercise() -> Dictionary:
    var circle_ok: bool = point_in_circle(Vector2(30, 40), Vector2.ZERO, 50.0)
    circle_ok = circle_ok and point_in_circle(Vector2.ZERO, Vector2.ZERO, 10.0)
    circle_ok = circle_ok and not point_in_circle(Vector2(51, 0), Vector2.ZERO, 50.0)
    var points_ok: bool = catch_points(false) == 100 and catch_points(true) == 300
    var goal_ok: bool = goal_reached(12) and goal_reached(15) and not goal_reached(11)
    var penalty_ok: bool = absf(apply_penalty(60.0) - 57.0) < 0.001
    penalty_ok = penalty_ok and absf(apply_penalty(2.0)) < 0.001
    var radius_ok: bool = absf(ring_radius(0.0) - 88.0) < 0.001
    radius_ok = radius_ok and ring_radius(0.68) > 118.0
    radius_ok = radius_ok and ring_radius(2.05) < 58.0
    var center_ok: bool = absf(ring_center(0.0).x - 700.0) < 0.001
    center_ok = center_ok and ring_center(0.0).y > 392.0
    center_ok = center_ok and ring_center(1.85).x > 1000.0
    var pts: Array = [Vector2(0, 0), Vector2(30, 0), Vector2(200, 0), Vector2(0, 49)]
    var count_ok: bool = count_inside(pts, Vector2.ZERO, 50.0) == 3
    count_ok = count_ok and count_inside(pts, Vector2(500, 500), 50.0) == 0
    var ok: bool = circle_ok and points_ok and goal_ok and penalty_ok
    ok = ok and radius_ok and center_ok and count_ok
    return {"ok": ok, "radius0": ring_radius(0.0), "golden": catch_points(true), "inside": count_inside(pts, Vector2.ZERO, 50.0)}

func _draw_cards() -> void:
    var y: float = top_pad + 52.0
    var time_col: Color = Color(0.62, 0.26, 0.24, 0.97) if time_left <= 10.0 and state == "play" else Color(0.52, 0.34, 0.20, 0.97)
    var cards: Array = [
        [Rect2(56.0, y, 340.0, 46.0), "CAUGHT %d / %d" % [caught, GOAL_CATCH], Color(0.24, 0.46, 0.32, 0.97)],
        [Rect2(412.0, y, 280.0, 46.0), "TIME %d SECONDS" % int(ceil(time_left)), time_col],
        [Rect2(708.0, y, 260.0, 46.0), "GOLDEN = 300", Color(0.58, 0.42, 0.16, 0.97)],
        [Rect2(984.0, y, 240.0, 46.0), "CACTUS = -3s", Color(0.30, 0.48, 0.30, 0.97)]
    ]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 14)
        rr(rect, col, 14)
        rr_outline(rect, Color(1, 1, 1, 0.45), 14, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 32.0, 25, Color.WHITE, rect.size.x - 20.0)

func _draw_ranch() -> void:
    var r: Rect2 = _ranch_rect()
    rr(Rect2(r.position.x, r.position.y + 8.0, r.size.x, r.size.y), Color(0, 0, 0, 0.40), 24)
    rr(r, Color(0.86, 0.66, 0.42), 24)
    rr_outline(r, Color(0.55, 0.36, 0.22), 24, 5)
    for i in range(12):
        var gx: float = r.position.x + 50.0 + float(i) * 82.0
        var gy: float = r.position.y + 40.0 + float((i * 67) % 320)
        draw_line(Vector2(gx, gy), Vector2(gx - 7.0, gy - 16.0), Color(0.62, 0.68, 0.34), 4.0)
        draw_line(Vector2(gx, gy), Vector2(gx + 7.0, gy - 18.0), Color(0.62, 0.68, 0.34), 4.0)
    for i in range(13):
        var fx: float = r.position.x + float(i) * (r.size.x / 12.0)
        rr(Rect2(fx - 7.0, r.position.y - 12.0, 14.0, 52.0), Color(0.52, 0.36, 0.24), 5)
        rr(Rect2(fx - 7.0, r.position.y + r.size.y - 40.0, 14.0, 52.0), Color(0.52, 0.36, 0.24), 5)
    draw_line(Vector2(r.position.x, r.position.y + 8.0), Vector2(r.position.x + r.size.x, r.position.y + 8.0), Color(0.60, 0.42, 0.28), 7.0)
    draw_line(Vector2(r.position.x, r.position.y + r.size.y - 8.0), Vector2(r.position.x + r.size.x, r.position.y + r.size.y - 8.0), Color(0.60, 0.42, 0.28), 7.0)
    var bar: Rect2 = Rect2(320.0, r.position.y + r.size.y + 20.0, W - 520.0, 22.0)
    rr(bar, Color(1, 1, 1, 0.20), 11)
    var frac: float = clampf(time_left / TIME_LIMIT, 0.0, 1.0)
    var bar_col: Color = Color(0.55, 0.90, 0.55) if frac > 0.2 else Color(0.94, 0.42, 0.36)
    rr(Rect2(bar.position.x, bar.position.y, bar.size.x * frac, bar.size.y), bar_col, 11)
    rr_outline(bar, Color(1, 1, 1, 0.50), 11, 3)

func _draw_cactus(c: Vector2) -> void:
    var green: Color = Color(0.30, 0.62, 0.36)
    rr(Rect2(c.x - 13.0, c.y - 46.0, 26.0, 92.0), green, 13)
    rr(Rect2(c.x - 38.0, c.y - 28.0, 16.0, 42.0), green, 8)
    rr(Rect2(c.x - 38.0, c.y - 28.0, 30.0, 14.0), green, 7)
    rr(Rect2(c.x + 22.0, c.y - 38.0, 16.0, 48.0), green, 8)
    rr(Rect2(c.x + 8.0, c.y - 14.0, 30.0, 14.0), green, 7)
    circ(c + Vector2(0.0, -50.0), 9.0, Color(0.95, 0.55, 0.65))
    for i in range(4):
        var sy: float = c.y - 32.0 + float(i) * 20.0
        draw_line(Vector2(c.x - 6.0, sy), Vector2(c.x - 13.0, sy - 6.0), Color(0.92, 0.95, 0.80), 3.0)
        draw_line(Vector2(c.x + 6.0, sy), Vector2(c.x + 13.0, sy - 6.0), Color(0.92, 0.95, 0.80), 3.0)

func _draw_steer(s: Dictionary) -> void:
    var pos: Vector2 = s["pos"]
    var vel: Vector2 = s["vel"]
    var golden: bool = bool(s["golden"])
    var facing: float = 1.0 if vel.x >= 0.0 else -1.0
    var trot: float = sin(time * 9.0 + float(s["phase"])) * 5.0
    var body_col: Color = Color(0.98, 0.80, 0.32) if golden else Color(0.94, 0.90, 0.84)
    var spot_col: Color = Color(0.92, 0.62, 0.20) if golden else Color(0.45, 0.32, 0.26)
    circ(pos + Vector2(0.0, 30.0), 40.0, Color(0, 0, 0, 0.20))
    for i in range(4):
        var lx: float = pos.x - 30.0 + float(i) * 20.0
        var lift: float = trot if i % 2 == 0 else -trot
        draw_line(Vector2(lx, pos.y + 14.0), Vector2(lx, pos.y + 36.0 + lift), spot_col, 9.0)
    rr(Rect2(pos.x - 46.0, pos.y - 26.0, 92.0, 48.0), body_col, 22)
    circ(pos + Vector2(-18.0, -6.0), 15.0, spot_col)
    circ(pos + Vector2(16.0, 6.0), 12.0, spot_col)
    var head: Vector2 = pos + Vector2(facing * 56.0, -14.0)
    circ(head, 21.0, body_col)
    circ(head + Vector2(facing * 10.0, 8.0), 13.0, Color(0.96, 0.78, 0.74))
    circ(head + Vector2(facing * 14.0, 6.0), 3.0, Color(0.35, 0.24, 0.22))
    circ(head + Vector2(facing * 4.0, -6.0), 4.0, Color(0.20, 0.16, 0.14))
    draw_arc(head + Vector2(-facing * 6.0, -16.0), 15.0, PI * 0.9, PI * 1.9, 14, Color(0.92, 0.88, 0.78), 6.0, true)
    draw_arc(head + Vector2(facing * 12.0, -16.0), 15.0, PI * 1.1, PI * 2.1, 14, Color(0.92, 0.88, 0.78), 6.0, true)
    var tail_sway: float = sin(time * 5.0 + float(s["phase"])) * 10.0
    draw_line(pos + Vector2(-facing * 46.0, -18.0), pos + Vector2(-facing * 58.0, 22.0 + tail_sway), spot_col, 6.0)
    if golden:
        star(pos + Vector2(-30.0, -38.0), 11.0, Color(1, 1, 1, 0.95), time * 2.0)
        star(pos + Vector2(28.0, -42.0), 9.0, Color(1, 1, 1, 0.85), -time * 2.0)

func _draw_cowboy() -> void:
    var base: Vector2 = Vector2(104.0, top_pad + 470.0)
    var bob: float = sin(time * 3.0) * 3.0
    circ(base + Vector2(0.0, 66.0), 44.0, Color(0, 0, 0, 0.25))
    draw_line(base + Vector2(-12.0, 26.0), base + Vector2(-18.0, 64.0), Color(0.30, 0.36, 0.58), 15.0)
    draw_line(base + Vector2(14.0, 26.0), base + Vector2(22.0, 64.0), Color(0.30, 0.36, 0.58), 15.0)
    rr(Rect2(base.x - 30.0, base.y - 44.0 + bob, 60.0, 76.0), Color(0.72, 0.34, 0.28), 14)
    rr(Rect2(base.x - 30.0, base.y + 16.0 + bob, 60.0, 14.0), Color(0.45, 0.30, 0.20), 6)
    circ(base + Vector2(0.0, 23.0 + bob), 8.0, Color(0.98, 0.82, 0.35))
    var head: Vector2 = base + Vector2(0.0, -70.0 + bob)
    circ(head, 25.0, Color(0.98, 0.82, 0.66))
    circ(head + Vector2(-8.0, -2.0), 3.5, Color(0.20, 0.16, 0.14))
    circ(head + Vector2(8.0, -2.0), 3.5, Color(0.20, 0.16, 0.14))
    rr(Rect2(head.x - 42.0, head.y - 22.0, 84.0, 13.0), Color(0.58, 0.40, 0.24), 6)
    rr(Rect2(head.x - 24.0, head.y - 46.0, 48.0, 28.0), Color(0.66, 0.46, 0.28), 10)
    var hand: Vector2 = base + Vector2(52.0, -34.0 + bob)
    draw_line(base + Vector2(26.0, -30.0 + bob), hand, Color(0.72, 0.34, 0.28), 15.0)
    circ(hand, 11.0, Color(0.98, 0.82, 0.66))
    var spin_r: float = 30.0 + sin(time * 7.0) * 6.0
    ring(hand + Vector2(24.0, -34.0), spin_r, Color(0.92, 0.80, 0.58), 6.0)
    draw_line(hand, hand + Vector2(10.0, -14.0), Color(0.92, 0.80, 0.58), 5.0)

func _draw_ring() -> void:
    if state != "play":
        return
    var center: Vector2 = ring_center(time)
    var radius: float = ring_radius(time)
    var danger: bool = false
    for c_entry in cacti:
        var cpos: Vector2 = c_entry
        if point_in_circle(cpos, center, radius):
            danger = true
    var inside: int = 0
    for entry in steers:
        var s: Dictionary = entry
        var pos: Vector2 = s["pos"]
        if point_in_circle(pos, center, radius):
            inside += 1
    var ring_col: Color = Color(0.94, 0.42, 0.36) if danger else Color(0.98, 0.85, 0.50)
    if inside > 0 and not danger:
        ring_col = Color(0.55, 0.95, 0.58)
    circ(center, radius, Color(ring_col.r, ring_col.g, ring_col.b, 0.16))
    var dashes: int = 26
    for i in range(dashes):
        if i % 2 == 1:
            continue
        var a0: float = float(i) * TAU / float(dashes) + time * 1.6
        var a1: float = float(i + 1) * TAU / float(dashes) + time * 1.6
        draw_arc(center, radius, a0, a1, 10, ring_col, 7.0, true)
    circ(center, 7.0, ring_col)
    if inside > 0:
        txt("%d IN LOOP!" % inside, center.x, center.y - radius - 16.0, 27, ring_col, 220.0)
    if throw_t > 0.0:
        var hand: Vector2 = Vector2(156.0, top_pad + 436.0)
        var fade: float = clampf(throw_t / 0.55, 0.0, 1.0)
        draw_line(hand, throw_center, Color(0.92, 0.80, 0.58, fade), 5.0)
        var throw_col: Color = Color(0.55, 0.95, 0.58) if throw_good else Color(0.94, 0.42, 0.36)
        ring(throw_center, throw_radius, Color(throw_col.r, throw_col.g, throw_col.b, fade), 9.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.96, 0.62, 0.38), Color(0.42, 0.26, 0.30))
    circ(Vector2(W - 130.0, top_pad - 26.0), 34.0, Color(0.99, 0.86, 0.50))
    ring(Vector2(W - 130.0, top_pad - 26.0), 46.0, Color(0.99, 0.86, 0.50, 0.55), 5.0)
    for i in range(4):
        var mx: float = 90.0 + float(i) * 330.0
        var mesa: PackedVector2Array = PackedVector2Array([Vector2(mx, top_pad + 96.0), Vector2(mx + 190.0, top_pad + 96.0), Vector2(mx + 150.0, top_pad + 40.0), Vector2(mx + 40.0, top_pad + 40.0)])
        draw_colored_polygon(mesa, Color(0.72, 0.42, 0.34, 0.75))
    txt("COWBOY LASSO RANCH", W * 0.5, top_pad + 38.0, 38, Color.WHITE, W - 80.0)
    _draw_cards()
    _draw_ranch()
    for c_entry in cacti:
        var cpos: Vector2 = c_entry
        _draw_cactus(cpos)
    for entry in steers:
        var s: Dictionary = entry
        _draw_steer(s)
    _draw_cowboy()
    _draw_ring()
    for i in range(GOAL_CATCH):
        var cx: float = W * 0.5 + (float(i) - 5.5) * 42.0
        var dot_col: Color = Color(0.98, 0.85, 0.45) if i < caught else Color(1, 1, 1, 0.30)
        circ(Vector2(cx, H - 132.0), 11.0, dot_col)
    txt("Tap to throw", 130.0, H - 122.0, 26, Color.WHITE, 220.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.34, 0.20, 0.22, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.80, 0.35, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Green loop means steers inside - red means cactus!"
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 110.0)

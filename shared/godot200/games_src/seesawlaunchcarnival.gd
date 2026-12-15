extends "res://scripts/game_base.gd"
## Seesaw Launch Carnival — landscape. Weight slides overhead; tap DROP,
## where it lands on the seesaw sets launch power/angle through rings.

const LAUNCHES: int = 5
const WIN_RINGS: int = 3
var launch_i: int = 0
var rings_hit: int = 0
var score_pts: int = 0
var state: String = "aim"
var weight_x: float = 0.0
var weight_dir: float = 1.0
var weight_pos: Vector2 = Vector2.ZERO
var weight_vel: Vector2 = Vector2.ZERO
var fly_pos: Vector2 = Vector2.ZERO
var fly_vel: Vector2 = Vector2.ZERO
var fly_rot: float = 0.0
var plank_tilt: float = 0.0
var ring_states: Array = []
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var state_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Seesaw Launch Carnival",
        "tagline": "Drop the weight, fly through the rings!",
        "howto": ["A heavy weight slides above the seesaw.",
            "Tap DROP - where it lands sets the launch!",
            "Thread the performer through the golden rings.",
            "5 launches. Hit 3 rings to win the prize!"],
        "bg": Color(0.34, 0.18, 0.48), "accent": Color(1.0, 0.86, 0.42),
        "accent2": Color(1.0, 0.55, 0.78)}

func start_game() -> void:
    launch_i = 0
    rings_hit = 0
    score_pts = 0
    particles = []
    _reset_launch()
    msg = "Step right up! Drop the weight to launch her!"
    msg_t = 3.0
    _update_hud()

func _reset_launch() -> void:
    state = "aim"
    weight_x = W * 0.10
    weight_dir = 1.0
    plank_tilt = -0.16
    ring_states = [false, false, false]
    fly_pos = _performer_start()

func _fulcrum() -> Vector2:
    return Vector2(W * 0.30, H - 170.0)

func _performer_start() -> Vector2:
    return _fulcrum() + Vector2(215.0, -64.0)

func _rings() -> Array:
    return [Vector2(W * 0.56, H * 0.52), Vector2(W * 0.72, H * 0.34),
        Vector2(W * 0.88, H * 0.46)]

func _weight_speed() -> float:
    return 300.0 + float(launch_i) * 55.0

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("LAUNCH %d/%d   RINGS %d/%d   PTS %d" % [
            mini(launch_i + 1, LAUNCHES), LAUNCHES, rings_hit, WIN_RINGS, score_pts])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func drop_weight() -> bool:
    if state != "aim":
        return false
    state = "dropping"
    weight_pos = Vector2(weight_x, top_pad + 92.0)
    weight_vel = Vector2(weight_dir * _weight_speed() * 0.35, 0.0)
    _sfx("pop", 0.8)
    return true

func launch_velocity(drop_x: float) -> Vector2:
    # best drop: far left end of plank (x ~ fulcrum-215). Closer to
    # fulcrum = weaker, higher arc; right of fulcrum = dud.
    var f: Vector2 = _fulcrum()
    var lever: float = clampf((f.x - drop_x) / 215.0, -0.4, 1.15)
    var power: float = clampf(lever, 0.0, 1.1)
    var vx: float = 330.0 + power * 430.0
    var vy: float = -(560.0 + power * 430.0)
    return Vector2(vx, vy)

func _do_launch(drop_x: float) -> void:
    var v: Vector2 = launch_velocity(drop_x)
    fly_pos = _performer_start()
    fly_vel = v
    fly_rot = 0.0
    plank_tilt = 0.20
    state = "flying"
    _sfx("jump", 1.1)
    _burst(fly_pos, Color(1.0, 0.86, 0.45), 16)
    msg = "She's airborne!"
    msg_t = 1.6

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-240, 240),
            rng.randf_range(-320, -40)), "t": 0.0, "col": col})

func _finish_launch() -> void:
    launch_i += 1
    _update_hud()
    if launch_i >= LAUNCHES:
        state = "over"
        if rings_hit >= WIN_RINGS:
            _sfx("win")
            if ctx != null:
                ctx.end_game(true, "BIG PRIZE! %d RINGS, %d PTS" % [rings_hit, score_pts])
        else:
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "%d RINGS - NEEDED %d" % [rings_hit, WIN_RINGS])
    else:
        state = "pause"
        state_t = 1.2

func tap_at(_p: Vector2) -> bool:
    return drop_weight()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "aim":
        weight_x += weight_dir * _weight_speed() * delta
        if weight_x > W * 0.52:
            weight_x = W * 0.52
            weight_dir = -1.0
        elif weight_x < W * 0.06:
            weight_x = W * 0.06
            weight_dir = 1.0
        fly_pos = _performer_start() + Vector2(0, sin(time * 3.0) * 3.0)
    elif state == "dropping":
        weight_vel.y += 1500.0 * delta
        weight_pos += weight_vel * delta
        var f: Vector2 = _fulcrum()
        var plank_y: float = f.y - 26.0 - (weight_pos.x - f.x) * tan(plank_tilt)
        if weight_pos.y >= plank_y - 34.0 and weight_pos.x > f.x - 250.0 and weight_pos.x < f.x + 250.0:
            weight_pos.y = plank_y - 34.0
            if weight_pos.x < f.x - 30.0:
                _do_launch(weight_pos.x)
            else:
                plank_tilt = -0.24
                _sfx("bad", 0.8)
                msg = "Wrong end! She barely hops."
                msg_t = 2.2
                fly_vel = Vector2(120.0, -260.0)
                fly_pos = _performer_start()
                state = "flying"
        elif weight_pos.y > H - 120.0:
            _sfx("bad", 0.8)
            msg = "The weight missed the seesaw entirely!"
            msg_t = 2.2
            _finish_launch()
    elif state == "flying":
        fly_vel.y += 880.0 * delta
        fly_pos += fly_vel * delta
        fly_rot += delta * 2.6
        var rings: Array = _rings()
        for i in range(rings.size()):
            var rp: Vector2 = rings[i]
            if not bool(ring_states[i]) and fly_pos.distance_to(rp) < 52.0:
                ring_states[i] = true
                rings_hit += 1
                score_pts += 150
                if ctx != null:
                    ctx.add_score(150)
                _sfx("coin", 1.0 + float(i) * 0.12)
                _burst(rp, Color(1.0, 0.86, 0.45), 26)
                msg = "Through the ring! +150"
                msg_t = 2.0
                _update_hud()
        if fly_pos.y > H - 128.0:
            fly_pos.y = H - 128.0
            _sfx("hit", 0.9)
            _burst(fly_pos + Vector2(0, 18), Color(0.95, 0.85, 0.65), 14)
            _finish_launch()
    elif state == "pause":
        state_t -= delta
        if state_t <= 0.0:
            _reset_launch()
            msg = "Launch %d - drop it on the far end!" % (launch_i + 1)
            msg_t = 2.2
            _update_hud()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 640.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.0:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    # simulate best drop and step the projectile, count ring passes
    var f: Vector2 = _fulcrum()
    var v: Vector2 = launch_velocity(f.x - 200.0)
    var p: Vector2 = _performer_start()
    var hits: int = 0
    var rings: Array = _rings()
    var hit_flags: Array = [false, false, false]
    for step in range(240):
        v.y += 880.0 / 60.0
        p += v / 60.0
        for i in range(rings.size()):
            var rp: Vector2 = rings[i]
            if not bool(hit_flags[i]) and p.distance_to(rp) < 52.0:
                hit_flags[i] = true
                hits += 1
        if p.y > H - 128.0:
            break
    return {"ok": hits >= 1, "sim_ring_hits": hits}

func _draw_performer(c: Vector2, rot: float) -> void:
    var head: Vector2 = c + Vector2(0, -34).rotated(rot)
    circ(head, 17, Color(1.0, 0.80, 0.62))
    draw_arc(head + Vector2(0, -4), 17, PI, TAU, 20, Color(0.45, 0.26, 0.14), 10.0, true)
    var hip: Vector2 = c + Vector2(0, 8).rotated(rot)
    draw_line(c + Vector2(0, -18).rotated(rot), hip, Color(0.92, 0.32, 0.48), 13.0)
    draw_line(hip, c + Vector2(-24, 38).rotated(rot), Color(0.92, 0.32, 0.48), 9.0)
    draw_line(hip, c + Vector2(26, 34).rotated(rot), Color(0.92, 0.32, 0.48), 9.0)
    draw_line(c + Vector2(0, -12).rotated(rot), c + Vector2(-32, -34).rotated(rot), Color(1.0, 0.80, 0.62), 8.0)
    draw_line(c + Vector2(0, -12).rotated(rot), c + Vector2(32, -36).rotated(rot), Color(1.0, 0.80, 0.62), 8.0)
    star(c + Vector2(0, -2).rotated(rot), 11, Color(1.0, 0.88, 0.45))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.24, 0.14, 0.42), Color(0.42, 0.22, 0.52))
    # big top stripes + bunting
    for i in range(10):
        var x0: float = float(i) * W / 10.0
        var col: Color = Color(0.85, 0.30, 0.38, 0.35) if i % 2 == 0 else Color(1, 1, 1, 0.14)
        var pts := PackedVector2Array([Vector2(W * 0.5, -40), Vector2(x0, top_pad + 30),
            Vector2(x0 + W / 10.0, top_pad + 30)])
        draw_colored_polygon(pts, col)
    for i in range(16):
        var bx: float = 40.0 + float(i) * (W - 80.0) / 15.0
        var by: float = top_pad + 34.0 + sin(float(i) * 0.9) * 8.0
        circ(Vector2(bx, by), 7, Color(1.0, 0.86, 0.45) if i % 2 == 0 else Color(1.0, 0.55, 0.78))
    # ground + safety mat
    rr(Rect2(0, H - 110, W, 110), Color(0.30, 0.20, 0.34), 0)
    rr(Rect2(W * 0.48, H - 118, W * 0.50, 26), Color(0.30, 0.62, 0.88), 10)
    rr(Rect2(W * 0.48, H - 118, W * 0.50, 9), Color(0.55, 0.82, 1.0), 5)
    # rings
    var rings: Array = _rings()
    for i in range(rings.size()):
        var rp: Vector2 = rings[i]
        var hit: bool = bool(ring_states[i])
        ring(rp, 52, Color(0.55, 0.95, 0.60) if hit else Color(1.0, 0.84, 0.35), 11.0)
        ring(rp, 52, Color(1, 1, 1, 0.55), 3.0)
        if hit:
            star(rp, 20, Color(0.75, 1.0, 0.80))
        else:
            txt(str(150), rp.x, rp.y + 9, 26, Color(1, 1, 1, 0.85), 80)
    # seesaw
    var f: Vector2 = _fulcrum()
    var tri := PackedVector2Array([Vector2(f.x - 62, H - 110), Vector2(f.x + 62, H - 110),
        Vector2(f.x, f.y - 8)])
    draw_colored_polygon(tri, Color(0.62, 0.42, 0.24))
    var left_end: Vector2 = f + Vector2(-245, -26).rotated(plank_tilt)
    var right_end: Vector2 = f + Vector2(245, -26).rotated(plank_tilt)
    draw_line(left_end, right_end, Color(0.92, 0.62, 0.30), 20.0)
    draw_line(left_end, right_end, Color(1.0, 0.80, 0.48), 7.0)
    circ(f + Vector2(0, -24), 13, Color(0.40, 0.30, 0.20))
    # sweet spot marker on far end
    var sweet: Vector2 = f + Vector2(-205, -44).rotated(plank_tilt)
    star(sweet, 16 + sin(time * 5.0) * 3.0, Color(0.60, 1.0, 0.70))
    # overhead rail + weight
    draw_line(Vector2(W * 0.04, top_pad + 58), Vector2(W * 0.56, top_pad + 58),
        Color(0.75, 0.78, 0.88), 8.0)
    var wp: Vector2 = Vector2(weight_x, top_pad + 92) if state == "aim" else weight_pos
    if state == "aim":
        draw_line(Vector2(weight_x, top_pad + 58), wp + Vector2(0, -30), Color(0.9, 0.92, 1.0), 4.0)
        # drop guide
        var gy: float = wp.y + 44.0
        while gy < H - 190.0:
            draw_line(Vector2(weight_x, gy), Vector2(weight_x, gy + 16), Color(1, 1, 1, 0.35), 3.0)
            gy += 30.0
    if state == "aim" or state == "dropping" or state == "flying" or state == "pause":
        rr(Rect2(wp.x - 40, wp.y - 34, 80, 68), Color(0.32, 0.36, 0.46), 12)
        rr_outline(Rect2(wp.x - 40, wp.y - 34, 80, 68), Color(0.85, 0.90, 1.0), 12, 3)
        txt("100", wp.x, wp.y + 13, 36, Color.WHITE, 76)
    # performer
    if state != "over":
        _draw_performer(fly_pos, fly_rot if state == "flying" else 0.0)
    # drop button
    var br := Rect2(36, H - 92, 300, 64)
    var bc: Color = Color(0.88, 0.36, 0.44) if state == "aim" else Color(0.45, 0.42, 0.50)
    rr(br, bc, 16)
    rr_outline(br, Color(1, 1, 1, 0.85), 16, 3)
    txt("DROP!" if state == "aim" else "...", br.get_center().x, br.get_center().y + 15, 38, Color.WHITE, 280)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"])
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill := Rect2(W * 0.5 - 330, top_pad - 64, 660, 48)
    rr(pill, Color(0.16, 0.10, 0.34, 0.92), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Far-end drop = biggest launch. Watch the star!"
    txt(line, W * 0.5, top_pad - 33, 26, Color.WHITE, 640)

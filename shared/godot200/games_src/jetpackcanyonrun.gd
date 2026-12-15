extends "res://scripts/game_base.gd"
## Jetpack Canyon Run — landscape 1280x720. Hold anywhere to fire the
## jetpack, release to dive, and thread the gaps between canyon rock
## pillars. Grab gems and fuel cans, mind your fuel gauge, and fly
## 1600 metres to the finish arch. Rock and river hits cost hearts.

const GOAL_M: float = 1600.0
const START_HEARTS: int = 3
const PLAYER_X: float = 300.0
const PLAYER_R: float = 26.0
const PILLAR_W: float = 122.0
const KIND_GEM: int = 0
const KIND_FUEL: int = 1

var state: String = "ready"  # ready | play | over
var ready_t: float = 1.6
var hearts: int = START_HEARTS
var player_y: float = 360.0
var vel_y: float = 0.0
var thrusting: bool = false
var distance_m: float = 0.0
var scroll_px: float = 0.0
var speed: float = 340.0
var fuel: float = 100.0
var gems: int = 0
var pillars_passed: int = 0
var next_milestone: float = 200.0
var invuln_t: float = 0.0
var slow_t: float = 0.0
var pillars: Array = []     # {x, gap_y, gap_h, passed, seed}
var items: Array = []       # {x, y, kind, taken, phase}
var particles: Array = []
var spawn_x: float = 1150.0
var last_gap_y: float = 360.0
var msg: String = ""
var msg_t: float = 0.0
var shake_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Jetpack Canyon Run",
        "tagline": "Hold to climb, release to dive - 1600m!",
        "howto": ["Hold anywhere to fire the jetpack upward.",
            "Release to dive. Thread the gaps in the rock pillars.",
            "Grab gems and red fuel cans. Watch the fuel gauge!",
            "Fly 1600 metres. Rock and river hits cost hearts."],
        "bg": Color(0.98, 0.62, 0.38), "accent": Color(0.99, 0.80, 0.36),
        "accent2": Color(0.36, 0.82, 0.92)}

func start_game() -> void:
    state = "ready"
    ready_t = 1.6
    hearts = START_HEARTS
    player_y = H * 0.5
    vel_y = 0.0
    thrusting = false
    distance_m = 0.0
    scroll_px = 0.0
    speed = 340.0
    fuel = 100.0
    gems = 0
    pillars_passed = 0
    next_milestone = 200.0
    invuln_t = 0.0
    slow_t = 0.0
    pillars = []
    items = []
    particles = []
    spawn_x = 1120.0
    last_gap_y = H * 0.5
    shake_t = 0.0
    _spawn_pillar(spawn_x)
    msg = "Hold to climb, release to dive. Reach 1600m!"
    msg_t = 3.2
    _update_hud()

func _gap_h() -> float:
    return lerpf(312.0, 238.0, clampf(distance_m / GOAL_M, 0.0, 1.0))

func _spawn_pillar(x: float) -> void:
    var drift: float = rng.randf_range(-150.0, 150.0)
    last_gap_y = clampf(last_gap_y + drift, top_pad + 190.0, H - 250.0)
    pillars.append({"x": x, "gap_y": last_gap_y, "gap_h": _gap_h(),
        "passed": false, "seed": rng.randi_range(1, 9999)})
    # A reward floats midway to the next pillar, near the safe line.
    var kind: int = KIND_FUEL if rng.randf() < 0.42 else KIND_GEM
    items.append({"x": x + 228.0,
        "y": clampf(last_gap_y + rng.randf_range(-70.0, 70.0),
            top_pad + 90.0, H - 170.0),
        "kind": kind, "taken": false, "phase": rng.randf_range(0.0, 6.28)})

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("%dm / %dm   GEMS %d   HEARTS %d" % [int(distance_m),
        int(GOAL_M), gems, hearts])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p,
            "vel": Vector2(rng.randf_range(-240.0, 60.0),
                rng.randf_range(-240.0, 120.0)),
            "t": 0.0, "col": col})

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        thrusting = true
        if state == "ready":
            state = "play"
            msg = "Away we go! Thread the pillar gaps!"
            msg_t = 1.8
    elif is_release(event):
        thrusting = false

func _hurt(cause: String, safe_y: float) -> void:
    if invuln_t > 0.0 or state != "play":
        return
    hearts -= 1
    invuln_t = 1.9
    slow_t = 1.1
    shake_t = 0.45
    _sfx("hurt", 0.85)
    _burst(Vector2(PLAYER_X, player_y), Color(0.98, 0.52, 0.36), 26)
    msg = cause + (" %d %s left!" % [hearts, "heart" if hearts == 1 else "hearts"])
    msg_t = 2.4
    # Safety reset into the middle of the gap so one hit is never two.
    player_y = clampf(safe_y, top_pad + 110.0, H - 190.0)
    vel_y = 0.0
    _update_hud()
    if hearts <= 0:
        state = "over"
        if ctx != null:
            ctx.end_game(false, "CRASHED AT %dm OF %dm" % [int(distance_m),
                int(GOAL_M)])

func step_player(delta: float) -> void:
    var gravity: float = 1520.0
    if thrusting and fuel > 0.0:
        vel_y -= 2750.0 * delta
        fuel = maxf(fuel - 6.2 * delta, 0.0)
        if rng.randf() < delta * 36.0:
            particles.append({"pos": Vector2(PLAYER_X - 30.0, player_y + 34.0),
                "vel": Vector2(rng.randf_range(-190.0, -90.0),
                    rng.randf_range(90.0, 210.0)),
                "t": 0.0, "col": Color(0.96, 0.94, 0.92)})
        if fuel <= 0.0 and msg_t <= 0.0:
            msg = "Fuel empty! Grab a red fuel can!"
            msg_t = 2.0
            _sfx("bad", 0.9)
    vel_y += gravity * delta
    vel_y = clampf(vel_y, -560.0, 640.0)
    var steps: int = clampi(int(ceil(absf(vel_y) * delta / 9.0)), 1, 14)
    var dt: float = delta / float(steps)
    for s in range(steps):
        player_y += vel_y * dt
        if player_y < top_pad + 56.0:
            player_y = top_pad + 56.0
            vel_y = maxf(vel_y, 0.0)
        # river surface at the canyon floor
        if player_y + PLAYER_R >= H - 76.0:
            _hurt("Splash! The river is not a runway.", H * 0.46)
            return
        for p in pillars:
            var pd: Dictionary = p
            var px: float = float(pd["x"])
            if PLAYER_X + PLAYER_R < px or PLAYER_X - PLAYER_R > px + PILLAR_W:
                continue
            var gap_y: float = float(pd["gap_y"])
            var gap_h: float = float(pd["gap_h"])
            var gap_top: float = gap_y - gap_h * 0.5
            var gap_bot: float = gap_y + gap_h * 0.5
            if player_y - PLAYER_R < gap_top or player_y + PLAYER_R > gap_bot:
                _hurt("Rock! Thread the middle of the gap.", gap_y)
                return

func step_world(delta: float) -> void:
    var ramp: float = lerpf(340.0, 545.0, clampf(distance_m / GOAL_M, 0.0, 1.0))
    speed = ramp * (0.55 if slow_t > 0.0 else 1.0)
    var move: float = speed * delta
    scroll_px += move
    distance_m += move / 26.0
    spawn_x -= move
    if spawn_x <= W + 80.0:
        spawn_x += 452.0
        _spawn_pillar(spawn_x)
    if distance_m >= next_milestone and distance_m < GOAL_M:
        _add(50)
        _sfx("coin", 1.0)
        msg = "%dm flown! Canyon speed rising..." % int(next_milestone)
        msg_t = 1.8
        next_milestone += 200.0
    var kept_p: Array = []
    for p in pillars:
        var pd: Dictionary = p
        pd["x"] = float(pd["x"]) - move
        if not bool(pd["passed"]) and float(pd["x"]) + PILLAR_W < PLAYER_X - PLAYER_R:
            pd["passed"] = true
            pillars_passed += 1
            _add(25)
            _sfx("pop", 1.05)
        if float(pd["x"]) > -PILLAR_W - 40.0:
            kept_p.append(pd)
    pillars = kept_p
    var kept_i: Array = []
    for it in items:
        var id: Dictionary = it
        id["x"] = float(id["x"]) - move
        var ip: Vector2 = Vector2(float(id["x"]), float(id["y"]))
        if not bool(id["taken"]) \
                and ip.distance_to(Vector2(PLAYER_X, player_y)) <= 52.0:
            id["taken"] = true
            if int(id["kind"]) == KIND_GEM:
                gems += 1
                _add(75)
                _sfx("coin", 1.25)
                _burst(ip, Color(0.50, 0.92, 0.98), 16)
                msg = "Canyon gem! +75 points."
            else:
                fuel = minf(fuel + 38.0, 100.0)
                _add(40)
                _sfx("power", 1.1)
                _burst(ip, Color(0.98, 0.52, 0.36), 16)
                msg = "Fuel can! Tank topped up."
            msg_t = 1.7
            _update_hud()
        if not bool(id["taken"]) and float(id["x"]) > -60.0:
            kept_i.append(id)
    items = kept_i
    if distance_m >= GOAL_M and state == "play":
        distance_m = GOAL_M
        state = "over"
        _add(500 + hearts * 150 + gems * 25)
        _update_hud()
        if ctx != null:
            ctx.end_game(true, "1600m - CANYON CONQUERED!")

func process_game(delta: float) -> void:
    time += delta
    delta = minf(delta, 0.05)
    if msg_t > 0.0:
        msg_t -= delta
    if invuln_t > 0.0:
        invuln_t -= delta
    if slow_t > 0.0:
        slow_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if state == "ready":
        ready_t -= delta
        player_y = H * 0.5 + sin(time * 3.2) * 12.0
        if ready_t <= 0.0:
            state = "play"
            msg = "Away we go! Hold to climb!"
            msg_t = 1.8
    elif state == "play":
        step_world(delta)
        if state == "play":
            step_player(delta)
        if int(distance_m) % 10 == 0:
            _update_hud()
    var kept: Array = []
    for p in particles:
        var pd: Dictionary = p
        pd["t"] = float(pd["t"]) + delta
        var vel: Vector2 = pd["vel"]
        vel.x -= 260.0 * delta
        vel.y -= 60.0 * delta
        pd["vel"] = vel
        var pos: Vector2 = pd["pos"]
        pd["pos"] = pos + vel * delta
        if float(pd["t"]) < 0.85:
            kept.append(pd)
    particles = kept

func smoke_exercise() -> Dictionary:
    # 1) A gem on the flight line must be collected by the scrolling world.
    state = "play"
    thrusting = false
    player_y = H * 0.5
    vel_y = 0.0
    items = [{"x": PLAYER_X + 8.0, "y": player_y, "kind": KIND_GEM,
        "taken": false, "phase": 0.0}]
    var gems_before: int = gems
    step_world(0.05)
    var gem_ok: bool = gems == gems_before + 1
    # 2) A pillar scrolling past the pilot must count as threaded.
    pillars = [{"x": PLAYER_X - PILLAR_W - 6.0, "gap_y": player_y,
        "gap_h": 300.0, "passed": false, "seed": 7}]
    var passed_before: int = pillars_passed
    var dist_before: float = distance_m
    step_world(0.1)
    var pillar_ok: bool = pillars_passed == passed_before + 1 \
        and distance_m > dist_before
    # Park safely in the hover state for the rest of the smoke run.
    state = "ready"
    ready_t = 2.0
    pillars = []
    items = []
    spawn_x = 1120.0
    _spawn_pillar(spawn_x)
    return {"ok": gem_ok and pillar_ok, "gems": gems,
        "pillars_passed": pillars_passed, "distance_m": int(distance_m)}

func _draw_heart(c: Vector2, s: float, col: Color) -> void:
    circ(c + Vector2(-s * 0.34, -s * 0.18), s * 0.38, col)
    circ(c + Vector2(s * 0.34, -s * 0.18), s * 0.38, col)
    var pts: PackedVector2Array = PackedVector2Array([
        c + Vector2(-s * 0.68, -s * 0.05), c + Vector2(s * 0.68, -s * 0.05),
        c + Vector2(0, s * 0.85)])
    draw_colored_polygon(pts, col)

func _mesa_layer(parallax: float, base_y: float, hgt: float, col: Color,
        seed_off: int) -> void:
    var span: float = 520.0
    var offset: float = fmod(scroll_px * parallax, span)
    for i in range(4):
        var x0: float = float(i) * span - offset - 80.0
        var wob: float = float((i * 67 + seed_off * 31) % 60)
        var pts: PackedVector2Array = PackedVector2Array([
            Vector2(x0, base_y), Vector2(x0 + 60, base_y - hgt - wob),
            Vector2(x0 + 330, base_y - hgt - wob),
            Vector2(x0 + 430, base_y - hgt * 0.45), Vector2(x0 + span, base_y)])
        draw_colored_polygon(pts, col)
        rr(Rect2(x0 + 60, base_y - hgt - wob, 270, 16), col.lightened(0.16), 6)

func _draw_pillar(pd: Dictionary) -> void:
    var px: float = float(pd["x"])
    var gap_y: float = float(pd["gap_y"])
    var gap_h: float = float(pd["gap_h"])
    var gap_top: float = gap_y - gap_h * 0.5
    var gap_bot: float = gap_y + gap_h * 0.5
    var seed_v: int = int(pd["seed"])
    # top rock
    var top_pts: PackedVector2Array = PackedVector2Array([
        Vector2(px - 8, top_pad + 18), Vector2(px + PILLAR_W + 8, top_pad + 18),
        Vector2(px + PILLAR_W - 10, gap_top - 26),
        Vector2(px + PILLAR_W * 0.55, gap_top),
        Vector2(px + 16, gap_top - 18)])
    draw_colored_polygon(top_pts, Color(0.72, 0.42, 0.30))
    # bottom rock
    var bot_pts: PackedVector2Array = PackedVector2Array([
        Vector2(px + 14, gap_bot + 16), Vector2(px + PILLAR_W * 0.5, gap_bot),
        Vector2(px + PILLAR_W - 12, gap_bot + 24),
        Vector2(px + PILLAR_W + 8, H - 60), Vector2(px - 8, H - 60)])
    draw_colored_polygon(bot_pts, Color(0.66, 0.38, 0.28))
    # strata stripes and cracks on both rocks
    for i in range(5):
        var ty: float = top_pad + 60.0 + float(i) * 52.0
        if ty < gap_top - 30.0:
            draw_line(Vector2(px + 8, ty), Vector2(px + PILLAR_W - 8, ty + 8),
                Color(0.84, 0.56, 0.38, 0.8), 9.0)
        var by: float = gap_bot + 52.0 + float(i) * 52.0
        if by < H - 84.0:
            draw_line(Vector2(px + 8, by), Vector2(px + PILLAR_W - 8, by - 8),
                Color(0.80, 0.52, 0.36, 0.8), 9.0)
    var crack_x: float = px + 26.0 + float(seed_v % 60)
    draw_line(Vector2(crack_x, gap_top - 84), Vector2(crack_x + 14, gap_top - 40),
        Color(0.40, 0.22, 0.16, 0.8), 4.0)
    draw_line(Vector2(crack_x + 14, gap_top - 40), Vector2(crack_x + 2, gap_top - 12),
        Color(0.40, 0.22, 0.16, 0.8), 4.0)
    # pale worn edges marking the safe gap
    draw_line(Vector2(px + 10, gap_top - 6), Vector2(px + PILLAR_W - 10, gap_top - 14),
        Color(0.98, 0.82, 0.58), 7.0)
    draw_line(Vector2(px + 10, gap_bot + 12), Vector2(px + PILLAR_W - 10, gap_bot + 4),
        Color(0.98, 0.82, 0.58), 7.0)
    # a cactus perched on the lower rock when there is room
    if gap_bot < H - 240.0:
        var cx: float = px + PILLAR_W * 0.5
        var cy: float = gap_bot + 6.0
        rr(Rect2(cx - 9, cy - 52, 18, 52), Color(0.30, 0.66, 0.40), 9)
        rr(Rect2(cx - 30, cy - 42, 14, 26), Color(0.30, 0.66, 0.40), 7)
        rr(Rect2(cx + 16, cy - 34, 14, 22), Color(0.30, 0.66, 0.40), 7)
        circ(Vector2(cx, cy - 56), 7.0, Color(0.98, 0.60, 0.68))

func _draw_item(id: Dictionary) -> void:
    var bob: float = sin(time * 3.4 + float(id["phase"])) * 7.0
    var c: Vector2 = Vector2(float(id["x"]), float(id["y"]) + bob)
    if int(id["kind"]) == KIND_GEM:
        circ(c, 34.0, Color(0.50, 0.92, 0.98, 0.28))
        var gem: PackedVector2Array = PackedVector2Array([
            c + Vector2(0, -24), c + Vector2(17, -6), c + Vector2(10, 20),
            c + Vector2(-10, 20), c + Vector2(-17, -6)])
        draw_colored_polygon(gem, Color(0.48, 0.92, 0.98))
        draw_line(c + Vector2(-17, -6), c + Vector2(17, -6),
            Color(1, 1, 1, 0.85), 3.0)
        star(c + Vector2(18, -20), 9.0, Color(1, 1, 1, 0.9), time * 3.0)
    else:
        circ(c, 36.0, Color(0.98, 0.52, 0.36, 0.30))
        rr(Rect2(c.x - 19, c.y - 24, 38, 50), Color(0.90, 0.32, 0.26), 8)
        rr(Rect2(c.x - 19, c.y - 24, 38, 13), Color(0.72, 0.22, 0.20), 6)
        rr(Rect2(c.x + 8, c.y - 36, 16, 15), Color(0.60, 0.60, 0.64), 4)
        draw_line(c + Vector2(-11, -2), c + Vector2(11, 18),
            Color(0.99, 0.86, 0.44), 6.0)
        draw_line(c + Vector2(11, -2), c + Vector2(-11, 18),
            Color(0.99, 0.86, 0.44), 6.0)
        txt("FUEL", c.x, c.y + 46.0, 19, Color(0.72, 0.24, 0.20), 90)

func _draw_pilot() -> void:
    var blink: bool = invuln_t > 0.0 and int(time * 10.0) % 2 == 0
    if blink and state == "play":
        return
    var c: Vector2 = Vector2(PLAYER_X, player_y)
    var tilt: float = clampf(vel_y / 900.0, -0.5, 0.65)
    if state == "ready":
        tilt = sin(time * 3.2) * 0.08
    var fwd: Vector2 = Vector2(cos(tilt), sin(tilt))
    var down: Vector2 = Vector2(-sin(tilt), cos(tilt))
    # jetpack flame and tanks
    if thrusting and fuel > 0.0 and state == "play":
        var flame_len: float = 58.0 + sin(time * 36.0) * 14.0
        var flame: PackedVector2Array = PackedVector2Array([
            c - fwd * 34.0 + down * 26.0,
            c - fwd * 40.0 + down * (30.0 + flame_len),
            c - fwd * 12.0 + down * 30.0])
        draw_colored_polygon(flame, Color(0.99, 0.60, 0.26, 0.92))
        var core: PackedVector2Array = PackedVector2Array([
            c - fwd * 30.0 + down * 28.0,
            c - fwd * 32.0 + down * (30.0 + flame_len * 0.55),
            c - fwd * 16.0 + down * 30.0])
        draw_colored_polygon(core, Color(0.99, 0.90, 0.52))
    for i in range(2):
        var tank_c: Vector2 = c - fwd * (26.0 + float(i) * 4.0) \
            + down * (-2.0 + float(i) * 0.0) + Vector2(0, float(i) * 2.0)
        var tank_pts: PackedVector2Array = PackedVector2Array([
            tank_c + fwd * 10.0 - down * 24.0, tank_c + fwd * 22.0 - down * 24.0,
            tank_c + fwd * 22.0 + down * 28.0, tank_c + fwd * 10.0 + down * 28.0])
        draw_colored_polygon(tank_pts,
            Color(0.82, 0.34, 0.28) if i == 0 else Color(0.70, 0.28, 0.24))
    # legs trailing, body, scarf, head with goggles
    draw_line(c + down * 22.0, c - fwd * 26.0 + down * 46.0,
        Color(0.30, 0.42, 0.72), 14.0)
    draw_line(c + down * 22.0 + fwd * 10.0, c - fwd * 12.0 + down * 52.0,
        Color(0.26, 0.36, 0.64), 14.0)
    circ(c - fwd * 28.0 + down * 48.0, 8.0, Color(0.42, 0.28, 0.18))
    circ(c - fwd * 12.0 + down * 54.0, 8.0, Color(0.42, 0.28, 0.18))
    var body_pts: PackedVector2Array = PackedVector2Array([
        c - fwd * 14.0 - down * 26.0, c + fwd * 20.0 - down * 22.0,
        c + fwd * 24.0 + down * 26.0, c - fwd * 10.0 + down * 28.0])
    draw_colored_polygon(body_pts, Color(0.96, 0.62, 0.30))
    rr(Rect2(c.x - 4, c.y - 4, 30, 12), Color(0.42, 0.30, 0.20), 5)
    var scarf_wave: float = sin(time * 9.0) * 8.0
    var scarf: PackedVector2Array = PackedVector2Array([
        c + fwd * 12.0 - down * 30.0,
        c - fwd * 52.0 - down * (26.0 + scarf_wave),
        c - fwd * 46.0 - down * (8.0 + scarf_wave),
        c + fwd * 10.0 - down * 14.0])
    draw_colored_polygon(scarf, Color(0.88, 0.30, 0.34))
    var head: Vector2 = c + fwd * 16.0 - down * 42.0
    circ(head, 21.0, Color(0.98, 0.80, 0.62))
    var cap_pts: PackedVector2Array = PackedVector2Array([
        head - fwd * 20.0 - down * 8.0, head + fwd * 18.0 - down * 12.0,
        head + fwd * 8.0 - down * 26.0, head - fwd * 12.0 - down * 24.0])
    draw_colored_polygon(cap_pts, Color(0.42, 0.30, 0.20))
    circ(head + fwd * 10.0 - down * 2.0, 9.0, Color(0.36, 0.78, 0.92))
    ring(head + fwd * 10.0 - down * 2.0, 9.0, Color(0.30, 0.22, 0.16), 3.5)
    circ(head + fwd * 13.0 - down * 5.0, 3.2, Color(1, 1, 1, 0.9))
    draw_line(c + fwd * 18.0, c + fwd * 40.0 + down * 16.0,
        Color(0.96, 0.62, 0.30), 13.0)
    circ(c + fwd * 42.0 + down * 18.0, 8.0, Color(0.98, 0.80, 0.62))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.99, 0.72, 0.46), Color(0.98, 0.52, 0.38))
    var shake: Vector2 = Vector2.ZERO
    if shake_t > 0.0:
        shake = Vector2(sin(time * 68.0), cos(time * 59.0)) * shake_t * 13.0
    # low sun and clouds
    var sun: Vector2 = Vector2(1030, 218)
    circ(sun, 86.0, Color(0.99, 0.88, 0.55, 0.35))
    circ(sun, 58.0, Color(0.99, 0.86, 0.50))
    for i in range(6):
        var cx: float = fmod(float(i) * 300.0 - scroll_px * 0.12, W + 320.0)
        if cx < -160.0:
            cx += W + 320.0
        var cy: float = top_pad + 60.0 + float(i % 3) * 52.0
        var cc: Color = Color(1.0, 0.94, 0.88, 0.9)
        circ(Vector2(cx, cy), 28.0, cc)
        circ(Vector2(cx + 36, cy + 6), 22.0, cc)
        circ(Vector2(cx - 34, cy + 8), 20.0, cc)
        rr(Rect2(cx - 52, cy, 104, 22), cc, 11)
    _mesa_layer(0.22, H - 120.0, 300.0, Color(0.86, 0.50, 0.38, 0.75), 2)
    _mesa_layer(0.45, H - 84.0, 190.0, Color(0.76, 0.42, 0.32, 0.9), 5)
    # finish arch appears as the goal nears
    var remain_px: float = (GOAL_M - distance_m) * 26.0
    if remain_px < 1500.0:
        var fx: float = PLAYER_X + remain_px
        rr(Rect2(fx - 14, top_pad + 60, 28, H - top_pad - 140),
            Color(0.36, 0.82, 0.92, 0.9), 10)
        for i2 in range(6):
            var fy: float = top_pad + 70.0 + float(i2) * 82.0
            rr(Rect2(fx - 14, fy, 28, 40),
                Color(1, 1, 1, 0.9) if i2 % 2 == 0 else Color(0.16, 0.16, 0.22, 0.9), 6)
        txt("FINISH", fx, top_pad + 48.0, 30, Color.WHITE, 220)
    for p in pillars:
        var pd: Dictionary = p
        _draw_pillar(pd)
    for it in items:
        var id: Dictionary = it
        if not bool(id["taken"]):
            _draw_item(id)
    # river at the canyon floor
    rr(Rect2(0, H - 76, W, 76), Color(0.24, 0.62, 0.82), 0)
    rr(Rect2(0, H - 76, W, 12), Color(0.55, 0.85, 0.95), 0)
    for i3 in range(14):
        var wx: float = fmod(float(i3) * 118.0 - scroll_px * 1.15, W + 140.0)
        if wx < -70.0:
            wx += W + 140.0
        var wy: float = H - 46.0 + float(i3 % 3) * 14.0
        draw_arc(Vector2(wx, wy), 26.0, PI * 1.08, PI * 1.92, 18,
            Color(1, 1, 1, 0.65), 4.0, true)
    rr(Rect2(0, H - 88, W, 14), Color(0.82, 0.56, 0.38), 0)
    for p2 in particles:
        var pd2: Dictionary = p2
        var ppos: Vector2 = pd2["pos"]
        var pcol: Color = pd2["col"]
        var a: float = 1.0 - float(pd2["t"]) / 0.85
        circ(ppos + shake, 9.0 * (1.0 - a) + 4.0,
            Color(pcol.r, pcol.g, pcol.b, a * 0.75))
    _draw_pilot()
    # hearts, distance progress, fuel gauge
    for h in range(maxi(hearts, 0)):
        _draw_heart(Vector2(58.0 + float(h) * 48.0, top_pad + 36.0), 28.0,
            Color(0.97, 0.40, 0.46))
    var bar: Rect2 = Rect2(W * 0.5 - 260.0, top_pad + 18.0, 520.0, 26.0)
    rr(bar, Color(0, 0, 0, 0.42), 13)
    var frac: float = clampf(distance_m / GOAL_M, 0.0, 1.0)
    if frac > 0.0:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * frac, 26.0),
            Color(0.99, 0.80, 0.36), 13)
    rr_outline(bar, Color(1, 1, 1, 0.7), 13, 2)
    txt("%dm / %dm" % [int(distance_m), int(GOAL_M)], W * 0.5,
        top_pad + 38.0, 22, Color(0.30, 0.16, 0.08), 500)
    var flag_x: float = bar.position.x + bar.size.x
    draw_line(Vector2(flag_x, top_pad + 8), Vector2(flag_x, top_pad + 52),
        Color.WHITE, 4.0)
    var flag: PackedVector2Array = PackedVector2Array([
        Vector2(flag_x, top_pad + 8), Vector2(flag_x + 34, top_pad + 18),
        Vector2(flag_x, top_pad + 30)])
    draw_colored_polygon(flag, Color(0.36, 0.82, 0.92))
    var fuel_bar: Rect2 = Rect2(W - 316.0, top_pad + 18.0, 196.0, 24.0)
    rr(fuel_bar, Color(0, 0, 0, 0.45), 12)
    var fuel_col: Color = Color(0.52, 0.92, 0.52) if fuel > 32.0 \
        else Color(0.98, 0.44, 0.34)
    if fuel > 0.0:
        rr(Rect2(fuel_bar.position.x, fuel_bar.position.y,
            fuel_bar.size.x * fuel / 100.0, 24.0), fuel_col, 12)
    rr_outline(fuel_bar, Color(1, 1, 1, 0.7), 12, 2)
    txt("FUEL", fuel_bar.get_center().x, top_pad + 37.0, 21,
        Color(0.14, 0.20, 0.12), 180)
    if state == "ready":
        var bob: float = sin(time * 5.0) * 6.0
        txt("HOLD TO CLIMB - RELEASE TO DIVE", W * 0.5, H * 0.30 + bob, 40,
            Color.WHITE, 900)
    var pill: Rect2 = Rect2(250, H - 44, W - 500, 38)
    rr(pill, Color(0.34, 0.18, 0.14, 0.94), 12)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Thread the pale-edged gaps. Grab fuel before the tank runs dry!"
    txt(line, W * 0.5, H - 18, 23, Color.WHITE, W - 540.0)

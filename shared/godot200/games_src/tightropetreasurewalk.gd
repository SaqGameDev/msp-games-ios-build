extends "res://scripts/game_base.gd"
## Tightrope Treasure Walk — landscape 1280x720. Carry a chest of treasure
## across three ropes strung between canyon towers. Wind gusts keep
## shoving your balance pole sideways; hold the left or right half of the
## screen (or drag) to lean back against the tilt. Grab the coins strung
## along each rope, do not fall, and deliver the chest three times.

const ROPES: int = 3
const START_LIVES: int = 3
const FALL_TILT: float = 0.85
const ROPE_X0: float = 196.0
const ROPE_X1: float = 1084.0

var rope_i: int = 0
var lives: int = START_LIVES
var tilt: float = 0.0            # radians, + leaning right
var tilt_vel: float = 0.0
var wind: float = 0.0            # -1..1 current gust
var wind_target: float = 0.0
var wind_t: float = 0.0
var progress: float = 0.0        # 0..1 across the current rope
var checkpoint: float = 0.0
var coins: Array = []            # {frac, taken}
var coins_got: int = 0
var hold_dir: int = 0
var state: String = "play"       # play | falling | celebrate | over
var state_t: float = 0.0
var fall_y: float = 0.0
var fall_rot: float = 0.0
var step_phase: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var drag_last_x: float = 0.0
var dragging: bool = false

func meta() -> Dictionary:
    return {"title": "Tightrope Treasure Walk",
        "tagline": "Three ropes, one chest, no safety net!",
        "howto": ["Hold the left or right half to lean that way.",
            "Wind gusts shove you - watch the wind gauge!",
            "Stay upright to keep walking. Grab coins on the rope.",
            "Cross all 3 ropes. Falling costs one of 3 lives."],
        "bg": Color(0.16, 0.30, 0.52), "accent": Color(0.99, 0.80, 0.34),
        "accent2": Color(0.55, 0.90, 0.95)}

func start_game() -> void:
    rope_i = 0
    lives = START_LIVES
    coins_got = 0
    particles = []
    hold_dir = 0
    dragging = false
    msg = "Rope 1: gentle breeze. Hold a side to lean!"
    msg_t = 3.0
    _start_rope(0)
    _update_hud()

func _wind_strength() -> float:
    var strengths: Array = [0.38, 0.62, 0.92]
    var s: float = strengths[rope_i]
    return s

func _start_rope(i: int) -> void:
    rope_i = i
    tilt = 0.0
    tilt_vel = 0.0
    wind = 0.0
    wind_target = 0.0
    wind_t = 1.2
    progress = 0.0
    checkpoint = 0.0
    hold_dir = 0
    state = "play"
    fall_y = 0.0
    fall_rot = 0.0
    coins = []
    var fracs: Array = [0.16, 0.32, 0.48, 0.64, 0.80, 0.92]
    for f in fracs:
        var ff: float = f
        coins.append({"frac": ff + rng.randf_range(-0.02, 0.02), "taken": false})

func _rope_y(frac: float) -> float:
    return 448.0 + sin(clampf(frac, 0.0, 1.0) * PI) * 52.0

func _walker_pos() -> Vector2:
    return Vector2(lerpf(ROPE_X0, ROPE_X1, progress), _rope_y(progress))

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("ROPE %d/%d   COINS %d   %d%%" % [mini(rope_i + 1, ROPES),
        ROPES, coins_got, int(progress * 100.0)])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p,
            "vel": Vector2(rng.randf_range(-240, 240), rng.randf_range(-340, -40)),
            "t": 0.0, "col": col})

func apply_nudge(dir: int, strength: float = 0.85) -> void:
    if state != "play":
        return
    tilt_vel += float(dir) * strength
    _sfx("tap", 0.9 if dir < 0 else 1.05)

func step_walker(delta: float) -> void:
    if state != "play":
        return
    # Wind: gusts pick a new target every couple of seconds and ease to it.
    wind_t -= delta
    if wind_t <= 0.0:
        wind_t = rng.randf_range(1.5, 2.7)
        var mag: float = _wind_strength() * rng.randf_range(0.35, 1.0)
        wind_target = mag if rng.randf() < 0.5 else -mag
        if absf(wind_target) > _wind_strength() * 0.8:
            msg = "Strong gust %s!" % ("from the left" if wind_target > 0.0 else "from the right")
            msg_t = 1.6
            _sfx("power", 0.7)
    wind = lerpf(wind, wind_target, clampf(delta * 1.6, 0.0, 1.0))
    # Balance physics in small substeps: gravity amplifies any lean,
    # wind pushes, and holding a side leans you back.
    var steps: int = 4
    var dt: float = delta / float(steps)
    for s in range(steps):
        var accel: float = tilt * 1.55 + wind * 0.85 + float(hold_dir) * 2.35
        tilt_vel += accel * dt
        tilt_vel *= pow(0.55, dt)
        tilt += tilt_vel * dt
    if absf(tilt) >= FALL_TILT:
        _fall()
        return
    # Upright walkers make progress; wobbling ones slow to a shuffle.
    var steadiness: float = clampf(1.0 - absf(tilt) / FALL_TILT, 0.0, 1.0)
    var speed: float = lerpf(0.012, 0.046, steadiness)
    progress += speed * delta
    step_phase += delta * lerpf(2.0, 7.5, steadiness)
    var seg: float = floor(progress * 3.0) / 3.0
    if seg > checkpoint:
        checkpoint = seg
        msg = "Checkpoint reached on rope %d!" % (rope_i + 1)
        msg_t = 1.8
        _sfx("good", 1.0)
    for c in coins:
        var cd: Dictionary = c
        if not bool(cd["taken"]) and absf(progress - float(cd["frac"])) < 0.018:
            cd["taken"] = true
            coins_got += 1
            _add(60)
            _sfx("coin", 1.0 + float(coins_got % 6) * 0.05)
            var cp: Vector2 = Vector2(lerpf(ROPE_X0, ROPE_X1, float(cd["frac"])),
                _rope_y(float(cd["frac"])) - 44.0)
            _burst(cp, Color(0.99, 0.84, 0.38), 14)
            msg = "Coin snatched! %d in the chest." % coins_got
            msg_t = 1.6
    if progress >= 1.0:
        _rope_done()
        return
    _update_hud()

func _fall() -> void:
    lives -= 1
    state = "falling"
    state_t = 1.25
    fall_y = 0.0
    fall_rot = tilt
    hold_dir = 0
    _sfx("hurt", 0.85)
    _burst(_walker_pos(), Color(0.95, 0.55, 0.42), 18)
    if lives <= 0:
        msg = "The chest is lost to the canyon..."
    else:
        msg = "Down you go! Back to the last checkpoint."
    msg_t = 2.4
    _update_hud()

func _rope_done() -> void:
    progress = 1.0
    _add(250 + rope_i * 100)
    _burst(_walker_pos() + Vector2(0, -70), Color(0.99, 0.85, 0.40), 34)
    if rope_i + 1 >= ROPES:
        state = "over"
        _add(lives * 100 + coins_got * 25)
        _update_hud()
        if ctx != null:
            ctx.end_game(true, "TREASURE DELIVERED - ALL 3 ROPES!")
        return
    state = "celebrate"
    state_t = 1.5
    _sfx("win", 1.0 + float(rope_i) * 0.1)
    msg = "Rope %d crossed! The wind picks up..." % (rope_i + 1)
    msg_t = 2.4
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    delta = minf(delta, 0.05)
    if msg_t > 0.0:
        msg_t -= delta
    if state == "play":
        step_walker(delta)
    elif state == "falling":
        state_t -= delta
        fall_y += delta * 340.0
        fall_rot += delta * (2.4 if tilt >= 0.0 else -2.4)
        if state_t <= 0.0:
            if lives <= 0:
                state = "over"
                _update_hud()
                if ctx != null:
                    ctx.end_game(false, "LOST THE CHEST ON ROPE %d" % (rope_i + 1))
            else:
                progress = checkpoint
                tilt = 0.0
                tilt_vel = 0.0
                wind = 0.0
                wind_target = 0.0
                wind_t = 1.4
                fall_y = 0.0
                state = "play"
                msg = "Steady now - lean against the gusts!"
                msg_t = 2.2
                _update_hud()
    elif state == "celebrate":
        state_t -= delta
        if state_t <= 0.0:
            _start_rope(rope_i + 1)
            msg = "Rope %d of %d - stronger wind!" % [rope_i + 1, ROPES]
            msg_t = 2.4
            _update_hud()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 600.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.0:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        dragging = true
        drag_last_x = p.x
        hold_dir = -1 if p.x < W * 0.5 else 1
        apply_nudge(hold_dir, 0.38)
    elif event is InputEventScreenDrag:
        if not dragging:
            return
        var p2: Vector2 = press_pos(event)
        var dx: float = p2.x - drag_last_x
        drag_last_x = p2.x
        hold_dir = -1 if p2.x < W * 0.5 else 1
        if absf(dx) > 6.0:
            tilt_vel += clampf(dx, -40.0, 40.0) * 0.006
    elif is_release(event):
        dragging = false
        hold_dir = 0

func smoke_exercise() -> Dictionary:
    state = "play"
    tilt = 0.45
    tilt_vel = 0.0
    wind = 0.0
    wind_target = 0.0
    wind_t = 10.0
    hold_dir = 0
    var before: float = absf(tilt)
    apply_nudge(-1, 0.95)
    step_walker(0.25)
    return {"ok": state == "play" and absf(tilt) < before - 0.08,
        "tilt_before": before, "tilt_after": tilt}

func _draw_heart(c: Vector2, s: float, col: Color) -> void:
    circ(c + Vector2(-s * 0.34, -s * 0.18), s * 0.38, col)
    circ(c + Vector2(s * 0.34, -s * 0.18), s * 0.38, col)
    var pts: PackedVector2Array = PackedVector2Array([
        c + Vector2(-s * 0.68, -s * 0.05), c + Vector2(s * 0.68, -s * 0.05),
        c + Vector2(0, s * 0.85)])
    draw_colored_polygon(pts, col)

func _draw_tower(x: float, flip: bool) -> void:
    var stone: Color = Color(0.55, 0.48, 0.44)
    var dark: Color = Color(0.42, 0.36, 0.33)
    rr(Rect2(x - 78, 300, 156, H - 300), stone, 10)
    for i in range(7):
        var by: float = 330.0 + float(i) * 56.0
        draw_line(Vector2(x - 78, by), Vector2(x + 78, by), Color(0, 0, 0, 0.18), 4.0)
        var bx: float = x - 30.0 if i % 2 == 0 else x + 26.0
        draw_line(Vector2(bx, by), Vector2(bx, by + 56.0), Color(0, 0, 0, 0.18), 4.0)
    rr(Rect2(x - 96, 268, 192, 42), dark, 10)
    for i2 in range(4):
        rr(Rect2(x - 92.0 + float(i2) * 50.0, 238, 34, 36), dark, 6)
    # banner and anchor post
    var banner_col: Color = Color(0.85, 0.32, 0.34) if not flip else Color(0.30, 0.62, 0.85)
    var bx2: float = x - 34.0
    var sway: float = wind * 16.0 + sin(time * 2.4 + x) * 4.0
    var banner: PackedVector2Array = PackedVector2Array([
        Vector2(bx2, 322), Vector2(bx2 + 68, 322),
        Vector2(bx2 + 68 + sway, 428), Vector2(bx2 + 34 + sway, 398),
        Vector2(bx2 + sway, 428)])
    draw_colored_polygon(banner, banner_col)
    star(Vector2(bx2 + 34 + sway * 0.5, 366), 19, Color(0.99, 0.86, 0.46))
    var post_x: float = ROPE_X0 if not flip else ROPE_X1
    draw_line(Vector2(post_x, 448), Vector2(post_x, 396), Color(0.40, 0.27, 0.16), 12.0)
    circ(Vector2(post_x, 448), 11, Color(0.30, 0.30, 0.34))

func _draw_walker(feet: Vector2, ang: float) -> void:
    var up: Vector2 = Vector2(sin(ang), -cos(ang))
    var right: Vector2 = Vector2(cos(ang), sin(ang))
    var hip: Vector2 = feet + up * 62.0
    var shoulder: Vector2 = feet + up * 108.0
    var head: Vector2 = feet + up * 136.0
    # balance pole, drooping ends, tilts a little more than the body
    var pole_ang: float = ang * 1.25
    var pole_dir: Vector2 = Vector2(cos(pole_ang), sin(pole_ang))
    var pole_c: Vector2 = shoulder + up * 6.0
    draw_line(pole_c - pole_dir * 168.0 + Vector2(0, 20),
        pole_c + pole_dir * 168.0 + Vector2(0, 20), Color(0.48, 0.33, 0.20), 8.0)
    circ(pole_c - pole_dir * 168.0 + Vector2(0, 20), 13, Color(0.85, 0.36, 0.34))
    circ(pole_c + pole_dir * 168.0 + Vector2(0, 20), 13, Color(0.85, 0.36, 0.34))
    # legs mid-step along the rope
    var step: float = sin(step_phase) * 20.0
    draw_line(hip, feet + Vector2(step, -2), Color(0.24, 0.30, 0.55), 13.0)
    draw_line(hip, feet + Vector2(-step, -2), Color(0.20, 0.25, 0.46), 13.0)
    circ(feet + Vector2(step, -2), 9, Color(0.16, 0.12, 0.10))
    circ(feet + Vector2(-step, -2), 9, Color(0.16, 0.12, 0.10))
    # treasure chest strapped on the back
    var chest_c: Vector2 = hip + up * 34.0 - right * 30.0
    var chest: PackedVector2Array = PackedVector2Array([
        chest_c - right * 30.0 - up * 24.0, chest_c + right * 30.0 - up * 24.0,
        chest_c + right * 30.0 + up * 24.0, chest_c - right * 30.0 + up * 24.0])
    draw_colored_polygon(chest, Color(0.52, 0.34, 0.18))
    draw_line(chest_c - right * 30.0, chest_c + right * 30.0,
        Color(0.99, 0.80, 0.34), 7.0)
    circ(chest_c, 9, Color(0.99, 0.84, 0.38))
    circ(chest_c, 4, Color(0.62, 0.44, 0.16))
    # torso, arms to the pole, head with cap
    draw_line(hip, shoulder, Color(0.92, 0.55, 0.26), 24.0)
    draw_line(shoulder, pole_c - pole_dir * 92.0 + Vector2(0, 14),
        Color(0.96, 0.76, 0.58), 11.0)
    draw_line(shoulder, pole_c + pole_dir * 92.0 + Vector2(0, 14),
        Color(0.96, 0.76, 0.58), 11.0)
    circ(head, 24, Color(0.98, 0.80, 0.62))
    var cap: PackedVector2Array = PackedVector2Array([
        head - right * 26.0 - up * 8.0, head + right * 26.0 - up * 8.0,
        head + right * 12.0 - up * 30.0, head - right * 12.0 - up * 30.0])
    draw_colored_polygon(cap, Color(0.30, 0.62, 0.85))
    circ(head + right * 9.0 - up * 2.0, 3.6, Color(0.12, 0.10, 0.10))
    var mouth: float = 7.0 if absf(tilt) < 0.4 else -5.0
    draw_arc(head + right * 6.0 + up * 8.0, 8.0, 0.15 * PI, 0.85 * PI,
        12, Color(0.45, 0.26, 0.18), 3.0, true)
    if mouth < 0.0:
        circ(head + right * 6.0 + up * 12.0, 4.5, Color(0.45, 0.26, 0.18))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.20, 0.42, 0.72), Color(0.72, 0.82, 0.92))
    circ(Vector2(W * 0.86, top_pad + 66.0), 44, Color(0.99, 0.88, 0.55))
    circ(Vector2(W * 0.86, top_pad + 66.0), 66, Color(0.99, 0.88, 0.55, 0.25))
    # drifting clouds, pushed by the wind
    for i in range(5):
        var cx: float = wrapf(120.0 + float(i) * 300.0 + time * (14.0 + wind * 60.0),
            -160.0, W + 160.0)
        var cy: float = top_pad + 44.0 + float(i % 3) * 52.0
        circ(Vector2(cx, cy), 34, Color(1, 1, 1, 0.88))
        circ(Vector2(cx + 38, cy + 6), 26, Color(1, 1, 1, 0.88))
        circ(Vector2(cx - 38, cy + 8), 24, Color(1, 1, 1, 0.88))
    # distant canyon walls and river far below
    var cliff_l: PackedVector2Array = PackedVector2Array([
        Vector2(0, H), Vector2(0, 470), Vector2(150, 560), Vector2(230, H)])
    var cliff_r: PackedVector2Array = PackedVector2Array([
        Vector2(W, H), Vector2(W, 470), Vector2(W - 150, 560), Vector2(W - 230, H)])
    draw_colored_polygon(cliff_l, Color(0.62, 0.42, 0.32))
    draw_colored_polygon(cliff_r, Color(0.58, 0.38, 0.30))
    rr(Rect2(190, H - 92, W - 380, 92), Color(0.24, 0.62, 0.78), 0)
    for i2 in range(7):
        var rx: float = 280.0 + float(i2) * 120.0 + sin(time * 2.0 + float(i2)) * 16.0
        draw_line(Vector2(rx, H - 58), Vector2(rx + 58, H - 58),
            Color(1, 1, 1, 0.55), 5.0)
    _draw_tower(104.0, false)
    _draw_tower(W - 104.0, true)
    # the rope, sagging under its own weight
    var rope_pts: PackedVector2Array = PackedVector2Array()
    for k in range(41):
        var f: float = float(k) / 40.0
        rope_pts.append(Vector2(lerpf(ROPE_X0, ROPE_X1, f), _rope_y(f)))
    draw_polyline(rope_pts, Color(0.36, 0.24, 0.14), 7.0, true)
    draw_polyline(rope_pts, Color(0.62, 0.46, 0.28), 3.0, true)
    # checkpoint flags
    for seg_i in range(1, 3):
        var sf: float = float(seg_i) / 3.0
        var sp: Vector2 = Vector2(lerpf(ROPE_X0, ROPE_X1, sf), _rope_y(sf))
        var got: bool = checkpoint >= sf
        draw_line(sp, sp + Vector2(0, -40), Color(0.40, 0.27, 0.16), 5.0)
        var flag: PackedVector2Array = PackedVector2Array([
            sp + Vector2(0, -40), sp + Vector2(34, -31), sp + Vector2(0, -22)])
        draw_colored_polygon(flag,
            Color(0.45, 0.95, 0.60) if got else Color(0.85, 0.82, 0.75))
    # coins strung above the rope
    for c in coins:
        var cd: Dictionary = c
        if bool(cd["taken"]):
            continue
        var cf: float = float(cd["frac"])
        var cp: Vector2 = Vector2(lerpf(ROPE_X0, ROPE_X1, cf),
            _rope_y(cf) - 44.0 + sin(time * 3.0 + cf * 20.0) * 5.0)
        var squash: float = absf(cos(time * 3.4 + cf * 24.0)) * 0.65 + 0.35
        circ(cp, 21.0 * squash + 4.0, Color(0.99, 0.82, 0.36))
        ring(cp, 21.0 * squash + 4.0, Color(0.80, 0.58, 0.18), 3.5)
        txt("$", cp.x, cp.y + 9, 26, Color(0.72, 0.50, 0.14), 40)
    # wind streaks
    if absf(wind) > 0.12 and state == "play":
        for i3 in range(8):
            var wy: float = 240.0 + float(i3) * 44.0
            var wx: float = wrapf(float(i3) * 210.0 + time * wind * 620.0,
                -140.0, W + 140.0)
            draw_line(Vector2(wx, wy), Vector2(wx + wind * 110.0, wy),
                Color(1, 1, 1, clampf(absf(wind) * 0.55, 0.0, 0.5)), 5.0)
    var feet: Vector2 = _walker_pos()
    if state == "falling":
        _draw_walker(feet + Vector2(tilt * 60.0, fall_y), fall_rot)
    else:
        _draw_walker(feet, tilt)
    # info row: lives, rope progress, wind gauge, tilt meter
    for h in range(START_LIVES):
        var hc: Color = Color(0.97, 0.36, 0.42) if h < lives else Color(0.40, 0.44, 0.52, 0.7)
        _draw_heart(Vector2(52.0 + float(h) * 52.0, top_pad + 34.0), 30.0, hc)
    var bar: Rect2 = Rect2(W * 0.5 - 240.0, top_pad + 16.0, 480.0, 26.0)
    rr(bar, Color(0, 0, 0, 0.40), 13)
    rr(Rect2(bar.position.x, bar.position.y,
        bar.size.x * ((float(rope_i) + progress) / float(ROPES)), 26.0),
        Color(0.99, 0.80, 0.34), 13)
    rr_outline(bar, Color(1, 1, 1, 0.6), 13, 2)
    txt("ROPE %d / %d" % [mini(rope_i + 1, ROPES), ROPES], W * 0.5,
        top_pad + 37.0, 24, Color(0.20, 0.16, 0.10), 300)
    # wind gauge (top right)
    var gauge: Rect2 = Rect2(W - 316.0, top_pad + 12.0, 196.0, 34.0)
    rr(gauge, Color(0.10, 0.20, 0.38, 0.85), 12)
    txt("WIND", gauge.position.x + 42.0, gauge.position.y + 24.0, 22,
        Color.WHITE, 80)
    var wcx: float = gauge.position.x + 138.0
    draw_line(Vector2(wcx, gauge.position.y + 6), Vector2(wcx, gauge.position.y + 28),
        Color(1, 1, 1, 0.6), 3.0)
    var wlen: float = wind * 44.0
    draw_line(Vector2(wcx, gauge.position.y + 17),
        Vector2(wcx + wlen, gauge.position.y + 17), Color(0.55, 0.90, 0.95), 7.0)
    if absf(wind) > 0.05:
        var tip: float = wcx + wlen
        var dir_s: float = 1.0 if wind > 0.0 else -1.0
        var head: PackedVector2Array = PackedVector2Array([
            Vector2(tip + dir_s * 12.0, gauge.position.y + 17),
            Vector2(tip, gauge.position.y + 8),
            Vector2(tip, gauge.position.y + 26)])
        draw_colored_polygon(head, Color(0.55, 0.90, 0.95))
    # tilt meter under the walker
    var meter_c: Vector2 = Vector2(W * 0.5, H - 118.0)
    rr(Rect2(meter_c.x - 190, meter_c.y - 20, 380, 40),
        Color(0.10, 0.18, 0.34, 0.88), 14)
    rr(Rect2(meter_c.x - 178, meter_c.y - 9, 62, 18), Color(0.92, 0.38, 0.34), 8)
    rr(Rect2(meter_c.x + 116, meter_c.y - 9, 62, 18), Color(0.92, 0.38, 0.34), 8)
    rr(Rect2(meter_c.x - 116, meter_c.y - 9, 232, 18), Color(0.45, 0.85, 0.55), 8)
    var needle_x: float = meter_c.x + clampf(tilt / FALL_TILT, -1.0, 1.0) * 172.0
    draw_line(Vector2(needle_x, meter_c.y - 16), Vector2(needle_x, meter_c.y + 16),
        Color.WHITE, 6.0)
    txt("LEAN", meter_c.x - 238.0, meter_c.y + 8.0, 24, Color.WHITE, 90)
    txt("< HOLD", 92.0, H - 110.0, 28,
        Color(1.0, 0.92, 0.60) if hold_dir < 0 else Color(1, 1, 1, 0.75), 170)
    txt("HOLD >", W - 92.0, H - 110.0, 28,
        Color(1.0, 0.92, 0.60) if hold_dir > 0 else Color(1, 1, 1, 0.75), 170)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 1.0
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(240, H - 66, W - 480, 48)
    rr(pill, Color(0.08, 0.16, 0.32, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Lean into the gust, keep the needle out of the red."
    txt(line, W * 0.5, H - 35, 24, Color.WHITE, W - 520.0)

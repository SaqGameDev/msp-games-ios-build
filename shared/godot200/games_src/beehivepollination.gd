extends "res://scripts/game_base.gd"
## Bee Hive Pollination — landscape route arcade. Tap anywhere and
## the bee flies smoothly there. Touch a flower to load up with
## pollen (the bee turns golden), then return to the hive to deposit
## it. Wasps patrol the meadow: a sting drops your pollen and costs
## a heart. Deposit 6 loads to win; 3 stings, or the 120-second
## timer with fewer than 4 deposits, loses.

const QUOTA: int = 6
const MAX_HEARTS: int = 3
const TIME_LIMIT: float = 120.0
const FLOWER_COUNT: int = 5
const BEE_SPEED: float = 460.0
const FLOWER_COLS: Array = [
    Color(0.96, 0.45, 0.62), Color(0.62, 0.50, 0.96), Color(0.98, 0.55, 0.30),
    Color(0.45, 0.72, 0.98), Color(0.96, 0.85, 0.35),
]

var bee: Vector2 = Vector2.ZERO
var target: Vector2 = Vector2.ZERO
var carrying: bool = false
var deposited: int = 0
var hearts: int = MAX_HEARTS
var time_left: float = TIME_LIMIT
var invuln_t: float = 0.0
var flowers: Array = []   # {pos, col_i, respawn_t}
var wasps: Array = []     # {base, phase, amp, speed, pos}
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Bee Hive Pollination",
        "tagline": "Gather pollen and bring it home to the hive!",
        "howto": ["Tap anywhere - the bee flies to that spot.",
            "Touch a flower to pick up golden pollen.",
            "Fly back to the hive to deposit it. 6 loads wins!",
            "Avoid the wasps: a sting drops pollen and a heart."],
        "bg": Color(0.20, 0.42, 0.24), "accent": Color(0.99, 0.80, 0.30),
        "accent2": Color(0.96, 0.55, 0.72)}

func _hive_pos() -> Vector2:
    return Vector2(138.0, H * 0.54)

func _random_flower_pos() -> Vector2:
    return Vector2(rng.randf_range(W * 0.34, W - 110.0),
        rng.randf_range(top_pad + 90.0, H - 150.0))

func start_game() -> void:
    bee = _hive_pos() + Vector2(120, 0)
    target = bee
    carrying = false
    deposited = 0
    hearts = MAX_HEARTS
    time_left = TIME_LIMIT
    invuln_t = 0.0
    state = "play"
    particles = []
    flowers = []
    for i in range(FLOWER_COUNT):
        flowers.append({"pos": _random_flower_pos(), "col_i": i % FLOWER_COLS.size(),
            "respawn_t": 0.0})
    wasps = []
    var bases: Array = [
        Vector2(W * 0.58, H * 0.36), Vector2(W * 0.80, H * 0.66),
        Vector2(W * 0.44, H * 0.74),
    ]
    for i in range(bases.size()):
        var base: Vector2 = bases[i]
        wasps.append({"base": base, "phase": float(i) * 2.1,
            "amp": 120.0 + float(i) * 26.0, "speed": 0.85 + float(i) * 0.16,
            "pos": base})
    msg = "Tap a flower to fly there and load up!"
    msg_t = 3.4
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("POLLEN %d/%d   HEARTS %d   TIME %d" % [deposited, QUOTA,
            hearts, int(ceil(time_left))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-210, 210),
            rng.randf_range(-320, -60)), "t": 0.0, "col": col})

func fly_to(p: Vector2) -> void:
    target = Vector2(clampf(p.x, 46.0, W - 46.0),
        clampf(p.y, top_pad + 44.0, H - 96.0))

func _deposit() -> void:
    carrying = false
    deposited += 1
    if ctx != null:
        ctx.add_score(150)
    _burst(_hive_pos(), Color(0.99, 0.85, 0.35), 26)
    _sfx("coin", 1.0 + float(deposited) * 0.05)
    msg = "Pollen deposited! %d/%d" % [deposited, QUOTA]
    msg_t = 2.2
    _update_hud()
    if deposited >= QUOTA:
        state = "over"
        if ctx != null:
            ctx.add_score(int(time_left) * 2 + hearts * 50)
            ctx.end_game(true, "HIVE FULL - POLLINATION COMPLETE!")
        _sfx("win")

func _sting() -> void:
    hearts -= 1
    invuln_t = 2.2
    var dropped: bool = carrying
    carrying = false
    _burst(bee, Color(0.96, 0.42, 0.36), 20)
    _sfx("hurt", 0.9)
    if dropped:
        msg = "Stung! Pollen dropped. Hearts %d" % hearts
    else:
        msg = "Stung by a wasp! Hearts %d" % hearts
    msg_t = 2.6
    _update_hud()
    if hearts <= 0 and state == "play":
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "STUNG OUT - %d LOADS DELIVERED" % deposited)

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if invuln_t > 0.0:
        invuln_t -= delta
    if state == "play":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            state = "over"
            if deposited >= 4:
                _sfx("win")
                if ctx != null:
                    ctx.end_game(true, "TIME! %d LOADS - A FINE DAY'S WORK" % deposited)
            else:
                _sfx("lose")
                if ctx != null:
                    ctx.end_game(false, "TIME OUT - ONLY %d LOADS" % deposited)
        # bee flight: smooth approach to the tapped point
        var to_target: Vector2 = target - bee
        var dist: float = to_target.length()
        if dist > 4.0:
            var step: float = minf(BEE_SPEED * delta, dist)
            bee += to_target.normalized() * step
        bee.x = clampf(bee.x, 40.0, W - 40.0)
        bee.y = clampf(bee.y, top_pad + 40.0, H - 90.0)
        # flowers: collect / respawn
        for i in range(flowers.size()):
            var fl: Dictionary = flowers[i]
            if float(fl["respawn_t"]) > 0.0:
                fl["respawn_t"] = float(fl["respawn_t"]) - delta
                if float(fl["respawn_t"]) <= 0.0:
                    fl["pos"] = _random_flower_pos()
                flowers[i] = fl
                continue
            var fpos: Vector2 = fl["pos"]
            if not carrying and bee.distance_to(fpos) < 58.0:
                carrying = true
                fl["respawn_t"] = 2.5
                flowers[i] = fl
                if ctx != null:
                    ctx.add_score(40)
                _burst(fpos, Color(0.99, 0.85, 0.35), 18)
                _sfx("pop", 1.15)
                msg = "Loaded with pollen - back to the hive!"
                msg_t = 2.2
                _update_hud()
        # hive deposit
        if carrying and bee.distance_to(_hive_pos()) < 92.0:
            _deposit()
        # wasps patrol on sine paths
        for i in range(wasps.size()):
            var wp: Dictionary = wasps[i]
            var base: Vector2 = wp["base"]
            var phase: float = float(wp["phase"]) + time * float(wp["speed"])
            var amp: float = float(wp["amp"])
            var wpos: Vector2 = base + Vector2(sin(phase) * amp,
                cos(phase * 1.35) * amp * 0.52)
            wp["pos"] = wpos
            wasps[i] = wp
            if state == "play" and invuln_t <= 0.0 and bee.distance_to(wpos) < 52.0:
                _sting()
        if int(time * 2.0) != int((time - delta) * 2.0):
            _update_hud()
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
        fly_to(press_pos(event))
        _sfx("tap", 1.05)
    elif event is InputEventScreenDrag:
        fly_to(press_pos(event))

func smoke_exercise() -> Dictionary:
    # park the wasps in a far corner so the test flight is about the
    # real bee/flower/hive code, not about dodging
    for i in range(wasps.size()):
        var wp: Dictionary = wasps[i]
        wp["base"] = Vector2(W - 70.0, top_pad + 56.0)
        wp["amp"] = 8.0
        wp["pos"] = wp["base"]
        wasps[i] = wp
    invuln_t = 30.0
    var before: int = deposited
    # fly to the nearest live flower until loaded
    var best: Vector2 = Vector2.ZERO
    var best_d: float = 1.0e9
    for fl in flowers:
        var d: Dictionary = fl
        if float(d["respawn_t"]) > 0.0:
            continue
        var fpos: Vector2 = d["pos"]
        var dist: float = bee.distance_to(fpos)
        if dist < best_d:
            best_d = dist
            best = fpos
    fly_to(best)
    var steps: int = 0
    while not carrying and steps < 300 and state == "play":
        process_game(0.05)
        steps += 1
    var loaded: bool = carrying
    fly_to(_hive_pos())
    steps = 0
    while deposited <= before and steps < 300 and state == "play":
        process_game(0.05)
        steps += 1
    return {"ok": loaded and deposited > before, "deposited": deposited,
        "carrying_was": loaded, "hearts": hearts}

func _draw_flower(pos: Vector2, col: Color, sway: float) -> void:
    var top: Vector2 = pos + Vector2(sin(sway) * 6.0, -34)
    draw_line(pos + Vector2(0, 44), top, Color(0.24, 0.58, 0.28), 7.0)
    var leaf: PackedVector2Array = PackedVector2Array([
        pos + Vector2(0, 26), pos + Vector2(34, 10), pos + Vector2(36, 36)])
    draw_colored_polygon(leaf, Color(0.34, 0.72, 0.36))
    for i in range(6):
        var ang: float = float(i) * TAU / 6.0 + sway * 0.15
        circ(top + Vector2(cos(ang), sin(ang)) * 24.0, 17.0, col)
    circ(top, 16.0, Color(0.99, 0.85, 0.35))
    circ(top, 8.0, Color(0.92, 0.62, 0.22))

func _draw_bee(pos: Vector2) -> void:
    var bob: float = sin(time * 7.0) * 4.0
    var c: Vector2 = pos + Vector2(0, bob)
    if invuln_t > 0.0 and int(time * 10.0) % 2 == 0:
        ring(c, 44.0, Color(1, 1, 1, 0.65), 4.0)
    var facing: float = 1.0
    if target.x < bee.x - 6.0:
        facing = -1.0
    # wings
    var flap: float = sin(time * 34.0) * 10.0
    circ(c + Vector2(-6, -26 - flap * 0.4), 19.0, Color(1, 1, 1, 0.75))
    circ(c + Vector2(14 * facing, -24 + flap * 0.4), 15.0, Color(1, 1, 1, 0.60))
    # body: golden all over while carrying pollen
    var body_col: Color = Color(0.99, 0.78, 0.22) if carrying else Color(0.98, 0.84, 0.38)
    circ(c + Vector2(-16 * facing, 0), 24.0, body_col)
    circ(c + Vector2(4 * facing, 0), 26.0, body_col)
    if not carrying:
        rr(Rect2(c.x - 14, c.y - 24, 11, 48), Color(0.20, 0.16, 0.12), 5)
        rr(Rect2(c.x + 4 * facing - 5, c.y - 25, 11, 50), Color(0.20, 0.16, 0.12), 5)
    else:
        star(c + Vector2(-6, -34), 13, Color(0.99, 0.90, 0.45))
        circ(c + Vector2(-24 * facing, 16), 11.0, Color(0.99, 0.70, 0.20))
        circ(c + Vector2(2, 22), 10.0, Color(0.99, 0.70, 0.20))
    # head + smile
    circ(c + Vector2(28 * facing, -4), 17.0, Color(0.30, 0.22, 0.14))
    circ(c + Vector2(34 * facing, -9), 5.0, Color.WHITE)
    circ(c + Vector2(35 * facing, -9), 2.6, Color(0.12, 0.10, 0.08))
    draw_arc(c + Vector2(30 * facing, 2), 8.0, 0.15 * PI, 0.75 * PI, 16,
        Color.WHITE, 3.5, true)
    # stinger
    var sting: PackedVector2Array = PackedVector2Array([
        c + Vector2(-36 * facing, -7), c + Vector2(-36 * facing, 7),
        c + Vector2(-52 * facing, 0)])
    draw_colored_polygon(sting, Color(0.20, 0.16, 0.12))

func _draw_wasp(pos: Vector2, phase: float) -> void:
    var c: Vector2 = pos + Vector2(0, sin(time * 9.0 + phase) * 4.0)
    ring(c, 40.0, Color(0.96, 0.42, 0.36, 0.35 + sin(time * 5.0) * 0.15), 4.0)
    var flap: float = sin(time * 38.0 + phase) * 9.0
    circ(c + Vector2(-4, -24 - flap * 0.4), 17.0, Color(1, 1, 1, 0.65))
    circ(c + Vector2(12, -22 + flap * 0.4), 13.0, Color(1, 1, 1, 0.50))
    circ(c + Vector2(-14, 0), 21.0, Color(0.96, 0.62, 0.16))
    circ(c + Vector2(4, 0), 23.0, Color(0.96, 0.62, 0.16))
    rr(Rect2(c.x - 12, c.y - 21, 10, 42), Color(0.16, 0.12, 0.10), 5)
    rr(Rect2(c.x + 5, c.y - 22, 10, 44), Color(0.16, 0.12, 0.10), 5)
    circ(c + Vector2(26, -3), 15.0, Color(0.22, 0.16, 0.12))
    # angry eyes
    draw_line(c + Vector2(20, -13), c + Vector2(32, -7), Color(0.96, 0.42, 0.36), 4.0)
    circ(c + Vector2(29, -6), 4.0, Color(0.96, 0.42, 0.36))
    var sting: PackedVector2Array = PackedVector2Array([
        c + Vector2(-31, -6), c + Vector2(-31, 6), c + Vector2(-50, 0)])
    draw_colored_polygon(sting, Color(0.16, 0.12, 0.10))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.55, 0.82, 0.95), Color(0.78, 0.92, 0.86))
    # sun + clouds
    circ(Vector2(W - 120, top_pad + 66), 44, Color(0.99, 0.88, 0.42))
    ring(Vector2(W - 120, top_pad + 66), 58, Color(0.99, 0.88, 0.42, 0.45), 6.0)
    for i in range(4):
        var cx: float = fmod(float(i) * 340.0 + time * 14.0, W + 240.0) - 120.0
        var cy: float = top_pad + 58.0 + float(i % 2) * 52.0
        circ(Vector2(cx, cy), 34, Color(1, 1, 1, 0.85))
        circ(Vector2(cx + 38, cy + 6), 26, Color(1, 1, 1, 0.85))
        circ(Vector2(cx - 38, cy + 8), 24, Color(1, 1, 1, 0.85))
    # meadow
    rr(Rect2(0, H - 150, W, 150), Color(0.42, 0.74, 0.40), 0)
    rr(Rect2(0, H - 150, W, 12), Color(0.52, 0.82, 0.46), 0)
    for i in range(30):
        var gx: float = fmod(float(i) * 149.0, W)
        var gy: float = H - 26.0 - fmod(float(i) * 61.0, 100.0)
        draw_line(Vector2(gx, gy), Vector2(gx - 5, gy - 18), Color(0.30, 0.62, 0.32), 4.0)
        draw_line(Vector2(gx + 6, gy), Vector2(gx + 11, gy - 22), Color(0.34, 0.68, 0.36), 4.0)
    # hive hanging from a branch
    var hive: Vector2 = _hive_pos()
    draw_line(Vector2(0, top_pad + 30), Vector2(230, top_pad + 58),
        Color(0.42, 0.28, 0.16), 20.0)
    for i in range(5):
        circ(Vector2(30.0 + float(i) * 48.0, top_pad + 34.0 + float(i) * 5.0), 26,
            Color(0.36, 0.70, 0.36))
    draw_line(Vector2(hive.x, top_pad + 52), Vector2(hive.x, hive.y - 78),
        Color(0.42, 0.28, 0.16), 8.0)
    var hive_pulse: float = 0.45 + sin(time * 4.0) * 0.20
    if carrying:
        ring(hive, 92.0, Color(0.99, 0.85, 0.35, hive_pulse + 0.25), 6.0)
    circ(hive + Vector2(0, -52), 44, Color(0.92, 0.68, 0.28))
    circ(hive + Vector2(0, -14), 62, Color(0.96, 0.74, 0.30))
    circ(hive + Vector2(0, 28), 54, Color(0.92, 0.68, 0.28))
    circ(hive + Vector2(0, 62), 36, Color(0.88, 0.62, 0.26))
    for i in range(4):
        var hy: float = hive.y - 52.0 + float(i) * 38.0
        draw_line(Vector2(hive.x - 52, hy), Vector2(hive.x + 52, hy),
            Color(0.72, 0.48, 0.18), 6.0)
    circ(hive + Vector2(0, 34), 21, Color(0.30, 0.19, 0.08))
    circ(hive + Vector2(0, 34), 13, Color(0.16, 0.10, 0.04))
    txt("HIVE", hive.x, hive.y + 118, 30, Color(0.24, 0.42, 0.20), 140)
    # flowers
    for i in range(flowers.size()):
        var fl: Dictionary = flowers[i]
        if float(fl["respawn_t"]) > 0.0:
            continue
        var fpos: Vector2 = fl["pos"]
        var col: Color = FLOWER_COLS[int(fl["col_i"])]
        if not carrying:
            var pulse: float = 0.35 + sin(time * 4.5 + float(i) * 1.3) * 0.18
            ring(fpos + Vector2(0, -30), 52.0, Color(0.99, 0.88, 0.45, pulse), 4.0)
        _draw_flower(fpos, col, time * 1.6 + float(i) * 1.7)
    # target marker
    if state == "play" and bee.distance_to(target) > 26.0:
        ring(target, 20.0 + sin(time * 6.0) * 4.0, Color(1, 1, 1, 0.85), 4.0)
        circ(target, 5.0, Color(1, 1, 1, 0.9))
    for i in range(wasps.size()):
        var wp: Dictionary = wasps[i]
        var wpos: Vector2 = wp["pos"]
        _draw_wasp(wpos, float(wp["phase"]))
    _draw_bee(bee)
    # hearts + timer bar
    for i in range(MAX_HEARTS):
        var hp: Vector2 = Vector2(56.0 + float(i) * 52.0, H - 52.0)
        var hcol: Color = Color(0.94, 0.36, 0.42) if i < hearts else Color(0, 0, 0, 0.30)
        circ(hp + Vector2(-10, -6), 13, hcol)
        circ(hp + Vector2(10, -6), 13, hcol)
        var tri: PackedVector2Array = PackedVector2Array([
            hp + Vector2(-21, -2), hp + Vector2(21, -2), hp + Vector2(0, 24)])
        draw_colored_polygon(tri, hcol)
    var tfrac: float = clampf(time_left / TIME_LIMIT, 0.0, 1.0)
    rr(Rect2(W - 330, H - 72, 280, 26), Color(0, 0, 0, 0.40), 11)
    rr(Rect2(W - 330, H - 72, 280.0 * tfrac, 26),
        Color(0.50, 0.92, 0.60) if time_left > 25.0 else Color(0.95, 0.50, 0.40), 11)
    txt("%ds" % int(ceil(time_left)), W - 190, H - 52, 24, Color.WHITE, 160)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(W * 0.5 - 400, top_pad + 8, 800, 50)
    rr(pill, Color(0.14, 0.34, 0.18, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Flower first, then home to the hive. Dodge the wasps!"
    txt(line, W * 0.5, top_pad + 41, 26, Color.WHITE, 780)

extends "res://scripts/game_base.gd"
## Left Right Reflex — portrait 720x1280. A bold arrow flashes up at a
## random spot on the dojo floor, often on the "wrong" side of the screen
## to trip your instincts. Swipe the way it points (or tap that half of
## the screen) before its timer ring drains. 25 correct to win, 3 hearts,
## and the ring drains faster with every success.

const WIN_CORRECT: int = 25
const START_HEARTS: int = 3

var correct: int = 0
var hearts: int = START_HEARTS
var streak: int = 0
var best_streak: int = 0
var arrow_dir: int = 1          # -1 left, +1 right
var arrow_pos: Vector2 = Vector2(360, 640)
var arrow_t: float = 0.0
var arrow_limit: float = 2.4
var state: String = "play"      # play | feedback | over
var state_t: float = 0.0
var last_good: bool = true
var last_dir: int = 1
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var flash_col: Color = Color(0, 0, 0, 0)
var flash_t: float = 0.0
var press_start: Vector2 = Vector2.ZERO
var press_active: bool = false
var swiped: bool = false
var trail: Array = []           # recent drag points for the swipe ribbon

func meta() -> Dictionary:
    return {"title": "Left Right Reflex",
        "tagline": "Trust the arrow, not its address!",
        "howto": ["An arrow flashes up somewhere on the floor.",
            "Swipe in the direction it points - fast!",
            "Tapping the left or right half also works.",
            "25 correct to win. Wrong way or too slow: heart lost!"],
        "bg": Color(0.10, 0.10, 0.28), "accent": Color(0.99, 0.80, 0.30),
        "accent2": Color(0.40, 0.92, 0.85)}

func start_game() -> void:
    correct = 0
    hearts = START_HEARTS
    streak = 0
    best_streak = 0
    state = "play"
    particles = []
    trail = []
    flash_t = 0.0
    press_active = false
    swiped = false
    msg = "Swipe the way the arrow points!"
    msg_t = 2.6
    _new_arrow()
    _update_hud()

func _limit_for(n: int) -> float:
    return lerpf(2.45, 1.12, clampf(float(n) / float(WIN_CORRECT), 0.0, 1.0))

func _new_arrow() -> void:
    arrow_dir = 1 if rng.randf() < 0.5 else -1
    # Position deliberately conflicts with direction about half the time:
    # a left arrow on the right side is the whole game.
    var conflict: bool = rng.randf() < 0.55
    var side: int = arrow_dir
    if conflict:
        side = -arrow_dir
    var cx: float = W * 0.28 if side < 0 else W * 0.72
    arrow_pos = Vector2(cx + rng.randf_range(-86.0, 86.0),
        rng.randf_range(top_pad + 480.0, H - 450.0))
    arrow_t = 0.0
    arrow_limit = _limit_for(correct)
    state = "play"
    trail = []

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("CORRECT %d/%d   STREAK %d" % [correct, WIN_CORRECT, streak])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p,
            "vel": Vector2(rng.randf_range(-280, 280), rng.randf_range(-380, -40)),
            "t": 0.0, "col": col})

func answer(dir: int) -> bool:
    if state != "play":
        return false
    last_dir = dir
    if dir == arrow_dir:
        correct += 1
        streak += 1
        best_streak = maxi(best_streak, streak)
        last_good = true
        var speed_bonus: int = int(round(40.0 * clampf(
            1.0 - arrow_t / arrow_limit, 0.0, 1.0)))
        var pts: int = 50 + speed_bonus + mini(streak - 1, 10) * 5
        _add(pts)
        _sfx("good", 0.95 + float(mini(streak, 12)) * 0.035)
        _burst(arrow_pos, Color(0.45, 0.95, 0.65), 20)
        flash_col = Color(0.30, 0.90, 0.50, 0.20)
        flash_t = 0.28
        msg = "Yes! +%d   Streak %d" % [pts, streak]
        msg_t = 1.4
        if correct >= WIN_CORRECT:
            state = "over"
            _add(hearts * 100)
            _burst(Vector2(W * 0.5, H * 0.42), Color(0.99, 0.85, 0.40), 44)
            _update_hud()
            if ctx != null:
                ctx.end_game(true, "REFLEX MASTER - 25 CORRECT!")
            return true
        state = "feedback"
        state_t = 0.30
        _update_hud()
        return true
    _wrong("Wrong way! It pointed %s." % ("RIGHT" if arrow_dir > 0 else "LEFT"))
    return false

func _wrong(reason: String) -> void:
    hearts -= 1
    streak = 0
    last_good = false
    _sfx("hurt", 0.9)
    _burst(arrow_pos, Color(0.97, 0.45, 0.42), 20)
    flash_col = Color(0.95, 0.32, 0.30, 0.24)
    flash_t = 0.34
    if hearts <= 0:
        state = "over"
        msg = reason
        msg_t = 3.0
        _update_hud()
        if ctx != null:
            ctx.end_game(false, "REFLEXES SPENT - %d CORRECT" % correct)
        return
    msg = reason + "  %d heart%s left." % [hearts, "" if hearts == 1 else "s"]
    msg_t = 2.0
    state = "feedback"
    state_t = 0.55
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    delta = minf(delta, 0.05)
    if msg_t > 0.0:
        msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
    if state == "play":
        arrow_t += delta
        if arrow_t >= arrow_limit:
            last_dir = 0
            _wrong("Too slow! The arrow faded away.")
    elif state == "feedback":
        state_t -= delta
        if state_t <= 0.0:
            _new_arrow()
            _update_hud()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 620.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.95:
            kept.append(d)
    particles = kept
    var kept_t: Array = []
    for tp in trail:
        var td: Dictionary = tp
        td["t"] = float(td["t"]) + delta
        if float(td["t"]) < 0.30:
            kept_t.append(td)
    trail = kept_t

func handle_input(event: InputEvent) -> void:
    if state != "play":
        if is_release(event):
            press_active = false
        return
    if is_press(event):
        press_start = press_pos(event)
        press_active = true
        swiped = false
        trail = [{"pos": press_start, "t": 0.0}]
    elif event is InputEventScreenDrag:
        if not press_active:
            return
        var p: Vector2 = press_pos(event)
        trail.append({"pos": p, "t": 0.0})
        var dx: float = p.x - press_start.x
        var dy: float = p.y - press_start.y
        if not swiped and absf(dx) > 64.0 and absf(dx) > absf(dy) * 0.8:
            swiped = true
            answer(1 if dx > 0.0 else -1)
    elif is_release(event):
        if press_active and not swiped:
            var p2: Vector2 = press_pos(event)
            if p2.distance_to(press_start) < 46.0:
                answer(-1 if p2.x < W * 0.5 else 1)
        press_active = false

func smoke_exercise() -> Dictionary:
    state = "play"
    arrow_dir = 1
    arrow_pos = Vector2(W * 0.30, H * 0.5)
    arrow_t = 0.1
    arrow_limit = _limit_for(correct)
    var before: int = correct
    var ok_answer: bool = answer(1)
    return {"ok": ok_answer and correct == before + 1, "correct": correct,
        "streak": streak}

func _draw_heart(c: Vector2, s: float, col: Color) -> void:
    circ(c + Vector2(-s * 0.34, -s * 0.18), s * 0.38, col)
    circ(c + Vector2(s * 0.34, -s * 0.18), s * 0.38, col)
    var pts: PackedVector2Array = PackedVector2Array([
        c + Vector2(-s * 0.68, -s * 0.05), c + Vector2(s * 0.68, -s * 0.05),
        c + Vector2(0, s * 0.85)])
    draw_colored_polygon(pts, col)

func _draw_arrow(c: Vector2, dir: int, s: float, col: Color) -> void:
    var d: float = float(dir)
    var pts: PackedVector2Array = PackedVector2Array([
        c + Vector2(-d * s * 0.95, -s * 0.34),
        c + Vector2(d * s * 0.18, -s * 0.34),
        c + Vector2(d * s * 0.18, -s * 0.78),
        c + Vector2(d * s * 1.05, 0),
        c + Vector2(d * s * 0.18, s * 0.78),
        c + Vector2(d * s * 0.18, s * 0.34),
        c + Vector2(-d * s * 0.95, s * 0.34)])
    draw_colored_polygon(pts, col)
    var edge: PackedVector2Array = PackedVector2Array(pts)
    edge.append(pts[0])
    draw_polyline(edge, col.darkened(0.35), 5.0, true)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.09, 0.10, 0.30), Color(0.16, 0.13, 0.40))
    # dojo backdrop: shoji panels and hanging lanterns
    for i in range(4):
        var px: float = 36.0 + float(i) * 172.0
        rr(Rect2(px, top_pad + 96, 148, 250), Color(0.92, 0.88, 0.76, 0.16), 10)
        rr_outline(Rect2(px, top_pad + 96, 148, 250), Color(0.55, 0.42, 0.30, 0.8), 10, 4)
        draw_line(Vector2(px + 74, top_pad + 96), Vector2(px + 74, top_pad + 346),
            Color(0.55, 0.42, 0.30, 0.6), 3.0)
        draw_line(Vector2(px, top_pad + 221), Vector2(px + 148, top_pad + 221),
            Color(0.55, 0.42, 0.30, 0.6), 3.0)
    for i2 in range(3):
        var lx: float = 120.0 + float(i2) * 240.0
        var sway: float = sin(time * 1.4 + float(i2) * 1.7) * 8.0
        draw_line(Vector2(lx, top_pad + 8), Vector2(lx + sway, top_pad + 58),
            Color(0, 0, 0, 0.5), 3.0)
        circ(Vector2(lx + sway, top_pad + 84), 30, Color(0.98, 0.55, 0.36, 0.95))
        circ(Vector2(lx + sway, top_pad + 84), 44, Color(0.99, 0.62, 0.36, 0.20))
        ring(Vector2(lx + sway, top_pad + 84), 30, Color(0.80, 0.36, 0.24), 3.0)
    # tatami floor with left / right zones
    var floor_y: float = H - 330.0
    rr(Rect2(0, floor_y, W, 330), Color(0.24, 0.34, 0.30), 0)
    rr(Rect2(0, floor_y, W * 0.5, 330), Color(0.30, 0.55, 0.85, 0.20), 0)
    rr(Rect2(W * 0.5, floor_y, W * 0.5, 330), Color(0.95, 0.55, 0.35, 0.20), 0)
    draw_line(Vector2(W * 0.5, floor_y), Vector2(W * 0.5, H),
        Color(1, 1, 1, 0.55), 5.0)
    for i3 in range(5):
        var fy: float = floor_y + 34.0 + float(i3) * 66.0
        draw_line(Vector2(0, fy), Vector2(W, fy), Color(0, 0, 0, 0.20), 3.0)
    _draw_arrow(Vector2(W * 0.25, H - 218.0), -1, 74.0, Color(0.55, 0.80, 1.0, 0.85))
    _draw_arrow(Vector2(W * 0.75, H - 218.0), 1, 74.0, Color(1.0, 0.72, 0.48, 0.85))
    txt("LEFT", W * 0.25, H - 112.0, 36, Color(0.75, 0.90, 1.0), 300)
    txt("RIGHT", W * 0.75, H - 112.0, 36, Color(1.0, 0.85, 0.68), 300)
    txt("swipe or tap this half", W * 0.5, H - 72.0, 24,
        Color(1, 1, 1, 0.65), 460)
    # hearts, progress pips, streak
    for h in range(START_HEARTS):
        var hc: Color = Color(0.97, 0.36, 0.42) if h < hearts else Color(0.32, 0.30, 0.44, 0.8)
        _draw_heart(Vector2(52.0 + float(h) * 54.0, top_pad + 42.0), 32.0, hc)
    if streak >= 3:
        txt("STREAK %d" % streak, W - 104.0, top_pad + 54.0, 34,
            Color(1.0, 0.88, 0.45), 200)
        star(Vector2(W - 196.0, top_pad + 42.0), 20.0 + sin(time * 8.0) * 3.0,
            Color(0.99, 0.66, 0.30), time * 1.2)
    for i4 in range(WIN_CORRECT):
        var row: int = i4 / 13
        var col_i: int = i4 % 13
        var pip: Vector2 = Vector2(W * 0.5 - 264.0 + float(col_i) * 44.0,
            top_pad + 150.0 + float(row) * 40.0)
        var pc: Color = Color(1, 1, 1, 0.22)
        if i4 < correct:
            pc = Color(0.45, 0.95, 0.65)
        elif i4 == correct and state != "over":
            pc = Color(0.99, 0.85, 0.45)
        circ(pip, 15, pc)
    txt("%d / %d CORRECT" % [correct, WIN_CORRECT], W * 0.5, top_pad + 262.0,
        28, Color(1, 1, 1, 0.85), 400)
    # speed lines behind the arrow
    if state == "play":
        for i5 in range(6):
            var sy: float = arrow_pos.y - 110.0 + float(i5) * 44.0
            var off: float = fposmod(time * 340.0 + float(i5) * 97.0, 300.0)
            var sx: float = arrow_pos.x - float(arrow_dir) * (90.0 + off)
            draw_line(Vector2(sx, sy),
                Vector2(sx - float(arrow_dir) * 64.0, sy),
                Color(1, 1, 1, 0.16), 5.0)
    # the arrow itself, with draining timer ring
    var pulse: float = 1.0 + sin(time * 9.0) * 0.045
    var arrow_col: Color = Color(0.40, 0.92, 0.85) if arrow_dir < 0 else Color(0.99, 0.72, 0.32)
    if state == "feedback":
        arrow_col = Color(0.45, 0.95, 0.65) if last_good else Color(0.97, 0.45, 0.42)
    circ(arrow_pos + Vector2(0, 14), 118.0 * pulse, Color(0, 0, 0, 0.35))
    circ(arrow_pos, 118.0 * pulse, Color(0.97, 0.95, 0.90))
    ring(arrow_pos, 118.0 * pulse, arrow_col.darkened(0.15), 7.0)
    if state == "play":
        var frac_left: float = clampf(1.0 - arrow_t / arrow_limit, 0.0, 1.0)
        var ring_col: Color = Color(0.45, 0.95, 0.65) if frac_left > 0.35 else Color(0.97, 0.45, 0.40)
        draw_arc(arrow_pos, 138.0, -PI * 0.5, -PI * 0.5 + TAU * frac_left,
            56, ring_col, 11.0, true)
    _draw_arrow(arrow_pos, arrow_dir, 92.0 * pulse, arrow_col)
    if state == "feedback":
        if last_good:
            draw_line(arrow_pos + Vector2(-34, 4), arrow_pos + Vector2(-8, 34),
                Color(0.16, 0.62, 0.34), 13.0)
            draw_line(arrow_pos + Vector2(-8, 34), arrow_pos + Vector2(42, -36),
                Color(0.16, 0.62, 0.34), 13.0)
        else:
            draw_line(arrow_pos + Vector2(-32, -32), arrow_pos + Vector2(32, 32),
                Color(0.85, 0.24, 0.22), 13.0)
            draw_line(arrow_pos + Vector2(32, -32), arrow_pos + Vector2(-32, 32),
                Color(0.85, 0.24, 0.22), 13.0)
    # swipe ribbon
    if trail.size() > 1:
        var pts: PackedVector2Array = PackedVector2Array()
        for tp in trail:
            var td: Dictionary = tp
            var tpos: Vector2 = td["pos"]
            pts.append(tpos)
        draw_polyline(pts, Color(1.0, 0.92, 0.60, 0.85), 9.0, true)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    if flash_t > 0.0:
        draw_rect(Rect2(0, 0, W, H),
            Color(flash_col.r, flash_col.g, flash_col.b,
                flash_col.a * clampf(flash_t / 0.30, 0.0, 1.0)))
    var pill: Rect2 = Rect2(56, top_pad + 276.0, W - 112, 52)
    rr(pill, Color(0.07, 0.08, 0.26, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Position lies. The arrow never does."
    txt(line, W * 0.5, top_pad + 310.0, 26, Color.WHITE, W - 150.0)

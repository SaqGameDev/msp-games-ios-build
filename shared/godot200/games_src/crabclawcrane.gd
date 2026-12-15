extends "res://scripts/game_base.gd"
## Crab Claw Crane - portrait claw machine.
## Slide the claw left and right (drag, or hold the pads), line
## it up over a prize, then tap DROP. The claw grabs the nearest
## prize inside its grab radius - golden crabs are worth the
## most but need a tighter line-up. It carries the prize to the
## chute and drops it in the basket. Ten drops to reach the
## target score; prizes shuffle and refill after every drop.

const DROPS_TOTAL: int = 10
const TARGET_SCORE: int = 350
const CLAW_MIN_X: float = 110.0
const CLAW_MAX_X: float = 632.0
const CLAW_HOME_Y: float = 356.0
const CLAW_BOTTOM_Y: float = 836.0
const CHUTE_X: float = 118.0
const PILE_Y0: float = 792.0
const PILE_Y1: float = 922.0

var drops_left: int = DROPS_TOTAL
var total_score: int = 0
var caught: int = 0
var claw_x: float = 400.0
var claw_y: float = CLAW_HOME_Y
var hold_dir: int = 0
var state: String = "aim"
var state_t: float = 0.0
var prizes: Array = []
var held: Dictionary = {}
var falling: Dictionary = {}
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var flash_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Crab Claw Crane", "tagline": "Line up the claw. Snatch a crab!", "howto": ["Drag or hold the pads to slide the claw.", "Tap DROP when it hovers over a prize.", "Golden crabs pay 150 but need a tight line-up.", "10 drops - score 350 to win the booth!"], "bg": Color(0.16, 0.08, 0.30), "accent": Color(0.98, 0.55, 0.42), "accent2": Color(0.99, 0.82, 0.40)}

func prize_value(kind: int) -> int:
    if kind == 4:
        return 150
    if kind == 3:
        return 60
    if kind == 0:
        return 50
    if kind == 2:
        return 40
    return 30

func grab_radius(kind: int) -> float:
    if kind == 4:
        return 46.0
    return 78.0

func grab_success(dist: float, kind: int) -> bool:
    return dist <= grab_radius(kind)

func clamp_claw_x(x: float) -> float:
    return clampf(x, CLAW_MIN_X, CLAW_MAX_X)

func drops_used() -> int:
    return DROPS_TOTAL - drops_left

func start_game() -> void:
    drops_left = DROPS_TOTAL
    total_score = 0
    caught = 0
    claw_x = 400.0
    claw_y = CLAW_HOME_Y
    hold_dir = 0
    state = "aim"
    state_t = 0.0
    held = {}
    falling = {}
    particles = []
    flash_t = 0.0
    prizes = []
    for i in range(14):
        prizes.append(_make_prize(i == 3))
    msg = "Slide the claw over a prize, then tap DROP!"
    msg_t = 3.4
    _update_hud()

func _make_prize(force_golden: bool) -> Dictionary:
    var kind: int = rng.randi_range(0, 3)
    if force_golden or rng.randf() < 0.10:
        kind = 4
    var px: float = rng.randf_range(196.0, 624.0)
    var py: float = rng.randf_range(PILE_Y0, PILE_Y1)
    return {"pos": Vector2(px, py), "kind": kind, "phase": rng.randf_range(0.0, TAU), "scale": rng.randf_range(0.9, 1.12)}

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("DROPS %d   SCORE %d/%d   CAUGHT %d" % [drops_left, total_score, TARGET_SCORE, caught])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-210.0, 210.0), rng.randf_range(-320.0, -40.0)), "t": 0.0, "col": col})

func _left_pad() -> Rect2:
    return Rect2(36.0, H - 252.0, 150.0, 88.0)

func _right_pad() -> Rect2:
    return Rect2(W - 186.0, H - 252.0, 150.0, 88.0)

func _drop_rect() -> Rect2:
    return Rect2(W * 0.5 - 118.0, H - 262.0, 236.0, 98.0)

func _begin_drop() -> void:
    if state != "aim" or drops_left <= 0:
        return
    drops_left -= 1
    hold_dir = 0
    state = "descend"
    _sfx("tap", 0.8)
    msg = "Claw dropping..."
    msg_t = 1.4
    _update_hud()

func _resolve_grab() -> void:
    var best_i: int = -1
    var best_dist: float = 99999.0
    for i in range(prizes.size()):
        var prize: Dictionary = prizes[i]
        var ppos: Vector2 = prize["pos"]
        var dist: float = absf(ppos.x - claw_x)
        if grab_success(dist, int(prize["kind"])) and dist < best_dist:
            best_dist = dist
            best_i = i
    if best_i >= 0:
        held = prizes[best_i]
        prizes.remove_at(best_i)
        state = "lift"
        _sfx("power", 1.1)
        msg = "Got one! Hold on tight..."
        msg_t = 1.8
    else:
        state = "lift_empty"
        _sfx("bad", 0.9)
        msg = "Missed! Line up closer to a prize."
        msg_t = 2.2

func _bank_prize() -> void:
    var kind: int = int(held["kind"])
    var value: int = prize_value(kind)
    total_score += value
    caught += 1
    if ctx != null:
        ctx.add_score(value)
    _sfx("coin", 1.05)
    if kind == 4:
        _sfx("win", 1.2)
    _burst(Vector2(CHUTE_X, 918.0), Color(0.99, 0.84, 0.42), 26)
    msg = "In the basket! +%d points. %d/%d" % [value, total_score, TARGET_SCORE]
    msg_t = 2.6
    held = {}
    _update_hud()

func _finish_turn() -> void:
    for i in range(prizes.size()):
        var prize: Dictionary = prizes[i]
        var ppos: Vector2 = prize["pos"]
        ppos.x = clampf(ppos.x + rng.randf_range(-26.0, 26.0), 196.0, 624.0)
        ppos.y = clampf(ppos.y + rng.randf_range(-14.0, 14.0), PILE_Y0, PILE_Y1)
        prize["pos"] = ppos
        prizes[i] = prize
    while prizes.size() < 14:
        prizes.append(_make_prize(false))
    if drops_left <= 0:
        state = "over"
        _update_hud()
        if ctx != null:
            if total_score >= TARGET_SCORE:
                ctx.add_score(150)
                ctx.end_game(true, "CLAW MASTER! %d POINTS +150 BONUS" % total_score)
            else:
                ctx.end_game(false, "%d POINTS - NEEDED %d" % [total_score, TARGET_SCORE])
        return
    state = "aim"
    claw_y = CLAW_HOME_Y
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
    if state == "aim":
        if hold_dir != 0:
            claw_x = clamp_claw_x(claw_x + float(hold_dir) * 340.0 * delta)
    elif state == "descend":
        claw_y += 430.0 * delta
        if claw_y >= CLAW_BOTTOM_Y:
            claw_y = CLAW_BOTTOM_Y
            state = "grab"
            state_t = 0.45
            _sfx("hit", 0.9)
    elif state == "grab":
        state_t -= delta
        if state_t <= 0.0:
            _resolve_grab()
    elif state == "lift" or state == "lift_empty":
        claw_y -= 380.0 * delta
        if claw_y <= CLAW_HOME_Y:
            claw_y = CLAW_HOME_Y
            if state == "lift":
                state = "to_chute"
            else:
                state = "return"
    elif state == "to_chute":
        claw_x -= 330.0 * delta
        if claw_x <= CHUTE_X:
            claw_x = CHUTE_X
            state = "release"
            state_t = 0.35
    elif state == "release":
        state_t -= delta
        if state_t <= 0.0 and not held.is_empty():
            falling = {"pos": Vector2(CHUTE_X, claw_y + 64.0), "kind": int(held["kind"]), "phase": 0.0, "scale": 1.0, "vel": 0.0}
            held = {}
            state = "falling"
            _sfx("pop", 0.9)
    elif state == "falling":
        var fpos: Vector2 = falling["pos"]
        var fvel: float = float(falling["vel"]) + 1500.0 * delta
        fpos.y += fvel * delta
        falling["pos"] = fpos
        falling["vel"] = fvel
        if fpos.y >= 918.0:
            held = falling
            falling = {}
            _bank_prize()
            state = "return"
    elif state == "return":
        claw_x += 360.0 * delta
        if claw_x >= 400.0:
            claw_x = 400.0
            _finish_turn()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 560.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.0:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "aim":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        if _drop_rect().has_point(p):
            flash_t = 0.18
            _begin_drop()
            return
        if _left_pad().has_point(p):
            hold_dir = -1
            _sfx("tap", 0.9)
            return
        if _right_pad().has_point(p):
            hold_dir = 1
            _sfx("tap", 1.0)
            return
        claw_x = clamp_claw_x(p.x)
    elif event is InputEventScreenDrag:
        var p2: Vector2 = press_pos(event)
        if hold_dir == 0 and not _drop_rect().has_point(p2):
            claw_x = clamp_claw_x(p2.x)
    elif is_release(event):
        hold_dir = 0

func smoke_exercise() -> Dictionary:
    var value_ok: bool = prize_value(0) == 50 and prize_value(1) == 30 and prize_value(2) == 40
    value_ok = value_ok and prize_value(3) == 60 and prize_value(4) == 150
    var grab_ok: bool = grab_success(78.0, 0) and not grab_success(79.0, 0)
    grab_ok = grab_ok and grab_success(46.0, 4) and not grab_success(47.0, 4)
    grab_ok = grab_ok and grab_success(0.0, 4) and not grab_success(200.0, 1)
    var radius_ok: bool = absf(grab_radius(4) - 46.0) < 0.0001 and absf(grab_radius(2) - 78.0) < 0.0001
    var clamp_ok: bool = absf(clamp_claw_x(0.0) - CLAW_MIN_X) < 0.0001
    clamp_ok = clamp_ok and absf(clamp_claw_x(9999.0) - CLAW_MAX_X) < 0.0001
    clamp_ok = clamp_ok and absf(clamp_claw_x(400.0) - 400.0) < 0.0001
    var ok: bool = value_ok and grab_ok and radius_ok and clamp_ok and DROPS_TOTAL == 10 and TARGET_SCORE == 350
    return {"ok": ok, "golden_value": prize_value(4), "golden_radius": grab_radius(4), "target": TARGET_SCORE}

func _draw_prize(prize: Dictionary, at: Vector2) -> void:
    var kind: int = int(prize["kind"])
    var s: float = float(prize["scale"])
    var bob: float = sin(time * 2.6 + float(prize["phase"])) * 3.0
    var p: Vector2 = at + Vector2(0.0, bob)
    circ(p + Vector2(0.0, 26.0 * s), 30.0 * s, Color(0, 0, 0, 0.20))
    if kind == 0 or kind == 4:
        var body: Color = Color(0.99, 0.80, 0.30) if kind == 4 else Color(0.94, 0.42, 0.36)
        var dark: Color = Color(0.82, 0.58, 0.16) if kind == 4 else Color(0.76, 0.28, 0.26)
        if kind == 4:
            circ(p, 46.0 * s, Color(0.99, 0.86, 0.42, 0.28 + sin(time * 5.0) * 0.10))
        for side in range(2):
            var sx: float = -1.0 if side == 0 else 1.0
            for leg in range(3):
                var ly: float = float(leg) * 11.0 * s
                draw_line(p + Vector2(sx * 26.0 * s, 8.0 * s + ly), p + Vector2(sx * 46.0 * s, 20.0 * s + ly), dark, 6.0 * s)
            circ(p + Vector2(sx * 44.0 * s, -16.0 * s), 17.0 * s, body)
            var notch: PackedVector2Array = PackedVector2Array([p + Vector2(sx * 44.0 * s, -16.0 * s), p + Vector2(sx * 62.0 * s, -30.0 * s), p + Vector2(sx * 58.0 * s, -6.0 * s)])
            draw_colored_polygon(notch, Color(0.30, 0.16, 0.34))
            draw_line(p + Vector2(sx * 24.0 * s, 0.0), p + Vector2(sx * 40.0 * s, -12.0 * s), dark, 8.0 * s)
        circ(p, 31.0 * s, body)
        circ(p + Vector2(0.0, 8.0 * s), 22.0 * s, Color(1, 1, 1, 0.22))
        draw_line(p + Vector2(-11.0 * s, -24.0 * s), p + Vector2(-13.0 * s, -40.0 * s), dark, 5.0 * s)
        draw_line(p + Vector2(11.0 * s, -24.0 * s), p + Vector2(13.0 * s, -40.0 * s), dark, 5.0 * s)
        circ(p + Vector2(-13.0 * s, -43.0 * s), 8.0 * s, Color.WHITE)
        circ(p + Vector2(13.0 * s, -43.0 * s), 8.0 * s, Color.WHITE)
        circ(p + Vector2(-13.0 * s, -43.0 * s), 4.0 * s, Color(0.16, 0.12, 0.20))
        circ(p + Vector2(13.0 * s, -43.0 * s), 4.0 * s, Color(0.16, 0.12, 0.20))
        draw_arc(p + Vector2(0.0, 4.0 * s), 12.0 * s, 0.25, PI - 0.25, 20, dark, 4.0 * s, true)
        if kind == 4:
            star(p + Vector2(0.0, -58.0 * s), 12.0 * s, Color(0.99, 0.90, 0.48), time * 2.0)
    elif kind == 1:
        var shell: PackedVector2Array = PackedVector2Array()
        for i in range(9):
            var ang: float = PI + float(i) * PI / 8.0
            shell.append(p + Vector2(cos(ang) * 36.0 * s, sin(ang) * 32.0 * s + 12.0 * s))
        shell.append(p + Vector2(0.0, 16.0 * s))
        draw_colored_polygon(shell, Color(0.98, 0.72, 0.80))
        for i in range(5):
            var ang2: float = PI + float(i + 1) * PI / 6.0
            draw_line(p + Vector2(0.0, 14.0 * s), p + Vector2(cos(ang2) * 34.0 * s, sin(ang2) * 30.0 * s + 12.0 * s), Color(0.86, 0.48, 0.60), 3.5 * s)
        circ(p + Vector2(0.0, 0.0), 11.0 * s, Color(0.99, 0.97, 0.94))
    elif kind == 2:
        star(p, 38.0 * s, Color(0.99, 0.72, 0.36), sin(time * 2.0 + float(prize["phase"])) * 0.15)
        circ(p + Vector2(-8.0 * s, -4.0 * s), 4.5 * s, Color(0.30, 0.18, 0.10))
        circ(p + Vector2(8.0 * s, -4.0 * s), 4.5 * s, Color(0.30, 0.18, 0.10))
        draw_arc(p + Vector2(0.0, 4.0 * s), 10.0 * s, 0.25, PI - 0.25, 18, Color(0.62, 0.36, 0.14), 4.0 * s, true)
    else:
        circ(p, 30.0 * s, Color(0.96, 0.94, 0.90))
        ring(p, 30.0 * s, Color(0.78, 0.76, 0.86), 4.0 * s)
        circ(p + Vector2(-10.0 * s, -11.0 * s), 9.0 * s, Color(1, 1, 1, 0.95))
        star(p + Vector2(18.0 * s, -20.0 * s), 9.0 * s, Color(0.85, 0.92, 1.0), time * 2.4)

func _draw_claw() -> void:
    var top_y: float = 286.0
    draw_line(Vector2(claw_x, top_y), Vector2(claw_x, claw_y - 26.0), Color(0.30, 0.30, 0.40), 6.0)
    rr(Rect2(claw_x - 52.0, top_y - 24.0, 104.0, 40.0), Color(0.42, 0.44, 0.58), 12)
    circ(Vector2(claw_x - 32.0, top_y - 4.0), 11.0, Color(0.24, 0.24, 0.34))
    circ(Vector2(claw_x + 32.0, top_y - 4.0), 11.0, Color(0.24, 0.24, 0.34))
    circ(Vector2(claw_x, claw_y - 18.0), 24.0, Color(0.72, 0.76, 0.86))
    ring(Vector2(claw_x, claw_y - 18.0), 24.0, Color(0.42, 0.46, 0.60), 5.0)
    circ(Vector2(claw_x, claw_y - 18.0), 9.0, Color(0.98, 0.55, 0.42))
    var open_amt: float = 1.0
    if state == "grab" or state == "lift" or state == "to_chute":
        open_amt = 0.45
    for i in range(3):
        var spread: float = float(i - 1) * 44.0 * open_amt
        var joint: Vector2 = Vector2(claw_x + spread, claw_y + 26.0)
        var tip: Vector2 = Vector2(claw_x + spread * 0.45, claw_y + 66.0)
        draw_line(Vector2(claw_x, claw_y - 6.0), joint, Color(0.62, 0.66, 0.78), 11.0)
        draw_line(joint, tip, Color(0.78, 0.82, 0.92), 9.0)
        circ(joint, 8.0, Color(0.42, 0.46, 0.60))
    if not held.is_empty() and state != "falling":
        _draw_prize(held, Vector2(claw_x, claw_y + 82.0))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.34, 0.16, 0.48), Color(0.14, 0.07, 0.28))
    for i in range(10):
        var stripe_col: Color = Color(0.94, 0.40, 0.38) if i % 2 == 0 else Color(0.98, 0.94, 0.88)
        rr(Rect2(float(i) * 72.0, top_pad + 58.0, 72.0, 54.0), stripe_col, 0)
    txt("CRAB CLAW CRANE", W * 0.5, top_pad + 38.0, 42, Color.WHITE, W - 60.0)
    var cards: Array = [[Rect2(36.0, top_pad + 122.0, 200.0, 52.0), "DROPS %d" % drops_left], [Rect2(252.0, top_pad + 122.0, 216.0, 52.0), "SCORE %d/%d" % [total_score, TARGET_SCORE]], [Rect2(484.0, top_pad + 122.0, 200.0, 52.0), "CAUGHT %d" % caught]]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        rr(rect, Color(0.22, 0.12, 0.38, 0.97), 14)
        rr_outline(rect, Color(0.99, 0.82, 0.40, 0.65), 14, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 36.0, 27, Color.WHITE, rect.size.x - 14.0)
    var cabinet: Rect2 = Rect2(28.0, 258.0, W - 56.0, 714.0)
    rr(Rect2(cabinet.position.x, cabinet.position.y + 7.0, cabinet.size.x, cabinet.size.y), Color(0, 0, 0, 0.40), 26)
    rr(cabinet, Color(0.52, 0.82, 0.94), 26)
    rr(Rect2(cabinet.position.x, 258.0, cabinet.size.x, 330.0), Color(0.68, 0.90, 0.98), 26)
    rr(Rect2(cabinet.position.x, 742.0, cabinet.size.x, 230.0), Color(0.94, 0.80, 0.56), 26)
    for i in range(12):
        var gx: float = 70.0 + float((i * 149) % 580)
        var gy: float = 330.0 + float((i * 83) % 360)
        circ(Vector2(gx, gy + sin(time * 1.8 + float(i)) * 5.0), 5.0, Color(1, 1, 1, 0.45))
    for i in range(7):
        var weed_x: float = 210.0 + float(i) * 72.0
        var sway: float = sin(time * 2.0 + float(i) * 1.3) * 9.0
        draw_line(Vector2(weed_x, 962.0), Vector2(weed_x + sway, 884.0), Color(0.24, 0.72, 0.46), 8.0)
    rr(Rect2(44.0, 270.0, W - 88.0, 26.0), Color(0.42, 0.44, 0.58), 12)
    for entry2 in prizes:
        var prize: Dictionary = entry2
        var ppos: Vector2 = prize["pos"]
        _draw_prize(prize, ppos)
    if state == "aim":
        var guide_col: Color = Color(0.98, 0.55, 0.42, 0.55 + sin(time * 5.0) * 0.20)
        var gy2: float = CLAW_HOME_Y + 84.0
        while gy2 < PILE_Y0 - 30.0:
            draw_line(Vector2(claw_x, gy2), Vector2(claw_x, gy2 + 22.0), guide_col, 5.0)
            gy2 += 42.0
        ring(Vector2(claw_x, PILE_Y0 + 52.0), 62.0, guide_col, 4.0)
    var chute: Rect2 = Rect2(48.0, 852.0, 140.0, 104.0)
    rr(chute, Color(0.30, 0.18, 0.44, 0.92), 16)
    rr_outline(chute, Color(0.99, 0.82, 0.40), 16, 4)
    txt("PRIZES", chute.position.x + 70.0, 888.0, 24, Color(0.99, 0.88, 0.52), 128.0)
    for i in range(mini(caught, 10)):
        circ(Vector2(72.0 + float(i % 5) * 24.0, 916.0 + float(i / 5) * 24.0), 9.0, Color(0.98, 0.62, 0.46))
    if not falling.is_empty():
        var fpos: Vector2 = falling["pos"]
        _draw_prize(falling, fpos)
    _draw_claw()
    rr(Rect2(52.0, 282.0, 44.0, 640.0), Color(1, 1, 1, 0.14), 22)
    rr_outline(cabinet, Color(0.99, 0.82, 0.40), 26, 6)
    for i in range(DROPS_TOTAL):
        var pip: Vector2 = Vector2(W * 0.5 - 162.0 + float(i) * 36.0, H - 278.0)
        var pip_col: Color = Color(0.98, 0.62, 0.46) if i < drops_left else Color(1, 1, 1, 0.22)
        circ(pip, 11.0, pip_col)
    var pads: Array = [[_left_pad(), "< LEFT", hold_dir == -1], [_right_pad(), "RIGHT >", hold_dir == 1]]
    for entry3 in pads:
        var e3: Array = entry3
        var rect3: Rect2 = e3[0]
        var active: bool = bool(e3[2])
        var col3: Color = Color(0.30, 0.62, 0.78) if active else Color(0.24, 0.34, 0.58)
        if state != "aim":
            col3 = Color(0.30, 0.32, 0.44)
        rr(Rect2(rect3.position.x, rect3.position.y + 6.0, rect3.size.x, rect3.size.y), Color(0, 0, 0, 0.40), 20)
        rr(rect3, col3, 20)
        rr_outline(rect3, Color(0.70, 0.90, 1.0, 0.75), 20, 3)
        txt(str(e3[1]), rect3.position.x + rect3.size.x * 0.5, rect3.position.y + 56.0, 30, Color.WHITE, rect3.size.x - 14.0)
    var dr: Rect2 = _drop_rect()
    var dcol: Color = Color(0.90, 0.38, 0.34)
    if flash_t > 0.0:
        dcol = Color(0.98, 0.54, 0.46)
    if state != "aim":
        dcol = Color(0.48, 0.36, 0.40)
    rr(Rect2(dr.position.x, dr.position.y + 7.0, dr.size.x, dr.size.y), Color(0, 0, 0, 0.42), 24)
    rr(dr, dcol, 24)
    rr_outline(dr, Color(1.0, 0.85, 0.62, 0.9), 24, 4)
    txt("DROP!", dr.get_center().x, dr.get_center().y + 18.0, 46, Color.WHITE, dr.size.x - 18.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos2: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 1.0
        circ(ppos2, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(50.0, H - 118.0, W - 100.0, 54.0)
    rr(pill, Color(0.16, 0.09, 0.32, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.62, 0.46, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Golden crab = 150, but line up within a whisker!"
    txt(line, W * 0.5, H - 82.0, 25, Color.WHITE, W - 132.0)

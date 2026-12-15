extends "res://scripts/game_base.gd"
## Stopwatch Target Trial — portrait 720x1280. A target time is posted,
## you tap START, and the digits vanish after one second. Stop the
## watch on the target by feel and the sweeping needle alone. Eight
## trials, 100 points each, 480 to take the trophy.

const ROUNDS: int = 8
const WIN_POINTS: int = 480

var round_i: int = 0
var target: float = 3.47
var elapsed: float = 0.0
var total_points: int = 0
var last_points: int = 0
var last_diff_ms: int = 0
var exact_hits: int = 0
var state: String = "ready"
var state_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var press_flash: bool = false
var flash_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Stopwatch Target Trial",
        "tagline": "Stop it dead on the target!",
        "howto": ["A target time is posted for each trial.",
            "Tap START - the digits hide after one second.",
            "Tap STOP when you feel the target arrive.",
            "Eight trials. Score 480 of 800 to win!"],
        "bg": Color(0.08, 0.14, 0.24), "accent": Color(0.99, 0.80, 0.35),
        "accent2": Color(0.40, 0.90, 0.85)}

func start_game() -> void:
    round_i = 0
    total_points = 0
    last_points = 0
    exact_hits = 0
    particles = []
    press_flash = false
    _new_trial()
    msg = "Trial 1. Memorise the target, then START."
    msg_t = 3.0
    _update_hud()

func _new_trial() -> void:
    var lo: float = 2.0 + float(round_i) * 0.35
    var hi: float = 4.2 + float(round_i) * 0.45
    target = floor(rng.randf_range(lo, hi) * 100.0) / 100.0
    elapsed = 0.0
    state = "ready"
    _update_hud()

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("TRIAL %d/%d   POINTS %d/%d" % [mini(round_i + 1, ROUNDS),
        ROUNDS, total_points, WIN_POINTS])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-260, 260),
            rng.randf_range(-380, -40)), "t": 0.0, "col": col})

func _dial_center() -> Vector2:
    return Vector2(W * 0.5, top_pad + 470.0)

func _btn_rect() -> Rect2:
    return Rect2(W * 0.5 - 210.0, H - 300.0, 420.0, 112.0)

func start_timer() -> bool:
    if state != "ready":
        return false
    elapsed = 0.0
    state = "running"
    _sfx("power", 1.1)
    msg = "Running... digits hide at one second!"
    msg_t = 1.6
    return true

func stop_timer() -> int:
    if state != "running":
        return -1
    var diff: float = absf(elapsed - target)
    last_diff_ms = int(round(diff * 1000.0))
    last_points = clampi(int(round(100.0 - diff * 90.0)), 0, 100)
    if last_diff_ms <= 10:
        last_points = 100
        exact_hits += 1
    total_points += last_points
    _add(last_points)
    state = "reveal"
    state_t = 2.4
    var early: String = "early" if elapsed < target else "late"
    if last_points >= 95:
        _sfx("coin", 1.2)
        _burst(_dial_center(), Color(0.99, 0.85, 0.40), 32)
        msg = "Dead on! %dms %s. +%d" % [last_diff_ms, early, last_points]
    elif last_points >= 70:
        _sfx("good")
        _burst(_dial_center(), Color(0.45, 0.95, 0.80), 20)
        msg = "Sharp! %dms %s. +%d" % [last_diff_ms, early, last_points]
    elif last_points >= 40:
        _sfx("pop", 0.95)
        msg = "%dms %s. +%d points" % [last_diff_ms, early, last_points]
    else:
        _sfx("bad", 0.9)
        msg = "Way %s - %dms off. +%d" % [early, last_diff_ms, last_points]
    msg_t = 2.6
    _update_hud()
    return last_points

func tap_at(p: Vector2) -> bool:
    if not _btn_rect().has_point(p):
        return false
    press_flash = true
    flash_t = 0.18
    if state == "ready":
        return start_timer()
    if state == "running":
        stop_timer()
        return true
    _sfx("ui", 0.7)
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
        if flash_t <= 0.0:
            press_flash = false
    if state == "running":
        var before: int = int(elapsed)
        elapsed += delta
        if int(elapsed) != before and elapsed < target:
            _sfx("tap", 1.3)
        if elapsed >= target + 3.0:
            elapsed = target + 3.0
            stop_timer()
            msg = "The watch stopped itself, 3s late!"
            msg_t = 2.6
    elif state == "reveal":
        state_t -= delta
        if state_t <= 0.0:
            round_i += 1
            if round_i >= ROUNDS:
                state = "over"
                _update_hud()
                if ctx != null:
                    if total_points >= WIN_POINTS:
                        ctx.end_game(true, "CHRONOMETER CHAMPION - %d!" % total_points)
                    else:
                        ctx.end_game(false, "%d POINTS - NEEDED %d" % [total_points,
                            WIN_POINTS])
            else:
                _new_trial()
                msg = "Trial %d of %d. Longer target this time." % [round_i + 1,
                    ROUNDS]
                msg_t = 2.4
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 620.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.05:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    state = "running"
    elapsed = target
    var before: int = total_points
    var pts: int = stop_timer()
    return {"ok": pts == 100 and total_points == before + 100,
        "points": pts, "target": target}

func _fmt(t: float) -> String:
    var whole: int = int(t)
    var hund: int = int(round((t - float(whole)) * 100.0))
    if hund >= 100:
        whole += 1
        hund = 0
    return "%d.%02d" % [whole, hund]

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.07, 0.13, 0.26), Color(0.13, 0.24, 0.40))
    # timing-lab backdrop: pegboard dots and shelves
    for gx in range(9):
        for gy in range(5):
            circ(Vector2(50.0 + float(gx) * 78.0, top_pad + 40.0 + float(gy) * 64.0),
                4.0, Color(1, 1, 1, 0.10))
    rr(Rect2(0, H - 470.0, W, 470.0), Color(0.16, 0.20, 0.30), 0)
    rr(Rect2(0, H - 470.0, W, 18.0), Color(0.30, 0.38, 0.52), 0)
    # round pips
    for i in range(ROUNDS):
        var pip: Vector2 = Vector2(W * 0.5 - 154.0 + float(i) * 44.0,
            top_pad + 44.0)
        var pc: Color = Color(1, 1, 1, 0.22)
        if i < round_i or state == "over":
            pc = Color(0.45, 0.95, 0.80)
        elif i == round_i:
            pc = Color(0.99, 0.85, 0.45)
        circ(pip, 15.0, pc)
        txt(str(i + 1), pip.x, pip.y + 8.0, 24, Color(0.08, 0.14, 0.24), 32.0)
    # target card
    var card: Rect2 = Rect2(W * 0.5 - 230.0, top_pad + 78.0, 460.0, 118.0)
    rr(Rect2(card.position.x, card.position.y + 7.0, card.size.x,
        card.size.y), Color(0, 0, 0, 0.35), 20)
    rr(card, Color(0.10, 0.18, 0.34, 0.97), 20)
    rr_outline(card, Color(0.99, 0.80, 0.35), 20, 4)
    txt("TARGET TIME", W * 0.5, card.position.y + 40.0, 27,
        Color(1, 1, 1, 0.80), 400.0)
    txt(_fmt(target) + "s", W * 0.5, card.position.y + 102.0, 62,
        Color(0.99, 0.88, 0.50), 420.0)
    # the stopwatch
    var c: Vector2 = _dial_center()
    var r: float = 238.0
    rr(Rect2(c.x - 34.0, c.y - r - 58.0, 68.0, 62.0), Color(0.75, 0.78, 0.84), 12)
    rr(Rect2(c.x - 52.0, c.y - r - 78.0, 104.0, 34.0),
        Color(0.99, 0.80, 0.35) if state == "running" else Color(0.85, 0.62, 0.28),
        14)
    draw_line(c + Vector2(r * 0.62, -r * 0.78), c + Vector2(r * 0.86, -r * 1.02),
        Color(0.75, 0.78, 0.84), 16.0)
    circ(c + Vector2(0, 12), r + 14.0, Color(0, 0, 0, 0.35))
    circ(c, r + 12.0, Color(0.72, 0.76, 0.84))
    circ(c, r, Color(0.96, 0.97, 0.99))
    ring(c, r - 6.0, Color(0.55, 0.60, 0.70), 4.0)
    # tick marks: one needle revolution every 4 seconds
    for i in range(40):
        var ang: float = -PI * 0.5 + float(i) * TAU / 40.0
        var major: bool = i % 10 == 0
        var inner_r: float = r - (44.0 if major else 28.0)
        var col: Color = Color(0.20, 0.26, 0.40) if major else Color(0.55, 0.60, 0.72)
        draw_line(c + Vector2(cos(ang), sin(ang)) * inner_r,
            c + Vector2(cos(ang), sin(ang)) * (r - 14.0), col,
            6.0 if major else 3.0)
        if major:
            var lp: Vector2 = c + Vector2(cos(ang), sin(ang)) * (r - 78.0)
            txt(str(i / 10), lp.x, lp.y + 13.0, 36, Color(0.20, 0.26, 0.40), 60.0)
    # target marker on the dial rim (where the needle must land)
    var tang: float = -PI * 0.5 + fmod(target, 4.0) / 4.0 * TAU
    var tp: Vector2 = c + Vector2(cos(tang), sin(tang)) * (r - 14.0)
    star(tp, 20.0, Color(0.92, 0.30, 0.32), tang)
    # subdial showing whole seconds
    var sub: Vector2 = c + Vector2(0, 104.0)
    circ(sub, 52.0, Color(0.90, 0.93, 0.97))
    ring(sub, 52.0, Color(0.55, 0.60, 0.70), 3.0)
    var sang: float = -PI * 0.5 + fmod(elapsed, 60.0) / 60.0 * TAU
    draw_line(sub, sub + Vector2(cos(sang), sin(sang)) * 42.0,
        Color(0.40, 0.50, 0.70), 5.0)
    circ(sub, 7.0, Color(0.40, 0.50, 0.70))
    # needle
    var nang: float = -PI * 0.5 + fmod(elapsed, 4.0) / 4.0 * TAU
    var ndir: Vector2 = Vector2(cos(nang), sin(nang))
    draw_line(c - ndir * 44.0, c + ndir * (r - 30.0), Color(0.92, 0.30, 0.32), 9.0)
    circ(c, 20.0, Color(0.20, 0.26, 0.40))
    circ(c, 9.0, Color(0.99, 0.85, 0.45))
    # digital readout: visible early, hidden while it counts
    var readout: String = _fmt(elapsed) + "s"
    var rcol: Color = Color(0.20, 0.26, 0.40)
    if state == "running" and elapsed >= 1.0:
        readout = "?.??s"
        rcol = Color(0.92, 0.30, 0.32)
    elif state == "ready":
        readout = "0.00s"
    txt(readout, c.x, c.y - 92.0, 58, rcol, 320.0)
    if state == "reveal" or state == "over":
        txt("%+d pts  (%dms off)" % [last_points, last_diff_ms], c.x,
            c.y + 196.0, 34, Color(0.16, 0.55, 0.38), 420.0)
    else:
        txt("needle: 1 turn = 4s", c.x, c.y + 196.0, 26,
            Color(0.45, 0.52, 0.66), 380.0)
    txt("POINTS %d / %d" % [total_points, WIN_POINTS], W * 0.5, H - 348.0,
        34, Color(0.99, 0.88, 0.50), 460.0)
    # big button
    var br: Rect2 = _btn_rect()
    var bc: Color = Color(0.22, 0.72, 0.42)
    var label: String = "START"
    if state == "running":
        bc = Color(0.90, 0.28, 0.26)
        label = "STOP!"
    elif state == "reveal" or state == "over":
        bc = Color(0.35, 0.42, 0.50)
        label = "..."
    if press_flash:
        bc = bc.lightened(0.25)
    rr(Rect2(br.position.x, br.position.y + 8.0, br.size.x, br.size.y),
        Color(0, 0, 0, 0.40), 26)
    rr(br, bc, 26)
    rr(Rect2(br.position.x + 18.0, br.position.y + 12.0, br.size.x - 36.0,
        34.0), Color(1, 1, 1, 0.25), 16)
    rr_outline(br, Color(1, 1, 1, 0.85), 26, 3)
    txt(label, br.get_center().x, br.get_center().y + 22.0, 58, Color.WHITE,
        br.size.x - 20.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 1.05
        star(ppos, 9.0 * a + 3.0, Color(pcol.r, pcol.g, pcol.b, a),
            float(pd["t"]) * 5.0)
    var pill: Rect2 = Rect2(50.0, H - 118.0, W - 100.0, 52.0)
    rr(pill, Color(0.05, 0.09, 0.20, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Feel the seconds. Trust the needle."
    txt(line, W * 0.5, H - 84.0, 25, Color.WHITE, W - 130.0)

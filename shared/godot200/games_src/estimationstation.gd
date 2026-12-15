extends "res://scripts/game_base.gd"
## Estimation Station — portrait 720x1280. A glass jar rolls onto the
## station counter filled with marbles, stars, coins or gems. Nudge your
## guess with the -10 / -1 / +1 / +10 levers, pull SUBMIT, and earn points
## for how close you land. Eight jars, fuller every round; score 480 of
## 800 possible points before the station clock runs out to win.

const JARS: int = 8
const WIN_POINTS: int = 480
const RANGES: Array = [[18, 36], [30, 58], [46, 84], [62, 112],
    [82, 142], [102, 182], [132, 224], [162, 282]]
const KINDS: Array = ["MARBLES", "STARS", "COINS", "GEMS"]
const BTN_LABELS: Array = ["-10", "-1", "+1", "+10"]
const BTN_DELTAS: Array = [-10, -1, 1, 10]

var round_i: int = 0
var true_count: int = 0
var guess: int = 40
var total_points: int = 0
var last_points: int = 0
var exact_hits: int = 0
var time_left: float = 300.0
var state: String = "play"
var state_t: float = 0.0
var items: Array = []        # {pos, col, rot}
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var press_flash: int = -1
var flash_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Estimation Station",
        "tagline": "How many are in the jar?",
        "howto": ["A jar of marbles, stars, coins or gems arrives.",
            "Use the -10, -1, +1 and +10 levers to set your guess.",
            "Closer guesses earn more points, exact earns 100.",
            "Eight jars. Score 480 points before time runs out!"],
        "bg": Color(0.10, 0.16, 0.30), "accent": Color(0.99, 0.80, 0.35),
        "accent2": Color(0.45, 0.90, 0.80)}

func start_game() -> void:
    round_i = 0
    total_points = 0
    last_points = 0
    exact_hits = 0
    time_left = 300.0
    state = "play"
    particles = []
    msg = "Jar 1 is on the counter. Make your estimate!"
    msg_t = 3.0
    _new_jar()
    _update_hud()

func _jar_rect() -> Rect2:
    return Rect2(W * 0.5 - 196.0, top_pad + 122.0, 392.0, 430.0)

func _new_jar() -> void:
    var r: Array = RANGES[round_i]
    true_count = rng.randi_range(int(r[0]), int(r[1]))
    guess = maxi(5, int(round(float(true_count) * rng.randf_range(0.45, 1.55) / 5.0)) * 5)
    items = []
    var jar: Rect2 = _jar_rect()
    var inner: Rect2 = Rect2(jar.position.x + 26.0, jar.position.y + 30.0,
        jar.size.x - 52.0, jar.size.y - 56.0)
    var cols: int = int(ceil(sqrt(float(true_count) * inner.size.x / inner.size.y)))
    cols = clampi(cols, 6, 18)
    var rows: int = int(ceil(float(true_count) / float(cols)))
    var dx: float = inner.size.x / float(cols)
    var dy: float = inner.size.y / float(maxi(rows, 1))
    var palette: Array = [Color(0.95, 0.45, 0.40), Color(0.99, 0.80, 0.35),
        Color(0.45, 0.85, 0.95), Color(0.55, 0.92, 0.60),
        Color(0.85, 0.60, 0.98), Color(0.99, 0.62, 0.42)]
    var placed: int = 0
    for row in range(rows):
        for col in range(cols):
            if placed >= true_count:
                break
            var px: float = inner.position.x + dx * (float(col) + 0.5)
            var py: float = inner.position.y + inner.size.y - dy * (float(row) + 0.5)
            px += rng.randf_range(-dx * 0.16, dx * 0.16)
            py += rng.randf_range(-dy * 0.16, dy * 0.16)
            var c: Color = palette[rng.randi_range(0, palette.size() - 1)]
            items.append({"pos": Vector2(px, py), "col": c,
                "rot": rng.randf_range(0.0, TAU)})
            placed += 1

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("JAR %d/%d   POINTS %d/%d   %ds" % [mini(round_i + 1, JARS),
        JARS, total_points, WIN_POINTS, int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-240, 240),
            rng.randf_range(-340, -60)), "t": 0.0, "col": col})

func _btn_rect(i: int) -> Rect2:
    var bw: float = 148.0
    var gap: float = 14.0
    var x0: float = W * 0.5 - (bw * 4.0 + gap * 3.0) * 0.5
    return Rect2(x0 + float(i) * (bw + gap), H - 420.0, bw, 92.0)

func _submit_rect() -> Rect2:
    return Rect2(W * 0.5 - 190.0, H - 310.0, 380.0, 96.0)

func adjust_guess(delta: int) -> void:
    if state != "play":
        return
    guess = clampi(guess + delta, 1, 999)
    _sfx("tap", 0.9 + float(clampi(delta + 10, 0, 20)) * 0.012)

func submit_guess() -> int:
    if state != "play":
        return -1
    var err: float = absf(float(guess - true_count)) / float(true_count)
    last_points = maxi(0, int(round(100.0 - err * 220.0)))
    if guess == true_count:
        last_points = 100
        exact_hits += 1
    total_points += last_points
    _add(last_points)
    state = "reveal"
    state_t = 2.4
    var jar: Rect2 = _jar_rect()
    if last_points >= 90:
        _sfx("coin", 1.15)
        _burst(jar.get_center(), Color(0.99, 0.85, 0.40), 30)
        msg = "Brilliant estimate! +%d points" % last_points
    elif last_points >= 60:
        _sfx("good")
        _burst(jar.get_center(), Color(0.55, 0.95, 0.65), 18)
        msg = "Close one! +%d points" % last_points
    elif last_points >= 30:
        _sfx("pop", 0.9)
        msg = "In the neighbourhood. +%d points" % last_points
    else:
        _sfx("bad", 0.9)
        msg = "Way off this time. +%d points" % last_points
    msg_t = 2.6
    _update_hud()
    return last_points

func _finish() -> void:
    state = "over"
    _update_hud()
    if ctx == null:
        return
    if total_points >= WIN_POINTS:
        _sfx("win")
        ctx.end_game(true, "MASTER ESTIMATOR - %d POINTS!" % total_points)
    else:
        _sfx("lose")
        ctx.end_game(false, "%d POINTS - NEEDED %d" % [total_points, WIN_POINTS])

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    for i in range(4):
        if _btn_rect(i).has_point(p):
            press_flash = i
            flash_t = 0.18
            adjust_guess(int(BTN_DELTAS[i]))
            return true
    if _submit_rect().has_point(p):
        press_flash = 4
        flash_t = 0.18
        submit_guess()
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
            press_flash = -1
    if state == "play" or state == "reveal":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            if state == "play":
                state = "over"
                _update_hud()
                if ctx != null:
                    ctx.end_game(false, "STATION CLOSED - %d POINTS" % total_points)
                return
    if state == "reveal":
        state_t -= delta
        if state_t <= 0.0:
            round_i += 1
            if round_i >= JARS:
                _finish()
            else:
                state = "play"
                _new_jar()
                msg = "Jar %d of %d - fuller than the last!" % [round_i + 1, JARS]
                msg_t = 2.4
                _update_hud()
    if state == "play":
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
        if float(d["t"]) < 1.05:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    guess = true_count
    var pts: int = submit_guess()
    return {"ok": pts == 100 and total_points >= 100 and state == "reveal",
        "points": pts, "true_count": true_count}

func _draw_item(pos: Vector2, col: Color, rot: float, kind: int, r: float) -> void:
    if kind == 0:
        circ(pos, r, col)
        circ(pos + Vector2(-r * 0.35, -r * 0.35), r * 0.32,
            Color(1, 1, 1, 0.75))
    elif kind == 1:
        star(pos, r * 1.25, col, rot)
    elif kind == 2:
        circ(pos, r, Color(0.99, 0.82, 0.38))
        ring(pos, r * 0.72, Color(0.82, 0.60, 0.20), 2.5)
        txt("$", pos.x, pos.y + r * 0.42, int(r * 1.1),
            Color(0.72, 0.50, 0.14), r * 2.0)
    else:
        var pts := PackedVector2Array([pos + Vector2(0, -r * 1.15),
            pos + Vector2(r * 0.85, -r * 0.25), pos + Vector2(r * 0.5, r),
            pos + Vector2(-r * 0.5, r), pos + Vector2(-r * 0.85, -r * 0.25)])
        draw_colored_polygon(pts, col)
        draw_line(pos + Vector2(-r * 0.85, -r * 0.25),
            pos + Vector2(r * 0.85, -r * 0.25), Color(1, 1, 1, 0.65), 2.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.10, 0.17, 0.34), Color(0.16, 0.28, 0.46))
    # station backdrop: arched windows, hanging sign, counter
    for i in range(3):
        var wx: float = 120.0 + float(i) * 240.0
        rr(Rect2(wx - 82, top_pad + 26, 164, 300), Color(0.55, 0.78, 0.95, 0.35), 80)
        rr_outline(Rect2(wx - 82, top_pad + 26, 164, 300),
            Color(0.85, 0.92, 1.0, 0.5), 80, 4)
        draw_line(Vector2(wx, top_pad + 30), Vector2(wx, top_pad + 322),
            Color(0.85, 0.92, 1.0, 0.45), 4.0)
    circ(Vector2(628, top_pad + 92), 30, Color(0.99, 0.88, 0.55, 0.9))
    rr(Rect2(0, H - 590, W, 590), Color(0.30, 0.20, 0.14), 0)
    rr(Rect2(0, H - 590, W, 26), Color(0.45, 0.31, 0.20), 0)
    for i in range(6):
        var px: float = 40.0 + float(i) * 122.0
        draw_line(Vector2(px, H - 556), Vector2(px, H - 30),
            Color(0, 0, 0, 0.18), 5.0)
    # progress pips for the eight jars
    for i in range(JARS):
        var pip: Vector2 = Vector2(W * 0.5 - 154.0 + float(i) * 44.0, top_pad + 44.0)
        var pc: Color = Color(1, 1, 1, 0.25)
        if i < round_i or state == "over":
            pc = Color(0.55, 0.95, 0.65)
        elif i == round_i:
            pc = Color(0.99, 0.85, 0.45)
        circ(pip, 15, pc)
        txt(str(i + 1), pip.x, pip.y + 8, 24, Color(0.10, 0.16, 0.30), 32)
    var tfrac: float = clampf(time_left / 300.0, 0.0, 1.0)
    rr(Rect2(70, top_pad + 66, W - 140, 14), Color(0, 0, 0, 0.4), 7)
    rr(Rect2(70, top_pad + 66, (W - 140.0) * tfrac, 14),
        Color(0.45, 0.90, 0.80) if time_left > 40.0 else Color(0.95, 0.42, 0.38), 7)
    # the jar
    var jar: Rect2 = _jar_rect()
    var kind: int = round_i % 4
    rr(Rect2(jar.position.x - 24, jar.position.y + jar.size.y - 6,
        jar.size.x + 48, 30), Color(0, 0, 0, 0.35), 14)
    rr(jar, Color(0.78, 0.90, 1.0, 0.30), 36)
    var inner: Rect2 = Rect2(jar.position.x + 26.0, jar.position.y + 30.0,
        jar.size.x - 52.0, jar.size.y - 56.0)
    var cols: int = clampi(int(ceil(sqrt(float(maxi(true_count, 1)) *
        inner.size.x / inner.size.y))), 6, 18)
    var item_r: float = clampf(inner.size.x / float(cols) * 0.44, 8.0, 26.0)
    for it in items:
        var d: Dictionary = it
        var pos: Vector2 = d["pos"]
        var col: Color = d["col"]
        _draw_item(pos, col, float(d["rot"]), kind, item_r)
    rr(jar, Color(0.85, 0.94, 1.0, 0.13), 36)
    rr_outline(jar, Color(0.90, 0.96, 1.0, 0.85), 36, 5)
    rr(Rect2(jar.position.x + 34, jar.position.y + 40, 34, jar.size.y - 110),
        Color(1, 1, 1, 0.20), 17)
    rr(Rect2(jar.position.x + 18, jar.position.y - 34, jar.size.x - 36, 44),
        Color(0.72, 0.48, 0.24), 14)
    rr(Rect2(jar.position.x + 18, jar.position.y - 34, jar.size.x - 36, 14),
        Color(0.88, 0.62, 0.34), 7)
    txt("JAR %d - %s" % [round_i + 1, String(KINDS[kind])], W * 0.5,
        jar.position.y - 4.0, 30, Color(0.30, 0.18, 0.08), 520)
    if state == "reveal" or state == "over":
        rr(Rect2(W * 0.5 - 220, jar.position.y + jar.size.y * 0.38, 440, 128),
            Color(0.08, 0.14, 0.30, 0.95), 20)
        rr_outline(Rect2(W * 0.5 - 220, jar.position.y + jar.size.y * 0.38, 440, 128),
            Color(0.99, 0.80, 0.35), 20, 4)
        txt("THERE WERE %d!" % true_count, W * 0.5,
            jar.position.y + jar.size.y * 0.38 + 56, 46,
            Color(0.99, 0.88, 0.50), 420)
        txt("You guessed %d  (+%d pts)" % [guess, last_points], W * 0.5,
            jar.position.y + jar.size.y * 0.38 + 102, 30, Color.WHITE, 420)
    # guess readout
    txt("YOUR GUESS", W * 0.5, H - 522, 26, Color(1, 1, 1, 0.85), 300)
    rr(Rect2(W * 0.5 - 110, H - 514, 220, 76), Color(0.08, 0.14, 0.30, 0.95), 16)
    rr_outline(Rect2(W * 0.5 - 110, H - 514, 220, 76),
        Color(0.99, 0.80, 0.35), 16, 3)
    txt(str(guess), W * 0.5, H - 460, 56, Color(0.99, 0.88, 0.50), 210)
    # lever buttons
    for i in range(4):
        var br: Rect2 = _btn_rect(i)
        var bc: Color = Color(0.18, 0.34, 0.58)
        if press_flash == i:
            bc = Color(0.35, 0.58, 0.88)
        rr(Rect2(br.position.x, br.position.y + 6, br.size.x, br.size.y),
            Color(0, 0, 0, 0.35), 18)
        rr(br, bc, 18)
        rr_outline(br, Color(0.65, 0.85, 1.0, 0.8), 18, 3)
        txt(String(BTN_LABELS[i]), br.get_center().x, br.get_center().y + 20,
            48, Color.WHITE, br.size.x - 10.0)
    var sr: Rect2 = _submit_rect()
    var sc: Color = Color(0.22, 0.72, 0.42)
    if press_flash == 4:
        sc = Color(0.38, 0.88, 0.55)
    if state != "play":
        sc = Color(0.35, 0.45, 0.42)
    rr(Rect2(sr.position.x, sr.position.y + 7, sr.size.x, sr.size.y),
        Color(0, 0, 0, 0.35), 22)
    rr(sr, sc, 22)
    rr_outline(sr, Color(0.75, 1.0, 0.82, 0.9), 22, 3)
    txt("SUBMIT GUESS", sr.get_center().x, sr.get_center().y + 19, 44,
        Color.WHITE, sr.size.x - 16.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 1.05
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill := Rect2(50, H - 118, W - 100, 52)
    rr(pill, Color(0.06, 0.10, 0.26, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Exact = 100 pts. Within 10% still scores well!"
    txt(line, W * 0.5, H - 84, 25, Color.WHITE, W - 130.0)

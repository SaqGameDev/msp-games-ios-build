extends "res://scripts/game_base.gd"
## Swinging Bell Tower — portrait. Clapper swings over 5 bells; strike
## the shown melody in order. 3 melodies (3/4/5), 3 hearts.

const BELLS: int = 5
var level: int = 0
var hearts: int = 3
var sequence: Array = []
var seq_i: int = 0
var swing_t: float = 0.0
var state: String = "show"
var state_t: float = 0.0
var show_i: int = 0
var flash_bell: int = -1
var flash_t: float = 0.0
var flash_good: bool = true
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var notes: Array = ["DO", "RE", "MI", "SOL", "LA"]
var bell_cols: Array = [Color(0.95, 0.45, 0.40), Color(0.98, 0.72, 0.30),
    Color(0.98, 0.88, 0.40), Color(0.45, 0.88, 0.55), Color(0.45, 0.70, 0.98)]

func meta() -> Dictionary:
    return {"title": "Swinging Bell Tower",
        "tagline": "Strike the bells in the tower's order!",
        "howto": ["The tower plays a melody on its bells.",
            "The clapper swings back and forth below them.",
            "Tap STRIKE when it passes the next bell needed.",
            "Three melodies, three hearts. Listen well!"],
        "bg": Color(0.26, 0.20, 0.44), "accent": Color(1.0, 0.85, 0.47),
        "accent2": Color(0.67, 0.86, 1.0)}

func start_game() -> void:
    level = 0
    hearts = 3
    particles = []
    swing_t = 0.0
    _new_level()
    _update_hud()

func _new_level() -> void:
    var length: int = 3 + level
    sequence = []
    var last: int = -1
    for i in range(length):
        var b: int = rng.randi_range(0, BELLS - 1)
        while b == last:
            b = rng.randi_range(0, BELLS - 1)
        sequence.append(b)
        last = b
    seq_i = 0
    state = "show"
    show_i = 0
    state_t = 0.9
    msg = "Melody %d - watch and listen..." % (level + 1)
    msg_t = 2.6
    _update_hud()

func _bell_x(i: int) -> float:
    return W * 0.14 + float(i) * W * 0.18

func _bell_y() -> float:
    return top_pad + 300.0

func _pivot() -> Vector2:
    return Vector2(W * 0.5, top_pad + 150.0)

func _swing_angle() -> float:
    return sin(swing_t) * 0.78

func _clapper_pos() -> Vector2:
    var a: float = _swing_angle()
    return _pivot() + Vector2(sin(a), cos(a)) * 330.0

func _swing_speed() -> float:
    return 1.55 + float(level) * 0.22

func nearest_bell() -> int:
    var cx: float = _clapper_pos().x
    var best: int = 0
    var best_d: float = 1.0e9
    for i in range(BELLS):
        var d: float = absf(cx - _bell_x(i))
        if d < best_d:
            best_d = d
            best = i
    return best

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("MELODY %d/3   NOTE %d/%d   HEARTS %d" % [
            level + 1, mini(seq_i + 1, sequence.size()), sequence.size(), hearts])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _ring_bell(i: int, good: bool) -> void:
    flash_bell = i
    flash_t = 0.55
    flash_good = good
    var pitches: Array = [0.80, 0.90, 1.0, 1.20, 1.35]
    _sfx("coin" if good else "bad", float(pitches[i]))
    _burst(Vector2(_bell_x(i), _bell_y()), bell_cols[i], 16)

func strike() -> bool:
    if state != "play":
        return false
    var b: int = nearest_bell()
    var want: int = int(sequence[seq_i])
    if b == want:
        _ring_bell(b, true)
        seq_i += 1
        if ctx != null:
            ctx.add_score(60)
        if seq_i >= sequence.size():
            if ctx != null:
                ctx.add_score(150)
            level += 1
            if level >= 3:
                state = "over"
                _sfx("win")
                if ctx != null:
                    ctx.end_game(true, "TOWER MASTER - ALL MELODIES RUNG!")
            else:
                state = "pause"
                state_t = 1.4
                msg = "Melody complete! The tower approves."
                msg_t = 2.4
        else:
            msg = "Lovely. Next note..."
            msg_t = 1.2
    else:
        _ring_bell(b, false)
        hearts -= 1
        msg = "Wrong bell! That was %s." % String(notes[b])
        msg_t = 2.0
        if hearts <= 0:
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "THE TOWER FALLS SILENT")
    _update_hud()
    return true

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220),
            rng.randf_range(-300, -30)), "t": 0.0, "col": col})

func tap_at(_p: Vector2) -> bool:
    return strike()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
        if flash_t <= 0.0:
            flash_bell = -1
    swing_t += delta * _swing_speed()
    if state == "show":
        state_t -= delta
        if state_t <= 0.0:
            if show_i < sequence.size():
                _ring_bell(int(sequence[show_i]), true)
                show_i += 1
                state_t = 0.85
            else:
                state = "play"
                msg = "Your turn - strike the melody!"
                msg_t = 2.4
                _update_hud()
    elif state == "pause":
        state_t -= delta
        if state_t <= 0.0:
            _new_level()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 560.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.95:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    state = "play"
    seq_i = 0
    var want: int = int(sequence[0])
    # swing the clapper over the wanted bell, then strike
    var target_x: float = _bell_x(want)
    var ratio: float = clampf((target_x - W * 0.5) / 330.0, -0.95, 0.95)
    swing_t = asin(clampf(ratio / 0.78, -1.0, 1.0))
    var before: int = seq_i
    var ok_strike: bool = strike()
    return {"ok": ok_strike and seq_i == before + 1, "bell": want}

func _draw_bell(c: Vector2, col: Color, lit: bool, label: String) -> void:
    if lit:
        circ(c, 66, Color(col.r, col.g, col.b, 0.30))
    var pts := PackedVector2Array([c + Vector2(-30, -46), c + Vector2(30, -46),
        c + Vector2(46, 30), c + Vector2(-46, 30)])
    draw_colored_polygon(pts, col if not lit else Color(1, 1, 1))
    rr(Rect2(c.x - 50, c.y + 26, 100, 16), Color(col.r * 0.75, col.g * 0.75, col.b * 0.75), 7)
    circ(c + Vector2(0, -56), 11, Color(0.55, 0.42, 0.28))
    circ(c + Vector2(0, 52), 12, Color(0.45, 0.34, 0.22))
    txt(label, c.x, c.y + 8, 28, Color(0.16, 0.12, 0.30), 90)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.20, 0.16, 0.40), Color(0.38, 0.26, 0.52))
    # stars + moon
    for i in range(36):
        var sx: float = fmod(float(i) * 173.0, W)
        var sy: float = fmod(float(i) * 211.0, H * 0.55)
        circ(Vector2(sx, sy), 2.4, Color(1, 1, 1, 0.55))
    circ(Vector2(W - 92, top_pad + 30), 40, Color(0.96, 0.94, 0.82))
    circ(Vector2(W - 112, top_pad + 18), 34, Color(0.24, 0.19, 0.44))
    # tower body
    rr(Rect2(W * 0.06, top_pad + 96, W * 0.88, H - top_pad - 300), Color(0.52, 0.44, 0.38), 18)
    for row in range(9):
        var yy: float = top_pad + 150.0 + float(row) * 92.0
        if yy < H - 260:
            draw_line(Vector2(W * 0.06, yy), Vector2(W * 0.94, yy), Color(0, 0, 0, 0.16), 4.0)
            for col_i in range(4):
                var xx: float = W * 0.17 + float(col_i) * W * 0.22 + (40.0 if row % 2 == 0 else 0.0)
                draw_line(Vector2(xx, yy), Vector2(xx, yy + 92), Color(0, 0, 0, 0.13), 4.0)
    var roof := PackedVector2Array([Vector2(W * 0.02, top_pad + 104),
        Vector2(W * 0.98, top_pad + 104), Vector2(W * 0.5, top_pad - 36)])
    draw_colored_polygon(roof, Color(0.72, 0.30, 0.34))
    circ(Vector2(W * 0.5, top_pad - 40), 12, Color(1.0, 0.85, 0.47))
    # arched belfry window
    rr(Rect2(W * 0.10, top_pad + 150, W * 0.80, 330), Color(0.14, 0.12, 0.30), 90)
    rr_outline(Rect2(W * 0.10, top_pad + 150, W * 0.80, 330), Color(0.85, 0.76, 0.60), 90, 6)
    # beam + bells
    draw_line(Vector2(W * 0.08, _bell_y() - 74), Vector2(W * 0.92, _bell_y() - 74),
        Color(0.45, 0.32, 0.20), 14.0)
    var near: int = nearest_bell()
    for i in range(BELLS):
        var c := Vector2(_bell_x(i), _bell_y())
        draw_line(Vector2(c.x, _bell_y() - 74), c + Vector2(0, -56), Color(0.85, 0.80, 0.70), 5.0)
        var lit: bool = flash_bell == i
        if state == "play" and i == near and not lit:
            ring(c, 62, Color(1, 1, 1, 0.35), 3.5)
        _draw_bell(c, bell_cols[i], lit, String(notes[i]))
    # sequence pips
    for i in range(sequence.size()):
        var b: int = int(sequence[i])
        var pip := Vector2(W * 0.5 - float(sequence.size() - 1) * 34.0 + float(i) * 68.0,
            top_pad + 540.0)
        var pc: Color = bell_cols[b]
        if state == "show" and i >= show_i:
            pc = Color(1, 1, 1, 0.22)
        elif state != "show" and i < seq_i:
            pc = Color(0.55, 0.95, 0.60)
        circ(pip, 26, pc)
        if state != "show" and i == seq_i:
            ring(pip, 32 + sin(time * 5.0) * 3.0, Color.WHITE, 4.0)
        txt(String(notes[b]), pip.x, pip.y + 9, 24, Color(0.14, 0.12, 0.30), 52)
    # clapper pendulum
    var pivot: Vector2 = _pivot()
    var clap: Vector2 = _clapper_pos()
    draw_line(pivot, clap, Color(0.92, 0.88, 0.78), 6.0)
    circ(pivot, 14, Color(0.55, 0.42, 0.28))
    circ(clap, 30, Color(1.0, 0.85, 0.47))
    ring(clap, 30, Color(0.75, 0.58, 0.25), 5.0)
    circ(clap + Vector2(-10, -10), 9, Color(1, 1, 1, 0.8))
    # hearts
    for i in range(3):
        var hc: Color = Color(0.95, 0.40, 0.48) if i < hearts else Color(1, 1, 1, 0.22)
        star(Vector2(70.0 + float(i) * 58.0, H - 238), 22, hc)
    # strike button
    var br := Rect2(W * 0.5 - 200, H - 210, 400, 92)
    var bc: Color = Color(0.88, 0.62, 0.22) if state == "play" else Color(0.48, 0.45, 0.52)
    rr(Rect2(br.position.x, br.position.y + 7, br.size.x, br.size.y), Color(0, 0, 0, 0.35), 22)
    rr(br, bc, 22)
    rr_outline(br, Color(1, 1, 1, 0.85), 22, 3)
    txt("STRIKE!" if state == "play" else "LISTEN...", br.get_center().x,
        br.get_center().y + 17, 46, Color.WHITE, 380)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill := Rect2(50, H - 104, W - 100, 54)
    rr(pill, Color(0.14, 0.11, 0.34, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "The ringed bell is where the clapper points."
    txt(line, W * 0.5, H - 69, 26, Color.WHITE, W - 130.0)

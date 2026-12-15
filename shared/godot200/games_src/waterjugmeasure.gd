extends "res://scripts/game_base.gd"
## Water Jug Measure — portrait. Two unmarked jugs, a tap and a drain.
## Fill, empty and pour between the jugs to measure an exact target
## amount. Three rounds: 5&3 make 4, 7&4 make 5, 11&6 make 7.
## Every target is reachable (gcd of the jug sizes is 1 each round).

const ROUNDS: Array = [[5, 3, 4, 6], [7, 4, 5, 7], [11, 6, 7, 7]]

var round_i: int = 0
var caps: Array = [5, 3]
var amounts: Array = [0, 0]
var target: int = 4
var par: int = 6
var moves: int = 0
var total_moves: int = 0
var selected: int = -1
var time_left: float = 360.0
var state: String = "play"
var state_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var pour_anim: float = 0.0
var pour_from: int = -1

func meta() -> Dictionary:
    return {"title": "Water Jug Measure",
        "tagline": "Pour your way to the exact measure!",
        "howto": ["Tap FILL or EMPTY under either jug.",
            "Tap one jug, then the other, to pour between them.",
            "Get exactly the target amount in either jug.",
            "Three measures. Beat par for bonus points!"],
        "bg": Color(0.07, 0.18, 0.32), "accent": Color(0.40, 0.82, 1.0),
        "accent2": Color(1.0, 0.85, 0.40)}

func start_game() -> void:
    round_i = 0
    total_moves = 0
    time_left = 360.0
    particles = []
    _load_round()
    msg = "Measure exactly 4 litres. Jugs hold 5 and 3."
    msg_t = 3.2
    _update_hud()

func _load_round() -> void:
    var row: Array = ROUNDS[round_i]
    caps = [int(row[0]), int(row[1])]
    target = int(row[2])
    par = int(row[3])
    amounts = [0, 0]
    moves = 0
    selected = -1
    state = "play"
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("MEASURE %d/3   TARGET %dL   MOVES %d (PAR %d)   %ds" % [
            mini(round_i + 1, 3), target, moves, par,
            int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220),
            rng.randf_range(-320, -60)), "t": 0.0, "col": col})

func _jug_center_x(i: int) -> float:
    return W * 0.27 if i == 0 else W * 0.73

func _jug_rect(i: int) -> Rect2:
    var cap: int = int(caps[i])
    var hgt: float = H * 0.19 + float(cap) * H * 0.015
    var wid: float = W * 0.20 + float(cap) * W * 0.008
    var base_y: float = H * 0.64
    return Rect2(_jug_center_x(i) - wid * 0.5, base_y - hgt, wid, hgt)

func _btn_rect(col: int, row: int) -> Rect2:
    var bw: float = W * 0.36
    var x: float = W * 0.06 if col == 0 else W * 0.58
    return Rect2(x, H * 0.68 + float(row) * H * 0.085, bw, H * 0.072)

func _reset_rect() -> Rect2:
    return Rect2(W * 0.5 - 130.0, H * 0.855, 260.0, 62.0)

func _after_move() -> void:
    moves += 1
    total_moves += 1
    selected = -1
    _update_hud()
    if int(amounts[0]) == target or int(amounts[1]) == target:
        var bonus: int = maxi(0, par + 4 - moves) * 25
        var pts: int = 300 + bonus
        if ctx != null:
            ctx.add_score(pts)
        var win_jug: int = 0 if int(amounts[0]) == target else 1
        _burst(_jug_rect(win_jug).get_center(), Color(0.55, 0.90, 1.0), 34)
        _burst(_jug_rect(win_jug).get_center(), Color(1.0, 0.85, 0.40), 18)
        round_i += 1
        if round_i >= 3:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.end_game(true, "MASTER OF MEASURES - %d POURS!" % total_moves)
        else:
            state = "pause"
            state_t = 1.8
            _sfx("good")
            msg = "Exactly %dL! +%d points. Next measure..." % [target, pts]
            msg_t = 2.6
            _update_hud()

func fill_jug(i: int) -> bool:
    if state != "play" or int(amounts[i]) >= int(caps[i]):
        if state == "play":
            _sfx("ui", 0.7)
            msg = "That jug is already full."
            msg_t = 1.6
        return false
    amounts[i] = int(caps[i])
    _sfx("pop", 0.85)
    var r: Rect2 = _jug_rect(i)
    _burst(Vector2(r.get_center().x, r.position.y + 10.0),
        Color(0.55, 0.88, 1.0), 12)
    _after_move()
    return true

func empty_jug(i: int) -> bool:
    if state != "play" or int(amounts[i]) <= 0:
        if state == "play":
            _sfx("ui", 0.7)
            msg = "That jug is already empty."
            msg_t = 1.6
        return false
    amounts[i] = 0
    _sfx("pop", 0.6)
    _after_move()
    return true

func pour_jug(src: int, dst: int) -> bool:
    if state != "play" or src == dst:
        return false
    var space: int = int(caps[dst]) - int(amounts[dst])
    var moved: int = mini(int(amounts[src]), space)
    if moved <= 0:
        _sfx("bad", 0.8)
        msg = "Nothing can pour that way."
        msg_t = 1.6
        selected = -1
        return false
    amounts[src] = int(amounts[src]) - moved
    amounts[dst] = int(amounts[dst]) + moved
    pour_anim = 0.55
    pour_from = src
    _sfx("power", 0.75 + float(moved) * 0.05)
    msg = "Poured %dL across." % moved
    msg_t = 1.6
    _after_move()
    return true

func reset_round() -> void:
    if state != "play":
        return
    amounts = [0, 0]
    selected = -1
    moves += 2
    total_moves += 2
    _sfx("ui", 0.9)
    msg = "Jugs emptied. +2 moves."
    msg_t = 1.8
    _update_hud()

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    for col in range(2):
        if _btn_rect(col, 0).has_point(p):
            return fill_jug(col)
        if _btn_rect(col, 1).has_point(p):
            return empty_jug(col)
    if _reset_rect().has_point(p):
        reset_round()
        return true
    for i in range(2):
        var r: Rect2 = _jug_rect(i)
        var hit: Rect2 = Rect2(r.position.x - 26.0, r.position.y - 40.0,
            r.size.x + 52.0, r.size.y + 56.0)
        if hit.has_point(p):
            if selected < 0:
                selected = i
                _sfx("tap", 1.05)
                msg = "Jug %s picked up. Tap the other jug to pour." % (
                    "A" if i == 0 else "B")
                msg_t = 2.2
                return true
            if selected == i:
                selected = -1
                _sfx("ui", 0.8)
                return true
            return pour_jug(selected, i)
    _sfx("ui", 0.7)
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if pour_anim > 0.0:
        pour_anim -= delta
    if state == "play":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "THE WELL RAN DRY - MEASURE %d" % (round_i + 1))
        _update_hud()
    elif state == "pause":
        state_t -= delta
        if state_t <= 0.0:
            _load_round()
            msg = "Measure exactly %dL. Jugs hold %d and %d." % [
                target, int(caps[0]), int(caps[1])]
            msg_t = 3.0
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
    # Known 6-move solution for round 1 (5 & 3 -> 4).
    var ok_steps: bool = fill_jug(0) and pour_jug(0, 1) and empty_jug(1) \
        and pour_jug(0, 1) and fill_jug(0) and pour_jug(0, 1)
    return {"ok": ok_steps and int(amounts[0]) == 4 and round_i == 1,
        "amounts": amounts, "moves": total_moves}

func _draw_jug(i: int) -> void:
    var r: Rect2 = _jug_rect(i)
    var cap: int = int(caps[i])
    var amt: int = int(amounts[i])
    var lift: float = -16.0 if selected == i else 0.0
    r.position.y += lift
    # shadow + body
    rr(Rect2(r.position.x - 12, H * 0.64 - 8, r.size.x + 24, 26),
        Color(0, 0, 0, 0.35), 13)
    rr(r, Color(0.75, 0.90, 1.0, 0.22), 26)
    # water with a wavy surface
    if amt > 0:
        var frac: float = float(amt) / float(cap)
        var wy: float = r.position.y + r.size.y * (1.0 - frac)
        var pts := PackedVector2Array()
        pts.append(Vector2(r.position.x + 8, r.position.y + r.size.y - 8))
        pts.append(Vector2(r.position.x + 8, wy))
        for s in range(9):
            var fx: float = float(s) / 8.0
            pts.append(Vector2(r.position.x + 8 + (r.size.x - 16) * fx,
                wy + sin(time * 4.0 + fx * 9.0 + float(i) * 2.0) * 4.0))
        pts.append(Vector2(r.position.x + r.size.x - 8, r.position.y + r.size.y - 8))
        draw_colored_polygon(pts, Color(0.25, 0.65, 0.98, 0.88))
        for b in range(5):
            var bx: float = r.position.x + 26.0 + float((b * 47 + i * 31) % 90) \
                / 90.0 * (r.size.x - 52.0)
            var by: float = r.position.y + r.size.y - 24.0 - fmod(
                time * 36.0 + float(b) * 53.0, maxf(r.size.y * frac - 30.0, 20.0))
            circ(Vector2(bx, by), 5.0, Color(1, 1, 1, 0.35))
    # litre ticks (no numbers - that is the puzzle)
    for t in range(1, cap):
        var ty: float = r.position.y + r.size.y * (1.0 - float(t) / float(cap))
        draw_line(Vector2(r.position.x + r.size.x - 30, ty),
            Vector2(r.position.x + r.size.x - 12, ty), Color(1, 1, 1, 0.55), 3.0)
    rr_outline(r, Color(1.0, 0.85, 0.40) if selected == i
        else Color(0.88, 0.95, 1.0, 0.9), 26, 6 if selected == i else 4)
    rr(Rect2(r.position.x + 16, r.position.y + 26, 22, r.size.y - 90),
        Color(1, 1, 1, 0.16), 11)
    # rim + handle
    rr(Rect2(r.position.x - 6, r.position.y - 22, r.size.x + 12, 30),
        Color(0.55, 0.72, 0.88), 12)
    var hx: float = r.position.x - 34.0 if i == 0 else r.position.x + r.size.x + 34.0
    var arc_from: float = PI * 0.5 if i == 0 else -PI * 0.5
    draw_arc(Vector2(hx, r.position.y + r.size.y * 0.34), 40.0,
        arc_from, arc_from + PI, 24, Color(0.70, 0.84, 0.96), 10.0, true)
    txt("JUG %s" % ("A" if i == 0 else "B"), r.get_center().x,
        r.position.y - 44.0, 30, Color(1, 1, 1, 0.9), 220)
    txt("holds %dL" % cap, r.get_center().x, H * 0.64 + 42.0, 30,
        Color(0.80, 0.92, 1.0), 260)
    if amt == target:
        star(Vector2(r.get_center().x, r.position.y - 92.0), 26.0,
            Color(1.0, 0.85, 0.40), time * 1.5)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.06, 0.16, 0.30), Color(0.10, 0.30, 0.48))
    # well-house backdrop: stone arch, hanging lanterns, bench
    rr(Rect2(W * 0.08, top_pad + 30, W * 0.84, H * 0.52),
        Color(0.16, 0.28, 0.44, 0.65), 90)
    rr_outline(Rect2(W * 0.08, top_pad + 30, W * 0.84, H * 0.52),
        Color(0.55, 0.75, 0.95, 0.45), 90, 4)
    for i in range(3):
        var lx: float = W * (0.22 + float(i) * 0.28)
        draw_line(Vector2(lx, top_pad + 30), Vector2(lx, top_pad + 92),
            Color(0, 0, 0, 0.5), 4.0)
        circ(Vector2(lx, top_pad + 112), 26, Color(1.0, 0.85, 0.45, 0.30))
        circ(Vector2(lx, top_pad + 112), 13, Color(1.0, 0.88, 0.52))
    rr(Rect2(0, H * 0.64 + 12, W, H * 0.36), Color(0.24, 0.17, 0.12), 0)
    rr(Rect2(0, H * 0.64 + 12, W, 22), Color(0.40, 0.29, 0.19), 0)
    # target banner
    var banner: Rect2 = Rect2(W * 0.5 - 240, top_pad + 128, 480, 84)
    rr(banner, Color(0.05, 0.12, 0.24, 0.95), 18)
    rr_outline(banner, Color(1.0, 0.85, 0.40), 18, 4)
    txt("TARGET: %d LITRES" % target, W * 0.5, top_pad + 182, 44,
        Color(1.0, 0.88, 0.50), 460)
    for i in range(3):
        var pip: Vector2 = Vector2(W * 0.5 - 52.0 + float(i) * 52.0, top_pad + 238)
        var pc: Color = Color(0.50, 0.95, 0.65) if i < round_i else (
            Color(1.0, 0.85, 0.45) if i == round_i else Color(1, 1, 1, 0.25))
        circ(pip, 16, pc)
        txt(str(i + 1), pip.x, pip.y + 9, 26, Color(0.07, 0.16, 0.30), 34)
    # timer bar
    var tfrac: float = clampf(time_left / 360.0, 0.0, 1.0)
    rr(Rect2(70, top_pad + 262, W - 140, 14), Color(0, 0, 0, 0.4), 7)
    rr(Rect2(70, top_pad + 262, (W - 140.0) * tfrac, 14),
        Color(0.40, 0.82, 1.0) if time_left > 45.0 else Color(0.95, 0.42, 0.38), 7)
    _draw_jug(0)
    _draw_jug(1)
    # pour stream
    if pour_anim > 0.0 and pour_from >= 0:
        var a: Rect2 = _jug_rect(pour_from)
        var b: Rect2 = _jug_rect(1 - pour_from)
        var top_a: Vector2 = Vector2(a.get_center().x, a.position.y - 30.0)
        var top_b: Vector2 = Vector2(b.get_center().x, b.position.y - 6.0)
        for s in range(13):
            var f: float = float(s) / 12.0
            var p: Vector2 = top_a.lerp(top_b, f)
            p.y -= sin(f * PI) * 70.0
            circ(p, 7.0 - f * 2.0, Color(0.55, 0.88, 1.0, 0.85))
    # fill / empty buttons
    var labels: Array = [["FILL A", "EMPTY A"], ["FILL B", "EMPTY B"]]
    for col in range(2):
        for row in range(2):
            var br: Rect2 = _btn_rect(col, row)
            var bc: Color = Color(0.16, 0.52, 0.82) if row == 0 \
                else Color(0.42, 0.36, 0.52)
            if state != "play":
                bc = Color(0.30, 0.38, 0.48)
            rr(Rect2(br.position.x, br.position.y + 6, br.size.x, br.size.y),
                Color(0, 0, 0, 0.35), 18)
            rr(br, bc, 18)
            rr_outline(br, Color(0.75, 0.92, 1.0, 0.8), 18, 3)
            var col_labels: Array = labels[col]
            txt(String(col_labels[row]), br.get_center().x,
                br.get_center().y + 17, 40, Color.WHITE, br.size.x - 12.0)
    var rrect: Rect2 = _reset_rect()
    rr(rrect, Color(0.30, 0.24, 0.18), 16)
    rr_outline(rrect, Color(1.0, 0.85, 0.55, 0.7), 16, 3)
    txt("RESET (+2)", rrect.get_center().x, rrect.get_center().y + 13, 32,
        Color(1.0, 0.92, 0.75), rrect.size.x - 12.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var alpha: float = 1.0 - float(pd["t"]) / 1.0
        circ(ppos, 6.0 * alpha + 2.0, Color(pcol.r, pcol.g, pcol.b, alpha))
    var pill: Rect2 = Rect2(40, H - 104, W - 80, 56)
    rr(pill, Color(0.04, 0.10, 0.22, 0.95), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Tap a jug, then the other jug, to pour."
    txt(line, W * 0.5, H - 68, 26, Color.WHITE, W - 110.0)

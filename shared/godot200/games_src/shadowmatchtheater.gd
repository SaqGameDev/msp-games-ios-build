extends "res://scripts/game_base.gd"
## Shadow Match Theater — portrait 720x1280. A coloured puppet dances in
## the spotlight; one of four shadows below is its true shape. Tap the
## matching shadow. Match 12 to win; three wrong shadows end the show.

const GOAL: int = 12
const KINDS: Array = ["fox", "owl", "fish", "rabbit", "turtle", "elephant", "butterfly", "snail"]
const NAMES: Array = ["FOX", "OWL", "FISH", "RABBIT", "TURTLE", "ELEPHANT", "BUTTERFLY", "SNAIL"]
const BODY_COLS: Array = [Color(0.95, 0.52, 0.24), Color(0.62, 0.44, 0.80),
    Color(0.35, 0.75, 0.92), Color(0.92, 0.78, 0.86),
    Color(0.42, 0.80, 0.48), Color(0.62, 0.66, 0.78),
    Color(0.98, 0.62, 0.85), Color(0.55, 0.85, 0.70)]

var hearts: int = 3
var matched: int = 0
var streak: int = 0
var time_left: float = 210.0
var state: String = "play"
var state_t: float = 0.0
var puppet: int = 0
var options: Array = []      # kind indices, one equals puppet
var correct_slot: int = 0
var wrong_marks: Array = []
var flash_slot: int = -1
var flash_good: bool = true
var flash_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Shadow Match Theater",
        "tagline": "Whose shadow is whose?",
        "howto": ["A puppet performs in the spotlight.",
            "Four shadows wait below - only one is its true shape.",
            "Tap the shadow that matches the puppet exactly.",
            "Match 12 puppets. Three wrong shadows end the show!"],
        "bg": Color(0.16, 0.07, 0.20), "accent": Color(0.99, 0.80, 0.40),
        "accent2": Color(0.95, 0.50, 0.55)}

func start_game() -> void:
    hearts = 3
    matched = 0
    streak = 0
    time_left = 210.0
    state = "play"
    particles = []
    puppet = -1
    msg = "The curtain rises! Which shadow belongs to the puppet?"
    msg_t = 3.2
    _new_round()
    _update_hud()

func _new_round() -> void:
    var next: int = rng.randi_range(0, KINDS.size() - 1)
    while next == puppet:
        next = rng.randi_range(0, KINDS.size() - 1)
    puppet = next
    var pool: Array = []
    for i in range(KINDS.size()):
        if i != puppet:
            pool.append(i)
    pool.shuffle()
    options = [puppet, int(pool[0]), int(pool[1]), int(pool[2])]
    options.shuffle()
    correct_slot = options.find(puppet)
    wrong_marks = []
    flash_slot = -1

func _option_rect(i: int) -> Rect2:
    var cw: float = 312.0
    var ch: float = 176.0
    var gap: float = 16.0
    var x0: float = W * 0.5 - cw - gap * 0.5
    var y0: float = H - 524.0
    var col: int = i % 2
    var row: int = i / 2
    return Rect2(x0 + float(col) * (cw + gap), y0 + float(row) * (ch + gap), cw, ch)

func _update_hud() -> void:
    if ctx == null: return
    ctx.set_hud("MATCHED %d/%d   HEARTS %d   %ds" % [matched, GOAL, hearts, int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null: ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null: ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220), rng.randf_range(-320, -40)), "t": 0.0, "col": col})

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    var hit: int = -1
    for i in range(4):
        if _option_rect(i).has_point(p):
            hit = i
    if hit < 0:
        _sfx("ui", 0.7)
        return false
    if wrong_marks.has(hit):
        _sfx("ui", 0.6)
        return false
    var center: Vector2 = _option_rect(hit).get_center()
    if hit == correct_slot:
        matched += 1
        streak += 1
        var pts: int = 70
        if streak > 0 and streak % 4 == 0:
            pts += 50
        _add(pts)
        _sfx("coin", 0.95 + float(mini(streak, 8)) * 0.05)
        _burst(center, Color(0.99, 0.85, 0.45), 24)
        flash_slot = hit
        flash_good = true
        flash_t = 0.6
        msg = "Perfect match, %s! +%d" % [String(NAMES[puppet]), pts]
        msg_t = 2.2
        if matched >= GOAL:
            state = "over"
            _update_hud()
            if ctx != null:
                ctx.end_game(true, "STANDING OVATION!")
            return true
        state = "pause"
        state_t = 0.65
        _update_hud()
        return true
    hearts -= 1
    streak = 0
    wrong_marks.append(hit)
    flash_slot = hit
    flash_good = false
    flash_t = 0.6
    _sfx("hurt")
    _burst(center, Color(0.95, 0.45, 0.40), 12)
    msg = "That shadow is a %s. %d hearts left." % [ String(NAMES[int(options[hit])]), maxi(hearts, 0)]
    msg_t = 2.4
    _update_hud()
    if hearts <= 0:
        state = "over"
        if ctx != null:
            ctx.end_game(false, "CURTAIN CALL - %d MATCHED" % matched)
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0: msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
        if flash_t <= 0.0:
            flash_slot = -1
    if state == "pause":
        state_t -= delta
        if state_t <= 0.0:
            state = "play"
            _new_round()
    if state == "play" or state == "pause":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            state = "over"
            _update_hud()
            if ctx != null:
                ctx.end_game(false, "SHOW OVER - %d MATCHED" % matched)
            return
        _update_hud()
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

func handle_input(event: InputEvent) -> void:
    if is_press(event): tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    var before: int = matched
    var center: Vector2 = _option_rect(correct_slot).get_center()
    var tapped: bool = tap_at(center)
    return {"ok": tapped and matched == before + 1, "matched": matched, "puppet": String(KINDS[puppet])}

func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
    var pts := PackedVector2Array()
    for i in range(28):
        var ang: float = float(i) / 28.0 * TAU
        pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
    draw_colored_polygon(pts, col)

func _poly(c: Vector2, s: float, rel: Array, col: Color) -> void:
    var pts := PackedVector2Array()
    for q in rel:
        var qp: Vector2 = q
        pts.append(c + qp * s)
    draw_colored_polygon(pts, col)

func _eye(c: Vector2, s: float, detail: bool) -> void:
    if detail:
        circ(c, s * 0.09, Color.WHITE)
        circ(c, s * 0.05, Color(0.10, 0.10, 0.16))

func draw_creature(kind: int, c: Vector2, s: float, col: Color, detail: bool) -> void:
    var dark: Color = col.darkened(0.28) if detail else col
    var light: Color = col.lightened(0.35) if detail else col
    if kind == 0:  # fox: pointy ears, snout, bushy tail
        _poly(c, s, [Vector2(0.35, 0.25), Vector2(1.05, -0.35), Vector2(1.15, 0.45), Vector2(0.55, 0.75)], dark)
        _ellipse(c + Vector2(0.05, 0.35) * s, s * 0.62, s * 0.42, col)
        _poly(c, s, [Vector2(-0.95, -0.55), Vector2(-0.62, -0.05), Vector2(-0.30, -0.62)], col)
        _poly(c, s, [Vector2(-0.38, -0.62), Vector2(-0.10, -0.12), Vector2(0.08, -0.68)], col)
        _ellipse(c + Vector2(-0.45, -0.18) * s, s * 0.42, s * 0.40, col)
        _poly(c, s, [Vector2(-0.80, -0.02), Vector2(-1.22, 0.22), Vector2(-0.72, 0.38)], light)
        for lx in [-0.35, 0.38]:
            rr(Rect2(c.x + (lx - 0.09) * s, c.y + 0.62 * s, s * 0.18, s * 0.42), dark, 6)
        _eye(c + Vector2(-0.55, -0.28) * s, s, detail)
    elif kind == 1:  # owl: round body, ear tufts, big eyes
        _poly(c, s, [Vector2(-0.55, -0.55), Vector2(-0.30, -1.0), Vector2(-0.05, -0.62)], col)
        _poly(c, s, [Vector2(0.55, -0.55), Vector2(0.30, -1.0), Vector2(0.05, -0.62)], col)
        _ellipse(c, s * 0.66, s * 0.82, col)
        _ellipse(c + Vector2(-0.68, 0.15) * s, s * 0.22, s * 0.48, dark)
        _ellipse(c + Vector2(0.68, 0.15) * s, s * 0.22, s * 0.48, dark)
        _ellipse(c + Vector2(0, 0.38) * s, s * 0.42, s * 0.40, light)
        if detail:
            circ(c + Vector2(-0.27, -0.30) * s, s * 0.21, Color.WHITE)
            circ(c + Vector2(0.27, -0.30) * s, s * 0.21, Color.WHITE)
            circ(c + Vector2(-0.27, -0.30) * s, s * 0.10, Color(0.10, 0.10, 0.16))
            circ(c + Vector2(0.27, -0.30) * s, s * 0.10, Color(0.10, 0.10, 0.16))
            _poly(c, s, [Vector2(-0.12, -0.02), Vector2(0.12, -0.02), Vector2(0, 0.16)], Color(0.99, 0.72, 0.30))
        for lx2 in [-0.28, 0.28]:
            rr(Rect2(c.x + (lx2 - 0.14) * s, c.y + 0.80 * s, s * 0.28, s * 0.14), dark, 5)
    elif kind == 2:  # fish: oval body, tail fin, dorsal fin
        _poly(c, s, [Vector2(0.45, 0), Vector2(1.15, -0.62), Vector2(1.15, 0.62)], dark)
        _poly(c, s, [Vector2(-0.15, -0.42), Vector2(0.30, -0.85), Vector2(0.55, -0.35)], dark)
        _ellipse(c + Vector2(-0.15, 0) * s, s * 0.78, s * 0.52, col)
        _poly(c, s, [Vector2(-0.05, 0.18), Vector2(0.38, 0.62), Vector2(0.48, 0.12)], light)
        if detail:
            draw_arc(c + Vector2(-0.38, 0) * s, s * 0.34, -1.1, 1.1, 20, dark, s * 0.06, true)
        _eye(c + Vector2(-0.58, -0.16) * s, s, detail)
    elif kind == 3:  # rabbit: long ears, round body, fluffy tail
        _ellipse(c + Vector2(-0.38, -0.78) * s, s * 0.16, s * 0.52, col)
        _ellipse(c + Vector2(-0.05, -0.82) * s, s * 0.16, s * 0.56, dark)
        _ellipse(c + Vector2(0.12, 0.38) * s, s * 0.60, s * 0.50, col)
        circ(c + Vector2(-0.32, -0.18) * s, s * 0.40, col)
        circ(c + Vector2(0.72, 0.28) * s, s * 0.20, light)
        _ellipse(c + Vector2(-0.28, 0.86) * s, s * 0.34, s * 0.14, dark)
        _ellipse(c + Vector2(0.42, 0.86) * s, s * 0.34, s * 0.14, dark)
        _eye(c + Vector2(-0.44, -0.28) * s, s, detail)
    elif kind == 4:  # turtle: domed shell, head, stubby legs
        for lx3 in [-0.55, 0.45]:
            _ellipse(c + Vector2(lx3, 0.62) * s, s * 0.20, s * 0.26, dark)
        _poly(c, s, [Vector2(0.78, 0.30), Vector2(1.08, 0.52), Vector2(0.72, 0.62)], dark)
        circ(c + Vector2(-0.92, 0.05) * s, s * 0.26, light)
        var dome := PackedVector2Array()
        for i in range(21):
            var ang: float = PI + float(i) / 20.0 * PI
            dome.append(c + Vector2(cos(ang) * 0.85, 0.45 + sin(ang) * 0.85) * s)
        dome.append(c + Vector2(0.85, 0.45) * s)
        dome.append(c + Vector2(-0.85, 0.45) * s)
        draw_colored_polygon(dome, col)
        if detail:
            ring(c + Vector2(-0.30, -0.05) * s, s * 0.26, dark, s * 0.05)
            ring(c + Vector2(0.32, 0.05) * s, s * 0.22, dark, s * 0.05)
            ring(c + Vector2(0.0, -0.38) * s, s * 0.18, dark, s * 0.05)
        _eye(c + Vector2(-1.0, -0.04) * s, s, detail)
    elif kind == 5:  # elephant: big body, ear, trunk, tusks
        for lx4 in [-0.45, 0.42]:
            rr(Rect2(c.x + (lx4 - 0.16) * s, c.y + 0.45 * s, s * 0.32, s * 0.58), dark, 8)
        _ellipse(c + Vector2(0.18, 0.05) * s, s * 0.72, s * 0.58, col)
        circ(c + Vector2(-0.62, -0.22) * s, s * 0.44, col)
        _ellipse(c + Vector2(-0.38, -0.18) * s, s * 0.30, s * 0.40, light)
        var trunk := PackedVector2Array()
        for i2 in range(13):
            var t: float = float(i2) / 12.0
            trunk.append(c + Vector2(-1.02 - sin(t * 1.9) * 0.16, -0.05 + t * 0.95) * s)
        draw_polyline(trunk, col, s * 0.26, true)
        draw_line(c + Vector2(0.88, -0.25) * s, c + Vector2(1.02, 0.45) * s, dark, s * 0.09)
        _eye(c + Vector2(-0.72, -0.34) * s, s, detail)
    elif kind == 6:  # butterfly: four wings, body, antennae
        _ellipse(c + Vector2(-0.55, -0.38) * s, s * 0.52, s * 0.40, col)
        _ellipse(c + Vector2(0.55, -0.38) * s, s * 0.52, s * 0.40, col)
        _ellipse(c + Vector2(-0.48, 0.42) * s, s * 0.42, s * 0.34, dark)
        _ellipse(c + Vector2(0.48, 0.42) * s, s * 0.42, s * 0.34, dark)
        if detail:
            circ(c + Vector2(-0.58, -0.42) * s, s * 0.16, light)
            circ(c + Vector2(0.58, -0.42) * s, s * 0.16, light)
            circ(c + Vector2(-0.48, 0.42) * s, s * 0.12, light)
            circ(c + Vector2(0.48, 0.42) * s, s * 0.12, light)
        _ellipse(c, s * 0.15, s * 0.62, dark)
        circ(c + Vector2(0, -0.68) * s, s * 0.18, dark)
        draw_line(c + Vector2(-0.06, -0.80) * s, c + Vector2(-0.48, -1.18) * s, dark, s * 0.06)
        draw_line(c + Vector2(0.06, -0.80) * s, c + Vector2(0.48, -1.18) * s, dark, s * 0.06)
        circ(c + Vector2(-0.50, -1.20) * s, s * 0.09, dark)
        circ(c + Vector2(0.50, -1.20) * s, s * 0.09, dark)
    else:  # snail: spiral shell, body, eye stalks
        _ellipse(c + Vector2(0.05, 0.62) * s, s * 0.95, s * 0.26, light)
        _poly(c, s, [Vector2(-0.85, 0.72), Vector2(-1.05, 0.10), Vector2(-0.55, 0.30), Vector2(-0.45, 0.72)], light)
        circ(c + Vector2(0.28, -0.05) * s, s * 0.68, col)
        if detail:
            ring(c + Vector2(0.28, -0.05) * s, s * 0.46, dark, s * 0.07)
            ring(c + Vector2(0.28, -0.05) * s, s * 0.26, dark, s * 0.07)
            circ(c + Vector2(0.28, -0.05) * s, s * 0.10, dark)
        draw_line(c + Vector2(-0.92, 0.05) * s, c + Vector2(-1.08, -0.55) * s, light, s * 0.09)
        draw_line(c + Vector2(-0.72, 0.02) * s, c + Vector2(-0.72, -0.62) * s, light, s * 0.09)
        circ(c + Vector2(-1.10, -0.60) * s, s * 0.12, dark)
        circ(c + Vector2(-0.72, -0.68) * s, s * 0.12, dark)

func _draw() -> void:
    if ctx == null: return
    grad_bg(Color(0.20, 0.09, 0.26), Color(0.12, 0.06, 0.18))
    var stage := Rect2(70, top_pad + 118, W - 140, 300)
    rr(stage, Color(0.14, 0.10, 0.30), 18)
    var cone := PackedVector2Array([Vector2(W * 0.5 - 40, top_pad + 118),
        Vector2(W * 0.5 + 40, top_pad + 118),
        Vector2(W * 0.5 + 230, top_pad + 418), Vector2(W * 0.5 - 230, top_pad + 418)])
    draw_colored_polygon(cone, Color(1.0, 0.92, 0.62, 0.20))
    _ellipse(Vector2(W * 0.5, top_pad + 398), 215, 34, Color(1.0, 0.92, 0.62, 0.30))
    for i in range(7):
        var fy: float = top_pad + 424.0 + float(i) * 11.0
        draw_line(Vector2(40, fy), Vector2(W - 40, fy), Color(0, 0, 0, 0.22), 3.0)
    rr(Rect2(30, top_pad + 418, W - 60, 80), Color(0.38, 0.24, 0.15), 10)
    for side in range(2):
        var cx0: float = 0.0 if side == 0 else W - 86.0
        rr(Rect2(cx0, top_pad, 86, 400), Color(0.62, 0.14, 0.22), 0)
        for f in range(3):
            var fx: float = cx0 + 16.0 + float(f) * 27.0
            draw_line(Vector2(fx, top_pad), Vector2(fx, top_pad + 400), Color(0, 0, 0, 0.28), 7.0)
        rr(Rect2(cx0, top_pad + 362, 86, 16), Color(0.99, 0.80, 0.40), 6)
    for i2 in range(9):
        var vx: float = 46.0 + float(i2) * 79.0
        circ(Vector2(vx, top_pad + 6), 44, Color(0.70, 0.17, 0.26))
    rr(Rect2(0, top_pad - 44, W, 52), Color(0.62, 0.14, 0.22), 0)
    rr(Rect2(120, top_pad + 34, W - 240, 16), Color(0, 0, 0, 0.45), 8)
    rr(Rect2(120, top_pad + 34, (W - 240.0) * float(matched) / float(GOAL), 16), Color(0.99, 0.85, 0.45), 8)
    for i3 in range(3):
        var hx: float = 150.0 + float(i3) * 46.0
        var hcol: Color = Color(0.95, 0.42, 0.48) if i3 < hearts else Color(1, 1, 1, 0.22)
        circ(Vector2(hx - 9, top_pad + 74), 12, hcol)
        circ(Vector2(hx + 9, top_pad + 74), 12, hcol)
        var tri := PackedVector2Array([Vector2(hx - 19, top_pad + 82), Vector2(hx + 19, top_pad + 82), Vector2(hx, top_pad + 108)])
        draw_colored_polygon(tri, hcol)
    var tfrac: float = clampf(time_left / 210.0, 0.0, 1.0)
    rr(Rect2(320, top_pad + 62, 280, 16), Color(0, 0, 0, 0.45), 8)
    rr(Rect2(320, top_pad + 62, 280.0 * tfrac, 16), Color(0.55, 0.90, 0.80) if time_left > 30.0 else Color(0.95, 0.42, 0.38), 8)
    var bob: float = sin(time * 2.4) * 9.0
    var pc := Vector2(W * 0.5, top_pad + 282.0 + bob)
    draw_line(Vector2(W * 0.5 - 90, top_pad + 118), pc + Vector2(-70, -70), Color(1, 1, 1, 0.35), 2.0)
    draw_line(Vector2(W * 0.5 + 90, top_pad + 118), pc + Vector2(70, -70), Color(1, 1, 1, 0.35), 2.0)
    _ellipse(Vector2(W * 0.5, top_pad + 398), 120, 20, Color(0, 0, 0, 0.30))
    var body_col: Color = BODY_COLS[puppet]
    draw_creature(puppet, pc, 118.0, body_col, true)
    txt("THE %s" % String(NAMES[puppet]), W * 0.5, top_pad + 472, 34, Color(0.99, 0.88, 0.55), 460)
    if streak >= 3:
        txt("STREAK x%d" % streak, W - 150.0, top_pad + 472, 26, Color(0.99, 0.75, 0.50), 260)
    for i4 in range(4):
        var r: Rect2 = _option_rect(i4)
        var screen: Color = Color(0.96, 0.92, 0.80)
        if flash_slot == i4:
            screen = Color(0.72, 0.96, 0.76) if flash_good else Color(0.98, 0.74, 0.70)
        rr(Rect2(r.position.x, r.position.y + 6, r.size.x, r.size.y), Color(0, 0, 0, 0.4), 16)
        rr(r, screen, 16)
        rr_outline(r, Color(0.99, 0.80, 0.40, 0.85), 16, 3)
        draw_creature(int(options[i4]), r.get_center(), 64.0, Color(0.13, 0.11, 0.18), false)
        if wrong_marks.has(i4):
            draw_line(r.position + Vector2(18, 18), r.position + r.size - Vector2(18, 18), Color(0.88, 0.30, 0.28, 0.9), 7.0)
            draw_line(Vector2(r.position.x + r.size.x - 18, r.position.y + 18),
                Vector2(r.position.x + 18, r.position.y + r.size.y - 18),
                Color(0.88, 0.30, 0.28, 0.9), 7.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 1.0
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill := Rect2(50, H - 118, W - 100, 52)
    rr(pill, Color(0.14, 0.07, 0.20, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Same ears, same tail, same shape - find its shadow!"
    txt(line, W * 0.5, H - 84, 25, Color.WHITE, W - 130.0)

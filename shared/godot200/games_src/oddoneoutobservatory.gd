extends "res://scripts/game_base.gd"
## Odd One Out Observatory — portrait 720x1280. The telescope dome is
## full of constellation cards. Every card shows the same star pattern
## except one, which is missing a star, has an extra star, or is
## mirrored. Tap the odd one out. Find 12 to complete the star chart;
## three wrong taps or an empty clock ends the night.

const GOAL: int = 12
const LEVEL_GRIDS: Array = [[3, 3], [4, 4], [5, 4]]

var level: int = 0
var hearts: int = 3
var found: int = 0
var streak: int = 0
var time_left: float = 210.0
var state: String = "play"
var state_t: float = 0.0
var pattern: Array = []      # Vector2 points in -1..1 space
var odd_index: int = 0
var odd_kind: int = 0        # 0 missing, 1 extra, 2 mirrored
var odd_extra: Vector2 = Vector2.ZERO
var wrong_marks: Array = []  # card indices already tapped wrong
var flash_index: int = -1
var flash_good: bool = true
var flash_t: float = 0.0
var bg_stars: Array = []
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Odd One Out Observatory",
        "tagline": "One constellation is not like the others!",
        "howto": ["Every card shows the same constellation but one.",
            "The odd card is missing a star, has an extra, or is flipped.",
            "Tap the odd one out to log it in the star chart.",
            "Find 12. Three wrong taps end the night!"],
        "bg": Color(0.05, 0.07, 0.20), "accent": Color(0.99, 0.85, 0.45),
        "accent2": Color(0.55, 0.80, 0.98)}

func start_game() -> void:
    level = 0
    hearts = 3
    found = 0
    streak = 0
    time_left = 210.0
    state = "play"
    particles = []
    bg_stars = []
    for i in range(90):
        bg_stars.append({"pos": Vector2(rng.randf_range(8, W - 8),
            rng.randf_range(top_pad, H - 20)),
            "r": rng.randf_range(1.2, 3.2), "ph": rng.randf_range(0.0, TAU)})
    msg = "Level 1: a gentle 3x3 sky. Find the odd constellation!"
    msg_t = 3.2
    _new_round()
    _update_hud()

func _grid() -> Array:
    return LEVEL_GRIDS[level]

func _card_rect(i: int) -> Rect2:
    var g: Array = _grid()
    var cols: int = int(g[0])
    var rows: int = int(g[1])
    var area := Rect2(36.0, top_pad + 150.0, W - 72.0, H - top_pad - 330.0)
    var gap: float = 14.0
    var cw: float = (area.size.x - gap * float(cols - 1)) / float(cols)
    var ch: float = (area.size.y - gap * float(rows - 1)) / float(rows)
    var col: int = i % cols
    var row: int = i / cols
    return Rect2(area.position.x + float(col) * (cw + gap),
        area.position.y + float(row) * (ch + gap), cw, ch)

func _new_round() -> void:
    var g: Array = _grid()
    var total: int = int(g[0]) * int(g[1])
    odd_index = rng.randi_range(0, total - 1)
    odd_kind = rng.randi_range(0, 2)
    wrong_marks = []
    flash_index = -1
    # Build a constellation of 6 stars, kept apart so it reads clearly.
    pattern = []
    var tries: int = 0
    while pattern.size() < 6 and tries < 200:
        tries += 1
        var p := Vector2(rng.randf_range(-0.78, 0.78), rng.randf_range(-0.78, 0.78))
        var ok: bool = true
        for q in pattern:
            var qp: Vector2 = q
            if p.distance_to(qp) < 0.52:
                ok = false
        if ok:
            pattern.append(p)
    # An extra star for the odd card, also kept clear of the others.
    odd_extra = Vector2(0.0, 0.0)
    tries = 0
    while tries < 200:
        tries += 1
        var p2 := Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8))
        var ok2: bool = true
        for q2 in pattern:
            var qp2: Vector2 = q2
            if p2.distance_to(qp2) < 0.5:
                ok2 = false
        if ok2:
            odd_extra = p2
            break

func _card_points(i: int) -> Array:
    var pts: Array = []
    for q in pattern:
        var qp: Vector2 = q
        pts.append(qp)
    if i == odd_index:
        if odd_kind == 0 and pts.size() > 3:
            pts.remove_at(2)
        elif odd_kind == 1:
            pts.append(odd_extra)
        elif odd_kind == 2:
            var flipped: Array = []
            for q3 in pts:
                var qp3: Vector2 = q3
                flipped.append(Vector2(-qp3.x, qp3.y))
            pts = flipped
    return pts

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("FOUND %d/%d   LEVEL %d   HEARTS %d   %ds" % [found, GOAL,
        level + 1, hearts, int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220),
            rng.randf_range(-320, -40)), "t": 0.0, "col": col})

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    var g: Array = _grid()
    var total: int = int(g[0]) * int(g[1])
    var hit: int = -1
    for i in range(total):
        if _card_rect(i).has_point(p):
            hit = i
    if hit < 0:
        _sfx("ui", 0.7)
        return false
    if wrong_marks.has(hit):
        _sfx("ui", 0.6)
        return false
    var center: Vector2 = _card_rect(hit).get_center()
    if hit == odd_index:
        found += 1
        streak += 1
        var pts: int = 60 + level * 30
        _add(pts)
        _sfx("coin", 0.95 + float(mini(streak, 8)) * 0.05)
        _burst(center, Color(0.99, 0.88, 0.50), 22)
        flash_index = hit
        flash_good = true
        flash_t = 0.55
        var why: String = "a star was missing"
        if odd_kind == 1:
            why = "it had an extra star"
        elif odd_kind == 2:
            why = "it was mirror-flipped"
        msg = "Found it - %s! +%d" % [why, pts]
        msg_t = 2.2
        if found >= GOAL:
            state = "over"
            _update_hud()
            if ctx != null:
                ctx.end_game(true, "STAR CHART COMPLETE!")
            return true
        var new_level: int = mini(found / 4, 2)
        state = "pause"
        state_t = 0.6
        if new_level > level:
            level = new_level
            state_t = 1.5
            _sfx("win", 1.0 + float(level) * 0.08)
            var gg: Array = _grid()
            msg = "Level %d! Now a %dx%d sky." % [level + 1, int(gg[0]), int(gg[1])]
            msg_t = 2.6
            _burst(Vector2(W * 0.5, H * 0.4), Color(0.55, 0.85, 0.98), 30)
        _update_hud()
        return true
    hearts -= 1
    streak = 0
    wrong_marks.append(hit)
    flash_index = hit
    flash_good = false
    flash_t = 0.55
    _sfx("hurt")
    _burst(center, Color(0.95, 0.45, 0.40), 12)
    msg = "That one matches the others. %d hearts left." % maxi(hearts, 0)
    msg_t = 2.4
    _update_hud()
    if hearts <= 0:
        state = "over"
        if ctx != null:
            ctx.end_game(false, "THE CLOUDS ROLLED IN")
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
        if flash_t <= 0.0:
            flash_index = -1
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
                ctx.end_game(false, "DAWN BROKE - %d FOUND" % found)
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
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    var before: int = found
    var center: Vector2 = _card_rect(odd_index).get_center()
    var tapped: bool = tap_at(center)
    return {"ok": tapped and found == before + 1, "found": found,
        "odd_index": odd_index}

func _draw_card(i: int) -> void:
    var r: Rect2 = _card_rect(i)
    var body: Color = Color(0.10, 0.14, 0.34)
    if flash_index == i:
        body = Color(0.16, 0.42, 0.30) if flash_good else Color(0.48, 0.18, 0.20)
    rr(Rect2(r.position.x, r.position.y + 5, r.size.x, r.size.y),
        Color(0, 0, 0, 0.4), 16)
    rr(r, body, 16)
    rr_outline(r, Color(0.55, 0.72, 0.98, 0.55), 16, 2)
    var c: Vector2 = r.get_center()
    var scale: float = minf(r.size.x, r.size.y) * 0.40
    var pts: Array = _card_points(i)
    var screen: Array = []
    for q in pts:
        var qp: Vector2 = q
        screen.append(c + qp * scale)
    for k in range(screen.size() - 1):
        var a: Vector2 = screen[k]
        var b: Vector2 = screen[k + 1]
        draw_line(a, b, Color(0.65, 0.82, 1.0, 0.55), 2.5)
    for k2 in range(screen.size()):
        var sp: Vector2 = screen[k2]
        circ(sp, 11, Color(0.99, 0.90, 0.60, 0.28))
        star(sp, 10, Color(0.99, 0.90, 0.60), time * 0.6 + float(k2))
    if wrong_marks.has(i):
        draw_line(r.position + Vector2(16, 16),
            r.position + r.size - Vector2(16, 16), Color(0.95, 0.45, 0.40, 0.85), 6.0)
        draw_line(Vector2(r.position.x + r.size.x - 16, r.position.y + 16),
            Vector2(r.position.x + 16, r.position.y + r.size.y - 16),
            Color(0.95, 0.45, 0.40, 0.85), 6.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.04, 0.06, 0.20), Color(0.10, 0.14, 0.36))
    for s in bg_stars:
        var sd: Dictionary = s
        var sp: Vector2 = sd["pos"]
        var tw: float = 0.45 + 0.55 * absf(sin(time * 1.6 + float(sd["ph"])))
        circ(sp, float(sd["r"]), Color(1, 1, 1, tw))
    # rolling hills and the observatory silhouette along the horizon
    var hill := PackedVector2Array()
    for hi in range(25):
        var hx2: float = float(hi) / 24.0 * W
        hill.append(Vector2(hx2, H - 150.0 - sin(float(hi) * 0.55) * 34.0))
    hill.append(Vector2(W, H))
    hill.append(Vector2(0, H))
    draw_colored_polygon(hill, Color(0.07, 0.16, 0.24))
    rr(Rect2(18, H - 238, 92, 120), Color(0.10, 0.14, 0.30), 8)
    draw_arc(Vector2(64, H - 238), 46.0, PI, TAU, 32, Color(0.45, 0.60, 0.88), 12.0, true)
    rr(Rect2(52, H - 196, 24, 34), Color(0.99, 0.85, 0.45, 0.9), 6)
    # moon and telescope silhouette
    circ(Vector2(96, top_pad + 78), 34, Color(0.96, 0.94, 0.82))
    circ(Vector2(112, top_pad + 66), 30, Color(0.06, 0.08, 0.24))
    var tube_a := Vector2(W - 150.0, top_pad + 118.0)
    var tube_b := Vector2(W - 62.0, top_pad + 44.0)
    draw_line(tube_a, tube_b, Color(0.75, 0.62, 0.35), 30.0)
    draw_line(tube_a, tube_b, Color(0.95, 0.80, 0.45), 18.0)
    draw_line(Vector2(W - 118, top_pad + 104), Vector2(W - 150, top_pad + 152),
        Color(0.40, 0.32, 0.22), 10.0)
    draw_line(Vector2(W - 118, top_pad + 104), Vector2(W - 84, top_pad + 152),
        Color(0.40, 0.32, 0.22), 10.0)
    # progress, hearts, timer
    rr(Rect2(60, top_pad + 18, W - 120, 18), Color(0, 0, 0, 0.45), 9)
    rr(Rect2(60, top_pad + 18, (W - 120.0) * float(found) / float(GOAL), 18),
        Color(0.99, 0.85, 0.45), 9)
    for i in range(3):
        var hx: float = 76.0 + float(i) * 48.0
        var hcol: Color = Color(0.92, 0.36, 0.42) if i < hearts else Color(1, 1, 1, 0.22)
        circ(Vector2(hx - 10, top_pad + 62), 13, hcol)
        circ(Vector2(hx + 10, top_pad + 62), 13, hcol)
        var tri := PackedVector2Array([Vector2(hx - 21, top_pad + 70),
            Vector2(hx + 21, top_pad + 70), Vector2(hx, top_pad + 98)])
        draw_colored_polygon(tri, hcol)
    var tfrac: float = clampf(time_left / 210.0, 0.0, 1.0)
    rr(Rect2(240, top_pad + 52, 420, 18), Color(0, 0, 0, 0.45), 9)
    rr(Rect2(240, top_pad + 52, 420.0 * tfrac, 18),
        Color(0.55, 0.80, 0.98) if time_left > 30.0 else Color(0.95, 0.42, 0.38), 9)
    var g: Array = _grid()
    txt("LEVEL %d - %dx%d SKY" % [level + 1, int(g[0]), int(g[1])], 450,
        top_pad + 100, 25, Color(1, 1, 1, 0.92), 440)
    if streak >= 3:
        txt("STREAK x%d" % streak, 130, top_pad + 128, 26,
            Color(0.99, 0.88, 0.50), 220)
    var total: int = int(g[0]) * int(g[1])
    for i2 in range(total):
        _draw_card(i2)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 1.0
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    if state == "pause" and msg_t > 1.2:
        rr(Rect2(90, H * 0.40, W - 180, 120), Color(0.06, 0.09, 0.28, 0.95), 20)
        rr_outline(Rect2(90, H * 0.40, W - 180, 120), Color(0.99, 0.85, 0.45), 20, 4)
        txt("LEVEL %d!" % (level + 1), W * 0.5, H * 0.40 + 58, 52,
            Color(0.99, 0.88, 0.50), 520)
        txt("The sky grows crowded...", W * 0.5, H * 0.40 + 98, 28,
            Color.WHITE, 520)
    var pill := Rect2(50, H - 118, W - 100, 52)
    rr(pill, Color(0.05, 0.07, 0.24, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Compare carefully: missing, extra, or flipped?"
    txt(line, W * 0.5, H - 84, 25, Color.WHITE, W - 130.0)

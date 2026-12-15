extends "res://scripts/game_base.gd"
## Connect the Constellations - landscape star tracing.
## Five invented constellations hide among decoy stars. The
## true stars carry faint numbers: tap them in order 1..N to
## draw glowing lines between them. A wrong star costs a
## mistake and a few points. Finish all five skies to win;
## your score rewards accuracy and a speedy hand.

const SKY_X: float = 56.0
const TAP_RADIUS: float = 62.0

var constellations: Array = []
var sky_idx: int = 0
var connected: int = 0
var mistakes: int = 0
var elapsed: float = 0.0
var state: String = "play"
var transition_t: float = -1.0
var wrong_kind: int = 0
var wrong_idx: int = -1
var wrong_t: float = 0.0
var pulse_idx: int = -1
var pulse_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Connect the Constellations", "tagline": "Tap the numbered stars in order and light up the sky!", "howto": ["Tap the faintly numbered stars in order.", "Start at 1 and follow the numbers up.", "Dim unnumbered stars are decoys - avoid them!", "Complete all 5 constellations to win."], "bg": Color(0.05, 0.08, 0.24), "accent": Color(0.98, 0.86, 0.42), "accent2": Color(0.45, 0.78, 1.0)}

func _constellation_data() -> Array:
    return [
        {"name": "The Little Kite", "lore": "A paper kite lost on a summer breeze.", "stars": [Vector2(0.16, 0.62), Vector2(0.30, 0.30), Vector2(0.46, 0.18), Vector2(0.62, 0.34), Vector2(0.52, 0.62), Vector2(0.70, 0.82)], "decoys": [Vector2(0.08, 0.20), Vector2(0.38, 0.78), Vector2(0.82, 0.22), Vector2(0.90, 0.64), Vector2(0.24, 0.88)]},
        {"name": "The River Fox", "lore": "It drinks from the Milky Way at dawn.", "stars": [Vector2(0.10, 0.38), Vector2(0.22, 0.24), Vector2(0.34, 0.36), Vector2(0.48, 0.30), Vector2(0.60, 0.48), Vector2(0.74, 0.44), Vector2(0.88, 0.62)], "decoys": [Vector2(0.16, 0.74), Vector2(0.42, 0.72), Vector2(0.68, 0.16), Vector2(0.84, 0.24), Vector2(0.94, 0.84)]},
        {"name": "The Crown of Tides", "lore": "Sailors steer by its seven bright points.", "stars": [Vector2(0.14, 0.74), Vector2(0.20, 0.34), Vector2(0.36, 0.56), Vector2(0.50, 0.24), Vector2(0.64, 0.56), Vector2(0.80, 0.34), Vector2(0.86, 0.74)], "decoys": [Vector2(0.06, 0.18), Vector2(0.30, 0.86), Vector2(0.56, 0.82), Vector2(0.94, 0.16), Vector2(0.70, 0.88)]},
        {"name": "The Sailboat", "lore": "It ferries dreams across the night sea.", "stars": [Vector2(0.22, 0.78), Vector2(0.36, 0.78), Vector2(0.50, 0.78), Vector2(0.64, 0.78), Vector2(0.50, 0.52), Vector2(0.50, 0.18), Vector2(0.68, 0.52), Vector2(0.34, 0.52)], "decoys": [Vector2(0.10, 0.30), Vector2(0.82, 0.26), Vector2(0.88, 0.70), Vector2(0.14, 0.92), Vector2(0.76, 0.92)]},
        {"name": "The Star Dragon", "lore": "The oldest story written in the sky.", "stars": [Vector2(0.08, 0.70), Vector2(0.18, 0.48), Vector2(0.30, 0.58), Vector2(0.40, 0.34), Vector2(0.52, 0.44), Vector2(0.62, 0.22), Vector2(0.74, 0.36), Vector2(0.84, 0.26), Vector2(0.92, 0.46)], "decoys": [Vector2(0.12, 0.16), Vector2(0.36, 0.84), Vector2(0.58, 0.76), Vector2(0.80, 0.72), Vector2(0.94, 0.86)]}
    ]

func start_game() -> void:
    constellations = _constellation_data()
    sky_idx = 0
    connected = 0
    mistakes = 0
    elapsed = 0.0
    state = "play"
    transition_t = -1.0
    wrong_idx = -1
    wrong_t = 0.0
    pulse_idx = -1
    particles = []
    msg = "Find star 1 of The Little Kite and tap it!"
    msg_t = 3.6
    _update_hud()

func _sky_rect() -> Rect2:
    var top: float = top_pad + 148.0
    return Rect2(SKY_X, top, W - SKY_X * 2.0, H - 128.0 - top)

func _current() -> Dictionary:
    if constellations.is_empty():
        return {"name": "", "lore": "", "stars": [], "decoys": []}
    var d: Dictionary = constellations[sky_idx]
    return d

func _stars() -> Array:
    var d: Dictionary = _current()
    var a: Array = d["stars"]
    return a

func _decoys() -> Array:
    var d: Dictionary = _current()
    var a: Array = d["decoys"]
    return a

func _star_pos(idx: int) -> Vector2:
    var r: Rect2 = _sky_rect()
    var stars: Array = _stars()
    var n: Vector2 = stars[idx]
    return Vector2(r.position.x + n.x * r.size.x, r.position.y + n.y * r.size.y)

func _decoy_pos(idx: int) -> Vector2:
    var r: Rect2 = _sky_rect()
    var decoys: Array = _decoys()
    var n: Vector2 = decoys[idx]
    return Vector2(r.position.x + n.x * r.size.x, r.position.y + n.y * r.size.y)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("SKY %d/5   STARS %d/%d   MISTAKES %d" % [sky_idx + 1, connected, _stars().size(), mistakes])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-260.0, -40.0)), "t": 0.0, "col": col})

func judge_tap(next_idx: int, tapped: int, total: int) -> int:
    if tapped < 0 or tapped >= total:
        return -1
    if tapped == next_idx:
        return 1
    return -1

func is_complete(done_count: int, total: int) -> bool:
    return total > 0 and done_count >= total

func _tap_star(idx: int) -> void:
    var total: int = _stars().size()
    if idx < connected:
        msg = "That star is already lit - find %d." % (connected + 1)
        msg_t = 1.8
        _sfx("ui", 0.9)
        return
    if judge_tap(connected, idx, total) == 1:
        connected += 1
        pulse_idx = idx
        pulse_t = 0.55
        var pitch: float = 0.85 + float(connected) * 0.09
        _sfx("pop", pitch)
        _burst(_star_pos(idx), Color(0.98, 0.86, 0.42), 14)
        if ctx != null:
            ctx.add_score(40)
        if is_complete(connected, total):
            _complete_sky()
        else:
            msg = "Beautiful! Now find star %d." % (connected + 1)
            msg_t = 2.2
    else:
        _register_mistake(1, idx, "That is star %d - you need %d." % [idx + 1, connected + 1])
    _update_hud()

func _register_mistake(kind: int, idx: int, text: String) -> void:
    mistakes += 1
    wrong_kind = kind
    wrong_idx = idx
    wrong_t = 0.7
    msg = text
    msg_t = 2.2
    _sfx("bad", 0.8)
    if ctx != null:
        ctx.add_score(-15)
    _update_hud()

func _complete_sky() -> void:
    var d: Dictionary = _current()
    var bonus: int = maxi(120, 320 - mistakes * 10)
    _sfx("coin", 1.15)
    _sfx("good", 1.0)
    for i in range(_stars().size()):
        _burst(_star_pos(i), Color(0.62, 0.84, 1.0), 7)
    if ctx != null:
        ctx.add_score(bonus)
    state = "celebrate"
    transition_t = 2.0
    msg = "%s complete! Bonus +%d. %s" % [str(d["name"]), bonus, str(d["lore"])]
    msg_t = 2.4
    _update_hud()

func _next_sky() -> void:
    transition_t = -1.0
    if sky_idx >= constellations.size() - 1:
        state = "over"
        var time_bonus: int = maxi(0, 700 - int(elapsed) * 3)
        var clean_bonus: int = maxi(0, 400 - mistakes * 25)
        _sfx("win")
        _burst(Vector2(W * 0.5, H * 0.42), Color(0.98, 0.86, 0.42), 42)
        if ctx != null:
            ctx.add_score(time_bonus + clean_bonus)
            ctx.end_game(true, "ALL 5 CONSTELLATIONS LIT IN %s!" % _time_text())
        _update_hud()
        return
    sky_idx += 1
    connected = 0
    wrong_idx = -1
    pulse_idx = -1
    state = "play"
    var d: Dictionary = _current()
    msg = "Sky %d: %s. Tap star 1!" % [sky_idx + 1, str(d["name"])]
    msg_t = 3.0
    _sfx("power", 1.0)
    _update_hud()

func _time_text() -> String:
    var secs: int = int(elapsed)
    return "%d:%02d" % [int(floor(float(secs) / 60.0)), secs % 60]

func process_game(delta: float) -> void:
    time += delta
    if state == "play" or state == "celebrate":
        elapsed += delta
    if msg_t > 0.0:
        msg_t -= delta
    if wrong_t > 0.0:
        wrong_t -= delta
    if pulse_t > 0.0:
        pulse_t -= delta
    if state == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_sky()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 420.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.0:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        var best_kind: int = 0
        var best_idx: int = -1
        var best_dist: float = TAP_RADIUS
        for i in range(_stars().size()):
            var dist: float = p.distance_to(_star_pos(i))
            if dist < best_dist:
                best_dist = dist
                best_kind = 1
                best_idx = i
        for i in range(_decoys().size()):
            var dist2: float = p.distance_to(_decoy_pos(i))
            if dist2 < best_dist:
                best_dist = dist2
                best_kind = 2
                best_idx = i
        if best_idx < 0:
            return
        if best_kind == 1:
            _tap_star(best_idx)
        else:
            _register_mistake(2, best_idx, "A decoy star! Follow the faint numbers.")

func smoke_exercise() -> Dictionary:
    var data: Array = _constellation_data()
    var counts_ok: bool = data.size() == 5
    for entry in data:
        var d: Dictionary = entry
        var stars: Array = d["stars"]
        var decoys: Array = d["decoys"]
        if stars.size() < 6 or stars.size() > 9 or decoys.is_empty():
            counts_ok = false
    var correct: int = judge_tap(0, 0, 6)
    var wrong: int = judge_tap(0, 3, 6)
    var decoy: int = judge_tap(2, -1, 6)
    var done: bool = is_complete(6, 6)
    var not_done: bool = is_complete(5, 6)
    var ok: bool = counts_ok and correct == 1 and wrong == -1 and decoy == -1
    ok = ok and done and not not_done
    return {"ok": ok, "skies": data.size(), "correct": correct, "wrong": wrong, "complete": done}

func _draw_background_stars(r: Rect2) -> void:
    for i in range(90):
        var fx: float = absf(sin(float(i) * 12.9898) * 43758.5453)
        var fy: float = absf(cos(float(i) * 78.233) * 12543.123)
        var px: float = r.position.x + (fx - floor(fx)) * r.size.x
        var py: float = r.position.y + (fy - floor(fy)) * r.size.y
        var tw: float = 0.35 + 0.65 * absf(sin(time * 1.7 + float(i) * 1.31))
        circ(Vector2(px, py), 1.6 + tw * 1.8, Color(1, 1, 1, 0.22 + tw * 0.5))

func _draw_cards() -> void:
    var y: float = top_pad + 62.0
    var d: Dictionary = _current()
    var cards: Array = [
        [Rect2(56.0, y, 430.0, 66.0), str(d["name"]).to_upper(), Color(0.16, 0.20, 0.48, 0.96)],
        [Rect2(506.0, y, 240.0, 66.0), "SKY %d / 5" % (sky_idx + 1), Color(0.12, 0.28, 0.48, 0.96)],
        [Rect2(766.0, y, 210.0, 66.0), "TIME " + _time_text(), Color(0.12, 0.28, 0.48, 0.96)],
        [Rect2(996.0, y, 228.0, 66.0), "MISTAKES %d" % mistakes, Color(0.36, 0.20, 0.38, 0.96)]
    ]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var label: String = str(e[1])
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 18)
        rr(rect, col, 18)
        rr_outline(rect, Color(0.72, 0.86, 1.0, 0.65), 18, 3)
        txt(label, rect.position.x + rect.size.x * 0.5, rect.position.y + 44.0, 27, Color.WHITE, rect.size.x - 24.0)
    for i in range(5):
        var cx: float = 560.0 + float(i) * 34.0
        var done: bool = i < sky_idx or state == "over"
        var current: bool = i == sky_idx and state != "over"
        var dot_col: Color = Color(0.98, 0.86, 0.42) if done else Color(1, 1, 1, 0.28)
        if current:
            dot_col = Color(0.55, 0.85, 1.0)
        star(Vector2(cx, y + 54.0), 10.0, dot_col)

func _draw_sky() -> void:
    var r: Rect2 = _sky_rect()
    rr(Rect2(r.position.x, r.position.y + 8.0, r.size.x, r.size.y), Color(0, 0, 0, 0.42), 28)
    rr(r, Color(0.045, 0.07, 0.22, 0.98), 28)
    rr_outline(r, Color(0.45, 0.66, 1.0, 0.75), 28, 4)
    _draw_background_stars(r)
    var moon: Vector2 = Vector2(r.position.x + r.size.x - 74.0, r.position.y + 58.0)
    circ(moon, 40.0, Color(0.98, 0.94, 0.78, 0.20))
    circ(moon, 29.0, Color(0.98, 0.94, 0.78))
    circ(moon + Vector2(-13.0, -6.0), 24.0, Color(0.045, 0.07, 0.22))
    var hill: PackedVector2Array = PackedVector2Array()
    hill.append(Vector2(r.position.x + 14.0, r.position.y + r.size.y - 12.0))
    for i in range(13):
        var fx: float = float(i) / 12.0
        var hx: float = r.position.x + 14.0 + fx * (r.size.x - 28.0)
        var hy: float = r.position.y + r.size.y - 26.0 - absf(sin(fx * 9.0)) * 30.0
        hill.append(Vector2(hx, hy))
    hill.append(Vector2(r.position.x + r.size.x - 14.0, r.position.y + r.size.y - 12.0))
    draw_colored_polygon(hill, Color(0.05, 0.14, 0.20, 0.92))
    for i in range(_decoys().size()):
        var p: Vector2 = _decoy_pos(i)
        var tw: float = 0.6 + sin(time * 2.4 + float(i) * 2.1) * 0.25
        star(p, 11.0, Color(0.78, 0.84, 1.0, 0.55 * tw))
        circ(p, 3.2, Color(1, 1, 1, 0.75))
        if wrong_kind == 2 and wrong_idx == i and wrong_t > 0.0:
            ring(p, 24.0, Color(1.0, 0.38, 0.36, wrong_t), 5.0)
    for i in range(maxi(0, connected - 1)):
        var a: Vector2 = _star_pos(i)
        var b: Vector2 = _star_pos(i + 1)
        draw_line(a, b, Color(0.98, 0.86, 0.42, 0.28), 17.0)
        draw_line(a, b, Color(0.65, 0.86, 1.0, 0.75), 8.0)
        draw_line(a, b, Color(1, 1, 1, 0.96), 3.2)
    if state == "celebrate" or state == "over":
        var total: int = _stars().size()
        if total > 2:
            draw_line(_star_pos(total - 1), _star_pos(0), Color(0.98, 0.86, 0.42, 0.35), 5.0)
    for i in range(_stars().size()):
        var p2: Vector2 = _star_pos(i)
        var lit: bool = i < connected
        var is_next: bool = i == connected and state == "play"
        var bob: float = sin(time * 2.2 + float(i) * 1.4) * 2.0
        var sp: Vector2 = p2 + Vector2(0.0, bob)
        if is_next:
            var pulse: float = 30.0 + sin(time * 5.5) * 6.0
            ring(sp, pulse, Color(0.55, 0.88, 1.0, 0.85), 4.5)
            circ(sp, 30.0, Color(0.45, 0.78, 1.0, 0.18))
        if lit:
            circ(sp, 27.0, Color(0.98, 0.86, 0.42, 0.28))
            star(sp, 21.0, Color(0.99, 0.88, 0.44), time * 0.35)
            circ(sp, 6.0, Color.WHITE)
        else:
            star(sp, 15.0, Color(0.92, 0.95, 1.0, 0.92))
            circ(sp, 4.2, Color.WHITE)
        if pulse_idx == i and pulse_t > 0.0:
            ring(sp, 34.0 + (0.55 - pulse_t) * 55.0, Color(1, 1, 1, pulse_t), 4.0)
        if wrong_kind == 1 and wrong_idx == i and wrong_t > 0.0:
            ring(sp, 27.0, Color(1.0, 0.38, 0.36, wrong_t + 0.2), 5.5)
        var num_col: Color = Color(1, 1, 1, 0.95) if lit or is_next else Color(0.82, 0.88, 1.0, 0.62)
        circ(sp + Vector2(24.0, -24.0), 14.0, Color(0.08, 0.12, 0.34, 0.88))
        txt(str(i + 1), sp.x + 24.0, sp.y - 16.0, 21, num_col, 30.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.10, 0.14, 0.38), Color(0.03, 0.05, 0.18))
    txt("CONNECT THE CONSTELLATIONS", W * 0.5, top_pad + 42.0, 38, Color.WHITE, W - 80.0)
    _draw_cards()
    _draw_sky()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"])
        star(ppos, 7.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.07, 0.10, 0.30, 0.97), 14)
    rr_outline(pill, Color(0.55, 0.75, 1.0, 0.55), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Follow the faint numbers. Decoys have none!"
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 110.0)

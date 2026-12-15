extends "res://scripts/game_base.gd"
## Jewelry Bead Patterns - portrait bead stringing.
## Three customer orders, each a repeating bead pattern to
## string twelve beads long. The order card shows the unit
## pattern; tap beads from the tray in the right order to
## grow the necklace. Nine wrong beads tangle the thread.

const BEAD_COUNT: int = 12
const MAX_MISTAKES: int = 9
const COLOR_NAMES: Array = ["Ruby", "Sapphire", "Emerald", "Amber", "Pearl"]

var orders: Array = []
var order_idx: int = 0
var strung: int = 0
var mistakes: int = 0
var streak: int = 0
var state: String = "play"
var transition_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var shake_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Jewelry Bead Patterns", "tagline": "String 12 beads in the repeating pattern!", "howto": ["The order card shows the repeating pattern.", "Tap tray beads in order to string the necklace.", "Twelve beads finish each customer order.", "Nine wrong beads tangle the thread!"], "bg": Color(0.16, 0.12, 0.30), "accent": Color(0.95, 0.45, 0.55), "accent2": Color(0.98, 0.80, 0.35)}

func _order_data() -> Array:
    return [
        {"name": "Sunset Strand", "client": "for the beach wedding", "unit": [0, 3, 4]},
        {"name": "Ocean Loop", "client": "for the sailor's gift", "unit": [1, 2, 1, 4]},
        {"name": "Royal Garden", "client": "for the gala night", "unit": [2, 0, 3, 1, 4, 0]}
    ]

func bead_color(idx: int) -> Color:
    match idx:
        0:
            return Color(0.90, 0.22, 0.32)
        1:
            return Color(0.25, 0.45, 0.95)
        2:
            return Color(0.22, 0.78, 0.45)
        3:
            return Color(0.98, 0.68, 0.20)
        4:
            return Color(0.96, 0.93, 0.86)
    return Color.WHITE

func start_game() -> void:
    orders = _order_data()
    order_idx = 0
    mistakes = 0
    streak = 0
    state = "play"
    transition_t = -1.0
    particles = []
    shake_t = 0.0
    _start_order()
    msg = "Order 1: Sunset Strand. Repeat ruby, amber, pearl!"
    msg_t = 3.6
    _update_hud()

func _current() -> Dictionary:
    if orders.is_empty():
        return {"name": "", "client": "", "unit": []}
    var d: Dictionary = orders[order_idx]
    return d

func _unit() -> Array:
    var d: Dictionary = _current()
    var a: Array = d["unit"]
    return a

func bead_at(unit: Array, pos: int) -> int:
    if unit.is_empty():
        return -1
    return int(unit[pos % unit.size()])

func build_sequence(unit: Array, count: int) -> Array:
    var out: Array = []
    for i in range(count):
        out.append(bead_at(unit, i))
    return out

func repeat_count(unit: Array, count: int) -> int:
    if unit.is_empty():
        return 0
    return count / unit.size()

func is_next_bead(unit: Array, pos: int, picked: int) -> bool:
    return picked == bead_at(unit, pos)

func _start_order() -> void:
    strung = 0
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("ORDER %d/3   BEADS %d/%d   TANGLES %d/%d" % [order_idx + 1, strung, BEAD_COUNT, mistakes, MAX_MISTAKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-130.0, 130.0), rng.randf_range(-230.0, -50.0)), "t": 0.0, "col": col})

func _bead_pos(i: int) -> Vector2:
    var t: float = float(i) / float(BEAD_COUNT - 1)
    var angle: float = lerpf(PI * 1.08, PI * 1.92, t)
    var cx: float = W * 0.5
    var cy: float = top_pad + 330.0
    return Vector2(cx + cos(angle) * 252.0, cy - sin(angle) * 252.0)

func _tray_center(i: int) -> Vector2:
    return Vector2(92.0 + float(i) * 134.0, top_pad + 822.0)

func _pick(picked: int) -> void:
    var unit: Array = _unit()
    if is_next_bead(unit, strung, picked):
        streak += 1
        var points: int = 60 + mini(streak, 10) * 8
        _burst(_bead_pos(strung), bead_color(picked), 9)
        _sfx("pop", 0.85 + float(strung) * 0.045)
        if ctx != null:
            ctx.add_score(points)
        strung += 1
        if strung >= BEAD_COUNT:
            _finish_order()
            return
        var next_name: String = str(COLOR_NAMES[bead_at(unit, strung)])
        msg = "%s strung! +%d. Next bead in the pattern..." % [str(COLOR_NAMES[picked]), points]
        if streak >= 6:
            msg = "Lovely rhythm! Next: think %s..." % next_name
        msg_t = 2.0
    else:
        mistakes += 1
        streak = 0
        shake_t = 0.45
        _sfx("bad", 0.85)
        if mistakes >= MAX_MISTAKES:
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "THE THREAD IS TANGLED!")
            _update_hud()
            return
        msg = "That bead breaks the pattern. %d tangles left." % (MAX_MISTAKES - mistakes)
        msg_t = 2.6
    _update_hud()

func _finish_order() -> void:
    var d: Dictionary = _current()
    state = "celebrate"
    transition_t = 2.2
    _sfx("good", 1.1)
    _sfx("coin", 1.2)
    _burst(Vector2(W * 0.5, top_pad + 470.0), Color(0.98, 0.80, 0.35), 34)
    if ctx != null:
        ctx.add_score(300)
    msg = "%s finished and sparkling! +300" % str(d["name"])
    msg_t = 2.4
    _update_hud()

func _next_order() -> void:
    transition_t = -1.0
    if order_idx >= orders.size() - 1:
        state = "over"
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 470.0), Color(0.95, 0.45, 0.55), 44)
        if ctx != null:
            ctx.add_score(500)
            ctx.end_game(true, "MASTER JEWELER - ALL 3 ORDERS!")
        _update_hud()
        return
    order_idx += 1
    state = "play"
    _start_order()
    var d: Dictionary = _current()
    msg = "Order %d: %s %s." % [order_idx + 1, str(d["name"]), str(d["client"])]
    msg_t = 3.0
    _sfx("power", 1.0)
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if state == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_order()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 420.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.95:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        for i in range(5):
            if p.distance_to(_tray_center(i)) <= 58.0:
                _pick(i)
                return

func smoke_exercise() -> Dictionary:
    var data: Array = _order_data()
    var seqs_ok: bool = data.size() == 3
    var expected_repeats: Array = [4, 3, 2]
    for i in range(data.size()):
        var d: Dictionary = data[i]
        var unit: Array = d["unit"]
        var seq: Array = build_sequence(unit, BEAD_COUNT)
        if seq.size() != 12:
            seqs_ok = false
        if repeat_count(unit, BEAD_COUNT) != int(expected_repeats[i]):
            seqs_ok = false
        if BEAD_COUNT % unit.size() != 0:
            seqs_ok = false
    var first: Dictionary = data[0]
    var unit1: Array = first["unit"]
    var seq1: Array = build_sequence(unit1, BEAD_COUNT)
    var expected1: Array = [0, 3, 4, 0, 3, 4, 0, 3, 4, 0, 3, 4]
    var exact1: bool = seq1 == expected1
    var second: Dictionary = data[1]
    var unit2: Array = second["unit"]
    var spots_ok: bool = bead_at(unit2, 5) == 2 and bead_at(unit2, 11) == 4
    spots_ok = spots_ok and bead_at(unit1, 4) == 3 and bead_at(unit1, 11) == 4
    var third: Dictionary = data[2]
    var unit3: Array = third["unit"]
    spots_ok = spots_ok and bead_at(unit3, 6) == 2 and bead_at(unit3, 10) == 4
    var judge_ok: bool = is_next_bead(unit1, 1, 3) and not is_next_bead(unit1, 1, 0)
    var ok: bool = seqs_ok and exact1 and spots_ok and judge_ok
    return {"ok": ok, "orders": data.size(), "seq1": seq1, "repeats": expected_repeats}

func _draw_bead(center: Vector2, radius: float, idx: int, alpha: float) -> void:
    var col: Color = bead_color(idx)
    circ(center + Vector2(3.0, 5.0), radius, Color(0, 0, 0, 0.35 * alpha))
    circ(center, radius, Color(col.r, col.g, col.b, alpha))
    circ(center + Vector2(-radius * 0.34, -radius * 0.38), radius * 0.30, Color(1, 1, 1, 0.75 * alpha))
    circ(center + Vector2(radius * 0.30, radius * 0.42), radius * 0.16, Color(1, 1, 1, 0.30 * alpha))
    ring(center, radius, Color(0, 0, 0, 0.25 * alpha), 2.5)

func _draw_cards() -> void:
    var y: float = top_pad + 74.0
    var d: Dictionary = _current()
    var left: Rect2 = Rect2(40.0, y, 340.0, 88.0)
    var right: Rect2 = Rect2(400.0, y, 280.0, 88.0)
    rr(Rect2(left.position.x, y + 6.0, left.size.x, left.size.y), Color(0, 0, 0, 0.40), 20)
    rr(left, Color(0.36, 0.20, 0.48, 0.97), 20)
    rr_outline(left, Color(0.98, 0.80, 0.35, 0.80), 20, 3)
    txt(str(d["name"]).to_upper(), left.position.x + 170.0, y + 40.0, 30, Color.WHITE, 320.0)
    txt(str(d["client"]), left.position.x + 170.0, y + 72.0, 23, Color(0.92, 0.84, 1.0), 320.0)
    rr(Rect2(right.position.x, y + 6.0, right.size.x, right.size.y), Color(0, 0, 0, 0.40), 20)
    rr(right, Color(0.20, 0.34, 0.52, 0.97), 20)
    rr_outline(right, Color(0.70, 0.88, 1.0, 0.80), 20, 3)
    txt("BEADS %d / %d" % [strung, BEAD_COUNT], right.position.x + 140.0, y + 40.0, 30, Color.WHITE, 260.0)
    for i in range(MAX_MISTAKES):
        var cx: float = right.position.x + 140.0 + (float(i) - 4.0) * 27.0
        var col: Color = Color(1, 1, 1, 0.25) if i < mistakes else Color(0.98, 0.80, 0.35)
        circ(Vector2(cx, y + 66.0), 8.0, col)

func _draw_order_card() -> void:
    var rect: Rect2 = Rect2(70.0, top_pad + 182.0, W - 140.0, 104.0)
    rr(Rect2(rect.position.x, rect.position.y + 6.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.42), 20)
    rr(rect, Color(0.98, 0.95, 0.88), 20)
    rr_outline(rect, Color(0.98, 0.80, 0.35), 20, 3)
    var unit: Array = _unit()
    txt("PATTERN - REPEAT x%d" % repeat_count(unit, BEAD_COUNT), W * 0.5, rect.position.y + 36.0, 26, Color(0.36, 0.24, 0.40), W - 180.0)
    for i in range(unit.size()):
        var cx: float = W * 0.5 + (float(i) - float(unit.size() - 1) * 0.5) * 76.0
        var center: Vector2 = Vector2(cx, rect.position.y + 72.0)
        if i > 0:
            draw_line(center + Vector2(-52.0, 0.0), center + Vector2(-26.0, 0.0), Color(0.55, 0.45, 0.35), 4.0)
        _draw_bead(center, 24.0, int(unit[i]), 1.0)
        if state == "play" and strung % unit.size() == i:
            ring(center, 31.0 + sin(time * 5.0) * 2.5, Color(0.85, 0.35, 0.45), 4.0)

func _draw_necklace() -> void:
    var panel: Rect2 = Rect2(36.0, top_pad + 306.0, W - 72.0, 420.0)
    rr(Rect2(panel.position.x, panel.position.y + 7.0, panel.size.x, panel.size.y), Color(0, 0, 0, 0.42), 26)
    rr(panel, Color(0.24, 0.18, 0.42), 26)
    rr_outline(panel, Color(0.98, 0.80, 0.35, 0.55), 26, 3)
    var shake: float = 0.0
    if shake_t > 0.0:
        shake = sin(time * 70.0) * 6.0 * shake_t
    var unit: Array = _unit()
    for i in range(BEAD_COUNT - 1):
        var a: Vector2 = _bead_pos(i) + Vector2(shake, 0.0)
        var b: Vector2 = _bead_pos(i + 1) + Vector2(shake, 0.0)
        draw_line(a, b, Color(0.92, 0.85, 0.65, 0.75), 4.0)
    var clasp_a: Vector2 = _bead_pos(0) + Vector2(shake, 0.0)
    var clasp_b: Vector2 = _bead_pos(BEAD_COUNT - 1) + Vector2(shake, 0.0)
    circ(clasp_a + Vector2(-34.0, -26.0), 13.0, Color(0.98, 0.80, 0.35))
    circ(clasp_b + Vector2(34.0, -26.0), 13.0, Color(0.98, 0.80, 0.35))
    draw_line(clasp_a, clasp_a + Vector2(-34.0, -26.0), Color(0.92, 0.85, 0.65, 0.75), 4.0)
    draw_line(clasp_b, clasp_b + Vector2(34.0, -26.0), Color(0.92, 0.85, 0.65, 0.75), 4.0)
    for i in range(BEAD_COUNT):
        var center: Vector2 = _bead_pos(i) + Vector2(shake, 0.0)
        if i < strung:
            var sway: float = sin(time * 2.4 + float(i) * 0.7) * 2.0
            _draw_bead(center + Vector2(0.0, sway), 31.0, bead_at(unit, i), 1.0)
        else:
            circ(center, 27.0, Color(1, 1, 1, 0.10))
            ring(center, 27.0, Color(1, 1, 1, 0.38), 3.0)
            txt(str(i + 1), center.x, center.y + 9.0, 24, Color(1, 1, 1, 0.55), 50.0)
            if i == strung and state == "play":
                ring(center, 37.0 + sin(time * 5.0) * 3.0, Color(0.98, 0.80, 0.35), 4.5)
    var pendant: Vector2 = Vector2(W * 0.5 + shake, top_pad + 640.0)
    var glow: float = 0.25 + sin(time * 3.0) * 0.10
    circ(pendant, 40.0, Color(0.98, 0.80, 0.35, glow))
    star(pendant, 27.0, Color(0.98, 0.80, 0.35))

func _draw_progress_dots() -> void:
    var unit: Array = _unit()
    for i in range(BEAD_COUNT):
        var cx: float = W * 0.5 + (float(i) - 5.5) * 42.0
        var center: Vector2 = Vector2(cx, top_pad + 700.0)
        if i < strung:
            _draw_bead(center, 13.0, bead_at(unit, i), 1.0)
        else:
            circ(center, 11.0, Color(1, 1, 1, 0.12))
            ring(center, 11.0, Color(1, 1, 1, 0.35), 2.5)
        if i == strung and state == "play":
            ring(center, 18.0 + sin(time * 5.0) * 2.0, Color(0.98, 0.80, 0.35), 3.5)

func _draw_tray() -> void:
    txt("TAP THE NEXT BEAD", W * 0.5, top_pad + 768.0, 27, Color(0.92, 0.88, 1.0), W - 90.0)
    var tray: Rect2 = Rect2(30.0, top_pad + 786.0, W - 60.0, 122.0)
    rr(Rect2(tray.position.x, tray.position.y + 6.0, tray.size.x, tray.size.y), Color(0, 0, 0, 0.42), 22)
    rr(tray, Color(0.30, 0.22, 0.50, 0.97), 22)
    rr_outline(tray, Color(0.98, 0.80, 0.35, 0.60), 22, 3)
    for i in range(5):
        var center: Vector2 = _tray_center(i)
        circ(center + Vector2(0.0, 6.0), 50.0, Color(0, 0, 0, 0.35))
        circ(center, 50.0, Color(0.20, 0.15, 0.38))
        ring(center, 50.0, Color(1, 1, 1, 0.30), 3.0)
        var bob: float = sin(time * 2.6 + float(i) * 1.1) * 2.5
        _draw_bead(center + Vector2(0.0, bob - 8.0), 34.0, i, 1.0)
        txt(str(COLOR_NAMES[i]), center.x, center.y + 48.0, 21, Color.WHITE, 126.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.24, 0.18, 0.44), Color(0.10, 0.08, 0.24))
    for i in range(9):
        var px: float = 48.0 + float(i) * 80.0
        var bob: float = sin(time * 2.2 + float(i) * 1.4) * 3.5
        _draw_bead(Vector2(px, top_pad - 36.0 + bob), 11.0, i % 5, 0.85)
    txt("JEWELRY BEAD PATTERNS", W * 0.5, top_pad + 48.0, 39, Color.WHITE, W - 60.0)
    _draw_cards()
    _draw_order_card()
    _draw_necklace()
    _draw_progress_dots()
    _draw_tray()
    for i in range(3):
        var cx: float = W * 0.5 + (float(i) - 1.0) * 56.0
        var done: bool = i < order_idx or state == "over"
        var col: Color = Color(0.98, 0.80, 0.35) if done else Color(1, 1, 1, 0.30)
        if i == order_idx and state != "over":
            col = Color(0.95, 0.45, 0.55)
        star(Vector2(cx, top_pad + 954.0), 15.0, col)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.18, 0.14, 0.36, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.80, 0.35, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Follow the pattern, bead by bead."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 110.0)

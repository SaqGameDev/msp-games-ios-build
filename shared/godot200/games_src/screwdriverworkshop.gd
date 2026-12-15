extends "res://scripts/game_base.gd"
## Screwdriver Workshop — portrait 720x1280. Coloured plates are bolted
## over each other on the workbench. Tap a bolt to unscrew it, but a
## bolt hidden under another plate will not budge (and costs 6 seconds
## of workshop time). Clear every plate from all 3 boards before the
## clock runs out. Glowing bolts are free to turn.

const BOARDS: int = 3
const TIME_LIMIT: float = 260.0
const BLOCK_PENALTY: float = 6.0

var board_i: int = 0
var time_left: float = TIME_LIMIT
var state: String = "play"  # play | clear | over
var state_t: float = 0.0
var plates: Array = []  # {rect(fractions), col, label, gone, fall_y, fall_v}
var bolts: Array = []   # {pos(fractions), plate, removed, spin, shake}
var bolts_left: int = 0
var moves: int = 0
var blocked_hits: int = 0
var driver_pos: Vector2 = Vector2(360, 900)
var driver_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Screwdriver Workshop",
        "tagline": "Unscrew the plates in order!",
        "howto": ["Tap a glowing bolt to unscrew it.",
            "Bolts under another plate are stuck - free them first.",
            "Stuck bolts shake and cost 6 seconds.",
            "Clear all 3 boards before time runs out!"],
        "bg": Color(0.16, 0.13, 0.22), "accent": Color(0.99, 0.72, 0.32),
        "accent2": Color(0.50, 0.88, 0.98)}

func start_game() -> void:
    board_i = 0
    time_left = TIME_LIMIT
    moves = 0
    blocked_hits = 0
    particles = []
    _load_board(0)
    _update_hud()

func _add_plate(x: float, y: float, w: float, h: float, col: Color,
        label: String, rel_bolts: Array) -> void:
    var idx: int = plates.size()
    plates.append({"rect": Rect2(x, y, w, h), "col": col, "label": label,
        "gone": false, "fall_y": 0.0, "fall_v": 0.0})
    for rb in rel_bolts:
        var rel: Vector2 = rb
        bolts.append({"pos": Vector2(x + w * rel.x, y + h * rel.y),
            "plate": idx, "removed": false, "spin": 0.0, "shake": 0.0})

func _corner_bolts() -> Array:
    return [Vector2(0.16, 0.24), Vector2(0.84, 0.24),
        Vector2(0.16, 0.76), Vector2(0.84, 0.76)]

func _load_board(i: int) -> void:
    board_i = i
    plates = []
    bolts = []
    state = "play"
    state_t = 0.0
    if i == 0:
        _add_plate(0.10, 0.255, 0.62, 0.235, Color(0.32, 0.55, 0.92),
            "BASE PLATE", _corner_bolts())
        _add_plate(0.19, 0.340, 0.62, 0.235, Color(0.96, 0.58, 0.30),
            "MIDDLE PLATE", _corner_bolts())
        _add_plate(0.28, 0.425, 0.62, 0.235, Color(0.40, 0.82, 0.50),
            "TOP PLATE", _corner_bolts())
        msg = "Board 1: start with the green top plate!"
    elif i == 1:
        _add_plate(0.28, 0.235, 0.62, 0.205, Color(0.62, 0.45, 0.92),
            "BACK PLATE", _corner_bolts())
        _add_plate(0.19, 0.320, 0.62, 0.205, Color(0.92, 0.42, 0.46),
            "RED PLATE", _corner_bolts())
        _add_plate(0.10, 0.405, 0.62, 0.205, Color(0.32, 0.72, 0.88),
            "BLUE PLATE", _corner_bolts())
        _add_plate(0.19, 0.490, 0.62, 0.205, Color(0.98, 0.78, 0.32),
            "FRONT PLATE", [Vector2(0.14, 0.26), Vector2(0.50, 0.26),
            Vector2(0.86, 0.26), Vector2(0.14, 0.74), Vector2(0.86, 0.74)])
        msg = "Board 2: four plates, work front to back!"
    else:
        _add_plate(0.08, 0.215, 0.58, 0.185, Color(0.36, 0.66, 0.60),
            "PLATE A", _corner_bolts())
        _add_plate(0.34, 0.215, 0.58, 0.185, Color(0.92, 0.52, 0.36),
            "PLATE B", _corner_bolts())
        _add_plate(0.21, 0.330, 0.58, 0.195, Color(0.45, 0.55, 0.95),
            "PLATE C", [Vector2(0.15, 0.25), Vector2(0.85, 0.25),
            Vector2(0.15, 0.75), Vector2(0.50, 0.75), Vector2(0.85, 0.75)])
        _add_plate(0.08, 0.455, 0.58, 0.185, Color(0.85, 0.62, 0.92),
            "PLATE D", _corner_bolts())
        _add_plate(0.34, 0.455, 0.58, 0.185, Color(0.55, 0.88, 0.45),
            "PLATE E", [Vector2(0.15, 0.25), Vector2(0.50, 0.25),
            Vector2(0.85, 0.25), Vector2(0.15, 0.75), Vector2(0.85, 0.75)])
        msg = "Board 3: five plates. Mind the overlaps!"
    bolts_left = bolts.size()
    msg_t = 3.2
    _update_hud()

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("BOARD %d/%d   BOLTS %d   %ds" % [mini(board_i + 1, BOARDS),
        BOARDS, bolts_left, int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-200, 200),
            rng.randf_range(-300, -40)), "t": 0.0, "col": col})

func _bolt_px(d: Dictionary) -> Vector2:
    var f: Vector2 = d["pos"]
    return Vector2(f.x * W, f.y * H)

func _plate_rect_px(d: Dictionary) -> Rect2:
    var r: Rect2 = d["rect"]
    return Rect2(r.position.x * W, r.position.y * H + float(d["fall_y"]),
        r.size.x * W, r.size.y * H)

func bolt_covered(idx: int) -> bool:
    var b: Dictionary = bolts[idx]
    var pos: Vector2 = b["pos"]
    var owner: int = int(b["plate"])
    for j in range(owner + 1, plates.size()):
        var pl: Dictionary = plates[j]
        if bool(pl["gone"]):
            continue
        var r: Rect2 = pl["rect"]
        if r.has_point(pos):
            return true
    return false

func _plate_bolts_left(plate_idx: int) -> int:
    var n: int = 0
    for b in bolts:
        var d: Dictionary = b
        if int(d["plate"]) == plate_idx and not bool(d["removed"]):
            n += 1
    return n

func _plates_left() -> int:
    var n: int = 0
    for pl in plates:
        var d: Dictionary = pl
        if not bool(d["gone"]):
            n += 1
    return n

func remove_bolt(idx: int) -> bool:
    if state != "play":
        return false
    if idx < 0 or idx >= bolts.size():
        return false
    var b: Dictionary = bolts[idx]
    if bool(b["removed"]):
        return false
    driver_pos = _bolt_px(b)
    driver_t = 0.55
    moves += 1
    if bolt_covered(idx):
        b["shake"] = 0.45
        bolts[idx] = b
        blocked_hits += 1
        time_left = maxf(0.0, time_left - BLOCK_PENALTY)
        _sfx("bad", 0.9)
        _sfx("hit", 0.8)
        msg = "Stuck! Another plate covers that bolt. -6s"
        msg_t = 2.2
        _update_hud()
        return false
    b["removed"] = true
    b["spin"] = 1.0
    bolts[idx] = b
    bolts_left -= 1
    _add(25)
    _sfx("tap", 1.15)
    _sfx("pop", 1.3)
    _burst(driver_pos, Color(0.99, 0.85, 0.45), 10)
    var owner: int = int(b["plate"])
    if _plate_bolts_left(owner) == 0:
        var pl: Dictionary = plates[owner]
        pl["gone"] = true
        pl["fall_v"] = 60.0
        plates[owner] = pl
        _add(120)
        _sfx("coin", 1.05)
        msg = "%s drops! New bolts revealed. +120" % String(pl["label"])
        msg_t = 2.4
        if _plates_left() == 0:
            state = "clear"
            state_t = 1.5
            _add(250)
            _sfx("power")
            msg = "Board %d clear! +250" % (board_i + 1)
            msg_t = 2.6
    else:
        msg = "Bolt out! %d left on this board." % bolts_left
        msg_t = 1.6
    _update_hud()
    return true

func _finish(won: bool) -> void:
    state = "over"
    _update_hud()
    if ctx == null:
        return
    if won:
        _add(int(time_left) * 2)
        ctx.end_game(true, "WORKSHOP MASTER - ALL BOARDS CLEAR!")
    else:
        ctx.end_game(false, "OUT OF TIME ON BOARD %d" % (board_i + 1))

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    var best: int = -1
    var best_d: float = 62.0
    for i in range(bolts.size()):
        var b: Dictionary = bolts[i]
        if bool(b["removed"]):
            continue
        var dist: float = p.distance_to(_bolt_px(b))
        if dist < best_d:
            best_d = dist
            best = i
    if best >= 0:
        return remove_bolt(best)
    driver_pos = p
    driver_t = 0.3
    _sfx("ui", 0.7)
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if driver_t > 0.0:
        driver_t -= delta
    for i in range(bolts.size()):
        var b: Dictionary = bolts[i]
        var changed: bool = false
        if float(b["shake"]) > 0.0:
            b["shake"] = maxf(0.0, float(b["shake"]) - delta)
            changed = true
        if float(b["spin"]) > 0.0:
            b["spin"] = maxf(0.0, float(b["spin"]) - delta * 1.6)
            changed = true
        if changed:
            bolts[i] = b
    for i in range(plates.size()):
        var pl: Dictionary = plates[i]
        if bool(pl["gone"]) and float(pl["fall_y"]) < H * 0.55:
            var v: float = float(pl["fall_v"]) + 1500.0 * delta
            pl["fall_v"] = v
            pl["fall_y"] = float(pl["fall_y"]) + v * delta
            plates[i] = pl
    if state == "play":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            _finish(false)
            return
        _update_hud()
    elif state == "clear":
        state_t -= delta
        if state_t <= 0.0:
            if board_i + 1 >= BOARDS:
                _finish(true)
            else:
                _load_board(board_i + 1)
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 620.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.9:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    start_game()
    var before: int = bolts_left
    var free_idx: int = -1
    for i in range(bolts.size()):
        var b: Dictionary = bolts[i]
        if not bool(b["removed"]) and not bolt_covered(i):
            free_idx = i
            break
    var removed: bool = false
    if free_idx >= 0:
        removed = remove_bolt(free_idx)
    return {"ok": removed and bolts_left == before - 1 and free_idx >= 0,
        "bolts_left": bolts_left, "free_bolt": free_idx}

func _draw_bolt(p: Vector2, covered: bool, shake: float, spin: float) -> void:
    var off: Vector2 = Vector2.ZERO
    if shake > 0.0:
        off = Vector2(sin(time * 70.0) * 6.0 * shake, 0)
    var c: Vector2 = p + off
    if not covered:
        var pulse: float = 0.5 + 0.5 * sin(time * 4.5)
        ring(c, 33.0 + pulse * 4.0, Color(0.55, 1.0, 0.70, 0.55 + pulse * 0.35), 4.0)
    circ(c + Vector2(0, 4), 25, Color(0, 0, 0, 0.30))
    var body: Color = Color(0.82, 0.85, 0.90) if not covered else Color(0.55, 0.57, 0.62)
    circ(c, 25, body)
    ring(c, 25, Color(0.32, 0.34, 0.40), 4.0)
    circ(c, 17, Color(0.68, 0.71, 0.78) if not covered else Color(0.45, 0.47, 0.52))
    var ang: float = 0.6 + spin * 5.0
    var d1: Vector2 = Vector2(cos(ang), sin(ang)) * 13.0
    var d2: Vector2 = Vector2(cos(ang + PI * 0.5), sin(ang + PI * 0.5)) * 13.0
    draw_line(c - d1, c + d1, Color(0.28, 0.30, 0.36), 6.0)
    draw_line(c - d2, c + d2, Color(0.28, 0.30, 0.36), 6.0)
    circ(c + Vector2(-8, -9), 5, Color(1, 1, 1, 0.75))
    if covered:
        txt("x", c.x + 24, c.y - 16, 26, Color(0.95, 0.42, 0.38), 30)

func _draw_driver(p: Vector2) -> void:
    var tip: Vector2 = p + Vector2(10, -6)
    var shaft_end: Vector2 = tip + Vector2(58, -58)
    draw_line(tip, shaft_end, Color(0.85, 0.88, 0.92), 11.0)
    draw_line(shaft_end, shaft_end + Vector2(52, -52), Color(0.92, 0.38, 0.30), 30.0)
    draw_line(shaft_end + Vector2(8, -8), shaft_end + Vector2(44, -44),
        Color(1, 1, 1, 0.35), 8.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.20, 0.16, 0.30), Color(0.34, 0.26, 0.40))
    # pegboard wall
    var wall := Rect2(30, top_pad + 56, W - 60, H - top_pad - 300)
    rr(wall, Color(0.42, 0.32, 0.24), 20)
    rr_outline(wall, Color(0.60, 0.46, 0.32), 20, 5)
    var gx: int = 0
    while gx < 13:
        var gy: int = 0
        while gy < 17:
            circ(Vector2(wall.position.x + 34.0 + float(gx) * 52.0,
                wall.position.y + 34.0 + float(gy) * 52.0), 4,
                Color(0, 0, 0, 0.28))
            gy += 1
        gx += 1
    # hanging tools silhouettes
    draw_line(Vector2(74, top_pad + 92), Vector2(74, top_pad + 168),
        Color(0.85, 0.88, 0.92, 0.8), 9.0)
    rr(Rect2(58, top_pad + 162, 32, 52), Color(0.92, 0.38, 0.30, 0.9), 10)
    ring(Vector2(W - 74, top_pad + 112), 20, Color(0.85, 0.88, 0.92, 0.8), 9.0)
    draw_line(Vector2(W - 74, top_pad + 130), Vector2(W - 74, top_pad + 196),
        Color(0.85, 0.88, 0.92, 0.8), 10.0)
    txt("BOARD %d OF %d" % [board_i + 1, BOARDS], W * 0.5, top_pad + 48,
        34, Color(0.99, 0.85, 0.50), 420)
    var tfrac: float = clampf(time_left / TIME_LIMIT, 0.0, 1.0)
    rr(Rect2(70, H - 228, W - 140, 16), Color(0, 0, 0, 0.45), 8)
    rr(Rect2(70, H - 228, (W - 140.0) * tfrac, 16),
        Color(0.50, 0.92, 0.65) if time_left > 35.0 else Color(0.95, 0.42, 0.38), 8)
    txt("WORKSHOP TIME  %ds    MOVES %d" % [int(ceil(maxf(time_left, 0.0))), moves],
        W * 0.5, H - 242, 26, Color(1, 1, 1, 0.9), 560)
    # workbench
    rr(Rect2(0, H - 196, W, 196), Color(0.36, 0.24, 0.15), 0)
    rr(Rect2(0, H - 196, W, 24), Color(0.55, 0.38, 0.22), 0)
    for i in range(5):
        draw_line(Vector2(60.0 + float(i) * 150.0, H - 164),
            Vector2(60.0 + float(i) * 150.0, H - 126), Color(0, 0, 0, 0.18), 5.0)
    # plates bottom-to-top so overlaps read correctly
    for i in range(plates.size()):
        var pl: Dictionary = plates[i]
        var r: Rect2 = _plate_rect_px(pl)
        if r.position.y > H:
            continue
        var col: Color = pl["col"]
        var alpha: float = 1.0
        if bool(pl["gone"]):
            alpha = clampf(1.0 - float(pl["fall_y"]) / (H * 0.45), 0.0, 1.0)
        rr(Rect2(r.position.x + 6, r.position.y + 10, r.size.x, r.size.y),
            Color(0, 0, 0, 0.30 * alpha), 22)
        rr(r, Color(col.r, col.g, col.b, alpha), 22)
        rr(Rect2(r.position.x + 14, r.position.y + 12, r.size.x - 28, 34),
            Color(1, 1, 1, 0.20 * alpha), 14)
        rr_outline(r, Color(0.16, 0.14, 0.20, alpha), 22, 4)
        for k in range(4):
            var rx: float = r.position.x + 30.0 + float(k) * (r.size.x - 60.0) / 3.0
            circ(Vector2(rx, r.position.y + r.size.y - 22.0), 5,
                Color(0, 0, 0, 0.22 * alpha))
        txt(String(pl["label"]), r.get_center().x, r.position.y + 40, 27,
            Color(1, 1, 1, 0.95 * alpha), r.size.x - 30.0)
        var left_n: int = _plate_bolts_left(i)
        if not bool(pl["gone"]):
            txt("%d bolts" % left_n, r.get_center().x,
                r.position.y + r.size.y - 14.0, 23,
                Color(1, 1, 1, 0.85 * alpha), 220)
    # bolts on top of plates
    for i in range(bolts.size()):
        var b: Dictionary = bolts[i]
        if bool(b["removed"]):
            if float(b["spin"]) > 0.0:
                var bp: Vector2 = _bolt_px(b) + Vector2(0, -34.0 * (1.0 - float(b["spin"])))
                circ(bp, 14.0 * float(b["spin"]) + 4.0, Color(0.85, 0.88, 0.92, 0.8))
            continue
        var owner: Dictionary = plates[int(b["plate"])]
        if bool(owner["gone"]):
            continue
        _draw_bolt(_bolt_px(b), bolt_covered(i), float(b["shake"]), 0.0)
    if driver_t > 0.0:
        _draw_driver(driver_pos)
    else:
        _draw_driver(Vector2(W - 168, H - 300))
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill := Rect2(50, H - 118, W - 100, 52)
    rr(pill, Color(0.10, 0.08, 0.20, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Green ring = free bolt. Red x = covered, leave it!"
    txt(line, W * 0.5, H - 84, 25, Color.WHITE, W - 130.0)

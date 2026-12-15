extends "res://scripts/game_base.gd"
## Pin Pull Puzzle House — portrait 720x1280. A little hero is trapped
## in a puzzle house of chambers holding water, lava and treasure.
## Pull the pins in a safe order: drain the lava before you let the
## water (or the treasure) through, or the hero gets splashed and you
## lose a heart. Clear all 3 houses to win; 3 hearts total.

const LEVELS: int = 3
const START_HEARTS: int = 3
const TIME_LIMIT: float = 300.0

var level_i: int = 0
var hearts: int = START_HEARTS
var time_left: float = TIME_LIMIT
var state: String = "play"  # play | flow | hazard | clear | over
var state_t: float = 0.0
var pins: Array = []  # {id,label,hint,fx,fy,req,pulled,kind,pull_anim}
var pulled_count: int = 0
var flow_kind: String = ""
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var hero_hop: float = 0.0

func meta() -> Dictionary:
    return {"title": "Pin Pull Puzzle House",
        "tagline": "Pull the right pin first!",
        "howto": ["Tap a pin to pull it out of the house.",
            "Drain lava away before water or treasure flows.",
            "Wrong order splashes the hero and costs a heart.",
            "Solve all 3 houses. You have 3 hearts!"],
        "bg": Color(0.14, 0.20, 0.38), "accent": Color(0.99, 0.78, 0.34),
        "accent2": Color(0.45, 0.85, 0.98)}

func start_game() -> void:
    level_i = 0
    hearts = START_HEARTS
    time_left = TIME_LIMIT
    particles = []
    _load_level(0)
    _update_hud()

func _pin(id: int, label: String, hint: String, fx: float, fy: float,
        req: Array, kind: String) -> Dictionary:
    return {"id": id, "label": label, "hint": hint, "fx": fx, "fy": fy,
        "req": req, "pulled": false, "kind": kind, "pull_anim": 0.0}

func _load_level(i: int) -> void:
    level_i = i
    pulled_count = 0
    flow_kind = ""
    state = "play"
    state_t = 0.0
    hero_hop = 0.0
    pins = []
    if i == 0:
        # Lava hangs over the hero. Drain it, then water, then treasure.
        pins.append(_pin(0, "DRAIN LAVA", "Let the lava out the side chute",
            0.50, 0.335, [], "drain"))
        pins.append(_pin(1, "WATER", "Water is safe once lava is gone",
            0.24, 0.475, [0], "water"))
        pins.append(_pin(2, "TREASURE", "Treasure drops last, onto dry floor",
            0.76, 0.475, [0, 1], "treasure"))
        msg = "House 1: lava hangs over the hero. Think first!"
    elif i == 1:
        # Two lava pools, then cool the rocks, then treasure bridge.
        pins.append(_pin(0, "DRAIN LEFT LAVA", "Empty the left lava pool",
            0.26, 0.315, [], "drain"))
        pins.append(_pin(1, "DRAIN RIGHT LAVA", "Empty the right lava pool too",
            0.74, 0.315, [], "drain"))
        pins.append(_pin(2, "WATER", "Both lava pools must be empty first",
            0.50, 0.465, [0, 1], "water"))
        pins.append(_pin(3, "TREASURE", "Drop treasure after the water",
            0.50, 0.600, [0, 1, 2], "treasure"))
        msg = "House 2: two lava pools this time!"
    else:
        # Drain, cool, drain the second vent, water refill, treasure.
        pins.append(_pin(0, "DRAIN LAVA", "First, drain the top lava",
            0.24, 0.300, [], "drain"))
        pins.append(_pin(1, "COOLING WATER", "Cool the hot rocks below",
            0.76, 0.300, [0], "water"))
        pins.append(_pin(2, "VENT LAVA", "Cooled rocks make the vent safe",
            0.24, 0.455, [0, 1], "drain"))
        pins.append(_pin(3, "DRINKING WATER", "Fresh water for the hero",
            0.76, 0.455, [0, 1, 2], "water"))
        pins.append(_pin(4, "TREASURE", "Treasure last of all",
            0.50, 0.605, [0, 1, 2, 3], "treasure"))
        msg = "House 3: five pins. Read every label!"
    msg_t = 3.4
    _update_hud()

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("HOUSE %d/%d   HEARTS %d   %ds" % [mini(level_i + 1, LEVELS),
        LEVELS, hearts, int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220),
            rng.randf_range(-340, -50)), "t": 0.0, "col": col})

func _pin_pos(d: Dictionary) -> Vector2:
    return Vector2(W * float(d["fx"]), H * float(d["fy"]))

func _pin_rect(d: Dictionary) -> Rect2:
    var p: Vector2 = _pin_pos(d)
    return Rect2(p.x - 118.0, p.y - 30.0, 236.0, 60.0)

func _is_pulled(id: int) -> bool:
    for p in pins:
        var d: Dictionary = p
        if int(d["id"]) == id:
            return bool(d["pulled"])
    return false

func _req_met(d: Dictionary) -> bool:
    var req: Array = d["req"]
    for r in req:
        if not _is_pulled(int(r)):
            return false
    return true

func _kind_pulled(kind: String) -> bool:
    for p in pins:
        var d: Dictionary = p
        if String(d["kind"]) == kind and bool(d["pulled"]):
            return true
    return false

func _all_pulled() -> bool:
    return pulled_count >= pins.size()

func pull_pin(idx: int) -> bool:
    if state != "play":
        return false
    if idx < 0 or idx >= pins.size():
        return false
    var d: Dictionary = pins[idx]
    if bool(d["pulled"]):
        return false
    d["pulled"] = true
    d["pull_anim"] = 0.001
    pins[idx] = d
    flow_kind = String(d["kind"])
    if _req_met(d):
        pulled_count += 1
        state = "flow"
        state_t = 1.05
        _add(60)
        if flow_kind == "drain":
            _sfx("pop", 0.8)
            msg = "Lava draining away safely... +60"
        elif flow_kind == "water":
            _sfx("good")
            hero_hop = 1.0
            msg = "Cool water reaches the hero! +60"
        else:
            _sfx("coin", 1.1)
            hero_hop = 1.0
            msg = "Treasure delivered! +60"
        _burst(_pin_pos(d), Color(0.99, 0.85, 0.45), 14)
    else:
        state = "hazard"
        state_t = 1.5
        hearts -= 1
        _sfx("hurt")
        _sfx("bad", 0.8)
        _burst(_hero_pos(), Color(0.98, 0.48, 0.28), 30)
        if flow_kind == "water":
            msg = "Steam splash! Lava was still there. Heart lost!"
        elif flow_kind == "treasure":
            msg = "Treasure crashed into danger! Heart lost!"
        else:
            msg = "Wrong order - lava splashed the hero! Heart lost!"
        _update_hud()
    msg_t = 2.6
    return true

func _hero_pos() -> Vector2:
    return Vector2(W * 0.5, H * 0.745)

func _after_flow() -> void:
    if _all_pulled():
        state = "clear"
        state_t = 1.6
        _add(200 + hearts * 25)
        _sfx("power")
        _burst(_hero_pos() + Vector2(0, -60), Color(0.55, 0.95, 0.65), 34)
        msg = "House %d solved! Hero has water and treasure!" % (level_i + 1)
        msg_t = 2.6
    else:
        state = "play"
        flow_kind = ""
        msg = "Safe. Which pin is next?"
        msg_t = 2.0
    _update_hud()

func _after_hazard() -> void:
    if hearts <= 0:
        _finish(false)
    else:
        var keep_msg: String = "House reset. Hearts left: %d" % hearts
        _load_level(level_i)
        msg = keep_msg
        msg_t = 2.6
    _update_hud()

func _finish(won: bool) -> void:
    state = "over"
    _update_hud()
    if ctx == null:
        return
    if won:
        _add(int(time_left))
        ctx.end_game(true, "ALL 3 HOUSES SOLVED!")
    else:
        ctx.end_game(false, "THE HERO NEEDS A REST - HOUSE %d" % (level_i + 1))

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    for i in range(pins.size()):
        var d: Dictionary = pins[i]
        if bool(d["pulled"]):
            continue
        if _pin_rect(d).has_point(p):
            return pull_pin(i)
    _sfx("ui", 0.7)
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if hero_hop > 0.0:
        hero_hop = maxf(0.0, hero_hop - delta * 1.4)
    for i in range(pins.size()):
        var d: Dictionary = pins[i]
        var pa: float = float(d["pull_anim"])
        if pa > 0.0 and pa < 1.0:
            d["pull_anim"] = minf(1.0, pa + delta * 2.2)
            pins[i] = d
    if state == "play" or state == "flow":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            _finish(false)
            return
        _update_hud()
    if state == "flow" or state == "hazard" or state == "clear":
        state_t -= delta
        if state_t <= 0.0:
            if state == "flow":
                _after_flow()
            elif state == "hazard":
                _after_hazard()
            else:
                if level_i + 1 >= LEVELS:
                    _finish(true)
                else:
                    _load_level(level_i + 1)
    var kept: Array = []
    for p in particles:
        var d2: Dictionary = p
        d2["t"] = float(d2["t"]) + delta
        var vel: Vector2 = d2["vel"]
        vel.y += 640.0 * delta
        d2["vel"] = vel
        var pos: Vector2 = d2["pos"]
        d2["pos"] = pos + vel * delta
        if float(d2["t"]) < 1.0:
            kept.append(d2)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    start_game()
    var first_ok: bool = pull_pin(0)
    var safe1: bool = state == "flow" and hearts == START_HEARTS and pulled_count == 1
    state = "play"
    var second_ok: bool = pull_pin(1)
    var safe2: bool = state == "flow" and hearts == START_HEARTS and pulled_count == 2
    return {"ok": first_ok and second_ok and safe1 and safe2,
        "pulled": pulled_count, "hearts": hearts, "level": level_i + 1}

func _draw_pool(rect: Rect2, col: Color, col2: Color, label: String) -> void:
    rr(rect, Color(0.10, 0.13, 0.26, 0.55), 14)
    var lvl: Rect2 = Rect2(rect.position.x + 6, rect.position.y + rect.size.y * 0.30,
        rect.size.x - 12, rect.size.y * 0.64)
    rr(lvl, col, 10)
    for i in range(4):
        var bx: float = lvl.position.x + 24.0 + float(i) * (lvl.size.x - 48.0) / 3.0
        var by: float = lvl.position.y + 16.0 + sin(time * 3.0 + float(i) * 1.7) * 5.0
        circ(Vector2(bx, by), 8.0 + float(i % 2) * 3.0, col2)
    rr_outline(rect, Color(1, 1, 1, 0.55), 14, 3)
    txt(label, rect.get_center().x, rect.position.y + 30, 24, Color.WHITE, rect.size.x)

func _draw_hero(p: Vector2) -> void:
    var hop: float = sin(hero_hop * PI) * 26.0 if hero_hop > 0.0 else 0.0
    var base: Vector2 = p + Vector2(0, -hop)
    circ(base + Vector2(0, -52), 21, Color(0.96, 0.78, 0.62))
    rr(Rect2(base.x - 24, base.y - 84, 48, 18), Color(0.30, 0.62, 0.92), 8)
    rr(Rect2(base.x - 30, base.y - 70, 60, 10), Color(0.22, 0.48, 0.78), 5)
    circ(base + Vector2(-7, -54), 3.5, Color(0.12, 0.12, 0.18))
    circ(base + Vector2(7, -54), 3.5, Color(0.12, 0.12, 0.18))
    draw_arc(base + Vector2(0, -44), 9, 0.15 * PI, 0.85 * PI, 16,
        Color(0.55, 0.30, 0.20), 3.0, true)
    draw_line(base + Vector2(0, -32), base + Vector2(0, 22),
        Color(0.30, 0.72, 0.48), 24.0)
    draw_line(base + Vector2(0, 22), base + Vector2(-17, 58),
        Color(0.28, 0.32, 0.52), 13.0)
    draw_line(base + Vector2(0, 22), base + Vector2(17, 58),
        Color(0.28, 0.32, 0.52), 13.0)
    var wave: float = sin(time * 5.0) * 9.0
    draw_line(base + Vector2(0, -20), base + Vector2(36, -52 + wave),
        Color(0.30, 0.72, 0.48), 11.0)
    draw_line(base + Vector2(0, -20), base + Vector2(-36, -6),
        Color(0.30, 0.72, 0.48), 11.0)
    txt("HERO", base.x, base.y + 92, 24, Color(1, 1, 1, 0.9), 120)

func _draw_chest(p: Vector2, open_amt: float) -> void:
    rr(Rect2(p.x - 46, p.y - 8, 92, 52), Color(0.55, 0.36, 0.18), 10)
    rr(Rect2(p.x - 46, p.y - 8 - open_amt * 26.0, 92, 26),
        Color(0.72, 0.48, 0.24), 12)
    for i in range(5):
        circ(p + Vector2(-30.0 + float(i) * 15.0, -14.0 - open_amt * 10.0),
            9, Color(0.99, 0.82, 0.34))
    rr(Rect2(p.x - 10, p.y + 6, 20, 24), Color(0.99, 0.82, 0.34), 5)
    circ(p + Vector2(0, 17), 5, Color(0.45, 0.32, 0.10))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.13, 0.20, 0.40), Color(0.30, 0.42, 0.62))
    for i in range(26):
        var sx: float = float((i * 173) % 700) + 10.0
        var sy: float = top_pad + 18.0 + float((i * 97) % 150)
        circ(Vector2(sx, sy), 2.5, Color(1, 1, 1, 0.65))
    circ(Vector2(76, top_pad + 58), 30, Color(0.96, 0.94, 0.84))
    circ(Vector2(64, top_pad + 50), 26, Color(0.13, 0.20, 0.40))
    # house shell
    var house := Rect2(46, top_pad + 108, W - 92, H - top_pad - 268)
    rr(Rect2(house.position.x - 8, house.position.y + 10, house.size.x + 16,
        house.size.y), Color(0, 0, 0, 0.30), 26)
    rr(house, Color(0.94, 0.88, 0.76), 24)
    var roof := PackedVector2Array([Vector2(house.position.x - 26, house.position.y + 16),
        Vector2(W * 0.5, house.position.y - 74),
        Vector2(house.position.x + house.size.x + 26, house.position.y + 16)])
    draw_colored_polygon(roof, Color(0.78, 0.36, 0.30))
    for i in range(6):
        var rx: float = house.position.x + 40.0 + float(i) * 104.0
        draw_line(Vector2(rx, house.position.y + 8), Vector2(W * 0.5, house.position.y - 66),
            Color(0, 0, 0, 0.14), 4.0)
    txt("HOUSE %d" % (level_i + 1), W * 0.5, house.position.y + 44, 32,
        Color(0.42, 0.28, 0.16), 300)
    # chambers: lava top, water/treasure mid, hero room bottom
    var lava_gone: bool = _kind_pulled("drain") and state != "hazard"
    var water_in: bool = _kind_pulled("water") and state != "hazard"
    var treasure_in: bool = _kind_pulled("treasure") and state != "hazard"
    var flow_frac: float = 1.0
    if state == "flow":
        flow_frac = clampf(1.0 - state_t / 1.05, 0.0, 1.0)
    if level_i == 1:
        var left_gone: bool = _is_pulled(0)
        var right_gone: bool = _is_pulled(1)
        if not left_gone:
            _draw_pool(Rect2(76, H * 0.235, 262, 96), Color(0.96, 0.46, 0.22),
                Color(0.99, 0.72, 0.30), "LAVA")
        else:
            txt("drained", 207, H * 0.235 + 58, 24, Color(0.55, 0.45, 0.35), 240)
        if not right_gone:
            _draw_pool(Rect2(W - 338, H * 0.235, 262, 96), Color(0.96, 0.46, 0.22),
                Color(0.99, 0.72, 0.30), "LAVA")
        else:
            txt("drained", W - 207, H * 0.235 + 58, 24, Color(0.55, 0.45, 0.35), 240)
    else:
        if not lava_gone:
            _draw_pool(Rect2(96, H * 0.230, W - 192, 100), Color(0.96, 0.46, 0.22),
                Color(0.99, 0.72, 0.30), "LAVA - DRAIN IT FIRST")
        else:
            rr(Rect2(96, H * 0.230, W - 192, 100), Color(0.86, 0.80, 0.68), 14)
            txt("lava drained away", W * 0.5, H * 0.230 + 60, 26,
                Color(0.55, 0.45, 0.35), 420)
    _draw_pool(Rect2(76, H * 0.385, 250, 92), Color(0.30, 0.68, 0.98),
        Color(0.70, 0.90, 1.0), "WATER")
    rr(Rect2(W - 326, H * 0.385, 250, 92), Color(0.24, 0.20, 0.34, 0.85), 14)
    rr_outline(Rect2(W - 326, H * 0.385, 250, 92), Color(1, 1, 1, 0.5), 14, 3)
    txt("TREASURE", W - 201, H * 0.385 + 30, 24, Color(0.99, 0.85, 0.45), 240)
    _draw_chest(Vector2(W - 201, H * 0.385 + 58), 0.0)
    # hero room
    var room := Rect2(76, H * 0.655, W - 152, H * 0.175)
    rr(room, Color(0.98, 0.94, 0.84), 16)
    rr_outline(room, Color(0.72, 0.60, 0.42), 16, 4)
    if water_in:
        var wh: float = room.size.y * 0.34 * (flow_frac if flow_kind == "water" else 1.0)
        rr(Rect2(room.position.x + 6, room.position.y + room.size.y - wh - 6,
            room.size.x - 12, wh), Color(0.35, 0.72, 0.98, 0.75), 12)
    if state == "hazard":
        rr(Rect2(room.position.x + 6, room.position.y + room.size.y * 0.45,
            room.size.x - 12, room.size.y * 0.5), Color(0.96, 0.46, 0.22, 0.80), 12)
        txt("SPLASH!", W * 0.5, room.position.y + 48, 44, Color(0.85, 0.22, 0.16), 360)
    _draw_hero(_hero_pos())
    if treasure_in:
        _draw_chest(Vector2(W * 0.5 + 168, H * 0.745 + 34), 1.0)
    if water_in:
        circ(Vector2(W * 0.5 - 168, H * 0.745 + 40), 26, Color(0.35, 0.72, 0.98, 0.8))
        txt("H2O", W * 0.5 - 168, H * 0.745 + 49, 24, Color.WHITE, 80)
    # flow streams
    if state == "flow":
        var sc: Color = Color(0.35, 0.72, 0.98)
        if flow_kind == "drain":
            sc = Color(0.96, 0.46, 0.22)
        elif flow_kind == "treasure":
            sc = Color(0.99, 0.82, 0.34)
        for i in range(7):
            var fy: float = H * 0.36 + float(i) * 52.0 + sin(time * 10.0 + float(i)) * 4.0
            if fy < H * 0.66:
                circ(Vector2(W * 0.5 + sin(float(i) * 2.1) * 16.0, fy),
                    9.0 * flow_frac + 3.0, sc)
    # pins
    for i in range(pins.size()):
        var d: Dictionary = pins[i]
        var p: Vector2 = _pin_pos(d)
        var pulled: bool = bool(d["pulled"])
        var slide: float = float(d["pull_anim"]) * 190.0
        var bar := Rect2(p.x - 104.0 + slide, p.y - 13.0, 208.0, 26.0)
        var bar_col: Color = Color(0.99, 0.78, 0.34)
        if pulled:
            bar_col = Color(0.75, 0.72, 0.66, 0.55)
        rr(Rect2(bar.position.x, bar.position.y + 4, bar.size.x, bar.size.y),
            Color(0, 0, 0, 0.25), 13)
        rr(bar, bar_col, 13)
        rr_outline(bar, Color(0.55, 0.38, 0.12), 13, 3)
        circ(Vector2(bar.position.x + bar.size.x + 4, p.y), 24, Color(0.90, 0.36, 0.32))
        ring(Vector2(bar.position.x + bar.size.x + 4, p.y), 24,
            Color(0.55, 0.18, 0.16), 4.0)
        if not pulled:
            var pulse: float = 0.5 + 0.5 * sin(time * 4.0 + float(i))
            ring(p, 34.0 + pulse * 5.0, Color(1, 1, 1, 0.35 + pulse * 0.3), 3.0)
            txt(String(d["label"]), p.x, p.y - 26, 25, Color(0.30, 0.22, 0.12), 300)
            txt(String(d["hint"]), p.x, p.y + 48, 21, Color(0.45, 0.38, 0.28), 330)
        else:
            txt("pulled", p.x, p.y + 8, 22, Color(0.55, 0.50, 0.42), 160)
    # hearts
    for i in range(START_HEARTS):
        var hp: Vector2 = Vector2(52.0 + float(i) * 46.0, top_pad + 66.0)
        var hc: Color = Color(0.95, 0.36, 0.42) if i < hearts else Color(1, 1, 1, 0.28)
        circ(hp + Vector2(-9, -4), 11, hc)
        circ(hp + Vector2(9, -4), 11, hc)
        var tri := PackedVector2Array([hp + Vector2(-18, 0), hp + Vector2(18, 0),
            hp + Vector2(0, 24)])
        draw_colored_polygon(tri, hc)
    var tfrac: float = clampf(time_left / TIME_LIMIT, 0.0, 1.0)
    rr(Rect2(W - 262, top_pad + 50, 210, 16), Color(0, 0, 0, 0.4), 8)
    rr(Rect2(W - 262, top_pad + 50, 210.0 * tfrac, 16),
        Color(0.45, 0.90, 0.80) if time_left > 40.0 else Color(0.95, 0.42, 0.38), 8)
    for p2 in particles:
        var pd: Dictionary = p2
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var alpha: float = 1.0 - float(pd["t"])
        circ(ppos, 6.0 * alpha + 2.0, Color(pcol.r, pcol.g, pcol.b, alpha))
    var pill := Rect2(50, H - 118, W - 100, 52)
    rr(pill, Color(0.08, 0.12, 0.30, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Lava first, water next, treasure last."
    txt(line, W * 0.5, H - 84, 25, Color.WHITE, W - 130.0)

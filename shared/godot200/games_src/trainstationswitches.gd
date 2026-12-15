extends "res://scripts/game_base.gd"
## Train Station Switches — landscape routing puzzle. Trains roll in
## from the left; tap the three junction switches to route each train
## to its matching numbered platform. Switch A picks the upper or
## lower pair, switches B and C pick within each pair, so every
## platform is reachable. Deliver 12 trains; 3 wrong platforms loses.

const QUOTA: int = 12
const MAX_WRONG: int = 3
const PLAT_COLS: Array = [Color(0.95, 0.42, 0.38), Color(0.40, 0.72, 0.98),
    Color(0.45, 0.88, 0.50), Color(0.99, 0.78, 0.32)]

var trains: Array = []       # {pos, target, stage, speed, dir}
var switches: Array = [false, false, false]  # A: false=upper true=lower; B/C pick 2nd
var delivered: int = 0
var wrong: int = 0
var spawn_t: float = 0.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var switch_flash: int = -1
var flash_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Train Station Switches",
        "tagline": "Flip the switches, route every train home!",
        "howto": ["Trains enter from the left, numbered 1-4.",
            "Tap a switch circle to flip its direction.",
            "Route each train to its matching platform.",
            "Deliver 12 trains. 3 wrong platforms loses!"],
        "bg": Color(0.16, 0.30, 0.24), "accent": Color(0.99, 0.80, 0.35),
        "accent2": Color(0.50, 0.90, 0.95)}

func start_game() -> void:
    trains = []
    switches = [false, false, false]
    delivered = 0
    wrong = 0
    spawn_t = 2.2
    state = "play"
    particles = []
    switch_flash = -1
    flash_t = 0.0
    _spawn_train(rng.randi_range(0, 3))
    msg = "Tap switches to route the train to its platform!"
    msg_t = 3.2
    _update_hud()

func _mid_y() -> float:
    return H * 0.55

func _plat_y(i: int) -> float:
    return H * (0.30 + float(i) * 0.17)

func _switch_pos(i: int) -> Vector2:
    if i == 0:
        return Vector2(W * 0.34, _mid_y())
    if i == 1:
        return Vector2(W * 0.62, (_plat_y(0) + _plat_y(1)) * 0.5)
    return Vector2(W * 0.62, (_plat_y(2) + _plat_y(3)) * 0.5)

func _spawn_train(target: int) -> void:
    var speed: float = clampf(165.0 + float(delivered) * 7.0, 165.0, 245.0)
    trains.append({"pos": Vector2(-90.0, _mid_y()), "target": target,
        "stage": 0, "speed": speed, "dir": Vector2.RIGHT, "branch": -1})

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("DELIVERED %d/%d   HEARTS %d" % [delivered, QUOTA,
            MAX_WRONG - wrong])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220),
            rng.randf_range(-320, -60)), "t": 0.0, "col": col})

func flip_switch(i: int) -> bool:
    if state != "play" or i < 0 or i > 2:
        return false
    switches[i] = not bool(switches[i])
    switch_flash = i
    flash_t = 0.3
    _sfx("tap", 0.9 + float(i) * 0.12)
    return true

func _waypoint(train: Dictionary) -> Vector2:
    var stage: int = int(train["stage"])
    if stage == 0:
        return _switch_pos(0)
    if stage == 1:
        var lower: bool = int(train["branch"]) == 1
        return _switch_pos(2) if lower else _switch_pos(1)
    var plat: int = int(train["branch"])
    return Vector2(W * 0.90, _plat_y(plat))

func _advance_stage(train: Dictionary) -> void:
    var stage: int = int(train["stage"])
    if stage == 0:
        # switch A decides upper pair (0) or lower pair (1)
        train["branch"] = 1 if bool(switches[0]) else 0
        train["stage"] = 1
        _sfx("ui", 1.2)
    elif stage == 1:
        # switch B (upper) or C (lower) decides the exact platform
        if int(train["branch"]) == 0:
            train["branch"] = 1 if bool(switches[1]) else 0
        else:
            train["branch"] = 3 if bool(switches[2]) else 2
        train["stage"] = 2
        _sfx("ui", 1.35)
    else:
        train["stage"] = 3

func _arrive(train: Dictionary) -> void:
    var plat: int = int(train["branch"])
    var target: int = int(train["target"])
    var pos: Vector2 = train["pos"]
    if plat == target:
        delivered += 1
        if ctx != null:
            ctx.add_score(120)
        var col: Color = PLAT_COLS[target]
        _burst(pos, col, 26)
        _sfx("coin", 1.05)
        msg = "Train %d home! %d/%d delivered" % [target + 1, delivered, QUOTA]
        msg_t = 2.2
        _update_hud()
        if delivered >= QUOTA:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.end_game(true, "ALL TRAINS HOME - STATION MASTER!")
    else:
        wrong += 1
        _burst(pos, Color(0.95, 0.40, 0.35), 18)
        _sfx("bad", 0.85)
        msg = "Wrong platform! Train %d went to %d. Hearts %d" % [
            target + 1, plat + 1, MAX_WRONG - wrong]
        msg_t = 2.6
        _update_hud()
        if wrong >= MAX_WRONG:
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "STATION IN CHAOS - %d DELIVERED" % delivered)

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    for i in range(3):
        if p.distance_to(_switch_pos(i)) <= 72.0:
            return flip_switch(i)
    _sfx("ui", 0.7)
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
        if flash_t <= 0.0:
            switch_flash = -1
    if state == "play":
        spawn_t -= delta
        if spawn_t <= 0.0:
            spawn_t = clampf(5.4 - float(delivered) * 0.22, 3.1, 5.4)
            if trains.size() < 4 and delivered + trains.size() < QUOTA + 2:
                _spawn_train(rng.randi_range(0, 3))
                _sfx("pop", 0.85)
        var arrived: Array = []
        for t in trains:
            var train: Dictionary = t
            var pos: Vector2 = train["pos"]
            var wp: Vector2 = _waypoint(train)
            var step: float = float(train["speed"]) * delta
            var new_pos: Vector2 = pos.move_toward(wp, step)
            if new_pos.distance_to(pos) > 0.01:
                train["dir"] = (new_pos - pos).normalized()
            train["pos"] = new_pos
            if new_pos.distance_to(wp) <= 2.0:
                _advance_stage(train)
                if int(train["stage"]) >= 3:
                    arrived.append(train)
        for t in arrived:
            var train2: Dictionary = t
            trains.erase(train2)
            if state == "play":
                _arrive(train2)
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 560.0 * delta
        d["vel"] = vel
        var pos2: Vector2 = d["pos"]
        d["pos"] = pos2 + vel * delta
        if float(d["t"]) < 0.95:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    # one train, switches set to its correct route, run it home
    trains = []
    spawn_t = 999.0
    var target: int = 2
    switches = [target >= 2, target == 1, target == 3]
    _spawn_train(target)
    var before: int = delivered
    var steps: int = 0
    while delivered <= before and steps < 400 and state == "play":
        process_game(0.1)
        steps += 1
    return {"ok": delivered > before, "delivered": delivered, "steps": steps}

func _draw_track(a: Vector2, b: Vector2, active: bool) -> void:
    var col: Color = Color(0.99, 0.85, 0.45) if active else Color(0.62, 0.66, 0.70)
    draw_line(a, b, Color(0.35, 0.28, 0.20), 16.0)
    var dir: Vector2 = (b - a).normalized()
    var perp: Vector2 = Vector2(-dir.y, dir.x)
    draw_line(a + perp * 6.0, b + perp * 6.0, col, 4.0)
    draw_line(a - perp * 6.0, b - perp * 6.0, col, 4.0)
    var length: float = a.distance_to(b)
    var d: float = 18.0
    while d < length - 8.0:
        var c: Vector2 = a + dir * d
        draw_line(c - perp * 11.0, c + perp * 11.0, Color(0.45, 0.34, 0.24), 6.0)
        d += 36.0

func _draw_arrow(from_p: Vector2, to_p: Vector2, col: Color) -> void:
    var dir: Vector2 = (to_p - from_p).normalized()
    var perp: Vector2 = Vector2(-dir.y, dir.x)
    var tip: Vector2 = from_p + dir * 58.0
    var pts: PackedVector2Array = PackedVector2Array([tip,
        from_p + dir * 26.0 + perp * 17.0, from_p + dir * 26.0 - perp * 17.0])
    draw_colored_polygon(pts, col)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.55, 0.78, 0.92), Color(0.78, 0.90, 0.96))
    circ(Vector2(90, top_pad + 24), 32, Color(1.0, 0.92, 0.55))
    rr(Rect2(0, H * 0.20, W, H * 0.80), Color(0.45, 0.72, 0.45), 0)
    rr(Rect2(0, H * 0.20, W, 10), Color(0.55, 0.82, 0.52), 0)
    # distant hills and trees
    for i in range(7):
        var hx: float = 80.0 + float(i) * 185.0
        circ(Vector2(hx, H * 0.20), 62, Color(0.50, 0.76, 0.52, 0.8))
    for i in range(5):
        var tx: float = 120.0 + float(i) * 260.0
        var ty: float = H - 52.0
        rr(Rect2(tx - 6, ty - 34, 12, 36), Color(0.45, 0.32, 0.20), 4)
        circ(Vector2(tx, ty - 58), 30, Color(0.30, 0.62, 0.34))
        circ(Vector2(tx - 22, ty - 40), 20, Color(0.36, 0.68, 0.38))
    var a_pos: Vector2 = _switch_pos(0)
    var b_pos: Vector2 = _switch_pos(1)
    var c_pos: Vector2 = _switch_pos(2)
    # tracks: entry, branches, platform approaches
    _draw_track(Vector2(-10, _mid_y()), a_pos, true)
    _draw_track(a_pos, b_pos, not bool(switches[0]))
    _draw_track(a_pos, c_pos, bool(switches[0]))
    _draw_track(b_pos, Vector2(W * 0.90, _plat_y(0)), not bool(switches[1]))
    _draw_track(b_pos, Vector2(W * 0.90, _plat_y(1)), bool(switches[1]))
    _draw_track(c_pos, Vector2(W * 0.90, _plat_y(2)), not bool(switches[2]))
    _draw_track(c_pos, Vector2(W * 0.90, _plat_y(3)), bool(switches[2]))
    # platforms
    for i in range(4):
        var py: float = _plat_y(i)
        var col: Color = PLAT_COLS[i]
        var rect: Rect2 = Rect2(W * 0.90 - 46, py - 44, 168, 88)
        rr(Rect2(rect.position.x, rect.position.y + 5, rect.size.x, rect.size.y),
            Color(0, 0, 0, 0.22), 14)
        rr(rect, Color(0.96, 0.96, 0.98), 14)
        rr(Rect2(rect.position.x, rect.position.y, rect.size.x, 30), col, 14)
        rr_outline(rect, col, 14, 4)
        txt("PLATFORM %d" % (i + 1), rect.get_center().x, rect.position.y + 22,
            23, Color.WHITE, rect.size.x - 6.0)
        circ(Vector2(rect.get_center().x, py + 18), 21, col)
        txt(str(i + 1), rect.get_center().x, py + 28, 32, Color.WHITE, 44)
    # station sign
    rr(Rect2(36, top_pad + 16, 300, 52), Color(0.20, 0.38, 0.55, 0.95), 12)
    txt("STATION - ROUTE THE TRAINS", 186, top_pad + 50, 24, Color.WHITE, 292)
    # trains (cars trail behind the loco)
    for t in trains:
        var train: Dictionary = t
        var pos: Vector2 = train["pos"]
        var dir: Vector2 = train["dir"]
        var target: int = int(train["target"])
        var col2: Color = PLAT_COLS[target]
        for car in range(2, -1, -1):
            var cp: Vector2 = pos - dir * float(car) * 76.0
            var body: Rect2 = Rect2(cp.x - 36, cp.y - 26, 72, 52)
            rr(Rect2(body.position.x, body.position.y + 4, body.size.x, body.size.y),
                Color(0, 0, 0, 0.25), 12)
            rr(body, col2 if car == 0 else col2.darkened(0.18), 12)
            rr_outline(body, Color(0.15, 0.20, 0.28, 0.7), 12, 3)
            rr(Rect2(cp.x - 26, cp.y - 18, 52, 16), Color(0.85, 0.93, 1.0), 6)
            circ(cp + Vector2(-20, 28), 9, Color(0.22, 0.24, 0.28))
            circ(cp + Vector2(20, 28), 9, Color(0.22, 0.24, 0.28))
            if car == 0:
                circ(cp + Vector2(0, 8), 17, Color.WHITE)
                txt(str(target + 1), cp.x, cp.y + 18, 30, col2.darkened(0.25), 36)
                # steam puffs
                var puff: float = fmod(time * 2.2 + float(target), 1.0)
                circ(cp + Vector2(24, -34 - puff * 26.0), 8.0 + puff * 10.0,
                    Color(1, 1, 1, 0.55 * (1.0 - puff)))
    # switches on top so they are easy to tap and read
    var labels: Array = ["A", "B", "C"]
    for i in range(3):
        var sp: Vector2 = _switch_pos(i)
        var on: bool = bool(switches[i])
        circ(sp + Vector2(0, 4), 46, Color(0, 0, 0, 0.28))
        circ(sp, 46, Color(1.0, 0.94, 0.70) if switch_flash == i else Color(0.98, 0.98, 1.0))
        ring(sp, 46, Color(0.20, 0.38, 0.55), 5.0)
        var dest: Vector2 = Vector2.ZERO
        if i == 0:
            dest = c_pos if on else b_pos
        elif i == 1:
            dest = Vector2(W * 0.90, _plat_y(1 if on else 0))
        else:
            dest = Vector2(W * 0.90, _plat_y(3 if on else 2))
        _draw_arrow(sp, dest, Color(0.92, 0.45, 0.20))
        txt(String(labels[i]), sp.x, sp.y - 52, 28, Color(0.15, 0.30, 0.45), 50)
        var hint: String = ""
        if i == 0:
            hint = "to 3-4" if on else "to 1-2"
        elif i == 1:
            hint = "to 2" if on else "to 1"
        else:
            hint = "to 4" if on else "to 3"
        txt(hint, sp.x, sp.y + 72, 23, Color(0.15, 0.30, 0.45), 110)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(W * 0.5 - 380, top_pad - 64, 760, 48)
    rr(pill, Color(0.12, 0.28, 0.22, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Gold track = current route. Tap A, B, C to flip."
    txt(line, W * 0.5, top_pad - 33, 26, Color.WHITE, 740)

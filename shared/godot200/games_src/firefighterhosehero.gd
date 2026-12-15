extends "res://scripts/game_base.gd"
## Firefighter Hose Hero — landscape aim/arc. Drag to aim the hose
## (dotted arc shows the stream), release to spray. Wind bends the
## water and changes after every shot. Douse every fire in three
## buildings before the clock or the water tank runs dry.

const ROUNDS: int = 3
const GRAVITY: float = 880.0
const SHOT_WATER: float = 9.0
const DROPLETS: int = 72

var round_i: int = 0
var fires: Array = []        # {col, row, hp, alive}
var droplets: Array = []     # {pos, vel, t}
var particles: Array = []    # steam/sparks {pos, vel, t, col}
var water: float = 100.0
var time_left: float = 240.0
var wind: float = 0.0        # horizontal acceleration on droplets
var aiming: bool = false
var aim_pos: Vector2 = Vector2.ZERO
var shots: int = 0
var doused: int = 0
var state: String = "play"
var state_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var spray_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Firefighter Hose Hero",
        "tagline": "Aim the arc, mind the wind, douse the flames!",
        "howto": ["Drag anywhere to aim the water arc.",
            "Release to spray. Wind bends the stream!",
            "Soak every burning window to put it out.",
            "Three buildings. Watch water and time!"],
        "bg": Color(0.14, 0.18, 0.34), "accent": Color(0.98, 0.55, 0.25),
        "accent2": Color(0.45, 0.80, 0.98)}

func start_game() -> void:
    round_i = 0
    water = 100.0
    time_left = 240.0
    shots = 0
    doused = 0
    droplets = []
    particles = []
    aiming = false
    spray_t = 0.0
    state = "play"
    _new_wind()
    _load_round()
    msg = "Building 1 - drag to aim, release to spray!"
    msg_t = 3.2
    _update_hud()

func _building_rect() -> Rect2:
    return Rect2(W * 0.56, top_pad + 96.0, W * 0.38, H - top_pad - 170.0)

func _window_rect(col: int, row: int) -> Rect2:
    var b: Rect2 = _building_rect()
    var cw: float = b.size.x / 3.0
    var ch: float = b.size.y / 3.0
    return Rect2(b.position.x + float(col) * cw + cw * 0.18,
        b.position.y + float(row) * ch + ch * 0.16, cw * 0.64, ch * 0.62)

func _nozzle() -> Vector2:
    return Vector2(238.0, H - 148.0)

func _load_round() -> void:
    fires = []
    var count: int = 4 + round_i
    var spots: Array = []
    for row in range(3):
        for col in range(3):
            spots.append([col, row])
    spots.shuffle()
    for i in range(count):
        var s: Array = spots[i]
        fires.append({"col": int(s[0]), "row": int(s[1]), "hp": 1.0, "alive": true})
    state = "play"
    _update_hud()

func _new_wind() -> void:
    wind = rng.randf_range(-190.0, 190.0)
    if absf(wind) < 45.0:
        wind = 45.0 * signf(wind if wind != 0.0 else 1.0)

func _fires_alive() -> int:
    var n: int = 0
    for f in fires:
        var d: Dictionary = f
        if bool(d["alive"]):
            n += 1
    return n

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("BUILDING %d/%d   FIRES %d   WATER %d%%   %ds" % [
            round_i + 1, ROUNDS, _fires_alive(), int(water),
            int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int, up: float = -260.0) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-180, 180),
            rng.randf_range(up, -40.0)), "t": 0.0, "col": col})

func _aim_velocity() -> Vector2:
    var v: Vector2 = (aim_pos - _nozzle()) * 1.55
    var speed: float = clampf(v.length(), 420.0, 1180.0)
    if v.length() < 1.0:
        v = Vector2(0.8, -0.6)
    v = v.normalized() * speed
    v.x = maxf(v.x, 180.0)
    v.y = minf(v.y, -140.0)
    return v

func fire_shot(vel: Vector2) -> bool:
    if state != "play" or water < SHOT_WATER:
        return false
    water -= SHOT_WATER
    shots += 1
    spray_t = 0.55
    for i in range(DROPLETS):
        var spread: Vector2 = Vector2(rng.randf_range(-26, 26),
            rng.randf_range(-26, 26))
        droplets.append({"pos": _nozzle(), "vel": vel + spread,
            "t": -float(i) * 0.006})
    _sfx("jump", 0.7)
    _update_hud()
    return true

func _release_shot() -> void:
    if fire_shot(_aim_velocity()):
        _new_wind()
        msg = "Wind shifted! Check the arrow."
        msg_t = 1.8
    elif water < SHOT_WATER:
        msg = "Tank empty!"
        msg_t = 2.0
        _sfx("bad", 0.8)

func _douse_check() -> void:
    if state != "play" or _fires_alive() > 0:
        return
    if ctx != null:
        ctx.add_score(250)
    round_i += 1
    if round_i >= ROUNDS:
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.end_game(true, "ALL BUILDINGS SAVED - HOSE HERO!")
    else:
        state = "pause"
        state_t = 1.6
        water = minf(100.0, water + 42.0)
        _sfx("good")
        msg = "Building saved! Tank topped up. Next one..."
        msg_t = 2.4
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if spray_t > 0.0:
        spray_t -= delta
    if state == "play" or state == "pause":
        time_left -= delta
        if time_left <= 0.0 and state == "play":
            time_left = 0.0
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "TIME UP - %d FIRES STILL BURNING" % _fires_alive())
    if state == "pause":
        state_t -= delta
        if state_t <= 0.0:
            _load_round()
            msg = "Building %d - %d fires to douse!" % [round_i + 1, _fires_alive()]
            msg_t = 2.4
    # droplet physics: gravity + wind, hit test vs fire windows
    var kept_d: Array = []
    for dr in droplets:
        var d: Dictionary = dr
        d["t"] = float(d["t"]) + delta
        if float(d["t"]) < 0.0:
            kept_d.append(d)
            continue
        var vel: Vector2 = d["vel"]
        vel.y += GRAVITY * delta
        vel.x += wind * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        pos += vel * delta
        d["pos"] = pos
        var consumed: bool = false
        for f in fires:
            var fire: Dictionary = f
            if not bool(fire["alive"]):
                continue
            var rect: Rect2 = _window_rect(int(fire["col"]), int(fire["row"]))
            if rect.grow(14.0).has_point(pos):
                fire["hp"] = float(fire["hp"]) - 0.085
                consumed = true
                if float(fire["hp"]) <= 0.0:
                    fire["alive"] = false
                    doused += 1
                    if ctx != null:
                        ctx.add_score(100)
                    _burst(rect.get_center(), Color(0.92, 0.96, 1.0), 24, -180.0)
                    _sfx("coin", 1.1)
                    msg = "Fire out! %d left" % _fires_alive()
                    msg_t = 1.8
                    _update_hud()
                _save_fire(fire)
                break
        if not consumed and pos.y < H - 60.0 and pos.x < W + 40.0 and float(d["t"]) < 3.0:
            kept_d.append(d)
    droplets = kept_d
    if state == "play":
        _douse_check()
        if state == "play" and water < SHOT_WATER and droplets.is_empty() \
                and _fires_alive() > 0:
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "TANK DRY - %d FIRES STILL BURNING" % _fires_alive())
        _update_hud()
    var kept: Array = []
    for p in particles:
        var pd: Dictionary = p
        pd["t"] = float(pd["t"]) + delta
        var vel2: Vector2 = pd["vel"]
        vel2.y -= 120.0 * delta
        pd["vel"] = vel2
        var pos2: Vector2 = pd["pos"]
        pd["pos"] = pos2 + vel2 * delta
        if float(pd["t"]) < 1.1:
            kept.append(pd)
    particles = kept
    queue_redraw()

func _save_fire(fire: Dictionary) -> void:
    for i in range(fires.size()):
        var d: Dictionary = fires[i]
        if int(d["col"]) == int(fire["col"]) and int(d["row"]) == int(fire["row"]):
            fires[i] = fire
            return

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        aiming = true
        aim_pos = press_pos(event)
        _sfx("ui", 1.1)
    elif event is InputEventScreenDrag and aiming:
        aim_pos = press_pos(event)
    elif is_release(event) and aiming:
        aim_pos = press_pos(event)
        aiming = false
        _release_shot()

func smoke_exercise() -> Dictionary:
    # brute-force an arc that lands in a burning window, then spray it
    wind = 0.0
    water = 100.0
    var target_rect: Rect2 = Rect2()
    var hp_before: float = 0.0
    for f in fires:
        var d: Dictionary = f
        if bool(d["alive"]):
            target_rect = _window_rect(int(d["col"]), int(d["row"]))
            hp_before = float(d["hp"])
            break
    var best_vel: Vector2 = Vector2.ZERO
    var found: bool = false
    var angle_deg: float = -72.0
    while angle_deg <= -18.0 and not found:
        var power: float = 500.0
        while power <= 1180.0 and not found:
            var vel: Vector2 = Vector2(cos(deg_to_rad(angle_deg)),
                sin(deg_to_rad(angle_deg))) * power
            var pos: Vector2 = _nozzle()
            var v: Vector2 = vel
            for step in range(90):
                v.y += GRAVITY * 0.033
                pos += v * 0.033
                if target_rect.grow(6.0).has_point(pos):
                    best_vel = vel
                    found = true
                    break
                if pos.y > H:
                    break
            power += 20.0
        angle_deg += 1.5
    if not found:
        return {"ok": false, "reason": "no arc found"}
    var fired: bool = fire_shot(best_vel)
    var steps: int = 0
    while not droplets.is_empty() and steps < 200 and state == "play":
        process_game(0.05)
        steps += 1
    var hp_after: float = hp_before
    for f in fires:
        var d2: Dictionary = f
        var r: Rect2 = _window_rect(int(d2["col"]), int(d2["row"]))
        if r.position == target_rect.position:
            hp_after = float(d2["hp"]) if bool(d2["alive"]) else 0.0
    return {"ok": fired and hp_after < hp_before, "hp_before": hp_before,
        "hp_after": hp_after, "shots": shots}

func _draw_flame(center: Vector2, scale_f: float, seed_i: int) -> void:
    var flick: float = 1.0 + sin(time * 11.0 + float(seed_i) * 1.7) * 0.16
    var hgt: float = 62.0 * scale_f * flick
    var outer: PackedVector2Array = PackedVector2Array([
        center + Vector2(-26, 26) * scale_f,
        center + Vector2(-8, -hgt * 0.55),
        center + Vector2(4, -hgt),
        center + Vector2(14, -hgt * 0.5),
        center + Vector2(26, 26) * scale_f])
    draw_colored_polygon(outer, Color(0.96, 0.45, 0.16))
    var inner: PackedVector2Array = PackedVector2Array([
        center + Vector2(-15, 26) * scale_f,
        center + Vector2(0, -hgt * 0.62),
        center + Vector2(15, 26) * scale_f])
    draw_colored_polygon(inner, Color(0.99, 0.78, 0.28))
    circ(center + Vector2(0, 16) * scale_f, 10.0 * scale_f, Color(1.0, 0.92, 0.55))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.16, 0.22, 0.42), Color(0.42, 0.34, 0.44))
    circ(Vector2(W - 90, top_pad + 26), 30, Color(0.98, 0.85, 0.60, 0.9))
    for i in range(26):
        var sx: float = fmod(float(i) * 173.0, W)
        var sy: float = top_pad + 8.0 + fmod(float(i) * 61.0, 120.0)
        circ(Vector2(sx, sy), 2.5, Color(1, 1, 1, 0.55))
    # street
    rr(Rect2(0, H - 74, W, 74), Color(0.26, 0.27, 0.32), 0)
    var dash_x: float = 20.0
    while dash_x < W - 60.0:
        rr(Rect2(dash_x, H - 40, 52, 8), Color(0.99, 0.85, 0.45, 0.8), 3)
        dash_x += 96.0
    # neighbouring silhouettes
    rr(Rect2(W * 0.34, top_pad + 190, 150, H - top_pad - 264), Color(0.20, 0.24, 0.40), 6)
    rr(Rect2(28, top_pad + 250, 120, H - top_pad - 324), Color(0.20, 0.24, 0.40), 6)
    # main building
    var b: Rect2 = _building_rect()
    rr(Rect2(b.position.x - 14, b.position.y - 26, b.size.x + 28, 30),
        Color(0.45, 0.28, 0.22), 8)
    rr(b, Color(0.72, 0.48, 0.38), 8)
    rr_outline(b, Color(0.45, 0.28, 0.22), 8, 4)
    for row in range(3):
        for col in range(3):
            var rect: Rect2 = _window_rect(col, row)
            rr(rect, Color(0.30, 0.42, 0.58), 8)
            rr_outline(rect, Color(0.92, 0.90, 0.85), 8, 4)
            draw_line(rect.get_center() + Vector2(0, -rect.size.y * 0.5),
                rect.get_center() + Vector2(0, rect.size.y * 0.5),
                Color(0.92, 0.90, 0.85, 0.8), 3.0)
    for i in range(fires.size()):
        var fire: Dictionary = fires[i]
        var rect2: Rect2 = _window_rect(int(fire["col"]), int(fire["row"]))
        if bool(fire["alive"]):
            var hp: float = float(fire["hp"])
            rr(rect2, Color(0.98, 0.60, 0.22, 0.55), 8)
            _draw_flame(rect2.get_center() + Vector2(-rect2.size.x * 0.2, 6),
                0.55 + hp * 0.5, i)
            _draw_flame(rect2.get_center() + Vector2(rect2.size.x * 0.22, 10),
                0.45 + hp * 0.42, i + 7)
            # smoke
            var puff: float = fmod(time * 0.7 + float(i) * 0.31, 1.0)
            circ(rect2.get_center() + Vector2(puff * wind * 0.22,
                -rect2.size.y * 0.6 - puff * 70.0), 13.0 + puff * 17.0,
                Color(0.25, 0.25, 0.30, 0.5 * (1.0 - puff)))
            # hp pips
            rr(Rect2(rect2.position.x, rect2.position.y - 14, rect2.size.x, 8),
                Color(0, 0, 0, 0.4), 4)
            rr(Rect2(rect2.position.x, rect2.position.y - 14,
                rect2.size.x * clampf(hp, 0.0, 1.0), 8), Color(0.98, 0.55, 0.25), 4)
        else:
            rr(rect2, Color(0.35, 0.48, 0.55, 0.85), 8)
            txt("OUT", rect2.get_center().x, rect2.get_center().y + 9, 24,
                Color(0.85, 0.95, 1.0), rect2.size.x)
    # fire truck
    var ty: float = H - 74.0
    rr(Rect2(56, ty - 92, 250, 74), Color(0.88, 0.28, 0.22), 14)
    rr(Rect2(240, ty - 128, 92, 110), Color(0.92, 0.34, 0.26), 14)
    rr(Rect2(256, ty - 116, 60, 42), Color(0.75, 0.88, 0.98), 8)
    rr(Rect2(70, ty - 78, 150, 30), Color(0.96, 0.94, 0.90), 8)
    txt("FIRE", 145, ty - 55, 28, Color(0.85, 0.25, 0.20), 140)
    circ(Vector2(112, ty - 14), 27, Color(0.18, 0.18, 0.22))
    circ(Vector2(112, ty - 14), 12, Color(0.75, 0.78, 0.82))
    circ(Vector2(272, ty - 14), 27, Color(0.18, 0.18, 0.22))
    circ(Vector2(272, ty - 14), 12, Color(0.75, 0.78, 0.82))
    circ(Vector2(286, ty - 140), 11,
        Color(0.98, 0.35, 0.30) if int(time * 3.0) % 2 == 0 else Color(0.55, 0.85, 0.98))
    # firefighter + hose aimed along current arc
    var nozzle: Vector2 = _nozzle()
    var aim_dir: Vector2 = Vector2(0.8, -0.6).normalized()
    if aiming:
        aim_dir = _aim_velocity().normalized()
    var ff: Vector2 = Vector2(196, ty - 96)
    circ(ff + Vector2(0, -34), 17, Color(0.96, 0.78, 0.60))
    rr(Rect2(ff.x - 22, ff.y - 58, 44, 16), Color(0.99, 0.78, 0.25), 7)
    rr(Rect2(ff.x - 16, ff.y - 18, 32, 52), Color(0.30, 0.32, 0.38), 9)
    rr(Rect2(ff.x - 16, ff.y + 2, 32, 10), Color(0.99, 0.85, 0.35), 4)
    draw_line(ff + Vector2(8, -8), nozzle, Color(0.30, 0.32, 0.38), 13.0)
    draw_line(nozzle - aim_dir * 26.0, nozzle + aim_dir * 16.0,
        Color(0.80, 0.62, 0.30), 15.0)
    draw_line(Vector2(120, ty - 40), ff + Vector2(-10, 26), Color(0.92, 0.78, 0.35), 11.0)
    # dotted trajectory while aiming
    if aiming and state == "play":
        var pos: Vector2 = nozzle
        var vel: Vector2 = _aim_velocity()
        for step in range(46):
            vel.y += GRAVITY * 0.045
            vel.x += wind * 0.045
            pos += vel * 0.045
            if step % 2 == 0:
                circ(pos, 6.0, Color(0.65, 0.88, 1.0, 0.9))
            if pos.y > H - 66.0:
                break
        ring(aim_pos, 24, Color(1, 1, 1, 0.85), 4.0)
    # droplets
    for dr in droplets:
        var d: Dictionary = dr
        if float(d["t"]) < 0.0:
            continue
        var ppos: Vector2 = d["pos"]
        circ(ppos, 6.5, Color(0.55, 0.82, 1.0, 0.95))
        circ(ppos + Vector2(-2, -2), 2.5, Color(1, 1, 1, 0.9))
    for p in particles:
        var pd: Dictionary = p
        var pp: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 1.1
        circ(pp, 9.0 * a + 3.0, Color(pcol.r, pcol.g, pcol.b, a * 0.8))
    # wind indicator
    var wind_rect: Rect2 = Rect2(W * 0.5 - 150, top_pad + 18, 300, 54)
    rr(wind_rect, Color(0.10, 0.16, 0.34, 0.92), 14)
    rr_outline(wind_rect, Color(0.65, 0.85, 1.0, 0.8), 14, 3)
    var dir_txt: String = ">>>" if wind > 0.0 else "<<<"
    txt("WIND %s %d" % [dir_txt, int(absf(wind) / 10.0)], W * 0.5,
        top_pad + 54, 30, Color(0.80, 0.92, 1.0), 290)
    # water gauge
    rr(Rect2(56, top_pad + 92, 300, 30), Color(0, 0, 0, 0.45), 12)
    rr(Rect2(56, top_pad + 92, 300.0 * clampf(water / 100.0, 0.0, 1.0), 30),
        Color(0.40, 0.75, 0.98) if water >= 25.0 else Color(0.95, 0.45, 0.38), 12)
    txt("WATER %d%%" % int(water), 206, top_pad + 115, 24, Color.WHITE, 290)
    var pill: Rect2 = Rect2(W * 0.5 - 370, top_pad - 64, 740, 48)
    rr(pill, Color(0.16, 0.12, 0.30, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Drag to aim the dotted arc, release to spray!"
    txt(line, W * 0.5, top_pad - 33, 26, Color.WHITE, 720)

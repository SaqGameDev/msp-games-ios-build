extends "res://scripts/game_base.gd"
## Asteroid Miner Ship — landscape 1280x720. Rotate and thrust your little
## mining ship with the on-screen controls, hold DRILL beside an asteroid
## to pull out ore, then dock at the home station to unload. Deliver 12
## ore to win; slam into rocks at speed and your hull (3 hearts) pays.

const WIN_ORE: int = 12
const CARGO_MAX: int = 4
const START_HEARTS: int = 3
const SHIP_R: float = 24.0
const TIME_LIMIT: float = 260.0

var state: String = "play"  # play | over
var ship_pos: Vector2 = Vector2(300, 360)
var ship_vel: Vector2 = Vector2.ZERO
var ship_ang: float = 0.0
var hearts: int = START_HEARTS
var cargo: int = 0
var delivered: int = 0
var mined_total: int = 0
var time_left: float = TIME_LIMIT
var invuln_t: float = 0.0
var drill_t: float = 0.0
var dock_t: float = 0.0
var shake_t: float = 0.0
var thrusting: bool = false
var drilling: bool = false
var _drill_override: bool = false
var drill_target: Dictionary = {}
var touches: Dictionary = {}   # touch index -> zone name
var asteroids: Array = []      # {pos, vel, r, ore, rot, spin, pts, seed}
var chunks: Array = []         # flying ore {pos, t}
var stars_bg: Array = []       # {pos, r, phase}
var particles: Array = []
var msg: String = ""
var msg_t: float = 0.0
var station_pos: Vector2 = Vector2(148, 348)

func meta() -> Dictionary:
    return {"title": "Asteroid Miner Ship",
        "tagline": "Drill the rocks, haul the ore home!",
        "howto": ["Hold the arrows to rotate, THRUST to fly.",
            "Drift close to an asteroid and hold DRILL for ore.",
            "Cargo holds 4. Dock at the station to unload.",
            "Deliver 12 ore. Fast rock hits cost hull hearts!"],
        "bg": Color(0.03, 0.05, 0.14), "accent": Color(0.45, 0.90, 0.98),
        "accent2": Color(0.99, 0.78, 0.34)}

func start_game() -> void:
    state = "play"
    station_pos = Vector2(148.0, H * 0.48)
    ship_pos = station_pos + Vector2(170.0, 0.0)
    ship_vel = Vector2.ZERO
    ship_ang = 0.0
    hearts = START_HEARTS
    cargo = 0
    delivered = 0
    mined_total = 0
    time_left = TIME_LIMIT
    invuln_t = 1.0
    drill_t = 0.0
    dock_t = 0.0
    shake_t = 0.0
    thrusting = false
    drilling = false
    drill_target = {}
    touches = {}
    chunks = []
    particles = []
    asteroids = []
    var spots: Array = [Vector2(560, 250), Vector2(760, 430), Vector2(980, 230),
        Vector2(1120, 470), Vector2(640, 540), Vector2(920, 560),
        Vector2(1180, 300)]
    for i in range(spots.size()):
        var p: Vector2 = spots[i]
        asteroids.append(_make_asteroid(p, 46.0 + float(i % 3) * 15.0))
    stars_bg = []
    for i2 in range(150):
        stars_bg.append({"pos": Vector2(rng.randf_range(0.0, W),
            rng.randf_range(top_pad, H - 140.0)),
            "r": rng.randf_range(1.0, 3.0), "phase": rng.randf_range(0.0, 6.28)})
    msg = "Fly to a glowing asteroid, slow down and hold DRILL!"
    msg_t = 3.4
    _update_hud()

func _make_asteroid(p: Vector2, r: float) -> Dictionary:
    var pts: Array = []
    var n: int = 11
    for i in range(n):
        var ang: float = TAU * float(i) / float(n)
        var rad: float = r * rng.randf_range(0.74, 1.08)
        pts.append(Vector2(cos(ang), sin(ang)) * rad)
    var drift: float = 12.0 + float(delivered) * 1.6
    return {"pos": p,
        "vel": Vector2(rng.randf_range(-drift, drift),
            rng.randf_range(-drift, drift)),
        "r": r, "ore": rng.randi_range(3, 5), "rot": rng.randf_range(0.0, TAU),
        "spin": rng.randf_range(-0.35, 0.35), "pts": pts,
        "seed": rng.randi_range(1, 9999)}

func _update_hud() -> void:
    if ctx == null:
        return
    var mins: int = int(time_left) / 60
    var secs: int = int(time_left) % 60
    ctx.set_hud("ORE %d/%d   CARGO %d/%d   HULL %d   %d:%02d" % [delivered,
        WIN_ORE, cargo, CARGO_MAX, hearts, mins, secs])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int, speed: float = 240.0) -> void:
    for i in range(n):
        var ang: float = rng.randf_range(0.0, TAU)
        particles.append({"pos": p,
            "vel": Vector2(cos(ang), sin(ang)) * rng.randf_range(speed * 0.3, speed),
            "t": 0.0, "col": col})

func _zone_rects() -> Dictionary:
    return {
        "left": Rect2(22, H - 136, 148, 112),
        "right": Rect2(186, H - 136, 148, 112),
        "drill": Rect2(W - 352, H - 136, 158, 112),
        "thrust": Rect2(W - 178, H - 136, 156, 112)}

func _zone_at(p: Vector2) -> String:
    var zones: Dictionary = _zone_rects()
    for key in zones.keys():
        var rect: Rect2 = zones[key]
        if rect.has_point(p):
            return str(key)
    return ""

func _zone_held(name: String) -> bool:
    for key in touches.keys():
        if str(touches[key]) == name:
            return true
    return false

func handle_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        var t: InputEventScreenTouch = event
        if t.pressed:
            touches[t.index] = _zone_at(t.position)
        else:
            touches.erase(t.index)
    elif event is InputEventScreenDrag:
        var d: InputEventScreenDrag = event
        touches[d.index] = _zone_at(d.position)

func _nearest_ore_rock() -> Dictionary:
    var best: Dictionary = {}
    var best_d: float = 100000.0
    for a in asteroids:
        var ad: Dictionary = a
        if int(ad["ore"]) <= 0:
            continue
        var ap: Vector2 = ad["pos"]
        var dist: float = ship_pos.distance_to(ap)
        if dist < best_d:
            best_d = dist
            best = ad
    return best

func step_mining(delta: float) -> void:
    drilling = false
    drill_target = {}
    if not _zone_held("drill") and not _drill_override:
        drill_t = 0.0
        return
    if cargo + chunks.size() >= CARGO_MAX:
        if msg_t <= 0.0:
            msg = "Cargo full! Dock at the station to unload."
            msg_t = 2.0
        drill_t = 0.0
        return
    var rock: Dictionary = _nearest_ore_rock()
    if rock.is_empty():
        return
    var rp: Vector2 = rock["pos"]
    var reach: float = float(rock["r"]) + 105.0
    if ship_pos.distance_to(rp) > reach:
        if msg_t <= 0.0:
            msg = "Too far to drill - drift closer to a glowing rock."
            msg_t = 1.6
        drill_t = 0.0
        return
    if ship_vel.length() > 270.0:
        if msg_t <= 0.0:
            msg = "Too fast to drill! Ease off the thrust."
            msg_t = 1.6
        drill_t = 0.0
        return
    drilling = true
    drill_target = rock
    drill_t += delta
    if rng.randf() < delta * 22.0:
        var edge: Vector2 = rp + (ship_pos - rp).normalized() * float(rock["r"]) * 0.8
        _burst(edge, Color(0.99, 0.80, 0.42), 3, 170.0)
    if drill_t >= 0.75:
        drill_t = 0.0
        rock["ore"] = int(rock["ore"]) - 1
        mined_total += 1
        var edge2: Vector2 = rp + (ship_pos - rp).normalized() * float(rock["r"]) * 0.85
        chunks.append({"pos": edge2, "t": 0.0})
        _sfx("pop", 1.15)
        _burst(edge2, Color(0.50, 0.95, 0.98), 10, 200.0)
        if int(rock["ore"]) <= 0:
            msg = "That rock is mined out. Find the next glow!"
            msg_t = 2.0
            _respawn_rock(rock)
        _update_hud()

func _respawn_rock(rock: Dictionary) -> void:
    # A fresh ore rock drifts in from the right edge of the field.
    var fresh: Dictionary = _make_asteroid(
        Vector2(W - 90.0, rng.randf_range(200.0, 520.0)),
        rng.randf_range(46.0, 76.0))
    for key in fresh.keys():
        rock[key] = fresh[key]

func step_chunks(delta: float) -> void:
    var kept: Array = []
    for c in chunks:
        var cd: Dictionary = c
        cd["t"] = float(cd["t"]) + delta
        var pos: Vector2 = cd["pos"]
        pos = pos.lerp(ship_pos, minf(delta * 5.5, 1.0))
        cd["pos"] = pos
        if float(cd["t"]) >= 0.45 or pos.distance_to(ship_pos) < 26.0:
            cargo = mini(cargo + 1, CARGO_MAX)
            _add(40)
            _sfx("coin", 1.2)
            _burst(ship_pos, Color(0.50, 0.95, 0.98), 8, 150.0)
            msg = "Ore aboard! Cargo %d/%d." % [cargo, CARGO_MAX]
            msg_t = 1.6
            _update_hud()
        else:
            kept.append(cd)
    chunks = kept

func step_dock(delta: float) -> void:
    if cargo <= 0:
        dock_t = 0.0
        return
    if ship_pos.distance_to(station_pos) > 118.0:
        dock_t = 0.0
        return
    # Magnetic dock: gently settles the ship while unloading.
    ship_vel = ship_vel.lerp(Vector2.ZERO, minf(delta * 2.4, 1.0))
    dock_t += delta
    if dock_t >= 0.38:
        dock_t = 0.0
        cargo -= 1
        delivered += 1
        _add(120)
        _sfx("coin", 0.95 + float(delivered % 5) * 0.07)
        _burst(station_pos + Vector2(56, 0), Color(0.99, 0.82, 0.42), 14, 190.0)
        msg = "Ore delivered! %d of %d banked." % [delivered, WIN_ORE]
        msg_t = 2.0
        _update_hud()
        if delivered >= WIN_ORE and state == "play":
            state = "over"
            _add(hearts * 150 + int(time_left))
            if ctx != null:
                ctx.end_game(true, "FULL HOLD - %d ORE DELIVERED!" % delivered)

func _damage(from_pos: Vector2) -> void:
    if invuln_t > 0.0 or state != "play":
        return
    hearts -= 1
    invuln_t = 1.8
    shake_t = 0.45
    _sfx("hurt", 0.85)
    _burst(ship_pos, Color(0.98, 0.50, 0.36), 26, 300.0)
    var away: Vector2 = (ship_pos - from_pos).normalized()
    ship_vel = away * 300.0
    msg = "Hull breach! %d %s left - slow down near rocks!" % [hearts,
        "heart" if hearts == 1 else "hearts"]
    msg_t = 2.4
    _update_hud()
    if hearts <= 0:
        state = "over"
        if ctx != null:
            ctx.end_game(false, "SHIP WRECKED - %d ORE DELIVERED" % delivered)

func step_ship(delta: float) -> void:
    if _zone_held("left"):
        ship_ang -= 2.7 * delta
    if _zone_held("right"):
        ship_ang += 2.7 * delta
    thrusting = _zone_held("thrust")
    if thrusting:
        ship_vel += Vector2(cos(ship_ang), sin(ship_ang)) * 440.0 * delta
        if rng.randf() < delta * 30.0:
            var tail: Vector2 = ship_pos - Vector2(cos(ship_ang), sin(ship_ang)) * 30.0
            particles.append({"pos": tail,
                "vel": -Vector2(cos(ship_ang), sin(ship_ang)) * 160.0
                    + Vector2(rng.randf_range(-40.0, 40.0),
                        rng.randf_range(-40.0, 40.0)),
                "t": 0.0, "col": Color(0.99, 0.66, 0.32)})
    ship_vel *= maxf(1.0 - delta * 0.32, 0.0)
    if ship_vel.length() > 460.0:
        ship_vel = ship_vel.normalized() * 460.0
    # Substep so a fast ship cannot tunnel through a rock.
    var steps: int = clampi(int(ceil(ship_vel.length() * delta / 9.0)), 1, 14)
    var dt: float = delta / float(steps)
    for s in range(steps):
        ship_pos += ship_vel * dt
        ship_pos.x = clampf(ship_pos.x, 44.0, W - 44.0)
        ship_pos.y = clampf(ship_pos.y, top_pad + 44.0, H - 168.0)
        for a in asteroids:
            var ad: Dictionary = a
            var ap: Vector2 = ad["pos"]
            var min_d: float = float(ad["r"]) * 0.82 + SHIP_R
            var dist: float = ship_pos.distance_to(ap)
            if dist >= min_d or dist < 0.01:
                continue
            var normal: Vector2 = (ship_pos - ap) / dist
            var rel_speed: float = -ship_vel.dot(normal)
            ship_pos = ap + normal * min_d
            if rel_speed > 185.0:
                _damage(ap)
            else:
                # Gentle nudge: mining close is safe, slamming is not.
                ship_vel = ship_vel.slide(normal) + normal * 46.0
            if state != "play":
                return

func process_game(delta: float) -> void:
    time += delta
    delta = minf(delta, 0.05)
    if state != "play":
        return
    if msg_t > 0.0:
        msg_t -= delta
    if invuln_t > 0.0:
        invuln_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    time_left -= delta
    if time_left <= 0.0:
        time_left = 0.0
        state = "over"
        _update_hud()
        if ctx != null:
            ctx.end_game(false, "SHIFT OVER - %d OF %d ORE" % [delivered, WIN_ORE])
        return
    if int(time_left) % 5 == 0:
        _update_hud()
    for a in asteroids:
        var ad: Dictionary = a
        var ap: Vector2 = ad["pos"]
        var av: Vector2 = ad["vel"]
        ap += av * delta
        if ap.x < 330.0 or ap.x > W - 70.0:
            av.x = -av.x
            ap.x = clampf(ap.x, 330.0, W - 70.0)
        if ap.y < top_pad + 80.0 or ap.y > H - 210.0:
            av.y = -av.y
            ap.y = clampf(ap.y, top_pad + 80.0, H - 210.0)
        ad["pos"] = ap
        ad["vel"] = av
        ad["rot"] = float(ad["rot"]) + float(ad["spin"]) * delta
    step_ship(delta)
    if state != "play":
        return
    step_mining(delta)
    step_chunks(delta)
    step_dock(delta)
    var kept: Array = []
    for p in particles:
        var pd: Dictionary = p
        pd["t"] = float(pd["t"]) + delta
        var pos: Vector2 = pd["pos"]
        var vel: Vector2 = pd["vel"]
        pd["pos"] = pos + vel * delta
        if float(pd["t"]) < 0.8:
            kept.append(pd)
    particles = kept

func smoke_exercise() -> Dictionary:
    # 1) Park beside a rock, hold the drill, an ore chunk must fly aboard.
    var rock: Dictionary = asteroids[0]
    rock["ore"] = maxi(int(rock["ore"]), 2)
    var rp: Vector2 = rock["pos"]
    cargo = 0
    chunks = []
    ship_pos = rp + Vector2(float(rock["r"]) + 62.0, 0.0)
    ship_vel = Vector2.ZERO
    ship_ang = PI
    var ore_before: int = int(rock["ore"])
    _drill_override = true
    step_mining(0.8)
    _drill_override = false
    var chunk_ok: bool = int(rock["ore"]) == ore_before - 1 and chunks.size() == 1
    step_chunks(0.6)
    var cargo_ok: bool = cargo == 1
    # 2) Dock at the station with 2 ore: both must bank, no win yet.
    delivered = WIN_ORE - 3
    cargo = 2
    ship_pos = station_pos + Vector2(70.0, 0.0)
    ship_vel = Vector2.ZERO
    step_dock(0.4)
    step_dock(0.4)
    var dock_ok: bool = cargo == 0 and delivered == WIN_ORE - 1 and state == "play"
    # Leave the ship safe for the rest of the smoke run.
    delivered = 0
    ship_pos = station_pos + Vector2(170.0, 0.0)
    ship_vel = Vector2.ZERO
    invuln_t = 2.0
    _update_hud()
    return {"ok": chunk_ok and cargo_ok and dock_ok, "cargo": cargo,
        "delivered": delivered, "mined": mined_total}

func _draw_heart(c: Vector2, s: float, col: Color) -> void:
    circ(c + Vector2(-s * 0.34, -s * 0.18), s * 0.38, col)
    circ(c + Vector2(s * 0.34, -s * 0.18), s * 0.38, col)
    var pts: PackedVector2Array = PackedVector2Array([
        c + Vector2(-s * 0.68, -s * 0.05), c + Vector2(s * 0.68, -s * 0.05),
        c + Vector2(0, s * 0.85)])
    draw_colored_polygon(pts, col)

func _draw_station() -> void:
    var c: Vector2 = station_pos
    var dock_pulse: float = 0.5 + 0.5 * sin(time * 3.0)
    ring(c, 104.0, Color(0.45, 0.90, 0.98, 0.30 + 0.30 * dock_pulse), 4.0)
    ring(c, 118.0, Color(0.45, 0.90, 0.98, 0.14), 3.0)
    # solar wings
    for side in range(2):
        var dir: float = -1.0 if side == 0 else 1.0
        var wing: Rect2 = Rect2(c.x + dir * 58.0 - (64.0 if dir < 0.0 else 0.0),
            c.y - 88.0, 64, 40)
        rr(wing, Color(0.20, 0.38, 0.78), 6)
        for i in range(4):
            draw_line(Vector2(wing.position.x + float(i) * 16.0, wing.position.y),
                Vector2(wing.position.x + float(i) * 16.0,
                    wing.position.y + 40.0), Color(0.55, 0.78, 0.98, 0.7), 2.0)
        draw_line(c + Vector2(dir * 30.0, -40.0),
            Vector2(wing.get_center().x, wing.get_center().y),
            Color(0.75, 0.80, 0.88), 7.0)
    # hub and rotating ring
    circ(c, 58.0, Color(0.32, 0.38, 0.52))
    ring(c, 58.0, Color(0.80, 0.86, 0.96), 6.0)
    circ(c, 38.0, Color(0.20, 0.26, 0.42))
    circ(c, 20.0, Color(0.99, 0.82, 0.42))
    circ(c + Vector2(-6, -6), 7.0, Color(1, 1, 1, 0.9))
    for i2 in range(8):
        var ang: float = time * 0.45 + TAU * float(i2) / 8.0
        var lp: Vector2 = c + Vector2(cos(ang), sin(ang)) * 74.0
        var lit: bool = (i2 + int(time * 2.0)) % 2 == 0
        circ(lp, 7.0, Color(0.55, 0.98, 0.70) if lit else Color(0.30, 0.42, 0.40))
    rr(Rect2(c.x - 46, c.y + 66, 92, 30), Color(0.10, 0.14, 0.30, 0.92), 9)
    txt("DOCK", c.x, c.y + 88.0, 24, Color(0.55, 0.95, 0.98), 120)
    if cargo > 0:
        txt("UNLOAD HERE!", c.x, c.y - 128.0 + sin(time * 4.0) * 5.0, 26,
            Color(0.99, 0.86, 0.44), 260)

func _draw_asteroid(a: Dictionary) -> void:
    var pos: Vector2 = a["pos"]
    var r: float = float(a["r"])
    var rot: float = float(a["rot"])
    var ore: int = int(a["ore"])
    var pts_in: Array = a["pts"]
    var pts: PackedVector2Array = PackedVector2Array()
    for p in pts_in:
        var pv: Vector2 = p
        pts.append(pos + pv.rotated(rot))
    var body: Color = Color(0.42, 0.36, 0.34) if ore > 0 else Color(0.34, 0.33, 0.36)
    draw_colored_polygon(pts, body)
    var inner: PackedVector2Array = PackedVector2Array()
    for p2 in pts_in:
        var pv2: Vector2 = p2
        inner.append(pos + pv2.rotated(rot) * 0.72 + Vector2(-r * 0.10, -r * 0.12))
    draw_colored_polygon(inner, body.lightened(0.16))
    var seed_v: int = int(a["seed"])
    for i in range(4):
        var ang: float = float((seed_v + i * 137) % 360) * PI / 180.0 + rot
        var cp: Vector2 = pos + Vector2(cos(ang), sin(ang)) * r * 0.48
        circ(cp, r * 0.16, body.darkened(0.28))
        ring(cp, r * 0.16, body.lightened(0.22), 2.5)
    # glowing ore crystals, one per remaining ore
    for i2 in range(ore):
        var ang2: float = rot + TAU * float(i2) / 5.0 + 0.5
        var cp2: Vector2 = pos + Vector2(cos(ang2), sin(ang2)) * r * 0.62
        var glow: float = 0.6 + 0.4 * sin(time * 3.4 + float(i2) * 1.8)
        circ(cp2, 15.0, Color(0.40, 0.95, 0.98, 0.30 * glow))
        var cry: PackedVector2Array = PackedVector2Array([
            cp2 + Vector2(0, -15), cp2 + Vector2(9, 2), cp2 + Vector2(4, 13),
            cp2 + Vector2(-5, 13), cp2 + Vector2(-9, 2)])
        draw_colored_polygon(cry, Color(0.45, 0.94, 0.98))
        draw_line(cp2 + Vector2(0, -15), cp2 + Vector2(0, 13),
            Color(1, 1, 1, 0.75), 2.0)
    if ore > 0:
        txt("ORE x%d" % ore, pos.x, pos.y + r + 26.0, 20,
            Color(0.62, 0.96, 0.98, 0.9), 130)

func _draw_ship() -> void:
    var blink: bool = invuln_t > 0.0 and int(time * 10.0) % 2 == 0
    if blink and state == "play":
        return
    var fwd: Vector2 = Vector2(cos(ship_ang), sin(ship_ang))
    var side: Vector2 = Vector2(-fwd.y, fwd.x)
    if thrusting:
        var flame_len: float = 44.0 + sin(time * 34.0) * 12.0
        var flame: PackedVector2Array = PackedVector2Array([
            ship_pos - fwd * 26.0 + side * 11.0,
            ship_pos - fwd * (26.0 + flame_len),
            ship_pos - fwd * 26.0 - side * 11.0])
        draw_colored_polygon(flame, Color(0.99, 0.62, 0.28, 0.92))
        var core: PackedVector2Array = PackedVector2Array([
            ship_pos - fwd * 26.0 + side * 6.0,
            ship_pos - fwd * (26.0 + flame_len * 0.55),
            ship_pos - fwd * 26.0 - side * 6.0])
        draw_colored_polygon(core, Color(0.99, 0.90, 0.52))
    # wings, hull, canopy, drill nose
    for sgn in range(2):
        var dir: float = -1.0 if sgn == 0 else 1.0
        var wing: PackedVector2Array = PackedVector2Array([
            ship_pos - fwd * 4.0 + side * dir * 12.0,
            ship_pos - fwd * 30.0 + side * dir * 34.0,
            ship_pos - fwd * 32.0 + side * dir * 10.0])
        draw_colored_polygon(wing, Color(0.92, 0.46, 0.30))
    var hull: PackedVector2Array = PackedVector2Array([
        ship_pos + fwd * 36.0, ship_pos + side * 17.0 - fwd * 10.0,
        ship_pos - fwd * 28.0 + side * 13.0, ship_pos - fwd * 28.0 - side * 13.0,
        ship_pos - side * 17.0 - fwd * 10.0])
    draw_colored_polygon(hull, Color(0.88, 0.90, 0.96))
    var stripe: PackedVector2Array = PackedVector2Array([
        ship_pos + fwd * 20.0 + side * 12.0, ship_pos + fwd * 20.0 - side * 12.0,
        ship_pos + fwd * 6.0 - side * 15.0, ship_pos + fwd * 6.0 + side * 15.0])
    draw_colored_polygon(stripe, Color(0.30, 0.62, 0.92))
    circ(ship_pos + fwd * 8.0, 11.0, Color(0.42, 0.85, 0.98))
    circ(ship_pos + fwd * 12.0 - side * 3.0, 4.0, Color(1, 1, 1, 0.9))
    var drill_tip: Vector2 = ship_pos + fwd * 52.0
    draw_line(ship_pos + fwd * 34.0, drill_tip, Color(0.99, 0.80, 0.42), 7.0)
    circ(drill_tip, 5.0, Color(0.99, 0.88, 0.52))
    # cargo pips trailing the ship
    for i in range(cargo):
        var cp: Vector2 = ship_pos - fwd * (44.0 + float(i) * 20.0) \
            + side * sin(time * 5.0 + float(i)) * 5.0
        var gem: PackedVector2Array = PackedVector2Array([
            cp + Vector2(0, -10), cp + Vector2(8, 0), cp + Vector2(0, 10),
            cp + Vector2(-8, 0)])
        draw_colored_polygon(gem, Color(0.50, 0.95, 0.98))

func _draw_button(rect: Rect2, label: String, active: bool, col: Color) -> void:
    var bg: Color = Color(col.r, col.g, col.b, 0.88) if active \
        else Color(0.10, 0.14, 0.30, 0.82)
    rr(rect, bg, 20)
    rr_outline(rect, col, 20, 4 if active else 3)
    txt(label, rect.get_center().x, rect.get_center().y + 13.0, 34,
        Color(0.08, 0.10, 0.18) if active else Color.WHITE, rect.size.x - 8.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.02, 0.04, 0.13), Color(0.08, 0.06, 0.22))
    var shake: Vector2 = Vector2.ZERO
    if shake_t > 0.0:
        shake = Vector2(sin(time * 70.0), cos(time * 63.0)) * shake_t * 16.0
    # nebula washes and stars
    circ(Vector2(880, 260) + shake, 240.0, Color(0.36, 0.24, 0.72, 0.16))
    circ(Vector2(430, 500) + shake, 200.0, Color(0.16, 0.48, 0.66, 0.15))
    circ(Vector2(1150, 520) + shake, 170.0, Color(0.72, 0.30, 0.52, 0.13))
    for s in stars_bg:
        var sd: Dictionary = s
        var sp: Vector2 = sd["pos"]
        var tw: float = 0.55 + 0.45 * sin(time * 2.2 + float(sd["phase"]))
        circ(sp + shake, float(sd["r"]), Color(1, 1, 1, 0.75 * tw))
    # ringed planet, upper right of the field
    var planet: Vector2 = Vector2(1086, 196) + shake
    circ(planet, 62.0, Color(0.78, 0.52, 0.86))
    circ(planet + Vector2(-16, -14), 50.0, Color(0.88, 0.66, 0.94, 0.8))
    rr(Rect2(planet.x - 62, planet.y - 12, 124, 15), Color(0.62, 0.38, 0.78, 0.75), 7)
    rr(Rect2(planet.x - 58, planet.y + 16, 116, 12), Color(0.95, 0.78, 0.62, 0.65), 6)
    draw_arc(planet, 96.0, PI * 0.08, PI * 0.92, 40,
        Color(0.99, 0.86, 0.58, 0.85), 9.0, true)
    draw_arc(planet, 96.0, PI * 1.08, PI * 1.92, 40,
        Color(0.99, 0.86, 0.58, 0.45), 9.0, true)
    _draw_station()
    for a in asteroids:
        var ad: Dictionary = a
        _draw_asteroid(ad)
    # drill beam
    if drilling and not drill_target.is_empty():
        var rp: Vector2 = drill_target["pos"]
        var edge: Vector2 = rp + (ship_pos - rp).normalized() \
            * float(drill_target["r"]) * 0.82
        var tip: Vector2 = ship_pos + Vector2(cos(ship_ang), sin(ship_ang)) * 50.0
        draw_line(tip, edge, Color(0.99, 0.86, 0.44, 0.35), 11.0)
        draw_line(tip, edge, Color(1, 0.96, 0.72, 0.95), 4.0)
        circ(edge, 12.0 + sin(time * 30.0) * 4.0, Color(0.99, 0.88, 0.52, 0.8))
        var prog: Rect2 = Rect2(ship_pos.x - 46, ship_pos.y - 62, 92, 14)
        rr(prog, Color(0, 0, 0, 0.55), 7)
        rr(Rect2(prog.position.x, prog.position.y,
            prog.size.x * clampf(drill_t / 0.75, 0.0, 1.0), 14),
            Color(0.50, 0.95, 0.98), 7)
    for c in chunks:
        var cd: Dictionary = c
        var cp: Vector2 = cd["pos"]
        circ(cp, 17.0, Color(0.45, 0.94, 0.98, 0.30))
        var gem: PackedVector2Array = PackedVector2Array([
            cp + Vector2(0, -14), cp + Vector2(10, 0), cp + Vector2(0, 14),
            cp + Vector2(-10, 0)])
        draw_colored_polygon(gem, Color(0.52, 0.96, 0.99))
    _draw_ship()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.8
        circ(ppos, 5.5 * a2 + 1.5, Color(pcol.r, pcol.g, pcol.b, a2))
    # guide arrow: to ore, or home when the hold is full
    if state == "play":
        var goal: Vector2 = station_pos
        var goal_label: String = "DOCK"
        if cargo < CARGO_MAX:
            var rock: Dictionary = _nearest_ore_rock()
            if not rock.is_empty():
                goal = rock["pos"]
                goal_label = "ORE"
        var to_goal: Vector2 = goal - ship_pos
        if to_goal.length() > 170.0:
            var dir: Vector2 = to_goal.normalized()
            var ap: Vector2 = ship_pos + dir * 86.0
            var side: Vector2 = Vector2(-dir.y, dir.x)
            var arrow: PackedVector2Array = PackedVector2Array([
                ap + dir * 22.0, ap + side * 13.0, ap - side * 13.0])
            draw_colored_polygon(arrow, Color(0.99, 0.86, 0.44, 0.85))
            txt(goal_label, ap.x, ap.y - 26.0, 20, Color(0.99, 0.90, 0.60), 110)
    # hearts, delivery progress, cargo pips
    for h in range(maxi(hearts, 0)):
        _draw_heart(Vector2(58.0 + float(h) * 48.0, top_pad + 36.0), 28.0,
            Color(0.97, 0.40, 0.46))
    var bar: Rect2 = Rect2(W * 0.5 - 230.0, top_pad + 18.0, 460.0, 26.0)
    rr(bar, Color(0, 0, 0, 0.5), 13)
    var frac: float = clampf(float(delivered) / float(WIN_ORE), 0.0, 1.0)
    if frac > 0.0:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * frac, 26.0),
            Color(0.45, 0.90, 0.98), 13)
    rr_outline(bar, Color(1, 1, 1, 0.55), 13, 2)
    txt("ORE DELIVERED %d / %d" % [delivered, WIN_ORE], W * 0.5,
        top_pad + 38.0, 22, Color(0.06, 0.12, 0.22), 440)
    for i in range(CARGO_MAX):
        var pip: Vector2 = Vector2(W - 330.0 + float(i) * 44.0, top_pad + 32.0)
        var filled: bool = i < cargo
        var gem2: PackedVector2Array = PackedVector2Array([
            pip + Vector2(0, -15), pip + Vector2(12, 0), pip + Vector2(0, 15),
            pip + Vector2(-12, 0)])
        draw_colored_polygon(gem2,
            Color(0.50, 0.95, 0.98) if filled else Color(1, 1, 1, 0.22))
    txt("CARGO", W - 264.0, top_pad + 66.0, 20, Color(1, 1, 1, 0.75), 180)
    # touch controls
    var zones: Dictionary = _zone_rects()
    var left_r: Rect2 = zones["left"]
    var right_r: Rect2 = zones["right"]
    var drill_r: Rect2 = zones["drill"]
    var thrust_r: Rect2 = zones["thrust"]
    _draw_button(left_r, "< TURN", _zone_held("left"), Color(0.45, 0.90, 0.98))
    _draw_button(right_r, "TURN >", _zone_held("right"), Color(0.45, 0.90, 0.98))
    _draw_button(drill_r, "DRILL", _zone_held("drill"), Color(0.99, 0.78, 0.34))
    _draw_button(thrust_r, "THRUST", _zone_held("thrust"), Color(0.98, 0.52, 0.36))
    var pill: Rect2 = Rect2(360, H - 96, W - 720, 66)
    rr(pill, Color(0.05, 0.08, 0.22, 0.92), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Slow near rocks, drill the glow, dock to unload."
    txt(line, W * 0.5, H - 56, 23, Color.WHITE, W - 760.0)

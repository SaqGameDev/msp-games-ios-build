extends "res://scripts/game_base.gd"
## Spaceship Docking Bay — landscape space simulation. Hold the edge
## thruster buttons to push the ship (a tap is a short impulse) and hold
## BRAKE to damp your velocity. Ease into the glowing docking port slow
## enough (speed gauge in the green) to dock. Three dockings win.
## Slamming the station or walls costs a heart; fuel is generous.

const DOCKS_NEEDED: int = 3
const FUEL_MAX: float = 100.0
const THRUST_ACCEL: float = 330.0
const IMPULSE: float = 58.0
const DOCK_RADIUS: float = 46.0
const DOCK_SPEED: float = 72.0
const SHIP_R: float = 24.0
# start offsets as fractions of the play area, one per docking
const START_FRACS: Array = [Vector2(0.14, 0.30), Vector2(0.14, 0.78), Vector2(0.24, 0.52)]
const START_DRIFTS: Array = [Vector2(26, 12), Vector2(20, -18), Vector2(-14, 22)]

var ship: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var angle: float = 0.0
var held_dir: Vector2 = Vector2.ZERO
var brake_held: bool = false
var docked: int = 0
var hearts: int = 3
var fuel: float = FUEL_MAX
var invuln_t: float = 0.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Spaceship Docking Bay", "tagline": "Ease her in slow - three clean dockings!",
        "howto": ["Hold the arrow buttons to thrust.", "A tap gives a short impulse.", "Hold BRAKE to slow right down.",
            "Dock slow, in the green, 3 times!"], "bg": Color(0.05, 0.07, 0.18), "accent": Color(0.45, 0.88, 0.95),
        "accent2": Color(0.99, 0.80, 0.40)}

func start_game() -> void:
    docked = 0
    hearts = 3
    fuel = FUEL_MAX
    invuln_t = 0.0
    state = "play"
    particles = []
    held_dir = Vector2.ZERO
    brake_held = false
    _reset_ship()
    msg = "Docking 1 of 3 - thrust gently toward the port!"
    msg_t = 3.4
    _update_hud()

func _play_rect() -> Rect2:
    return Rect2(24.0, top_pad + 14.0, W - 48.0, H - top_pad - 104.0)

func _station_rect() -> Rect2:
    var pr: Rect2 = _play_rect()
    var sw: float = 250.0
    var sh: float = pr.size.y * 0.62
    return Rect2(pr.position.x + pr.size.x - sw, pr.position.y + (pr.size.y - sh) * 0.5, sw, sh)

func _port_pos() -> Vector2:
    var st: Rect2 = _station_rect()
    return Vector2(st.position.x - 14.0, st.get_center().y)

func _reset_ship() -> void:
    var pr: Rect2 = _play_rect()
    var frac: Vector2 = START_FRACS[mini(docked, DOCKS_NEEDED - 1)]
    ship = Vector2(pr.position.x + frac.x * pr.size.x, pr.position.y + frac.y * pr.size.y)
    var drift: Vector2 = START_DRIFTS[mini(docked, DOCKS_NEEDED - 1)]
    vel = drift
    angle = 0.0
    held_dir = Vector2.ZERO
    brake_held = false

func _btn_rect(which: String) -> Rect2:
    var pr: Rect2 = _play_rect()
    if which == "up":
        return Rect2(W * 0.5 - 150.0, pr.position.y + 6, 104, 76)
    if which == "down":
        return Rect2(W * 0.5 + 112.0, H - 168.0, 104, 76)
    if which == "left":
        return Rect2(30.0, pr.get_center().y - 38.0, 104, 76)
    if which == "right":
        return Rect2(W - 134.0, H - 168.0, 104, 76)
    return Rect2(W * 0.5 - 96.0, H - 168.0, 192, 76)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("DOCKED %d/%d   HEARTS %d   FUEL %d" % [docked, DOCKS_NEEDED, hearts, maxi(0, int(ceil(fuel)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-200, 200), rng.randf_range(-200, 200)), "t": 0.0, "col": col})

func thrust_impulse(dir: Vector2) -> void:
    if state != "play" or fuel <= 0.0:
        return
    vel += dir * IMPULSE
    fuel = maxf(0.0, fuel - 1.2)
    _sfx("jump", 0.75)
    _burst(ship - dir * 30.0, Color(0.99, 0.72, 0.35), 7)
    _update_hud()

func apply_brake_tap() -> void:
    if state != "play":
        return
    vel *= 0.55
    _sfx("ui", 0.8)

func _damage(reason: String) -> void:
    if invuln_t > 0.0 or state != "play":
        return
    invuln_t = 1.2
    hearts -= 1
    _sfx("hurt", 0.9)
    _burst(ship, Color(0.98, 0.60, 0.30), 22)
    msg = reason + " Hearts %d" % hearts
    msg_t = 2.2
    _update_hud()
    if hearts <= 0:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "SHIP WRECKED - %d DOCKINGS DONE" % docked)

func _collide() -> void:
    var pr: Rect2 = _play_rect()
    # walls
    if ship.x < pr.position.x + SHIP_R:
        ship.x = pr.position.x + SHIP_R
        if vel.x < -150.0:
            _damage("Wall slam!")
        vel.x = absf(vel.x) * 0.55
    if ship.x > pr.position.x + pr.size.x - SHIP_R:
        ship.x = pr.position.x + pr.size.x - SHIP_R
        if vel.x > 150.0:
            _damage("Wall slam!")
        vel.x = -absf(vel.x) * 0.55
    if ship.y < pr.position.y + SHIP_R:
        ship.y = pr.position.y + SHIP_R
        if vel.y < -150.0:
            _damage("Ceiling slam!")
        vel.y = absf(vel.y) * 0.55
    if ship.y > pr.position.y + pr.size.y - SHIP_R:
        ship.y = pr.position.y + pr.size.y - SHIP_R
        if vel.y > 150.0:
            _damage("Deck slam!")
        vel.y = -absf(vel.y) * 0.55
    # station body
    var st: Rect2 = _station_rect()
    var closest: Vector2 = Vector2( clampf(ship.x, st.position.x, st.position.x + st.size.x),
        clampf(ship.y, st.position.y, st.position.y + st.size.y))
    var diff: Vector2 = ship - closest
    var dist: float = diff.length()
    if dist < SHIP_R:
        var normal: Vector2 = Vector2(-1, 0)
        if dist > 0.01:
            normal = diff / dist
        ship = closest + normal * SHIP_R
        var vn: float = vel.dot(normal)
        if vn < 0.0:
            if vn < -150.0:
                _damage("Station impact!")
            else:
                _sfx("hit", 0.7)
                msg = "Gentle bump - slow down near the port."
                msg_t = 1.8
            vel = vel - normal * vn * 1.55

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if invuln_t > 0.0:
        invuln_t -= delta
    if state == "play":
        if held_dir != Vector2.ZERO and fuel > 0.0:
            vel += held_dir * THRUST_ACCEL * delta
            fuel = maxf(0.0, fuel - 5.5 * delta)
            if int(time * 12.0) != int((time - delta) * 12.0):
                _burst(ship - held_dir * 32.0, Color(0.99, 0.72, 0.35), 3)
        if brake_held:
            vel *= exp(-2.4 * delta)
            fuel = maxf(0.0, fuel - 0.8 * delta)
        ship += vel * delta
        if vel.length() > 24.0:
            angle = lerp_angle(angle, vel.angle(), clampf(delta * 4.0, 0.0, 1.0))
        _collide()
        # docking check
        var port: Vector2 = _port_pos()
        if ship.distance_to(port) < DOCK_RADIUS and vel.length() < DOCK_SPEED:
            docked += 1
            if ctx != null:
                ctx.add_score(300)
            _burst(port, Color(0.55, 0.98, 0.65), 32)
            _sfx("coin", 1.05)
            if docked >= DOCKS_NEEDED:
                state = "over"
                if ctx != null:
                    ctx.add_score(int(fuel) * 3)
                    ctx.end_game(true, "ALL 3 DOCKINGS COMPLETE - FINE FLYING!")
                _sfx("win")
            else:
                msg = "Docked! %d of 3. Next approach..." % docked
                msg_t = 2.8
                _reset_ship()
            _update_hud()
        elif fuel <= 0.0:
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "OUT OF FUEL - %d DOCKINGS DONE" % docked)
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var pvel: Vector2 = d["vel"]
        pvel *= 0.96
        d["vel"] = pvel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + pvel * delta
        if float(d["t"]) < 0.9:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        var dirs: Array = [["up", Vector2(0, -1)], ["down", Vector2(0, 1)], ["left", Vector2(-1, 0)], ["right", Vector2(1, 0)]]
        for entry in dirs:
            var e: Array = entry
            if _btn_rect(String(e[0])).has_point(p):
                var dir: Vector2 = e[1]
                held_dir = dir
                thrust_impulse(dir)
                return
        if _btn_rect("brake").has_point(p):
            brake_held = true
            apply_brake_tap()
    elif is_release(event):
        held_dir = Vector2.ZERO
        brake_held = false

func smoke_exercise() -> Dictionary:
    var before: int = docked
    var steps: int = 0
    while docked <= before and steps < 2400 and state == "play":
        var port: Vector2 = _port_pos()
        var to_port: Vector2 = port - ship
        var dist: float = to_port.length()
        var want_speed: float = clampf(dist * 0.85, 16.0, 175.0)
        var desired: Vector2 = Vector2.ZERO
        if dist > 1.0:
            desired = to_port.normalized() * want_speed
        var err: Vector2 = desired - vel
        held_dir = Vector2.ZERO
        brake_held = false
        if dist < 70.0 and vel.length() > DOCK_SPEED * 0.8:
            brake_held = true
        elif err.length() > 22.0:
            if absf(err.x) >= absf(err.y):
                held_dir = Vector2(signf(err.x), 0)
            else:
                held_dir = Vector2(0, signf(err.y))
        process_game(0.05)
        steps += 1
    held_dir = Vector2.ZERO
    brake_held = false
    return {"ok": docked > before, "docked": docked, "hearts": hearts, "fuel": fuel, "steps": steps}

func _draw_button(which: String, label: String, active: bool) -> void:
    var rect: Rect2 = _btn_rect(which)
    var col: Color = Color(0.45, 0.88, 0.95, 0.95) if active else Color(0.16, 0.24, 0.44, 0.88)
    rr(rect, col, 16)
    rr_outline(rect, Color(1, 1, 1, 0.65), 16, 3)
    txt(label, rect.get_center().x, rect.get_center().y + 14, 36,
        Color(0.08, 0.14, 0.24) if active else Color.WHITE, rect.size.x - 10.0)

func _draw_station() -> void:
    var st: Rect2 = _station_rect()
    var port: Vector2 = _port_pos()
    # solar wings
    for s1 in [-1.0, 1.0]:
        var side: float = s1
        var wing_y: float = st.get_center().y + side * (st.size.y * 0.5 + 34.0)
        rr(Rect2(st.get_center().x - 86, wing_y - 24, 172, 48), Color(0.24, 0.40, 0.78), 8)
        for k in range(4):
            rr_outline(Rect2(st.get_center().x - 80.0 + float(k) * 42.0, wing_y - 19, 36, 38), Color(0.55, 0.78, 1.0, 0.8), 5, 2)
        draw_line(Vector2(st.get_center().x, st.get_center().y), Vector2(st.get_center().x, wing_y), Color(0.62, 0.68, 0.78), 8.0)
    # main hull modules
    rr(Rect2(st.position.x + 4, st.position.y + 5, st.size.x, st.size.y), Color(0, 0, 0, 0.35), 20)
    rr(st, Color(0.62, 0.68, 0.78), 20)
    rr(Rect2(st.position.x + 26, st.position.y + 22, st.size.x - 52, 54), Color(0.52, 0.60, 0.72), 14)
    rr(Rect2(st.position.x + 26, st.position.y + st.size.y - 76, st.size.x - 52, 54), Color(0.52, 0.60, 0.72), 14)
    for wy in range(3):
        for wx in range(4):
            var lit: bool = (wx * 2 + wy) % 3 != 0
            rr(Rect2(st.position.x + 44.0 + float(wx) * 48.0, st.position.y + 96.0 + float(wy) * 52.0, 30, 24),
                Color(0.99, 0.88, 0.55) if lit else Color(0.32, 0.42, 0.58), 5)
    txt("STATION", st.get_center().x, st.position.y + 58, 28, Color(0.20, 0.28, 0.42), st.size.x - 30.0)
    # docking arm + port
    draw_line(Vector2(st.position.x + 10, port.y), port, Color(0.78, 0.84, 0.92), 18.0)
    var pulse: float = 0.65 + sin(time * 5.0) * 0.35
    circ(port, DOCK_RADIUS, Color(0.36, 0.82, 0.46, 0.20))
    ring(port, DOCK_RADIUS, Color(0.55, 0.98, 0.62, pulse), 5.0)
    ring(port, 26, Color(0.85, 0.90, 0.96), 7.0)
    circ(port, 15, Color(0.16, 0.24, 0.36))
    for k in range(4):
        var ang: float = float(k) * TAU / 4.0 + time * 0.8
        circ(port + Vector2(cos(ang), sin(ang)) * DOCK_RADIUS, 6, Color(0.99, 0.85, 0.40))
    txt("DOCK", port.x, port.y - DOCK_RADIUS - 14, 24, Color(0.65, 0.98, 0.72), 120)
    # approach guide lane
    var lane_y: float = port.y
    var gx: float = port.x - DOCK_RADIUS - 26.0
    while gx > 190.0:
        draw_line(Vector2(gx - 34.0, lane_y - 52.0), Vector2(gx, lane_y - 52.0), Color(0.55, 0.98, 0.62, 0.35), 4.0)
        draw_line(Vector2(gx - 34.0, lane_y + 52.0), Vector2(gx, lane_y + 52.0), Color(0.55, 0.98, 0.62, 0.35), 4.0)
        gx -= 62.0

func _draw_ship() -> void:
    var f: Vector2 = Vector2(cos(angle), sin(angle))
    var perp: Vector2 = Vector2(-f.y, f.x)
    var blink: bool = invuln_t > 0.0 and int(time * 10.0) % 2 == 0
    # thruster flame opposite held thrust
    if held_dir != Vector2.ZERO and state == "play":
        var flame_len: float = 34.0 + sin(time * 40.0) * 9.0
        var base: Vector2 = ship - held_dir * 24.0
        var fperp: Vector2 = Vector2(-held_dir.y, held_dir.x)
        var flame: PackedVector2Array = PackedVector2Array([ base + fperp * 11.0, base - held_dir * flame_len, base - fperp * 11.0])
        draw_colored_polygon(flame, Color(0.99, 0.62, 0.28, 0.92))
        var inner: PackedVector2Array = PackedVector2Array([ base + fperp * 6.0, base - held_dir * flame_len * 0.6,
            base - fperp * 6.0])
        draw_colored_polygon(inner, Color(0.99, 0.88, 0.50, 0.95))
    # wings
    var wing_l: PackedVector2Array = PackedVector2Array([ ship - f * 6.0 + perp * 12.0, ship - f * 30.0 + perp * 34.0,
        ship - f * 34.0 + perp * 10.0])
    var wing_r: PackedVector2Array = PackedVector2Array([ ship - f * 6.0 - perp * 12.0, ship - f * 30.0 - perp * 34.0,
        ship - f * 34.0 - perp * 10.0])
    var wing_col: Color = Color(0.95, 0.45, 0.40) if blink else Color(0.98, 0.55, 0.30)
    draw_colored_polygon(wing_l, wing_col)
    draw_colored_polygon(wing_r, wing_col)
    var hull: PackedVector2Array = PackedVector2Array([ ship + f * 38.0, ship + f * 8.0 + perp * 17.0,
        ship - f * 30.0 + perp * 14.0, ship - f * 36.0, ship - f * 30.0 - perp * 14.0, ship + f * 8.0 - perp * 17.0])
    draw_colored_polygon(hull, Color(0.92, 0.94, 0.98) if not blink
        else Color(0.98, 0.70, 0.65))
    circ(ship + f * 12.0, 11, Color(0.35, 0.70, 0.95))
    circ(ship + f * 15.0 - perp * 3.0, 4, Color(1, 1, 1, 0.9))
    circ(ship - f * 30.0 + perp * 12.0, 5, Color(0.98, 0.45, 0.40))
    circ(ship - f * 30.0 - perp * 12.0, 5, Color(0.55, 0.98, 0.62))
    # velocity vector
    if vel.length() > 18.0 and state == "play":
        var tip: Vector2 = ship + vel * 0.55
        draw_line(ship, tip, Color(0.99, 0.85, 0.40, 0.75), 4.0)
        var vdir: Vector2 = vel.normalized()
        var vperp: Vector2 = Vector2(-vdir.y, vdir.x)
        var head: PackedVector2Array = PackedVector2Array([ tip + vdir * 14.0, tip + vperp * 8.0, tip - vperp * 8.0])
        draw_colored_polygon(head, Color(0.99, 0.85, 0.40, 0.9))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.04, 0.06, 0.16), Color(0.12, 0.16, 0.34))
    for i in range(90):
        var sx: float = fmod(float(i) * 137.0 + 40.0, W)
        var sy: float = fmod(float(i) * 211.0 + 30.0, H)
        var tw: float = 0.45 + 0.45 * sin(time * 2.0 + float(i))
        circ(Vector2(sx, sy), 2.2, Color(1, 1, 1, tw))
    # planet backdrop
    var planet: Vector2 = Vector2(W * 0.16, H * 0.88)
    circ(planet, 120, Color(0.30, 0.52, 0.82, 0.85))
    circ(planet + Vector2(-38, -30), 34, Color(0.42, 0.72, 0.55, 0.8))
    circ(planet + Vector2(30, 18), 26, Color(0.42, 0.72, 0.55, 0.8))
    ring(planet, 120, Color(0.65, 0.85, 1.0, 0.5), 4.0)
    var pr: Rect2 = _play_rect()
    rr_outline(pr, Color(0.45, 0.88, 0.95, 0.35), 16, 3)
    _draw_station()
    _draw_ship()
    # gauges: fuel + speed with green dock zone
    var fuel_bar: Rect2 = Rect2(150, top_pad + 22, 260, 26)
    txt_left("FUEL", 52, top_pad + 43, 25, Color.WHITE)
    rr(fuel_bar, Color(0, 0, 0, 0.55), 9)
    var ffrac: float = clampf(fuel / FUEL_MAX, 0.0, 1.0)
    rr(Rect2(fuel_bar.position.x, fuel_bar.position.y, fuel_bar.size.x * ffrac, fuel_bar.size.y),
        Color(0.45, 0.90, 0.55) if fuel > 25.0 else Color(0.95, 0.45, 0.38), 9)
    var speed_bar: Rect2 = Rect2(560, top_pad + 22, 300, 26)
    txt_left("SPEED", 452, top_pad + 43, 25, Color.WHITE)
    rr(speed_bar, Color(0, 0, 0, 0.55), 9)
    var green_w: float = speed_bar.size.x * DOCK_SPEED / 260.0
    rr(Rect2(speed_bar.position.x, speed_bar.position.y, green_w, speed_bar.size.y), Color(0.36, 0.82, 0.46, 0.85), 9)
    rr(Rect2(speed_bar.position.x + green_w, speed_bar.position.y, speed_bar.size.x * 80.0 / 260.0, speed_bar.size.y),
        Color(0.99, 0.80, 0.35, 0.75), 4)
    rr(Rect2(speed_bar.position.x + speed_bar.size.x * 152.0 / 260.0, speed_bar.position.y, speed_bar.size.x * 108.0 / 260.0,
        speed_bar.size.y), Color(0.92, 0.40, 0.36, 0.75), 9)
    var marker_x: float = speed_bar.position.x + speed_bar.size.x * clampf(vel.length() / 260.0, 0.0, 1.0)
    draw_line(Vector2(marker_x, speed_bar.position.y - 6), Vector2(marker_x, speed_bar.position.y + speed_bar.size.y + 6),
        Color.WHITE, 5.0)
    txt("%d" % int(vel.length()), speed_bar.get_center().x, speed_bar.position.y + 52, 22, Color.WHITE, 120)
    for i in range(DOCKS_NEEDED):
        var pip: Vector2 = Vector2(W - 330.0 + float(i) * 54.0, top_pad + 35.0)
        circ(pip, 19, Color(0.55, 0.98, 0.65) if i < docked
            else Color(1, 1, 1, 0.28))
        txt("D", pip.x, pip.y + 9, 24, Color(0.10, 0.24, 0.16), 38)
    for i in range(3):
        var hp: Vector2 = Vector2(W - 150.0 + float(i) * 48.0, top_pad + 35.0)
        var hcol: Color = Color(0.95, 0.42, 0.48) if i < hearts else Color(1, 1, 1, 0.25)
        circ(hp + Vector2(-8, -4), 10, hcol)
        circ(hp + Vector2(8, -4), 10, hcol)
        var tri: PackedVector2Array = PackedVector2Array([ hp + Vector2(-16, 0), hp + Vector2(16, 0), hp + Vector2(0, 18)])
        draw_colored_polygon(tri, hcol)
    # thruster + brake buttons
    _draw_button("up", "^", held_dir == Vector2(0, -1))
    _draw_button("down", "v", held_dir == Vector2(0, 1))
    _draw_button("left", "<", held_dir == Vector2(-1, 0))
    _draw_button("right", ">", held_dir == Vector2(1, 0))
    var brake_r: Rect2 = _btn_rect("brake")
    rr(brake_r, Color(0.92, 0.40, 0.36, 0.95) if brake_held
        else Color(0.44, 0.20, 0.22, 0.90), 16)
    rr_outline(brake_r, Color(1, 1, 1, 0.65), 16, 3)
    txt("BRAKE", brake_r.get_center().x, brake_r.get_center().y + 13, 34, Color.WHITE, brake_r.size.x - 12.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 5.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(50, H - 76, W - 100, 52)
    rr(pill, Color(0.08, 0.12, 0.28, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Green speed = safe to dock. BRAKE is your friend."
    txt(line, W * 0.5, H - 42, 25, Color.WHITE, W - 130.0)

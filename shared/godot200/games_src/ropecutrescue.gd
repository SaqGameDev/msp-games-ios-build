extends "res://scripts/game_base.gd"
## Rope Cut Rescue — portrait 720x1280. A supply crate swings from a
## rescue crane above a flooded village. Tap the rope (or CUT) at the
## right moment: the crate keeps its swing velocity as it falls.
## Land 5 crates in the survivors' landing zone to win; 3 misses and
## the rescue is called off. Later crates swing faster, with wind.

const NEED: int = 5
const START_HEARTS: int = 3
const GRAV: float = 1450.0
const ZONE_X: Array = [0.50, 0.36, 0.64, 0.30, 0.68, 0.44, 0.58, 0.40]
const ZONE_W: Array = [230.0, 215.0, 200.0, 185.0, 172.0, 165.0, 158.0, 150.0]
const SWING_AMP: Array = [0.62, 0.68, 0.72, 0.78, 0.82, 0.86, 0.90, 0.94]
const SWING_OMEGA: Array = [1.55, 1.70, 1.85, 2.00, 2.12, 2.24, 2.36, 2.48]
const WIND: Array = [0.0, 0.0, 55.0, -70.0, 95.0, -115.0, 135.0, -150.0]

var delivered: int = 0
var hearts: int = START_HEARTS
var crate_i: int = 0
var state: String = "swing"  # swing | fall | landed | over
var state_t: float = 0.0
var phase: float = 0.0
var crate_pos: Vector2 = Vector2(360, 520)
var crate_vel: Vector2 = Vector2.ZERO
var crate_rot: float = 0.0
var last_land_ok: bool = false
var splash: Array = []
var particles: Array = []
var msg: String = ""
var msg_t: float = 0.0
var cut_flash: float = 0.0

func meta() -> Dictionary:
    return {"title": "Rope Cut Rescue",
        "tagline": "Cut the rope. Drop the supplies!",
        "howto": ["The crate swings from the rescue crane.",
            "Tap the rope or the CUT button to release it.",
            "It keeps its swing speed as it falls - time it!",
            "Land 5 crates in the zone. 3 misses and you lose."],
        "bg": Color(0.10, 0.24, 0.42), "accent": Color(0.99, 0.72, 0.30),
        "accent2": Color(0.45, 0.92, 0.72)}

func start_game() -> void:
    delivered = 0
    hearts = START_HEARTS
    crate_i = 0
    particles = []
    splash = []
    msg = "Crate 1 swinging - cut when the arc looks right!"
    msg_t = 3.2
    _new_crate()
    _update_hud()

func _anchor() -> Vector2:
    return Vector2(W * 0.5, top_pad + 96.0)

func _rope_len() -> float:
    return H * 0.34

func _zone_rect() -> Rect2:
    var idx: int = clampi(crate_i, 0, ZONE_X.size() - 1)
    var zw: float = float(ZONE_W[idx])
    var cx: float = W * float(ZONE_X[idx])
    return Rect2(cx - zw * 0.5, H - 300.0, zw, 64.0)

func _wind_now() -> float:
    var idx: int = clampi(crate_i, 0, WIND.size() - 1)
    return float(WIND[idx])

func _new_crate() -> void:
    state = "swing"
    state_t = 0.0
    phase = rng.randf_range(0.0, TAU)
    crate_vel = Vector2.ZERO
    crate_rot = 0.0
    _swing_pose()

func _swing_pose() -> void:
    var idx: int = clampi(crate_i, 0, SWING_AMP.size() - 1)
    var amp: float = float(SWING_AMP[idx])
    var ang: float = amp * sin(phase)
    var a: Vector2 = _anchor()
    var len_r: float = _rope_len()
    crate_pos = a + Vector2(sin(ang), cos(ang)) * len_r
    crate_rot = ang * 0.55

func _swing_velocity() -> Vector2:
    var idx: int = clampi(crate_i, 0, SWING_AMP.size() - 1)
    var amp: float = float(SWING_AMP[idx])
    var omega: float = float(SWING_OMEGA[idx])
    var ang: float = amp * sin(phase)
    var ang_vel: float = amp * omega * cos(phase)
    return Vector2(cos(ang), -sin(ang)) * (_rope_len() * ang_vel)

func _update_hud() -> void:
    if ctx == null:
        return
    var wind_txt: String = ""
    var wv: float = _wind_now()
    if wv > 8.0:
        wind_txt = "  WIND >>"
    elif wv < -8.0:
        wind_txt = "  << WIND"
    ctx.set_hud("CRATES %d/%d   HEARTS %d%s" % [delivered, NEED, hearts, wind_txt])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int, up: float = -320.0) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-230, 230),
            rng.randf_range(up, -50)), "t": 0.0, "col": col})

func cut_rope() -> bool:
    if state != "swing":
        return false
    crate_vel = _swing_velocity()
    state = "fall"
    cut_flash = 0.25
    _sfx("pop", 1.25)
    msg = "Rope cut!"
    msg_t = 1.0
    return true

func landing_ok(x: float) -> bool:
    var z: Rect2 = _zone_rect()
    return x >= z.position.x + 18.0 and x <= z.position.x + z.size.x - 18.0

func _land() -> void:
    var z: Rect2 = _zone_rect()
    crate_pos.y = z.position.y - 34.0
    last_land_ok = landing_ok(crate_pos.x)
    state = "landed"
    state_t = 1.7
    if last_land_ok:
        delivered += 1
        var centre_bonus: int = maxi(0, 60 - int(absf(crate_pos.x - z.get_center().x) * 0.4))
        var pts: int = 100 + centre_bonus
        _add(pts)
        _sfx("coin", 1.1)
        _burst(crate_pos, Color(0.55, 0.95, 0.65), 26)
        _burst(crate_pos, Color(0.99, 0.85, 0.40), 16)
        msg = "Supplies delivered! +%d pts (%d/%d)" % [pts, delivered, NEED]
    else:
        hearts -= 1
        _sfx("hurt")
        _sfx("bad", 0.85)
        _burst(crate_pos + Vector2(0, 30), Color(0.55, 0.80, 1.0), 30, -420.0)
        msg = "Splash! Crate lost in the flood. Hearts left: %d" % hearts
    msg_t = 2.4
    _update_hud()

func _finish() -> void:
    state = "over"
    _update_hud()
    if ctx == null:
        return
    if delivered >= NEED:
        _add(hearts * 50)
        ctx.end_game(true, "ALL SUPPLIES DELIVERED!")
    else:
        ctx.end_game(false, "RESCUE CALLED OFF - %d/%d CRATES" % [delivered, NEED])

func _cut_rect() -> Rect2:
    return Rect2(W * 0.5 - 170.0, H - 212.0, 340.0, 84.0)

func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
    var ab: Vector2 = b - a
    var t: float = 0.0
    if ab.length_squared() > 0.001:
        t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
    return p.distance_to(a + ab * t)

func tap_at(p: Vector2) -> bool:
    if state != "swing":
        return false
    if _cut_rect().has_point(p):
        return cut_rope()
    if _dist_to_segment(p, _anchor(), crate_pos) < 52.0:
        return cut_rope()
    if p.distance_to(crate_pos) < 78.0:
        return cut_rope()
    _sfx("ui", 0.7)
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if cut_flash > 0.0:
        cut_flash -= delta
    if state == "swing":
        var idx: int = clampi(crate_i, 0, SWING_OMEGA.size() - 1)
        phase += float(SWING_OMEGA[idx]) * delta
        _swing_pose()
    elif state == "fall":
        crate_vel.y += GRAV * delta
        crate_vel.x += _wind_now() * delta
        crate_pos += crate_vel * delta
        crate_rot += crate_vel.x * 0.00045 * delta * 60.0 * 0.016
        var z: Rect2 = _zone_rect()
        if crate_pos.y >= z.position.y - 34.0:
            _land()
    elif state == "landed":
        state_t -= delta
        if state_t <= 0.0:
            if delivered >= NEED or hearts <= 0:
                _finish()
            else:
                crate_i += 1
                _new_crate()
                var wv: float = _wind_now()
                if wv > 8.0:
                    msg = "Crate %d - wind pushing right!" % (crate_i + 1)
                elif wv < -8.0:
                    msg = "Crate %d - wind pushing left!" % (crate_i + 1)
                else:
                    msg = "Crate %d swinging faster..." % (crate_i + 1)
                msg_t = 2.4
                _update_hud()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 680.0 * delta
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
    start_game()
    var z: Rect2 = _zone_rect()
    var centre_ok: bool = landing_ok(z.get_center().x)
    var edge_bad: bool = landing_ok(6.0)
    state = "fall"
    crate_pos = Vector2(z.get_center().x, z.position.y - 40.0)
    crate_vel = Vector2.ZERO
    _land()
    return {"ok": centre_ok and not edge_bad and delivered == 1 and last_land_ok,
        "delivered": delivered, "hearts": hearts}

func _draw_crate(p: Vector2, rot: float, s: float) -> void:
    var corners: Array = [Vector2(-s, -s * 0.82), Vector2(s, -s * 0.82),
        Vector2(s, s * 0.82), Vector2(-s, s * 0.82)]
    var pts := PackedVector2Array()
    for c in corners:
        var cv: Vector2 = c
        pts.append(p + cv.rotated(rot))
    draw_colored_polygon(pts, Color(0.78, 0.55, 0.30))
    var edge: Array = [pts[0], pts[1], pts[2], pts[3], pts[0]]
    for i in range(4):
        var a: Vector2 = edge[i]
        var b: Vector2 = edge[i + 1]
        draw_line(a, b, Color(0.45, 0.29, 0.14), 5.0)
    draw_line(pts[0], pts[2], Color(0.55, 0.37, 0.18), 4.0)
    draw_line(pts[1], pts[3], Color(0.55, 0.37, 0.18), 4.0)
    circ(p, s * 0.34, Color(0.96, 0.96, 0.96))
    var cross_col: Color = Color(0.90, 0.28, 0.28)
    rr(Rect2(p.x - s * 0.22, p.y - s * 0.09, s * 0.44, s * 0.18), cross_col, 3)
    rr(Rect2(p.x - s * 0.09, p.y - s * 0.22, s * 0.18, s * 0.44), cross_col, 3)

func _draw_person(p: Vector2, col: Color, wave: float) -> void:
    circ(p + Vector2(0, -34), 13, Color(0.96, 0.78, 0.62))
    draw_line(p + Vector2(0, -22), p + Vector2(0, 16), col, 13.0)
    draw_line(p + Vector2(0, 16), p + Vector2(-13, 42), Color(0.25, 0.28, 0.42), 9.0)
    draw_line(p + Vector2(0, 16), p + Vector2(13, 42), Color(0.25, 0.28, 0.42), 9.0)
    var hand: Vector2 = p + Vector2(26, -38 + sin(wave) * 8.0)
    draw_line(p + Vector2(0, -14), hand, col, 8.0)
    draw_line(p + Vector2(0, -14), p + Vector2(-24, 4), col, 8.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.16, 0.36, 0.62), Color(0.62, 0.80, 0.92))
    circ(Vector2(W - 92, top_pad + 54), 36, Color(0.99, 0.88, 0.52))
    for i in range(4):
        var cx: float = 70.0 + float(i) * 185.0 + sin(time * 0.22 + float(i)) * 12.0
        var cy: float = top_pad + 44.0 + float(i % 2) * 38.0
        circ(Vector2(cx, cy), 30, Color(1, 1, 1, 0.85))
        circ(Vector2(cx + 34, cy + 6), 24, Color(1, 1, 1, 0.85))
        circ(Vector2(cx - 34, cy + 8), 22, Color(1, 1, 1, 0.8))
    # distant rooftops poking out of the flood
    var roof_cols: Array = [Color(0.72, 0.38, 0.32), Color(0.55, 0.42, 0.62),
        Color(0.78, 0.52, 0.30), Color(0.42, 0.58, 0.66)]
    for i in range(4):
        var hx: float = 18.0 + float(i) * 178.0
        var hy: float = H - 430.0 - float(i % 2) * 46.0
        rr(Rect2(hx, hy + 44, 140, 150), Color(0.92, 0.86, 0.74), 6)
        var roof := PackedVector2Array([Vector2(hx - 12, hy + 48),
            Vector2(hx + 70, hy - 18), Vector2(hx + 152, hy + 48)])
        var rc: Color = roof_cols[i]
        draw_colored_polygon(roof, rc)
        rr(Rect2(hx + 52, hy + 84, 36, 46), Color(0.35, 0.48, 0.66), 4)
    # flood water
    rr(Rect2(0, H - 300, W, 300), Color(0.16, 0.48, 0.72), 0)
    for i in range(9):
        var wx: float = float(i) * 86.0 + sin(time * 2.0 + float(i) * 1.4) * 10.0
        draw_arc(Vector2(wx, H - 288), 30, PI * 1.08, PI * 1.92, 20,
            Color(0.75, 0.92, 1.0, 0.8), 4.0, true)
        draw_arc(Vector2(wx + 40, H - 238), 24, PI * 1.08, PI * 1.92, 18,
            Color(1, 1, 1, 0.35), 3.0, true)
    # landing raft / zone
    var z: Rect2 = _zone_rect()
    var pulse: float = 0.5 + 0.5 * sin(time * 4.0)
    rr(Rect2(z.position.x - 10, z.position.y + 34, z.size.x + 20, 30),
        Color(0.48, 0.33, 0.18), 10)
    for i in range(5):
        var lx: float = z.position.x + 8.0 + float(i) * (z.size.x - 16.0) / 4.0
        draw_line(Vector2(lx, z.position.y + 36), Vector2(lx, z.position.y + 62),
            Color(0.32, 0.20, 0.10), 5.0)
    rr(Rect2(z.position.x, z.position.y, z.size.x, 38),
        Color(0.30, 0.85, 0.48, 0.45 + pulse * 0.25), 12)
    rr_outline(Rect2(z.position.x, z.position.y, z.size.x, 38),
        Color(0.65, 1.0, 0.75), 12, 4)
    txt("LAND HERE", z.get_center().x, z.position.y + 27, 25,
        Color(0.06, 0.34, 0.16), z.size.x)
    _draw_person(Vector2(z.position.x + 30, z.position.y - 6),
        Color(0.92, 0.45, 0.38), time * 6.0)
    _draw_person(Vector2(z.position.x + z.size.x - 30, z.position.y - 6),
        Color(0.30, 0.55, 0.92), time * 6.0 + 2.0)
    # delivered crates stacked on the raft
    for i in range(delivered):
        var sx: float = z.get_center().x - float(NEED) * 17.0 + float(i) * 34.0 + 17.0
        _draw_crate(Vector2(sx, z.position.y + 88), 0.0, 15.0)
    # crane
    var a: Vector2 = _anchor()
    draw_line(Vector2(24, top_pad + 22), Vector2(W - 24, top_pad + 22),
        Color(0.30, 0.32, 0.40), 16.0)
    draw_line(Vector2(24, top_pad + 22), Vector2(24, top_pad + 150),
        Color(0.30, 0.32, 0.40), 14.0)
    draw_line(Vector2(W - 24, top_pad + 22), Vector2(W - 24, top_pad + 150),
        Color(0.30, 0.32, 0.40), 14.0)
    for i in range(7):
        var tx: float = 60.0 + float(i) * 100.0
        draw_line(Vector2(tx, top_pad + 14), Vector2(tx + 50, top_pad + 32),
            Color(0.99, 0.72, 0.30), 5.0)
    rr(Rect2(a.x - 42, a.y - 78, 84, 58), Color(0.99, 0.72, 0.30), 12)
    circ(a + Vector2(0, -49), 17, Color(0.30, 0.32, 0.40))
    circ(a + Vector2(0, -49), 7, Color(0.85, 0.88, 0.92))
    # wind flag
    var wv: float = _wind_now()
    if absf(wv) > 8.0:
        var dir_f: float = signf(wv)
        draw_line(Vector2(W - 70, top_pad + 150), Vector2(W - 70, top_pad + 216),
            Color(0.35, 0.30, 0.25), 5.0)
        var flag := PackedVector2Array([Vector2(W - 70, top_pad + 152),
            Vector2(W - 70 + dir_f * (52.0 + sin(time * 9.0) * 6.0), top_pad + 166),
            Vector2(W - 70, top_pad + 182)])
        draw_colored_polygon(flag, Color(0.95, 0.42, 0.38))
    # predicted arc while swinging (faint dots)
    if state == "swing":
        var sim_p: Vector2 = crate_pos
        var sim_v: Vector2 = _swing_velocity()
        var step: float = 0.085
        for i in range(15):
            sim_v.y += GRAV * step
            sim_v.x += wv * step
            sim_p += sim_v * step
            if sim_p.y > z.position.y - 20.0:
                break
            var dc: Color = Color(1, 1, 1, 0.55 - float(i) * 0.03)
            circ(sim_p, 6.0 - float(i) * 0.22, dc)
        draw_line(a, crate_pos + Vector2(0, -40), Color(0.42, 0.30, 0.16), 6.0)
        draw_line(a, crate_pos + Vector2(0, -40), Color(0.72, 0.55, 0.32), 2.5)
        # scissors hint midway on the rope
        var mid: Vector2 = a.lerp(crate_pos, 0.55)
        circ(mid, 21 + pulse * 3.0, Color(0.99, 0.72, 0.30, 0.92))
        txt("X", mid.x, mid.y + 10, 30, Color(0.30, 0.16, 0.04), 42)
    elif state == "fall" and cut_flash > 0.0:
        draw_line(a, a + Vector2(sin(time * 20.0) * 16.0, 70),
            Color(0.42, 0.30, 0.16), 5.0)
    # crate (sinks a little on a miss)
    var draw_p: Vector2 = crate_pos
    if state == "landed" and not last_land_ok:
        draw_p.y += (1.7 - state_t) * 26.0
    rr(Rect2(draw_p.x - 52, draw_p.y + 40, 104, 18), Color(0, 0, 0, 0.20), 9)
    _draw_crate(draw_p, crate_rot, 46.0)
    # hearts + crate pips
    for i in range(START_HEARTS):
        var hp: Vector2 = Vector2(48.0 + float(i) * 46.0, top_pad + 178.0)
        var hc: Color = Color(0.95, 0.36, 0.42) if i < hearts else Color(1, 1, 1, 0.30)
        circ(hp + Vector2(-9, -4), 11, hc)
        circ(hp + Vector2(9, -4), 11, hc)
        var tri := PackedVector2Array([hp + Vector2(-18, 0), hp + Vector2(18, 0),
            hp + Vector2(0, 24)])
        draw_colored_polygon(tri, hc)
    for i in range(NEED):
        var pp: Vector2 = Vector2(W - 48.0 - float(NEED - 1 - i) * 44.0, top_pad + 178.0)
        var pc: Color = Color(0.45, 0.92, 0.72) if i < delivered else Color(1, 1, 1, 0.35)
        rr(Rect2(pp.x - 16, pp.y - 16, 32, 32), pc, 7)
        txt("+", pp.x, pp.y + 10, 28, Color(0.10, 0.30, 0.20), 32)
    # CUT button
    var cr: Rect2 = _cut_rect()
    var bc: Color = Color(0.92, 0.45, 0.30) if state == "swing" else Color(0.45, 0.48, 0.52)
    rr(Rect2(cr.position.x, cr.position.y + 7, cr.size.x, cr.size.y),
        Color(0, 0, 0, 0.32), 22)
    rr(cr, bc, 22)
    rr_outline(cr, Color(1, 1, 1, 0.85), 22, 3)
    txt("CUT THE ROPE", cr.get_center().x, cr.get_center().y + 17, 42,
        Color.WHITE, cr.size.x - 16.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var alpha: float = 1.0 - float(pd["t"])
        circ(ppos, 6.0 * alpha + 2.0, Color(pcol.r, pcol.g, pcol.b, alpha))
    var pill := Rect2(50, H - 118, W - 100, 52)
    rr(pill, Color(0.05, 0.16, 0.32, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Dots show the fall arc. Centre landings score more!"
    txt(line, W * 0.5, H - 84, 25, Color.WHITE, W - 130.0)

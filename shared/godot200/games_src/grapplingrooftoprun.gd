extends "res://scripts/game_base.gd"
## Grappling Rooftop Run — landscape 1280x720. A parcel courier sprints
## across dusk rooftops on her own; you tap the glowing crane hooks and
## antennas above the gaps to fire her grapple, swing pendulum-style,
## then tap again to let go with a momentum boost. Collect parcels,
## reach the finish rooftop, and do not meet the street (3 hearts).

const START_HEARTS: int = 3
const PLAYER_R: float = 28.0
const GRAVITY: float = 1650.0
const COURSE_END: float = 10600.0

var state: String = "play"  # play | over
var hearts: int = START_HEARTS
var pos: Vector2 = Vector2(180, 500)
var vel: Vector2 = Vector2(310, 0)
var on_ground: bool = true
var grappled: bool = false
var grapple_anchor: Vector2 = Vector2.ZERO
var rope_len: float = 300.0
var grapple_cool: float = 0.0
var cam_x: float = 0.0
var last_roof: int = 0
var parcels_got: int = 0
var parcels_total: int = 0
var swings: int = 0
var roofs: Array = []       # {x, w, y, seed}
var anchors: Array = []     # {pos, kind} kind 0 crane hook, 1 antenna
var parcels: Array = []     # {pos, taken, phase}
var particles: Array = []
var finish_x: float = 5200.0
var msg: String = ""
var msg_t: float = 0.0
var shake_t: float = 0.0
var run_phase: float = 0.0

func meta() -> Dictionary:
    return {"title": "Grappling Rooftop Run",
        "tagline": "Swing the skyline, deliver the parcels!",
        "howto": ["The courier runs on her own across the roofs.",
            "Tap a glowing hook above a gap to grapple and swing.",
            "Tap again mid-swing to let go with a boost.",
            "Grab parcels, reach the finish flag. Street = heart!"],
        "bg": Color(0.24, 0.16, 0.42), "accent": Color(0.99, 0.72, 0.36),
        "accent2": Color(0.52, 0.88, 0.96)}

func start_game() -> void:
    state = "play"
    hearts = START_HEARTS
    grappled = false
    grapple_cool = 0.0
    cam_x = 0.0
    last_roof = 0
    parcels_got = 0
    swings = 0
    particles = []
    shake_t = 0.0
    run_phase = 0.0
    _build_course()
    var first: Dictionary = roofs[0]
    pos = Vector2(170.0, float(first["y"]) - PLAYER_R)
    vel = Vector2(_run_speed(), 0.0)
    on_ground = true
    msg = "Tap a glowing hook to swing across the gaps!"
    msg_t = 3.4
    _update_hud()

func _build_course() -> void:
    roofs = []
    anchors = []
    parcels = []
    # Hand-tuned course: roof widths, gap widths and roof heights.
    var widths: Array = [760.0, 520.0, 460.0, 560.0, 440.0, 540.0, 480.0,
        580.0, 500.0, 460.0, 560.0, 500.0, 720.0]
    var gaps: Array = [250.0, 300.0, 270.0, 320.0, 290.0, 330.0, 300.0,
        280.0, 310.0, 290.0, 320.0, 300.0]
    var heights: Array = [548.0, 512.0, 556.0, 496.0, 540.0, 504.0, 552.0,
        516.0, 544.0, 500.0, 548.0, 512.0, 532.0]
    var x: float = -120.0
    for i in range(widths.size()):
        var w: float = float(widths[i])
        var y: float = float(heights[i])
        roofs.append({"x": x, "w": w, "y": y, "seed": 100 + i * 37})
        # a parcel on every roof but the first
        if i > 0:
            parcels.append({"pos": Vector2(x + w * 0.5, y - 64.0),
                "taken": false, "phase": float(i) * 1.3})
        if i < gaps.size():
            var gap: float = float(gaps[i])
            var next_y: float = float(heights[i + 1])
            var anchor_pos: Vector2 = Vector2(x + w + gap * 0.5,
                minf(y, next_y) - 252.0)
            anchors.append({"pos": anchor_pos, "kind": i % 2})
            parcels.append({"pos": Vector2(x + w + gap * 0.5,
                minf(y, next_y) - 96.0), "taken": false,
                "phase": float(i) * 2.1})
            x += w + gap
    var last: Dictionary = roofs[roofs.size() - 1]
    finish_x = float(last["x"]) + float(last["w"]) - 150.0
    parcels_total = parcels.size()

func _run_speed() -> float:
    return 312.0 + clampf(pos.x / COURSE_END, 0.0, 1.0) * 78.0

func _update_hud() -> void:
    if ctx == null:
        return
    var pct: int = clampi(int(pos.x / finish_x * 100.0), 0, 100)
    ctx.set_hud("ROUTE %d%%   PARCELS %d/%d   HEARTS %d" % [pct,
        parcels_got, parcels_total, hearts])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p,
            "vel": Vector2(rng.randf_range(-220.0, 220.0),
                rng.randf_range(-300.0, -30.0)),
            "t": 0.0, "col": col})

func attach_grapple(anchor: Vector2) -> bool:
    var dist: float = pos.distance_to(anchor)
    if dist < 110.0 or dist > 560.0 or anchor.y > pos.y - 60.0:
        return false
    grappled = true
    grapple_anchor = anchor
    rope_len = clampf(dist, 170.0, 470.0)
    on_ground = false
    swings += 1
    _sfx("jump", 1.2)
    _burst(anchor, Color(0.99, 0.84, 0.44), 10)
    msg = "Grappled! Tap again to let go at the top of the swing!"
    msg_t = 1.8
    return true

func release_grapple() -> void:
    if not grappled:
        return
    grappled = false
    grapple_cool = 0.35
    vel = vel * 1.14 + Vector2(105.0, -85.0)
    _sfx("power", 1.15)
    _burst(pos, Color(0.99, 0.88, 0.52), 12)
    msg = "Released with a boost! Stick the landing!"
    msg_t = 1.6

func handle_input(event: InputEvent) -> void:
    if not is_press(event):
        return
    var p: Vector2 = press_pos(event)
    if grappled:
        release_grapple()
        return
    if grapple_cool > 0.0:
        return
    var world_tap: Vector2 = Vector2(p.x + cam_x, p.y)
    var best: Vector2 = Vector2.ZERO
    var best_d: float = 150.0
    for a in anchors:
        var ad: Dictionary = a
        var ap: Vector2 = ad["pos"]
        var d: float = world_tap.distance_to(ap)
        if d < best_d:
            best_d = d
            best = ap
    if best_d < 150.0:
        if not attach_grapple(best):
            msg = "Too far from that hook - tap it as you draw near!"
            msg_t = 1.6
            _sfx("bad", 0.9)
    else:
        msg = "Tap a glowing hook above the gap to grapple!"
        msg_t = 1.5

func _roof_at(x: float) -> int:
    for i in range(roofs.size()):
        var rd: Dictionary = roofs[i]
        if x >= float(rd["x"]) and x <= float(rd["x"]) + float(rd["w"]):
            return i
    return -1

func _fall_to_street() -> void:
    hearts -= 1
    shake_t = 0.5
    grappled = false
    _sfx("hurt", 0.85)
    _burst(Vector2(pos.x, H - 70.0), Color(0.98, 0.56, 0.42), 26)
    _update_hud()
    if hearts <= 0:
        state = "over"
        if ctx != null:
            ctx.end_game(false, "ROUTE LOST - %d PARCELS DELIVERED" % parcels_got)
        return
    msg = "Street level! Back to the last roof. %d %s left." % [hearts,
        "heart" if hearts == 1 else "hearts"]
    msg_t = 2.4
    var roof: Dictionary = roofs[last_roof]
    pos = Vector2(float(roof["x"]) + 90.0, float(roof["y"]) - PLAYER_R)
    vel = Vector2(_run_speed(), 0.0)
    on_ground = true
    cam_x = clampf(pos.x - 360.0, 0.0, COURSE_END)

func step_physics(delta: float) -> void:
    if state != "play":
        return
    var steps: int = 4
    var dt: float = delta / float(steps)
    for s in range(steps):
        if state != "play":
            return
        var prev_feet: float = pos.y + PLAYER_R
        if on_ground and not grappled:
            vel = Vector2(_run_speed(), 0.0)
            pos += vel * dt
            var ri: int = _roof_at(pos.x)
            if ri >= 0:
                var rd: Dictionary = roofs[ri]
                if absf(pos.y + PLAYER_R - float(rd["y"])) < 26.0:
                    pos.y = float(rd["y"]) - PLAYER_R
                    last_roof = ri
                else:
                    on_ground = false
                    vel.y = 0.0
            else:
                on_ground = false
                vel.y = 0.0
        else:
            vel.y += GRAVITY * dt
            if grappled:
                # Gentle forward pump keeps the swing lively.
                var to_anchor: Vector2 = grapple_anchor - pos
                var tangent: Vector2 = Vector2(-to_anchor.y, to_anchor.x).normalized()
                if tangent.x < 0.0:
                    tangent = -tangent
                vel += tangent * 300.0 * dt
            vel.x = clampf(vel.x, -520.0, 760.0)
            vel.y = clampf(vel.y, -820.0, 980.0)
            pos += vel * dt
            if grappled:
                var offset: Vector2 = pos - grapple_anchor
                var dist: float = offset.length()
                if dist > rope_len and dist > 0.01:
                    var normal: Vector2 = offset / dist
                    pos = grapple_anchor + normal * rope_len
                    var radial: float = vel.dot(normal)
                    if radial > 0.0:
                        vel -= normal * radial
            # landing on a roof top
            if vel.y >= 0.0:
                var ri2: int = _roof_at(pos.x)
                if ri2 >= 0:
                    var rd2: Dictionary = roofs[ri2]
                    var roof_y: float = float(rd2["y"])
                    if prev_feet <= roof_y + 14.0 \
                            and pos.y + PLAYER_R >= roof_y:
                        pos.y = roof_y - PLAYER_R
                        var was_air: bool = not on_ground
                        on_ground = true
                        grappled = false
                        vel = Vector2(_run_speed(), 0.0)
                        last_roof = ri2
                        if was_air:
                            _add(30)
                            _sfx("hit", 1.1)
                            _burst(pos + Vector2(0, PLAYER_R),
                                Color(0.92, 0.86, 0.78), 10)
                            msg = "Clean landing! +30"
                            msg_t = 1.3
            if pos.y > H + 60.0:
                _fall_to_street()
                return
        # parcels
        for p in parcels:
            var pd: Dictionary = p
            if bool(pd["taken"]):
                continue
            var pp: Vector2 = pd["pos"]
            if pos.distance_to(pp) <= 54.0:
                pd["taken"] = true
                parcels_got += 1
                _add(100)
                _sfx("coin", 1.2)
                _burst(pp, Color(0.99, 0.84, 0.46), 16)
                msg = "Parcel collected! %d of %d." % [parcels_got, parcels_total]
                msg_t = 1.7
                _update_hud()
        if pos.x >= finish_x and state == "play":
            state = "over"
            _add(600 + hearts * 200 + parcels_got * 40)
            _update_hud()
            if ctx != null:
                ctx.end_game(true, "ROUTE COMPLETE - %d PARCELS!" % parcels_got)
            return

func process_game(delta: float) -> void:
    time += delta
    delta = minf(delta, 0.05)
    if msg_t > 0.0:
        msg_t -= delta
    if grapple_cool > 0.0:
        grapple_cool -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if state == "play":
        step_physics(delta)
        run_phase += delta * (11.0 if on_ground else 4.0)
        var target_cam: float = clampf(pos.x - 400.0, 0.0,
            maxf(COURSE_END - W + 260.0, 0.0))
        cam_x = lerpf(cam_x, target_cam, minf(delta * 5.0, 1.0))
        if int(time * 4.0) % 2 == 0:
            _update_hud()
    var kept: Array = []
    for p in particles:
        var pd: Dictionary = p
        pd["t"] = float(pd["t"]) + delta
        var vel_p: Vector2 = pd["vel"]
        vel_p.y += 640.0 * delta
        pd["vel"] = vel_p
        var ppos: Vector2 = pd["pos"]
        pd["pos"] = ppos + vel_p * delta
        if float(pd["t"]) < 0.9:
            kept.append(pd)
    particles = kept

func smoke_exercise() -> Dictionary:
    # Attach to the first gap's hook from a run-up position and swing:
    # the courier must travel forward on a taut rope, then release fast.
    var anchor_d: Dictionary = anchors[0]
    var anchor: Vector2 = anchor_d["pos"]
    pos = anchor + Vector2(-80.0, 300.0)
    vel = Vector2(330.0, 0.0)
    on_ground = false
    grappled = false
    var start_pos: Vector2 = pos
    var attached: bool = attach_grapple(anchor)
    for i in range(24):
        step_physics(1.0 / 60.0)
    var travelled: float = pos.distance_to(start_pos)
    var rope_err: float = absf(pos.distance_to(anchor) - rope_len)
    var swing_ok: bool = attached and grappled and travelled > 70.0 \
        and rope_err < 26.0
    release_grapple()
    var release_ok: bool = not grappled and vel.length() > 240.0
    # Reset to the start roof so the rest of the smoke run is safe.
    var first: Dictionary = roofs[0]
    pos = Vector2(170.0, float(first["y"]) - PLAYER_R)
    vel = Vector2(_run_speed(), 0.0)
    on_ground = true
    last_roof = 0
    cam_x = 0.0
    _update_hud()
    return {"ok": swing_ok and release_ok, "travelled": int(travelled),
        "rope_err": int(rope_err), "swings": swings}

func _sx(world_x: float) -> float:
    return world_x - cam_x

func _draw_heart(c: Vector2, s: float, col: Color) -> void:
    circ(c + Vector2(-s * 0.34, -s * 0.18), s * 0.38, col)
    circ(c + Vector2(s * 0.34, -s * 0.18), s * 0.38, col)
    var pts: PackedVector2Array = PackedVector2Array([
        c + Vector2(-s * 0.68, -s * 0.05), c + Vector2(s * 0.68, -s * 0.05),
        c + Vector2(0, s * 0.85)])
    draw_colored_polygon(pts, col)

func _skyline(parallax: float, base_y: float, col: Color, seed_off: int,
        lit: bool) -> void:
    var span: float = 340.0
    var offset: float = fmod(cam_x * parallax, span)
    var first_i: int = int(floor(cam_x * parallax / span))
    for i in range(6):
        var idx: int = first_i + i
        var bx: float = float(i) * span - offset - 60.0
        var bh: float = 190.0 + float((idx * 89 + seed_off * 47) % 190)
        var bw: float = 210.0 + float((idx * 53 + seed_off) % 80)
        rr(Rect2(bx, base_y - bh, bw, bh), col, 4)
        if lit:
            for wy in range(6):
                for wx in range(4):
                    var on: bool = (idx * 31 + wy * 7 + wx * 13 + seed_off) % 3 != 0
                    if on:
                        rr(Rect2(bx + 22.0 + float(wx) * 46.0,
                            base_y - bh + 26.0 + float(wy) * 44.0, 20, 26),
                            Color(0.99, 0.82, 0.48, 0.75), 3)

func _draw_roof(rd: Dictionary) -> void:
    var x: float = _sx(float(rd["x"]))
    var w: float = float(rd["w"])
    var y: float = float(rd["y"])
    if x + w < -60.0 or x > W + 60.0:
        return
    var seed_v: int = int(rd["seed"])
    var body_cols: Array = [Color(0.36, 0.26, 0.44), Color(0.42, 0.30, 0.40),
        Color(0.30, 0.32, 0.50), Color(0.46, 0.32, 0.36)]
    var body: Color = body_cols[seed_v % 4]
    rr(Rect2(x, y, w, H - y), body, 0)
    # lit windows on the building face
    var cols: int = int(w / 74.0)
    for cx_i in range(cols):
        for cy_i in range(3):
            var on: bool = (seed_v + cx_i * 11 + cy_i * 7) % 3 != 0
            var win_col: Color = Color(0.99, 0.82, 0.48, 0.9) if on \
                else Color(0.18, 0.18, 0.30, 0.9)
            rr(Rect2(x + 26.0 + float(cx_i) * 74.0,
                y + 42.0 + float(cy_i) * 56.0, 34, 40), win_col, 4)
    # roof slab, parapet and gravel speckle
    rr(Rect2(x - 8, y - 16, w + 16, 24), Color(0.24, 0.20, 0.32), 7)
    rr(Rect2(x - 8, y - 16, w + 16, 8), Color(0.99, 0.72, 0.44, 0.85), 4)
    for i in range(10):
        var gx: float = x + 30.0 + float((seed_v * (i + 3)) % int(maxf(w - 60.0, 61.0)))
        circ(Vector2(gx, y - 4), 3.2, Color(1, 1, 1, 0.28))
    # rooftop furniture: water tower, AC box, vent
    var tx: float = x + w * 0.24
    if seed_v % 2 == 0:
        draw_line(Vector2(tx - 26, y - 16), Vector2(tx - 16, y - 78),
            Color(0.30, 0.22, 0.20), 8.0)
        draw_line(Vector2(tx + 26, y - 16), Vector2(tx + 16, y - 78),
            Color(0.30, 0.22, 0.20), 8.0)
        rr(Rect2(tx - 38, y - 140, 76, 66), Color(0.56, 0.38, 0.28), 12)
        var cap: PackedVector2Array = PackedVector2Array([
            Vector2(tx - 44, y - 136), Vector2(tx + 44, y - 136),
            Vector2(tx, y - 172)])
        draw_colored_polygon(cap, Color(0.42, 0.28, 0.22))
        draw_line(Vector2(tx - 38, y - 108), Vector2(tx + 38, y - 108),
            Color(0.40, 0.27, 0.20), 6.0)
    var ax: float = x + w * 0.68
    rr(Rect2(ax - 42, y - 58, 84, 44), Color(0.55, 0.60, 0.68), 8)
    circ(Vector2(ax, y - 36), 16.0, Color(0.34, 0.38, 0.46))
    for i2 in range(3):
        var ang: float = time * 7.0 + TAU * float(i2) / 3.0
        draw_line(Vector2(ax, y - 36),
            Vector2(ax, y - 36) + Vector2(cos(ang), sin(ang)) * 14.0,
            Color(0.78, 0.82, 0.90), 5.0)
    # clothesline with laundry
    var lx0: float = x + w * 0.42
    var lx1: float = x + w * 0.90
    draw_line(Vector2(lx0, y - 92), Vector2(lx0, y - 16), Color(0.30, 0.26, 0.30), 6.0)
    draw_line(Vector2(lx1, y - 92), Vector2(lx1, y - 16), Color(0.30, 0.26, 0.30), 6.0)
    draw_line(Vector2(lx0, y - 92), Vector2(lx1, y - 86), Color(0.90, 0.88, 0.84, 0.8), 3.0)
    var cloth_cols: Array = [Color(0.98, 0.62, 0.68), Color(0.55, 0.85, 0.95),
        Color(0.99, 0.86, 0.52)]
    for i3 in range(3):
        var cx2: float = lx0 + (lx1 - lx0) * (0.18 + float(i3) * 0.30)
        var flap: float = sin(time * 4.0 + float(i3) * 1.7 + float(seed_v)) * 5.0
        var cloth: PackedVector2Array = PackedVector2Array([
            Vector2(cx2 - 20, y - 90), Vector2(cx2 + 20, y - 88),
            Vector2(cx2 + 16 + flap, y - 48), Vector2(cx2 - 16 + flap, y - 50)])
        var cloth_col: Color = cloth_cols[i3 % 3]
        draw_colored_polygon(cloth, cloth_col)

func _draw_anchor(ad: Dictionary) -> void:
    var ap: Vector2 = ad["pos"]
    var c: Vector2 = Vector2(_sx(ap.x), ap.y)
    if c.x < -120.0 or c.x > W + 120.0:
        return
    var kind: int = int(ad["kind"])
    var in_range: bool = not grappled and pos.distance_to(ap) <= 560.0 \
        and pos.distance_to(ap) >= 110.0 and ap.y < pos.y - 60.0
    var pulse: float = 0.5 + 0.5 * sin(time * 4.4)
    if in_range:
        circ(c, 52.0 + pulse * 10.0, Color(0.99, 0.84, 0.44, 0.30))
        ring(c, 46.0 + pulse * 8.0, Color(0.99, 0.88, 0.52), 5.0)
    else:
        circ(c, 40.0, Color(0.99, 0.84, 0.44, 0.16))
        ring(c, 38.0, Color(0.99, 0.88, 0.52, 0.65), 4.0)
    if kind == 0:
        # crane arm reaching in from above with a hanging hook
        draw_line(Vector2(c.x - 190, c.y - 118), Vector2(c.x + 60, c.y - 118),
            Color(0.98, 0.66, 0.30), 14.0)
        draw_line(Vector2(c.x - 190, c.y - 118), Vector2(c.x - 190, c.y + 264),
            Color(0.88, 0.56, 0.26), 12.0)
        draw_line(Vector2(c.x - 190, c.y - 118), Vector2(c.x, c.y - 118),
            Color(0.60, 0.40, 0.24), 4.0)
        draw_line(Vector2(c.x, c.y - 118), c, Color(0.92, 0.90, 0.86), 5.0)
        circ(c + Vector2(0, -14), 10.0, Color(0.98, 0.66, 0.30))
    else:
        # leaning antenna mast rising from the far rooftop, cross bars
        # and a blinking beacon at the grapple point
        var base: Vector2 = Vector2(c.x + 178.0, c.y + 258.0)
        draw_line(base, c, Color(0.62, 0.66, 0.76), 9.0)
        draw_line(base + Vector2(-34, 0), base + Vector2(34, 0),
            Color(0.50, 0.54, 0.66), 8.0)
        for i in range(3):
            var t: float = 0.24 + float(i) * 0.24
            var mid: Vector2 = c.lerp(base, t)
            var half: float = 46.0 - float(i) * 10.0
            draw_line(Vector2(mid.x - half, mid.y), Vector2(mid.x + half, mid.y),
                Color(0.62, 0.66, 0.76), 6.0)
        var beacon_on: bool = int(time * 2.0) % 2 == 0
        circ(c + Vector2(0, -16), 9.0,
            Color(0.98, 0.36, 0.36) if beacon_on else Color(0.55, 0.28, 0.28))
    # the hook itself
    draw_arc(c + Vector2(0, 8), 17.0, PI * 0.9, PI * 2.25, 24,
        Color(0.99, 0.88, 0.52), 8.0, true)
    circ(c, 8.0, Color(0.99, 0.92, 0.62))
    if in_range:
        txt("TAP!", c.x, c.y - 62.0 + sin(time * 5.0) * 5.0, 28,
            Color(0.99, 0.92, 0.62), 140)

func _draw_parcel(pd: Dictionary) -> void:
    var pp: Vector2 = pd["pos"]
    var bob: float = sin(time * 3.2 + float(pd["phase"])) * 6.0
    var c: Vector2 = Vector2(_sx(pp.x), pp.y + bob)
    if c.x < -80.0 or c.x > W + 80.0:
        return
    circ(c, 36.0, Color(0.99, 0.84, 0.44, 0.28))
    rr(Rect2(c.x - 24, c.y - 19, 48, 40), Color(0.80, 0.58, 0.36), 6)
    rr(Rect2(c.x - 24, c.y - 19, 48, 12), Color(0.68, 0.47, 0.29), 5)
    draw_line(Vector2(c.x, c.y - 19), Vector2(c.x, c.y + 21),
        Color(0.98, 0.86, 0.52), 7.0)
    draw_line(Vector2(c.x - 24, c.y + 1), Vector2(c.x + 24, c.y + 1),
        Color(0.98, 0.86, 0.52), 6.0)
    star(c + Vector2(24, -22), 9.0, Color(1, 1, 1, 0.9), time * 3.0)

func _draw_courier() -> void:
    var c: Vector2 = Vector2(_sx(pos.x), pos.y)
    var lean: float = 0.18 if on_ground else clampf(vel.x / 1600.0, -0.1, 0.45)
    var fwd: Vector2 = Vector2(cos(lean), sin(lean))
    var down: Vector2 = Vector2(-sin(lean), cos(lean))
    # parcel backpack
    var pack_c: Vector2 = c - fwd * 26.0 - down * 12.0
    rr(Rect2(pack_c.x - 20, pack_c.y - 24, 40, 46), Color(0.80, 0.58, 0.36), 7)
    draw_line(pack_c + Vector2(0, -24), pack_c + Vector2(0, 22),
        Color(0.98, 0.86, 0.52), 6.0)
    # legs: running cycle on ground, tucked in the air
    if on_ground:
        var swing: float = sin(run_phase) * 30.0
        draw_line(c + down * 20.0, c + down * 48.0 + fwd * swing,
            Color(0.26, 0.34, 0.62), 14.0)
        draw_line(c + down * 20.0, c + down * 48.0 - fwd * swing,
            Color(0.22, 0.28, 0.52), 14.0)
        circ(c + down * 50.0 + fwd * (swing + 8.0), 8.5, Color(0.98, 0.52, 0.36))
        circ(c + down * 50.0 - fwd * (swing - 8.0), 8.5, Color(0.98, 0.52, 0.36))
    else:
        draw_line(c + down * 20.0, c + down * 44.0 - fwd * 20.0,
            Color(0.26, 0.34, 0.62), 14.0)
        draw_line(c + down * 20.0 + fwd * 8.0, c + down * 40.0 + fwd * 26.0,
            Color(0.22, 0.28, 0.52), 14.0)
        circ(c + down * 46.0 - fwd * 26.0, 8.5, Color(0.98, 0.52, 0.36))
        circ(c + down * 42.0 + fwd * 32.0, 8.5, Color(0.98, 0.52, 0.36))
    # torso in a teal courier jacket
    var torso: PackedVector2Array = PackedVector2Array([
        c - fwd * 15.0 - down * 26.0, c + fwd * 17.0 - down * 22.0,
        c + fwd * 19.0 + down * 24.0, c - fwd * 12.0 + down * 26.0])
    draw_colored_polygon(torso, Color(0.20, 0.72, 0.72))
    draw_line(c + fwd * 2.0 - down * 24.0, c + fwd * 4.0 + down * 24.0,
        Color(0.99, 0.86, 0.48), 6.0)
    # arms: up to the rope when grappled, pumping when running
    if grappled:
        var anchor_s: Vector2 = Vector2(_sx(grapple_anchor.x), grapple_anchor.y)
        var hand: Vector2 = c - down * 44.0 + fwd * 8.0
        draw_line(c - down * 14.0, hand, Color(0.20, 0.72, 0.72), 13.0)
        circ(hand, 8.5, Color(0.98, 0.80, 0.62))
        draw_line(anchor_s, hand, Color(0.98, 0.94, 0.86), 5.0)
        draw_line(anchor_s, hand, Color(0.99, 0.84, 0.44, 0.45), 10.0)
    elif on_ground:
        var pump: float = sin(run_phase) * 22.0
        draw_line(c - down * 12.0, c + down * 22.0 + fwd * pump,
            Color(0.20, 0.72, 0.72), 13.0)
        circ(c + down * 24.0 + fwd * pump, 8.0, Color(0.98, 0.80, 0.62))
    else:
        draw_line(c - down * 12.0, c - down * 40.0 + fwd * 26.0,
            Color(0.20, 0.72, 0.72), 13.0)
        circ(c - down * 42.0 + fwd * 28.0, 8.0, Color(0.98, 0.80, 0.62))
    # head, cap, ponytail
    var head: Vector2 = c + fwd * 10.0 - down * 44.0
    var tail_wave: float = sin(time * 8.0) * 7.0
    draw_line(head - fwd * 14.0, head - fwd * 42.0 + down * (16.0 + tail_wave),
        Color(0.34, 0.20, 0.14), 13.0)
    circ(head, 20.0, Color(0.98, 0.80, 0.62))
    var cap: PackedVector2Array = PackedVector2Array([
        head - fwd * 19.0 - down * 6.0, head + fwd * 17.0 - down * 10.0,
        head + fwd * 6.0 - down * 25.0, head - fwd * 12.0 - down * 23.0])
    draw_colored_polygon(cap, Color(0.98, 0.56, 0.32))
    draw_line(head + fwd * 14.0 - down * 8.0, head + fwd * 34.0 - down * 4.0,
        Color(0.98, 0.56, 0.32), 8.0)
    circ(head + fwd * 9.0 - down * 2.0, 3.4, Color(0.14, 0.10, 0.10))
    draw_arc(head + fwd * 8.0 + down * 6.0, 7.0, PI * 0.1, PI * 0.8, 14,
        Color(0.45, 0.26, 0.18), 3.0, true)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.26, 0.18, 0.48), Color(0.94, 0.52, 0.40))
    var shake: Vector2 = Vector2.ZERO
    if shake_t > 0.0:
        shake = Vector2(sin(time * 64.0), cos(time * 57.0)) * shake_t * 12.0
    # setting sun and early stars
    var sun: Vector2 = Vector2(1050.0 - cam_x * 0.04, 330.0)
    circ(sun, 96.0, Color(0.99, 0.72, 0.42, 0.35))
    circ(sun, 64.0, Color(0.99, 0.78, 0.46))
    for i in range(36):
        var sx: float = fmod(float(i) * 173.0 - cam_x * 0.06, W + 40.0)
        if sx < -20.0:
            sx += W + 40.0
        var sy: float = top_pad + 26.0 + float((i * 61) % 170)
        var tw: float = 0.4 + 0.6 * absf(sin(time * 1.8 + float(i) * 1.4))
        circ(Vector2(sx, sy), 2.4, Color(1, 1, 1, 0.65 * tw))
    _skyline(0.25, H - 60.0, Color(0.34, 0.24, 0.50, 0.85), 3, true)
    _skyline(0.5, H - 40.0, Color(0.27, 0.19, 0.42, 0.95), 7, true)
    # street far below, visible in the gaps
    rr(Rect2(0, H - 58, W, 58), Color(0.20, 0.18, 0.28), 0)
    for i2 in range(12):
        var mx: float = fmod(float(i2) * 140.0 - cam_x, W + 160.0)
        if mx < -80.0:
            mx += W + 160.0
        rr(Rect2(mx, H - 34, 64, 9), Color(0.99, 0.86, 0.48, 0.85), 4)
    for r in roofs:
        var rd: Dictionary = r
        _draw_roof(rd)
    # finish flag on the last rooftop
    var fx: float = _sx(finish_x)
    if fx > -120.0 and fx < W + 120.0:
        var last: Dictionary = roofs[roofs.size() - 1]
        var fy: float = float(last["y"])
        draw_line(Vector2(fx, fy - 16), Vector2(fx, fy - 190),
            Color(0.94, 0.94, 0.96), 8.0)
        var wave_off: float = sin(time * 6.0) * 7.0
        var flag: PackedVector2Array = PackedVector2Array([
            Vector2(fx, fy - 190), Vector2(fx + 92, fy - 168 + wave_off),
            Vector2(fx, fy - 140)])
        draw_colored_polygon(flag, Color(0.42, 0.90, 0.56))
        star(Vector2(fx + 30, fy - 166 + wave_off * 0.5), 13.0, Color.WHITE)
        txt("FINISH", fx + 6.0, fy - 208.0, 30, Color.WHITE, 220)
        circ(Vector2(fx, fy - 196), 9.0, Color(0.99, 0.86, 0.48))
    for a in anchors:
        var ad: Dictionary = a
        _draw_anchor(ad)
    for p in parcels:
        var pd: Dictionary = p
        if not bool(pd["taken"]):
            _draw_parcel(pd)
    for p2 in particles:
        var pd2: Dictionary = p2
        var ppos: Vector2 = pd2["pos"]
        var pcol: Color = pd2["col"]
        var a2: float = 1.0 - float(pd2["t"]) / 0.9
        circ(Vector2(_sx(ppos.x), ppos.y) + shake, 6.0 * a2 + 2.0,
            Color(pcol.r, pcol.g, pcol.b, a2))
    _draw_courier()
    # hearts, route progress, parcels
    for h in range(maxi(hearts, 0)):
        _draw_heart(Vector2(58.0 + float(h) * 48.0, top_pad + 36.0), 28.0,
            Color(0.97, 0.40, 0.46))
    var bar: Rect2 = Rect2(W * 0.5 - 260.0, top_pad + 18.0, 520.0, 26.0)
    rr(bar, Color(0, 0, 0, 0.45), 13)
    var frac: float = clampf(pos.x / finish_x, 0.0, 1.0)
    if frac > 0.0:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * frac, 26.0),
            Color(0.99, 0.72, 0.36), 13)
    rr_outline(bar, Color(1, 1, 1, 0.65), 13, 2)
    txt("ROUTE %d%%" % int(frac * 100.0), W * 0.5, top_pad + 38.0, 22,
        Color(0.26, 0.16, 0.10), 500)
    var dot_x: float = bar.position.x + bar.size.x * frac
    circ(Vector2(dot_x, top_pad + 31.0), 11.0, Color.WHITE)
    circ(Vector2(dot_x, top_pad + 31.0), 7.0, Color(0.20, 0.72, 0.72))
    txt("PARCELS %d/%d" % [parcels_got, parcels_total], W - 190.0,
        top_pad + 44.0, 28, Color(0.99, 0.88, 0.56), 260)
    var pill: Rect2 = Rect2(250, H - 44, W - 500, 38)
    rr(pill, Color(0.16, 0.12, 0.34, 0.94), 12)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Tap a glowing hook to swing. Tap again to let go!"
    txt(line, W * 0.5, H - 18, 23, Color.WHITE, W - 540.0)

extends "res://scripts/game_base.gd"
## Elevator Operator Tower — portrait management-lite. Run the lift
## in an 8-floor hotel: tap a floor button to send the cabin there,
## pick up waiting guests and deliver them to their floor before
## their patience runs out. Deliver 12 guests to win; 3 walk-outs
## and the manager shuts you down. The tower gets busier and the
## cabin faster as your delivered count climbs.

const FLOORS: int = 8
const QUOTA: int = 12
const CAPACITY: int = 4
const GUEST_COLS: Array = [Color(0.96, 0.45, 0.42), Color(0.45, 0.82, 0.98),
    Color(0.55, 0.92, 0.60), Color(0.99, 0.80, 0.38),
    Color(0.85, 0.60, 0.98), Color(0.99, 0.62, 0.42)]

var passengers: Array = []  # {floor, dest, patience, max_patience, onboard, col}
var elev_pos: float = 0.0   # in floors, 0 = ground
var target_floor: int = 0
var door_t: float = 0.0
var delivered: int = 0
var misses: int = 0
var spawn_t: float = 2.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Elevator Operator Tower",
        "tagline": "Mind the doors - guests are waiting!",
        "howto": ["Tap a floor button to send the lift there.",
            "Guests board automatically. Bubbles show their floor.",
            "Deliver each guest before their patience bar empties.",
            "Deliver 12 guests. Three walk-outs ends your shift!"],
        "bg": Color(0.10, 0.14, 0.30), "accent": Color(1.0, 0.82, 0.42),
        "accent2": Color(0.55, 0.90, 0.85)}

func start_game() -> void:
    passengers = []
    elev_pos = 0.0
    target_floor = 0
    door_t = 0.0
    delivered = 0
    misses = 0
    spawn_t = 2.4
    state = "play"
    particles = []
    _spawn_passenger(0, rng.randi_range(2, FLOORS - 1))
    _spawn_passenger(rng.randi_range(2, FLOORS - 1), 0)
    msg = "Guest at the lobby! Tap their floor to go."
    msg_t = 3.2
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("DELIVERED %d/%d   WALK-OUTS %d/3   ABOARD %d/%d" % [
            delivered, QUOTA, misses, _onboard_count(), CAPACITY])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-200, 200),
            rng.randf_range(-300, -60)), "t": 0.0, "col": col})

func _onboard_count() -> int:
    var n: int = 0
    for g in passengers:
        var gd: Dictionary = g
        if bool(gd["onboard"]):
            n += 1
    return n

func _waiting_at(f: int) -> int:
    var n: int = 0
    for g in passengers:
        var gd: Dictionary = g
        if not bool(gd["onboard"]) and int(gd["floor"]) == f:
            n += 1
    return n

func _spawn_passenger(force_floor: int = -1, force_dest: int = -1) -> bool:
    if passengers.size() >= 12:
        return false
    var from_f: int = force_floor
    if from_f < 0:
        from_f = rng.randi_range(0, FLOORS - 1)
    var dest: int = force_dest
    if dest < 0 or dest == from_f:
        dest = rng.randi_range(0, FLOORS - 1)
        while dest == from_f:
            dest = rng.randi_range(0, FLOORS - 1)
    var patience: float = maxf(20.0, 30.0 - float(delivered) * 0.7) \
        * rng.randf_range(0.92, 1.12)
    passengers.append({"floor": from_f, "dest": dest, "patience": patience,
        "max_patience": patience, "onboard": false,
        "col": GUEST_COLS[rng.randi_range(0, GUEST_COLS.size() - 1)]})
    return true

func _current_floor() -> int:
    return clampi(int(round(elev_pos)), 0, FLOORS - 1)

func set_target(f: int) -> bool:
    if state != "play" or f < 0 or f >= FLOORS:
        return false
    if f == _current_floor() and absf(elev_pos - float(f)) < 0.01 \
            and door_t <= 0.0:
        _arrive(f)
        return true
    target_floor = f
    _sfx("ui", 0.95 + float(f) * 0.03)
    return true

func _arrive(f: int) -> void:
    door_t = 0.65
    _sfx("pop", 1.1)
    var kept: Array = []
    var got_off: int = 0
    for g in passengers:
        var gd: Dictionary = g
        if bool(gd["onboard"]) and int(gd["dest"]) == f:
            got_off += 1
            delivered += 1
            var frac: float = clampf(float(gd["patience"]) /
                maxf(float(gd["max_patience"]), 1.0), 0.0, 1.0)
            var pts: int = 100 + int(frac * 50.0)
            if ctx != null:
                ctx.add_score(pts)
            _burst(_cabin_center(), Color(1.0, 0.86, 0.45), 18)
        else:
            kept.append(gd)
    passengers = kept
    if got_off > 0:
        _sfx("coin", 1.1)
        msg = "Delivered! %d of %d guests home." % [delivered, QUOTA]
        msg_t = 2.2
    if delivered >= QUOTA:
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.end_game(true, "TWELVE GUESTS DELIVERED - TOP OPERATOR!")
        _update_hud()
        return
    var aboard: int = _onboard_count()
    var boarded: int = 0
    for g2 in passengers:
        var gd2: Dictionary = g2
        if not bool(gd2["onboard"]) and int(gd2["floor"]) == f \
                and aboard < CAPACITY:
            gd2["onboard"] = true
            aboard += 1
            boarded += 1
    if boarded > 0:
        _sfx("tap", 1.15)
        if got_off == 0:
            msg = "%d guest%s aboard. Where to?" % [boarded,
                "s" if boarded > 1 else ""]
            msg_t = 2.0
    _update_hud()

func _walk_out(gd: Dictionary) -> void:
    misses += 1
    _sfx("hurt", 0.9)
    if misses >= 3:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "THREE WALK-OUTS - SHIFT OVER (%d/%d)" % [
                delivered, QUOTA])
    else:
        msg = "A guest stormed off! %d walk-outs of 3." % misses
        msg_t = 2.6
    _update_hud()

func _row_h() -> float:
    return (H - 150.0 - (top_pad + 96.0)) / float(FLOORS)

func _floor_center_y(f: float) -> float:
    return H - 150.0 - (f + 0.5) * _row_h()

func _cabin_center() -> Vector2:
    return Vector2(428.0, _floor_center_y(elev_pos))

func _button_rect(f: int) -> Rect2:
    var rh: float = _row_h()
    return Rect2(536.0, _floor_center_y(float(f)) - rh * 0.5 + 7.0,
        156.0, rh - 14.0)

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    for f in range(FLOORS):
        if _button_rect(f).has_point(p):
            return set_target(f)
    if p.x >= 28.0 and p.x <= 512.0 and p.y >= top_pad + 96.0 \
            and p.y <= H - 150.0:
        var f2: int = clampi(int((H - 150.0 - p.y) / _row_h()), 0, FLOORS - 1)
        return set_target(f2)
    _sfx("ui", 0.7)
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "play":
        spawn_t -= delta
        if spawn_t <= 0.0:
            spawn_t = maxf(1.9, 3.1 - float(delivered) * 0.09)
            if _spawn_passenger():
                _sfx("ui", 1.25)
        # patience
        var kept: Array = []
        for g in passengers:
            var gd: Dictionary = g
            gd["patience"] = float(gd["patience"]) - delta
            if float(gd["patience"]) <= 0.0:
                _walk_out(gd)
                if state != "play":
                    passengers = kept
                    return
            else:
                kept.append(gd)
        passengers = kept
        # cabin movement
        if door_t > 0.0:
            door_t -= delta
        elif absf(elev_pos - float(target_floor)) > 0.001:
            var speed: float = minf(2.3, 1.55 + float(delivered) * 0.06)
            var step: float = speed * delta
            var diff: float = float(target_floor) - elev_pos
            if absf(diff) <= step:
                elev_pos = float(target_floor)
                _arrive(target_floor)
            elif diff > 0.0:
                elev_pos += step
            else:
                elev_pos -= step
        _update_hud()
    var kept_p: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 600.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.95:
            kept_p.append(d)
    particles = kept_p

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    var cur: int = _current_floor()
    var dest: int = (cur + 3) % FLOORS
    var before: int = delivered
    var spawned: bool = _spawn_passenger(cur, dest)
    _arrive(cur)
    var aboard: int = _onboard_count()
    elev_pos = float(dest)
    target_floor = dest
    door_t = 0.0
    _arrive(dest)
    return {"ok": spawned and aboard >= 1 and delivered > before,
        "delivered": delivered, "aboard_before": aboard}

func _draw_guest(p: Vector2, col: Color, dest: int, frac: float,
        scale_f: float) -> void:
    var bob: float = sin(time * 5.0 + p.x * 0.05) * 2.0 * scale_f
    var feet: Vector2 = p + Vector2(0, bob)
    # body + head
    rr(Rect2(feet.x - 13.0 * scale_f, feet.y - 44.0 * scale_f,
        26.0 * scale_f, 44.0 * scale_f), col, int(10.0 * scale_f))
    circ(feet + Vector2(0, -56.0 * scale_f), 13.0 * scale_f,
        Color(0.98, 0.82, 0.66))
    circ(feet + Vector2(0, -62.0 * scale_f), 12.0 * scale_f,
        Color(0.30, 0.22, 0.16))
    # destination bubble
    var bubble: Vector2 = feet + Vector2(24.0 * scale_f, -78.0 * scale_f)
    circ(bubble, 19.0 * scale_f, Color.WHITE)
    ring(bubble, 19.0 * scale_f, Color(0.20, 0.24, 0.40), 3.0)
    txt(str(dest + 1), bubble.x, bubble.y + 9.0 * scale_f,
        int(30.0 * scale_f), Color(0.16, 0.20, 0.38), 40.0 * scale_f)
    # patience bar
    var bw: float = 52.0 * scale_f
    rr(Rect2(feet.x - bw * 0.5, feet.y + 6.0, bw, 8.0),
        Color(0, 0, 0, 0.45), 4)
    var bar_col: Color = Color(0.50, 0.95, 0.60) if frac > 0.45 else (
        Color(0.99, 0.80, 0.35) if frac > 0.22 else Color(0.96, 0.42, 0.38))
    rr(Rect2(feet.x - bw * 0.5, feet.y + 6.0, bw * clampf(frac, 0.0, 1.0), 8.0),
        bar_col, 4)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.09, 0.13, 0.30), Color(0.22, 0.20, 0.42))
    # dusk sky, moon, neighbouring rooftops
    circ(Vector2(498, top_pad + 42), 26, Color(0.97, 0.94, 0.82, 0.9))
    circ(Vector2(487, top_pad + 35), 22, Color(0.11, 0.15, 0.33))
    for i in range(26):
        var sx: float = float((i * 173) % 700) + 10.0
        var sy: float = top_pad + 16.0 + float((i * 97) % 180)
        circ(Vector2(sx, sy), 2.5, Color(1, 1, 1, 0.55))
    # delivered pips + walk-out marks
    for i in range(QUOTA):
        var pip: Vector2 = Vector2(52.0 + float(i) * 34.0, top_pad + 46.0)
        circ(pip, 13.0, Color(0.50, 0.95, 0.65) if i < delivered
            else Color(1, 1, 1, 0.20))
        if i < delivered:
            star(pip, 8.0, Color(0.10, 0.30, 0.16))
    for i in range(3):
        var mp: Vector2 = Vector2(W - 150.0 + float(i) * 52.0, top_pad + 46.0)
        var mc: Color = Color(0.96, 0.42, 0.38) if i < misses \
            else Color(1, 1, 1, 0.22)
        draw_line(mp + Vector2(-13, -13), mp + Vector2(13, 13), mc, 7.0)
        draw_line(mp + Vector2(13, -13), mp + Vector2(-13, 13), mc, 7.0)
    txt("DELIVERED", 52.0 + 5.5 * 34.0, top_pad + 84.0, 24,
        Color(1, 1, 1, 0.8), 300)
    # building shell
    var top_y: float = top_pad + 96.0
    var bot_y: float = H - 150.0
    rr(Rect2(20, top_y - 34, 500, bot_y - top_y + 40), Color(0.30, 0.26, 0.42), 16)
    rr(Rect2(20, top_y - 58, 500, 34), Color(0.42, 0.30, 0.24), 12)
    txt("HOTEL TOWER", 270.0, top_y - 33.0, 30, Color(1.0, 0.86, 0.50), 420)
    var rh: float = _row_h()
    for f in range(FLOORS):
        var fy: float = bot_y - float(f + 1) * rh
        var slab_y: float = bot_y - float(f) * rh
        rr(Rect2(28, fy + 4, 484, rh - 6),
            Color(0.38, 0.33, 0.52) if f % 2 == 0 else Color(0.34, 0.29, 0.48), 8)
        # lit windows behind the waiting area
        for wnd in range(3):
            var wx: float = 58.0 + float(wnd) * 104.0
            var lit: bool = (f * 3 + wnd) % 4 != 0
            rr(Rect2(wx, fy + 16, 62, rh - 42),
                Color(1.0, 0.86, 0.52, 0.55) if lit else Color(0.16, 0.18, 0.32, 0.8), 8)
            draw_line(Vector2(wx + 31, fy + 16), Vector2(wx + 31, fy + rh - 26),
                Color(0, 0, 0, 0.25), 3.0)
        rr(Rect2(24, slab_y - 6, 492, 12), Color(0.50, 0.40, 0.30), 5)
        txt(str(f + 1), 44.0, slab_y - 16.0, 26, Color(1, 1, 1, 0.75), 40)
    # shaft
    rr(Rect2(356, top_y + 2, 144, bot_y - top_y - 2), Color(0.10, 0.10, 0.20), 10)
    draw_line(Vector2(376, top_y + 4), Vector2(376, bot_y - 4),
        Color(0.65, 0.68, 0.78, 0.6), 4.0)
    draw_line(Vector2(480, top_y + 4), Vector2(480, bot_y - 4),
        Color(0.65, 0.68, 0.78, 0.6), 4.0)
    var cabin_c: Vector2 = _cabin_center()
    draw_line(Vector2(cabin_c.x, top_y + 4), Vector2(cabin_c.x, cabin_c.y - rh * 0.5),
        Color(0.85, 0.85, 0.90, 0.8), 4.0)
    # waiting guests
    for f2 in range(FLOORS):
        var idx: int = 0
        for g in passengers:
            var gd: Dictionary = g
            if not bool(gd["onboard"]) and int(gd["floor"]) == f2:
                if idx < 4:
                    var gp: Vector2 = Vector2(92.0 + float(idx) * 72.0,
                        bot_y - float(f2) * rh - 16.0)
                    var gcol: Color = gd["col"]
                    var frac: float = clampf(float(gd["patience"]) /
                        maxf(float(gd["max_patience"]), 1.0), 0.0, 1.0)
                    _draw_guest(gp, gcol, int(gd["dest"]), frac, 0.92)
                idx += 1
        if idx > 4:
            txt("+%d" % (idx - 4), 330.0, bot_y - float(f2) * rh - 40.0, 30,
                Color.WHITE, 60)
    # cabin
    var cabin: Rect2 = Rect2(cabin_c.x - 64.0, cabin_c.y - rh * 0.5 + 8.0,
        128.0, rh - 16.0)
    rr(Rect2(cabin.position.x - 4, cabin.position.y + 5, cabin.size.x + 8,
        cabin.size.y), Color(0, 0, 0, 0.4), 12)
    rr(cabin, Color(0.92, 0.72, 0.34), 12)
    rr(Rect2(cabin.position.x + 8, cabin.position.y + 8, cabin.size.x - 16,
        cabin.size.y - 16), Color(0.98, 0.90, 0.72), 9)
    # onboard guests
    var oidx: int = 0
    for g2 in passengers:
        var gd2: Dictionary = g2
        if bool(gd2["onboard"]):
            var gp2: Vector2 = Vector2(cabin_c.x - 42.0 + float(oidx) * 28.0,
                cabin.position.y + cabin.size.y - 14.0)
            var gcol2: Color = gd2["col"]
            var frac2: float = clampf(float(gd2["patience"]) /
                maxf(float(gd2["max_patience"]), 1.0), 0.0, 1.0)
            _draw_guest(gp2, gcol2, int(gd2["dest"]), frac2, 0.52)
            oidx += 1
    # doors slide open while loading
    var open_frac: float = clampf(door_t / 0.65, 0.0, 1.0) if door_t > 0.0 else 0.0
    var door_w: float = cabin.size.x * 0.5 * (1.0 - open_frac * 0.82)
    rr(Rect2(cabin.position.x + 4, cabin.position.y + 4, door_w,
        cabin.size.y - 8), Color(0.78, 0.60, 0.28, 0.92), 8)
    rr(Rect2(cabin.position.x + cabin.size.x - 4.0 - door_w,
        cabin.position.y + 4, door_w, cabin.size.y - 8),
        Color(0.78, 0.60, 0.28, 0.92), 8)
    rr_outline(cabin, Color(0.55, 0.40, 0.16), 12, 4)
    # floor indicator above cabin
    var ind: Rect2 = Rect2(cabin_c.x - 34.0, cabin.position.y - 40.0, 68.0, 34.0)
    rr(ind, Color(0.08, 0.08, 0.16, 0.95), 8)
    rr_outline(ind, Color(1.0, 0.82, 0.42, 0.8), 8, 2)
    var arrow: String = "^" if target_floor > elev_pos + 0.01 else (
        "v" if target_floor < elev_pos - 0.01 else "-")
    txt("%d %s" % [_current_floor() + 1, arrow], cabin_c.x,
        cabin.position.y - 15.0, 28, Color(1.0, 0.86, 0.48), 66)
    # floor buttons
    for f3 in range(FLOORS):
        var br: Rect2 = _button_rect(f3)
        var is_target: bool = f3 == target_floor and state == "play"
        var is_here: bool = f3 == _current_floor() \
            and absf(elev_pos - float(f3)) < 0.05
        var bc: Color = Color(0.20, 0.58, 0.50) if is_target else Color(0.24, 0.30, 0.52)
        if is_here:
            bc = Color(0.85, 0.62, 0.24)
        rr(Rect2(br.position.x, br.position.y + 5, br.size.x, br.size.y),
            Color(0, 0, 0, 0.35), 16)
        rr(br, bc, 16)
        rr_outline(br, Color(1.0, 0.86, 0.50) if is_target or is_here
            else Color(0.70, 0.80, 1.0, 0.6), 16, 3)
        txt(str(f3 + 1), br.position.x + 40.0, br.get_center().y + 20, 52,
            Color.WHITE, 70)
        var waiting: int = _waiting_at(f3)
        if waiting > 0:
            var badge: Vector2 = Vector2(br.position.x + br.size.x - 34.0,
                br.get_center().y)
            circ(badge, 24.0, Color(0.96, 0.45, 0.42))
            txt(str(waiting), badge.x, badge.y + 11, 32, Color.WHITE, 46)
        else:
            txt("floor", br.position.x + br.size.x - 38.0,
                br.get_center().y + 9, 24, Color(1, 1, 1, 0.55), 72)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var alpha: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * alpha + 2.0, Color(pcol.r, pcol.g, pcol.b, alpha))
    var pill: Rect2 = Rect2(40, H - 104, W - 80, 56)
    rr(pill, Color(0.07, 0.09, 0.22, 0.95), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Tap a floor button. Bubbles show where guests want to go."
    txt(line, W * 0.5, H - 68, 26, Color.WHITE, W - 110.0)

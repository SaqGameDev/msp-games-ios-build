extends "res://scripts/game_base.gd"
## Airport Runway Control — landscape. Planes queue to land or depart.
## Tap a plane, then tap a runway to clear it. Runways stay busy for a
## few seconds per movement; assigning a busy runway causes a delay
## penalty. Complete 14 movements to win; 3 planes timing out loses.

const QUOTA: int = 14
const MAX_LOST: int = 3
const CALLSIGNS: Array = ["SKY", "JET", "AIR", "SUN", "STAR", "WING", "BLUE", "GOLD"]
const PLANE_COLS: Array = [Color(0.95, 0.45, 0.40), Color(0.40, 0.75, 0.98),
    Color(0.99, 0.80, 0.35), Color(0.55, 0.92, 0.60), Color(0.85, 0.60, 0.98),
    Color(0.99, 0.62, 0.42)]

var planes: Array = []       # {id, call, kind, patience, max_pat, state, runway, prog, col}
var runways: Array = []      # {busy_t, plane_id}
var next_id: int = 1
var selected_id: int = -1
var done_count: int = 0
var lost_count: int = 0
var spawn_t: float = 0.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var flash_runway: int = -1
var flash_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Airport Runway Control",
        "tagline": "Clear every plane before patience runs out!",
        "howto": ["Tap a waiting plane to select it.",
            "Then tap a free runway to clear it.",
            "Busy runways cause a delay penalty.",
            "14 movements wins. 3 timeouts loses!"],
        "bg": Color(0.10, 0.22, 0.38), "accent": Color(0.99, 0.80, 0.35),
        "accent2": Color(0.45, 0.90, 0.80)}

func start_game() -> void:
    planes = []
    runways = [{"busy_t": 0.0, "plane_id": -1}, {"busy_t": 0.0, "plane_id": -1}]
    next_id = 1
    selected_id = -1
    done_count = 0
    lost_count = 0
    spawn_t = 3.5
    state = "play"
    particles = []
    flash_runway = -1
    flash_t = 0.0
    for i in range(3):
        _spawn_plane()
    msg = "Tap a plane, then tap a runway!"
    msg_t = 3.0
    _update_hud()

func _spawn_plane() -> void:
    var pat: float = clampf(30.0 - float(done_count) * 0.7, 18.0, 30.0)
    pat *= rng.randf_range(0.9, 1.1)
    var call: String = String(CALLSIGNS[rng.randi_range(0, CALLSIGNS.size() - 1)])
    call += " " + str(rng.randi_range(101, 989))
    var col: Color = PLANE_COLS[rng.randi_range(0, PLANE_COLS.size() - 1)]
    planes.append({"id": next_id, "call": call,
        "kind": "LAND" if rng.randf() < 0.5 else "DEPART",
        "patience": pat, "max_pat": pat, "state": "wait",
        "runway": -1, "prog": 0.0, "col": col})
    next_id += 1

func _waiting() -> Array:
    var out: Array = []
    for p in planes:
        var d: Dictionary = p
        if String(d["state"]) == "wait":
            out.append(d)
    return out

func _plane_by_id(pid: int) -> Dictionary:
    for p in planes:
        var d: Dictionary = p
        if int(d["id"]) == pid:
            return d
    return {}

func _runway_rect(i: int) -> Rect2:
    var y: float = H * 0.50 if i == 0 else H * 0.72
    return Rect2(50.0, y, W - 300.0, 92.0)

func _card_rect(i: int) -> Rect2:
    return Rect2(50.0 + float(i) * 238.0, top_pad + 8.0, 224.0, 128.0)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("MOVEMENTS %d/%d   TIMEOUTS %d/%d" % [done_count, QUOTA,
            lost_count, MAX_LOST])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220),
            rng.randf_range(-320, -60)), "t": 0.0, "col": col})

func assign_plane(pid: int, runway_i: int) -> bool:
    if state != "play" or runway_i < 0 or runway_i > 1:
        return false
    var plane: Dictionary = _plane_by_id(pid)
    if plane.is_empty() or String(plane["state"]) != "wait":
        return false
    var rw: Dictionary = runways[runway_i]
    if float(rw["busy_t"]) > 0.0:
        # conflict: delay penalty, plane keeps waiting
        plane["patience"] = maxf(1.0, float(plane["patience"]) - 4.0)
        _save_plane(plane)
        if ctx != null:
            ctx.add_score(-30)
        flash_runway = runway_i
        flash_t = 0.5
        _sfx("bad", 0.85)
        msg = "Runway %d busy! %s delayed -30" % [runway_i + 1, String(plane["call"])]
        msg_t = 2.2
        return false
    plane["state"] = "runway"
    plane["runway"] = runway_i
    plane["prog"] = 0.0
    _save_plane(plane)
    rw["busy_t"] = 3.6
    rw["plane_id"] = pid
    runways[runway_i] = rw
    selected_id = -1
    _sfx("power", 1.0)
    msg = "%s cleared on runway %d!" % [String(plane["call"]), runway_i + 1]
    msg_t = 2.0
    return true

func _save_plane(plane: Dictionary) -> void:
    for i in range(planes.size()):
        var d: Dictionary = planes[i]
        if int(d["id"]) == int(plane["id"]):
            planes[i] = plane
            return

func _complete_plane(pid: int) -> void:
    var plane: Dictionary = _plane_by_id(pid)
    if plane.is_empty():
        return
    var bonus: int = int(clampf(float(plane["patience"]), 0.0, 30.0)) * 2
    if ctx != null:
        ctx.add_score(100 + bonus)
    done_count += 1
    var rw_i: int = int(plane["runway"])
    var rect: Rect2 = _runway_rect(maxi(rw_i, 0))
    var col: Color = plane["col"]
    _burst(Vector2(rect.position.x + rect.size.x - 60.0, rect.get_center().y), col, 22)
    planes.erase(plane)
    _sfx("coin", 1.05)
    msg = "%s done! +%d" % [String(plane["call"]), 100 + bonus]
    msg_t = 2.0
    _update_hud()
    if done_count >= QUOTA:
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.end_game(true, "AIRPORT RUNNING SMOOTHLY - %d MOVEMENTS!" % done_count)

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    var wait: Array = _waiting()
    for i in range(wait.size()):
        if _card_rect(i).has_point(p):
            var d: Dictionary = wait[i]
            var pid: int = int(d["id"])
            if selected_id == pid:
                # second tap: auto-assign to any free runway
                for r in range(2):
                    var rw: Dictionary = runways[r]
                    if float(rw["busy_t"]) <= 0.0:
                        return assign_plane(pid, r)
                msg = "Both runways busy - wait a moment!"
                msg_t = 2.0
                _sfx("ui", 0.7)
                return true
            selected_id = pid
            _sfx("tap", 1.0)
            msg = "%s selected - tap a runway!" % String(d["call"])
            msg_t = 2.0
            return true
    for r in range(2):
        if _runway_rect(r).has_point(p):
            if selected_id >= 0:
                return assign_plane(selected_id, r)
            msg = "Select a waiting plane first!"
            msg_t = 1.8
            _sfx("ui", 0.7)
            return true
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
        if flash_t <= 0.0:
            flash_runway = -1
    if state == "play":
        spawn_t -= delta
        if spawn_t <= 0.0:
            spawn_t = clampf(4.6 - float(done_count) * 0.14, 2.8, 4.6)
            if _waiting().size() < 5 and done_count + _waiting().size() < QUOTA + 2:
                _spawn_plane()
                _sfx("pop", 0.9)
        # patience countdown
        var timed_out: Array = []
        for p in planes:
            var d: Dictionary = p
            if String(d["state"]) == "wait":
                d["patience"] = float(d["patience"]) - delta
                _save_plane(d)
                if float(d["patience"]) <= 0.0:
                    timed_out.append(d)
        for p in timed_out:
            var d2: Dictionary = p
            planes.erase(d2)
            if selected_id == int(d2["id"]):
                selected_id = -1
            lost_count += 1
            _sfx("hurt", 0.85)
            msg = "%s gave up and left! (%d/%d)" % [String(d2["call"]),
                lost_count, MAX_LOST]
            msg_t = 2.6
            _update_hud()
            if lost_count >= MAX_LOST and state == "play":
                state = "over"
                _sfx("lose")
                if ctx != null:
                    ctx.end_game(false, "TOO MANY TIMEOUTS - %d/%d DONE" % [
                        done_count, QUOTA])
        # runway operations
        for r in range(2):
            var rw: Dictionary = runways[r]
            if float(rw["busy_t"]) > 0.0:
                rw["busy_t"] = float(rw["busy_t"]) - delta
                var pid: int = int(rw["plane_id"])
                var plane: Dictionary = _plane_by_id(pid)
                if not plane.is_empty():
                    plane["prog"] = clampf(1.0 - float(rw["busy_t"]) / 3.6, 0.0, 1.0)
                    _save_plane(plane)
                if float(rw["busy_t"]) <= 0.0:
                    rw["busy_t"] = 0.0
                    rw["plane_id"] = -1
                    runways[r] = rw
                    if state == "play":
                        _complete_plane(pid)
                else:
                    runways[r] = rw
    var kept: Array = []
    for p in particles:
        var d3: Dictionary = p
        d3["t"] = float(d3["t"]) + delta
        var vel: Vector2 = d3["vel"]
        vel.y += 560.0 * delta
        d3["vel"] = vel
        var pos: Vector2 = d3["pos"]
        d3["pos"] = pos + vel * delta
        if float(d3["t"]) < 0.95:
            kept.append(d3)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    if _waiting().is_empty():
        _spawn_plane()
    var wait: Array = _waiting()
    var d: Dictionary = wait[0]
    var pid: int = int(d["id"])
    var free_r: int = -1
    for r in range(2):
        var rw: Dictionary = runways[r]
        if float(rw["busy_t"]) <= 0.0:
            free_r = r
    var before: int = done_count
    var assigned: bool = false
    if free_r >= 0:
        assigned = assign_plane(pid, free_r)
    var steps: int = 0
    while done_count <= before and steps < 120 and state == "play":
        process_game(0.1)
        steps += 1
        if not assigned:
            var w2: Array = _waiting()
            if not w2.is_empty():
                var d2: Dictionary = w2[0]
                for r in range(2):
                    var rw2: Dictionary = runways[r]
                    if float(rw2["busy_t"]) <= 0.0:
                        assigned = assign_plane(int(d2["id"]), r)
    return {"ok": assigned and done_count > before, "done": done_count,
        "assigned": assigned}

func _draw_plane_shape(center: Vector2, col: Color, s: float) -> void:
    # fuselage pointing right, wing, tail
    var body: PackedVector2Array = PackedVector2Array([
        center + Vector2(-52, -9) * s, center + Vector2(34, -11) * s,
        center + Vector2(56, 0) * s, center + Vector2(34, 11) * s,
        center + Vector2(-52, 9) * s])
    draw_colored_polygon(body, Color(0.96, 0.97, 1.0))
    var wing: PackedVector2Array = PackedVector2Array([
        center + Vector2(-6, 0) * s, center + Vector2(14, 0) * s,
        center + Vector2(-14, 30) * s, center + Vector2(-26, 30) * s])
    draw_colored_polygon(wing, col)
    var tail: PackedVector2Array = PackedVector2Array([
        center + Vector2(-52, -6) * s, center + Vector2(-38, -6) * s,
        center + Vector2(-48, -28) * s, center + Vector2(-58, -28) * s])
    draw_colored_polygon(tail, col)
    for i in range(5):
        circ(center + Vector2(-30 + float(i) * 15.0, -2) * s, 4.5 * s,
            Color(0.25, 0.45, 0.70))
    draw_line(center + Vector2(-52, 9) * s, center + Vector2(34, 11) * s, col, 5.0 * s)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.35, 0.62, 0.92), Color(0.62, 0.82, 0.98))
    # sun and clouds
    circ(Vector2(W - 110, top_pad + 30), 34, Color(1.0, 0.92, 0.55))
    for i in range(4):
        var cx: float = fmod(140.0 + float(i) * 330.0 + time * 14.0, W + 220.0) - 110.0
        var cy: float = top_pad + 6.0 + float(i % 2) * 26.0
        circ(Vector2(cx, cy), 26, Color(1, 1, 1, 0.75))
        circ(Vector2(cx + 34, cy + 6), 20, Color(1, 1, 1, 0.75))
        circ(Vector2(cx - 34, cy + 7), 18, Color(1, 1, 1, 0.75))
    # ground
    rr(Rect2(0, H * 0.44, W, H * 0.56), Color(0.42, 0.72, 0.42), 0)
    rr(Rect2(0, H * 0.44, W, 12), Color(0.52, 0.82, 0.50), 0)
    # waiting plane cards
    txt_left("WAITING PLANES - TAP ONE:", 50, top_pad + 2, 24, Color(0.10, 0.25, 0.45))
    var wait: Array = _waiting()
    if wait.is_empty():
        txt("No planes waiting...", W * 0.38, top_pad + 78, 28,
            Color(0.15, 0.35, 0.55), 520)
    for i in range(wait.size()):
        var d: Dictionary = wait[i]
        var rect: Rect2 = _card_rect(i)
        var is_sel: bool = int(d["id"]) == selected_id
        rr(Rect2(rect.position.x, rect.position.y + 5, rect.size.x, rect.size.y),
            Color(0, 0, 0, 0.25), 16)
        rr(rect, Color(1.0, 0.97, 0.82) if is_sel else Color(1, 1, 1, 0.94), 16)
        rr_outline(rect, Color(0.99, 0.72, 0.20) if is_sel else Color(0.45, 0.62, 0.85),
            16, 5 if is_sel else 3)
        var col: Color = d["col"]
        _draw_plane_shape(rect.get_center() + Vector2(0, -30), col, 0.95)
        var kind: String = String(d["kind"])
        txt("%s  %s" % [String(d["call"]), "LAND v" if kind == "LAND" else "DEPART ^"],
            rect.get_center().x, rect.position.y + 92, 25,
            Color(0.85, 0.35, 0.20) if kind == "LAND" else Color(0.15, 0.50, 0.30),
            rect.size.x - 8.0)
        var frac: float = clampf(float(d["patience"]) / float(d["max_pat"]), 0.0, 1.0)
        rr(Rect2(rect.position.x + 14, rect.position.y + 104, rect.size.x - 28, 14),
            Color(0, 0, 0, 0.18), 7)
        var bar_col: Color = Color(0.40, 0.85, 0.45)
        if frac < 0.3:
            bar_col = Color(0.95, 0.38, 0.32)
        elif frac < 0.55:
            bar_col = Color(0.99, 0.75, 0.30)
        rr(Rect2(rect.position.x + 14, rect.position.y + 104,
            (rect.size.x - 28.0) * frac, 14), bar_col, 7)
    # runways
    for r in range(2):
        var rect2: Rect2 = _runway_rect(r)
        var rw: Dictionary = runways[r]
        var busy: bool = float(rw["busy_t"]) > 0.0
        rr(rect2, Color(0.30, 0.32, 0.38), 10)
        if flash_runway == r:
            rr_outline(rect2, Color(0.95, 0.35, 0.30), 10, 6)
        elif not busy and selected_id >= 0:
            rr_outline(rect2, Color(0.55, 1.0, 0.60), 10, 5)
        else:
            rr_outline(rect2, Color(1, 1, 1, 0.55), 10, 3)
        # centre dashes
        var dash_x: float = rect2.position.x + 26.0
        while dash_x < rect2.position.x + rect2.size.x - 60.0:
            rr(Rect2(dash_x, rect2.get_center().y - 4, 44, 8), Color(1, 1, 1, 0.85), 3)
            dash_x += 78.0
        txt("RUNWAY %d" % (r + 1), rect2.position.x + 96, rect2.position.y + 30, 26,
            Color(1, 1, 1, 0.9), 180)
        txt("BUSY" if busy else "FREE", rect2.position.x + rect2.size.x - 70,
            rect2.position.y + 30, 26,
            Color(0.99, 0.62, 0.45) if busy else Color(0.60, 1.0, 0.65), 130)
        if busy:
            var plane: Dictionary = _plane_by_id(int(rw["plane_id"]))
            if not plane.is_empty():
                var prog: float = float(plane["prog"])
                var px: float = rect2.position.x + 90.0 + prog * (rect2.size.x - 180.0)
                var lift: float = 0.0
                if String(plane["kind"]) == "DEPART":
                    lift = -prog * prog * 46.0
                else:
                    lift = -(1.0 - prog) * (1.0 - prog) * 46.0
                var pcol: Color = plane["col"]
                _draw_plane_shape(Vector2(px, rect2.get_center().y + 8.0 + lift), pcol, 1.25)
                txt(String(plane["call"]), px, rect2.position.y + rect2.size.y - 10,
                    22, Color.WHITE, 200)
    # control tower
    var tx: float = W - 165.0
    rr(Rect2(tx - 26, H * 0.58, 52, H * 0.34), Color(0.88, 0.90, 0.94), 6)
    rr(Rect2(tx - 52, H * 0.58 - 58, 104, 62), Color(0.30, 0.55, 0.80), 10)
    rr_outline(Rect2(tx - 52, H * 0.58 - 58, 104, 62), Color(0.15, 0.30, 0.50), 10, 4)
    rr(Rect2(tx - 60, H * 0.58 - 72, 120, 16), Color(0.85, 0.40, 0.32), 6)
    draw_line(Vector2(tx, H * 0.58 - 72), Vector2(tx, H * 0.58 - 112),
        Color(0.3, 0.3, 0.35), 5.0)
    circ(Vector2(tx, H * 0.58 - 116), 8,
        Color(0.95, 0.35, 0.30) if int(time * 2.0) % 2 == 0 else Color(0.6, 0.25, 0.22))
    txt("TOWER", tx, H * 0.58 + 34, 22, Color(0.25, 0.32, 0.45), 120)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol2: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a + 2.0, Color(pcol2.r, pcol2.g, pcol2.b, a))
    var pill: Rect2 = Rect2(W * 0.5 - 360, top_pad - 64, 720, 48)
    rr(pill, Color(0.08, 0.20, 0.38, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Tap plane, tap runway. Double-tap plane = auto runway."
    txt(line, W * 0.5, top_pad - 33, 26, Color.WHITE, 700)

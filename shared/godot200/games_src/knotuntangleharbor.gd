extends "res://scripts/game_base.gd"
## Knot Untangle Harbor — portrait 720x1280. Fishing ropes between
## harbour buoys have tangled into a knot. Drag the buoys around the
## dock until no rope crosses another. The crossing counter updates
## live and crossed ropes flash a red X where they tangle. Untangle
## all 3 knots before the tide clock runs out.

const LEVELS: int = 3
const TIME_LIMIT: float = 330.0
const OUTER: Array = [4, 5, 6]
const PERMS: Array = [[2, 0, 3, 1], [2, 4, 1, 3, 0], [3, 0, 4, 1, 5, 2]]
const CENTRE_OFF: Array = [Vector2(0.63, 0.40), Vector2(0.37, 0.55),
    Vector2(0.61, 0.56)]

var level_i: int = 0
var time_left: float = TIME_LIMIT
var state: String = "play"  # play | clear | over
var state_t: float = 0.0
var nodes: Array = []       # Vector2 positions, last node is the anchor buoy
var solution: Array = []    # Vector2 untangled positions
var edges: Array = []       # [a, b] index pairs
var crossings: int = 0
var crossing_pts: Array = []
var drag_idx: int = -1
var moves: int = 0
var hint_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Knot Untangle Harbor",
        "tagline": "Drag the buoys. Zero crossings!",
        "howto": ["Drag each numbered buoy around the dock.",
            "Red X marks show where ropes cross each other.",
            "Get the crossing counter to zero to untangle.",
            "Clear 3 knots before the tide clock ends!"],
        "bg": Color(0.08, 0.28, 0.42), "accent": Color(0.99, 0.76, 0.36),
        "accent2": Color(0.50, 0.92, 0.85)}

func start_game() -> void:
    level_i = 0
    time_left = TIME_LIMIT
    moves = 0
    particles = []
    _load_level(0)
    _update_hud()

func _play_rect() -> Rect2:
    return Rect2(56, top_pad + 128.0, W - 112.0, H - top_pad - 392.0)

func _solution_layout(outer: int) -> Array:
    var rect: Rect2 = _play_rect()
    var centre: Vector2 = rect.get_center()
    var layout: Array = []
    var rx: float = rect.size.x * 0.42
    var ry: float = rect.size.y * 0.42
    for i in range(outer):
        var ang: float = -PI * 0.5 + TAU * float(i) / float(outer)
        layout.append(centre + Vector2(cos(ang) * rx, sin(ang) * ry))
    layout.append(centre)
    return layout

func _load_level(i: int) -> void:
    level_i = i
    state = "play"
    state_t = 0.0
    drag_idx = -1
    hint_t = 0.0
    var outer: int = int(OUTER[i])
    solution = _solution_layout(outer)
    var perm: Array = PERMS[i]
    nodes = []
    for k in range(outer):
        var src: int = int(perm[k])
        var p: Vector2 = solution[src]
        nodes.append(p)
    var rect: Rect2 = _play_rect()
    var off: Vector2 = CENTRE_OFF[i]
    nodes.append(Vector2(rect.position.x + rect.size.x * off.x,
        rect.position.y + rect.size.y * (off.y - 0.22)))
    edges = []
    for k in range(outer):
        edges.append([k, (k + 1) % outer])
        edges.append([k, outer])
    crossings = count_crossings()
    msg = "Knot %d: %d buoys, %d crossings. Drag them apart!" % [
        i + 1, outer + 1, crossings]
    msg_t = 3.4
    _update_hud()

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("KNOT %d/%d   CROSSINGS %d   %ds" % [mini(level_i + 1, LEVELS),
        LEVELS, crossings, int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220),
            rng.randf_range(-330, -50)), "t": 0.0, "col": col})

func _orient(a: Vector2, b: Vector2, c: Vector2) -> float:
    return (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)

func _seg_cross_point(p1: Vector2, p2: Vector2, p3: Vector2,
        p4: Vector2) -> Vector2:
    var d1: float = _orient(p3, p4, p1)
    var d2: float = _orient(p3, p4, p2)
    var d3: float = _orient(p1, p2, p3)
    var d4: float = _orient(p1, p2, p4)
    var proper: bool = ((d1 > 0.0 and d2 < 0.0) or (d1 < 0.0 and d2 > 0.0)) and \
        ((d3 > 0.0 and d4 < 0.0) or (d3 < 0.0 and d4 > 0.0))
    if not proper:
        return Vector2(-9999, -9999)
    var denom: float = (p2.x - p1.x) * (p4.y - p3.y) - (p2.y - p1.y) * (p4.x - p3.x)
    if absf(denom) < 0.0001:
        return (p1 + p2 + p3 + p4) * 0.25
    var t: float = ((p3.x - p1.x) * (p4.y - p3.y) -
        (p3.y - p1.y) * (p4.x - p3.x)) / denom
    return p1 + (p2 - p1) * t

func count_crossings() -> int:
    crossing_pts = []
    var n: int = 0
    for i in range(edges.size()):
        var e1: Array = edges[i]
        var a1: int = int(e1[0])
        var b1: int = int(e1[1])
        for j in range(i + 1, edges.size()):
            var e2: Array = edges[j]
            var a2: int = int(e2[0])
            var b2: int = int(e2[1])
            if a1 == a2 or a1 == b2 or b1 == a2 or b1 == b2:
                continue
            var p1: Vector2 = nodes[a1]
            var p2: Vector2 = nodes[b1]
            var p3: Vector2 = nodes[a2]
            var p4: Vector2 = nodes[b2]
            var hit: Vector2 = _seg_cross_point(p1, p2, p3, p4)
            if hit.x > -9000.0:
                n += 1
                crossing_pts.append(hit)
    return n

func _refresh_crossings() -> void:
    var before: int = crossings
    crossings = count_crossings()
    if crossings < before:
        _sfx("pop", 1.1)
    _update_hud()

func _check_untangled() -> bool:
    crossings = count_crossings()
    _update_hud()
    if state == "play" and crossings == 0:
        state = "clear"
        state_t = 1.7
        drag_idx = -1
        _add(300 + level_i * 100)
        _sfx("coin", 1.1)
        _sfx("power", 0.9)
        var rect: Rect2 = _play_rect()
        _burst(rect.get_center(), Color(0.50, 0.95, 0.75), 34)
        _burst(rect.get_center(), Color(0.99, 0.85, 0.45), 20)
        msg = "Knot %d untangled - zero crossings!" % (level_i + 1)
        msg_t = 2.8
        return true
    return false

func _finish(won: bool) -> void:
    state = "over"
    _update_hud()
    if ctx == null:
        return
    if won:
        _add(int(time_left))
        ctx.end_game(true, "HARBOR UNTANGLED - MASTER OF KNOTS!")
    else:
        ctx.end_game(false, "THE TIDE CAME IN ON KNOT %d" % (level_i + 1))

func _reset_rect() -> Rect2:
    return Rect2(56, H - 232, 272, 78)

func _hint_rect() -> Rect2:
    return Rect2(W - 328, H - 232, 272, 78)

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    if _reset_rect().has_point(p):
        var keep_level: int = level_i
        _load_level(keep_level)
        msg = "Knot reset to its tangled start."
        msg_t = 2.0
        _sfx("ui")
        return true
    if _hint_rect().has_point(p):
        hint_t = 2.6
        time_left = maxf(0.0, time_left - 10.0)
        msg = "Ghost rings show one untangled layout. -10s"
        msg_t = 2.6
        _sfx("power", 1.2)
        _update_hud()
        return true
    var best: int = -1
    var best_d: float = 72.0
    for i in range(nodes.size()):
        var np: Vector2 = nodes[i]
        var dist: float = p.distance_to(np)
        if dist < best_d:
            best_d = dist
            best = i
    if best >= 0:
        drag_idx = best
        moves += 1
        _sfx("tap", 1.0)
        return true
    _sfx("ui", 0.7)
    return false

func _drag_to(p: Vector2) -> void:
    if state != "play" or drag_idx < 0:
        return
    var rect: Rect2 = _play_rect()
    var clamped: Vector2 = Vector2(
        clampf(p.x, rect.position.x + 24.0, rect.position.x + rect.size.x - 24.0),
        clampf(p.y, rect.position.y + 24.0, rect.position.y + rect.size.y - 24.0))
    nodes[drag_idx] = clamped
    _refresh_crossings()

func _release() -> void:
    if drag_idx >= 0:
        drag_idx = -1
        if not _check_untangled():
            if crossings == 1:
                msg = "One crossing left - nearly there!"
                msg_t = 1.8
            elif crossings > 0:
                msg = "%d crossings left. Keep dragging!" % crossings
                msg_t = 1.6

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if hint_t > 0.0:
        hint_t -= delta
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
            if level_i + 1 >= LEVELS:
                _finish(true)
            else:
                _load_level(level_i + 1)
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 620.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.0:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))
    elif event is InputEventScreenDrag:
        _drag_to(press_pos(event))
    elif is_release(event):
        _release()

func smoke_exercise() -> Dictionary:
    start_game()
    var start_crossings: int = crossings
    nodes = solution.duplicate()
    var solved: int = count_crossings()
    crossings = solved
    var cleared: bool = _check_untangled()
    return {"ok": start_crossings > 0 and solved == 0 and cleared,
        "start_crossings": start_crossings, "solved_crossings": solved}

func _draw_boat(p: Vector2, hull: Color, flip: float) -> void:
    var pts := PackedVector2Array([p + Vector2(-62 * flip, 0),
        p + Vector2(62 * flip, 0), p + Vector2(40 * flip, 34),
        p + Vector2(-40 * flip, 34)])
    draw_colored_polygon(pts, hull)
    draw_line(p + Vector2(0, 0), p + Vector2(0, -74), Color(0.45, 0.32, 0.18), 6.0)
    var sail := PackedVector2Array([p + Vector2(4 * flip, -72),
        p + Vector2(4 * flip, -8), p + Vector2(46 * flip, -8)])
    draw_colored_polygon(sail, Color(0.97, 0.95, 0.90))
    var sail2 := PackedVector2Array([p + Vector2(-4 * flip, -64),
        p + Vector2(-4 * flip, -8), p + Vector2(-38 * flip, -8)])
    draw_colored_polygon(sail2, Color(0.99, 0.82, 0.45))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.35, 0.62, 0.82), Color(0.72, 0.86, 0.92))
    circ(Vector2(84, top_pad + 52), 34, Color(0.99, 0.88, 0.52))
    for i in range(3):
        var cx: float = 220.0 + float(i) * 210.0 + sin(time * 0.3 + float(i)) * 10.0
        circ(Vector2(cx, top_pad + 44), 26, Color(1, 1, 1, 0.9))
        circ(Vector2(cx + 30, top_pad + 52), 20, Color(1, 1, 1, 0.9))
    # lighthouse on the headland
    rr(Rect2(W - 104, top_pad + 40, 44, 118), Color(0.96, 0.94, 0.90), 8)
    rr(Rect2(W - 104, top_pad + 74, 44, 26), Color(0.90, 0.36, 0.32), 4)
    rr(Rect2(W - 104, top_pad + 122, 44, 26), Color(0.90, 0.36, 0.32), 4)
    circ(Vector2(W - 82, top_pad + 34), 15, Color(0.99, 0.88, 0.52))
    var beam := PackedVector2Array([Vector2(W - 82, top_pad + 34),
        Vector2(W - 300, top_pad + 6 + sin(time * 0.8) * 22.0),
        Vector2(W - 300, top_pad + 66 + sin(time * 0.8) * 22.0)])
    draw_colored_polygon(beam, Color(0.99, 0.92, 0.60, 0.20))
    # sea and dock
    rr(Rect2(0, H - 330, W, 330), Color(0.12, 0.46, 0.66), 0)
    for i in range(8):
        var wx: float = float(i) * 96.0 + sin(time * 2.2 + float(i) * 1.3) * 9.0
        draw_arc(Vector2(wx, H - 300), 30, PI * 1.08, PI * 1.92, 18,
            Color(0.75, 0.92, 1.0, 0.75), 4.0, true)
        draw_arc(Vector2(wx + 44, H - 262), 22, PI * 1.08, PI * 1.92, 16,
            Color(1, 1, 1, 0.30), 3.0, true)
    _draw_boat(Vector2(112, H - 330), Color(0.90, 0.42, 0.36), 1.0)
    _draw_boat(Vector2(W - 112, H - 322), Color(0.30, 0.58, 0.88), -1.0)
    # play board (weathered dock planks)
    var rect: Rect2 = _play_rect()
    rr(Rect2(rect.position.x - 6, rect.position.y + 10, rect.size.x + 12,
        rect.size.y), Color(0, 0, 0, 0.25), 24)
    rr(rect, Color(0.62, 0.46, 0.30), 24)
    rr_outline(rect, Color(0.42, 0.29, 0.16), 24, 5)
    var plank_y: float = rect.position.y + 58.0
    while plank_y < rect.position.y + rect.size.y - 20.0:
        draw_line(Vector2(rect.position.x + 14, plank_y),
            Vector2(rect.position.x + rect.size.x - 14, plank_y),
            Color(0, 0, 0, 0.16), 4.0)
        plank_y += 58.0
    # crossing counter banner
    var banner_col: Color = Color(0.30, 0.82, 0.50) if crossings == 0 else Color(0.92, 0.46, 0.34)
    rr(Rect2(W * 0.5 - 196, top_pad + 62, 392, 56), banner_col, 16)
    rr_outline(Rect2(W * 0.5 - 196, top_pad + 62, 392, 56), Color(1, 1, 1, 0.8), 16, 3)
    txt("CROSSINGS: %d" % crossings, W * 0.5, top_pad + 101, 36, Color.WHITE, 380)
    # hint ghosts
    if hint_t > 0.0:
        for i in range(solution.size()):
            var sp: Vector2 = solution[i]
            ring(sp, 36, Color(1, 1, 1, 0.75), 4.0)
            txt(str(i + 1), sp.x, sp.y + 10, 30, Color(1, 1, 1, 0.85), 60)
    # ropes
    for e in edges:
        var pair: Array = e
        var a: Vector2 = nodes[int(pair[0])]
        var b: Vector2 = nodes[int(pair[1])]
        draw_line(a + Vector2(0, 5), b + Vector2(0, 5), Color(0, 0, 0, 0.28), 13.0)
        draw_line(a, b, Color(0.52, 0.36, 0.18), 11.0)
        draw_line(a, b, Color(0.80, 0.62, 0.36), 5.0)
        var mid: Vector2 = a.lerp(b, 0.5)
        circ(mid, 5, Color(0.62, 0.46, 0.24))
    # crossing X marks
    var pulse: float = 0.5 + 0.5 * sin(time * 5.0)
    for cp in crossing_pts:
        var c: Vector2 = cp
        circ(c, 17.0 + pulse * 4.0, Color(0.95, 0.32, 0.28, 0.92))
        draw_line(c + Vector2(-9, -9), c + Vector2(9, 9), Color.WHITE, 5.0)
        draw_line(c + Vector2(-9, 9), c + Vector2(9, -9), Color.WHITE, 5.0)
    # buoys
    var buoy_cols: Array = [Color(0.92, 0.42, 0.38), Color(0.99, 0.72, 0.30),
        Color(0.40, 0.82, 0.55), Color(0.38, 0.66, 0.95),
        Color(0.72, 0.52, 0.95), Color(0.96, 0.55, 0.75),
        Color(0.45, 0.88, 0.85)]
    for i in range(nodes.size()):
        var np: Vector2 = nodes[i]
        var is_anchor: bool = i == nodes.size() - 1
        var bob: float = sin(time * 2.4 + float(i) * 1.2) * 3.0
        var c2: Vector2 = np + Vector2(0, bob)
        circ(c2 + Vector2(0, 8), 40, Color(0, 0, 0, 0.28))
        var col: Color = buoy_cols[i % buoy_cols.size()]
        if is_anchor:
            col = Color(0.30, 0.34, 0.44)
        circ(c2, 39, col)
        ring(c2, 39, Color(0.20, 0.16, 0.12), 5.0)
        circ(c2, 27, Color(1, 1, 1, 0.92))
        if is_anchor:
            txt("A", c2.x, c2.y + 13, 38, Color(0.22, 0.26, 0.36), 54)
        else:
            txt(str(i + 1), c2.x, c2.y + 13, 38, Color(0.22, 0.26, 0.36), 54)
        circ(c2 + Vector2(-15, -17), 7, Color(1, 1, 1, 0.75))
        if drag_idx == i:
            ring(c2, 52.0 + pulse * 5.0, Color(0.99, 0.85, 0.45), 5.0)
    if state == "clear":
        txt("UNTANGLED!", W * 0.5, rect.get_center().y - rect.size.y * 0.34,
            54, Color(0.20, 0.85, 0.48), 520)
    # buttons
    var rb: Rect2 = _reset_rect()
    rr(Rect2(rb.position.x, rb.position.y + 6, rb.size.x, rb.size.y),
        Color(0, 0, 0, 0.32), 20)
    rr(rb, Color(0.28, 0.48, 0.72), 20)
    rr_outline(rb, Color(1, 1, 1, 0.8), 20, 3)
    txt("RESET KNOT", rb.get_center().x, rb.get_center().y + 15, 36,
        Color.WHITE, rb.size.x - 14.0)
    var hb: Rect2 = _hint_rect()
    rr(Rect2(hb.position.x, hb.position.y + 6, hb.size.x, hb.size.y),
        Color(0, 0, 0, 0.32), 20)
    rr(hb, Color(0.92, 0.62, 0.26), 20)
    rr_outline(hb, Color(1, 1, 1, 0.8), 20, 3)
    txt("HINT -10s", hb.get_center().x, hb.get_center().y + 15, 36,
        Color.WHITE, hb.size.x - 14.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var alpha: float = 1.0 - float(pd["t"])
        circ(ppos, 6.0 * alpha + 2.0, Color(pcol.r, pcol.g, pcol.b, alpha))
    var pill := Rect2(50, H - 118, W - 100, 52)
    rr(pill, Color(0.04, 0.18, 0.30, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Anchor buoy A stays roped to every buoy."
    txt(line, W * 0.5, H - 84, 25, Color.WHITE, W - 130.0)

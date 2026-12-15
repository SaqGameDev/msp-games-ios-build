extends "res://scripts/game_base.gd"
## Ant Colony Trails — portrait path drawing. Drag a pheromone trail
## from the nest at the bottom to the food at the top, steering around
## ponds and rocks. A valid trail sends the ants marching; three
## failed trails on one level ends the picnic. Three levels, each
## with more obstacles. Starting a new drag clears the old trail.

const LEVELS: int = 3
const MAX_FAILS: int = 3
# obstacles per level: [x_frac, y_frac, radius_at_720_wide, kind] kind 0 pond 1 rock
const LEVEL_OBSTACLES: Array = [
    [[0.50, 0.53, 100.0, 0], [0.30, 0.36, 58.0, 1], [0.72, 0.68, 58.0, 1]],
    [[0.38, 0.62, 92.0, 0], [0.68, 0.40, 88.0, 0], [0.20, 0.34, 54.0, 1],
        [0.82, 0.72, 54.0, 1]],
    [[0.50, 0.66, 90.0, 0], [0.28, 0.44, 84.0, 0], [0.74, 0.34, 80.0, 1],
        [0.16, 0.74, 50.0, 1], [0.86, 0.56, 50.0, 1]],
]

var level: int = 0
var fails: int = 0
var state: String = "draw"      # draw | marching | over
var trail: Array = []           # Vector2 points being drawn / marched
var drawing: bool = false
var march_t: float = 0.0
var march_len: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var bad_flash_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Ant Colony Trails",
        "tagline": "Draw a trail and march the ants to the picnic!",
        "howto": ["Drag from the nest (bottom) to the food (top).",
            "Your trail must not cross a pond or a rock.",
            "Shorter trails earn more points. 3 levels!",
            "3 failed trails on a level and the picnic is over."],
        "bg": Color(0.16, 0.34, 0.18), "accent": Color(0.99, 0.78, 0.35),
        "accent2": Color(0.55, 0.90, 0.55)}

func start_game() -> void:
    level = 0
    fails = 0
    state = "draw"
    trail = []
    drawing = false
    march_t = 0.0
    march_len = 0.0
    particles = []
    bad_flash_t = 0.0
    msg = "Drag a trail from the nest to the food!"
    msg_t = 3.4
    _update_hud()

func _nest_pos() -> Vector2:
    return Vector2(W * 0.50, H * 0.855)

func _food_pos() -> Vector2:
    return Vector2(W * 0.50, top_pad + 128.0)

func _obstacles() -> Array:
    var out: Array = []
    var defs: Array = LEVEL_OBSTACLES[level]
    var scale: float = W / 720.0
    for d in defs:
        var def: Array = d
        out.append({"pos": Vector2(float(def[0]) * W, float(def[1]) * H),
            "r": float(def[2]) * scale, "kind": int(def[3])})
    return out

func _length_limit() -> float:
    return _nest_pos().distance_to(_food_pos()) * 1.95

func _trail_length(points: Array) -> float:
    var total: float = 0.0
    for i in range(1, points.size()):
        var a: Vector2 = points[i - 1]
        var b: Vector2 = points[i]
        total += a.distance_to(b)
    return total

func _segment_hits_circle(a: Vector2, b: Vector2, center: Vector2, r: float) -> bool:
    var ab: Vector2 = b - a
    var len2: float = ab.length_squared()
    var t: float = 0.0
    if len2 > 0.001:
        t = clampf((center - a).dot(ab) / len2, 0.0, 1.0)
    var closest: Vector2 = a + ab * t
    return closest.distance_to(center) < r

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("LEVEL %d/%d   FAILS %d/%d" % [level + 1, LEVELS, fails, MAX_FAILS])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-200, 200),
            rng.randf_range(-300, -60)), "t": 0.0, "col": col})

func _fail(reason: String) -> bool:
    fails += 1
    bad_flash_t = 0.6
    _sfx("bad", 0.9)
    msg = reason + "  (%d/%d fails)" % [fails, MAX_FAILS]
    msg_t = 3.0
    _update_hud()
    if fails >= MAX_FAILS and state != "over":
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "TRAIL LOST ON LEVEL %d" % (level + 1))
    return false

func submit_trail(points: Array) -> bool:
    if state != "draw":
        return false
    trail = points.duplicate()
    if points.size() < 2:
        return _fail("Trail too short - drag all the way!")
    var first: Vector2 = points[0]
    var last: Vector2 = points[points.size() - 1]
    if first.distance_to(_nest_pos()) > 130.0:
        return _fail("Start your trail at the nest!")
    if last.distance_to(_food_pos()) > 130.0:
        return _fail("End your trail at the food!")
    var obstacles: Array = _obstacles()
    for i in range(1, points.size()):
        var a: Vector2 = points[i - 1]
        var b: Vector2 = points[i]
        for ob in obstacles:
            var o: Dictionary = ob
            var opos: Vector2 = o["pos"]
            if _segment_hits_circle(a, b, opos, float(o["r"]) + 6.0):
                var what: String = "pond" if int(o["kind"]) == 0 else "rock"
                return _fail("Trail crosses a %s - go around!" % what)
    var length: float = _trail_length(points)
    if length > _length_limit():
        return _fail("Trail too long - find a shorter route!")
    # valid: ants march, score by efficiency
    var efficiency: float = clampf(1.0 - length / _length_limit(), 0.0, 1.0)
    var pts: int = 200 + int(efficiency * 300.0)
    if ctx != null:
        ctx.add_score(pts)
    state = "marching"
    march_t = 0.0
    march_len = length
    _sfx("good", 1.0)
    _sfx("power", 0.9)
    msg = "Trail accepted! +%d - ants marching!" % pts
    msg_t = 3.0
    _burst(_food_pos(), Color(0.99, 0.85, 0.40), 20)
    _update_hud()
    return true

func _finish_march() -> void:
    level += 1
    fails = 0
    trail = []
    drawing = false
    if level >= LEVELS:
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.add_score(300)
            ctx.end_game(true, "PICNIC SAVED - ALL TRAILS COMPLETE!")
        return
    state = "draw"
    msg = "Level %d - more obstacles. Draw a new trail!" % (level + 1)
    msg_t = 3.2
    _sfx("coin", 1.1)
    _update_hud()

func _point_at_distance(dist: float) -> Vector2:
    if trail.is_empty():
        return _nest_pos()
    var walked: float = 0.0
    for i in range(1, trail.size()):
        var a: Vector2 = trail[i - 1]
        var b: Vector2 = trail[i]
        var seg: float = a.distance_to(b)
        if walked + seg >= dist:
            var t: float = 0.0
            if seg > 0.001:
                t = (dist - walked) / seg
            return a.lerp(b, clampf(t, 0.0, 1.0))
        walked += seg
    var last: Vector2 = trail[trail.size() - 1]
    return last

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if bad_flash_t > 0.0:
        bad_flash_t -= delta
    if state == "marching":
        march_t += delta
        # the whole column crosses in about 5.5 seconds
        if march_t >= 5.5:
            _finish_march()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 520.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.9:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "draw":
        return
    if is_press(event):
        # starting a new drag clears the old trail
        trail = [press_pos(event)]
        drawing = true
        _sfx("tap", 0.9)
    elif event is InputEventScreenDrag and drawing:
        var p: Vector2 = press_pos(event)
        if trail.is_empty():
            trail.append(p)
        else:
            var last: Vector2 = trail[trail.size() - 1]
            if p.distance_to(last) >= 16.0:
                trail.append(p)
    elif is_release(event) and drawing:
        drawing = false
        var p2: Vector2 = press_pos(event)
        if not trail.is_empty():
            var last2: Vector2 = trail[trail.size() - 1]
            if p2.distance_to(last2) >= 8.0:
                trail.append(p2)
        submit_trail(trail)

func smoke_exercise() -> Dictionary:
    # known-good route for level 1: up the clear left-hand side
    var points: Array = [
        _nest_pos(),
        Vector2(W * 0.13, H * 0.74),
        Vector2(W * 0.13, H * 0.30),
        _food_pos(),
    ]
    var accepted: bool = submit_trail(points)
    return {"ok": accepted and (state == "marching" or level > 0),
        "state": state, "level": level + 1, "fails": fails}

func _draw_ant(pos: Vector2, dir: Vector2, carrying: bool, wiggle: float) -> void:
    var f: Vector2 = dir.normalized() if dir.length() > 0.01 else Vector2(0, -1)
    var perp: Vector2 = Vector2(-f.y, f.x)
    var leg_swing: float = sin(wiggle) * 5.0
    for s1 in [-1.0, 1.0]:
        var side: float = s1
        for k in range(3):
            var hip: Vector2 = pos + f * (float(k) - 1.0) * 9.0
            var foot: Vector2 = hip + perp * side * 17.0 \
                + f * (leg_swing if k % 2 == 0 else -leg_swing)
            draw_line(hip, foot, Color(0.22, 0.12, 0.08), 4.0)
    circ(pos - f * 16.0, 12.0, Color(0.30, 0.16, 0.10))
    circ(pos, 9.0, Color(0.38, 0.20, 0.12))
    circ(pos + f * 14.0, 8.5, Color(0.30, 0.16, 0.10))
    # antennae
    draw_line(pos + f * 18.0, pos + f * 30.0 + perp * 9.0, Color(0.22, 0.12, 0.08), 3.0)
    draw_line(pos + f * 18.0, pos + f * 30.0 - perp * 9.0, Color(0.22, 0.12, 0.08), 3.0)
    if carrying:
        circ(pos + f * 26.0 + Vector2(0, -8), 9.0, Color(0.55, 0.85, 0.40))
        circ(pos + f * 22.0 + Vector2(0, -14), 6.0, Color(0.70, 0.95, 0.50))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.42, 0.72, 0.38), Color(0.24, 0.52, 0.28))
    # grass tufts and flowers
    for i in range(46):
        var gx: float = fmod(float(i) * 167.0, W)
        var gy: float = top_pad + fmod(float(i) * 211.0, H - top_pad - 120.0)
        draw_line(Vector2(gx, gy), Vector2(gx - 6, gy - 20), Color(0.20, 0.48, 0.24), 4.0)
        draw_line(Vector2(gx + 6, gy), Vector2(gx + 12, gy - 24), Color(0.26, 0.56, 0.28), 4.0)
        if i % 6 == 0:
            circ(Vector2(gx + 22, gy - 8), 7, Color(0.99, 0.75, 0.85))
            circ(Vector2(gx + 22, gy - 8), 3.5, Color(0.99, 0.88, 0.40))
    var nest: Vector2 = _nest_pos()
    var food: Vector2 = _food_pos()
    # obstacles
    var obstacles: Array = _obstacles()
    for ob in obstacles:
        var o: Dictionary = ob
        var opos: Vector2 = o["pos"]
        var r: float = float(o["r"])
        if int(o["kind"]) == 0:
            circ(opos + Vector2(0, 8), r, Color(0, 0, 0, 0.18))
            circ(opos, r, Color(0.30, 0.62, 0.92))
            circ(opos, r * 0.82, Color(0.42, 0.72, 0.98))
            ring(opos, r * 0.55 + sin(time * 2.2) * 4.0, Color(1, 1, 1, 0.45), 4.0)
            ring(opos + Vector2(r * 0.3, -r * 0.25), r * 0.28,
                Color(1, 1, 1, 0.35), 3.0)
            # lily pad
            circ(opos + Vector2(-r * 0.38, r * 0.30), r * 0.22, Color(0.35, 0.78, 0.42))
            circ(opos + Vector2(-r * 0.38, r * 0.22), 8, Color(0.99, 0.72, 0.85))
        else:
            circ(opos + Vector2(0, 8), r, Color(0, 0, 0, 0.18))
            var rock: PackedVector2Array = PackedVector2Array([
                opos + Vector2(-r, r * 0.55), opos + Vector2(-r * 0.72, -r * 0.45),
                opos + Vector2(-r * 0.10, -r * 0.85), opos + Vector2(r * 0.65, -r * 0.55),
                opos + Vector2(r, r * 0.40), opos + Vector2(r * 0.45, r * 0.80),
                opos + Vector2(-r * 0.40, r * 0.82)])
            draw_colored_polygon(rock, Color(0.56, 0.55, 0.58))
            var facet: PackedVector2Array = PackedVector2Array([
                opos + Vector2(-r * 0.72, -r * 0.45), opos + Vector2(-r * 0.10, -r * 0.85),
                opos + Vector2(r * 0.05, r * 0.05), opos + Vector2(-r * 0.45, r * 0.30)])
            draw_colored_polygon(facet, Color(0.70, 0.69, 0.72))
            circ(opos + Vector2(r * 0.35, -r * 0.15), r * 0.12, Color(0.46, 0.45, 0.48))
    # trail: dotted pheromone line
    if trail.size() >= 2:
        var total: float = _trail_length(trail)
        var dot_col: Color = Color(0.99, 0.88, 0.45)
        if bad_flash_t > 0.0:
            dot_col = Color(0.96, 0.42, 0.36)
        elif state == "marching":
            dot_col = Color(0.65, 0.98, 0.60)
        var dist: float = 0.0
        while dist <= total:
            circ(_point_at_distance(dist), 8.0, dot_col)
            circ(_point_at_distance(dist), 3.5, Color(1, 1, 1, 0.85))
            dist += 34.0
        # live length meter while drawing
        if drawing:
            var frac: float = clampf(total / _length_limit(), 0.0, 1.0)
            rr(Rect2(60, top_pad + 14, W - 120, 22), Color(0, 0, 0, 0.40), 10)
            rr(Rect2(60, top_pad + 14, (W - 120.0) * frac, 22),
                Color(0.55, 0.95, 0.60) if frac < 0.85 else Color(0.95, 0.50, 0.40), 10)
            txt("TRAIL LENGTH", W * 0.5, top_pad + 32, 20, Color.WHITE, 300)
    # food: picnic cake slice on a leaf plate
    var food_pulse: float = 0.55 + sin(time * 4.0) * 0.25
    ring(food, 78.0, Color(0.99, 0.88, 0.45, food_pulse), 5.0)
    circ(food + Vector2(0, 26), 62, Color(0.30, 0.66, 0.34))
    var cake: PackedVector2Array = PackedVector2Array([
        food + Vector2(-46, 26), food + Vector2(46, 26), food + Vector2(0, -52)])
    draw_colored_polygon(cake, Color(0.98, 0.82, 0.55))
    var icing: PackedVector2Array = PackedVector2Array([
        food + Vector2(-30, -8), food + Vector2(30, -8), food + Vector2(0, -52)])
    draw_colored_polygon(icing, Color(0.99, 0.62, 0.72))
    circ(food + Vector2(0, -56), 14, Color(0.90, 0.25, 0.30))
    circ(food + Vector2(-5, -61), 5, Color(1, 1, 1, 0.8))
    txt("FOOD", food.x, food.y + 92, 30, Color.WHITE, 160)
    # nest: sandy mound with a dark entrance
    var nest_pulse: float = 0.55 + sin(time * 4.0 + 1.5) * 0.25
    ring(nest, 82.0, Color(0.99, 0.88, 0.45, nest_pulse), 5.0)
    circ(nest + Vector2(0, 22), 72, Color(0.82, 0.64, 0.40))
    circ(nest + Vector2(0, 8), 54, Color(0.90, 0.72, 0.46))
    circ(nest, 30, Color(0.30, 0.20, 0.12))
    circ(nest, 20, Color(0.16, 0.10, 0.06))
    for i in range(8):
        var ang: float = float(i) * TAU / 8.0
        circ(nest + Vector2(cos(ang), sin(ang)) * 62.0 + Vector2(0, 12), 6,
            Color(0.74, 0.56, 0.34))
    txt("NEST", nest.x, nest.y + 98, 30, Color.WHITE, 160)
    # marching ants (and a few idlers at the nest while drawing)
    if state == "marching" and march_len > 1.0:
        var speed: float = march_len / 4.4
        for i in range(9):
            var d: float = march_t * speed - float(i) * 64.0
            if d < 0.0 or d > march_len:
                continue
            var pos: Vector2 = _point_at_distance(d)
            var ahead: Vector2 = _point_at_distance(minf(d + 14.0, march_len))
            _draw_ant(pos, ahead - pos, i % 2 == 0, time * 16.0 + float(i) * 1.7)
    elif state == "draw":
        for i in range(3):
            var ang2: float = time * 0.9 + float(i) * TAU / 3.0
            var pos2: Vector2 = nest + Vector2(cos(ang2), sin(ang2)) * 96.0
            _draw_ant(pos2, Vector2(-sin(ang2), cos(ang2)), false,
                time * 14.0 + float(i) * 2.1)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(40, H - 96, W - 80, 56)
    rr(pill, Color(0.10, 0.28, 0.14, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Drag nest to food, around ponds and rocks."
    txt(line, W * 0.5, H - 60, 26, Color.WHITE, W - 110.0)

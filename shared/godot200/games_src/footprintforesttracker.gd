extends "res://scripts/game_base.gd"
## Footprint Forest Tracker — landscape 1280x720. A trail of prints
## crosses the forest floor. Read the clue card - print size, toes and
## stride - then choose which animal passed this way. Track 12 trails
## correctly to earn the ranger badge; three wrong guesses lose it.

const GOAL: int = 12
const ANIMALS: Array = ["BEAR", "DEER", "RABBIT", "FOX", "DUCK", "ELEPHANT"]
const CLUES: Array = [
    "Huge oval pads, five toe marks, heavy lumbering stride.",
    "Neat split hooves in two pointed halves, light quick steps.",
    "Two long feet land together, then two small ones - hop, hop!",
    "Small neat paws, four toes, prints in a straight narrow line.",
    "Flat webbed triangles waddling side to side by the pond.",
    "Enormous round prints, toenails at the front, deep in the mud."]
const STRIDES: Array = [150.0, 118.0, 168.0, 104.0, 96.0, 190.0]
const PRINT_SIZES: Array = [46.0, 34.0, 40.0, 30.0, 36.0, 58.0]
const CARD_COLS: Array = [Color(0.55, 0.38, 0.26), Color(0.78, 0.60, 0.40),
    Color(0.92, 0.80, 0.82), Color(0.95, 0.52, 0.24),
    Color(0.45, 0.80, 0.88), Color(0.62, 0.66, 0.78)]

var hearts: int = 3
var tracked: int = 0
var streak: int = 0
var time_left: float = 240.0
var state: String = "play"
var state_t: float = 0.0
var animal: int = 0
var options: Array = []
var correct_slot: int = 0
var prints: Array = []       # {pos, side}
var wrong_marks: Array = []
var flash_slot: int = -1
var flash_good: bool = true
var flash_t: float = 0.0
var trees: Array = []
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Footprint Forest Tracker",
        "tagline": "Who walked this way?",
        "howto": ["A trail of footprints crosses the forest floor.",
            "Read the clue: print size, toes and stride tell the story.",
            "Choose which animal made the trail.",
            "Track 12 trails. Three wrong guesses lose the badge!"],
        "bg": Color(0.10, 0.24, 0.16), "accent": Color(0.99, 0.85, 0.50),
        "accent2": Color(0.55, 0.90, 0.62)}

func start_game() -> void:
    hearts = 3
    tracked = 0
    streak = 0
    time_left = 240.0
    state = "play"
    particles = []
    trees = []
    for i in range(16):
        trees.append({"x": rng.randf_range(10, W - 10), "s": rng.randf_range(0.75, 1.35), "back": i < 9})
    animal = -1
    msg = "Fresh prints on the trail! Read the clue, name the animal."
    msg_t = 3.2
    _new_round()
    _update_hud()

func _new_round() -> void:
    var next: int = rng.randi_range(0, ANIMALS.size() - 1)
    while next == animal:
        next = rng.randi_range(0, ANIMALS.size() - 1)
    animal = next
    var pool: Array = []
    for i in range(ANIMALS.size()):
        if i != animal:
            pool.append(i)
    pool.shuffle()
    options = [animal, int(pool[0]), int(pool[1]), int(pool[2])]
    options.shuffle()
    correct_slot = options.find(animal)
    wrong_marks = []
    flash_slot = -1
    prints = []
    var stride: float = float(STRIDES[animal])
    var x: float = 120.0
    var side: int = 1
    var base_y: float = top_pad + 268.0
    while x < W - 110.0:
        var wob: float = sin(x * 0.006) * 34.0
        prints.append({"pos": Vector2(x, base_y + wob + float(side) * 30.0), "side": side})
        x += stride * rng.randf_range(0.92, 1.08)
        side = -side

func _option_rect(i: int) -> Rect2:
    var cw: float = 292.0
    var gap: float = 18.0
    var x0: float = W * 0.5 - (cw * 4.0 + gap * 3.0) * 0.5
    return Rect2(x0 + float(i) * (cw + gap), H - 196.0, cw, 104.0)

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("TRACKED %d/%d   HEARTS %d   %ds" % [tracked, GOAL, hearts, int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220), rng.randf_range(-300, -40)), "t": 0.0, "col": col})

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    var hit: int = -1
    for i in range(4):
        if _option_rect(i).has_point(p):
            hit = i
    if hit < 0:
        _sfx("ui", 0.7)
        return false
    if wrong_marks.has(hit):
        _sfx("ui", 0.6)
        return false
    var center: Vector2 = _option_rect(hit).get_center()
    if hit == correct_slot:
        tracked += 1
        streak += 1
        var pts: int = 70
        if streak > 0 and streak % 4 == 0:
            pts += 50
        _add(pts)
        _sfx("coin", 0.95 + float(mini(streak, 8)) * 0.05)
        _burst(center, Color(0.99, 0.88, 0.50), 24)
        flash_slot = hit
        flash_good = true
        flash_t = 0.6
        msg = "Yes - a %s passed this way! +%d" % [String(ANIMALS[animal]), pts]
        msg_t = 2.2
        if tracked >= GOAL:
            state = "over"
            _update_hud()
            if ctx != null:
                ctx.end_game(true, "MASTER TRACKER!")
            return true
        state = "pause"
        state_t = 0.7
        _update_hud()
        return true
    hearts -= 1
    streak = 0
    wrong_marks.append(hit)
    flash_slot = hit
    flash_good = false
    flash_t = 0.6
    _sfx("hurt")
    _burst(center, Color(0.95, 0.45, 0.40), 12)
    msg = "Not a %s - check the toes and stride. %d hearts left." % [ String(ANIMALS[int(options[hit])]), maxi(hearts, 0)]
    msg_t = 2.4
    _update_hud()
    if hearts <= 0:
        state = "over"
        if ctx != null:
            ctx.end_game(false, "TRAIL GONE COLD - %d TRACKED" % tracked)
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
        if flash_t <= 0.0:
            flash_slot = -1
    if state == "pause":
        state_t -= delta
        if state_t <= 0.0:
            state = "play"
            _new_round()
    if state == "play" or state == "pause":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            state = "over"
            _update_hud()
            if ctx != null:
                ctx.end_game(false, "NIGHT FELL - %d TRACKED" % tracked)
            return
        _update_hud()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 560.0 * delta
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
    var before: int = tracked
    var center: Vector2 = _option_rect(correct_slot).get_center()
    var tapped: bool = tap_at(center)
    return {"ok": tapped and tracked == before + 1, "tracked": tracked, "animal": String(ANIMALS[animal])}

func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
    var pts := PackedVector2Array()
    for i in range(24):
        var ang: float = float(i) / 24.0 * TAU
        pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
    draw_colored_polygon(pts, col)

func _draw_print(kind: int, c: Vector2, s: float, col: Color) -> void:
    # Prints face right, the direction of travel.
    if kind == 0:  # bear: big oval pad, five toes
        _ellipse(c, s * 0.95, s * 0.72, col)
        for i in range(5):
            var a: float = -0.95 + float(i) * 0.48
            circ(c + Vector2(cos(a) * s * 1.05, sin(a) * s * 0.85), s * 0.21, col)
    elif kind == 1:  # deer: two pointed hoof halves
        for off in [-0.34, 0.34]:
            var pts := PackedVector2Array([c + Vector2(s * 0.85, off * s),
                c + Vector2(-s * 0.45, (off - 0.26) * s),
                c + Vector2(-s * 0.62, off * s),
                c + Vector2(-s * 0.45, (off + 0.26) * s)])
            draw_colored_polygon(pts, col)
    elif kind == 2:  # rabbit: two long feet ahead, two small behind
        _ellipse(c + Vector2(s * 0.45, -s * 0.42), s * 0.78, s * 0.24, col)
        _ellipse(c + Vector2(s * 0.45, s * 0.42), s * 0.78, s * 0.24, col)
        circ(c + Vector2(-s * 0.72, -s * 0.20), s * 0.24, col)
        circ(c + Vector2(-s * 0.72, s * 0.20), s * 0.24, col)
    elif kind == 3:  # fox: small pad, four neat toes
        _ellipse(c + Vector2(-s * 0.18, 0), s * 0.52, s * 0.62, col)
        for i2 in range(4):
            var a2: float = -0.85 + float(i2) * 0.57
            _ellipse(c + Vector2(cos(a2) * s * 0.72, sin(a2) * s * 0.78), s * 0.30, s * 0.20, col)
    elif kind == 4:  # duck: webbed fan with three toe lines
        var fan := PackedVector2Array([c + Vector2(-s * 0.75, 0),
            c + Vector2(s * 0.85, -s * 0.78), c + Vector2(s * 0.45, -s * 0.18),
            c + Vector2(s * 0.95, 0), c + Vector2(s * 0.45, s * 0.18),
            c + Vector2(s * 0.85, s * 0.78)])
        draw_colored_polygon(fan, col)
    else:  # elephant: huge round print, toenails at the front
        circ(c, s, col)
        circ(c, s * 0.78, col.lightened(0.10))
        for i3 in range(4):
            var a3: float = -0.75 + float(i3) * 0.5
            circ(c + Vector2(cos(a3) * s * 0.98, sin(a3) * s * 0.98), s * 0.17, Color(0.92, 0.88, 0.78))

func _draw_tree(x: float, base_y: float, s: float, col: Color) -> void:
    rr(Rect2(x - 9 * s, base_y - 90 * s, 18 * s, 90 * s), Color(0.36, 0.24, 0.15), 6)
    for i in range(3):
        var w: float = (86.0 - float(i) * 20.0) * s
        var y: float = base_y - (70.0 + float(i) * 52.0) * s
        var pts := PackedVector2Array([Vector2(x - w, y), Vector2(x + w, y), Vector2(x, y - 84 * s)])
        draw_colored_polygon(pts, col)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.42, 0.72, 0.88), Color(0.72, 0.90, 0.80))
    circ(Vector2(W - 110, top_pad + 46), 40, Color(0.99, 0.90, 0.55))
    circ(Vector2(W - 110, top_pad + 46), 58, Color(0.99, 0.90, 0.55, 0.25))
    for t in trees:
        var td: Dictionary = t
        if bool(td["back"]):
            _draw_tree(float(td["x"]), top_pad + 196.0, float(td["s"]) * 0.55, Color(0.30, 0.58, 0.38))
    # forest floor and the dirt trail band
    rr(Rect2(0, top_pad + 176, W, H - top_pad - 176), Color(0.32, 0.58, 0.34), 0)
    var trail := PackedVector2Array()
    for i in range(33):
        var tx: float = float(i) / 32.0 * W
        trail.append(Vector2(tx, top_pad + 196.0 + sin(tx * 0.006) * 34.0))
    for i2 in range(32, -1, -1):
        var tx2: float = float(i2) / 32.0 * W
        trail.append(Vector2(tx2, top_pad + 340.0 + sin(tx2 * 0.006) * 34.0))
    draw_colored_polygon(trail, Color(0.76, 0.62, 0.44))
    for i3 in range(46):
        var gx: float = fmod(float(i3) * 173.0, W)
        var gy: float = top_pad + 196.0 + fmod(float(i3) * 97.0, 300.0)
        draw_line(Vector2(gx, gy), Vector2(gx - 5, gy - 16), Color(0.24, 0.50, 0.28), 3.0)
        draw_line(Vector2(gx + 7, gy), Vector2(gx + 12, gy - 14), Color(0.24, 0.50, 0.28), 3.0)
    # the prints themselves, pressed into the dirt
    var psize: float = float(PRINT_SIZES[animal])
    for pr in prints:
        var pd: Dictionary = pr
        var ppos: Vector2 = pd["pos"]
        _draw_print(animal, ppos + Vector2(3, 4), psize, Color(0, 0, 0, 0.22))
        _draw_print(animal, ppos, psize, Color(0.42, 0.30, 0.19))
    for t2 in trees:
        var td2: Dictionary = t2
        if not bool(td2["back"]) and (float(td2["x"]) < 100.0 or float(td2["x"]) > W - 100.0):
            _draw_tree(float(td2["x"]), H - 196.0, float(td2["s"]) * 0.62, Color(0.18, 0.44, 0.26))
    # clue card, hearts, progress, timer
    rr(Rect2(150, top_pad + 12, W - 300, 62), Color(0.98, 0.95, 0.86, 0.96), 14)
    rr_outline(Rect2(150, top_pad + 12, W - 300, 62), Color(0.55, 0.40, 0.24), 14, 3)
    txt("CLUE: " + String(CLUES[animal]), W * 0.5, top_pad + 52, 28, Color(0.30, 0.22, 0.14), W - 340.0)
    for i4 in range(3):
        var hx: float = 52.0 + float(i4) * 46.0
        var hcol: Color = Color(0.92, 0.36, 0.42) if i4 < hearts else Color(1, 1, 1, 0.35)
        circ(Vector2(hx - 9, top_pad + 36), 12, hcol)
        circ(Vector2(hx + 9, top_pad + 36), 12, hcol)
        var tri := PackedVector2Array([Vector2(hx - 19, top_pad + 44), Vector2(hx + 19, top_pad + 44), Vector2(hx, top_pad + 70)])
        draw_colored_polygon(tri, hcol)
    rr(Rect2(40, top_pad + 92, 300, 16), Color(0, 0, 0, 0.35), 8)
    rr(Rect2(40, top_pad + 92, 300.0 * float(tracked) / float(GOAL), 16), Color(0.99, 0.85, 0.50), 8)
    var tfrac: float = clampf(time_left / 240.0, 0.0, 1.0)
    rr(Rect2(W - 340, top_pad + 92, 300, 16), Color(0, 0, 0, 0.35), 8)
    rr(Rect2(W - 340, top_pad + 92, 300.0 * tfrac, 16), Color(0.45, 0.85, 0.95) if time_left > 35.0 else Color(0.95, 0.42, 0.38), 8)
    if streak >= 3:
        txt("STREAK x%d" % streak, W * 0.5, top_pad + 108, 26, Color(0.99, 0.88, 0.50), 300)
    # animal choice cards with a sample print on each
    for i5 in range(4):
        var r: Rect2 = _option_rect(i5)
        var kind: int = int(options[i5])
        var body: Color = Color(0.98, 0.95, 0.86)
        if flash_slot == i5:
            body = Color(0.74, 0.96, 0.78) if flash_good else Color(0.98, 0.76, 0.72)
        rr(Rect2(r.position.x, r.position.y + 6, r.size.x, r.size.y), Color(0, 0, 0, 0.35), 16)
        rr(r, body, 16)
        var edge: Color = CARD_COLS[kind]
        rr_outline(r, edge, 16, 4)
        _draw_print(kind, Vector2(r.position.x + 62, r.get_center().y), 26.0, Color(0.42, 0.30, 0.19))
        txt(String(ANIMALS[kind]), r.position.x + 190, r.get_center().y + 13, 36, Color(0.26, 0.20, 0.14), 190)
        if wrong_marks.has(i5):
            draw_line(r.position + Vector2(14, 14), r.position + r.size - Vector2(14, 14), Color(0.88, 0.30, 0.28, 0.9), 6.0)
            draw_line(Vector2(r.position.x + r.size.x - 14, r.position.y + 14),
                Vector2(r.position.x + 14, r.position.y + r.size.y - 14),
                Color(0.88, 0.30, 0.28, 0.9), 6.0)
    for p in particles:
        var pd2: Dictionary = p
        var ppos2: Vector2 = pd2["pos"]
        var pcol: Color = pd2["col"]
        var a: float = 1.0 - float(pd2["t"]) / 1.0
        circ(ppos2, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill := Rect2(240, H - 72, W - 480, 50)
    rr(pill, Color(0.10, 0.24, 0.16, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Size, toes, stride - the trail tells the story."
    txt(line, W * 0.5, H - 40, 25, Color.WHITE, W - 520.0)

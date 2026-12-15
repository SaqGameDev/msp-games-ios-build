extends "res://scripts/game_base.gd"
## Sheepdog Meadow Herd - landscape herding. Drag to run the sheepdog
## around the meadow. Sheep wander and flee from the dog, so position
## yourself behind them and push them through the pen gate on the
## right. Penned sheep stay in the pen. Pen all 8 before the 100
## second timer runs out to win.

const SHEEP_COUNT: int = 8
const TIME_LIMIT: float = 100.0
const FLEE_RADIUS: float = 200.0

var sheep: Array = []
var dog_pos: Vector2 = Vector2(300, 400)
var dog_target: Vector2 = Vector2(300, 400)
var dog_face: float = 1.0
var dragging: bool = false
var penned: int = 0
var timer: float = TIME_LIMIT
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Sheepdog Meadow Herd",
        "tagline": "Round up the flock before sundown!",
        "howto": ["Drag to run the sheepdog around the meadow.",
            "Sheep flee from the dog - get behind them to push.",
            "Guide all 8 sheep through the pen gate on the right.",
            "Pen the whole flock before the timer runs out!"],
        "bg": Color(0.36, 0.62, 0.32), "accent": Color(0.99, 0.82, 0.40),
        "accent2": Color(0.94, 0.52, 0.30)}

func _pen_rect() -> Rect2:
    return Rect2(W - 312.0, top_pad + 56.0, 276.0, H - top_pad - 196.0)

func _gate_center_y() -> float:
    var pen: Rect2 = _pen_rect()
    return pen.position.y + pen.size.y * 0.5

func start_game() -> void:
    sheep = []
    penned = 0
    timer = TIME_LIMIT
    state = "play"
    dragging = false
    particles = []
    dog_pos = Vector2(240.0, H * 0.58)
    dog_target = dog_pos
    dog_face = 1.0
    for i in range(SHEEP_COUNT):
        var px: float = rng.randf_range(180.0, W - 560.0)
        var py: float = rng.randf_range(top_pad + 110.0, H - 180.0)
        sheep.append({"pos": Vector2(px, py), "vel": Vector2.ZERO,
            "penned": false, "seed": rng.randf_range(0.0, 20.0),
            "wt": rng.randf_range(0.4, 2.0),
            "wander": Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))})
    msg = "Drag to run the dog - push sheep through the gate!"
    msg_t = 4.0
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("PENNED %d/%d   TIME %d" % [penned, SHEEP_COUNT, int(ceil(timer))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170, 170), rng.randf_range(-300, -70)), "t": 0.0, "col": col})

func _try_pen(i: int) -> bool:
    var d: Dictionary = sheep[i]
    if bool(d["penned"]):
        return false
    var pen: Rect2 = _pen_rect()
    var pos: Vector2 = d["pos"]
    if pos.x > pen.position.x + 46.0 and pos.y > pen.position.y + 24.0 and pos.y < pen.position.y + pen.size.y - 24.0:
        d["penned"] = true
        d["vel"] = Vector2.ZERO
        sheep[i] = d
        penned += 1
        if ctx != null:
            ctx.add_score(150)
        _sfx("good", 1.0 + float(penned) * 0.05)
        _burst(pos + Vector2(0, -30), Color(0.99, 0.90, 0.55), 16)
        msg = "Sheep penned! %d of %d safe. +150" % [penned, SHEEP_COUNT]
        msg_t = 2.6
        _update_hud()
        if penned >= SHEEP_COUNT and state == "play":
            state = "over"
            var bonus: int = int(timer) * 5
            _sfx("win")
            if ctx != null:
                ctx.add_score(400 + bonus)
                ctx.end_game(true, "WHOLE FLOCK PENNED WITH %ds TO SPARE!" % int(timer))
        return true
    return false

func _move_sheep(delta: float) -> void:
    var pen: Rect2 = _pen_rect()
    var gate_y: float = _gate_center_y()
    for i in range(sheep.size()):
        var d: Dictionary = sheep[i]
        var pos: Vector2 = d["pos"]
        var vel: Vector2 = d["vel"]
        var is_penned: bool = bool(d["penned"])
        var wt: float = float(d["wt"]) - delta
        var wander: Vector2 = d["wander"]
        if wt <= 0.0:
            wt = rng.randf_range(1.2, 2.8)
            wander = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
        d["wt"] = wt
        d["wander"] = wander
        var want: Vector2 = wander * 34.0
        if is_penned:
            want = wander * 22.0
        else:
            var to_dog: Vector2 = pos - dog_pos
            var dist: float = to_dog.length()
            if dist < FLEE_RADIUS and dist > 1.0:
                var urgency: float = 1.0 - dist / FLEE_RADIUS
                want = to_dog.normalized() * (120.0 + urgency * 230.0)
            for j in range(sheep.size()):
                if j != i:
                    var other: Dictionary = sheep[j]
                    var opos: Vector2 = other["pos"]
                    var sep: Vector2 = pos - opos
                    var sd: float = sep.length()
                    if sd > 1.0 and sd < 74.0:
                        want = want + sep.normalized() * 60.0
        vel = vel.lerp(want, clampf(delta * 3.2, 0.0, 1.0))
        pos = pos + vel * delta
        if is_penned:
            pos.x = clampf(pos.x, pen.position.x + 52.0, pen.position.x + pen.size.x - 48.0)
            pos.y = clampf(pos.y, pen.position.y + 56.0, pen.position.y + pen.size.y - 46.0)
        else:
            pos.x = clampf(pos.x, 56.0, W - 52.0)
            pos.y = clampf(pos.y, top_pad + 84.0, H - 128.0)
            var near_gate: bool = absf(pos.y - gate_y) < 62.0
            if pos.x > pen.position.x - 26.0 and pos.x < pen.position.x + 46.0 and not near_gate:
                if vel.x > 0.0:
                    pos.x = pen.position.x - 26.0
            if pos.x >= pen.position.x + 46.0 and not near_gate:
                pos.x = pen.position.x - 26.0
        d["pos"] = pos
        d["vel"] = vel
        sheep[i] = d
        if not is_penned:
            _try_pen(i)

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "play":
        timer -= delta
        if timer <= 0.0:
            timer = 0.0
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "SUNDOWN - ONLY %d OF %d PENNED" % [penned, SHEEP_COUNT])
        _update_hud()
    var pen: Rect2 = _pen_rect()
    dog_target.x = clampf(dog_target.x, 52.0, pen.position.x - 34.0)
    dog_target.y = clampf(dog_target.y, top_pad + 76.0, H - 120.0)
    var before: Vector2 = dog_pos
    dog_pos = dog_pos.move_toward(dog_target, 460.0 * delta)
    if absf(dog_pos.x - before.x) > 0.4:
        dog_face = 1.0 if dog_pos.x > before.x else -1.0
    if state == "play":
        _move_sheep(delta)
    var kept: Array = []
    for p in particles:
        var pd: Dictionary = p
        pd["t"] = float(pd["t"]) + delta
        var vel: Vector2 = pd["vel"]
        vel.y += 520.0 * delta
        pd["vel"] = vel
        var pos: Vector2 = pd["pos"]
        pd["pos"] = pos + vel * delta
        if float(pd["t"]) < 0.9:
            kept.append(pd)
    particles = kept
    queue_redraw()

func _event_pos(event: InputEvent) -> Vector2:
    if event is InputEventScreenTouch:
        var t: InputEventScreenTouch = event as InputEventScreenTouch
        return t.position
    if event is InputEventScreenDrag:
        var dr: InputEventScreenDrag = event as InputEventScreenDrag
        return dr.position
    if event is InputEventMouseButton:
        var mb: InputEventMouseButton = event as InputEventMouseButton
        return mb.position
    if event is InputEventMouseMotion:
        var mm: InputEventMouseMotion = event as InputEventMouseMotion
        return mm.position
    return Vector2.ZERO

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    var pressed_now: bool = is_press(event)
    if event is InputEventMouseButton:
        var mb: InputEventMouseButton = event as InputEventMouseButton
        if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
            pressed_now = true
    if pressed_now:
        dragging = true
        dog_target = _event_pos(event)
        _sfx("tap", 1.15)
        return
    if is_release(event):
        dragging = false
        return
    if event is InputEventMouseButton:
        var mb2: InputEventMouseButton = event as InputEventMouseButton
        if mb2.button_index == MOUSE_BUTTON_LEFT and not mb2.pressed:
            dragging = false
            return
    if dragging and (event is InputEventScreenDrag or event is InputEventMouseMotion):
        dog_target = _event_pos(event)

func smoke_exercise() -> Dictionary:
    var before: int = penned
    var pen: Rect2 = _pen_rect()
    var d: Dictionary = sheep[0]
    d["pos"] = Vector2(pen.position.x + 90.0, _gate_center_y())
    d["penned"] = false
    sheep[0] = d
    var ok_pen: bool = _try_pen(0)
    return {"ok": ok_pen and penned > before, "penned": penned}

func _draw_sheep(center: Vector2, seed: float, is_penned: bool, moving: float) -> void:
    var bob: float = sin(time * 6.0 + seed) * 3.0 * moving
    var c: Vector2 = center + Vector2(0, bob)
    circ(center + Vector2(0, 34), 34, Color(0, 0, 0, 0.18))
    var step: float = sin(time * 9.0 + seed) * 7.0 * moving
    draw_line(c + Vector2(-22, 22), c + Vector2(-24 + step, 44), Color(0.32, 0.26, 0.24), 9.0)
    draw_line(c + Vector2(20, 22), c + Vector2(22 - step, 44), Color(0.32, 0.26, 0.24), 9.0)
    var wool: Color = Color(0.98, 0.96, 0.92)
    var shade: Color = Color(0.90, 0.87, 0.82)
    circ(c + Vector2(-30, 2), 27, shade)
    circ(c + Vector2(28, 4), 26, shade)
    circ(c + Vector2(-16, -16), 28, wool)
    circ(c + Vector2(14, -18), 29, wool)
    circ(c + Vector2(0, 8), 30, wool)
    circ(c + Vector2(-34, -12), 20, wool)
    circ(c + Vector2(34, -10), 20, wool)
    circ(c + Vector2(-8, -30), 20, Color(1, 1, 1))
    circ(c + Vector2(18, -28), 18, Color(1, 1, 1))
    var head: Vector2 = c + Vector2(46, -8)
    circ(head + Vector2(-6, -14), 13, wool)
    circ(head + Vector2(8, -16), 12, wool)
    var ear: PackedVector2Array = PackedVector2Array([head + Vector2(-4, -6), head + Vector2(-24, 2), head + Vector2(-2, 8)])
    draw_colored_polygon(ear, Color(0.38, 0.32, 0.30))
    circ(head, 19, Color(0.42, 0.36, 0.34))
    circ(head + Vector2(13, 6), 11, Color(0.48, 0.41, 0.38))
    circ(head + Vector2(4, -5), 4.5, Color(0.12, 0.10, 0.10))
    circ(head + Vector2(5.5, -6.5), 1.8, Color.WHITE)
    circ(head + Vector2(18, 8), 2.6, Color(0.20, 0.16, 0.15))
    draw_arc(head + Vector2(10, 10), 7.0, 0.2, PI * 0.8, 12, Color(0.20, 0.16, 0.15), 3.0, true)
    circ(head + Vector2(-2, 6), 6, Color(0.99, 0.72, 0.68, 0.55))
    if is_penned:
        var badge: Vector2 = c + Vector2(-34, -42)
        circ(badge, 15, Color(0.42, 0.80, 0.40))
        ring(badge, 15, Color.WHITE, 3.0)
        draw_line(badge + Vector2(-7, 0), badge + Vector2(-2, 6), Color.WHITE, 5.0)
        draw_line(badge + Vector2(-2, 6), badge + Vector2(8, -6), Color.WHITE, 5.0)

func _draw_dog(center: Vector2) -> void:
    var running: float = clampf(dog_pos.distance_to(dog_target) / 60.0, 0.0, 1.0)
    var bob: float = absf(sin(time * 11.0)) * 6.0 * running
    var c: Vector2 = center + Vector2(0, -bob)
    var f: float = dog_face
    circ(center + Vector2(0, 38), 36, Color(0, 0, 0, 0.20))
    if dragging:
        ring(dog_target, 20.0 + sin(time * 6.0) * 4.0, Color(1, 1, 1, 0.65), 4.0)
        circ(dog_target, 5, Color(1, 1, 1, 0.8))
    var wag: float = sin(time * 10.0) * 10.0
    draw_line(c + Vector2(-38 * f, -6), c + Vector2(-72 * f, -34 + wag), Color(0.20, 0.20, 0.24), 13.0)
    circ(c + Vector2(-74 * f, -36 + wag), 10, Color(0.97, 0.96, 0.94))
    var step: float = sin(time * 13.0) * 12.0 * running
    draw_line(c + Vector2(-26 * f, 24), c + Vector2((-28 + step) * f, 48), Color(0.20, 0.20, 0.24), 11.0)
    draw_line(c + Vector2(26 * f, 24), c + Vector2((28 - step) * f, 48), Color(0.20, 0.20, 0.24), 11.0)
    circ(c + Vector2((-28 + step) * f, 50), 8, Color(0.97, 0.96, 0.94))
    circ(c + Vector2((28 - step) * f, 50), 8, Color(0.97, 0.96, 0.94))
    circ(c + Vector2(-18 * f, 6), 32, Color(0.20, 0.20, 0.24))
    circ(c + Vector2(20 * f, 8), 30, Color(0.20, 0.20, 0.24))
    circ(c + Vector2(2 * f, 20), 26, Color(0.97, 0.96, 0.94))
    var head: Vector2 = c + Vector2(50 * f, -20)
    var ear: PackedVector2Array = PackedVector2Array([head + Vector2(-16 * f, -14), head + Vector2(-30 * f, -46), head + Vector2(2 * f, -26)])
    draw_colored_polygon(ear, Color(0.16, 0.16, 0.20))
    var ear2: PackedVector2Array = PackedVector2Array([head + Vector2(8 * f, -24), head + Vector2(20 * f, -50), head + Vector2(28 * f, -18)])
    draw_colored_polygon(ear2, Color(0.16, 0.16, 0.20))
    circ(head, 27, Color(0.20, 0.20, 0.24))
    circ(head + Vector2(8 * f, -8), 16, Color(0.97, 0.96, 0.94))
    var snout: PackedVector2Array = PackedVector2Array([head + Vector2(10 * f, -2), head + Vector2(44 * f, 8), head + Vector2(10 * f, 18)])
    draw_colored_polygon(snout, Color(0.97, 0.96, 0.94))
    circ(head + Vector2(43 * f, 8), 7, Color(0.12, 0.10, 0.12))
    circ(head + Vector2(6 * f, -10), 5, Color(0.12, 0.10, 0.12))
    circ(head + Vector2(7.5 * f, -12), 2, Color.WHITE)
    draw_arc(head + Vector2(24 * f, 12), 9.0, 0.1, PI * 0.7, 12, Color(0.35, 0.25, 0.22), 3.5, true)
    var scarf: PackedVector2Array = PackedVector2Array([c + Vector2(30 * f, 2), c + Vector2(52 * f, -6), c + Vector2(40 * f, 26)])
    draw_colored_polygon(scarf, Color(0.90, 0.32, 0.30))

func _draw_fence_run(a: Vector2, b: Vector2) -> void:
    var wood: Color = Color(0.55, 0.38, 0.24)
    var dark: Color = Color(0.42, 0.28, 0.17)
    draw_line(a + Vector2(0, -16), b + Vector2(0, -16), wood, 11.0)
    draw_line(a + Vector2(0, 14), b + Vector2(0, 14), wood, 11.0)
    var length: float = a.distance_to(b)
    var posts: int = maxi(2, int(length / 72.0) + 1)
    for i in range(posts):
        var t: float = float(i) / float(maxi(1, posts - 1))
        var p: Vector2 = a.lerp(b, t)
        rr(Rect2(p.x - 8, p.y - 34, 16, 74), dark, 5)
        circ(p + Vector2(0, -34), 9, wood)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.55, 0.78, 0.42), Color(0.34, 0.60, 0.30))
    circ(Vector2(90, top_pad + 40), 130, Color(0.48, 0.72, 0.38))
    circ(Vector2(420, top_pad + 16), 150, Color(0.50, 0.74, 0.40))
    circ(Vector2(760, top_pad + 30), 140, Color(0.48, 0.72, 0.38))
    for i in range(46):
        var fx: float = 40.0 + fmod(float(i) * 173.0, W - 380.0)
        var fy: float = top_pad + 90.0 + fmod(float(i) * 211.0, H - top_pad - 230.0)
        var sway: float = sin(time * 2.0 + float(i)) * 3.0
        draw_line(Vector2(fx, fy), Vector2(fx + sway, fy - 16), Color(0.28, 0.52, 0.26), 4.0)
        var cols: Array = [Color(0.99, 0.85, 0.45), Color(0.98, 0.62, 0.72), Color(1, 1, 1), Color(0.85, 0.72, 0.98)]
        var fc: Color = cols[i % 4]
        circ(Vector2(fx + sway, fy - 20), 6, fc)
        circ(Vector2(fx + sway, fy - 20), 2.6, Color(0.99, 0.75, 0.30))
    var pen: Rect2 = _pen_rect()
    var gate_y: float = _gate_center_y()
    rr(Rect2(pen.position.x, pen.position.y, pen.size.x, pen.size.y), Color(0.62, 0.78, 0.42), 16)
    for i in range(14):
        var hx: float = pen.position.x + 30.0 + fmod(float(i) * 67.0, pen.size.x - 60.0)
        var hy: float = pen.position.y + 40.0 + fmod(float(i) * 97.0, pen.size.y - 80.0)
        circ(Vector2(hx, hy), 13, Color(0.92, 0.78, 0.42))
        circ(Vector2(hx, hy), 7, Color(0.85, 0.68, 0.34))
    txt("PEN", pen.get_center().x, pen.position.y + 40, 34, Color(0.30, 0.44, 0.22), 200)
    var arrow_y: float = gate_y
    var bob_a: float = sin(time * 4.0) * 8.0
    var arrow: PackedVector2Array = PackedVector2Array([Vector2(pen.position.x - 92 + bob_a, arrow_y - 20), Vector2(pen.position.x - 44 + bob_a, arrow_y), Vector2(pen.position.x - 92 + bob_a, arrow_y + 20)])
    draw_colored_polygon(arrow, Color(0.99, 0.82, 0.40, 0.9))
    txt("GATE", pen.position.x - 68, arrow_y - 34, 26, Color(0.24, 0.40, 0.20), 140)
    for i in range(sheep.size()):
        var d: Dictionary = sheep[i]
        var pos: Vector2 = d["pos"]
        var vel: Vector2 = d["vel"]
        var moving: float = clampf(vel.length() / 90.0, 0.25, 1.0)
        _draw_sheep(pos, float(d["seed"]), bool(d["penned"]), moving)
    _draw_dog(dog_pos)
    _draw_fence_run(Vector2(pen.position.x, pen.position.y + 20), Vector2(pen.position.x + pen.size.x - 10, pen.position.y + 20))
    _draw_fence_run(Vector2(pen.position.x, pen.position.y + pen.size.y - 20), Vector2(pen.position.x + pen.size.x - 10, pen.position.y + pen.size.y - 20))
    _draw_fence_run(Vector2(pen.position.x + pen.size.x - 10, pen.position.y + 20), Vector2(pen.position.x + pen.size.x - 10, pen.position.y + pen.size.y - 20))
    _draw_fence_run(Vector2(pen.position.x, pen.position.y + 20), Vector2(pen.position.x, gate_y - 62))
    _draw_fence_run(Vector2(pen.position.x, gate_y + 62), Vector2(pen.position.x, pen.position.y + pen.size.y - 20))
    var gate_tip: Vector2 = Vector2(pen.position.x - 86, gate_y + 96)
    draw_line(Vector2(pen.position.x, gate_y + 62), gate_tip, Color(0.62, 0.44, 0.28), 12.0)
    draw_line(Vector2(pen.position.x, gate_y + 96), gate_tip + Vector2(0, 30), Color(0.62, 0.44, 0.28), 12.0)
    draw_line(Vector2(pen.position.x, gate_y + 62), gate_tip + Vector2(0, 30), Color(0.50, 0.34, 0.20), 7.0)
    txt("HERD THE FLOCK INTO THE PEN!", W * 0.38, top_pad + 42, 32, Color(0.20, 0.38, 0.18), 760)
    var frac: float = clampf(timer / TIME_LIMIT, 0.0, 1.0)
    var bar: Rect2 = Rect2(70, H - 142, W - 430, 22)
    rr(bar, Color(0, 0, 0, 0.35), 10)
    var bar_col: Color = Color(0.55, 0.88, 0.45) if frac > 0.3 else Color(0.94, 0.42, 0.34)
    if frac > 0.01:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * frac, bar.size.y), bar_col, 10)
    circ(Vector2(46, H - 131), 17, Color(0.99, 0.82, 0.40))
    for k in range(SHEEP_COUNT):
        var px: float = W - 330.0 + float(k) * 38.0
        var got: bool = k < penned
        circ(Vector2(px, H - 131), 15, Color(0.98, 0.96, 0.92) if got else Color(1, 1, 1, 0.30))
        circ(Vector2(px + 11, H - 134), 7, Color(0.42, 0.36, 0.34) if got else Color(1, 1, 1, 0.30))
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36, H - 108, W - 72, 58)
    rr(pill, Color(0.18, 0.32, 0.16, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Get behind the sheep and push them through the gate."
    txt(line, W * 0.5, H - 70, 27, Color.WHITE, W - 100.0)

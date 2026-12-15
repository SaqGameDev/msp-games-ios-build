extends "res://scripts/game_base.gd"
## Tower Crane Harbor — landscape. Container swings on crane cable;
## tap RELEASE, momentum carries it; stack 6 on ship, 3 splashes lose.

const NEED: int = 6
var stacked: int = 0
var splashes: int = 0
var swing_t: float = 0.0
var state: String = "swing"
var state_t: float = 0.0
var box_pos: Vector2 = Vector2.ZERO
var box_vel: Vector2 = Vector2.ZERO
var box_rot: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var stack_cols: Array = []
var palette: Array = [Color(0.92, 0.42, 0.30), Color(0.25, 0.62, 0.90),
    Color(0.35, 0.78, 0.45), Color(0.95, 0.72, 0.25),
    Color(0.65, 0.45, 0.90), Color(0.95, 0.55, 0.70)]

func meta() -> Dictionary:
    return {"title": "Tower Crane Harbor",
        "tagline": "Swing, release, stack the ship!",
        "howto": ["Your container swings on the crane cable.",
            "Tap RELEASE to let it fly with the swing.",
            "Land it on the ship deck to stack it.",
            "Stack 6 containers. 3 splashes and you lose!"],
        "bg": Color(0.16, 0.38, 0.62), "accent": Color(1.0, 0.84, 0.40),
        "accent2": Color(1.0, 0.55, 0.45)}

func start_game() -> void:
    stacked = 0
    splashes = 0
    swing_t = rng.randf_range(0.0, TAU)
    state = "swing"
    particles = []
    stack_cols = []
    msg = "Time the swing and tap RELEASE!"
    msg_t = 3.0
    _update_hud()

func _pivot() -> Vector2:
    return Vector2(W * 0.46, top_pad + 26.0)

func _cable_len() -> float:
    return H * 0.42

func _swing_speed() -> float:
    return 1.15 + float(stacked) * 0.14

func _swing_angle() -> float:
    return sin(swing_t) * 0.62

func _hook_pos() -> Vector2:
    var a: float = _swing_angle()
    return _pivot() + Vector2(sin(a), cos(a)) * _cable_len()

func _deck_rect() -> Rect2:
    return Rect2(W * 0.60, H - 178.0, W * 0.34, 26.0)

func _stack_top() -> float:
    return H - 178.0 - float(stacked) * 44.0

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("STACKED %d/%d   SPLASHES %d/3" % [stacked, NEED, splashes])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func release_box() -> bool:
    if state != "swing":
        return false
    var a: float = _swing_angle()
    var omega: float = cos(swing_t) * 0.62 * _swing_speed()
    box_pos = _hook_pos()
    box_vel = Vector2(cos(a), -sin(a)) * omega * _cable_len()
    box_rot = a * 0.6
    state = "fall"
    _sfx("jump", 0.9)
    return true

func _land_check(p: Vector2) -> String:
    var deck: Rect2 = _deck_rect()
    if p.x > deck.position.x + 30.0 and p.x < deck.position.x + deck.size.x - 30.0:
        return "stack"
    return "splash"

func _resolve(landed: String) -> void:
    if landed == "stack":
        stacked += 1
        stack_cols.append(palette[(stacked - 1) % palette.size()])
        if ctx != null:
            ctx.add_score(100)
        _sfx("coin")
        _burst(box_pos, Color(1.0, 0.88, 0.45), 22)
        msg = "Stacked! %d of %d aboard." % [stacked, NEED]
    else:
        splashes += 1
        _sfx("bad", 0.85)
        _burst(box_pos, Color(0.65, 0.88, 1.0), 26)
        msg = "Splash! The harbor master is not pleased."
    msg_t = 2.6
    _update_hud()
    if stacked >= NEED:
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.end_game(true, "SHIP LOADED - ALL 6 ABOARD!")
    elif splashes >= 3:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "THREE SPLASHES - SHIFT OVER")
    else:
        state = "pause"
        state_t = 1.1

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-260, 260),
            rng.randf_range(-360, -40)), "t": 0.0, "col": col})

func tap_at(_p: Vector2) -> bool:
    return release_box()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "swing":
        swing_t += delta * _swing_speed()
        box_pos = _hook_pos()
    elif state == "fall":
        box_vel.y += 980.0 * delta
        box_pos += box_vel * delta
        box_rot += delta * 0.7 * signf(box_vel.x)
        var top: float = _stack_top()
        var deck: Rect2 = _deck_rect()
        if box_pos.y >= top - 22.0 and box_pos.x > deck.position.x and box_pos.x < deck.position.x + deck.size.x:
            box_pos.y = top - 22.0
            _resolve("stack")
        elif box_pos.y >= H - 92.0:
            box_pos.y = H - 92.0
            _resolve(_land_check(box_pos))
    elif state == "pause":
        state_t -= delta
        if state_t <= 0.0:
            state = "swing"
            swing_t = rng.randf_range(0.0, TAU)
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 700.0 * delta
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
    var deck: Rect2 = _deck_rect()
    var probe: Vector2 = Vector2(deck.position.x + deck.size.x * 0.5, _stack_top() - 22.0)
    var landed: String = _land_check(probe)
    box_pos = probe
    _resolve(landed)
    return {"ok": landed == "stack" and stacked == 1, "stacked": stacked}

func _draw_box(c: Vector2, col: Color, rot: float) -> void:
    var w2: float = 92.0
    var h2: float = 22.0
    var pts := PackedVector2Array()
    for off in [Vector2(-w2, -h2), Vector2(w2, -h2), Vector2(w2, h2), Vector2(-w2, h2)]:
        var o: Vector2 = off
        pts.append(c + o.rotated(rot))
    draw_colored_polygon(pts, col)
    for i in range(-3, 4):
        var a: Vector2 = c + Vector2(float(i) * 24.0, -h2).rotated(rot)
        var b: Vector2 = c + Vector2(float(i) * 24.0, h2).rotated(rot)
        draw_line(a, b, Color(0, 0, 0, 0.22), 4.0)
    var outline := PackedVector2Array(pts)
    outline.append(pts[0])
    draw_polyline(outline, Color(1, 1, 1, 0.75), 3.0, true)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.30, 0.55, 0.82), Color(0.55, 0.78, 0.95))
    circ(Vector2(W - 130, top_pad + 40), 42, Color(1.0, 0.92, 0.60, 0.95))
    for i in range(4):
        var cx: float = 140.0 + float(i) * 300.0 + sin(time * 0.15 + float(i)) * 14.0
        circ(Vector2(cx, top_pad + 6), 30, Color(1, 1, 1, 0.8))
        circ(Vector2(cx + 36, top_pad + 14), 24, Color(1, 1, 1, 0.8))
    # distant harbor silhouettes
    for i in range(5):
        var bx: float = 30.0 + float(i) * 120.0
        rr(Rect2(bx, H - 330 - float(i % 3) * 36.0, 92, 240), Color(0.35, 0.52, 0.72, 0.55), 4)
    # water
    rr(Rect2(0, H - 96, W, 96), Color(0.14, 0.42, 0.70), 0)
    for i in range(14):
        var wx: float = float(i) * 96.0 + sin(time * 1.6 + float(i) * 1.7) * 12.0
        draw_arc(Vector2(wx, H - 66), 30, PI, TAU, 20, Color(0.75, 0.92, 1.0, 0.8), 4.0, true)
        draw_arc(Vector2(wx + 44, H - 34), 24, PI, TAU, 20, Color(0.75, 0.92, 1.0, 0.55), 3.5, true)
    # dock left
    rr(Rect2(0, H - 150, W * 0.30, 58), Color(0.42, 0.34, 0.28), 0)
    rr(Rect2(0, H - 150, W * 0.30, 12), Color(0.58, 0.47, 0.38), 0)
    _draw_box(Vector2(110, H - 172), Color(0.45, 0.70, 0.85), 0.0)
    _draw_box(Vector2(110, H - 216), Color(0.90, 0.62, 0.30), 0.0)
    # ship
    var deck: Rect2 = _deck_rect()
    var hull := PackedVector2Array([Vector2(deck.position.x - 26, deck.position.y),
        Vector2(deck.position.x + deck.size.x + 40, deck.position.y),
        Vector2(deck.position.x + deck.size.x - 8, H - 84),
        Vector2(deck.position.x + 26, H - 84)])
    draw_colored_polygon(hull, Color(0.22, 0.34, 0.55))
    rr(Rect2(deck.position.x - 26, deck.position.y, deck.size.x + 66, 16), Color(0.95, 0.55, 0.35), 4)
    txt("SS SAQLAIN", deck.position.x + deck.size.x * 0.5, deck.position.y + 58, 30,
        Color(1, 1, 1, 0.9), 320)
    # stacked containers, one proud tower
    for i in range(stack_cols.size()):
        var c: Color = stack_cols[i]
        var center := Vector2(deck.position.x + deck.size.x * 0.5,
            deck.position.y - 22.0 - float(i) * 44.0)
        _draw_box(center, c, 0.0)
    # landing guide
    if state == "swing":
        var gx: float = deck.position.x + 30.0
        while gx < deck.position.x + deck.size.x - 30.0:
            draw_line(Vector2(gx, _stack_top() - 52), Vector2(gx + 22, _stack_top() - 52),
                Color(1, 1, 1, 0.45), 4.0)
            gx += 40.0
    # crane
    var pivot: Vector2 = _pivot()
    var mast_x: float = W * 0.16
    draw_line(Vector2(mast_x, H - 150), Vector2(mast_x, pivot.y), Color(1.0, 0.78, 0.30), 16.0)
    draw_line(Vector2(mast_x - 90, pivot.y), Vector2(pivot.x + 190, pivot.y), Color(1.0, 0.78, 0.30), 14.0)
    draw_line(Vector2(mast_x, pivot.y - 66), Vector2(pivot.x + 180, pivot.y), Color(1.0, 0.78, 0.30), 6.0)
    draw_line(Vector2(mast_x, pivot.y - 66), Vector2(mast_x - 84, pivot.y), Color(1.0, 0.78, 0.30), 6.0)
    for i in range(7):
        var yy: float = pivot.y + 40.0 + float(i) * 58.0
        if yy < H - 170:
            draw_line(Vector2(mast_x - 26, yy), Vector2(mast_x + 26, yy + 42), Color(0.85, 0.62, 0.20), 6.0)
    rr(Rect2(mast_x - 34, pivot.y - 6, 68, 54), Color(0.30, 0.40, 0.58), 8)
    rr(Rect2(mast_x - 24, pivot.y + 4, 48, 30), Color(0.75, 0.92, 1.0), 5)
    circ(pivot, 13, Color(0.30, 0.34, 0.42))
    # cable + swinging/falling box
    if state == "swing":
        draw_line(pivot, box_pos + Vector2(0, -22), Color(0.95, 0.97, 1.0), 4.0)
        draw_line(box_pos + Vector2(-70, -22), box_pos + Vector2(0, -44), Color(0.95, 0.97, 1.0), 3.0)
        draw_line(box_pos + Vector2(70, -22), box_pos + Vector2(0, -44), Color(0.95, 0.97, 1.0), 3.0)
        _draw_box(box_pos, palette[stacked % palette.size()], _swing_angle() * 0.55)
    elif state == "fall":
        _draw_box(box_pos, palette[stacked % palette.size()], box_rot)
    # release button
    var br := Rect2(W * 0.5 - 170, H - 86, 340, 62)
    var bc: Color = Color(0.88, 0.42, 0.28) if state == "swing" else Color(0.45, 0.48, 0.52)
    rr(br, bc, 16)
    rr_outline(br, Color(1, 1, 1, 0.85), 16, 3)
    txt("RELEASE!" if state == "swing" else "...", br.get_center().x, br.get_center().y + 15, 38, Color.WHITE, 320)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"])
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill := Rect2(W * 0.5 - 330, top_pad - 64, 660, 48)
    rr(pill, Color(0.08, 0.20, 0.40, 0.92), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Release at the top of the swing for distance!"
    txt(line, W * 0.5, top_pad - 33, 26, Color.WHITE, 640)

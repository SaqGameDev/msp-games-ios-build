extends "res://scripts/game_base.gd"
## Pancake Pan Flip — timing arcade. Drag to slide the pan along
## the stove, tap FLIP to toss the pancake skyward, then get the
## pan underneath to catch it. Every catch browns the pancake and
## adds one to the serving stack; a pancake on the floor is a
## strike. Catch 10 flips to win, 3 misses loses. Each toss flies
## higher and faster than the last.

const QUOTA: int = 10
const MAX_STRIKES: int = 3
const PAN_Y: float = 918.0
const FLOOR_Y: float = 1006.0
const GRAVITY: float = 1450.0
const CATCH_HALF: float = 98.0

var flips: int = 0
var strikes: int = 0
var pan_x: float = 360.0
var pan_target_x: float = 360.0
var pancake_state: String = "pan"
var pancake_pos: Vector2 = Vector2(360.0, PAN_Y - 16.0)
var pancake_vel: Vector2 = Vector2.ZERO
var pancake_rot: float = 0.0
var rot_vel: float = 0.0
var squash_t: float = 0.0
var splat_t: float = 0.0
var splat_x: float = 360.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Pancake Pan Flip", "tagline": "Toss it high, catch it clean!", "howto": ["Drag to slide the pan left and right.", "Tap FLIP to toss the pancake into the air.", "Get the pan under it to catch each flip.", "Catch 10 flips to win. 3 floor splats loses."], "bg": Color(0.30, 0.42, 0.55), "accent": Color(0.98, 0.78, 0.42), "accent2": Color(0.94, 0.52, 0.34)}

func start_game() -> void:
    flips = 0
    strikes = 0
    state = "play"
    particles = []
    pan_x = W * 0.5
    pan_target_x = W * 0.5
    pancake_state = "pan"
    pancake_pos = Vector2(pan_x, PAN_Y - 16.0)
    pancake_vel = Vector2.ZERO
    pancake_rot = 0.0
    rot_vel = 0.0
    squash_t = 0.0
    splat_t = 0.0
    msg = "Drag the pan, tap FLIP to toss!"
    msg_t = 3.6
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("FLIPS %d/%d   SPLATS %d/%d" % [flips, QUOTA, strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-200.0, 200.0), rng.randf_range(-320.0, -60.0)), "t": 0.0, "col": col})

func _flip_btn() -> Rect2:
    return Rect2(200.0, 1036.0, 320.0, 96.0)

func toss() -> bool:
    if state != "play" or pancake_state != "pan":
        return false
    pancake_state = "air"
    var power: float = 980.0 + float(flips) * 34.0
    var drift: float = rng.randf_range(-150.0, 150.0)
    if flips == 0:
        drift = 90.0
    pancake_vel = Vector2(drift, -power)
    rot_vel = rng.randf_range(7.0, 10.0)
    if drift < 0.0:
        rot_vel = -rot_vel
    _sfx("jump", 1.0 + float(flips) * 0.04)
    _burst(pancake_pos + Vector2(0, 14.0), Color(0.99, 0.88, 0.60), 10)
    msg = "Up it goes - get under it!"
    msg_t = 1.6
    return true

func _catch() -> void:
    flips += 1
    pancake_state = "pan"
    pancake_vel = Vector2.ZERO
    pancake_rot = 0.0
    rot_vel = 0.0
    squash_t = 0.32
    _sfx("good", 1.0 + float(flips) * 0.05)
    _burst(Vector2(pan_x, PAN_Y - 30.0), Color(0.99, 0.85, 0.45), 18)
    if ctx != null:
        ctx.add_score(80)
    _update_hud()
    if flips >= QUOTA:
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.add_score(300)
            ctx.end_game(true, "FLIP MASTER - 10 PERFECT CATCHES!")
        return
    msg = "Caught! Flip %d/%d - toss again!" % [flips, QUOTA]
    msg_t = 2.0

func _miss() -> void:
    strikes += 1
    splat_t = 1.1
    splat_x = pancake_pos.x
    _sfx("bad", 0.85)
    _burst(Vector2(pancake_pos.x, FLOOR_Y), Color(0.95, 0.78, 0.48), 20)
    _update_hud()
    if strikes >= MAX_STRIKES:
        state = "over"
        pancake_state = "floor"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "FLOOR PANCAKES - %d FLIPS CAUGHT" % flips)
        return
    pancake_state = "pan"
    pancake_vel = Vector2.ZERO
    pancake_rot = 0.0
    rot_vel = 0.0
    pan_target_x = W * 0.5
    msg = "SPLAT! Fresh batter. Splat %d/%d" % [strikes, MAX_STRIKES]
    msg_t = 2.6

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if squash_t > 0.0:
        squash_t -= delta
    if splat_t > 0.0:
        splat_t -= delta
    pan_x = float(move_toward(pan_x, pan_target_x, 2400.0 * delta))
    if pancake_state == "pan":
        pancake_pos = Vector2(pan_x, PAN_Y - 16.0)
    elif pancake_state == "air" and state == "play":
        pancake_vel.y += GRAVITY * delta
        pancake_pos += pancake_vel * delta
        pancake_rot += rot_vel * delta
        if pancake_pos.x < 78.0:
            pancake_pos.x = 78.0
            pancake_vel.x = absf(pancake_vel.x)
            rot_vel = absf(rot_vel)
            _sfx("tap", 0.9)
        elif pancake_pos.x > W - 78.0:
            pancake_pos.x = W - 78.0
            pancake_vel.x = -absf(pancake_vel.x)
            rot_vel = -absf(rot_vel)
            _sfx("tap", 0.9)
        if pancake_vel.y > 0.0 and pancake_pos.y >= PAN_Y - 22.0 and pancake_pos.y <= PAN_Y + 46.0 and absf(pancake_pos.x - pan_x) <= CATCH_HALF:
            _catch()
        elif pancake_pos.y >= FLOOR_Y:
            pancake_pos.y = FLOOR_Y
            _miss()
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
    if state != "play":
        return
    if event is InputEventScreenDrag:
        var dp: Vector2 = press_pos(event)
        pan_target_x = clampf(dp.x, 118.0, W - 118.0)
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        if _flip_btn().grow(8.0).has_point(p):
            toss()
            return
        pan_target_x = clampf(p.x, 118.0, W - 118.0)

func smoke_exercise() -> Dictionary:
    pancake_state = "pan"
    pan_x = W * 0.5
    pan_target_x = W * 0.5
    pancake_pos = Vector2(pan_x, PAN_Y - 16.0)
    var tossed: bool = toss()
    var rising: bool = pancake_state == "air" and pancake_vel.y < 0.0
    var before: int = flips
    pancake_pos = Vector2(pan_x, PAN_Y - 30.0)
    pancake_vel = Vector2(0.0, 320.0)
    process_game(0.05)
    return {"ok": tossed and rising and flips == before + 1 and pancake_state == "pan", "flips": flips, "strikes": strikes}

func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
    var pts: PackedVector2Array = PackedVector2Array()
    for k in range(40):
        var ang: float = float(k) * TAU / 40.0
        pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
    draw_colored_polygon(pts, col)

func _pancake_color() -> Color:
    var pale: Color = Color(0.98, 0.84, 0.56)
    var golden: Color = Color(0.88, 0.60, 0.30)
    return pale.lerp(golden, clampf(float(flips) / 9.0, 0.0, 1.0))

func _draw_pancake(c: Vector2, rx: float, ry: float, col: Color) -> void:
    _ellipse(c + Vector2(0, ry * 0.55), rx, ry * 0.82, Color(col.r * 0.78, col.g * 0.74, col.b * 0.72))
    _ellipse(c, rx, ry, col)
    _ellipse(c + Vector2(-rx * 0.22, -ry * 0.30), rx * 0.52, ry * 0.48, Color(col.r * 1.08, col.g * 1.08, col.b * 1.05))
    if ry > 9.0:
        for k in range(5):
            var bx: float = c.x - rx * 0.55 + float(k) * rx * 0.27
            circ(Vector2(bx, c.y + sin(float(k) * 2.3) * ry * 0.3), 5.0, Color(col.r * 0.82, col.g * 0.78, col.b * 0.75))

func _draw_stack() -> void:
    var base: Vector2 = Vector2(104.0, 838.0)
    txt("STACK", base.x, base.y - 196.0, 25, Color(0.99, 0.90, 0.76), 140.0)
    _ellipse(base + Vector2(0, 20.0), 86.0, 22.0, Color(0.95, 0.94, 0.92))
    _ellipse(base + Vector2(0, 16.0), 72.0, 17.0, Color(0.85, 0.85, 0.83))
    for k in range(flips):
        var ly: float = base.y + 2.0 - float(k) * 17.0
        var off: float = sin(float(k) * 1.8) * 5.0
        var shade: float = 0.92 + float(k % 3) * 0.05
        _draw_pancake(Vector2(base.x + off, ly), 62.0, 15.0, Color(0.94 * shade, 0.70 * shade, 0.40 * shade))
    if flips >= 3:
        var top_y: float = base.y + 2.0 - float(flips - 1) * 17.0
        rr(Rect2(base.x - 17.0, top_y - 30.0, 34.0, 24.0), Color(0.99, 0.88, 0.45), 6)
        _ellipse(Vector2(base.x, top_y - 6.0), 44.0, 10.0, Color(0.72, 0.42, 0.18, 0.75))

func _draw_bowl() -> void:
    var c: Vector2 = Vector2(W - 104.0, 838.0)
    txt("BATTER", c.x, c.y - 96.0, 25, Color(0.99, 0.90, 0.76), 140.0)
    var bowl: PackedVector2Array = PackedVector2Array([c + Vector2(-72.0, -28.0), c + Vector2(72.0, -28.0), c + Vector2(46.0, 42.0), c + Vector2(-46.0, 42.0)])
    draw_colored_polygon(bowl, Color(0.72, 0.36, 0.34))
    _ellipse(c + Vector2(0, -28.0), 72.0, 20.0, Color(0.98, 0.86, 0.60))
    _ellipse(c + Vector2(-14.0, -32.0), 40.0, 12.0, Color(0.99, 0.91, 0.70))
    draw_line(c + Vector2(18.0, -36.0), c + Vector2(66.0, -104.0), Color(0.65, 0.68, 0.72), 9.0)
    for k in range(3):
        var ang: float = -0.5 + float(k) * 0.5
        draw_arc(c + Vector2(14.0, -34.0), 24.0, PI + ang, TAU + ang, 16, Color(0.75, 0.78, 0.82), 5.0, true)
    circ(c + Vector2(-52.0, 58.0), 17.0, Color(0.99, 0.95, 0.88))
    circ(c + Vector2(-52.0, 44.0), 12.0, Color(0.99, 0.96, 0.90))

func _draw_pan() -> void:
    var c: Vector2 = Vector2(pan_x, PAN_Y)
    var handle_dir: float = 1.0 if pan_x < W * 0.5 else -1.0
    rr(Rect2(c.x + handle_dir * 96.0 - (150.0 if handle_dir < 0.0 else 0.0), c.y - 4.0, 150.0, 26.0), Color(0.22, 0.20, 0.22), 12)
    circ(Vector2(c.x + handle_dir * 232.0, c.y + 9.0), 11.0, Color(0.38, 0.36, 0.40))
    _ellipse(c + Vector2(0, 30.0), 122.0, 30.0, Color(0, 0, 0, 0.35))
    _ellipse(c + Vector2(0, 16.0), 122.0, 38.0, Color(0.20, 0.20, 0.24))
    _ellipse(c, 122.0, 40.0, Color(0.32, 0.32, 0.38))
    _ellipse(c, 104.0, 31.0, Color(0.16, 0.16, 0.20))
    _ellipse(c + Vector2(-30.0, -8.0), 52.0, 14.0, Color(1, 1, 1, 0.13))
    if pancake_state == "air":
        var guide_col: Color = Color(0.55, 0.98, 0.60, 0.55) if absf(pancake_pos.x - pan_x) <= CATCH_HALF else Color(1, 1, 1, 0.30)
        draw_line(Vector2(pancake_pos.x, pancake_pos.y + 30.0), Vector2(pancake_pos.x, PAN_Y - 8.0), guide_col, 4.0)
        ring(Vector2(pancake_pos.x, PAN_Y - 6.0), 26.0, guide_col, 5.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.55, 0.72, 0.86), Color(0.34, 0.48, 0.64))
    for row in range(6):
        for col in range(6):
            var tx: float = 24.0 + float(col) * 114.0
            var ty: float = top_pad + 128.0 + float(row) * 104.0
            rr(Rect2(tx, ty, 104.0, 94.0), Color(1, 1, 1, 0.10), 8)
    circ(Vector2(W - 110.0, top_pad + 84.0), 46.0, Color(0.99, 0.88, 0.50))
    circ(Vector2(W - 110.0, top_pad + 84.0), 58.0, Color(0.99, 0.88, 0.50, 0.25))
    txt("DRAG THE PAN - CATCH THE FLIP", W * 0.5, top_pad + 52.0, 33, Color.WHITE, W - 60.0)
    for k in range(QUOTA):
        var px: float = W * 0.5 + (float(k) - 4.5) * 52.0
        var done: bool = k < flips
        _ellipse(Vector2(px, top_pad + 96.0), 21.0, 11.0, Color(0.94, 0.70, 0.40) if done else Color(1, 1, 1, 0.35))
        if done:
            _ellipse(Vector2(px, top_pad + 92.0), 17.0, 8.0, Color(0.98, 0.78, 0.48))
    _draw_stack()
    _draw_bowl()
    rr(Rect2(0.0, 952.0, W, 78.0), Color(0.24, 0.24, 0.28), 0)
    draw_line(Vector2(0.0, 952.0), Vector2(W, 952.0), Color(0.48, 0.48, 0.54), 7.0)
    for k in range(4):
        var bx: float = 100.0 + float(k) * 174.0
        _ellipse(Vector2(bx, 990.0), 62.0, 20.0, Color(0.14, 0.14, 0.17))
        for j in range(5):
            var fx: float = bx - 40.0 + float(j) * 20.0
            var fh: float = 16.0 + sin(time * 12.0 + float(k * 5 + j) * 1.6) * 6.0
            var flame: PackedVector2Array = PackedVector2Array([Vector2(fx - 8.0, 986.0), Vector2(fx, 986.0 - fh), Vector2(fx + 8.0, 986.0)])
            draw_colored_polygon(flame, Color(0.40, 0.65, 0.98, 0.75))
    if splat_t > 0.0:
        _ellipse(Vector2(splat_x, FLOOR_Y + 8.0), 84.0, 18.0, Color(0.94, 0.74, 0.46))
        _ellipse(Vector2(splat_x - 40.0, FLOOR_Y + 14.0), 34.0, 10.0, Color(0.90, 0.68, 0.42))
        _ellipse(Vector2(splat_x + 52.0, FLOOR_Y + 12.0), 28.0, 9.0, Color(0.90, 0.68, 0.42))
        txt("SPLAT!", splat_x, FLOOR_Y - 34.0, 34, Color(0.99, 0.55, 0.45), 180.0)
    _draw_pan()
    if pancake_state == "pan":
        var sq: float = 1.0
        if squash_t > 0.0:
            sq = 0.62 + (0.32 - squash_t) * 1.1
        _draw_pancake(Vector2(pan_x, PAN_Y - 14.0), 88.0, 24.0 * sq, _pancake_color())
        if flips >= 2:
            rr(Rect2(pan_x - 16.0, PAN_Y - 52.0 * sq, 32.0, 22.0), Color(0.99, 0.88, 0.45), 6)
    elif pancake_state == "air":
        var spin: float = absf(cos(pancake_rot))
        var ry: float = 6.0 + spin * 20.0
        _draw_pancake(pancake_pos, 84.0, ry, _pancake_color())
        for k in range(3):
            var trail_y: float = pancake_pos.y + 34.0 + float(k) * 26.0
            draw_line(Vector2(pancake_pos.x - 44.0, trail_y), Vector2(pancake_pos.x + 44.0, trail_y), Color(1, 1, 1, 0.28 - float(k) * 0.08), 5.0)
    elif pancake_state == "floor":
        _draw_pancake(Vector2(pancake_pos.x, FLOOR_Y + 6.0), 88.0, 16.0, _pancake_color())
    var btn: Rect2 = _flip_btn()
    var ready: bool = pancake_state == "pan" and state == "play"
    var bcol: Color = Color(0.94, 0.52, 0.30) if ready else Color(0.55, 0.52, 0.55)
    if ready:
        var pulse: float = 0.55 + sin(time * 7.0) * 0.30
        rr(btn.grow(7.0), Color(0.99, 0.82, 0.40, pulse), 26)
    rr(Rect2(btn.position.x, btn.position.y + 8.0, btn.size.x, btn.size.y), Color(0, 0, 0, 0.35), 24)
    rr(btn, bcol, 24)
    rr_outline(btn, Color.WHITE, 24, 5)
    var btn_line: String = "FLIP!" if ready else "CATCH IT..."
    txt(btn_line, btn.get_center().x, btn.get_center().y + 17.0, 50, Color.WHITE, 300.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.16, 0.24, 0.34, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Drag the pan, tap FLIP, catch the pancake."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 100.0)

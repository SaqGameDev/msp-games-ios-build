extends "res://scripts/game_base.gd"
## Brick Breaker Bazaar — landscape 1280x720. Bounce a glowing orb off
## your market counter to smash the stall-bricks of the bazaar. Some
## stalls are reinforced (two hits), and falling charms widen your
## counter, pay out gems, or rarely grant an extra life. Clear both
## bazaar layouts to win; drop the orb three times and the market closes.

const LEVELS: int = 2
const START_LIVES: int = 3
const BALL_R: float = 15.0
const PADDLE_Y: float = 636.0
const PADDLE_H: float = 26.0
const PADDLE_W: float = 196.0
const WIDE_W: float = 292.0
const ROW_COLS: Array = [Color(0.92, 0.40, 0.36), Color(0.98, 0.62, 0.30),
    Color(0.99, 0.82, 0.36), Color(0.48, 0.85, 0.52),
    Color(0.38, 0.72, 0.92), Color(0.72, 0.52, 0.95)]
const PU_WIDE: int = 0
const PU_GEM: int = 1
const PU_LIFE: int = 2

var level_i: int = 0
var lives: int = START_LIVES
var bricks: Array = []       # {x, y, w, h, hp, maxhp, col, alive}
var bricks_broken: int = 0
var bricks_left: int = 0
var paddle_x: float = 640.0
var paddle_target: float = 640.0
var wide_t: float = 0.0
var ball_pos: Vector2 = Vector2(640, 600)
var ball_vel: Vector2 = Vector2(240, -480)
var ball_speed: float = 540.0
var state: String = "serve"  # serve | play | levelclear | over
var state_t: float = 0.0
var powerups: Array = []     # {pos, kind, t}
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var trail: Array = []
var gems: int = 0

func meta() -> Dictionary:
    return {"title": "Brick Breaker Bazaar",
        "tagline": "Smash the stalls, catch the charms!",
        "howto": ["Drag to slide your market counter along the bottom.",
            "Tap to launch the orb. Bounce it into the stall-bricks.",
            "Catch falling charms: wide counter, gems, extra life.",
            "Clear both bazaar layouts. Drop the orb 3 times and lose!"],
        "bg": Color(0.20, 0.12, 0.34), "accent": Color(0.99, 0.78, 0.34),
        "accent2": Color(0.96, 0.52, 0.62)}

func start_game() -> void:
    level_i = 0
    lives = START_LIVES
    bricks_broken = 0
    gems = 0
    particles = []
    powerups = []
    trail = []
    paddle_x = W * 0.5
    paddle_target = W * 0.5
    wide_t = 0.0
    msg = "Layout 1: drag to move, tap to launch the orb!"
    msg_t = 3.0
    _build_level(0)
    _serve()
    _update_hud()

func _paddle_w() -> float:
    return WIDE_W if wide_t > 0.0 else PADDLE_W

func _build_level(i: int) -> void:
    level_i = i
    bricks = []
    powerups = []
    if i == 0:
        var cols: int = 9
        var rows: int = 4
        var bw: float = 114.0
        var bh: float = 46.0
        var x0: float = W * 0.5 - (float(cols) * bw + float(cols - 1) * 8.0) * 0.5
        var y0: float = top_pad + 72.0
        for r in range(rows):
            for c in range(cols):
                var hp: int = 2 if (r + c) % 5 == 0 else 1
                var col: Color = ROW_COLS[r % ROW_COLS.size()]
                bricks.append({"x": x0 + float(c) * (bw + 8.0),
                    "y": y0 + float(r) * (bh + 8.0), "w": bw, "h": bh,
                    "hp": hp, "maxhp": hp, "col": col, "alive": true})
    else:
        var cols2: int = 10
        var rows2: int = 5
        var bw2: float = 104.0
        var bh2: float = 42.0
        var x02: float = W * 0.5 - (float(cols2) * bw2 + float(cols2 - 1) * 8.0) * 0.5
        var y02: float = top_pad + 62.0
        for r2 in range(rows2):
            for c2 in range(cols2):
                # Arch-and-diamond layout: carve a doorway and two windows.
                var doorway: bool = r2 >= 3 and c2 == 4
                var window_l: bool = r2 == 2 and c2 == 2
                var window_r: bool = r2 == 2 and c2 == 7
                if doorway or window_l or window_r:
                    continue
                var hp2: int = 2 if (r2 * 3 + c2) % 4 == 0 or r2 == 0 else 1
                var col2: Color = ROW_COLS[(r2 + 2) % ROW_COLS.size()]
                bricks.append({"x": x02 + float(c2) * (bw2 + 8.0),
                    "y": y02 + float(r2) * (bh2 + 8.0), "w": bw2, "h": bh2,
                    "hp": hp2, "maxhp": hp2, "col": col2, "alive": true})
    bricks_left = bricks.size()
    ball_speed = 580.0 if i == 0 else 645.0

func _serve() -> void:
    state = "serve"
    ball_pos = Vector2(paddle_x, PADDLE_Y - BALL_R - 4.0)
    ball_vel = Vector2.ZERO
    trail = []

func launch() -> void:
    if state != "serve":
        return
    state = "play"
    var ang: float = rng.randf_range(-0.55, 0.55)
    ball_vel = Vector2(sin(ang), -cos(ang)) * ball_speed
    _sfx("jump", 1.0)
    msg = "Orb away! Clear every stall-brick!"
    msg_t = 1.8

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("LAYOUT %d/%d   BRICKS %d   LIVES %d" % [level_i + 1,
        LEVELS, bricks_left, lives])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p,
            "vel": Vector2(rng.randf_range(-250, 250), rng.randf_range(-330, -30)),
            "t": 0.0, "col": col})

func _brick_rect(b: Dictionary) -> Rect2:
    return Rect2(float(b["x"]), float(b["y"]), float(b["w"]), float(b["h"]))

func _hit_brick(b: Dictionary) -> void:
    b["hp"] = int(b["hp"]) - 1
    var rect: Rect2 = _brick_rect(b)
    var col: Color = b["col"]
    if int(b["hp"]) > 0:
        _sfx("hit", 0.8)
        _burst(ball_pos, col, 8)
        msg = "Reinforced stall cracked - one more hit!"
        msg_t = 1.4
        return
    b["alive"] = false
    bricks_broken += 1
    bricks_left -= 1
    _add(40)
    _sfx("pop", 0.95 + float(bricks_broken % 8) * 0.04)
    _burst(rect.get_center(), col, 16)
    ball_speed = minf(ball_speed + 3.5, 830.0)
    if rng.randf() < 0.20:
        var roll: float = rng.randf()
        var kind: int = PU_GEM
        if roll < 0.45:
            kind = PU_WIDE
        elif roll > 0.93:
            kind = PU_LIFE
        powerups.append({"pos": rect.get_center(), "kind": kind, "t": 0.0})
    if bricks_left <= 0:
        _level_done()
    _update_hud()

func _level_done() -> void:
    _add(300 + level_i * 200)
    _burst(Vector2(W * 0.5, H * 0.40), Color(0.99, 0.85, 0.40), 40)
    if level_i + 1 >= LEVELS:
        state = "over"
        _add(lives * 100)
        _update_hud()
        if ctx != null:
            ctx.end_game(true, "BAZAAR CLEARED - MASTER BREAKER!")
        return
    state = "levelclear"
    state_t = 1.6
    _sfx("win", 1.05)
    msg = "Layout cleared! The grand bazaar awaits..."
    msg_t = 2.4
    _update_hud()

func _lose_ball() -> void:
    lives -= 1
    _sfx("hurt", 0.85)
    _burst(Vector2(ball_pos.x, H - 30.0), Color(0.96, 0.50, 0.45), 18)
    if lives <= 0:
        state = "over"
        msg = "The orb is lost among the stalls..."
        msg_t = 3.0
        _update_hud()
        if ctx != null:
            ctx.end_game(false, "MARKET CLOSED - %d BRICKS BROKEN" % bricks_broken)
        return
    msg = "Orb dropped! %d %s left. Tap to launch." % [lives,
        "life" if lives == 1 else "lives"]
    msg_t = 2.4
    wide_t = 0.0
    ball_speed = maxf(ball_speed - 60.0, 560.0)
    _serve()
    _update_hud()

func step_ball(delta: float) -> void:
    if state != "play":
        return
    var speed_now: float = ball_vel.length()
    if speed_now < 1.0:
        ball_vel = Vector2(0.3, -1.0).normalized() * ball_speed
        speed_now = ball_speed
    # Substep so a fast orb can never tunnel through a brick or the counter.
    var steps: int = clampi(int(ceil(speed_now * delta / 7.0)), 1, 16)
    var dt: float = delta / float(steps)
    for s in range(steps):
        if state != "play":
            return
        var prev: Vector2 = ball_pos
        ball_pos += ball_vel * dt
        # side and top walls
        if ball_pos.x < 34.0 + BALL_R:
            ball_pos.x = 34.0 + BALL_R
            ball_vel.x = absf(ball_vel.x)
            _sfx("tap", 0.8)
        elif ball_pos.x > W - 34.0 - BALL_R:
            ball_pos.x = W - 34.0 - BALL_R
            ball_vel.x = -absf(ball_vel.x)
            _sfx("tap", 0.8)
        if ball_pos.y < top_pad + 26.0 + BALL_R:
            ball_pos.y = top_pad + 26.0 + BALL_R
            ball_vel.y = absf(ball_vel.y)
            _sfx("tap", 0.85)
        # counter bounce: offset steers the angle
        var pw: float = _paddle_w()
        if ball_vel.y > 0.0 and ball_pos.y + BALL_R >= PADDLE_Y \
                and ball_pos.y - BALL_R <= PADDLE_Y + PADDLE_H \
                and absf(ball_pos.x - paddle_x) <= pw * 0.5 + BALL_R * 0.6:
            var offset: float = clampf((ball_pos.x - paddle_x) / (pw * 0.5),
                -1.0, 1.0)
            var ang: float = offset * 1.05
            ball_vel = Vector2(sin(ang), -cos(ang)) * ball_speed
            ball_pos.y = PADDLE_Y - BALL_R - 1.0
            _sfx("hit", 1.05)
            _burst(ball_pos + Vector2(0, 12), Color(0.99, 0.85, 0.50), 5)
            continue
        # bricks: circle vs rect, reflect by the side we came from
        for b in bricks:
            var bd: Dictionary = b
            if not bool(bd["alive"]):
                continue
            var rect: Rect2 = _brick_rect(bd)
            var closest: Vector2 = Vector2(
                clampf(ball_pos.x, rect.position.x, rect.position.x + rect.size.x),
                clampf(ball_pos.y, rect.position.y, rect.position.y + rect.size.y))
            if ball_pos.distance_to(closest) > BALL_R:
                continue
            if prev.y + BALL_R <= rect.position.y + 2.0 and ball_vel.y > 0.0:
                ball_vel.y = -absf(ball_vel.y)
                ball_pos.y = rect.position.y - BALL_R - 1.0
            elif prev.y - BALL_R >= rect.position.y + rect.size.y - 2.0 \
                    and ball_vel.y < 0.0:
                ball_vel.y = absf(ball_vel.y)
                ball_pos.y = rect.position.y + rect.size.y + BALL_R + 1.0
            elif prev.x + BALL_R <= rect.position.x + 2.0 and ball_vel.x > 0.0:
                ball_vel.x = -absf(ball_vel.x)
                ball_pos.x = rect.position.x - BALL_R - 1.0
            elif prev.x - BALL_R >= rect.position.x + rect.size.x - 2.0 \
                    and ball_vel.x < 0.0:
                ball_vel.x = absf(ball_vel.x)
                ball_pos.x = rect.position.x + rect.size.x + BALL_R + 1.0
            else:
                # Corner graze: reflect along the shallower penetration.
                var pen_x: float = minf(ball_pos.x - rect.position.x,
                    rect.position.x + rect.size.x - ball_pos.x)
                var pen_y: float = minf(ball_pos.y - rect.position.y,
                    rect.position.y + rect.size.y - ball_pos.y)
                if pen_y <= pen_x:
                    ball_vel.y = -ball_vel.y
                else:
                    ball_vel.x = -ball_vel.x
            # Keep speed exact and avoid near-horizontal stalls.
            if absf(ball_vel.y) < ball_speed * 0.28:
                var dir_y: float = 1.0 if ball_vel.y >= 0.0 else -1.0
                ball_vel.y = dir_y * ball_speed * 0.28
            ball_vel = ball_vel.normalized() * ball_speed
            _hit_brick(bd)
            break
        if ball_pos.y - BALL_R > H + 10.0:
            _lose_ball()
            return

func _step_powerups(delta: float) -> void:
    var kept: Array = []
    for pu in powerups:
        var d: Dictionary = pu
        d["t"] = float(d["t"]) + delta
        var pos: Vector2 = d["pos"]
        pos.y += 215.0 * delta
        pos.x += sin(float(d["t"]) * 4.0) * 26.0 * delta
        d["pos"] = pos
        var caught: bool = pos.y >= PADDLE_Y - 16.0 and pos.y <= PADDLE_Y + 34.0 \
            and absf(pos.x - paddle_x) <= _paddle_w() * 0.5 + 20.0
        if caught:
            var kind: int = int(d["kind"])
            if kind == PU_WIDE:
                wide_t = 14.0
                _add(30)
                _sfx("power", 1.1)
                msg = "Wide counter charm! 14 seconds of reach."
            elif kind == PU_GEM:
                gems += 1
                _add(150)
                _sfx("coin", 1.2)
                msg = "Gem charm! +150 points."
            else:
                lives = mini(lives + 1, 5)
                _add(100)
                _sfx("win", 1.15)
                msg = "Extra life charm! Lives: %d" % lives
            msg_t = 2.0
            _burst(pos, Color(0.99, 0.86, 0.45), 16)
            _update_hud()
        elif pos.y < H + 30.0:
            kept.append(d)
    powerups = kept

func process_game(delta: float) -> void:
    time += delta
    delta = minf(delta, 0.05)
    if msg_t > 0.0:
        msg_t -= delta
    if wide_t > 0.0:
        wide_t -= delta
    # Counter glides fast toward the finger.
    var max_move: float = 2600.0 * delta
    var diff: float = paddle_target - paddle_x
    paddle_x += clampf(diff, -max_move, max_move)
    var half: float = _paddle_w() * 0.5
    paddle_x = clampf(paddle_x, 34.0 + half, W - 34.0 - half)
    if state == "serve":
        ball_pos = Vector2(paddle_x, PADDLE_Y - BALL_R - 4.0)
    elif state == "play":
        step_ball(delta)
        trail.append({"pos": ball_pos, "t": 0.0})
        if trail.size() > 14:
            trail.remove_at(0)
    elif state == "levelclear":
        state_t -= delta
        if state_t <= 0.0:
            _build_level(level_i + 1)
            _serve()
            msg = "Grand bazaar layout! Tap to launch."
            msg_t = 2.4
            _update_hud()
    _step_powerups(delta)
    var kept_t: Array = []
    for tp in trail:
        var td: Dictionary = tp
        td["t"] = float(td["t"]) + delta
        if float(td["t"]) < 0.22:
            kept_t.append(td)
    trail = kept_t
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 620.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.95:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        var p: Vector2 = press_pos(event)
        paddle_target = clampf(p.x, 60.0, W - 60.0)
        if state == "serve":
            launch()
    elif event is InputEventScreenDrag:
        var p2: Vector2 = press_pos(event)
        paddle_target = clampf(p2.x, 60.0, W - 60.0)

func smoke_exercise() -> Dictionary:
    # Pick a lowest-row brick so the orb below it has a clear run up.
    var target: Dictionary = {}
    var lowest_y: float = -1.0
    for b in bricks:
        var bd: Dictionary = b
        if bool(bd["alive"]) and float(bd["y"]) > lowest_y:
            lowest_y = float(bd["y"])
            target = bd
    if target.is_empty():
        return {"ok": false, "reason": "no bricks"}
    target["hp"] = 1
    var rect: Rect2 = _brick_rect(target)
    state = "play"
    paddle_x = W * 0.5
    paddle_target = paddle_x
    ball_pos = Vector2(rect.get_center().x,
        rect.position.y + rect.size.y + BALL_R + 6.0)
    ball_vel = Vector2(0.0, -ball_speed)
    var before: int = bricks_broken
    for i in range(12):
        step_ball(1.0 / 60.0)
        if bricks_broken > before:
            break
    return {"ok": bricks_broken == before + 1 and not bool(target["alive"]),
        "bricks_broken": bricks_broken, "bricks_left": bricks_left}

func _draw_heart(c: Vector2, s: float, col: Color) -> void:
    circ(c + Vector2(-s * 0.34, -s * 0.18), s * 0.38, col)
    circ(c + Vector2(s * 0.34, -s * 0.18), s * 0.38, col)
    var pts: PackedVector2Array = PackedVector2Array([
        c + Vector2(-s * 0.68, -s * 0.05), c + Vector2(s * 0.68, -s * 0.05),
        c + Vector2(0, s * 0.85)])
    draw_colored_polygon(pts, col)

func _draw_brick(b: Dictionary) -> void:
    var rect: Rect2 = _brick_rect(b)
    var col: Color = b["col"]
    var hp: int = int(b["hp"])
    var maxhp: int = int(b["maxhp"])
    rr(Rect2(rect.position.x, rect.position.y + 4, rect.size.x, rect.size.y),
        Color(0, 0, 0, 0.35), 9)
    rr(rect, col, 9)
    # striped awning along the top of the stall
    var stripe_w: float = rect.size.x / 6.0
    for i in range(6):
        var sc: Color = Color(0.98, 0.95, 0.88) if i % 2 == 0 else col.darkened(0.28)
        rr(Rect2(rect.position.x + float(i) * stripe_w, rect.position.y,
            stripe_w, 13.0), sc, 4)
    # goods on the counter shelf
    for i2 in range(4):
        var gx: float = rect.position.x + rect.size.x * (0.18 + float(i2) * 0.21)
        circ(Vector2(gx, rect.position.y + rect.size.y - 12.0), 6.5,
            col.lightened(0.45))
    if maxhp > 1:
        rr_outline(rect, Color(0.99, 0.86, 0.42), 9, 3)
        star(rect.get_center() + Vector2(0, 3), 10, Color(0.99, 0.88, 0.48))
    if hp < maxhp:
        var c: Vector2 = rect.get_center()
        draw_line(c + Vector2(-22, -12), c + Vector2(-4, 2),
            Color(0.16, 0.10, 0.10, 0.75), 3.0)
        draw_line(c + Vector2(-4, 2), c + Vector2(14, -8),
            Color(0.16, 0.10, 0.10, 0.75), 3.0)
        draw_line(c + Vector2(-4, 2), c + Vector2(6, 14),
            Color(0.16, 0.10, 0.10, 0.75), 3.0)

func _draw_powerup(d: Dictionary) -> void:
    var pos: Vector2 = d["pos"]
    var kind: int = int(d["kind"])
    var bob: float = sin(float(d["t"]) * 6.0) * 3.0
    var c: Vector2 = pos + Vector2(0, bob)
    circ(c, 27, Color(0.14, 0.10, 0.30, 0.92))
    ring(c, 27, Color(0.99, 0.84, 0.42), 4.0)
    if kind == PU_WIDE:
        rr(Rect2(c.x - 17, c.y - 6, 34, 12), Color(0.45, 0.90, 0.95), 6)
        var left: PackedVector2Array = PackedVector2Array([
            c + Vector2(-24, 0), c + Vector2(-14, -8), c + Vector2(-14, 8)])
        var right: PackedVector2Array = PackedVector2Array([
            c + Vector2(24, 0), c + Vector2(14, -8), c + Vector2(14, 8)])
        draw_colored_polygon(left, Color(0.45, 0.90, 0.95))
        draw_colored_polygon(right, Color(0.45, 0.90, 0.95))
    elif kind == PU_GEM:
        var gem: PackedVector2Array = PackedVector2Array([
            c + Vector2(0, -18), c + Vector2(14, -5), c + Vector2(8, 16),
            c + Vector2(-8, 16), c + Vector2(-14, -5)])
        draw_colored_polygon(gem, Color(0.55, 0.92, 0.98))
        draw_line(c + Vector2(-14, -5), c + Vector2(14, -5),
            Color(1, 1, 1, 0.8), 2.5)
    else:
        _draw_heart(c, 26.0, Color(0.97, 0.40, 0.46))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.22, 0.13, 0.38), Color(0.38, 0.18, 0.36))
    # bazaar arches and hanging lanterns behind the stalls
    for i in range(5):
        var ax: float = 150.0 + float(i) * 245.0
        rr(Rect2(ax - 96, top_pad + 40, 192, 430), Color(0.98, 0.80, 0.52, 0.10), 90)
        rr_outline(Rect2(ax - 96, top_pad + 40, 192, 430),
            Color(0.98, 0.80, 0.52, 0.28), 90, 4)
    for i2 in range(9):
        var lx: float = 90.0 + float(i2) * 137.5
        var sway: float = sin(time * 1.6 + float(i2) * 1.3) * 6.0
        draw_line(Vector2(lx, top_pad + 6), Vector2(lx + sway, top_pad + 34),
            Color(0, 0, 0, 0.55), 3.0)
        var lcols: Array = [Color(0.98, 0.55, 0.36), Color(0.99, 0.80, 0.36),
            Color(0.55, 0.90, 0.85)]
        var lc: Color = lcols[i2 % 3]
        circ(Vector2(lx + sway, top_pad + 52), 17, lc)
        circ(Vector2(lx + sway, top_pad + 52), 27, Color(lc.r, lc.g, lc.b, 0.22))
    # side pillars and floor rug
    rr(Rect2(0, top_pad + 20, 34, H - top_pad - 20), Color(0.42, 0.26, 0.42), 0)
    rr(Rect2(W - 34, top_pad + 20, 34, H - top_pad - 20), Color(0.42, 0.26, 0.42), 0)
    rr(Rect2(0, H - 44, W, 44), Color(0.55, 0.24, 0.34), 0)
    for i3 in range(16):
        var dx: float = 40.0 + float(i3) * 80.0
        var dia: PackedVector2Array = PackedVector2Array([
            Vector2(dx, H - 36), Vector2(dx + 18, H - 22),
            Vector2(dx, H - 8), Vector2(dx - 18, H - 22)])
        draw_colored_polygon(dia, Color(0.99, 0.80, 0.42, 0.65))
    # info row: lives, layout progress, gems / wide timer
    for h in range(maxi(lives, 0)):
        _draw_heart(Vector2(64.0 + float(h) * 46.0, top_pad + 34.0), 27.0,
            Color(0.97, 0.40, 0.46))
    var total_bricks: int = maxi(bricks.size(), 1)
    var cleared: float = 1.0 - float(bricks_left) / float(total_bricks)
    var bar: Rect2 = Rect2(W * 0.5 - 220.0, top_pad + 20.0, 440.0, 24.0)
    rr(bar, Color(0, 0, 0, 0.42), 12)
    if cleared > 0.0:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * cleared, 24.0),
            Color(0.99, 0.78, 0.34), 12)
    rr_outline(bar, Color(1, 1, 1, 0.55), 12, 2)
    txt("LAYOUT %d - %d BRICKS LEFT" % [level_i + 1, bricks_left], W * 0.5,
        top_pad + 38.0, 22, Color(0.24, 0.14, 0.10), 420)
    if wide_t > 0.0:
        txt("WIDE %.0fs" % ceil(wide_t), W - 116.0, top_pad + 42.0, 30,
            Color(0.55, 0.95, 1.0), 200)
    elif gems > 0:
        txt("GEMS %d" % gems, W - 116.0, top_pad + 42.0, 30,
            Color(0.65, 0.95, 1.0), 200)
    for b in bricks:
        var bd: Dictionary = b
        if bool(bd["alive"]):
            _draw_brick(bd)
    for pu in powerups:
        var pd: Dictionary = pu
        _draw_powerup(pd)
    # orb trail and orb
    for tp in trail:
        var td: Dictionary = tp
        var tpos: Vector2 = td["pos"]
        var ta: float = 1.0 - float(td["t"]) / 0.22
        circ(tpos, BALL_R * 0.75 * ta, Color(0.99, 0.82, 0.42, 0.30 * ta))
    if state != "over":
        circ(ball_pos, BALL_R + 9.0, Color(0.99, 0.80, 0.38, 0.28))
        circ(ball_pos, BALL_R, Color(0.99, 0.86, 0.44))
        circ(ball_pos + Vector2(-5, -5), 5.5, Color(1, 1, 1, 0.9))
        star(ball_pos, 8.5, Color(0.92, 0.52, 0.24), time * 3.0)
    # the market counter paddle
    var pw: float = _paddle_w()
    var prect: Rect2 = Rect2(paddle_x - pw * 0.5, PADDLE_Y, pw, PADDLE_H)
    rr(Rect2(prect.position.x, prect.position.y + 6, pw, PADDLE_H),
        Color(0, 0, 0, 0.4), 13)
    rr(prect, Color(0.72, 0.42, 0.22), 13)
    rr(Rect2(prect.position.x, prect.position.y, pw, 11),
        Color(0.96, 0.60, 0.30), 6)
    var stripes: int = int(pw / 34.0)
    for i4 in range(stripes):
        var sx: float = prect.position.x + 14.0 + float(i4) * 34.0
        circ(Vector2(sx, PADDLE_Y + 18.0), 5.5, Color(0.99, 0.84, 0.42))
    circ(Vector2(paddle_x, PADDLE_Y + 13.0), 9, Color(0.55, 0.92, 0.98))
    if state == "serve":
        var bob: float = sin(time * 5.0) * 6.0
        txt("TAP TO LAUNCH", paddle_x, PADDLE_Y - 52.0 + bob, 32,
            Color(1.0, 0.92, 0.62), 360)
    if state == "levelclear":
        rr(Rect2(W * 0.5 - 300, H * 0.38, 600, 118),
            Color(0.16, 0.10, 0.32, 0.96), 20)
        rr_outline(Rect2(W * 0.5 - 300, H * 0.38, 600, 118),
            Color(0.99, 0.80, 0.34), 20, 4)
        txt("LAYOUT CLEARED!", W * 0.5, H * 0.38 + 56, 46,
            Color(0.99, 0.88, 0.50), 560)
        txt("The grand bazaar is next", W * 0.5, H * 0.38 + 96, 28,
            Color.WHITE, 560)
    for p in particles:
        var pd2: Dictionary = p
        var ppos: Vector2 = pd2["pos"]
        var pcol: Color = pd2["col"]
        var a: float = 1.0 - float(pd2["t"]) / 0.95
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(230, H - 42, W - 460, 38)
    rr(pill, Color(0.14, 0.08, 0.28, 0.94), 12)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Gold-outlined stalls take two hits. Catch the charms!"
    txt(line, W * 0.5, H - 16, 23, Color.WHITE, W - 500.0)

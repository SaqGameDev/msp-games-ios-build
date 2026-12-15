extends "res://scripts/game_base.gd"
## Potion Paddle Duel — landscape 1280x720. Pong in an alchemist's lab:
## drag your wizard paddle on the left, out-rally the rival alchemist on
## the right, and steer the orb through floating potion flasks that make
## it blaze fast, drift slow, or curve through the air. First to 7 wins.

const WIN_POINTS: int = 7
const BALL_R: float = 16.0
const PADDLE_W: float = 28.0
const PADDLE_H: float = 138.0
const PLAYER_X: float = 92.0
const FLASK_R: float = 44.0
const KIND_FAST: int = 0
const KIND_SLOW: int = 1
const KIND_CURVE: int = 2
const FLASK_COLS: Array = [Color(0.98, 0.42, 0.30), Color(0.36, 0.72, 0.98),
    Color(0.78, 0.46, 0.98)]
const FLASK_NAMES: Array = ["FAST", "SLOW", "CURVE"]

var state: String = "serve"  # serve | play | over
var serve_t: float = 1.4
var serve_dir: float = 1.0
var player_y: float = 400.0
var player_target: float = 400.0
var rival_y: float = 400.0
var player_score: int = 0
var rival_score: int = 0
var rally: int = 0
var potion_hits: int = 0
var ball_pos: Vector2 = Vector2(640, 400)
var ball_vel: Vector2 = Vector2(520, 120)
var ball_speed: float = 540.0
var ball_col: Color = Color(0.99, 0.86, 0.44)
var curve_t: float = 0.0
var curve_dir: float = 1.0
var effect_t: float = 0.0
var flasks: Array = []       # {pos, base_y, kind, cool, phase}
var particles: Array = []
var trail: Array = []
var bubbles: Array = []      # cauldron bubbles {pos, r, speed}
var msg: String = ""
var msg_t: float = 0.0
var flash_t: float = 0.0
var flash_col: Color = Color.WHITE

func meta() -> Dictionary:
    return {"title": "Potion Paddle Duel",
        "tagline": "Out-brew the rival alchemist, first to 7!",
        "howto": ["Drag up and down to move your wizard paddle.",
            "Bounce the orb past the rival alchemist to score.",
            "Flasks change the orb: FAST, SLOW or CURVE.",
            "First to 7 points wins the duel. Good brewing!"],
        "bg": Color(0.10, 0.16, 0.24), "accent": Color(0.55, 0.95, 0.62),
        "accent2": Color(0.85, 0.55, 0.98)}

func start_game() -> void:
    state = "serve"
    serve_t = 1.5
    serve_dir = 1.0
    player_y = H * 0.56
    player_target = player_y
    rival_y = H * 0.56
    player_score = 0
    rival_score = 0
    rally = 0
    potion_hits = 0
    ball_speed = 540.0
    ball_col = Color(0.99, 0.86, 0.44)
    curve_t = 0.0
    effect_t = 0.0
    particles = []
    trail = []
    flash_t = 0.0
    _place_flasks()
    _reset_ball()
    bubbles = []
    for i in range(26):
        bubbles.append({"pos": Vector2(W * 0.5 + rng.randf_range(-78.0, 78.0),
            H - rng.randf_range(56.0, 150.0)), "r": rng.randf_range(3.0, 9.0),
            "speed": rng.randf_range(18.0, 46.0)})
    msg = "The duel begins! Drag to guard your side of the lab."
    msg_t = 3.0
    _update_hud()

func _place_flasks() -> void:
    flasks = []
    var spots: Array = [Vector2(W * 0.50, 238.0), Vector2(W * 0.38, 452.0),
        Vector2(W * 0.62, 452.0)]
    var kinds: Array = [KIND_FAST, KIND_SLOW, KIND_CURVE]
    for i in range(3):
        var p: Vector2 = spots[i]
        flasks.append({"pos": p, "base_y": p.y, "kind": int(kinds[i]),
            "cool": 0.0, "phase": float(i) * 2.1})

func _reset_ball() -> void:
    ball_pos = Vector2(W * 0.5, H * 0.56)
    ball_vel = Vector2.ZERO
    trail = []
    curve_t = 0.0
    effect_t = 0.0
    ball_col = Color(0.99, 0.86, 0.44)
    ball_speed = 540.0 + float(player_score + rival_score) * 14.0

func _launch_serve() -> void:
    state = "play"
    rally = 0
    var ang: float = rng.randf_range(-0.42, 0.42)
    ball_vel = Vector2(cos(ang) * serve_dir, sin(ang)) * ball_speed
    _sfx("jump", 1.0)

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("YOU %d  -  %d RIVAL    FIRST TO %d" % [player_score,
        rival_score, WIN_POINTS])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p,
            "vel": Vector2(rng.randf_range(-260.0, 260.0),
                rng.randf_range(-280.0, 60.0)),
            "t": 0.0, "col": col})

func _base_speed() -> float:
    return minf(540.0 + float(player_score + rival_score) * 16.0
        + float(rally) * 7.0, 760.0)

func _apply_flask(f: Dictionary) -> void:
    var kind: int = int(f["kind"])
    var col: Color = FLASK_COLS[kind]
    f["cool"] = 3.0
    potion_hits += 1
    _add(25)
    ball_col = col
    effect_t = 2.6
    flash_t = 0.22
    flash_col = col
    _burst(ball_pos, col, 22)
    var dir: Vector2 = ball_vel.normalized()
    if kind == KIND_FAST:
        ball_speed = 920.0
        curve_t = 0.0
        msg = "FAST potion! The orb blazes across the lab! +25"
        _sfx("power", 1.25)
    elif kind == KIND_SLOW:
        ball_speed = 340.0
        curve_t = 0.0
        msg = "SLOW potion... the orb drifts like honey. +25"
        _sfx("power", 0.7)
    else:
        ball_speed = maxf(ball_speed, 600.0)
        curve_t = 2.6
        curve_dir = 1.0 if ball_vel.y >= 0.0 else -1.0
        if absf(ball_vel.y) < 60.0:
            curve_dir = 1.0 if ball_pos.y < H * 0.5 else -1.0
        msg = "CURVE potion! The orb bends through the air! +25"
        _sfx("power", 1.05)
    ball_vel = dir * ball_speed
    msg_t = 2.0

func _point(player_won: bool) -> void:
    if player_won:
        player_score += 1
        _add(100)
        _sfx("coin", 1.1)
        _burst(Vector2(W - 60.0, ball_pos.y), Color(0.55, 0.95, 0.62), 30)
        msg = "Point to you! The rival's brew boils over."
        serve_dir = -1.0
    else:
        rival_score += 1
        _sfx("hurt", 0.9)
        _burst(Vector2(60.0, ball_pos.y), Color(0.98, 0.45, 0.40), 30)
        msg = "Rival scores! Guard the left shelves!"
        serve_dir = 1.0
    msg_t = 2.2
    _update_hud()
    if player_score >= WIN_POINTS:
        state = "over"
        _add(400)
        if ctx != null:
            ctx.end_game(true, "MASTER ALCHEMIST - DUEL WON %d-%d!" % [
                player_score, rival_score])
        return
    if rival_score >= WIN_POINTS:
        state = "over"
        if ctx != null:
            ctx.end_game(false, "RIVAL WINS %d-%d - BREW AGAIN!" % [
                rival_score, player_score])
        return
    state = "serve"
    serve_t = 1.25
    _reset_ball()

func _paddle_bounce(is_player: bool) -> void:
    var py: float = player_y if is_player else rival_y
    var offset: float = clampf((ball_pos.y - py) / (PADDLE_H * 0.5), -1.0, 1.0)
    var ang: float = offset * 1.02
    rally += 1
    ball_speed = clampf(ball_speed + 9.0, 340.0, 950.0)
    var dir_x: float = 1.0 if is_player else -1.0
    ball_vel = Vector2(cos(ang) * dir_x, sin(ang)) * ball_speed
    if is_player:
        ball_pos.x = PLAYER_X + PADDLE_W * 0.5 + BALL_R + 1.0
        _add(5)
    else:
        ball_pos.x = W - PLAYER_X - PADDLE_W * 0.5 - BALL_R - 1.0
    _sfx("hit", 1.0 + float(rally % 6) * 0.05)
    _burst(ball_pos, ball_col, 6)

func step_ball(delta: float) -> void:
    if state != "play":
        return
    var steps: int = clampi(int(ceil(ball_vel.length() * delta / 8.0)), 1, 20)
    var dt: float = delta / float(steps)
    var top_y: float = top_pad + 30.0
    var bot_y: float = H - 58.0
    for s in range(steps):
        if state != "play":
            return
        if curve_t > 0.0:
            # Bend velocity sideways, keeping the speed exact.
            var perp: Vector2 = Vector2(-ball_vel.y, ball_vel.x).normalized()
            ball_vel += perp * curve_dir * 620.0 * dt
            ball_vel = ball_vel.normalized() * ball_speed
        ball_pos += ball_vel * dt
        if ball_pos.y < top_y + BALL_R:
            ball_pos.y = top_y + BALL_R
            ball_vel.y = absf(ball_vel.y)
            _sfx("tap", 0.85)
        elif ball_pos.y > bot_y - BALL_R:
            ball_pos.y = bot_y - BALL_R
            ball_vel.y = -absf(ball_vel.y)
            _sfx("tap", 0.85)
        # player paddle (left)
        if ball_vel.x < 0.0 and ball_pos.x - BALL_R <= PLAYER_X + PADDLE_W * 0.5 \
                and ball_pos.x > PLAYER_X - 30.0 \
                and absf(ball_pos.y - player_y) <= PADDLE_H * 0.5 + BALL_R * 0.7:
            _paddle_bounce(true)
            continue
        # rival paddle (right)
        var rival_x: float = W - PLAYER_X
        if ball_vel.x > 0.0 and ball_pos.x + BALL_R >= rival_x - PADDLE_W * 0.5 \
                and ball_pos.x < rival_x + 30.0 \
                and absf(ball_pos.y - rival_y) <= PADDLE_H * 0.5 + BALL_R * 0.7:
            _paddle_bounce(false)
            continue
        # potion flasks
        for f in flasks:
            var fd: Dictionary = f
            if float(fd["cool"]) > 0.0:
                continue
            var fp: Vector2 = fd["pos"]
            if ball_pos.distance_to(fp) <= FLASK_R + BALL_R * 0.5:
                _apply_flask(fd)
                break
        if ball_pos.x < 26.0:
            _point(false)
            return
        if ball_pos.x > W - 26.0:
            _point(true)
            return

func _step_ai(delta: float) -> void:
    var target: float = H * 0.56
    if state == "play" and ball_vel.x > 0.0:
        # Predict where the orb crosses the rival's plane, with an error
        # that shrinks as the match heats up (but never vanishes).
        var rival_x: float = W - PLAYER_X
        var t_hit: float = maxf((rival_x - ball_pos.x) / maxf(ball_vel.x, 1.0), 0.0)
        var predicted: float = ball_pos.y + ball_vel.y * t_hit
        var span: float = H - 58.0 - (top_pad + 30.0)
        var rel: float = predicted - (top_pad + 30.0)
        var folded: float = rel - floor(rel / (span * 2.0)) * span * 2.0
        if folded > span:
            folded = span * 2.0 - folded
        var err: float = maxf(64.0 - float(player_score + rival_score) * 4.0, 26.0)
        target = top_pad + 30.0 + folded + sin(time * 1.7) * err * 0.55
    var ai_speed: float = 400.0 + float(player_score + rival_score) * 22.0 \
        + float(rally) * 6.0
    ai_speed = minf(ai_speed, 640.0)
    var diff: float = target - rival_y
    rival_y += clampf(diff, -ai_speed * delta, ai_speed * delta)
    rival_y = clampf(rival_y, top_pad + 96.0, H - 128.0)

func process_game(delta: float) -> void:
    time += delta
    delta = minf(delta, 0.05)
    if msg_t > 0.0:
        msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
    if curve_t > 0.0:
        curve_t -= delta
    if effect_t > 0.0:
        effect_t -= delta
        if effect_t <= 0.0:
            ball_col = Color(0.99, 0.86, 0.44)
    # Potion speed eases back toward the rally's base speed.
    ball_speed = lerpf(ball_speed, _base_speed(), minf(delta * 0.55, 1.0))
    if state == "play" and ball_vel.length() > 1.0:
        ball_vel = ball_vel.normalized() * ball_speed
    # Player paddle glides fast toward the finger.
    var diff: float = player_target - player_y
    player_y += clampf(diff, -2400.0 * delta, 2400.0 * delta)
    player_y = clampf(player_y, top_pad + 96.0, H - 128.0)
    _step_ai(delta)
    for f in flasks:
        var fd: Dictionary = f
        if float(fd["cool"]) > 0.0:
            fd["cool"] = float(fd["cool"]) - delta
        var fp: Vector2 = fd["pos"]
        fp.y = float(fd["base_y"]) + sin(time * 1.8 + float(fd["phase"])) * 13.0
        fd["pos"] = fp
    if state == "serve":
        serve_t -= delta
        ball_pos = Vector2(W * 0.5, H * 0.56 + sin(time * 4.0) * 8.0)
        if serve_t <= 0.0:
            _launch_serve()
    elif state == "play":
        step_ball(delta)
        trail.append({"pos": ball_pos, "t": 0.0})
        if trail.size() > 16:
            trail.remove_at(0)
    var kept_t: Array = []
    for tp in trail:
        var td: Dictionary = tp
        td["t"] = float(td["t"]) + delta
        if float(td["t"]) < 0.24:
            kept_t.append(td)
    trail = kept_t
    for b in bubbles:
        var bd: Dictionary = b
        var bp: Vector2 = bd["pos"]
        bp.y -= float(bd["speed"]) * delta
        bp.x += sin(time * 3.0 + bp.y * 0.05) * 14.0 * delta
        if bp.y < H - 158.0:
            bp = Vector2(W * 0.5 + rng.randf_range(-78.0, 78.0), H - 58.0)
        bd["pos"] = bp
    var kept: Array = []
    for p in particles:
        var pd: Dictionary = p
        pd["t"] = float(pd["t"]) + delta
        var vel: Vector2 = pd["vel"]
        vel.y += 540.0 * delta
        pd["vel"] = vel
        var pos: Vector2 = pd["pos"]
        pd["pos"] = pos + vel * delta
        if float(pd["t"]) < 0.9:
            kept.append(pd)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event) or event is InputEventScreenDrag:
        var p: Vector2 = press_pos(event)
        player_target = clampf(p.y, top_pad + 96.0, H - 128.0)

func smoke_exercise() -> Dictionary:
    # 1) Fire the orb through the FAST flask: speed must jump.
    var flask: Dictionary = flasks[0]
    flask["cool"] = 0.0
    var fp: Vector2 = flask["pos"]
    state = "play"
    player_score = 0
    rival_score = 0
    ball_speed = 560.0
    ball_pos = fp + Vector2(-70.0, 0.0)
    ball_vel = Vector2(ball_speed, 0.0)
    var hits_before: int = potion_hits
    for i in range(14):
        step_ball(1.0 / 60.0)
        if potion_hits > hits_before:
            break
    var potion_ok: bool = potion_hits == hits_before + 1 and ball_speed > 800.0
    # 2) Send the orb past the rival: the player must score a point.
    rival_y = top_pad + 110.0
    ball_pos = Vector2(W - 90.0, H - 170.0)
    ball_speed = 700.0
    ball_vel = Vector2(ball_speed, 0.0)
    for i2 in range(20):
        step_ball(1.0 / 60.0)
        if player_score > 0:
            break
    var point_ok: bool = player_score == 1 and state == "serve"
    serve_t = 1.8
    return {"ok": potion_ok and point_ok, "potion_hits": potion_hits,
        "player_score": player_score, "rival_score": rival_score}

func _draw_flask(f: Dictionary) -> void:
    var pos: Vector2 = f["pos"]
    var kind: int = int(f["kind"])
    var col: Color = FLASK_COLS[kind]
    var cool: float = float(f["cool"])
    var alpha: float = 0.35 if cool > 0.0 else 1.0
    var pulse: float = 1.0 + sin(time * 3.2 + float(f["phase"])) * 0.05
    circ(pos, FLASK_R * pulse + 12.0, Color(col.r, col.g, col.b, 0.18 * alpha))
    # glass body and neck
    circ(pos + Vector2(0, 10), 34.0 * pulse, Color(0.85, 0.95, 1.0, 0.30 * alpha))
    rr(Rect2(pos.x - 11, pos.y - 46, 22, 34), Color(0.85, 0.95, 1.0, 0.38 * alpha), 7)
    rr(Rect2(pos.x - 13, pos.y - 56, 26, 13), Color(0.72, 0.50, 0.30, alpha), 5)
    # bubbling liquid
    var liq_col: Color = Color(col.r, col.g, col.b, 0.92 * alpha)
    circ(pos + Vector2(0, 16), 28.0 * pulse, liq_col)
    rr(Rect2(pos.x - 28, pos.y + 2, 56, 16), liq_col, 8)
    for i in range(4):
        var bx: float = pos.x + sin(time * 2.6 + float(i) * 1.9
            + float(f["phase"])) * 16.0
        var by: float = pos.y + 26.0 - fmod(time * 26.0 + float(i) * 13.0, 30.0)
        circ(Vector2(bx, by), 3.6, Color(1, 1, 1, 0.75 * alpha))
    ring(pos + Vector2(0, 10), 34.0 * pulse, Color(1, 1, 1, 0.65 * alpha), 3.0)
    circ(pos + Vector2(-13, -2), 7.0, Color(1, 1, 1, 0.55 * alpha))
    var label: String = FLASK_NAMES[kind]
    txt(label, pos.x, pos.y + 66.0, 21,
        Color(col.r, col.g, col.b, alpha), 130)

func _draw_wizard(cx: float, cy: float, robe: Color, hat: Color,
        facing: float) -> void:
    # paddle staff
    var prect: Rect2 = Rect2(cx - PADDLE_W * 0.5, cy - PADDLE_H * 0.5,
        PADDLE_W, PADDLE_H)
    rr(Rect2(prect.position.x, prect.position.y + 5, PADDLE_W, PADDLE_H),
        Color(0, 0, 0, 0.4), 14)
    rr(prect, robe, 14)
    rr(Rect2(prect.position.x + 4, prect.position.y + 6, 8, PADDLE_H - 12),
        robe.lightened(0.35), 5)
    circ(Vector2(cx, cy - PADDLE_H * 0.5 - 4.0), 13.0, Color(0.99, 0.86, 0.44))
    star(Vector2(cx, cy - PADDLE_H * 0.5 - 4.0), 9.0,
        Color(0.92, 0.52, 0.24), time * 2.0)
    # wizard body tucked behind the staff
    var bx: float = cx - facing * 44.0
    var robe_pts: PackedVector2Array = PackedVector2Array([
        Vector2(bx - 30, cy + 78), Vector2(bx + 30, cy + 78),
        Vector2(bx + 16, cy - 6), Vector2(bx - 16, cy - 6)])
    draw_colored_polygon(robe_pts, robe.darkened(0.18))
    circ(Vector2(bx, cy - 26), 21.0, Color(0.98, 0.80, 0.62))
    var beard: PackedVector2Array = PackedVector2Array([
        Vector2(bx - 15, cy - 18), Vector2(bx + 15, cy - 18),
        Vector2(bx + facing * 4.0, cy + 34)])
    draw_colored_polygon(beard, Color(0.94, 0.94, 0.96))
    circ(Vector2(bx + facing * 8.0, cy - 30), 3.4, Color(0.12, 0.10, 0.14))
    # pointed hat with a floppy tip
    var hat_pts: PackedVector2Array = PackedVector2Array([
        Vector2(bx - 24, cy - 42), Vector2(bx + 24, cy - 42),
        Vector2(bx - facing * 20.0, cy - 104), Vector2(bx + facing * 2.0, cy - 66)])
    draw_colored_polygon(hat_pts, hat)
    rr(Rect2(bx - 32, cy - 50, 64, 12), hat.darkened(0.22), 6)
    star(Vector2(bx - facing * 8.0, cy - 72), 8.0, Color(0.99, 0.88, 0.48))
    # arm reaching to the staff
    draw_line(Vector2(bx + facing * 14.0, cy + 8.0),
        Vector2(cx - facing * 8.0, cy - 12.0), robe.darkened(0.1), 13.0)
    circ(Vector2(cx - facing * 8.0, cy - 12.0), 8.0, Color(0.98, 0.80, 0.62))

func _draw_shelf(y: float, seed_off: int) -> void:
    rr(Rect2(150, y, W - 300, 12), Color(0.42, 0.28, 0.18), 5)
    for i in range(14):
        var bx: float = 196.0 + float(i) * 66.0
        var h: float = 30.0 + float((i * 37 + seed_off * 17) % 26)
        var cols: Array = [Color(0.45, 0.85, 0.55, 0.8), Color(0.98, 0.62, 0.36, 0.8),
            Color(0.55, 0.75, 0.98, 0.8), Color(0.85, 0.55, 0.95, 0.8)]
        var col: Color = cols[(i + seed_off) % 4]
        rr(Rect2(bx - 13, y - h, 26, h), col, 7)
        rr(Rect2(bx - 6, y - h - 12, 12, 13), col, 4)
        circ(Vector2(bx - 5, y - h + 12), 4.0, Color(1, 1, 1, 0.5))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.09, 0.15, 0.26), Color(0.16, 0.10, 0.30))
    # stone wall panels
    for i in range(8):
        var wx: float = float(i) * 160.0
        rr_outline(Rect2(wx + 6, top_pad + 24, 148, H - top_pad - 90),
            Color(1, 1, 1, 0.05), 10, 3)
    # arched window with moonlight, centre back
    rr(Rect2(W * 0.5 - 92, top_pad + 36, 184, 250),
        Color(0.62, 0.80, 0.98, 0.20), 88)
    rr_outline(Rect2(W * 0.5 - 92, top_pad + 36, 184, 250),
        Color(0.85, 0.80, 0.60, 0.5), 88, 5)
    draw_line(Vector2(W * 0.5, top_pad + 40), Vector2(W * 0.5, top_pad + 282),
        Color(0.85, 0.80, 0.60, 0.45), 5.0)
    circ(Vector2(W * 0.5 + 42, top_pad + 104), 26.0, Color(0.97, 0.95, 0.84, 0.9))
    circ(Vector2(W * 0.5 + 32, top_pad + 96), 22.0, Color(0.14, 0.20, 0.34, 0.55))
    for i2 in range(10):
        var sx: float = W * 0.5 - 70.0 + float((i2 * 53) % 140)
        var sy: float = top_pad + 60.0 + float((i2 * 71) % 190)
        var tw: float = 0.5 + 0.5 * sin(time * 2.4 + float(i2) * 1.7)
        circ(Vector2(sx, sy), 2.6, Color(1, 1, 1, 0.35 + 0.55 * tw))
    _draw_shelf(top_pad + 74.0, 1)
    # centre line and circle
    var dash_y: float = top_pad + 44.0
    while dash_y < H - 80.0:
        rr(Rect2(W * 0.5 - 4, dash_y, 8, 30), Color(1, 1, 1, 0.20), 4)
        dash_y += 52.0
    ring(Vector2(W * 0.5, H * 0.56), 86.0, Color(1, 1, 1, 0.16), 4.0)
    # floor boards
    rr(Rect2(0, H - 52, W, 52), Color(0.30, 0.20, 0.16), 0)
    for i3 in range(12):
        draw_line(Vector2(float(i3) * 116.0, H - 52),
            Vector2(float(i3) * 116.0 - 26.0, H), Color(0, 0, 0, 0.3), 4.0)
    # cauldron with rising bubbles, bottom centre
    var cauld: Vector2 = Vector2(W * 0.5, H - 66.0)
    circ(cauld + Vector2(0, 6), 62.0, Color(0.16, 0.16, 0.22))
    rr(Rect2(cauld.x - 66, cauld.y - 34, 132, 26), Color(0.22, 0.22, 0.30), 12)
    rr(Rect2(cauld.x - 56, cauld.y - 30, 112, 16), Color(0.42, 0.92, 0.52), 8)
    for b in bubbles:
        var bd: Dictionary = b
        var bp: Vector2 = bd["pos"]
        ring(bp, float(bd["r"]), Color(0.65, 0.98, 0.70, 0.55), 2.5)
    # big score numerals
    txt(str(player_score), W * 0.30, top_pad + 118.0, 84,
        Color(0.55, 0.95, 0.62, 0.85), 200)
    txt(str(rival_score), W * 0.70, top_pad + 118.0, 84,
        Color(0.90, 0.58, 0.98, 0.85), 200)
    txt("YOU", W * 0.30, top_pad + 148.0, 24, Color(1, 1, 1, 0.7), 200)
    txt("RIVAL", W * 0.70, top_pad + 148.0, 24, Color(1, 1, 1, 0.7), 200)
    if rally >= 4 and state == "play":
        txt("RALLY x%d" % rally, W * 0.5, top_pad + 64.0, 28,
            Color(0.99, 0.86, 0.44), 300)
    for f in flasks:
        var fd: Dictionary = f
        _draw_flask(fd)
    # orb trail and orb
    for tp in trail:
        var td: Dictionary = tp
        var tpos: Vector2 = td["pos"]
        var ta: float = 1.0 - float(td["t"]) / 0.24
        circ(tpos, BALL_R * 0.8 * ta,
            Color(ball_col.r, ball_col.g, ball_col.b, 0.32 * ta))
    if state != "over":
        circ(ball_pos, BALL_R + 11.0,
            Color(ball_col.r, ball_col.g, ball_col.b, 0.28))
        circ(ball_pos, BALL_R, ball_col)
        circ(ball_pos + Vector2(-5, -5), 5.5, Color(1, 1, 1, 0.9))
        star(ball_pos, 8.5, Color(1, 1, 1, 0.85), time * 4.0)
    _draw_wizard(PLAYER_X, player_y, Color(0.24, 0.68, 0.42),
        Color(0.16, 0.46, 0.34), 1.0)
    _draw_wizard(W - PLAYER_X, rival_y, Color(0.62, 0.32, 0.80),
        Color(0.42, 0.20, 0.62), -1.0)
    if state == "serve":
        var n: int = clampi(int(ceil(serve_t)), 1, 3)
        circ(Vector2(W * 0.5, H * 0.56), 54.0, Color(0, 0, 0, 0.45))
        ring(Vector2(W * 0.5, H * 0.56), 54.0, Color(0.99, 0.86, 0.44), 5.0)
        txt(str(n), W * 0.5, H * 0.56 + 26.0, 72, Color.WHITE, 160)
        txt("GET READY", W * 0.5, H * 0.56 + 96.0, 28,
            Color(0.99, 0.92, 0.62), 360)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    if flash_t > 0.0:
        draw_rect(Rect2(0, 0, W, H),
            Color(flash_col.r, flash_col.g, flash_col.b, flash_t * 0.55))
    var pill: Rect2 = Rect2(300, H - 44, W - 600, 38)
    rr(pill, Color(0.08, 0.10, 0.22, 0.94), 12)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Steer the orb through flasks for FAST, SLOW and CURVE!"
    txt(line, W * 0.5, H - 18, 23, Color.WHITE, W - 640.0)

extends "res://scripts/game_base.gd"
## Polarity Puzzle Workshop — portrait 720x1280. A steel ball rests on
## the workbench between four big horseshoe magnets. TAP a magnet to
## flip it between ATTRACT (red, pulls) and REPEL (blue, pushes).
## Steer the ball through the glowing rings in order and into the
## goal cup in all three rounds. Spikes and the clock cost hearts.

const ROUNDS: int = 3
const START_HEARTS: int = 3
const BALL_R: float = 26.0
const ARENA: Rect2 = Rect2(36, 196, 648, 924)
const MAGNET_R: float = 56.0
const MAX_SPEED: float = 920.0
const ROUND_TIMES: Array = [100.0, 90.0, 85.0]

var round_i: int = 0
var hearts: int = START_HEARTS
var phase: String = "play"  # play | clear | over
var state_t: float = 0.0
var time_left: float = 100.0
var ball_pos: Vector2 = Vector2(360, 658)
var ball_vel: Vector2 = Vector2.ZERO
var ball_start: Vector2 = Vector2(360, 658)
var magnets: Array = []     # {pos, attract, label}
var rings: Array = []       # {pos, done}
var ring_next: int = 0
var goal_pos: Vector2 = Vector2(360, 1006)
var pegs: Array = []        # Vector2 brass pegs
var hazards: Array = []     # Vector2 spike pads
var invuln_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var trail: Array = []

func meta() -> Dictionary:
    return {"title": "Polarity Puzzle Workshop",
        "tagline": "Flip the magnets, steer the steel ball!",
        "howto": ["TAP a magnet to flip it: red ATTRACTS, blue REPELS.",
            "Every magnet pulls or pushes the steel ball.",
            "Guide the ball through the rings in number order.",
            "Then into the goal cup. Clear 3 rounds, avoid spikes!"],
        "bg": Color(0.16, 0.12, 0.10), "accent": Color(0.97, 0.42, 0.40),
        "accent2": Color(0.42, 0.72, 0.98)}

func start_game() -> void:
    hearts = START_HEARTS
    particles = []
    trail = []
    msg = "Round 1: tap magnets - red pulls, blue pushes!"
    msg_t = 3.8
    _build_round(0)
    _update_hud()

func _build_round(i: int) -> void:
    round_i = i
    phase = "play"
    state_t = 0.0
    time_left = float(ROUND_TIMES[i])
    invuln_t = 0.0
    magnets = [
        {"pos": Vector2(360, 262), "attract": true, "label": "N"},
        {"pos": Vector2(360, 1054), "attract": true, "label": "S"},
        {"pos": Vector2(104, 658), "attract": false, "label": "N"},
        {"pos": Vector2(616, 658), "attract": false, "label": "S"}]
    rings = []
    pegs = []
    hazards = []
    if i == 0:
        ball_start = Vector2(360, 658)
        rings.append({"pos": Vector2(360, 452), "done": false})
        rings.append({"pos": Vector2(196, 742), "done": false})
        rings.append({"pos": Vector2(524, 742), "done": false})
        goal_pos = Vector2(360, 1006)
        pegs = [Vector2(360, 848), Vector2(196, 520), Vector2(524, 520)]
        hazards = [Vector2(128, 1006), Vector2(592, 1006)]
    elif i == 1:
        ball_start = Vector2(360, 658)
        rings.append({"pos": Vector2(168, 392), "done": false})
        rings.append({"pos": Vector2(552, 566), "done": false})
        rings.append({"pos": Vector2(206, 930), "done": false})
        goal_pos = Vector2(560, 1006)
        pegs = [Vector2(360, 470), Vector2(196, 658), Vector2(524, 742),
            Vector2(360, 880)]
        hazards = [Vector2(360, 742), Vector2(552, 356), Vector2(140, 1080)]
    else:
        ball_start = Vector2(360, 658)
        rings.append({"pos": Vector2(552, 372), "done": false})
        rings.append({"pos": Vector2(168, 632), "done": false})
        rings.append({"pos": Vector2(552, 884), "done": false})
        goal_pos = Vector2(182, 1046)
        pegs = [Vector2(360, 500), Vector2(196, 452), Vector2(524, 632),
            Vector2(196, 830), Vector2(360, 980)]
        hazards = [Vector2(470, 724), Vector2(168, 884), Vector2(560, 1080),
            Vector2(360, 330)]
        var m2: Dictionary = magnets[2]
        m2["attract"] = true
        var m3: Dictionary = magnets[3]
        m3["attract"] = true
        var m0: Dictionary = magnets[0]
        m0["attract"] = false
        var m1: Dictionary = magnets[1]
        m1["attract"] = false
    ring_next = 0
    ball_pos = ball_start
    ball_vel = Vector2.ZERO
    trail = []

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("ROUND %d/%d   RING %d/%d   HEARTS %d" % [round_i + 1,
        ROUNDS, mini(ring_next + 1, rings.size()), rings.size(), hearts])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p,
            "vel": Vector2(rng.randf_range(-260, 260), rng.randf_range(-300, 80)),
            "t": 0.0, "col": col})

func magnet_force_at(p: Vector2) -> Vector2:
    var force: Vector2 = Vector2.ZERO
    for m in magnets:
        var md: Dictionary = m
        var mpos: Vector2 = md["pos"]
        var to_magnet: Vector2 = mpos - p
        var dist: float = maxf(to_magnet.length(), 1.0)
        var dir: Vector2 = to_magnet / dist
        var strength: float = minf(270000.0 / (dist + 90.0), 1650.0)
        if bool(md["attract"]):
            force += dir * strength
        else:
            force -= dir * strength
    return force

func flip_magnet(idx: int) -> void:
    if idx < 0 or idx >= magnets.size() or phase != "play":
        return
    var md: Dictionary = magnets[idx]
    md["attract"] = not bool(md["attract"])
    var mpos: Vector2 = md["pos"]
    var now_attract: bool = bool(md["attract"])
    _sfx("power", 1.15 if now_attract else 0.85)
    _burst(mpos, Color(0.97, 0.45, 0.42) if now_attract
        else Color(0.45, 0.72, 0.98), 16)
    msg = "Magnet %s now %s!" % [str(md["label"]),
        "ATTRACTS (pulls)" if now_attract else "REPELS (pushes)"]
    msg_t = 1.5

func step_ball(delta: float) -> void:
    var speed: float = ball_vel.length()
    var steps: int = clampi(int(ceil(maxf(speed, 320.0) * delta / 7.0)),
        1, 16)
    var dt: float = delta / float(steps)
    for s in range(steps):
        ball_vel += magnet_force_at(ball_pos) * dt
        ball_vel *= maxf(1.0 - 0.55 * dt, 0.0)
        if ball_vel.length() > MAX_SPEED:
            ball_vel = ball_vel.normalized() * MAX_SPEED
        ball_pos += ball_vel * dt
        # Arena walls bounce.
        if ball_pos.x < ARENA.position.x + BALL_R:
            ball_pos.x = ARENA.position.x + BALL_R
            ball_vel.x = absf(ball_vel.x) * 0.72
            _sfx("tap", 0.8)
        elif ball_pos.x > ARENA.position.x + ARENA.size.x - BALL_R:
            ball_pos.x = ARENA.position.x + ARENA.size.x - BALL_R
            ball_vel.x = -absf(ball_vel.x) * 0.72
            _sfx("tap", 0.8)
        if ball_pos.y < ARENA.position.y + BALL_R:
            ball_pos.y = ARENA.position.y + BALL_R
            ball_vel.y = absf(ball_vel.y) * 0.72
            _sfx("tap", 0.85)
        elif ball_pos.y > ARENA.position.y + ARENA.size.y - BALL_R:
            ball_pos.y = ARENA.position.y + ARENA.size.y - BALL_R
            ball_vel.y = -absf(ball_vel.y) * 0.72
            _sfx("tap", 0.85)
        # Magnets are solid: the ball rests against a pulling magnet
        # until its polarity flips and launches it away.
        for m in magnets:
            var md: Dictionary = m
            var mpos: Vector2 = md["pos"]
            var offset: Vector2 = ball_pos - mpos
            var dist: float = offset.length()
            var min_dist: float = MAGNET_R + BALL_R - 8.0
            if dist > 0.5 and dist < min_dist:
                var n: Vector2 = offset / dist
                ball_pos = mpos + n * min_dist
                var into: float = ball_vel.dot(n)
                if into < 0.0:
                    ball_vel -= n * into * 1.55
        # Brass pegs bounce the ball.
        for pg in pegs:
            var peg: Vector2 = pg
            var poffset: Vector2 = ball_pos - peg
            var pdist: float = poffset.length()
            var pmin: float = 24.0 + BALL_R
            if pdist > 0.5 and pdist < pmin:
                var pn: Vector2 = poffset / pdist
                ball_pos = peg + pn * pmin
                var pinto: float = ball_vel.dot(pn)
                if pinto < 0.0:
                    ball_vel -= pn * pinto * 1.8
                    _sfx("hit", 1.1)
                    _burst(ball_pos, Color(0.99, 0.84, 0.45), 6)

func _hurt(reason: String) -> void:
    if invuln_t > 0.0 or phase != "play":
        return
    hearts -= 1
    _sfx("hurt", 0.85)
    _burst(ball_pos, Color(0.97, 0.45, 0.40), 24)
    if hearts <= 0:
        phase = "over"
        msg = reason
        msg_t = 3.0
        _update_hud()
        if ctx != null:
            ctx.end_game(false, "WORKSHOP CLOSED - ROUND %d" % (round_i + 1))
        return
    msg = "%s %d %s left. Ball reset, rings kept." % [reason, hearts,
        "heart" if hearts == 1 else "hearts"]
    msg_t = 2.8
    invuln_t = 1.8
    ball_pos = ball_start
    ball_vel = Vector2.ZERO
    if time_left < 25.0:
        time_left = 25.0
    _update_hud()

func _round_done() -> void:
    _add(500 + round_i * 200 + int(time_left) * 2)
    _burst(goal_pos, Color(0.99, 0.85, 0.40), 46)
    if round_i + 1 >= ROUNDS:
        phase = "over"
        _add(hearts * 150)
        _update_hud()
        if ctx != null:
            ctx.end_game(true, "POLARITY MASTER - ALL ROUNDS CLEAR!")
        return
    phase = "clear"
    state_t = 1.9
    _sfx("win", 1.05)
    msg = "Round cleared! The next bench is trickier..."
    msg_t = 2.8
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    delta = minf(delta, 0.033)
    if msg_t > 0.0:
        msg_t -= delta
    if invuln_t > 0.0:
        invuln_t -= delta
    if phase == "clear":
        state_t -= delta
        if state_t <= 0.0:
            _build_round(round_i + 1)
            msg = "Round %d: rings in order, then the cup!" % (round_i + 1)
            msg_t = 3.2
            _update_hud()
    elif phase == "play":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            _hurt("Out of time!")
            if phase == "play":
                time_left = 30.0
        else:
            step_ball(delta)
            trail.append({"pos": ball_pos, "t": 0.0})
            if trail.size() > 16:
                trail.remove_at(0)
            # Rings must be threaded in order.
            if ring_next < rings.size():
                var rd: Dictionary = rings[ring_next]
                var rpos: Vector2 = rd["pos"]
                if ball_pos.distance_to(rpos) < 46.0:
                    rd["done"] = true
                    ring_next += 1
                    _add(150)
                    _sfx("coin", 1.05 + float(ring_next) * 0.08)
                    _burst(rpos, Color(0.55, 0.98, 0.70), 22)
                    if ring_next >= rings.size():
                        msg = "All rings threaded! Into the goal cup!"
                    else:
                        msg = "Ring %d done! Next: ring %d." % [ring_next,
                            ring_next + 1]
                    msg_t = 2.2
                    _update_hud()
            # Spike hazards
            for hz in hazards:
                var hazard: Vector2 = hz
                if ball_pos.distance_to(hazard) < 44.0:
                    _hurt("Ball on the spikes!")
                    break
            # Goal cup only counts once every ring is done.
            if phase == "play" and ring_next >= rings.size() \
                    and ball_pos.distance_to(goal_pos) < 44.0:
                _round_done()
    var kept_t: Array = []
    for tp in trail:
        var td: Dictionary = tp
        td["t"] = float(td["t"]) + delta
        if float(td["t"]) < 0.30:
            kept_t.append(td)
    trail = kept_t
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 560.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.9:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        var p: Vector2 = press_pos(event)
        var best_idx: int = -1
        var best_dist: float = 104.0
        for i in range(magnets.size()):
            var md: Dictionary = magnets[i]
            var mpos: Vector2 = md["pos"]
            var d: float = p.distance_to(mpos)
            if d < best_dist:
                best_dist = d
                best_idx = i
        if best_idx >= 0:
            flip_magnet(best_idx)

func smoke_exercise() -> Dictionary:
    # Deterministic: centre the ball, set top attract / bottom repel /
    # sides repel (side pushes cancel), step real physics and confirm
    # the ball accelerates upward toward the attracting magnet.
    _build_round(0)
    var top_m: Dictionary = magnets[0]
    top_m["attract"] = true
    var bot_m: Dictionary = magnets[1]
    bot_m["attract"] = false
    var left_m: Dictionary = magnets[2]
    left_m["attract"] = false
    var right_m: Dictionary = magnets[3]
    right_m["attract"] = false
    ball_pos = Vector2(360, 658)
    ball_vel = Vector2.ZERO
    var start_y: float = ball_pos.y
    var force: Vector2 = magnet_force_at(ball_pos)
    for i in range(36):
        step_ball(1.0 / 60.0)
    var moved_up: bool = ball_pos.y < start_y - 24.0
    var ok: bool = force.y < -200.0 and moved_up and ball_vel.y < 0.0
    var end_y: float = ball_pos.y
    # Restore the balanced starting setup for the following second.
    _build_round(0)
    return {"ok": ok, "force_y": force.y, "moved_up": moved_up,
        "end_y": end_y}

func _draw_heart(c: Vector2, s: float, col: Color) -> void:
    circ(c + Vector2(-s * 0.34, -s * 0.18), s * 0.38, col)
    circ(c + Vector2(s * 0.34, -s * 0.18), s * 0.38, col)
    var pts: PackedVector2Array = PackedVector2Array([
        c + Vector2(-s * 0.68, -s * 0.05), c + Vector2(s * 0.68, -s * 0.05),
        c + Vector2(0, s * 0.85)])
    draw_colored_polygon(pts, col)

func _draw_magnet(idx: int) -> void:
    var md: Dictionary = magnets[idx]
    var p: Vector2 = md["pos"]
    var attract: bool = bool(md["attract"])
    var main_col: Color = Color(0.90, 0.30, 0.28) if attract \
        else Color(0.30, 0.52, 0.94)
    var alt_col: Color = Color(0.30, 0.52, 0.94) if attract \
        else Color(0.90, 0.30, 0.28)
    # field rings pulsing outward (attract) or inward (repel)
    for k in range(3):
        var f: float = fmod(time * 0.55 + float(k) / 3.0, 1.0)
        var fr: float = 66.0 + f * 66.0 if attract else 132.0 - f * 66.0
        ring(p, fr, Color(main_col.r, main_col.g, main_col.b,
            0.30 * (1.0 - f)), 3.5)
    circ(p, MAGNET_R + 8.0, Color(0, 0, 0, 0.35))
    # horseshoe body: thick arc plus two pole blocks
    var base_ang: float = 0.0
    if idx == 0:
        base_ang = PI * 0.5
    elif idx == 1:
        base_ang = -PI * 0.5
    elif idx == 2:
        base_ang = 0.0
    else:
        base_ang = PI
    draw_arc(p, 38.0, base_ang + 0.65, base_ang + TAU - 0.65, 40,
        main_col, 30.0, true)
    for side in range(2):
        var sgn: float = 1.0 if side == 0 else -1.0
        var pole_ang: float = base_ang + sgn * 0.65
        var pole: Vector2 = p + Vector2(cos(pole_ang), sin(pole_ang)) * 38.0
        circ(pole, 17.0, alt_col if side == 0 else main_col)
        circ(pole, 17.0, Color(1, 1, 1, 0.10))
    circ(p, 20.0, Color(0.16, 0.13, 0.12, 0.92))
    txt(str(md["label"]), p.x, p.y + 11, 32, Color.WHITE, 70)
    var word: String = "ATTRACT" if attract else "REPEL"
    var word_y: float = p.y + 86.0
    if idx == 2 or idx == 3:
        word_y = p.y - 66.0
    rr(Rect2(p.x - 62, word_y - 26, 124, 34),
        Color(main_col.r, main_col.g, main_col.b, 0.92), 10)
    txt(word, p.x, word_y, 24, Color.WHITE, 120)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.24, 0.17, 0.13), Color(0.34, 0.23, 0.16))
    # pegboard wall with hanging tools above the bench
    for gy in range(3):
        for gx in range(12):
            circ(Vector2(44.0 + float(gx) * 58.0,
                top_pad + 34.0 + float(gy) * 30.0), 3.5,
                Color(0, 0, 0, 0.35))
    # wrench silhouette
    var wp: Vector2 = Vector2(120, top_pad + 52)
    draw_line(wp, wp + Vector2(0, 52), Color(0.62, 0.66, 0.72), 11.0)
    ring(wp + Vector2(0, -8), 13.0, Color(0.62, 0.66, 0.72), 8.0)
    # screwdriver
    var sp: Vector2 = Vector2(600, top_pad + 40)
    rr(Rect2(sp.x - 9, sp.y, 18, 34), Color(0.86, 0.36, 0.30), 6)
    draw_line(sp + Vector2(0, 34), sp + Vector2(0, 72),
        Color(0.72, 0.75, 0.80), 6.0)
    # hammer
    var hp: Vector2 = Vector2(360, top_pad + 44)
    draw_line(hp, hp + Vector2(0, 58), Color(0.62, 0.44, 0.26), 10.0)
    rr(Rect2(hp.x - 30, hp.y - 14, 60, 22), Color(0.55, 0.58, 0.64), 5)
    # workbench arena: wood planks inside a steel frame
    rr(Rect2(ARENA.position.x - 10, ARENA.position.y - 10,
        ARENA.size.x + 20, ARENA.size.y + 20), Color(0.30, 0.32, 0.38), 18)
    rr(ARENA, Color(0.62, 0.44, 0.28), 12)
    for i in range(9):
        var py: float = ARENA.position.y + 58.0 + float(i) * 104.0
        draw_line(Vector2(ARENA.position.x + 8, py),
            Vector2(ARENA.position.x + ARENA.size.x - 8, py),
            Color(0.48, 0.33, 0.20, 0.75), 4.0)
        for gx2 in range(4):
            circ(Vector2(ARENA.position.x + 90.0 + float(gx2) * 160.0
                + fmod(float(i) * 47.0, 60.0), py - 26.0), 5.0,
                Color(0.50, 0.35, 0.21, 0.65))
    # blueprint sheet corner
    var bp: Rect2 = Rect2(ARENA.position.x + 18, ARENA.position.y + 16,
        128, 96)
    rr(bp, Color(0.24, 0.42, 0.78, 0.88), 6)
    ring(bp.get_center() + Vector2(-22, 0), 20.0,
        Color(1, 1, 1, 0.75), 3.0)
    draw_line(bp.position + Vector2(74, 24), bp.position + Vector2(112, 24),
        Color(1, 1, 1, 0.75), 3.0)
    draw_line(bp.position + Vector2(74, 46), bp.position + Vector2(112, 46),
        Color(1, 1, 1, 0.75), 3.0)
    draw_line(bp.position + Vector2(74, 68), bp.position + Vector2(98, 68),
        Color(1, 1, 1, 0.75), 3.0)
    # force arrows from each magnet toward / away from the ball
    for m in magnets:
        var md: Dictionary = m
        var mpos: Vector2 = md["pos"]
        var attract: bool = bool(md["attract"])
        var col: Color = Color(0.97, 0.48, 0.44, 0.75) if attract \
            else Color(0.50, 0.76, 1.0, 0.75)
        var to_ball: Vector2 = ball_pos - mpos
        var dist: float = to_ball.length()
        if dist < 90.0:
            continue
        var dir: Vector2 = to_ball / dist
        for k in range(3):
            var f: float = 0.22 + float(k) * 0.24
            var at: Vector2 = mpos.lerp(ball_pos, f)
            var arrow_dir: Vector2 = -dir if attract else dir
            var tip: Vector2 = at + arrow_dir * 17.0
            draw_line(at - arrow_dir * 12.0, tip, col, 5.0)
            var perp: Vector2 = Vector2(-arrow_dir.y, arrow_dir.x)
            var head: PackedVector2Array = PackedVector2Array([
                tip + perp * 8.0, tip - perp * 8.0, tip + arrow_dir * 10.0])
            draw_colored_polygon(head, col)
    # goal cup
    var cup_active: bool = ring_next >= rings.size()
    var cup_col: Color = Color(0.99, 0.80, 0.32) if cup_active \
        else Color(0.55, 0.52, 0.50)
    if cup_active:
        circ(goal_pos, 58.0 + sin(time * 4.5) * 6.0,
            Color(0.99, 0.82, 0.38, 0.24))
    var cup: PackedVector2Array = PackedVector2Array([
        goal_pos + Vector2(-42, -26), goal_pos + Vector2(42, -26),
        goal_pos + Vector2(28, 34), goal_pos + Vector2(-28, 34)])
    draw_colored_polygon(cup, cup_col)
    rr(Rect2(goal_pos.x - 46, goal_pos.y - 36, 92, 16),
        cup_col.lightened(0.25), 7)
    star(goal_pos + Vector2(0, 2), 15.0, Color(0.40, 0.28, 0.10),
        time * 1.4)
    txt("GOAL CUP", goal_pos.x, goal_pos.y + 66, 24, cup_col, 200)
    # rings in order
    for ri in range(rings.size()):
        var rd: Dictionary = rings[ri]
        var rpos: Vector2 = rd["pos"]
        var done: bool = bool(rd["done"])
        var is_next: bool = ri == ring_next
        var rcol: Color = Color(0.45, 0.95, 0.60) if done \
            else Color(0.99, 0.84, 0.38) if is_next \
            else Color(0.85, 0.82, 0.78, 0.75)
        if is_next:
            circ(rpos, 58.0 + sin(time * 5.0) * 6.0,
                Color(0.99, 0.84, 0.38, 0.22))
        ring(rpos, 44.0, rcol, 9.0 if is_next else 6.0)
        ring(rpos, 33.0, Color(rcol.r, rcol.g, rcol.b, 0.55), 3.5)
        circ(rpos + Vector2(0, -44), 17.0, Color(0.16, 0.13, 0.12, 0.94))
        txt(str(ri + 1), rpos.x, rpos.y - 33, 26, rcol, 60)
        if done:
            draw_line(rpos + Vector2(-16, 0), rpos + Vector2(-5, 13),
                Color(0.45, 0.95, 0.60), 7.0)
            draw_line(rpos + Vector2(-5, 13), rpos + Vector2(19, -15),
                Color(0.45, 0.95, 0.60), 7.0)
    # brass pegs
    for pg in pegs:
        var peg: Vector2 = pg
        circ(peg + Vector2(0, 4), 25.0, Color(0, 0, 0, 0.32))
        circ(peg, 24.0, Color(0.82, 0.64, 0.30))
        circ(peg, 16.0, Color(0.94, 0.76, 0.40))
        circ(peg + Vector2(-5, -5), 5.5, Color(1, 1, 1, 0.85))
    # spike hazards
    for hz in hazards:
        var hazard: Vector2 = hz
        circ(hazard, 42.0, Color(0.50, 0.18, 0.16, 0.90))
        ring(hazard, 42.0, Color(0.97, 0.45, 0.40), 4.0)
        for k2 in range(7):
            var ang: float = float(k2) * TAU / 7.0
            var base: Vector2 = hazard + Vector2(cos(ang), sin(ang)) * 16.0
            var tip2: Vector2 = hazard + Vector2(cos(ang), sin(ang)) * 36.0
            var perp2: Vector2 = Vector2(-sin(ang), cos(ang)) * 8.0
            var tri: PackedVector2Array = PackedVector2Array([
                base + perp2, base - perp2, tip2])
            draw_colored_polygon(tri, Color(0.90, 0.91, 0.95))
        circ(hazard, 10.0, Color(0.70, 0.72, 0.78))
    # magnets
    for mi in range(magnets.size()):
        _draw_magnet(mi)
    # ball trail and steel ball
    for tp in trail:
        var td: Dictionary = tp
        var tpos: Vector2 = td["pos"]
        var ta: float = 1.0 - float(td["t"]) / 0.30
        circ(tpos, BALL_R * 0.8 * ta, Color(0.80, 0.86, 0.95, 0.28 * ta))
    if phase != "over":
        var blink: bool = invuln_t > 0.0 and int(time * 10.0) % 2 == 0
        if not blink:
            circ(ball_pos + Vector2(0, 6), BALL_R, Color(0, 0, 0, 0.35))
            circ(ball_pos, BALL_R, Color(0.72, 0.76, 0.84))
            circ(ball_pos + Vector2(-8, -9), 10.0, Color(0.96, 0.98, 1.0))
            ring(ball_pos, BALL_R - 3.0, Color(0.42, 0.46, 0.56), 3.5)
            var roll: float = time * 2.0 + ball_pos.x * 0.01
            circ(ball_pos + Vector2(cos(roll), sin(roll)) * 15.0, 4.5,
                Color(0.40, 0.44, 0.54))
            circ(ball_pos + Vector2(cos(roll + PI), sin(roll + PI)) * 15.0,
                4.5, Color(0.40, 0.44, 0.54))
            # net-force arrow on the ball
            var force: Vector2 = magnet_force_at(ball_pos)
            if force.length() > 90.0:
                var fdir: Vector2 = force.normalized()
                var flen: float = clampf(force.length() * 0.055, 34.0, 78.0)
                var ftip: Vector2 = ball_pos + fdir * (BALL_R + flen)
                draw_line(ball_pos + fdir * (BALL_R + 4.0), ftip,
                    Color(1.0, 0.95, 0.60, 0.95), 6.0)
                var fperp: Vector2 = Vector2(-fdir.y, fdir.x)
                var fhead: PackedVector2Array = PackedVector2Array([
                    ftip + fperp * 10.0, ftip - fperp * 10.0,
                    ftip + fdir * 14.0])
                draw_colored_polygon(fhead, Color(1.0, 0.95, 0.60, 0.95))
    # hearts, round timer bar
    for h in range(maxi(hearts, 0)):
        _draw_heart(Vector2(56.0 + float(h) * 44.0, top_pad + 30.0), 25.0,
            Color(0.97, 0.42, 0.46))
    var tfrac: float = clampf(time_left / float(ROUND_TIMES[round_i]),
        0.0, 1.0)
    var bar: Rect2 = Rect2(W * 0.5 - 150.0, top_pad + 14.0, 300.0, 24.0)
    rr(bar, Color(0, 0, 0, 0.45), 12)
    if tfrac > 0.0:
        var tcol: Color = Color(0.97, 0.45, 0.42) if time_left < 20.0 \
            else Color(0.55, 0.95, 0.70)
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * tfrac, 24.0),
            tcol, 12)
    rr_outline(bar, Color(1, 1, 1, 0.55), 12, 2)
    txt("TIME %d" % int(ceil(time_left)), W * 0.5, top_pad + 32.0, 21,
        Color(0.12, 0.10, 0.08), 280)
    if phase == "clear":
        rr(Rect2(W * 0.5 - 300, H * 0.38, 600, 122),
            Color(0.18, 0.13, 0.10, 0.97), 20)
        rr_outline(Rect2(W * 0.5 - 300, H * 0.38, 600, 122),
            Color(0.99, 0.80, 0.38), 20, 4)
        txt("ROUND CLEARED!", W * 0.5, H * 0.38 + 58, 48,
            Color(0.99, 0.88, 0.50), 560)
        txt("The magnets hum with approval", W * 0.5, H * 0.38 + 98, 28,
            Color.WHITE, 560)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(70, H - 58, W - 140, 44)
    rr(pill, Color(0.14, 0.10, 0.08, 0.94), 12)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Tap a magnet to flip pull / push."
    txt(line, W * 0.5, H - 29, 24, Color.WHITE, W - 180.0)

extends "res://scripts/game_base.gd"
## Gravity Flip Factory — landscape 1280x720. A worker auto-runs through
## two factory halls; tap anywhere to flip gravity between the floor and
## ceiling conveyor decks. Dodge gaps and spike strips, grab gears, and
## reach the exit gate of both halls. Three hearts, checkpoints along
## the way.

const HALLS: int = 2
const START_HEARTS: int = 3
const FLOOR_Y: float = 620.0
const CEIL_Y: float = 172.0
const DECK_H: float = 42.0
const PLAYER_W: float = 36.0
const PLAYER_H: float = 50.0
const GRAV: float = 3200.0
const MAX_FALL: float = 1180.0
const FLIP_CD: float = 0.38

# Deck segments as [x_start, x_end] pairs for each hall.
const FLOOR_SEGS: Array = [
    [[0, 800], [1050, 1750], [2050, 2850], [3150, 3950], [4250, 5050],
        [5350, 6150], [6450, 7600]],
    [[0, 700], [1000, 1600], [1950, 2600], [2950, 3600], [3950, 4650],
        [5000, 5650], [6000, 6700], [7050, 8800]]]
const CEIL_SEGS: Array = [
    [[0, 1350], [1650, 2400], [2700, 3500], [3800, 4550], [4850, 5600],
        [5900, 6650], [6950, 7600]],
    [[0, 1250], [1550, 2250], [2550, 3250], [3550, 4300], [4600, 5300],
        [5600, 6350], [6650, 7400], [7700, 8800]]]
# Spike strips as [x_start, x_end, surface] where surface 1 = floor, -1 = ceiling.
const SPIKES: Array = [
    [[450, 560, -1], [2200, 2310, 1], [3250, 3360, -1], [4400, 4510, 1],
        [5450, 5560, -1], [6500, 6600, 1]],
    [[500, 600, -1], [2100, 2200, 1], [4100, 4200, 1], [5100, 5200, -1],
        [6150, 6250, 1], [7200, 7300, -1], [8000, 8110, 1]]]
const CHECKPOINTS: Array = [[100, 3200, 5400, 6500], [100, 3000, 5050, 7100]]
const HALL_LEN: Array = [7600.0, 8800.0]
const RUN_SPEED: Array = [300.0, 345.0]

var hall_i: int = 0
var hearts: int = START_HEARTS
var state: String = "play"  # play | clear | over
var state_t: float = 0.0
var player_pos: Vector2 = Vector2(140, FLOOR_Y - PLAYER_H * 0.5)
var player_vel: Vector2 = Vector2.ZERO
var grav_dir: int = 1
var grounded: bool = true
var flip_cd: float = 0.0
var invuln_t: float = 0.0
var checkpoint_x: float = 100.0
var cam_x: float = 0.0
var run_phase: float = 0.0
var gears: Array = []       # {pos, taken}
var gears_got: int = 0
var distance_mark: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var trail: Array = []

func meta() -> Dictionary:
    return {"title": "Gravity Flip Factory",
        "tagline": "Tap to flip gravity, run the factory!",
        "howto": ["You run on your own. TAP anywhere to flip gravity.",
            "Run on the floor or the ceiling decks to dodge gaps.",
            "Avoid spike strips. Grab gears for bonus points.",
            "Reach the exit gate in both halls. You have 3 hearts."],
        "bg": Color(0.10, 0.13, 0.20), "accent": Color(0.99, 0.72, 0.25),
        "accent2": Color(0.35, 0.90, 0.95)}

func start_game() -> void:
    hearts = START_HEARTS
    gears_got = 0
    particles = []
    trail = []
    msg = "Hall 1: TAP to flip gravity before the gap!"
    msg_t = 3.2
    _build_hall(0)
    _update_hud()

func _build_hall(i: int) -> void:
    hall_i = i
    state = "play"
    state_t = 0.0
    checkpoint_x = 100.0
    gears = []
    # Gears float on flip arcs over the gaps plus a few on the decks.
    var arc_xs: Array = []
    if i == 0:
        arc_xs = [925, 1500, 1900, 2550, 3000, 3650, 4100, 4700, 5200,
            5750, 6300, 6800]
    else:
        arc_xs = [850, 1400, 1775, 2400, 2775, 3400, 3775, 4450, 4825,
            5450, 5825, 6500, 6875, 7550]
    for gx in arc_xs:
        gears.append({"pos": Vector2(float(gx), 396.0), "taken": false})
    var deck_xs: Array = [600, 3600, 7000] if i == 0 else [1300, 5400, 8300]
    for dx in deck_xs:
        gears.append({"pos": Vector2(float(dx), FLOOR_Y - 46.0), "taken": false})
    _respawn(140.0)
    distance_mark = player_pos.x

func _respawn(x: float) -> void:
    player_pos = Vector2(x, FLOOR_Y - PLAYER_H * 0.5)
    player_vel = Vector2.ZERO
    grav_dir = 1
    grounded = true
    flip_cd = 0.0
    cam_x = clampf(player_pos.x - 320.0, 0.0, float(HALL_LEN[hall_i]) - W)

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("HALL %d/%d   GEARS %d   HEARTS %d" % [hall_i + 1, HALLS,
        gears_got, hearts])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p,
            "vel": Vector2(rng.randf_range(-260, 260), rng.randf_range(-300, 60)),
            "t": 0.0, "col": col})

func flip_gravity() -> void:
    if state != "play" or flip_cd > 0.0:
        return
    grav_dir = -grav_dir
    flip_cd = FLIP_CD
    grounded = false
    player_vel.y = float(grav_dir) * 240.0
    _sfx("power", 1.15 if grav_dir < 0 else 0.9)
    _burst(player_pos, Color(0.45, 0.92, 0.98), 10)
    msg = "Gravity flipped - ceiling run!" if grav_dir < 0 else \
        "Gravity flipped - floor run!"
    msg_t = 1.1

func _deck_rects() -> Array:
    var rects: Array = []
    var floors: Array = FLOOR_SEGS[hall_i]
    for seg in floors:
        var s: Array = seg
        rects.append(Rect2(float(s[0]), FLOOR_Y, float(s[1]) - float(s[0]),
            DECK_H))
    var ceils: Array = CEIL_SEGS[hall_i]
    for seg2 in ceils:
        var s2: Array = seg2
        rects.append(Rect2(float(s2[0]), CEIL_Y - DECK_H,
            float(s2[1]) - float(s2[0]), DECK_H))
    return rects

func _conveyor_bonus() -> float:
    # Marked conveyor stretches shove the runner faster.
    if not grounded:
        return 0.0
    if hall_i == 0:
        if grav_dir > 0 and player_pos.x > 3400.0 and player_pos.x < 3900.0:
            return 85.0
        if grav_dir < 0 and player_pos.x > 4900.0 and player_pos.x < 5450.0:
            return 85.0
    else:
        if grav_dir > 0 and player_pos.x > 6000.0 and player_pos.x < 6650.0:
            return 95.0
        if grav_dir < 0 and player_pos.x > 2500.0 and player_pos.x < 3200.0:
            return 95.0
    return 0.0

func step_player(delta: float) -> void:
    if state != "play":
        return
    var speed: float = float(RUN_SPEED[hall_i]) + _conveyor_bonus()
    player_vel.x = speed
    var steps: int = clampi(int(ceil(maxf(speed, absf(player_vel.y)) * delta
        / 8.0)), 1, 14)
    var dt: float = delta / float(steps)
    var decks: Array = _deck_rects()
    for s in range(steps):
        var prev_bottom: float = player_pos.y + PLAYER_H * 0.5
        var prev_top: float = player_pos.y - PLAYER_H * 0.5
        player_vel.y = clampf(player_vel.y + float(grav_dir) * GRAV * dt,
            -MAX_FALL, MAX_FALL)
        player_pos += player_vel * dt
        grounded = false
        var prect: Rect2 = Rect2(player_pos.x - PLAYER_W * 0.5,
            player_pos.y - PLAYER_H * 0.5, PLAYER_W, PLAYER_H)
        for dr in decks:
            var deck: Rect2 = dr
            if not prect.intersects(deck):
                continue
            if player_vel.y >= 0.0 and prev_bottom <= deck.position.y + 20.0:
                player_pos.y = deck.position.y - PLAYER_H * 0.5
                player_vel.y = 0.0
                if grav_dir > 0:
                    grounded = true
            elif player_vel.y <= 0.0 and prev_top >= deck.position.y \
                    + deck.size.y - 20.0:
                player_pos.y = deck.position.y + deck.size.y + PLAYER_H * 0.5
                player_vel.y = 0.0
                if grav_dir < 0:
                    grounded = true
            prect = Rect2(player_pos.x - PLAYER_W * 0.5,
                player_pos.y - PLAYER_H * 0.5, PLAYER_W, PLAYER_H)

func _hurt(reason: String) -> void:
    if invuln_t > 0.0 or state != "play":
        return
    hearts -= 1
    _sfx("hurt", 0.85)
    _burst(player_pos, Color(0.97, 0.45, 0.40), 22)
    if hearts <= 0:
        state = "over"
        msg = reason
        msg_t = 3.0
        _update_hud()
        if ctx != null:
            ctx.end_game(false, "SHIFT OVER - %d GEARS COLLECTED" % gears_got)
        return
    msg = "%s Back to checkpoint. %d %s left." % [reason, hearts,
        "heart" if hearts == 1 else "hearts"]
    msg_t = 2.6
    invuln_t = 1.6
    _respawn(checkpoint_x + 40.0)
    distance_mark = player_pos.x
    _update_hud()

func _hall_done() -> void:
    _add(400 + hall_i * 200)
    _burst(player_pos + Vector2(0, -40), Color(0.99, 0.85, 0.40), 42)
    if hall_i + 1 >= HALLS:
        state = "over"
        _add(hearts * 150)
        _update_hud()
        if ctx != null:
            ctx.end_game(true, "FACTORY CLEARED - GRAVITY MASTER!")
        return
    state = "clear"
    state_t = 1.8
    _sfx("win", 1.05)
    msg = "Hall 1 cleared! Hall 2 runs faster..."
    msg_t = 2.6
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    delta = minf(delta, 0.033)
    if msg_t > 0.0:
        msg_t -= delta
    if flip_cd > 0.0:
        flip_cd -= delta
    if invuln_t > 0.0:
        invuln_t -= delta
    if state == "clear":
        state_t -= delta
        if state_t <= 0.0:
            _build_hall(hall_i + 1)
            msg = "Hall 2: faster belt, tighter gaps. TAP to flip!"
            msg_t = 2.8
            _update_hud()
    elif state == "play":
        step_player(delta)
        run_phase += delta * (11.0 if grounded else 4.0)
        cam_x = clampf(player_pos.x - 320.0, 0.0,
            float(HALL_LEN[hall_i]) - W)
        trail.append({"pos": player_pos, "t": 0.0})
        if trail.size() > 12:
            trail.remove_at(0)
        # Distance points keep the score ticking while running clean.
        if player_pos.x - distance_mark >= 400.0:
            distance_mark += 400.0
            _add(10)
        # Checkpoints
        var cps: Array = CHECKPOINTS[hall_i]
        for cp in cps:
            var cpx: float = float(cp)
            if player_pos.x >= cpx and cpx > checkpoint_x:
                checkpoint_x = cpx
                _add(25)
                _sfx("coin", 0.9)
                msg = "Checkpoint reached!"
                msg_t = 1.4
        # Gears
        for g in gears:
            var gd: Dictionary = g
            if bool(gd["taken"]):
                continue
            var gp: Vector2 = gd["pos"]
            if player_pos.distance_to(gp) < 52.0:
                gd["taken"] = true
                gears_got += 1
                _add(50)
                _sfx("coin", 1.1)
                _burst(gp, Color(0.99, 0.80, 0.35), 14)
                msg = "Gear collected! +50"
                msg_t = 1.2
                _update_hud()
        # Spikes
        var prect: Rect2 = Rect2(player_pos.x - PLAYER_W * 0.32,
            player_pos.y - PLAYER_H * 0.5, PLAYER_W * 0.64, PLAYER_H)
        var spike_list: Array = SPIKES[hall_i]
        for sp in spike_list:
            var sa: Array = sp
            var surf: int = int(sa[2])
            var srect: Rect2
            if surf > 0:
                srect = Rect2(float(sa[0]), FLOOR_Y - 24.0,
                    float(sa[1]) - float(sa[0]), 24.0)
            else:
                srect = Rect2(float(sa[0]), CEIL_Y,
                    float(sa[1]) - float(sa[0]), 24.0)
            if prect.intersects(srect):
                _hurt("Spiked!")
                break
        # Pits: fell through a floor gap or rose through a ceiling gap.
        if state == "play" and (player_pos.y > H + 60.0 \
                or player_pos.y < top_pad - 30.0):
            _hurt("Lost in the machinery!")
        # Exit gate
        if state == "play" and player_pos.x >= float(HALL_LEN[hall_i]) - 150.0:
            _hall_done()
    var kept_t: Array = []
    for tp in trail:
        var td: Dictionary = tp
        td["t"] = float(td["t"]) + delta
        if float(td["t"]) < 0.24:
            kept_t.append(td)
    trail = kept_t
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 700.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.9:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        flip_gravity()

func smoke_exercise() -> Dictionary:
    # Deterministic: stand on the floor deck, flip, step real physics and
    # confirm the worker rises and lands running on the ceiling deck.
    _build_hall(0)
    invuln_t = 0.0
    player_pos = Vector2(300.0, FLOOR_Y - PLAYER_H * 0.5)
    player_vel = Vector2.ZERO
    grav_dir = 1
    grounded = true
    flip_cd = 0.0
    var start_y: float = player_pos.y
    flip_gravity()
    var flipped: bool = grav_dir == -1
    var landed_ceiling: bool = false
    for i in range(110):
        step_player(1.0 / 60.0)
        if grounded and grav_dir < 0 and player_pos.y < 280.0:
            landed_ceiling = true
            break
    var ok: bool = flipped and landed_ceiling \
        and player_pos.y < start_y - 300.0
    var end_y: float = player_pos.y
    # Leave the worker safe on the floor for the following second.
    _respawn(140.0)
    cam_x = 0.0
    return {"ok": ok, "flipped": flipped, "landed_ceiling": landed_ceiling,
        "end_y": end_y}

func _draw_heart(c: Vector2, s: float, col: Color) -> void:
    circ(c + Vector2(-s * 0.34, -s * 0.18), s * 0.38, col)
    circ(c + Vector2(s * 0.34, -s * 0.18), s * 0.38, col)
    var pts: PackedVector2Array = PackedVector2Array([
        c + Vector2(-s * 0.68, -s * 0.05), c + Vector2(s * 0.68, -s * 0.05),
        c + Vector2(0, s * 0.85)])
    draw_colored_polygon(pts, col)

func _draw_gear(c: Vector2, r: float, col: Color, rot: float) -> void:
    for i in range(8):
        var ang: float = rot + float(i) * TAU / 8.0
        var tooth: Vector2 = c + Vector2(cos(ang), sin(ang)) * r * 0.92
        circ(tooth, r * 0.34, col)
    circ(c, r * 0.86, col)
    circ(c, r * 0.40, Color(0.12, 0.15, 0.24))
    ring(c, r * 0.40, col.lightened(0.35), 3.0)

func _sx(world_x: float) -> float:
    return world_x - cam_x

func _draw_deck(rect: Rect2, ceiling: bool) -> void:
    var r: Rect2 = Rect2(_sx(rect.position.x), rect.position.y,
        rect.size.x, rect.size.y)
    if r.position.x + r.size.x < -40.0 or r.position.x > W + 40.0:
        return
    rr(Rect2(r.position.x, r.position.y + 5, r.size.x, r.size.y),
        Color(0, 0, 0, 0.40), 6)
    rr(r, Color(0.30, 0.38, 0.50), 6)
    var edge_y: float = r.position.y + r.size.y - 10.0 if ceiling \
        else r.position.y
    rr(Rect2(r.position.x, edge_y, r.size.x, 10), Color(0.99, 0.72, 0.25), 4)
    # rivets and panel seams
    var seam: float = floorf(r.position.x / 120.0) * 120.0
    while seam < r.position.x + r.size.x:
        if seam > r.position.x + 8.0:
            draw_line(Vector2(seam, r.position.y + 4),
                Vector2(seam, r.position.y + r.size.y - 4),
                Color(0.16, 0.20, 0.30, 0.8), 3.0)
        circ(Vector2(seam + 60.0, r.position.y + r.size.y * 0.5), 4.0,
            Color(0.75, 0.82, 0.92, 0.8))
        seam += 120.0
    # warning stripes at deck ends (gap edges)
    for end_i in range(2):
        var ex: float = r.position.x if end_i == 0 \
            else r.position.x + r.size.x - 44.0
        for k in range(3):
            var sx: float = ex + float(k) * 15.0
            var stripe: PackedVector2Array = PackedVector2Array([
                Vector2(sx, r.position.y + r.size.y),
                Vector2(sx + 8, r.position.y),
                Vector2(sx + 15, r.position.y),
                Vector2(sx + 7, r.position.y + r.size.y)])
            draw_colored_polygon(stripe, Color(0.16, 0.16, 0.18, 0.85))

func _draw_worker() -> void:
    if invuln_t > 0.0 and int(time * 10.0) % 2 == 0 and state == "play":
        return
    var c: Vector2 = Vector2(_sx(player_pos.x), player_pos.y)
    var up: float = float(grav_dir)  # 1 = head up, -1 = head down
    var leg_swing: float = sin(run_phase) * 13.0 if grounded else 7.0
    var hip: Vector2 = c + Vector2(0, up * 8.0)
    var foot_y: float = c.y + up * 25.0
    # legs and boots
    draw_line(hip, Vector2(c.x + leg_swing, foot_y),
        Color(0.16, 0.22, 0.42), 9.0)
    draw_line(hip, Vector2(c.x - leg_swing, foot_y),
        Color(0.12, 0.17, 0.34), 9.0)
    circ(Vector2(c.x + leg_swing + 4, foot_y), 6.0, Color(0.20, 0.14, 0.10))
    circ(Vector2(c.x - leg_swing + 4, foot_y), 6.0, Color(0.20, 0.14, 0.10))
    # hi-vis torso
    rr(Rect2(c.x - 15, c.y - 14, 30, 26), Color(0.98, 0.55, 0.16), 8)
    rr(Rect2(c.x - 15, c.y - 2, 30, 6), Color(0.95, 0.92, 0.55), 3)
    # swinging arm
    var hand: Vector2 = c + Vector2(-leg_swing * 0.9, up * 10.0)
    draw_line(c + Vector2(2, -up * 8.0), hand, Color(0.92, 0.62, 0.42), 8.0)
    # head and hard hat (toward gravity-opposite side)
    var head: Vector2 = c + Vector2(3, -up * 24.0)
    circ(head, 12.0, Color(0.95, 0.72, 0.52))
    var hat_y: float = head.y - up * 8.0
    rr(Rect2(head.x - 15, minf(hat_y, hat_y + up * 9.0), 30, 9),
        Color(0.99, 0.80, 0.22), 4)
    circ(head + Vector2(6, -up * 1.0), 2.6, Color(0.12, 0.10, 0.10))
    # gravity arrow badge
    var badge: Vector2 = c + Vector2(-30, -up * 26.0)
    circ(badge, 13.0, Color(0.10, 0.16, 0.28, 0.92))
    ring(badge, 13.0, Color(0.45, 0.92, 0.98), 3.0)
    var tip: Vector2 = badge + Vector2(0, up * 8.0)
    draw_line(badge + Vector2(0, -up * 8.0), tip, Color(0.45, 0.92, 0.98), 4.0)
    var ah: PackedVector2Array = PackedVector2Array([
        tip + Vector2(-6, -up * 6.0), tip + Vector2(6, -up * 6.0),
        tip + Vector2(0, up * 3.0)])
    draw_colored_polygon(ah, Color(0.45, 0.92, 0.98))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.13, 0.18, 0.30), Color(0.20, 0.16, 0.24))
    var par: float = cam_x * 0.45
    # factory windows (parallax)
    for i in range(7):
        var wx: float = float(i) * 230.0 - fmod(par, 230.0) - 60.0
        rr(Rect2(wx, 230, 150, 190), Color(0.55, 0.80, 0.95, 0.16), 10)
        rr_outline(Rect2(wx, 230, 150, 190), Color(0.70, 0.85, 0.98, 0.35),
            10, 4)
        draw_line(Vector2(wx + 75, 230), Vector2(wx + 75, 420),
            Color(0.70, 0.85, 0.98, 0.30), 4.0)
        draw_line(Vector2(wx, 325), Vector2(wx + 150, 325),
            Color(0.70, 0.85, 0.98, 0.30), 4.0)
    # big background gears turning slowly
    for i2 in range(5):
        var gx: float = float(i2) * 340.0 - fmod(cam_x * 0.30, 340.0) + 90.0
        var gy: float = 300.0 if i2 % 2 == 0 else 480.0
        _draw_gear(Vector2(gx, gy), 62.0, Color(0.45, 0.52, 0.68, 0.35),
            time * 0.35 * (1.0 if i2 % 2 == 0 else -1.0))
    # overhead pipes and hanging lamps
    rr(Rect2(0, top_pad + 6, W, 20), Color(0.36, 0.42, 0.55), 8)
    rr(Rect2(0, top_pad + 34, W, 12), Color(0.28, 0.34, 0.46), 6)
    for i3 in range(6):
        var lx: float = float(i3) * 250.0 - fmod(cam_x * 0.7, 250.0) + 60.0
        draw_line(Vector2(lx, top_pad + 26), Vector2(lx, CEIL_Y - DECK_H - 16),
            Color(0.10, 0.10, 0.14), 4.0)
        circ(Vector2(lx, CEIL_Y - DECK_H - 6), 13.0,
            Color(1.0, 0.88, 0.55))
        circ(Vector2(lx, CEIL_Y - DECK_H - 6), 30.0,
            Color(1.0, 0.85, 0.45, 0.18))
    # pit glow below floor gaps / above ceiling gaps
    rr(Rect2(0, FLOOR_Y + DECK_H, W, H - FLOOR_Y - DECK_H),
        Color(0.45, 0.16, 0.10), 0)
    for i4 in range(18):
        var fx: float = float(i4) * 76.0 - fmod(cam_x, 76.0)
        var flame: float = 10.0 + sin(time * 7.0 + float(i4) * 1.7) * 5.0
        var tri: PackedVector2Array = PackedVector2Array([
            Vector2(fx, H), Vector2(fx + 22, H - 26 - flame),
            Vector2(fx + 44, H)])
        draw_colored_polygon(tri, Color(0.98, 0.50, 0.18, 0.75))
    # decks
    var floors: Array = FLOOR_SEGS[hall_i]
    for seg in floors:
        var s: Array = seg
        _draw_deck(Rect2(float(s[0]), FLOOR_Y, float(s[1]) - float(s[0]),
            DECK_H), false)
    var ceils: Array = CEIL_SEGS[hall_i]
    for seg2 in ceils:
        var s2: Array = seg2
        _draw_deck(Rect2(float(s2[0]), CEIL_Y - DECK_H,
            float(s2[1]) - float(s2[0]), DECK_H), true)
    # conveyor chevrons
    var conv_zones: Array = []
    if hall_i == 0:
        conv_zones = [[3400.0, 3900.0, 1], [4900.0, 5450.0, -1]]
    else:
        conv_zones = [[6000.0, 6650.0, 1], [2500.0, 3200.0, -1]]
    for cz in conv_zones:
        var ca: Array = cz
        var cy: float = FLOOR_Y + 21.0 if int(ca[2]) > 0 else CEIL_Y - 21.0
        var cx: float = float(ca[0]) + fmod(time * 160.0, 56.0)
        while cx < float(ca[1]) - 20.0:
            var pts: PackedVector2Array = PackedVector2Array([
                Vector2(_sx(cx), cy - 11), Vector2(_sx(cx) + 18, cy),
                Vector2(_sx(cx), cy + 11)])
            draw_polyline(pts, Color(0.45, 0.95, 0.85, 0.9), 5.0)
            cx += 56.0
    # spikes
    var spike_list: Array = SPIKES[hall_i]
    for sp in spike_list:
        var sa: Array = sp
        var surf: int = int(sa[2])
        var x0: float = float(sa[0])
        var x1: float = float(sa[1])
        var base_y: float = FLOOR_Y if surf > 0 else CEIL_Y
        var tip_y: float = FLOOR_Y - 30.0 if surf > 0 else CEIL_Y + 30.0
        rr(Rect2(_sx(x0), minf(base_y, base_y - float(surf) * 8.0),
            x1 - x0, 8), Color(0.55, 0.20, 0.18), 3)
        var sx2: float = x0 + 4.0
        while sx2 < x1 - 8.0:
            var tri2: PackedVector2Array = PackedVector2Array([
                Vector2(_sx(sx2), base_y), Vector2(_sx(sx2 + 11), tip_y),
                Vector2(_sx(sx2 + 22), base_y)])
            draw_colored_polygon(tri2, Color(0.88, 0.90, 0.95))
            sx2 += 24.0
    # checkpoints
    var cps: Array = CHECKPOINTS[hall_i]
    for cp in cps:
        var cpx: float = float(cp)
        if cpx <= 100.0:
            continue
        var done: bool = checkpoint_x >= cpx
        var fx2: float = _sx(cpx)
        draw_line(Vector2(fx2, FLOOR_Y), Vector2(fx2, FLOOR_Y - 86),
            Color(0.85, 0.88, 0.92), 5.0)
        var wave: float = sin(time * 6.0 + cpx * 0.01) * 5.0
        var flag: PackedVector2Array = PackedVector2Array([
            Vector2(fx2, FLOOR_Y - 86), Vector2(fx2 + 44, FLOOR_Y - 74 + wave),
            Vector2(fx2, FLOOR_Y - 60)])
        draw_colored_polygon(flag,
            Color(0.40, 0.95, 0.55) if done else Color(0.55, 0.60, 0.70))
    # exit gate
    var exit_x: float = float(HALL_LEN[hall_i]) - 120.0
    var ex: float = _sx(exit_x)
    rr(Rect2(ex - 8, FLOOR_Y - 210, 104, 210), Color(0.16, 0.42, 0.30), 10)
    rr_outline(Rect2(ex - 8, FLOOR_Y - 210, 104, 210),
        Color(0.50, 0.98, 0.62), 10, 5)
    rr(Rect2(ex + 8, FLOOR_Y - 180, 72, 180), Color(0.65, 0.98, 0.75, 0.55), 8)
    txt("EXIT", ex + 44, FLOOR_Y - 222, 34, Color(0.60, 1.0, 0.70), 160)
    star(Vector2(ex + 44, FLOOR_Y - 110), 24.0 + sin(time * 4.0) * 4.0,
        Color(0.99, 0.90, 0.45), time * 1.5)
    # collectible gears
    for g in gears:
        var gd: Dictionary = g
        if bool(gd["taken"]):
            continue
        var gp: Vector2 = gd["pos"]
        var sp2: Vector2 = Vector2(_sx(gp.x),
            gp.y + sin(time * 3.0 + gp.x * 0.01) * 6.0)
        if sp2.x < -50.0 or sp2.x > W + 50.0:
            continue
        circ(sp2, 34.0, Color(0.99, 0.78, 0.30, 0.22))
        _draw_gear(sp2, 24.0, Color(0.99, 0.76, 0.28), time * 2.2)
    # flip trail
    for tp in trail:
        var td: Dictionary = tp
        var tpos: Vector2 = td["pos"]
        var ta: float = 1.0 - float(td["t"]) / 0.24
        circ(Vector2(_sx(tpos.x), tpos.y), 15.0 * ta,
            Color(0.45, 0.92, 0.98, 0.28 * ta))
    if state != "over":
        _draw_worker()
    # info row: hearts and hall progress
    for h in range(maxi(hearts, 0)):
        _draw_heart(Vector2(58.0 + float(h) * 46.0, top_pad + 30.0), 26.0,
            Color(0.97, 0.42, 0.46))
    var prog: float = clampf(player_pos.x / float(HALL_LEN[hall_i]), 0.0, 1.0)
    var bar: Rect2 = Rect2(W * 0.5 - 230.0, top_pad + 14.0, 460.0, 24.0)
    rr(bar, Color(0, 0, 0, 0.45), 12)
    if prog > 0.0:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * prog, 24.0),
            Color(0.35, 0.90, 0.95), 12)
    rr_outline(bar, Color(1, 1, 1, 0.55), 12, 2)
    txt("HALL %d - EXIT %d%%" % [hall_i + 1, int(prog * 100.0)], W * 0.5,
        top_pad + 32.0, 21, Color(0.08, 0.14, 0.22), 440)
    if flip_cd > 0.0:
        txt("FLIP...", W - 150.0, top_pad + 40.0, 26,
            Color(0.65, 0.85, 0.95), 220)
    else:
        txt("TAP = FLIP", W - 150.0, top_pad + 40.0, 26,
            Color(0.99, 0.85, 0.45), 220)
    if state == "clear":
        rr(Rect2(W * 0.5 - 310, H * 0.36, 620, 122),
            Color(0.10, 0.18, 0.30, 0.97), 20)
        rr_outline(Rect2(W * 0.5 - 310, H * 0.36, 620, 122),
            Color(0.50, 0.98, 0.62), 20, 4)
        txt("HALL 1 CLEARED!", W * 0.5, H * 0.36 + 58, 48,
            Color(0.65, 1.0, 0.72), 580)
        txt("The second hall runs faster", W * 0.5, H * 0.36 + 98, 28,
            Color.WHITE, 580)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.9
        circ(Vector2(_sx(ppos.x), ppos.y), 6.0 * a + 2.0,
            Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(240, H - 42, W - 480, 38)
    rr(pill, Color(0.08, 0.12, 0.22, 0.94), 12)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "TAP anywhere to flip between floor and ceiling decks."
    txt(line, W * 0.5, H - 16, 23, Color.WHITE, W - 520.0)

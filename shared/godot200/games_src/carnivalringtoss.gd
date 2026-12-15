extends "res://scripts/game_base.gd"
## Carnival Ring Toss - portrait booth game.
## Drag to aim at the 3x3 bottle grid - dotted dots preview the
## ring's flight arc - then release to toss. Watch the wind
## flag: each round of 4 rings has a steady sideways breeze
## that pushes your landing spot, so aim off to compensate.
## Land on a bottle neck for big points, the golden bottle for
## the jackpot. Twelve rings, three rounds, beat the target.

const RINGS_TOTAL: int = 12
const TARGET_SCORE: int = 450
const LAUNCH_POS: Vector2 = Vector2(360.0, 1046.0)
const GRID_X: float = 360.0
const GRID_Y: float = 452.0
const COL_GAP: float = 168.0
const ROW_GAP: float = 138.0
const WINDS: Array = [-46.0, 38.0, -24.0]

var rings_left: int = RINGS_TOTAL
var total_score: int = 0
var round_i: int = 0
var golden_index: int = 4
var aim_pos: Vector2 = Vector2(360.0, 590.0)
var aiming: bool = false
var state: String = "aim"
var fly_t: float = 0.0
var fly_from: Vector2 = LAUNCH_POS
var fly_to: Vector2 = Vector2(360.0, 590.0)
var landed_rings: Array = []
var last_points: int = 0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Carnival Ring Toss", "tagline": "Aim, allow for wind, ring a bottle!", "howto": ["Drag to aim - dots preview the flight arc.", "Release to toss the ring at the bottles.", "Wind pushes each landing, so aim off-centre.", "12 rings. Golden bottle pays 150. Score 450!"], "bg": Color(0.30, 0.12, 0.34), "accent": Color(0.99, 0.72, 0.36), "accent2": Color(0.52, 0.92, 0.86)}

func arc_height(dist: float) -> float:
    return clampf(dist * 0.42, 90.0, 300.0)

func projectile_pos(from_pos: Vector2, to_pos: Vector2, t: float) -> Vector2:
    var clamped_t: float = clampf(t, 0.0, 1.0)
    var base: Vector2 = from_pos.lerp(to_pos, clamped_t)
    var lift: float = sin(clamped_t * PI) * arc_height(from_pos.distance_to(to_pos))
    return Vector2(base.x, base.y - lift)

func landing_points(dist: float, golden: bool) -> int:
    if dist <= 30.0:
        return 150 if golden else 100
    if dist <= 56.0:
        return 40
    if dist <= 88.0:
        return 10
    return 0

func wind_for_round(r: int) -> float:
    return float(WINDS[clampi(r, 0, 2)])

func bottle_pos(index: int) -> Vector2:
    var col: int = index % 3
    var row: int = index / 3
    return Vector2(GRID_X + float(col - 1) * COL_GAP, GRID_Y + float(row) * ROW_GAP)

func clamp_aim(p: Vector2) -> Vector2:
    return Vector2(clampf(p.x, 92.0, 628.0), clampf(p.y, 372.0, 796.0))

func start_game() -> void:
    rings_left = RINGS_TOTAL
    total_score = 0
    round_i = 0
    aim_pos = Vector2(360.0, 590.0)
    aiming = false
    state = "aim"
    fly_t = 0.0
    landed_rings = []
    last_points = 0
    particles = []
    golden_index = rng.randi_range(0, 8)
    msg = "Drag to aim, release to toss. Mind the wind!"
    msg_t = 3.4
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("RINGS %d   SCORE %d/%d   ROUND %d/3" % [rings_left, total_score, TARGET_SCORE, round_i + 1])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220.0, 220.0), rng.randf_range(-340.0, -50.0)), "t": 0.0, "col": col})

func _toss() -> void:
    if state != "aim" or rings_left <= 0:
        return
    rings_left -= 1
    fly_from = LAUNCH_POS
    fly_to = aim_pos + Vector2(wind_for_round(round_i), 0.0)
    fly_t = 0.0
    state = "flying"
    aiming = false
    _sfx("jump", 1.1)
    _update_hud()

func _land() -> void:
    var best_i: int = -1
    var best_dist: float = 99999.0
    for i in range(9):
        var dist: float = fly_to.distance_to(bottle_pos(i))
        if dist < best_dist:
            best_dist = dist
            best_i = i
    last_points = landing_points(best_dist, best_i == golden_index)
    total_score += last_points
    if ctx != null and last_points > 0:
        ctx.add_score(last_points)
    var ring_col: Color = Color(0.52, 0.92, 0.86)
    if last_points >= 100:
        ring_col = Color(0.99, 0.84, 0.40)
        _sfx("coin", 1.15)
        _burst(bottle_pos(best_i), Color(0.99, 0.86, 0.42), 30)
        if best_i == golden_index:
            msg = "GOLDEN BOTTLE! +%d points!" % last_points
        else:
            msg = "Clean ring on the neck! +%d points!" % last_points
    elif last_points == 40:
        _sfx("good", 1.0)
        _burst(fly_to, Color(0.62, 0.96, 0.72), 16)
        msg = "Clipped the bottle! +%d points." % last_points
    elif last_points == 10:
        _sfx("pop", 0.9)
        msg = "Close to a bottle. +%d points." % last_points
    else:
        _sfx("bad", 0.85)
        msg = "Missed the bottles. Check the wind flag!"
    msg_t = 2.6
    landed_rings.append({"pos": fly_to, "col": ring_col, "hit": last_points >= 100})
    state = "landed"
    fly_t = 0.0
    _update_hud()

func _next_turn() -> void:
    if rings_left <= 0:
        state = "over"
        _update_hud()
        if ctx != null:
            if total_score >= TARGET_SCORE:
                ctx.add_score(150)
                ctx.end_game(true, "RING TOSS CHAMPION! %d +150 BONUS" % total_score)
            else:
                ctx.end_game(false, "%d POINTS - NEEDED %d" % [total_score, TARGET_SCORE])
        return
    var thrown: int = RINGS_TOTAL - rings_left
    if thrown % 4 == 0:
        round_i = mini(2, thrown / 4)
        golden_index = rng.randi_range(0, 8)
        landed_rings = []
        var wind: float = wind_for_round(round_i)
        var dir_word: String = "right" if wind > 0.0 else "left"
        msg = "Round %d! Golden bottle moved. Wind blows %s." % [round_i + 1, dir_word]
        msg_t = 3.0
        _sfx("power", 1.0)
    state = "aim"
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "flying":
        fly_t += delta / 0.85
        if fly_t >= 1.0:
            fly_t = 1.0
            _land()
    elif state == "landed":
        fly_t += delta
        if fly_t >= 1.15:
            _next_turn()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 580.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.0:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "aim":
        return
    if is_press(event):
        aim_pos = clamp_aim(press_pos(event))
        aiming = true
        _sfx("tap", 0.9)
    elif event is InputEventScreenDrag:
        if aiming:
            aim_pos = clamp_aim(press_pos(event))
    elif is_release(event):
        if aiming:
            aim_pos = clamp_aim(press_pos(event))
            _toss()

func smoke_exercise() -> Dictionary:
    var from_pos: Vector2 = Vector2(360.0, 1046.0)
    var to_pos: Vector2 = Vector2(360.0, 546.0)
    var p0: Vector2 = projectile_pos(from_pos, to_pos, 0.0)
    var p1: Vector2 = projectile_pos(from_pos, to_pos, 1.0)
    var pm: Vector2 = projectile_pos(from_pos, to_pos, 0.5)
    var proj_ok: bool = absf(p0.x - 360.0) < 0.0001 and absf(p0.y - 1046.0) < 0.0001
    proj_ok = proj_ok and absf(p1.x - 360.0) < 0.0001 and absf(p1.y - 546.0) < 0.0001
    proj_ok = proj_ok and absf(pm.x - 360.0) < 0.0001 and absf(pm.y - 586.0) < 0.0001
    var arc_ok: bool = absf(arc_height(500.0) - 210.0) < 0.0001
    arc_ok = arc_ok and absf(arc_height(100.0) - 90.0) < 0.0001
    arc_ok = arc_ok and absf(arc_height(1000.0) - 300.0) < 0.0001
    var score_ok: bool = landing_points(0.0, true) == 150 and landing_points(30.0, false) == 100
    score_ok = score_ok and landing_points(31.0, true) == 40 and landing_points(56.0, false) == 40
    score_ok = score_ok and landing_points(57.0, false) == 10 and landing_points(88.0, false) == 10
    score_ok = score_ok and landing_points(89.0, true) == 0
    var wind_ok: bool = absf(wind_for_round(0) + 46.0) < 0.0001
    wind_ok = wind_ok and absf(wind_for_round(1) - 38.0) < 0.0001
    wind_ok = wind_ok and absf(wind_for_round(2) + 24.0) < 0.0001
    var grid_ok: bool = absf(bottle_pos(0).x - 192.0) < 0.0001 and absf(bottle_pos(0).y - 452.0) < 0.0001
    grid_ok = grid_ok and absf(bottle_pos(4).x - 360.0) < 0.0001 and absf(bottle_pos(4).y - 590.0) < 0.0001
    grid_ok = grid_ok and absf(bottle_pos(8).x - 528.0) < 0.0001 and absf(bottle_pos(8).y - 728.0) < 0.0001
    var ok: bool = proj_ok and arc_ok and score_ok and wind_ok and grid_ok
    return {"ok": ok, "mid_y": pm.y, "golden_points": landing_points(0.0, true), "wind1": wind_for_round(1)}

func _draw_bottle(index: int) -> void:
    var p: Vector2 = bottle_pos(index)
    var row: int = index / 3
    var s: float = 0.82 + float(row) * 0.14
    var golden: bool = index == golden_index
    var palette: Array = [Color(0.36, 0.78, 0.62), Color(0.42, 0.62, 0.95), Color(0.92, 0.48, 0.55), Color(0.62, 0.52, 0.95), Color(0.40, 0.85, 0.88), Color(0.95, 0.62, 0.40), Color(0.52, 0.88, 0.52), Color(0.88, 0.52, 0.80), Color(0.48, 0.72, 0.98)]
    var col: Color = palette[index]
    if golden:
        col = Color(0.99, 0.80, 0.32)
        circ(p + Vector2(0.0, -6.0), 62.0 * s, Color(0.99, 0.86, 0.42, 0.26 + sin(time * 5.0) * 0.09))
    circ(p + Vector2(0.0, 52.0 * s), 40.0 * s, Color(0, 0, 0, 0.25))
    rr(Rect2(p.x - 34.0 * s, p.y - 6.0 * s, 68.0 * s, 62.0 * s), col, int(16.0 * s))
    var shoulder: PackedVector2Array = PackedVector2Array([p + Vector2(-34.0 * s, -2.0 * s), p + Vector2(-13.0 * s, -34.0 * s), p + Vector2(13.0 * s, -34.0 * s), p + Vector2(34.0 * s, -2.0 * s)])
    draw_colored_polygon(shoulder, col)
    rr(Rect2(p.x - 13.0 * s, p.y - 72.0 * s, 26.0 * s, 42.0 * s), col, int(9.0 * s))
    rr(Rect2(p.x - 17.0 * s, p.y - 80.0 * s, 34.0 * s, 14.0 * s), Color(1, 1, 1, 0.55), int(6.0 * s))
    rr(Rect2(p.x - 24.0 * s, p.y + 12.0 * s, 48.0 * s, 30.0 * s), Color(0.98, 0.96, 0.90), int(8.0 * s))
    star(p + Vector2(0.0, 27.0 * s), 11.0 * s, col)
    rr(Rect2(p.x - 26.0 * s, p.y - 2.0 * s, 11.0 * s, 50.0 * s), Color(1, 1, 1, 0.35), int(5.0 * s))
    if golden:
        star(p + Vector2(0.0, -104.0 * s), 15.0, Color(0.99, 0.90, 0.48), time * 2.2)

func _draw_ring_at(p: Vector2, radius: float, col: Color) -> void:
    ring(p + Vector2(0.0, 5.0), radius, Color(0, 0, 0, 0.28), radius * 0.30)
    ring(p, radius, col, radius * 0.30)
    ring(p, radius, Color(1, 1, 1, 0.45), radius * 0.10)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.46, 0.20, 0.48), Color(0.22, 0.10, 0.32))
    for i in range(10):
        var stripe_col: Color = Color(0.92, 0.42, 0.40) if i % 2 == 0 else Color(0.98, 0.94, 0.86)
        var awning: PackedVector2Array = PackedVector2Array([Vector2(float(i) * 72.0, top_pad + 56.0), Vector2(float(i + 1) * 72.0, top_pad + 56.0), Vector2(float(i + 1) * 72.0 - 8.0, top_pad + 116.0), Vector2(float(i) * 72.0 + 8.0, top_pad + 116.0)])
        draw_colored_polygon(awning, stripe_col)
        circ(Vector2(float(i) * 72.0 + 36.0, top_pad + 116.0), 13.0, stripe_col)
    txt("CARNIVAL RING TOSS", W * 0.5, top_pad + 38.0, 42, Color.WHITE, W - 60.0)
    var cards: Array = [[Rect2(36.0, top_pad + 132.0, 200.0, 52.0), "RINGS %d" % rings_left], [Rect2(252.0, top_pad + 132.0, 216.0, 52.0), "SCORE %d/%d" % [total_score, TARGET_SCORE]], [Rect2(484.0, top_pad + 132.0, 200.0, 52.0), "ROUND %d/3" % (round_i + 1)]]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        rr(rect, Color(0.28, 0.14, 0.40, 0.97), 14)
        rr_outline(rect, Color(0.99, 0.72, 0.36, 0.65), 14, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 36.0, 27, Color.WHITE, rect.size.x - 14.0)
    var table: Rect2 = Rect2(56.0, 356.0, W - 112.0, 486.0)
    rr(Rect2(table.position.x, table.position.y + 8.0, table.size.x, table.size.y), Color(0, 0, 0, 0.38), 24)
    rr(table, Color(0.24, 0.52, 0.44), 24)
    rr(Rect2(table.position.x, table.position.y, table.size.x, 120.0), Color(0.30, 0.62, 0.52), 24)
    for row in range(3):
        var shelf_y: float = GRID_Y + float(row) * ROW_GAP + 58.0
        rr(Rect2(84.0, shelf_y, W - 168.0, 18.0), Color(0.55, 0.36, 0.20), 8)
        rr(Rect2(84.0, shelf_y, W - 168.0, 7.0), Color(0.72, 0.50, 0.30), 4)
    rr_outline(table, Color(0.99, 0.72, 0.36, 0.70), 24, 5)
    var wind: float = wind_for_round(round_i)
    draw_line(Vector2(96.0, 356.0), Vector2(96.0, 268.0), Color(0.85, 0.88, 0.94), 6.0)
    var flag_dir: float = 1.0 if wind > 0.0 else -1.0
    var flag_wave: float = sin(time * 6.0) * 7.0
    var flag: PackedVector2Array = PackedVector2Array([Vector2(96.0, 268.0), Vector2(96.0 + flag_dir * 74.0, 282.0 + flag_wave), Vector2(96.0, 300.0)])
    draw_colored_polygon(flag, Color(0.52, 0.92, 0.86))
    var wind_word: String = "WIND >>" if wind > 0.0 else "<< WIND"
    txt(wind_word, 150.0, 340.0, 24, Color(0.72, 0.98, 0.92), 190.0)
    txt("GOLD = 150", W - 150.0, 340.0, 24, Color(0.99, 0.88, 0.50), 220.0)
    for i in range(9):
        _draw_bottle(i)
    for entry2 in landed_rings:
        var landed: Dictionary = entry2
        var lpos: Vector2 = landed["pos"]
        var lcol: Color = landed["col"]
        var lr: float = 40.0 if bool(landed["hit"]) else 34.0
        _draw_ring_at(lpos, lr, lcol)
    if state == "aim":
        var landing: Vector2 = aim_pos + Vector2(wind, 0.0)
        for i in range(13):
            var t: float = float(i) / 12.0
            var dot: Vector2 = projectile_pos(LAUNCH_POS, landing, t)
            var dot_r: float = lerpf(7.0, 4.0, t)
            circ(dot, dot_r, Color(1, 1, 1, 0.35 + t * 0.45))
        ring(aim_pos, 30.0 + sin(time * 5.0) * 3.0, Color(1, 1, 1, 0.85), 4.0)
        draw_line(aim_pos + Vector2(-42.0, 0.0), aim_pos + Vector2(-16.0, 0.0), Color(1, 1, 1, 0.85), 4.0)
        draw_line(aim_pos + Vector2(16.0, 0.0), aim_pos + Vector2(42.0, 0.0), Color(1, 1, 1, 0.85), 4.0)
        draw_line(aim_pos + Vector2(0.0, -42.0), aim_pos + Vector2(0.0, -16.0), Color(1, 1, 1, 0.85), 4.0)
        draw_line(aim_pos + Vector2(0.0, 16.0), aim_pos + Vector2(0.0, 42.0), Color(1, 1, 1, 0.85), 4.0)
        ring(landing, 20.0, Color(0.99, 0.72, 0.36, 0.80), 3.5)
        txt("LANDS", landing.x, landing.y - 30.0, 20, Color(0.99, 0.80, 0.48), 110.0)
    if state == "flying":
        var rp: Vector2 = projectile_pos(fly_from, fly_to, fly_t)
        var shadow: Vector2 = fly_from.lerp(fly_to, fly_t)
        circ(shadow + Vector2(0.0, 26.0), lerpf(30.0, 18.0, fly_t), Color(0, 0, 0, 0.25))
        _draw_ring_at(rp, lerpf(52.0, 34.0, fly_t), Color(0.52, 0.92, 0.86))
    rr(Rect2(0.0, 872.0, W, H - 872.0), Color(0.36, 0.22, 0.16), 0)
    rr(Rect2(0.0, 872.0, W, 22.0), Color(0.52, 0.34, 0.22), 0)
    for i in range(6):
        draw_line(Vector2(60.0 + float(i) * 122.0, 902.0), Vector2(60.0 + float(i) * 122.0, H - 30.0), Color(0, 0, 0, 0.18), 5.0)
    txt("YOUR RINGS", 150.0, 952.0, 25, Color(1, 1, 1, 0.88), 240.0)
    for i in range(mini(rings_left, 12)):
        var stack_pos: Vector2 = Vector2(84.0 + float(i % 4) * 46.0, 1006.0 + float(i / 4) * 44.0)
        _draw_ring_at(stack_pos, 19.0, Color(0.52, 0.92, 0.86))
    circ(Vector2(LAUNCH_POS.x, LAUNCH_POS.y + 44.0), 40.0, Color(0.96, 0.76, 0.60))
    for i in range(4):
        circ(Vector2(LAUNCH_POS.x - 27.0 + float(i) * 18.0, LAUNCH_POS.y + 12.0), 11.0, Color(0.96, 0.76, 0.60))
    if state == "aim":
        _draw_ring_at(LAUNCH_POS, 46.0, Color(0.52, 0.92, 0.86))
    txt("DRAG + RELEASE", 556.0, 972.0, 26, Color(0.99, 0.88, 0.58), 270.0)
    txt("to toss", 556.0, 1012.0, 25, Color(1, 1, 1, 0.85), 200.0)
    for i in range(3):
        var cx: float = W * 0.5 + (float(i) - 1.0) * 54.0
        var col2: Color = Color(1, 1, 1, 0.28)
        if i < round_i or state == "over":
            col2 = Color(0.99, 0.86, 0.42)
        elif i == round_i:
            col2 = Color(0.52, 0.92, 0.86)
        star(Vector2(cx, H - 148.0), 15.0, col2)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 1.0
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(50.0, H - 118.0, W - 100.0, 54.0)
    rr(pill, Color(0.24, 0.11, 0.32, 0.97), 14)
    rr_outline(pill, Color(0.99, 0.72, 0.36, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "White crosshair aims, orange ring is where wind lands it."
    txt(line, W * 0.5, H - 82.0, 24, Color.WHITE, W - 132.0)

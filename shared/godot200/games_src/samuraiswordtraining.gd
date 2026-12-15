extends "res://scripts/game_base.gd"
## Samurai Sword Training - landscape swipe arcade.
## A bamboo stalk shows an arrow in one of eight directions.
## Swipe the same way before the timer ring empties. Twenty
## stalks, faster and faster; three strikes ends the lesson.

const TOTAL_STALKS: int = 20
const MAX_STRIKES: int = 3
const TOLERANCE_DEG: float = 35.0
const MIN_SWIPE: float = 60.0

var stalk_idx: int = 0
var target_dir: int = 0
var strikes: int = 0
var combo: int = 0
var best_combo: int = 0
var sliced: int = 0
var timer: float = 3.2
var timer_max: float = 3.2
var state: String = "play"
var anim_t: float = 0.0
var anim_kind: String = ""
var slash_dir: int = 0
var press_start: Vector2 = Vector2.ZERO
var pressing: bool = false
var drag_pos: Vector2 = Vector2.ZERO
var shake_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Samurai Sword Training", "tagline": "Swipe the way the arrow points!", "howto": ["A bamboo stalk shows an arrow direction.", "Swipe across the screen in that exact direction.", "Slice 20 stalks - each one gives you less time.", "Three wrong swipes or timeouts ends training!"], "bg": Color(0.16, 0.20, 0.24), "accent": Color(0.55, 0.90, 0.55), "accent2": Color(0.95, 0.45, 0.40)}

func dir_vector(dir_idx: int) -> Vector2:
    var ang: float = float(posmod(dir_idx, 8)) * PI * 0.25
    return Vector2(cos(ang), sin(ang))

func dir_name(dir_idx: int) -> String:
    var names: Array = ["EAST", "SOUTHEAST", "SOUTH", "SOUTHWEST", "WEST", "NORTHWEST", "NORTH", "NORTHEAST"]
    return str(names[posmod(dir_idx, 8)])

func direction_from_vector(v: Vector2) -> int:
    if v.length() < 0.001:
        return -1
    var steps: float = roundf(v.angle() / (PI * 0.25))
    return posmod(int(steps), 8)

func angle_diff_deg(a_deg: float, b_deg: float) -> float:
    var diff: float = fposmod(a_deg - b_deg + 180.0, 360.0) - 180.0
    return absf(diff)

func swipe_matches(v: Vector2, target: int) -> bool:
    if v.length() < MIN_SWIPE:
        return false
    var swipe_deg: float = rad_to_deg(v.angle())
    var target_deg: float = float(posmod(target, 8)) * 45.0
    return angle_diff_deg(swipe_deg, target_deg) <= TOLERANCE_DEG

func time_for_stalk(idx: int) -> float:
    return maxf(1.5, 3.2 - float(idx) * 0.085)

func slice_points(combo_now: int, time_left: float) -> int:
    return 100 + combo_now * 10 + int(time_left * 20.0)

func start_game() -> void:
    stalk_idx = 0
    strikes = 0
    combo = 0
    best_combo = 0
    sliced = 0
    state = "play"
    anim_t = 0.0
    anim_kind = ""
    pressing = false
    shake_t = 0.0
    particles = []
    _next_stalk()
    msg = "Stalk 1 of 20. Swipe the way the arrow points!"
    msg_t = 3.4
    _update_hud()

func _next_stalk() -> void:
    target_dir = rng.randi_range(0, 7)
    timer_max = time_for_stalk(stalk_idx)
    timer = timer_max
    anim_kind = ""
    anim_t = 0.0
    pressing = false
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("STALK %d/%d   SLICED %d   STRIKES %d/%d   COMBO x%d" % [mini(stalk_idx + 1, TOTAL_STALKS), TOTAL_STALKS, sliced, strikes, MAX_STRIKES, combo])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220.0, 220.0), rng.randf_range(-300.0, -40.0)), "t": 0.0, "col": col})

func _stalk_center() -> Vector2:
    return Vector2(W * 0.5, top_pad + 268.0)

func _advance() -> void:
    stalk_idx += 1
    if strikes >= MAX_STRIKES:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "THREE STRIKES - LESSON OVER AT %d SLICED" % sliced)
        _update_hud()
        return
    if stalk_idx >= TOTAL_STALKS:
        state = "over"
        _sfx("win")
        _burst(_stalk_center(), Color(0.55, 0.95, 0.55), 46)
        if ctx != null:
            ctx.add_score(400 + best_combo * 25)
            ctx.end_game(true, "MASTER OF THE BLADE - %d OF 20 SLICED!" % sliced)
        _update_hud()
        return
    state = "play"
    _next_stalk()

func _slice_success(v: Vector2) -> void:
    sliced += 1
    combo += 1
    best_combo = maxi(best_combo, combo)
    slash_dir = direction_from_vector(v)
    var points: int = slice_points(combo, timer)
    state = "anim"
    anim_kind = "slice"
    anim_t = 0.55
    _sfx("hit", 1.25)
    _sfx("good", 1.05)
    _burst(_stalk_center(), Color(0.55, 0.95, 0.55), 24)
    if ctx != null:
        ctx.add_score(points)
    msg = "Clean cut %s! Combo x%d. +%d" % [dir_name(target_dir), combo, points]
    msg_t = 2.2
    _update_hud()

func _strike(reason: String) -> void:
    strikes += 1
    combo = 0
    state = "anim"
    anim_kind = "strike"
    anim_t = 0.70
    shake_t = 0.40
    _sfx("bad", 0.85)
    _sfx("hurt", 0.9)
    msg = "%s Strike %d of %d - breathe and refocus." % [reason, strikes, MAX_STRIKES]
    msg_t = 2.6
    _update_hud()

func _evaluate_swipe(v: Vector2) -> void:
    if v.length() < MIN_SWIPE:
        msg = "Swipe longer and bolder, like a real cut!"
        msg_t = 1.8
        _sfx("tap", 0.8)
        return
    if swipe_matches(v, target_dir):
        _slice_success(v)
    else:
        var got: int = direction_from_vector(v)
        _strike("That was %s - the arrow said %s." % [dir_name(got), dir_name(target_dir)])

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if state == "play":
        timer -= delta
        if timer <= 0.0:
            timer = 0.0
            _strike("Too slow - the moment passed.")
    elif state == "anim":
        anim_t -= delta
        if anim_t <= 0.0:
            _advance()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 460.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.95:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        press_start = press_pos(event)
        drag_pos = press_start
        pressing = true
    elif event is InputEventScreenDrag and pressing:
        drag_pos = press_pos(event)
    elif is_release(event) and pressing:
        pressing = false
        var v: Vector2 = press_pos(event) - press_start
        _evaluate_swipe(v)

func smoke_exercise() -> Dictionary:
    var dirs_ok: bool = direction_from_vector(Vector2(100, 0)) == 0
    dirs_ok = dirs_ok and direction_from_vector(Vector2(100, 100)) == 1
    dirs_ok = dirs_ok and direction_from_vector(Vector2(0, 100)) == 2
    dirs_ok = dirs_ok and direction_from_vector(Vector2(-100, 100)) == 3
    dirs_ok = dirs_ok and direction_from_vector(Vector2(-100, 0)) == 4
    dirs_ok = dirs_ok and direction_from_vector(Vector2(-100, -100)) == 5
    dirs_ok = dirs_ok and direction_from_vector(Vector2(0, -100)) == 6
    dirs_ok = dirs_ok and direction_from_vector(Vector2(100, -100)) == 7
    dirs_ok = dirs_ok and direction_from_vector(Vector2.ZERO) == -1
    var vec_ok: bool = dir_vector(0).distance_to(Vector2(1, 0)) < 0.001 and dir_vector(2).distance_to(Vector2(0, 1)) < 0.001
    vec_ok = vec_ok and absf(dir_vector(1).x - 0.7071) < 0.001
    vec_ok = vec_ok and absf(dir_vector(7).y + 0.7071) < 0.001
    var diff_ok: bool = absf(angle_diff_deg(350.0, 10.0) - 20.0) < 0.001
    diff_ok = diff_ok and absf(angle_diff_deg(0.0, 180.0) - 180.0) < 0.001
    diff_ok = diff_ok and absf(angle_diff_deg(45.0, 45.0)) < 0.001
    var at_34: Vector2 = Vector2(cos(deg_to_rad(34.0)), sin(deg_to_rad(34.0))) * 120.0
    var at_36: Vector2 = Vector2(cos(deg_to_rad(36.0)), sin(deg_to_rad(36.0))) * 120.0
    var match_ok: bool = swipe_matches(at_34, 0) and not swipe_matches(at_36, 0)
    match_ok = match_ok and swipe_matches(Vector2(0, -120), 6)
    match_ok = match_ok and not swipe_matches(Vector2(30, 0), 0)
    var time_ok: bool = absf(time_for_stalk(0) - 3.2) < 0.001
    time_ok = time_ok and absf(time_for_stalk(10) - 2.35) < 0.001
    time_ok = time_ok and absf(time_for_stalk(19) - 1.585) < 0.001
    time_ok = time_ok and time_for_stalk(19) < time_for_stalk(0)
    var points_ok: bool = slice_points(1, 2.0) == 150 and slice_points(5, 0.5) == 160
    var name_ok: bool = dir_name(0) == "EAST" and dir_name(6) == "NORTH" and dir_name(9) == "SOUTHEAST"
    var ok: bool = dirs_ok and vec_ok and diff_ok and match_ok
    ok = ok and time_ok and points_ok and name_ok
    return {"ok": ok, "east": direction_from_vector(Vector2(100, 0)), "north": direction_from_vector(Vector2(0, -100)), "time19": time_for_stalk(19)}

func _draw_cards() -> void:
    var y: float = top_pad + 52.0
    var cards: Array = [
        [Rect2(56.0, y, 300.0, 46.0), "STALK %d / %d" % [mini(stalk_idx + 1, TOTAL_STALKS), TOTAL_STALKS], Color(0.20, 0.42, 0.34, 0.97)],
        [Rect2(372.0, y, 300.0, 46.0), "SWIPE %s" % dir_name(target_dir), Color(0.55, 0.30, 0.26, 0.97)],
        [Rect2(688.0, y, 260.0, 46.0), "COMBO x%d" % combo, Color(0.34, 0.26, 0.52, 0.97)],
        [Rect2(964.0, y, 260.0, 46.0), "STRIKES %d / %d" % [strikes, MAX_STRIKES], Color(0.50, 0.22, 0.30, 0.97)]
    ]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 14)
        rr(rect, col, 14)
        rr_outline(rect, Color(1, 1, 1, 0.45), 14, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 32.0, 25, Color.WHITE, rect.size.x - 20.0)

func _draw_dojo() -> void:
    var room: Rect2 = Rect2(56.0, top_pad + 112.0, W - 112.0, 396.0)
    rr(Rect2(room.position.x, room.position.y + 8.0, room.size.x, room.size.y), Color(0, 0, 0, 0.42), 26)
    rr(room, Color(0.92, 0.86, 0.72), 26)
    rr_outline(room, Color(0.45, 0.32, 0.22), 26, 5)
    for i in range(4):
        var wx: float = room.position.x + 70.0 + float(i) * 300.0
        rr(Rect2(wx, room.position.y + 28.0, 210.0, 150.0), Color(0.98, 0.95, 0.86), 8)
        rr_outline(Rect2(wx, room.position.y + 28.0, 210.0, 150.0), Color(0.55, 0.40, 0.28), 8, 4)
        draw_line(Vector2(wx + 70.0, room.position.y + 28.0), Vector2(wx + 70.0, room.position.y + 178.0), Color(0.55, 0.40, 0.28, 0.70), 3.5)
        draw_line(Vector2(wx + 140.0, room.position.y + 28.0), Vector2(wx + 140.0, room.position.y + 178.0), Color(0.55, 0.40, 0.28, 0.70), 3.5)
        draw_line(Vector2(wx, room.position.y + 103.0), Vector2(wx + 210.0, room.position.y + 103.0), Color(0.55, 0.40, 0.28, 0.70), 3.5)
    var floor_y: float = room.position.y + room.size.y - 86.0
    rr(Rect2(room.position.x + 18.0, floor_y, room.size.x - 36.0, 68.0), Color(0.78, 0.72, 0.50), 12)
    for i in range(6):
        var fx: float = room.position.x + 18.0 + float(i) * ((room.size.x - 36.0) / 6.0)
        draw_line(Vector2(fx, floor_y), Vector2(fx, floor_y + 68.0), Color(0.55, 0.50, 0.34), 4.0)
    draw_line(Vector2(room.position.x + 18.0, floor_y + 34.0), Vector2(room.position.x + room.size.x - 18.0, floor_y + 34.0), Color(0.55, 0.50, 0.34, 0.60), 3.0)
    var banner: Rect2 = Rect2(W * 0.5 - 150.0, room.position.y + 14.0, 300.0, 52.0)
    rr(banner, Color(0.72, 0.24, 0.26), 10)
    rr_outline(banner, Color(0.98, 0.85, 0.45), 10, 3)
    txt("FOCUS - BREATHE - CUT", W * 0.5, banner.position.y + 36.0, 25, Color.WHITE, 280.0)
    _draw_sensei(Vector2(210.0, floor_y - 6.0))
    _draw_rack(Vector2(W - 210.0, floor_y - 6.0))

func _draw_sensei(base: Vector2) -> void:
    var bob: float = sin(time * 2.0) * 3.0
    var hip: Vector2 = base + Vector2(0.0, -78.0 + bob)
    var robe: PackedVector2Array = PackedVector2Array([hip + Vector2(-46.0, 78.0), hip + Vector2(46.0, 78.0), hip + Vector2(28.0, -58.0), hip + Vector2(-28.0, -58.0)])
    draw_colored_polygon(robe, Color(0.22, 0.28, 0.44))
    draw_line(hip + Vector2(-24.0, -54.0), hip + Vector2(20.0, 30.0), Color(0.92, 0.90, 0.84), 7.0)
    rr(Rect2(hip.x - 34.0, hip.y + 18.0, 68.0, 16.0), Color(0.72, 0.24, 0.26), 6)
    var head: Vector2 = hip + Vector2(0.0, -88.0)
    circ(head, 27.0, Color(0.98, 0.82, 0.66))
    circ(head + Vector2(0.0, -20.0), 17.0, Color(0.30, 0.26, 0.28))
    circ(head + Vector2(0.0, -38.0), 9.0, Color(0.30, 0.26, 0.28))
    circ(head + Vector2(-9.0, -2.0), 3.5, Color(0.18, 0.14, 0.12))
    circ(head + Vector2(9.0, -2.0), 3.5, Color(0.18, 0.14, 0.12))
    draw_line(hip + Vector2(26.0, -44.0), hip + Vector2(66.0, -6.0), Color(0.22, 0.28, 0.44), 16.0)
    draw_line(hip + Vector2(62.0, -10.0), hip + Vector2(118.0, 26.0), Color(0.85, 0.88, 0.92), 6.0)
    circ(hip + Vector2(64.0, -8.0), 10.0, Color(0.98, 0.82, 0.66))

func _draw_rack(base: Vector2) -> void:
    rr(Rect2(base.x - 80.0, base.y - 118.0, 160.0, 14.0), Color(0.45, 0.32, 0.22), 6)
    rr(Rect2(base.x - 80.0, base.y - 44.0, 160.0, 14.0), Color(0.45, 0.32, 0.22), 6)
    draw_line(base + Vector2(-70.0, 0.0), base + Vector2(-70.0, -118.0), Color(0.45, 0.32, 0.22), 10.0)
    draw_line(base + Vector2(70.0, 0.0), base + Vector2(70.0, -118.0), Color(0.45, 0.32, 0.22), 10.0)
    for i in range(3):
        var sy: float = base.y - 96.0 + float(i) * 36.0
        draw_line(Vector2(base.x - 62.0, sy), Vector2(base.x + 62.0, sy - 8.0), Color(0.30, 0.26, 0.34), 9.0)
        circ(Vector2(base.x + 20.0, sy - 4.0), 9.0, Color(0.98, 0.80, 0.35))

func _draw_bamboo(c: Vector2) -> void:
    var shake: float = 0.0
    if shake_t > 0.0:
        shake = sin(time * 65.0) * 5.0 * shake_t
    var sway: float = sin(time * 1.8) * 4.0
    var top: Vector2 = c + Vector2(sway + shake, -150.0)
    var bottom: Vector2 = c + Vector2(shake, 150.0)
    if state == "anim" and anim_kind == "slice":
        var fall: float = (0.55 - anim_t) / 0.55
        var cut_dir: Vector2 = dir_vector(slash_dir)
        var upper_top: Vector2 = top + cut_dir * fall * 90.0 + Vector2(0.0, fall * fall * 70.0)
        var upper_cut: Vector2 = c + cut_dir * fall * 60.0 + Vector2(0.0, fall * fall * 40.0)
        draw_line(upper_cut, upper_top, Color(0.42, 0.78, 0.42), 34.0)
        draw_line(bottom, c, Color(0.36, 0.70, 0.38), 34.0)
        draw_line(c - cut_dir * 70.0, c + cut_dir * 70.0, Color(1, 1, 1, 0.85), 6.0)
    else:
        draw_line(bottom, top, Color(0.42, 0.78, 0.42), 34.0)
        draw_line(bottom + Vector2(-9.0, 0.0), top + Vector2(-9.0, 0.0), Color(0.62, 0.92, 0.58), 9.0)
    for i in range(5):
        var seg_y: float = c.y - 120.0 + float(i) * 60.0
        var seg_x: float = c.x + shake + sway * (150.0 - float(i) * 60.0) / 300.0
        draw_line(Vector2(seg_x - 19.0, seg_y), Vector2(seg_x + 19.0, seg_y), Color(0.26, 0.55, 0.30), 7.0)
    for i in range(6):
        var leaf_base: Vector2 = c + Vector2(shake, -130.0 + float(i) * 26.0)
        var side: float = 1.0 if i % 2 == 0 else -1.0
        var leaf_tip: Vector2 = leaf_base + Vector2(side * (64.0 + sin(time * 2.4 + float(i)) * 8.0), -26.0)
        draw_line(leaf_base, leaf_tip, Color(0.34, 0.72, 0.36), 8.0)
        circ(leaf_tip, 9.0, Color(0.45, 0.85, 0.45))
    circ(bottom + Vector2(0.0, 8.0), 46.0, Color(0.55, 0.44, 0.30))
    circ(bottom + Vector2(-30.0, 14.0), 26.0, Color(0.48, 0.38, 0.26))
    circ(bottom + Vector2(32.0, 14.0), 26.0, Color(0.48, 0.38, 0.26))

func _draw_arrow(c: Vector2) -> void:
    if state == "over":
        return
    var dir: Vector2 = dir_vector(target_dir)
    var pulse: float = 1.0 + sin(time * 6.0) * 0.06
    var start: Vector2 = c - dir * 128.0 * pulse
    var end: Vector2 = c + dir * 128.0 * pulse
    var perp: Vector2 = Vector2(-dir.y, dir.x)
    circ(c, 148.0, Color(1, 1, 1, 0.35))
    ring(c, 148.0, Color(0.72, 0.24, 0.26, 0.55), 5.0)
    draw_line(start, end, Color(0.85, 0.26, 0.28, 0.90), 17.0)
    var head: PackedVector2Array = PackedVector2Array([end + dir * 42.0, end + perp * 30.0, end - perp * 30.0])
    draw_colored_polygon(head, Color(0.85, 0.26, 0.28))
    circ(start, 13.0, Color(0.85, 0.26, 0.28))
    var frac: float = clampf(timer / timer_max, 0.0, 1.0) if timer_max > 0.0 else 0.0
    var timer_col: Color = Color(0.42, 0.85, 0.50) if frac > 0.35 else Color(0.92, 0.35, 0.30)
    draw_arc(c, 166.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 64, timer_col, 11.0, true)
    ring(c, 166.0, Color(0.45, 0.32, 0.22, 0.35), 3.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.30, 0.36, 0.42), Color(0.12, 0.16, 0.22))
    for i in range(7):
        var px: float = 100.0 + float(i) * 180.0
        var bob: float = sin(time * 2.4 + float(i) * 1.2) * 4.0
        circ(Vector2(px, top_pad - 34.0 + bob), 12.0, Color(0.98, 0.80, 0.45, 0.90))
        draw_line(Vector2(px, top_pad - 46.0 + bob), Vector2(px, top_pad - 66.0 + bob), Color(1, 1, 1, 0.55), 3.0)
    txt("SAMURAI SWORD TRAINING", W * 0.5, top_pad + 38.0, 38, Color.WHITE, W - 80.0)
    _draw_cards()
    _draw_dojo()
    var center: Vector2 = _stalk_center()
    _draw_arrow(center)
    _draw_bamboo(center)
    if pressing and state == "play":
        draw_line(press_start, drag_pos, Color(1, 1, 1, 0.85), 7.0)
        circ(drag_pos, 12.0, Color(0.98, 0.85, 0.45))
    for i in range(TOTAL_STALKS):
        var cx: float = W * 0.5 + (float(i) - 9.5) * 40.0
        var dot_col: Color = Color(1, 1, 1, 0.28)
        if i < sliced:
            dot_col = Color(0.52, 0.95, 0.58)
        elif i == stalk_idx and state != "over":
            dot_col = Color(0.98, 0.85, 0.45)
        circ(Vector2(cx, H - 132.0), 10.0, dot_col)
    for i in range(MAX_STRIKES):
        var sx: float = 130.0 + float(i) * 52.0
        var x_col: Color = Color(0.92, 0.35, 0.30) if i < strikes else Color(1, 1, 1, 0.30)
        draw_line(Vector2(sx - 13.0, H - 145.0), Vector2(sx + 13.0, H - 119.0), x_col, 7.0)
        draw_line(Vector2(sx + 13.0, H - 145.0), Vector2(sx - 13.0, H - 119.0), x_col, 7.0)
    txt("best combo x%d" % best_combo, W - 170.0, H - 122.0, 25, Color(0.92, 0.94, 1.0), 240.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.16, 0.22, 0.28, 0.97), 14)
    rr_outline(pill, Color(0.55, 0.90, 0.55, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "One breath, one cut - swipe with the arrow."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 110.0)

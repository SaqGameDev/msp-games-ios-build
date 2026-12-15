extends "res://scripts/game_base.gd"
## Hoops Streak Challenge — portrait 720x1280. Drag back (or flick up) and
## release to arc basketballs through the hoop. Swishes and streaks multiply
## the points. Beat the basket quota before the clock runs out; the hoop
## starts moving in round 3. 5 rounds.

var level: int = 1
var baskets: int = 0
var quota: int = 5
var time_left: float = 40.0
var state: String = "ready"  # ready | flying | banner
var state_t: float = 0.0
var streak: int = 0
var shots: int = 0
var ball_pos: Vector2 = Vector2(215, 1010)
var ball_vel: Vector2 = Vector2.ZERO
var ball_rot: float = 0.0
var flight_t: float = 0.0
var reset_t: float = -1.0
var touched: bool = false
var scored_shot: bool = false
var dragging: bool = false
var drag_start: Vector2 = Vector2.ZERO
var drag_cur: Vector2 = Vector2.ZERO
var net_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []  # {pos, vel, t, col}

const GRAV: float = 1500.0
const BALL_R: float = 32.0
const RIM_HALF: float = 62.0
const QUOTAS: Array = [5, 6, 7, 8, 9]
const TIMES: Array = [40.0, 40.0, 38.0, 36.0, 35.0]
const SPOT_X: Array = [215.0, 160.0, 278.0, 192.0, 318.0]

func meta() -> Dictionary:
	return {"title": "Hoops Streak Challenge", "tagline": "Find the arc. Feed the streak.",
		"howto": ["Drag back and release (or flick up) to shoot.",
			"Arc it clean through for a SWISH bonus.",
			"Consecutive baskets build a streak multiplier!",
			"Beat the basket quota before time runs out. 5 rounds."],
		"bg": Color(0.12, 0.16, 0.36), "accent": Color(0.98, 0.58, 0.20),
		"accent2": Color(0.98, 0.82, 0.28)}

func ball_start() -> Vector2:
	var sx: float = SPOT_X[shots % SPOT_X.size()]
	return Vector2(sx, H - 270.0)

func hoop_offset() -> Vector2:
	var ox: float = 0.0
	var oy: float = 0.0
	if level >= 3:
		ox = sin(time * (0.55 + float(level) * 0.15)) * (30.0 + float(level) * 9.0)
	if level >= 5:
		oy = sin(time * 1.30) * 42.0
	return Vector2(ox, oy)

func board_x() -> float:
	return W - 118.0 + hoop_offset().x

func rim_y() -> float:
	return top_pad + 332.0 + hoop_offset().y

func rim_center() -> Vector2:
	return Vector2(board_x() - 14.0 - RIM_HALF, rim_y())

func start_game() -> void:
	level = 1
	_load_round()

func _load_round() -> void:
	baskets = 0
	var q: int = QUOTAS[level - 1]
	quota = q
	var t: float = TIMES[level - 1]
	time_left = t
	streak = 0
	shots = 0
	particles = []
	msg = "Round %d: sink %d baskets in %d seconds!" % [level, quota, int(t)]
	if level == 3:
		msg = "Round 3: the hoop is on the move!"
	elif level == 5:
		msg = "Final round: the hoop bobs up and down too!"
	msg_t = 3.2
	_reset_ball()
	_update_hud()

func _reset_ball() -> void:
	state = "ready"
	ball_pos = ball_start()
	ball_vel = Vector2.ZERO
	flight_t = 0.0
	reset_t = -1.0
	touched = false
	scored_shot = false
	dragging = false

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("ROUND %d/5   BASKETS %d/%d   STREAK x%d" % [level, baskets, quota,
		mini(streak + 1, 5)])

func _launch(vel: Vector2) -> void:
	ball_vel = vel
	state = "flying"
	flight_t = 0.0
	reset_t = -1.0
	touched = false
	scored_shot = false
	dragging = false
	shots += 1
	ctx.sfx("power", 0.95)

func _drag_velocity() -> Vector2:
	var vec: Vector2 = drag_cur - drag_start
	var vel: Vector2
	if vec.y < -50.0:
		vel = vec * 3.6  # flick up
	else:
		vel = -vec * 3.6  # pull back and release
	if vel.length() > 1780.0:
		vel = vel.normalized() * 1780.0
	return vel

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-240, 240),
			rng.randf_range(-320, 10)), "t": 0.0, "col": col})

func _on_score() -> void:
	scored_shot = true
	baskets += 1
	streak += 1
	var gained: int = 100 + mini(streak - 1, 4) * 25
	if not touched:
		gained += 50
		msg = "SWISH! Nothing but net! +%d" % gained
		ctx.sfx("coin")
	else:
		msg = "Bucket! Streak x%d. +%d" % [mini(streak, 5), gained]
		ctx.sfx("good", 1.1)
	if streak >= 3:
		msg = "ON FIRE! %d in a row! +%d" % [streak, gained]
	ctx.add_score(gained)
	net_t = 0.85
	reset_t = 0.85
	msg_t = 1.5
	_burst(rim_center(), Color(0.98, 0.62, 0.20), 14)
	_burst(rim_center(), Color(1.0, 0.88, 0.35), 8)
	_update_hud()

func _on_miss() -> void:
	if streak >= 3:
		msg = "Streak snapped at %d! Shake it off." % streak
	else:
		msg = "Off the mark - higher arc, softer touch."
	streak = 0
	msg_t = 1.4
	ctx.sfx("bad", 0.9)
	reset_t = 0.45
	_update_hud()

func _round_clear() -> void:
	var bonus: int = 200 + level * 100 + int(time_left) * 10
	ctx.add_score(bonus)
	ctx.sfx("win")
	msg = "Round clear! Time bonus +%d" % bonus
	msg_t = 2.0
	state = "banner"
	state_t = 2.0

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if net_t > 0.0:
		net_t -= delta
	var kept_p: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 660.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.9:
			kept_p.append(d)
	particles = kept_p
	if state == "banner":
		# let the ball drop through the net during the celebration
		ball_vel.y += GRAV * delta
		ball_pos += ball_vel * delta
		state_t -= delta
		if state_t <= 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "HOOPS STREAK CHAMPION!")
			else:
				_load_round()
		return
	# clock (a ball already in flight gets to finish)
	if reset_t < 0.0 or state == "ready":
		time_left -= delta
	if time_left <= 0.0 and state == "ready":
		ctx.end_game(false, "OUT OF TIME IN ROUND %d" % level)
		return
	if state == "ready":
		if not dragging:
			ball_pos = ball_start() + Vector2(0, sin(time * 2.6) * 5.0)
		return
	# flying
	flight_t += delta
	if reset_t >= 0.0:
		reset_t -= delta
		if reset_t < 0.0:
			if baskets >= quota:
				_round_clear()
			elif time_left <= 0.0:
				ctx.end_game(false, "OUT OF TIME IN ROUND %d" % level)
			else:
				_reset_ball()
			return
	var steps: int = 3
	var sdt: float = delta / float(steps)
	for s in range(steps):
		var prev: Vector2 = ball_pos
		ball_vel.y += GRAV * sdt
		ball_pos += ball_vel * sdt
		ball_rot += ball_vel.x * sdt * 0.012
		var rc: Vector2 = rim_center()
		# score: crossing the rim plane downward inside the ring
		if not scored_shot and reset_t < 0.0 and ball_vel.y > 0.0 \
				and prev.y < rc.y and ball_pos.y >= rc.y \
				and ball_pos.x > rc.x - RIM_HALF + 12.0 \
				and ball_pos.x < rc.x + RIM_HALF - 12.0:
			_on_score()
		# rim tips
		for tip in [Vector2(rc.x - RIM_HALF, rc.y), Vector2(rc.x + RIM_HALF, rc.y)]:
			var tp: Vector2 = tip
			var dist: float = ball_pos.distance_to(tp)
			if dist < BALL_R + 9.0 and dist > 0.01:
				var normal: Vector2 = (ball_pos - tp) / dist
				ball_pos = tp + normal * (BALL_R + 9.0)
				var vn: float = ball_vel.dot(normal)
				if vn < 0.0:
					ball_vel = (ball_vel - normal * vn * 1.55) * 0.82
					if not touched:
						ctx.sfx("hit", 1.3)
					touched = true
		# backboard
		var board := Rect2(board_x(), rim_y() - 152.0, 22, 196)
		var closest: Vector2 = Vector2(clampf(ball_pos.x, board.position.x, board.end.x),
			clampf(ball_pos.y, board.position.y, board.end.y))
		var bd: float = ball_pos.distance_to(closest)
		if bd < BALL_R and bd > 0.01:
			var bnormal: Vector2 = (ball_pos - closest) / bd
			ball_pos = closest + bnormal * BALL_R
			var bvn: float = ball_vel.dot(bnormal)
			if bvn < 0.0:
				ball_vel = (ball_vel - bnormal * bvn * 1.6) * 0.85
				if not touched:
					ctx.sfx("tap", 0.7)
				touched = true
		# walls + floor
		if ball_pos.x < BALL_R:
			ball_pos.x = BALL_R
			ball_vel.x = absf(ball_vel.x) * 0.7
		if ball_pos.x > W - BALL_R:
			ball_pos.x = W - BALL_R
			ball_vel.x = -absf(ball_vel.x) * 0.7
		var floor_y: float = H - 118.0
		if ball_pos.y > floor_y - BALL_R:
			ball_pos.y = floor_y - BALL_R
			if absf(ball_vel.y) > 130.0:
				ctx.sfx("tap", 0.6)
			ball_vel.y = -absf(ball_vel.y) * 0.62
			ball_vel.x *= 0.82
			if reset_t < 0.0 and not scored_shot:
				_on_miss()
	# miss: dropped well below the rim without scoring
	if reset_t < 0.0 and not scored_shot and flight_t > 0.9 \
			and ball_vel.y > 0.0 and ball_pos.y > rim_y() + 170.0:
		_on_miss()
	if reset_t < 0.0 and flight_t > 3.4:
		if scored_shot:
			reset_t = 0.1
		else:
			_on_miss()

func handle_input(event: InputEvent) -> void:
	if state != "ready":
		return
	if is_press(event):
		dragging = true
		drag_start = press_pos(event)
		drag_cur = drag_start
		ctx.sfx("tap", 0.85)
	elif event is InputEventScreenDrag and dragging:
		drag_cur = press_pos(event)
	elif is_release(event) and dragging:
		drag_cur = press_pos(event)
		var vel: Vector2 = _drag_velocity()
		if vel.y < -520.0 and vel.length() > 620.0:
			_launch(vel)
		else:
			dragging = false
			msg = "Pull back further and release - give it arc!"
			msg_t = 1.5
			ctx.sfx("ui")

func smoke_exercise() -> Dictionary:
	# Launch on a computed arc straight through the rim centre and step the
	# physics until the basket registers.
	if state != "ready":
		_reset_ball()
	ball_pos = ball_start()
	var before_baskets: int = baskets
	var before_score: int = ctx.score
	var rc: Vector2 = rim_center()
	var flight: float = 1.25
	var vel: Vector2 = Vector2((rc.x - ball_pos.x) / flight,
		(rc.y - ball_pos.y - 0.5 * GRAV * flight * flight) / flight)
	_launch(vel)
	for i in range(300):
		process_game(1.0 / 60.0)
		if baskets > before_baskets:
			break
	var ok: bool = baskets > before_baskets and ctx.score > before_score
	return {"ok": ok, "baskets": baskets, "streak": streak,
		"level": level, "score": ctx.score}

# --- drawing ---
func _draw_ball(p: Vector2, r: float) -> void:
	circ(p + Vector2(4, 6), r, Color(0, 0, 0, 0.28))
	circ(p, r, Color(0.94, 0.52, 0.18))
	circ(p + Vector2(-r * 0.34, -r * 0.38), r * 0.30, Color(1.0, 0.72, 0.38, 0.8))
	var seam := Color(0.42, 0.20, 0.10)
	draw_arc(p, r * 0.98, 0, TAU, 40, seam, 3.0, true)
	var a1: Vector2 = p + Vector2(cos(ball_rot), sin(ball_rot)) * r
	var a2: Vector2 = p - Vector2(cos(ball_rot), sin(ball_rot)) * r
	draw_line(a1, a2, seam, 3.0, true)
	var b1: Vector2 = p + Vector2(cos(ball_rot + PI * 0.5), sin(ball_rot + PI * 0.5)) * r
	var b2: Vector2 = p - Vector2(cos(ball_rot + PI * 0.5), sin(ball_rot + PI * 0.5)) * r
	draw_line(b1, b2, seam, 3.0, true)
	draw_arc(p, r * 0.58, ball_rot, ball_rot + PI, 24, seam, 3.0, true)
	draw_arc(p, r * 0.58, ball_rot + PI, ball_rot + TAU, 24, seam, 3.0, true)

func _draw_shooter() -> void:
	# feet on the court, ball held at shoulder height
	var base: Vector2 = Vector2(ball_start().x - 34.0, H - 118.0)
	circ(base + Vector2(6, 6), 52, Color(0, 0, 0, 0.25))
	var hip: Vector2 = base + Vector2(0, -84)
	draw_line(hip, base + Vector2(-30, -6), Color(0.16, 0.18, 0.30), 17.0, true)
	draw_line(hip, base + Vector2(34, -6), Color(0.16, 0.18, 0.30), 17.0, true)
	rr(Rect2(base + Vector2(-52, -14), Vector2(44, 16)), Color(0.95, 0.95, 0.95), 7)
	rr(Rect2(base + Vector2(14, -14), Vector2(44, 16)), Color(0.95, 0.95, 0.95), 7)
	var chest: Vector2 = base + Vector2(6, -150)
	draw_line(hip + Vector2(0, 6), chest, Color(0.88, 0.30, 0.28), 42.0, true)
	txt("23", chest.x, chest.y + 34, 34, Color.WHITE, 70)
	var hand: Vector2 = ball_pos + Vector2(-10, 28) if state == "ready" \
		else chest + Vector2(62, -58)
	draw_line(chest + Vector2(8, 4), hand, Color(0.96, 0.76, 0.58), 14.0, true)
	draw_line(chest + Vector2(-10, 6), chest + Vector2(-50, 58), Color(0.96, 0.76, 0.58), 14.0, true)
	var head: Vector2 = base + Vector2(10, -184)
	circ(head, 25, Color(0.96, 0.76, 0.58))
	draw_arc(head + Vector2(0, -3), 25, PI * 1.02, PI * 1.98, 22,
		Color(0.14, 0.11, 0.09), 13.0, true)
	rr(Rect2(head + Vector2(-25, -16), Vector2(50, 12)), Color(0.98, 0.58, 0.20), 6)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.10, 0.14, 0.34), Color(0.20, 0.26, 0.52))
	# arena crowd
	for row in range(5):
		for i in range(30):
			var cx: float = 16.0 + float(i) * 24.0 + float(row % 2) * 11.0
			var cy: float = top_pad + 26.0 + float(row) * 30.0 \
				+ sin(time * 4.2 + float(i) * 0.8 + float(row) * 1.7) * 3.0
			var palette: Array = [Color(0.92, 0.50, 0.42), Color(0.50, 0.68, 0.95),
				Color(0.98, 0.86, 0.48), Color(0.60, 0.90, 0.62), Color(0.94, 0.94, 0.96)]
			var ccol: Color = palette[(i * 2 + row * 3) % palette.size()]
			circ(Vector2(cx, cy), 7.5, ccol)
	# spotlights
	for sx in [110.0, W - 110.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(sx, top_pad + 6),
			Vector2(sx - 150, H - 300), Vector2(sx + 190, H - 300)]),
			Color(1.0, 0.96, 0.78, 0.07))
		rr(Rect2(sx - 36, top_pad - 2, 72, 28), Color(0.22, 0.24, 0.32), 7)
		for lx in range(3):
			circ(Vector2(sx - 22 + lx * 22, top_pad + 12), 8, Color(1.0, 0.96, 0.75))
	# court floor
	var floor_y: float = H - 118.0
	draw_rect(Rect2(0, floor_y, W, 118), Color(0.82, 0.60, 0.36))
	for i in range(9):
		draw_line(Vector2(float(i) * 90.0, floor_y), Vector2(float(i) * 90.0 - 26, H),
			Color(0.70, 0.49, 0.28), 4.0)
	draw_line(Vector2(0, floor_y), Vector2(W, floor_y), Color(0.95, 0.85, 0.65), 5.0)
	draw_arc(Vector2(rim_center().x, floor_y + 6), 150, PI * 1.08, PI * 1.92, 44,
		Color(1, 1, 1, 0.75), 5.0, true)
	rr(Rect2(board_x() - 196, floor_y, 196, 118), Color(0.30, 0.45, 0.85, 0.55), 2)
	# hoop: support arm, glass board, rim, net
	var bx: float = board_x()
	var ry: float = rim_y()
	var rc: Vector2 = rim_center()
	draw_line(Vector2(W + 6, ry - 196), Vector2(bx + 20, ry - 128),
		Color(0.35, 0.38, 0.46), 17.0, true)
	draw_line(Vector2(W + 6, ry - 60), Vector2(bx + 20, ry - 44),
		Color(0.35, 0.38, 0.46), 13.0, true)
	rr(Rect2(bx, ry - 152, 22, 196), Color(0.78, 0.90, 1.0, 0.55), 5)
	rr_outline(Rect2(bx, ry - 152, 22, 196), Color.WHITE, 5, 5)
	rr_outline(Rect2(bx - 3, ry - 74, 8, 62), Color(0.94, 0.45, 0.20), 3, 5)
	# net (sways after a score)
	var sway: float = sin(net_t * 18.0) * 9.0 * net_t if net_t > 0.0 else 0.0
	var net_bot_y: float = ry + 88.0
	for i in range(6):
		var fx: float = rc.x - RIM_HALF + float(i) * (RIM_HALF * 2.0 / 5.0)
		var tx: float = rc.x - 30.0 + float(i) * 12.0 + sway
		draw_line(Vector2(fx, ry + 4), Vector2(tx, net_bot_y), Color(1, 1, 1, 0.85), 3.0)
		if i < 5:
			var fx2: float = rc.x - RIM_HALF + float(i + 1) * (RIM_HALF * 2.0 / 5.0)
			draw_line(Vector2(fx, ry + 4),
				Vector2(rc.x - 30.0 + float(i + 1) * 12.0 + sway, net_bot_y),
				Color(1, 1, 1, 0.45), 2.0)
			draw_line(Vector2(fx2, ry + 4), Vector2(tx, net_bot_y),
				Color(1, 1, 1, 0.45), 2.0)
	draw_line(Vector2(rc.x - 32 + sway, net_bot_y), Vector2(rc.x + 32 + sway, net_bot_y),
		Color(1, 1, 1, 0.85), 3.0)
	# rim
	draw_line(Vector2(rc.x - RIM_HALF, ry), Vector2(bx, ry), Color(0.94, 0.45, 0.16), 9.0, true)
	circ(Vector2(rc.x - RIM_HALF, ry), 9, Color(0.94, 0.45, 0.16))
	# trajectory preview while dragging
	if state == "ready" and dragging:
		var vel: Vector2 = _drag_velocity()
		if vel.y < -300.0:
			var p: Vector2 = ball_pos
			var v: Vector2 = vel
			for i in range(22):
				v.y += GRAV * 0.052
				p += v * 0.052
				var a: float = 0.88 - float(i) * 0.036
				circ(p, 7.0 - float(i) * 0.2, Color(1.0, 0.88, 0.40, a))
	_draw_shooter()
	_draw_ball(ball_pos, BALL_R)
	# timer bar
	var tbar := Rect2(60, top_pad + 168, W - 120, 22)
	rr(tbar, Color(0, 0, 0, 0.45), 11)
	var tmax: float = TIMES[level - 1]
	var tfrac: float = clampf(time_left / tmax, 0.0, 1.0)
	var tcol: Color = Color(0.45, 0.92, 0.52) if time_left > 10.0 else Color(0.96, 0.40, 0.32)
	if time_left <= 10.0 and int(time * 3.0) % 2 == 0:
		tcol = Color(1.0, 0.75, 0.30)
	rr(Rect2(tbar.position + Vector2(3, 3), Vector2((tbar.size.x - 6) * tfrac, 16)), tcol, 8)
	txt("%d" % maxi(0, int(ceil(time_left))), W * 0.5, top_pad + 188, 30,
		Color(0.10, 0.16, 0.30), 120)
	# basket quota pips
	for i in range(quota):
		var px: float = W * 0.5 + (float(i) - float(quota - 1) * 0.5) * 46.0
		var pcol: Color = Color(0.98, 0.58, 0.20) if i < baskets else Color(1, 1, 1, 0.30)
		circ(Vector2(px, top_pad + 224), 16, Color(0, 0, 0, 0.35))
		circ(Vector2(px, top_pad + 224), 13, pcol)
		draw_line(Vector2(px - 13, top_pad + 224), Vector2(px + 13, top_pad + 224),
			Color(0.42, 0.20, 0.10, 0.7), 2.5)
	# streak flames
	if streak >= 2:
		var flame_y: float = H - 330.0
		txt("STREAK x%d" % mini(streak, 5), 118, flame_y, 32,
			Color(1.0, 0.62, 0.22), 220)
		for i in range(mini(streak, 5)):
			var fp: Vector2 = Vector2(52 + i * 34, flame_y + 34 + sin(time * 6.0 + float(i)) * 4.0)
			draw_colored_polygon(PackedVector2Array([fp + Vector2(0, -24),
				fp + Vector2(13, 8), fp + Vector2(-13, 8)]), Color(0.98, 0.52, 0.16))
			draw_colored_polygon(PackedVector2Array([fp + Vector2(0, -12),
				fp + Vector2(7, 8), fp + Vector2(-7, 8)]), Color(1.0, 0.85, 0.35))
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.9
		star(pos, 12.0 * a + 3.0, Color(col.r, col.g, col.b, a))
	# message / hint pill
	var pill := Rect2(80, H - 70, W - 160, 54)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.14, 0.20, 0.42, 0.95), 18)
		txt(msg, W * 0.5, H - 35, 27, Color.WHITE, W - 180)
	elif state == "ready":
		rr(pill, Color(0, 0, 0, 0.40), 18)
		txt("Drag back, aim the arc, release to shoot!", W * 0.5, H - 35, 27,
			Color(1, 1, 1, 0.95), W - 180)
	if state == "banner":
		txt("ROUND CLEAR!", W * 0.5, H * 0.52, 64, Color(0.55, 1.0, 0.60), 640)

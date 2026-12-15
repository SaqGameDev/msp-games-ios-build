extends "res://scripts/game_base.gd"
## Archery Meadow Trials — portrait 720x1280. Pull back and release to loose
## arrows at a ringed target. The wind changes every shot: read the flag,
## the grass and the clouds, then aim off to compensate. 5 rounds, 6 arrows
## each; hit the round quota to advance. The target starts moving in round 3.

var level: int = 1
var arrows_left: int = 6
var round_points: int = 0
var quota: int = 30
var state: String = "aim"  # aim | flying | resolve | banner
var state_t: float = 0.0
var wind: float = 3.0
var target_base: Vector2 = Vector2(360, 420)
var target_c: Vector2 = Vector2(360, 420)
var target_r: float = 158.0
var dragging: bool = false
var drag_start: Vector2 = Vector2.ZERO
var drag_cur: Vector2 = Vector2.ZERO
var arrow_pos: Vector2 = Vector2.ZERO
var arrow_vel: Vector2 = Vector2.ZERO
var arrow_min_dist: float = 9999.0
var stuck: Array = []  # Vector2 offsets from target centre
var last_points: int = 0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []  # {pos, vel, t, col}

const GRAV: float = 520.0
const WIND_ACCEL: float = 22.0
const ARROWS_PER_ROUND: int = 6

func meta() -> Dictionary:
	return {"title": "Archery Meadow Trials", "tagline": "Read the wind. Trust the bow.",
		"howto": ["Press, pull DOWN to draw the bow, release to loose.",
			"Wind pushes your arrow sideways - aim off to compensate!",
			"Rings score 10 / 8 / 6 / 4 / 2. Bullseye earns a bonus.",
			"6 arrows per round. Beat the quota across 5 rounds."],
		"bg": Color(0.45, 0.72, 0.92), "accent": Color(0.98, 0.80, 0.25),
		"accent2": Color(0.35, 0.80, 0.45)}

func bow_pos() -> Vector2:
	return Vector2(W * 0.5, H - 205.0)

func start_game() -> void:
	level = 1
	_load_round()

func _load_round() -> void:
	arrows_left = ARROWS_PER_ROUND
	round_points = 0
	quota = 24 + level * 4
	target_r = 168.0 - float(level) * 9.0
	target_base = Vector2(W * 0.5, top_pad + 302.0)
	target_c = target_base
	stuck = []
	particles = []
	dragging = false
	msg = "Round %d: score %d+ with %d arrows!" % [level, quota, ARROWS_PER_ROUND]
	if level == 3:
		msg = "Round 3: the target starts moving!"
	elif level == 5:
		msg = "Final round: strong wind, moving target!"
	msg_t = 3.2
	_new_shot()
	_update_hud()

func _new_shot() -> void:
	state = "aim"
	last_points = 0
	var wind_max: float = 3.0 + float(level) * 2.0
	wind = rng.randf_range(-wind_max, wind_max)
	if absf(wind) < 1.5:
		var sgn: float = 1.0 if wind >= 0.0 else -1.0
		wind = sgn * rng.randf_range(1.5, 2.6)
	_update_hud()

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("ROUND %d/5   ARROWS %d   %d/%d PTS" % [level, arrows_left, round_points, quota])

func _aim_velocity() -> Vector2:
	var pull: Vector2 = drag_start - drag_cur
	var power: float = clampf((pull.length() - 80.0) / 300.0, 0.0, 1.0)
	var speed: float = lerpf(620.0, 1420.0, power)
	if pull.length() < 4.0:
		return Vector2.ZERO
	return pull.normalized() * speed

func _power_frac() -> float:
	var pull: Vector2 = drag_start - drag_cur
	return clampf((pull.length() - 80.0) / 300.0, 0.0, 1.0)

func _fire(vel: Vector2) -> void:
	arrow_pos = bow_pos() + Vector2(0, -46)
	arrow_vel = vel
	arrow_min_dist = 9999.0
	arrows_left = maxi(0, arrows_left - 1)
	state = "flying"
	dragging = false
	ctx.sfx("power", 0.9)
	_update_hud()

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-230, 230),
			rng.randf_range(-300, 30)), "t": 0.0, "col": col})

func _stick() -> void:
	var ratio: float = arrow_min_dist / target_r
	var points: int = 2
	if ratio <= 0.20:
		points = 10
	elif ratio <= 0.40:
		points = 8
	elif ratio <= 0.60:
		points = 6
	elif ratio <= 0.80:
		points = 4
	last_points = points
	round_points += points
	var gained: int = points * 10
	if points == 10:
		gained += 50
		msg = "BULLSEYE! 10 points + bonus!"
		ctx.sfx("coin")
		_burst(arrow_pos, Color(1.0, 0.85, 0.30), 18)
	elif points >= 8:
		msg = "Superb! %d points in the red!" % points
		ctx.sfx("good", 1.15)
		_burst(arrow_pos, Color(0.95, 0.40, 0.35), 10)
	elif points >= 6:
		msg = "Solid hit - %d points." % points
		ctx.sfx("good")
		_burst(arrow_pos, Color(0.40, 0.65, 0.98), 7)
	else:
		msg = "On the target - %d points. Adjust for wind!" % points
		ctx.sfx("tap")
	ctx.add_score(gained)
	stuck.append(arrow_pos - target_c)
	msg_t = 1.6
	state = "resolve"
	state_t = 1.15
	_update_hud()

func _miss() -> void:
	last_points = 0
	var side: String = "right" if wind > 0.0 else "left"
	msg = "Missed! The wind pushed it %s - aim the other way." % side
	msg_t = 1.8
	ctx.sfx("bad")
	state = "resolve"
	state_t = 1.15
	_update_hud()

func _round_over() -> void:
	if round_points >= quota:
		var bonus: int = 200 + level * 100 + round_points * 5
		ctx.add_score(bonus)
		ctx.sfx("win")
		msg = "Round clear! %d pts. Bonus +%d" % [round_points, bonus]
		msg_t = 2.0
		state = "banner"
		state_t = 2.0
	else:
		ctx.end_game(false, "QUOTA MISSED IN ROUND %d" % level)

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	var kept_p: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 620.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.9:
			kept_p.append(d)
	particles = kept_p
	# target movement from round 3
	var amp: float = 0.0
	if level >= 3:
		amp = 55.0 + float(level) * 16.0
	var sway: float = sin(time * (0.65 + float(level) * 0.13)) * amp
	var bob: float = 0.0
	if level >= 5:
		bob = sin(time * 1.65) * 38.0
	target_c = target_base + Vector2(sway, bob)
	if state == "banner":
		state_t -= delta
		if state_t <= 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "MEADOW ARCHERY CHAMPION!")
			else:
				_load_round()
		return
	if state == "resolve":
		state_t -= delta
		if state_t <= 0.0:
			if arrows_left > 0:
				_new_shot()
			else:
				_round_over()
		return
	if state == "flying":
		var steps: int = 3
		var sdt: float = delta / float(steps)
		for s in range(steps):
			if state != "flying":
				break
			arrow_vel.y += GRAV * sdt
			arrow_vel.x += wind * WIND_ACCEL * sdt
			arrow_pos += arrow_vel * sdt
			var dist: float = arrow_pos.distance_to(target_c)
			if dist < arrow_min_dist:
				arrow_min_dist = dist
			var past_closest: bool = arrow_vel.dot(arrow_pos - target_c) > 0.0
			if arrow_min_dist <= target_r and dist <= target_r and past_closest:
				_stick()
			elif arrow_pos.y < target_c.y - target_r - 90.0 or arrow_pos.x < -40.0 \
					or arrow_pos.x > W + 40.0 or arrow_pos.y > H - 110.0:
				_miss()

func handle_input(event: InputEvent) -> void:
	if state != "aim":
		return
	if is_press(event):
		dragging = true
		drag_start = press_pos(event)
		drag_cur = drag_start
		ctx.sfx("tap", 0.8)
	elif event is InputEventScreenDrag and dragging:
		drag_cur = press_pos(event)
	elif is_release(event) and dragging:
		drag_cur = press_pos(event)
		var pull: Vector2 = drag_start - drag_cur
		if pull.y < -55.0 and pull.length() > 95.0:
			_fire(_aim_velocity())
		else:
			dragging = false
			msg = "Pull DOWN further to draw the bow, then release!"
			msg_t = 1.6
			ctx.sfx("ui")

func smoke_exercise() -> Dictionary:
	# Loose one arrow on a computed line that compensates gravity and wind,
	# then step the simulation until it sticks and verify the score moved.
	if state != "aim":
		state = "aim"
		arrows_left = maxi(arrows_left, 1)
	var before_score: int = ctx.score
	var start: Vector2 = bow_pos() + Vector2(0, -46)
	var flight_t: float = 0.72
	var vel: Vector2 = Vector2(
		(target_c.x - start.x) / flight_t - 0.5 * wind * WIND_ACCEL * flight_t,
		(target_c.y - start.y) / flight_t - 0.5 * GRAV * flight_t)
	_fire(vel)
	for i in range(240):
		process_game(1.0 / 60.0)
		if state == "resolve" or state == "banner":
			break
	var ok: bool = last_points > 0 and ctx.score > before_score
	return {"ok": ok, "points": last_points, "wind": wind,
		"arrows_left": arrows_left, "level": level, "score": ctx.score}

# --- drawing ---
func _draw_cloud(p: Vector2, s: float) -> void:
	var col := Color(1, 1, 1, 0.92)
	circ(p, 34.0 * s, col)
	circ(p + Vector2(38, 8) * s, 26.0 * s, col)
	circ(p + Vector2(-38, 10) * s, 24.0 * s, col)
	rr(Rect2(p + Vector2(-52, 2) * s, Vector2(104, 26) * s), col, 13)

func _draw_tree(p: Vector2, s: float) -> void:
	rr(Rect2(p + Vector2(-7, 0) * s, Vector2(14, 64) * s), Color(0.42, 0.28, 0.16), 6)
	circ(p + Vector2(0, -38) * s, 46.0 * s, Color(0.22, 0.52, 0.28))
	circ(p + Vector2(-34, -12) * s, 32.0 * s, Color(0.28, 0.62, 0.33))
	circ(p + Vector2(34, -12) * s, 32.0 * s, Color(0.28, 0.62, 0.33))
	circ(p + Vector2(-14, -52) * s, 7.0 * s, Color(0.92, 0.35, 0.30))
	circ(p + Vector2(18, -30) * s, 7.0 * s, Color(0.92, 0.35, 0.30))
	circ(p + Vector2(2, -14) * s, 7.0 * s, Color(0.92, 0.35, 0.30))

func _draw_arrow_at(p: Vector2, dir: Vector2, length: float) -> void:
	var tail: Vector2 = p - dir * length
	draw_line(tail, p, Color(0.55, 0.38, 0.20), 5.0, true)
	var side: Vector2 = Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([p + dir * 14.0,
		p + side * 7.0, p - side * 7.0]), Color(0.80, 0.83, 0.88))
	draw_colored_polygon(PackedVector2Array([tail, tail - dir * 16.0 + side * 11.0,
		tail - dir * 4.0]), Color(0.92, 0.32, 0.28))
	draw_colored_polygon(PackedVector2Array([tail, tail - dir * 16.0 - side * 11.0,
		tail - dir * 4.0]), Color(0.98, 0.85, 0.35))

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.42, 0.70, 0.94), Color(0.78, 0.90, 0.98))
	# sun + drifting clouds (drift speed shows the wind too)
	circ(Vector2(W - 92, top_pad + 78), 44, Color(1.0, 0.88, 0.40))
	circ(Vector2(W - 92, top_pad + 78), 58, Color(1.0, 0.88, 0.40, 0.25))
	for i in range(4):
		var cx: float = fposmod(float(i) * 270.0 + time * (10.0 + wind * 5.0), W + 260.0) - 130.0
		var cy: float = top_pad + 60.0 + float(i % 2) * 74.0
		_draw_cloud(Vector2(cx, cy), 0.85 + float(i % 3) * 0.16)
	# rolling hills
	circ(Vector2(-90, H - 330), 330, Color(0.46, 0.74, 0.42))
	circ(Vector2(W + 110, H - 300), 360, Color(0.40, 0.69, 0.39))
	circ(Vector2(W * 0.5, H - 190), 430, Color(0.52, 0.79, 0.44))
	draw_rect(Rect2(0, H - 210, W, 210), Color(0.52, 0.79, 0.44))
	_draw_tree(Vector2(72, H - 330), 1.05)
	_draw_tree(Vector2(W - 66, H - 370), 1.25)
	_draw_tree(Vector2(W - 130, H - 250), 0.8)
	# flowers
	for i in range(46):
		var fx: float = fposmod(float(i) * 97.31, W)
		var fy: float = H - 190.0 + fposmod(float(i) * 53.77, 165.0)
		var fcol: Color = Color(0.98, 0.80, 0.30) if i % 3 == 0 else Color(0.96, 0.55, 0.75)
		circ(Vector2(fx, fy), 4.5, fcol)
	# grass blades leaning with the wind
	for i in range(80):
		var gx: float = fposmod(float(i) * 61.73, W)
		var gy: float = H - 24.0 - fposmod(float(i) * 37.19, 170.0)
		var lean: float = wind * 2.4 + sin(time * 2.2 + float(i)) * 3.0
		draw_line(Vector2(gx, gy), Vector2(gx + lean, gy - 26.0),
			Color(0.30, 0.62, 0.30), 3.5, true)
	# wind flag on a pole, left of the target
	var pole_top := Vector2(86, top_pad + 190)
	draw_line(pole_top, pole_top + Vector2(0, 190), Color(0.45, 0.32, 0.20), 7.0, true)
	var flag_dir: float = 1.0 if wind >= 0.0 else -1.0
	var flag_len: float = 34.0 + absf(wind) * 7.5
	var flutter: float = sin(time * 7.0) * (3.0 + absf(wind))
	draw_colored_polygon(PackedVector2Array([pole_top,
		pole_top + Vector2(flag_dir * flag_len, 13.0 + flutter),
		pole_top + Vector2(0, 30)]), Color(0.92, 0.32, 0.28))
	circ(pole_top, 7, Color(0.98, 0.82, 0.30))
	# target stand + shadow
	var ground_y: float = target_c.y + target_r + 118.0
	circ(Vector2(target_c.x, ground_y + 16), target_r * 0.55, Color(0, 0, 0, 0.10))
	draw_line(target_c + Vector2(-target_r * 0.55, target_r * 0.55),
		Vector2(target_c.x - target_r * 0.85, ground_y), Color(0.48, 0.34, 0.20), 13.0, true)
	draw_line(target_c + Vector2(target_r * 0.55, target_r * 0.55),
		Vector2(target_c.x + target_r * 0.85, ground_y), Color(0.48, 0.34, 0.20), 13.0, true)
	draw_line(Vector2(target_c.x - target_r * 0.85, ground_y),
		Vector2(target_c.x + target_r * 0.85, ground_y), Color(0.48, 0.34, 0.20), 10.0, true)
	# rings: white 2, black 4, blue 6, red 8, gold 10
	circ(target_c, target_r + 7.0, Color(0.35, 0.24, 0.14))
	circ(target_c, target_r, Color(0.97, 0.96, 0.92))
	circ(target_c, target_r * 0.80, Color(0.16, 0.16, 0.20))
	circ(target_c, target_r * 0.60, Color(0.25, 0.52, 0.92))
	circ(target_c, target_r * 0.40, Color(0.90, 0.30, 0.28))
	circ(target_c, target_r * 0.20, Color(0.98, 0.80, 0.22))
	circ(target_c, 7, Color(0.85, 0.55, 0.10))
	ring(target_c, target_r, Color(0, 0, 0, 0.25), 3.0)
	# stuck arrows ride along with a moving target
	for off_v in stuck:
		var off: Vector2 = off_v
		_draw_arrow_at(target_c + off, Vector2(0.18, -0.98).normalized(), 62.0)
	# trajectory preview (gravity only - wind is your problem!)
	if state == "aim" and dragging:
		var vel: Vector2 = _aim_velocity()
		if vel.length() > 200.0:
			var p: Vector2 = bow_pos() + Vector2(0, -46)
			var v: Vector2 = vel
			for i in range(20):
				v.y += GRAV * 0.055
				p += v * 0.055
				var a: float = 0.85 - float(i) * 0.035
				circ(p, 6.5 - float(i) * 0.18, Color(1, 1, 1, a))
	# archer + bow
	var bp: Vector2 = bow_pos()
	circ(bp + Vector2(-58, 96), 40, Color(0, 0, 0, 0.12))
	var hip: Vector2 = bp + Vector2(-58, 38)
	draw_line(hip, hip + Vector2(-24, 62), Color(0.36, 0.26, 0.18), 15.0, true)
	draw_line(hip, hip + Vector2(22, 62), Color(0.36, 0.26, 0.18), 15.0, true)
	rr(Rect2(hip + Vector2(-27, -58), Vector2(54, 100)), Color(0.24, 0.58, 0.34), 16)
	rr(Rect2(hip + Vector2(-27, 8), Vector2(54, 14)), Color(0.48, 0.32, 0.18), 6)
	circ(hip + Vector2(0, -84), 27, Color(0.96, 0.76, 0.58))
	draw_arc(hip + Vector2(0, -88), 29, PI * 1.02, PI * 1.98, 24,
		Color(0.30, 0.62, 0.30), 15.0, true)
	draw_colored_polygon(PackedVector2Array([hip + Vector2(16, -106),
		hip + Vector2(44, -128), hip + Vector2(24, -92)]), Color(0.92, 0.32, 0.28))
	circ(hip + Vector2(10, -84), 3.5, Color(0.15, 0.12, 0.10))
	# bow arm reaching to the bow, draw arm to the string
	var grip: Vector2 = bp + Vector2(0, -46)
	draw_line(hip + Vector2(18, -42), grip, Color(0.96, 0.76, 0.58), 13.0, true)
	var nock: Vector2 = grip + Vector2(0, 34)
	if dragging and state == "aim":
		var pull: Vector2 = drag_start - drag_cur
		nock = grip - pull.normalized() * clampf(pull.length() * 0.32, 0.0, 86.0) \
			if pull.length() > 4.0 else grip + Vector2(0, 34)
	draw_line(hip + Vector2(14, -36), nock, Color(0.96, 0.76, 0.58), 13.0, true)
	# bow limbs + string
	var bow_top: Vector2 = grip + Vector2(14, -89)
	var bow_bot: Vector2 = grip + Vector2(14, 89)
	draw_arc(grip + Vector2(-16, 0), 94, -1.25, 1.25, 32, Color(0.50, 0.34, 0.18), 9.0, true)
	draw_line(bow_top, nock, Color(0.95, 0.95, 0.92), 3.0, true)
	draw_line(bow_bot, nock, Color(0.95, 0.95, 0.92), 3.0, true)
	if state == "aim":
		var aim_dir: Vector2 = Vector2(0, -1)
		if dragging:
			var vel2: Vector2 = _aim_velocity()
			if vel2.length() > 10.0:
				aim_dir = vel2.normalized()
		_draw_arrow_at(grip + aim_dir * 52.0, aim_dir, 96.0)
	if state == "flying":
		_draw_arrow_at(arrow_pos, arrow_vel.normalized(), 74.0)
	# power bar while drawing
	if state == "aim" and dragging:
		var bar := Rect2(W - 64, H - 470, 30, 300)
		rr(bar, Color(0, 0, 0, 0.40), 14)
		var frac: float = _power_frac()
		var fill_h: float = bar.size.y * frac
		var pcol: Color = Color(0.40, 0.85, 0.45).lerp(Color(0.95, 0.35, 0.28), frac)
		rr(Rect2(bar.position + Vector2(4, bar.size.y - fill_h + 4),
			Vector2(bar.size.x - 8, maxf(fill_h - 8.0, 2.0))), pcol, 10)
		txt("POWER", bar.get_center().x, bar.position.y - 16, 24, Color.WHITE, 110)
	# wind pill
	var wind_side: String = "RIGHT" if wind > 0.0 else "LEFT"
	var wind_pill := Rect2(W * 0.5 - 168, top_pad + 14, 336, 54)
	rr(wind_pill, Color(0.10, 0.20, 0.34, 0.88), 18)
	var arrows_txt: String = ">>>" if wind > 0.0 else "<<<"
	txt("WIND %s %d %s" % [wind_side, int(round(absf(wind))), arrows_txt],
		W * 0.5, top_pad + 51, 30, Color(0.75, 0.92, 1.0), 330)
	# remaining arrows as little icons
	for i in range(ARROWS_PER_ROUND):
		var ix: float = 52.0 + float(i) * 40.0
		var icol: Color = Color(0.98, 0.82, 0.30) if i < arrows_left else Color(1, 1, 1, 0.28)
		draw_line(Vector2(ix, H - 66), Vector2(ix + 16, H - 98), icol, 5.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(ix + 16, H - 98),
			Vector2(ix + 4, H - 92), Vector2(ix + 12, H - 82)]), icol)
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.9
		star(pos, 11.0 * a + 3.0, Color(col.r, col.g, col.b, a))
	# message / hint pill
	var pill := Rect2(90, H - 64, W - 180, 52)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.12, 0.26, 0.16, 0.94), 18)
		txt(msg, W * 0.5, H - 30, 26, Color.WHITE, W - 200)
	elif state == "aim":
		rr(pill, Color(0, 0, 0, 0.38), 18)
		txt("Pull down, aim off for the wind, release!", W * 0.5, H - 30, 26,
			Color(1, 1, 1, 0.95), W - 200)
	if state == "banner":
		txt("ROUND CLEAR!", W * 0.5, H * 0.52, 64, Color(0.45, 1.0, 0.55), 640)

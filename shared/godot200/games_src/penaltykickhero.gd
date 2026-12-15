extends "res://scripts/game_base.gd"
## Penalty Kick Hero — landscape 1280x720. Aim your penalty into the corners,
## but read the goalkeeper first: he leans toward his dive and shows high or
## low hands. Later rounds he fakes the lean more often and dives faster.
## 5 rounds of 6 kicks; reach the goals quota to advance.

var level: int = 1
var kicks_left: int = 6
var goals: int = 0
var quota: int = 3
var state: String = "aim"  # aim | flying | resolve | banner
var state_t: float = 0.0
var keeper_col: int = 0       # planned dive: -1 left, 0 centre, 1 right
var keeper_high: bool = false
var lean_col: int = 0         # the tell the player sees
var tell_high: bool = false
var keeper_pos: Vector2 = Vector2(640, 396)
var ball_pos: Vector2 = Vector2(640, 632)
var ball_t: float = 0.0
var ball_dur: float = 0.6
var shot_target: Vector2 = Vector2.ZERO
var shot_power: float = 0.5
var aiming: bool = false
var aim_pos: Vector2 = Vector2(640, 280)
var hold_t: float = 0.0
var last_result: String = ""
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []  # {pos, vel, t, col}
var net_t: float = 0.0

const KICKS_PER_ROUND: int = 6
const QUOTAS: Array = [3, 3, 4, 4, 4]

func meta() -> Dictionary:
	return {"title": "Penalty Kick Hero", "tagline": "Read the keeper. Pick a corner.",
		"howto": ["Drag to aim inside the goal, hold to charge power.",
			"Release to shoot. Corners score bonus points!",
			"The keeper leans toward his dive - shoot the other way.",
			"6 kicks per round. Beat the quota across 5 rounds."],
		"bg": Color(0.14, 0.34, 0.24), "accent": Color(0.98, 0.80, 0.25),
		"accent2": Color(0.92, 0.35, 0.32)}

func goal_rect() -> Rect2:
	return Rect2(W * 0.5 - 330.0, top_pad + 48.0, 660.0, 298.0)

func keeper_home() -> Vector2:
	return Vector2(W * 0.5, goal_rect().end.y - 42.0)

func ball_spot() -> Vector2:
	return Vector2(W * 0.5, H - 88.0)

func start_game() -> void:
	level = 1
	_load_round()

func _load_round() -> void:
	kicks_left = KICKS_PER_ROUND
	goals = 0
	var q: int = QUOTAS[level - 1]
	quota = q
	particles = []
	msg = "Round %d: score %d of %d penalties!" % [level, quota, KICKS_PER_ROUND]
	if level == 3:
		msg = "Round 3: the keeper fakes his lean more now!"
	elif level == 5:
		msg = "Final round: fastest keeper, sneakiest fakes!"
	msg_t = 3.2
	_new_kick()
	_update_hud()

func _new_kick() -> void:
	state = "aim"
	aiming = false
	hold_t = 0.0
	ball_pos = ball_spot()
	keeper_pos = keeper_home()
	keeper_col = rng.randi_range(-1, 1)
	keeper_high = rng.randf() < 0.45
	# the tell: usually honest, less so in later rounds
	var honest: float = 0.94 - float(level) * 0.075
	if rng.randf() < honest:
		lean_col = keeper_col
		tell_high = keeper_high
	else:
		lean_col = rng.randi_range(-1, 1)
		tell_high = rng.randf() < 0.5
	_update_hud()

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("ROUND %d/5   KICKS %d   GOALS %d/%d" % [level, kicks_left, goals, quota])

func _power_now() -> float:
	return pingpong(hold_t * 0.85, 1.0)

func _shoot(target: Vector2, power: float) -> void:
	shot_target = target
	shot_power = power
	if power > 0.82:
		var spread: float = (power - 0.82) * 240.0
		shot_target += Vector2(rng.randf_range(-spread, spread),
			rng.randf_range(-spread * 0.7, spread * 0.7))
	ball_t = 0.0
	ball_dur = lerpf(0.74, 0.44, power)
	kicks_left = maxi(0, kicks_left - 1)
	state = "flying"
	aiming = false
	ctx.sfx("hit", 0.9 + power * 0.4)
	_update_hud()

func _glove_pos() -> Vector2:
	var gy: float = -78.0 if keeper_high else -6.0
	return keeper_pos + Vector2(float(keeper_col) * 38.0, gy)

func _dive_target() -> Vector2:
	var g: Rect2 = goal_rect()
	var dx: float = W * 0.5 + float(keeper_col) * 218.0
	var dy: float = g.position.y + 108.0 if keeper_high else g.end.y - 66.0
	return Vector2(dx, dy)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-260, 260),
			rng.randf_range(-320, 20)), "t": 0.0, "col": col})

func _resolve_shot() -> void:
	var g: Rect2 = goal_rect()
	var t: Vector2 = shot_target
	var inside: bool = g.has_point(t)
	var edge_dist: float = minf(minf(t.x - g.position.x, g.end.x - t.x),
		minf(t.y - g.position.y, g.end.y - t.y))
	if not inside:
		if edge_dist > -26.0:
			last_result = "post"
			msg = "OFF THE POST! So close - aim a touch inside."
			ctx.sfx("hit", 1.5)
			_burst(t, Color(1, 1, 1), 8)
		else:
			last_result = "miss"
			msg = "WIDE! Keep it inside the posts."
			ctx.sfx("bad")
	elif edge_dist < 17.0 and rng.randf() < 0.42:
		last_result = "post"
		msg = "CLANG! Off the woodwork!"
		ctx.sfx("hit", 1.5)
		_burst(t, Color(1, 1, 1), 8)
	else:
		var corner: bool = (t.x < g.position.x + 125.0 or t.x > g.end.x - 125.0) \
			and (t.y < g.position.y + 95.0 or t.y > g.end.y - 80.0)
		var top_corner: bool = corner and t.y < g.position.y + 95.0
		var save_r: float = 92.0 + float(level) * 11.0 - shot_power * 30.0
		if corner:
			save_r -= 22.0
		if _glove_pos().distance_to(t) < save_r:
			last_result = "saved"
			msg = "SAVED! The keeper read that one."
			ctx.sfx("hurt")
			_burst(t, Color(0.55, 0.80, 1.0), 10)
		else:
			last_result = "goal"
			goals += 1
			var gained: int = 100
			if top_corner:
				gained = 175
				msg = "TOP BIN! Unstoppable! +%d" % gained
			elif corner:
				gained = 150
				msg = "GOAL! Right in the corner! +%d" % gained
			else:
				msg = "GOAL! The keeper went the wrong way!"
			ctx.add_score(gained)
			ctx.sfx("coin")
			ctx.sfx("good", 1.2)
			net_t = 0.9
			_burst(t, Color(0.45, 1.0, 0.55), 16)
			_burst(t, Color(1.0, 0.85, 0.30), 10)
	msg_t = 1.7
	state = "resolve"
	state_t = 1.5
	_update_hud()

func _round_over() -> void:
	if goals >= quota:
		var bonus: int = 250 + level * 120 + goals * 40
		ctx.add_score(bonus)
		ctx.sfx("win")
		msg = "Round clear! %d goals. Bonus +%d" % [goals, bonus]
		msg_t = 2.0
		state = "banner"
		state_t = 2.0
	else:
		ctx.end_game(false, "NOT ENOUGH GOALS IN ROUND %d" % level)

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
		vel.y += 640.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.95:
			kept_p.append(d)
	particles = kept_p
	if aiming and state == "aim":
		hold_t += delta
	if state == "banner":
		state_t -= delta
		if state_t <= 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "PENALTY KICK HERO!")
			else:
				_load_round()
		return
	if state == "resolve":
		# keeper settles back toward home
		keeper_pos = keeper_pos.lerp(keeper_home(), delta * 2.2)
		state_t -= delta
		if state_t <= 0.0:
			if kicks_left > 0:
				_new_kick()
			else:
				_round_over()
		return
	if state == "flying":
		ball_t += delta / ball_dur
		var bt: float = clampf(ball_t, 0.0, 1.0)
		var arc: float = sin(bt * PI) * 26.0
		ball_pos = ball_spot().lerp(shot_target, bt) + Vector2(0, -arc)
		var dive_frac: float = clampf(bt * (0.72 + float(level) * 0.10), 0.0, 1.0)
		var eased: float = 1.0 - (1.0 - dive_frac) * (1.0 - dive_frac)
		keeper_pos = keeper_home().lerp(_dive_target(), eased)
		if ball_t >= 1.0:
			ball_pos = shot_target
			_resolve_shot()

func handle_input(event: InputEvent) -> void:
	if state != "aim":
		return
	if is_press(event):
		aiming = true
		hold_t = 0.0
		aim_pos = press_pos(event)
		ctx.sfx("tap", 0.85)
	elif event is InputEventScreenDrag and aiming:
		aim_pos = press_pos(event)
	elif is_release(event) and aiming:
		aim_pos = press_pos(event)
		_shoot(aim_pos, _power_now())

func smoke_exercise() -> Dictionary:
	# Force the keeper to dive low-left, then bury one in the top-right
	# corner and step the flight until it resolves as a goal.
	if state != "aim":
		state = "aim"
		kicks_left = maxi(kicks_left, 1)
	keeper_col = -1
	keeper_high = false
	lean_col = -1
	tell_high = false
	keeper_pos = keeper_home()
	ball_pos = ball_spot()
	var before_goals: int = goals
	var before_score: int = ctx.score
	var g: Rect2 = goal_rect()
	_shoot(Vector2(g.end.x - 56.0, g.position.y + 56.0), 0.6)
	for i in range(240):
		process_game(1.0 / 60.0)
		if state == "resolve" or state == "banner":
			break
	var ok: bool = goals > before_goals and ctx.score > before_score
	return {"ok": ok, "result": last_result, "goals": goals,
		"kicks_left": kicks_left, "level": level, "score": ctx.score}

# --- drawing ---
func _draw_ball(p: Vector2, r: float, rot: float) -> void:
	circ(p + Vector2(3, 5), r, Color(0, 0, 0, 0.25))
	circ(p, r, Color(0.97, 0.97, 0.96))
	ring(p, r, Color(0.25, 0.25, 0.30), 2.5)
	for i in range(5):
		var ang: float = rot + float(i) * TAU / 5.0
		circ(p + Vector2(cos(ang), sin(ang)) * r * 0.62, r * 0.24, Color(0.16, 0.16, 0.20))
	circ(p, r * 0.30, Color(0.16, 0.16, 0.20))

func _draw_keeper() -> void:
	var p: Vector2 = keeper_pos
	var lean: float = 0.0
	if state == "aim":
		lean = float(lean_col) * 15.0 + sin(time * 3.2) * 4.0
	var bounce: float = sin(time * 5.0) * 3.0 if state == "aim" else 0.0
	var hip: Vector2 = p + Vector2(lean * 0.4, bounce)
	var chest: Vector2 = p + Vector2(lean, -62.0 + bounce)
	var head: Vector2 = p + Vector2(lean * 1.25, -98.0 + bounce)
	circ(p + Vector2(0, 34), 46, Color(0, 0, 0, 0.22))
	# legs: spread stance, trailing leg kicks out on a dive
	var dive: bool = state == "flying" or state == "resolve"
	var foot_l: Vector2 = p + Vector2(-40, 34)
	var foot_r: Vector2 = p + Vector2(40, 34)
	if dive and keeper_col != 0:
		foot_l = p + Vector2(-float(keeper_col) * 58.0, 6)
		foot_r = p + Vector2(-float(keeper_col) * 34.0, 30)
	draw_line(hip, foot_l, Color(0.14, 0.14, 0.20), 16.0, true)
	draw_line(hip, foot_r, Color(0.14, 0.14, 0.20), 16.0, true)
	circ(foot_l, 10, Color(0.95, 0.55, 0.20))
	circ(foot_r, 10, Color(0.95, 0.55, 0.20))
	# torso (bright keeper jersey)
	draw_line(hip, chest, Color(0.98, 0.72, 0.18), 40.0, true)
	draw_line(hip + Vector2(0, -8), chest + Vector2(0, 6), Color(0.92, 0.42, 0.16), 40.0, true)
	# arms + gloves: the high/low tell, then the real dive
	var glove_l: Vector2
	var glove_r: Vector2
	if dive:
		var gp: Vector2 = _glove_pos()
		glove_l = gp + Vector2(-13, 4)
		glove_r = gp + Vector2(13, -4)
	elif tell_high:
		glove_l = chest + Vector2(-52 + lean, -46)
		glove_r = chest + Vector2(52 + lean, -46)
	else:
		glove_l = chest + Vector2(-56 + lean, 26)
		glove_r = chest + Vector2(56 + lean, 26)
	draw_line(chest, glove_l, Color(0.98, 0.72, 0.18), 14.0, true)
	draw_line(chest, glove_r, Color(0.98, 0.72, 0.18), 14.0, true)
	circ(glove_l, 15, Color(0.30, 0.85, 0.90))
	circ(glove_r, 15, Color(0.30, 0.85, 0.90))
	ring(glove_l, 15, Color.WHITE, 3.0)
	ring(glove_r, 15, Color.WHITE, 3.0)
	circ(head, 24, Color(0.96, 0.76, 0.58))
	draw_arc(head + Vector2(0, -3), 24, PI * 1.05, PI * 1.95, 20,
		Color(0.22, 0.16, 0.12), 12.0, true)
	circ(head + Vector2(-8, 2), 3.2, Color(0.15, 0.12, 0.10))
	circ(head + Vector2(8, 2), 3.2, Color(0.15, 0.12, 0.10))

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.10, 0.16, 0.34), Color(0.16, 0.30, 0.26))
	# stands + crowd
	draw_rect(Rect2(0, top_pad, W, 118), Color(0.16, 0.20, 0.40))
	for row in range(4):
		for i in range(64):
			var cx: float = 14.0 + float(i) * 20.0 + float(row % 2) * 9.0
			var cy: float = top_pad + 22.0 + float(row) * 27.0 \
				+ sin(time * 4.0 + float(i) * 0.7 + float(row)) * 2.5
			var palette: Array = [Color(0.92, 0.45, 0.40), Color(0.45, 0.65, 0.95),
				Color(0.98, 0.85, 0.45), Color(0.55, 0.90, 0.60), Color(0.95, 0.95, 0.95)]
			var ccol: Color = palette[(i + row * 3) % palette.size()]
			circ(Vector2(cx, cy), 6.5, ccol)
	# floodlights
	for fx in [86.0, W - 86.0]:
		draw_line(Vector2(fx, top_pad + 118), Vector2(fx, top_pad + 18),
			Color(0.55, 0.58, 0.65), 8.0, true)
		rr(Rect2(fx - 42, top_pad + 2, 84, 34), Color(0.25, 0.27, 0.34), 8)
		for lx in range(3):
			circ(Vector2(fx - 26 + lx * 26, top_pad + 19), 10, Color(1.0, 0.96, 0.75))
	# pitch with mowing stripes
	var pitch_top: float = top_pad + 118.0
	for i in range(8):
		var stripe: Color = Color(0.24, 0.62, 0.32) if i % 2 == 0 else Color(0.21, 0.56, 0.29)
		draw_rect(Rect2(float(i) * W / 8.0, pitch_top, W / 8.0 + 1.0, H - pitch_top), stripe)
	# ad boards flanking the goal
	rr(Rect2(24, top_pad + 126, 250, 46), Color(0.92, 0.35, 0.32), 8)
	txt("XPLAY", 149, top_pad + 158, 32, Color.WHITE, 240)
	rr(Rect2(W - 274, top_pad + 126, 250, 46), Color(0.25, 0.52, 0.92), 8)
	txt("MR SAQLAIN", W - 149, top_pad + 158, 30, Color.WHITE, 240)
	# penalty box lines
	var g: Rect2 = goal_rect()
	rr_outline(Rect2(W * 0.5 - 430, g.end.y - 6, 860, 190), Color(1, 1, 1, 0.85), 4, 5)
	draw_arc(ball_spot() + Vector2(0, 26), 118, PI * 1.12, PI * 1.88, 40,
		Color(1, 1, 1, 0.85), 5.0, true)
	circ(ball_spot(), 7, Color.WHITE)
	# goal net
	rr(g, Color(0.92, 0.96, 1.0, 0.20), 4)
	var bulge: float = sin(net_t * 16.0) * 7.0 * net_t if net_t > 0.0 else 0.0
	var nx: float = g.position.x + 26.0
	while nx < g.end.x - 8.0:
		draw_line(Vector2(nx, g.position.y + 6), Vector2(nx + bulge, g.end.y - 6),
			Color(1, 1, 1, 0.38), 2.0)
		nx += 34.0
	var ny: float = g.position.y + 26.0
	while ny < g.end.y - 8.0:
		draw_line(Vector2(g.position.x + 6, ny), Vector2(g.end.x - 6, ny + bulge * 0.4),
			Color(1, 1, 1, 0.38), 2.0)
		ny += 34.0
	# corner bonus zones glow
	for corner_p in [g.position + Vector2(58, 48), Vector2(g.end.x - 58, g.position.y + 48),
			Vector2(g.position.x + 58, g.end.y - 42), g.end - Vector2(58, 42)]:
		var cp: Vector2 = corner_p
		var pulse: float = 0.16 + 0.08 * sin(time * 3.4)
		circ(cp, 44, Color(1.0, 0.85, 0.30, pulse))
		star(cp, 15, Color(1.0, 0.85, 0.30, 0.75), time * 0.8)
	# frame
	rr_outline(g, Color.WHITE, 4, 11)
	_draw_keeper()
	# shooter silhouette beside the ball
	var sp: Vector2 = ball_spot() + Vector2(-118, 6)
	circ(sp + Vector2(0, 40), 40, Color(0, 0, 0, 0.20))
	draw_line(sp + Vector2(0, 4), sp + Vector2(-20, 48), Color(0.16, 0.16, 0.24), 15.0, true)
	draw_line(sp + Vector2(0, 4), sp + Vector2(26, 44), Color(0.16, 0.16, 0.24), 15.0, true)
	draw_line(sp + Vector2(0, 8), sp + Vector2(4, -52), Color(0.88, 0.28, 0.30), 36.0, true)
	draw_line(sp + Vector2(4, -44), sp + Vector2(-38, -14), Color(0.96, 0.76, 0.58), 12.0, true)
	draw_line(sp + Vector2(4, -44), sp + Vector2(42, -20), Color(0.96, 0.76, 0.58), 12.0, true)
	circ(sp + Vector2(6, -76), 23, Color(0.96, 0.76, 0.58))
	draw_arc(sp + Vector2(6, -79), 23, PI * 1.05, PI * 1.95, 20,
		Color(0.16, 0.12, 0.10), 11.0, true)
	txt("7", sp.x + 4, sp.y - 14, 30, Color.WHITE, 50)
	# ball (shrinks as it flies to goal)
	var ball_r: float = 30.0
	if state == "flying" or state == "resolve":
		ball_r = lerpf(30.0, 17.0, clampf(ball_t, 0.0, 1.0))
	_draw_ball(ball_pos, ball_r, time * 2.0 + ball_t * 9.0)
	# aim reticle + power
	if state == "aim" and aiming:
		var pw: float = _power_now()
		var rcol: Color = Color(0.45, 1.0, 0.55).lerp(Color(0.98, 0.35, 0.28), pw)
		ring(aim_pos, 30.0 + pw * 16.0, rcol, 5.0)
		circ(aim_pos, 5, rcol)
		draw_line(aim_pos + Vector2(-46, 0), aim_pos + Vector2(-20, 0), rcol, 5.0, true)
		draw_line(aim_pos + Vector2(20, 0), aim_pos + Vector2(46, 0), rcol, 5.0, true)
		draw_line(aim_pos + Vector2(0, -46), aim_pos + Vector2(0, -20), rcol, 5.0, true)
		draw_line(aim_pos + Vector2(0, 20), aim_pos + Vector2(0, 46), rcol, 5.0, true)
		var bar := Rect2(W * 0.5 - 210, H - 44, 420, 24)
		rr(bar, Color(0, 0, 0, 0.45), 12)
		rr(Rect2(bar.position + Vector2(3, 3), Vector2((bar.size.x - 6) * pw, bar.size.y - 6)),
			rcol, 9)
		txt("POWER", W * 0.5, H - 54, 22, Color.WHITE, 160)
	# keeper tell pill
	if state == "aim":
		var lean_txt: String = "CENTRE"
		if lean_col < 0:
			lean_txt = "LEFT"
		elif lean_col > 0:
			lean_txt = "RIGHT"
		var hands_txt: String = "HIGH" if tell_high else "LOW"
		var pill := Rect2(28, H - 64, 430, 50)
		rr(pill, Color(0.08, 0.16, 0.30, 0.92), 16)
		txt("Keeper leans %s, hands %s" % [lean_txt, hands_txt], 243, H - 31, 26,
			Color(0.80, 0.92, 1.0), 420)
	# kick pips: goals filled gold
	for i in range(KICKS_PER_ROUND):
		var px: float = W - 56.0 - float(i) * 44.0
		var taken: int = KICKS_PER_ROUND - kicks_left
		var pcol: Color = Color(1, 1, 1, 0.35)
		if i < goals:
			pcol = Color(1.0, 0.82, 0.28)
		elif i < taken:
			pcol = Color(0.92, 0.38, 0.34)
		circ(Vector2(px, H - 42), 15, Color(0, 0, 0, 0.35))
		circ(Vector2(px, H - 42), 12, pcol)
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.95
		star(pos, 12.0 * a + 3.0, Color(col.r, col.g, col.b, a))
	# message pill (below the goal, clear of ball and shooter)
	var pill_y: float = goal_rect().end.y + 14.0
	if msg_t > 0.0 and msg != "":
		var pill2 := Rect2(W * 0.5 - 360, pill_y, 720, 54)
		rr(pill2, Color(0.10, 0.22, 0.14, 0.94), 18)
		txt(msg, W * 0.5, pill_y + 37.0, 29, Color.WHITE, 700)
	elif state == "aim" and not aiming:
		var pill3 := Rect2(W * 0.5 - 360, pill_y, 720, 54)
		rr(pill3, Color(0, 0, 0, 0.40), 18)
		txt("Drag to aim a corner - hold for power, release to shoot!",
			W * 0.5, pill_y + 37.0, 28, Color(1, 1, 1, 0.95), 700)
	if state == "banner":
		txt("ROUND CLEAR!", W * 0.5, H * 0.52, 66, Color(0.50, 1.0, 0.58), 760)

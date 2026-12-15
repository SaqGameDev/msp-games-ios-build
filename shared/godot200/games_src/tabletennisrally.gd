extends "res://scripts/game_base.gd"
## Table Tennis Rally — landscape 1280x720. Drag your paddle to meet the ball;
## where it strikes the paddle and how fast you swipe sets the placement and
## spin of your return. Out-rally the opponent across 5 rounds, first to 4
## points each. The opponent gets quicker and sharper every round.

var level: int = 1
var player_points: int = 0
var opp_points: int = 0
var target_points: int = 4
var state: String = "serve"  # serve | rally | point | banner
var state_t: float = 0.0
var server: int = 0  # 0 player, 1 opponent
var ball_pos: Vector2 = Vector2(185, 390)
var ball_vel: Vector2 = Vector2.ZERO
var ball_h: float = 55.0
var ball_vh: float = 0.0
var spin: float = 0.0
var bounced_side: int = -1  # -1 none yet, 0 left, 1 right
var last_hitter: int = 0
var rally_hits: int = 0
var player_hits: int = 0
var player_y: float = 390.0
var prev_player_y: float = 390.0
var player_vel_y: float = 0.0
var opp_y: float = 390.0
var opp_error: float = 0.0
var dragging: bool = false
var trail: Array = []  # Vector2 ball positions
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []  # {pos, vel, t, col}
var pending_round_end: int = 0  # 0 none, 1 player won round, 2 opponent won

const TABLE := Rect2(250, 215, 780, 350)
const NET_X: float = 640.0
const PLAYER_X: float = 185.0
const OPP_X: float = 1095.0
const PADDLE_HALF: float = 78.0
const GRAV_H: float = 760.0
const NET_H: float = 36.0

func meta() -> Dictionary:
	return {"title": "Table Tennis Rally", "tagline": "Spin it. Place it. Win the rally.",
		"howto": ["Drag to move your paddle and meet the ball.",
			"Swipe as you strike: paddle speed adds spin and angle.",
			"Place returns away from the opponent to beat them.",
			"First to 4 points wins the round. Win 5 rounds!"],
		"bg": Color(0.10, 0.16, 0.34), "accent": Color(0.98, 0.45, 0.30),
		"accent2": Color(0.40, 0.80, 0.98)}

func start_game() -> void:
	level = 1
	_load_round()

func _load_round() -> void:
	player_points = 0
	opp_points = 0
	target_points = 4
	server = 0
	particles = []
	player_y = 390.0
	prev_player_y = 390.0
	opp_y = 390.0
	msg = "Round %d: first to %d points. Your serve - tap to serve!" % [level, target_points]
	if level == 3:
		msg = "Round 3: the opponent reads spin better now!"
	elif level == 5:
		msg = "Final round: lightning opponent. Use the angles!"
	msg_t = 3.4
	_setup_serve()
	_update_hud()

func _setup_serve() -> void:
	state = "serve"
	state_t = 1.6
	rally_hits = 0
	spin = 0.0
	bounced_side = -1
	trail = []
	if server == 0:
		ball_pos = Vector2(PLAYER_X + 30.0, player_y)
	else:
		ball_pos = Vector2(OPP_X - 30.0, opp_y)
	ball_vel = Vector2.ZERO
	ball_h = 55.0
	ball_vh = 0.0
	_update_hud()

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("ROUND %d/5   YOU %d - %d OPP   FIRST TO %d" % [level,
		player_points, opp_points, target_points])

func _serve() -> void:
	var dir: float = 1.0 if server == 0 else -1.0
	var from_x: float = PLAYER_X + 30.0 if server == 0 else OPP_X - 30.0
	var target_y: float = 390.0 + rng.randf_range(-120.0, 120.0)
	if server == 0:
		target_y = clampf(ball_pos.y + player_vel_y * 0.22
			+ rng.randf_range(-40.0, 40.0), TABLE.position.y + 45.0, TABLE.end.y - 45.0)
	ball_pos = Vector2(from_x, ball_pos.y)
	var speed: float = 565.0
	var bounce_x: float = NET_X + dir * 150.0
	var flight: float = absf(bounce_x - from_x) / speed
	ball_vel = Vector2(dir * speed, (target_y - ball_pos.y) / flight)
	ball_h = 55.0
	ball_vh = 340.0
	spin = clampf(player_vel_y * 0.35, -180.0, 180.0) if server == 0 else 0.0
	last_hitter = server
	bounced_side = -1
	rally_hits = 1
	state = "rally"
	ctx.sfx("hit", 1.1)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-200, 200),
			rng.randf_range(-260, 10)), "t": 0.0, "col": col})

func _player_return() -> void:
	var offset: float = clampf((ball_pos.y - player_y) / PADDLE_HALF, -1.0, 1.0)
	var target_y: float = clampf(ball_pos.y + offset * 270.0 + player_vel_y * 0.30,
		TABLE.position.y + 32.0, TABLE.end.y - 32.0)
	var speed: float = 615.0 + float(rally_hits) * 24.0 \
		+ minf(absf(player_vel_y) * 0.13, 130.0)
	var flight: float = (OPP_X - PLAYER_X) / speed
	ball_vel = Vector2(speed, (target_y - ball_pos.y) / flight)
	ball_vh = 330.0
	spin = clampf(player_vel_y * 0.55, -310.0, 310.0)
	last_hitter = 0
	bounced_side = -1
	rally_hits += 1
	player_hits += 1
	ctx.add_score(5)
	ctx.sfx("hit", rng.randf_range(1.0, 1.25))
	_burst(Vector2(PLAYER_X + 24, ball_pos.y - ball_h * 0.5), Color(0.98, 0.55, 0.35), 6)
	# pressure makes the opponent misread: spin + wide placement
	var pressure: float = clampf(absf(spin) / 310.0, 0.0, 1.0) * 0.6 \
		+ clampf(absf(target_y - opp_y) / 320.0, 0.0, 1.0) * 0.4
	var err_max: float = (150.0 - float(level) * 16.0) * (0.55 + pressure)
	opp_error = rng.randf_range(-err_max, err_max)

func _opp_return() -> void:
	# aim away from the player, sharper in later rounds
	var top_zone: float = TABLE.position.y + 62.0
	var bot_zone: float = TABLE.end.y - 62.0
	var target_y: float = top_zone if absf(player_y - top_zone) > absf(player_y - bot_zone) \
		else bot_zone
	target_y += rng.randf_range(-46.0, 46.0) + float(level) * rng.randf_range(-6.0, 6.0)
	var speed: float = 585.0 + float(level) * 46.0 + float(rally_hits) * 20.0
	var mistake: float = maxf(0.015, 0.17 - float(level) * 0.028)
	ball_vh = 330.0
	if rng.randf() < mistake:
		if rng.randf() < 0.5:
			target_y = TABLE.position.y - 70.0 if rng.randf() < 0.5 else TABLE.end.y + 70.0
			msg = "Opponent drags it wide!"
		else:
			ball_vh = 120.0
			msg = "Opponent nets it!"
		msg_t = 1.4
	var flight: float = (OPP_X - PLAYER_X) / speed
	ball_vel = Vector2(-speed, (target_y - ball_pos.y) / flight)
	spin = rng.randf_range(-1.0, 1.0) * float(level) * 34.0
	last_hitter = 1
	bounced_side = -1
	rally_hits += 1
	ctx.sfx("hit", rng.randf_range(0.85, 1.0))
	_burst(Vector2(OPP_X - 24, ball_pos.y - ball_h * 0.5), Color(0.45, 0.75, 0.98), 6)

func _point(winner: int, reason: String) -> void:
	if state != "rally":
		return
	state = "point"
	state_t = 1.45
	if winner == 0:
		player_points += 1
		ctx.add_score(100)
		ctx.sfx("coin")
		msg = "Point to you! %s" % reason
		_burst(ball_pos + Vector2(0, -30), Color(0.50, 1.0, 0.58), 14)
	else:
		opp_points += 1
		ctx.sfx("bad")
		msg = "Opponent point. %s" % reason
	msg_t = 1.6
	if player_points >= target_points:
		pending_round_end = 1
	elif opp_points >= target_points:
		pending_round_end = 2
	server = (player_points + opp_points) % 2
	_update_hud()

func _after_point() -> void:
	if pending_round_end == 1:
		pending_round_end = 0
		var bonus: int = 250 + level * 120
		ctx.add_score(bonus)
		ctx.sfx("win")
		msg = "Round won %d-%d! Bonus +%d" % [player_points, opp_points, bonus]
		msg_t = 2.0
		state = "banner"
		state_t = 2.0
	elif pending_round_end == 2:
		pending_round_end = 0
		ctx.end_game(false, "ROUND %d LOST %d-%d" % [level, player_points, opp_points])
	else:
		_setup_serve()
		if server == 0:
			msg = "Your serve - tap or swipe to serve!"
			msg_t = 1.4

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
	# paddle velocity from drag movement (drives spin)
	if delta > 0.0:
		var inst_vel: float = (player_y - prev_player_y) / delta
		player_vel_y = lerpf(player_vel_y, clampf(inst_vel, -1400.0, 1400.0), 0.45)
	prev_player_y = player_y
	if state == "banner":
		state_t -= delta
		if state_t <= 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "TABLE TENNIS CHAMPION!")
			else:
				_load_round()
		return
	if state == "point":
		ball_vel.y += spin * delta
		ball_pos += ball_vel * delta * 0.4
		state_t -= delta
		if state_t <= 0.0:
			_after_point()
		return
	if state == "serve":
		if server == 0:
			ball_pos = Vector2(PLAYER_X + 30.0, player_y + sin(time * 4.0) * 6.0)
		else:
			ball_pos = Vector2(OPP_X - 30.0, opp_y + sin(time * 4.0) * 6.0)
		state_t -= delta
		if state_t <= 0.0:
			_serve()
		return
	# rally: opponent AI tracks the predicted landing spot
	if ball_vel.x > 0.0:
		var t_hit: float = maxf((OPP_X - ball_pos.x) / ball_vel.x, 0.0)
		var predicted: float = ball_pos.y + ball_vel.y * t_hit + 0.5 * spin * t_hit * t_hit
		var target: float = clampf(predicted + opp_error,
			TABLE.position.y - 30.0, TABLE.end.y + 30.0)
		var opp_speed: float = 320.0 + float(level) * 58.0
		opp_y = move_toward(opp_y, target, opp_speed * delta)
	else:
		opp_y = move_toward(opp_y, 390.0, 240.0 * delta)
	trail.append(ball_pos + Vector2(0, -ball_h * 0.5))
	if trail.size() > 16:
		trail.pop_front()
	var steps: int = 3
	var sdt: float = delta / float(steps)
	for s in range(steps):
		if state != "rally":
			break
		var prev: Vector2 = ball_pos
		ball_vel.y += spin * sdt
		ball_pos += ball_vel * sdt
		ball_h += ball_vh * sdt
		ball_vh -= GRAV_H * sdt
		# net
		var crossed_net: bool = (prev.x < NET_X and ball_pos.x >= NET_X) \
			or (prev.x > NET_X and ball_pos.x <= NET_X)
		if crossed_net and ball_h < NET_H:
			_point(1 - last_hitter, "Into the net!")
			break
		# player paddle contact
		if ball_vel.x < 0.0 and prev.x > PLAYER_X + 16.0 \
				and ball_pos.x <= PLAYER_X + 16.0 and ball_h <= 118.0 \
				and absf(ball_pos.y - player_y) <= PADDLE_HALF:
			ball_pos.x = PLAYER_X + 16.0
			_player_return()
			continue
		# opponent paddle contact (only after the bounce, no volleys)
		if ball_vel.x > 0.0 and prev.x < OPP_X - 16.0 \
				and ball_pos.x >= OPP_X - 16.0 and ball_h <= 118.0 \
				and bounced_side == 1 and absf(ball_pos.y - opp_y) <= PADDLE_HALF - 10.0:
			ball_pos.x = OPP_X - 16.0
			_opp_return()
			continue
		# bounce / landing
		if ball_h <= 0.0 and ball_vh < 0.0:
			ball_h = 0.0
			if TABLE.has_point(ball_pos):
				var side: int = 0 if ball_pos.x < NET_X else 1
				if side == last_hitter:
					_point(1 - last_hitter, "Bounced on the wrong side!")
					break
				if bounced_side == side:
					_point(last_hitter, "Double bounce - too good!")
					break
				bounced_side = side
				ball_vh = -ball_vh * 0.72
				ctx.sfx("tap", 1.25)
				ring_burst(ball_pos)
			else:
				if bounced_side == 1 - last_hitter:
					_point(last_hitter, "Past the paddle!")
				else:
					_point(1 - last_hitter, "Long and out!")
				break
		# flown clean past a paddle
		if ball_pos.x < 62.0:
			if bounced_side == 0:
				_point(1, "You couldn't reach it.")
			else:
				_point(0, "Opponent hit it long!")
			break
		if ball_pos.x > W - 62.0:
			if bounced_side == 1:
				_point(0, "Winner down the line!")
			else:
				_point(1, "Your return flew long.")
			break

func ring_burst(p: Vector2) -> void:
	particles.append({"pos": p, "vel": Vector2(0, -40), "t": 0.55,
		"col": Color(1, 1, 1, 0.8)})

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		dragging = true
		var p: Vector2 = press_pos(event)
		player_y = clampf(p.y, TABLE.position.y - 55.0, TABLE.end.y + 55.0)
		if state == "serve" and server == 0:
			_serve()
	elif event is InputEventScreenDrag and dragging:
		var p2: Vector2 = press_pos(event)
		player_y = clampf(p2.y, TABLE.position.y - 55.0, TABLE.end.y + 55.0)
	elif is_release(event):
		dragging = false

func smoke_exercise() -> Dictionary:
	# Send a ball at the player's paddle and step until the return is struck,
	# verifying the ball comes back toward the opponent.
	player_y = 390.0
	prev_player_y = 390.0
	player_vel_y = 260.0
	opp_y = 390.0
	state = "rally"
	ball_pos = Vector2(360, 390)
	ball_vel = Vector2(-560, 0)
	ball_h = 55.0
	ball_vh = 120.0
	spin = 0.0
	bounced_side = 0
	last_hitter = 1
	rally_hits = 1
	var before_hits: int = player_hits
	for i in range(180):
		process_game(1.0 / 60.0)
		if player_hits > before_hits:
			break
	var ok: bool = player_hits > before_hits and ball_vel.x > 0.0
	return {"ok": ok, "player_hits": player_hits, "rally": rally_hits,
		"level": level, "score": ctx.score}

# --- drawing ---
func _draw_paddle(p: Vector2, face: Color, flip: float) -> void:
	circ(p + Vector2(4, 7), 47, Color(0, 0, 0, 0.30))
	circ(p, 46, Color(0.55, 0.38, 0.22))
	circ(p + Vector2(flip * 3.0, 0), 42, face)
	ring(p + Vector2(flip * 3.0, 0), 42, Color(0, 0, 0, 0.25), 3.0)
	circ(p + Vector2(flip * -12.0, -16), 13, Color(1, 1, 1, 0.22))
	rr(Rect2(p + Vector2(-11, 38), Vector2(22, 44)), Color(0.72, 0.52, 0.32), 8)

func _draw_player_figure(p: Vector2, shirt: Color, flip: float) -> void:
	circ(p + Vector2(0, 128), 48, Color(0, 0, 0, 0.25))
	draw_line(p + Vector2(0, 42), p + Vector2(-26, 122), Color(0.16, 0.18, 0.28), 16.0, true)
	draw_line(p + Vector2(0, 42), p + Vector2(28, 122), Color(0.16, 0.18, 0.28), 16.0, true)
	draw_line(p + Vector2(0, 48), p + Vector2(flip * 6.0, -46), shirt, 40.0, true)
	circ(p + Vector2(flip * 8.0, -76), 25, Color(0.96, 0.76, 0.58))
	draw_arc(p + Vector2(flip * 8.0, -79), 25, PI * 1.02, PI * 1.98, 22,
		Color(0.16, 0.12, 0.10), 12.0, true)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.09, 0.13, 0.30), Color(0.16, 0.22, 0.44))
	# arena crowd + banners
	for row in range(3):
		for i in range(52):
			var cx: float = 16.0 + float(i) * 24.5 + float(row % 2) * 12.0
			var cy: float = top_pad + 24.0 + float(row) * 29.0 \
				+ sin(time * 4.0 + float(i) * 0.75 + float(row)) * 2.5
			var palette: Array = [Color(0.92, 0.50, 0.42), Color(0.50, 0.68, 0.95),
				Color(0.98, 0.86, 0.48), Color(0.60, 0.90, 0.62)]
			var ccol: Color = palette[(i + row * 2) % palette.size()]
			circ(Vector2(cx, cy), 7.0, ccol)
	rr(Rect2(70, top_pad + 88, 300, 34), Color(0.92, 0.35, 0.32), 8)
	txt("XPLAY", 220, top_pad + 113, 27, Color.WHITE, 290)
	rr(Rect2(W - 370, top_pad + 88, 300, 34), Color(0.25, 0.52, 0.92), 8)
	txt("MR SAQLAIN", W - 220, top_pad + 113, 26, Color.WHITE, 290)
	# floor
	draw_rect(Rect2(0, H - 84, W, 84), Color(0.20, 0.30, 0.48))
	draw_line(Vector2(0, H - 84), Vector2(W, H - 84), Color(0.45, 0.62, 0.88), 4.0)
	# table legs + apron + top
	for lx in [TABLE.position.x + 60.0, TABLE.end.x - 60.0]:
		draw_line(Vector2(lx, TABLE.end.y + 8), Vector2(lx - 22, H - 84),
			Color(0.30, 0.32, 0.40), 14.0, true)
		draw_line(Vector2(lx, TABLE.end.y + 8), Vector2(lx + 22, H - 84),
			Color(0.30, 0.32, 0.40), 14.0, true)
	rr(TABLE.grow(14), Color(0.10, 0.22, 0.48), 10)
	rr(TABLE, Color(0.14, 0.38, 0.78), 6)
	rr_outline(TABLE, Color.WHITE, 6, 6)
	draw_line(Vector2(TABLE.position.x, 390), Vector2(TABLE.end.x, 390),
		Color(1, 1, 1, 0.85), 4.0)
	# sheen
	draw_colored_polygon(PackedVector2Array([TABLE.position + Vector2(40, 0),
		TABLE.position + Vector2(300, 0), TABLE.position + Vector2(140, TABLE.size.y),
		TABLE.position + Vector2(0, TABLE.size.y)]), Color(1, 1, 1, 0.06))
	# net
	rr(Rect2(NET_X - 7, TABLE.position.y - 20, 14, TABLE.size.y + 40),
		Color(0.12, 0.16, 0.26, 0.88), 4)
	var net_y: float = TABLE.position.y - 12.0
	while net_y < TABLE.end.y + 14.0:
		draw_line(Vector2(NET_X - 7, net_y), Vector2(NET_X + 7, net_y),
			Color(1, 1, 1, 0.55), 2.0)
		net_y += 17.0
	rr(Rect2(NET_X - 9, TABLE.position.y - 24, 18, 12), Color.WHITE, 4)
	circ(Vector2(NET_X, TABLE.position.y - 26), 9, Color(0.35, 0.38, 0.46))
	circ(Vector2(NET_X, TABLE.end.y + 26), 9, Color(0.35, 0.38, 0.46))
	# players behind their paddles
	_draw_player_figure(Vector2(96, player_y - 6), Color(0.88, 0.30, 0.28), 1.0)
	_draw_player_figure(Vector2(W - 96, opp_y - 6), Color(0.25, 0.52, 0.92), -1.0)
	draw_line(Vector2(112, player_y - 40), Vector2(PLAYER_X - 18, player_y + 30),
		Color(0.96, 0.76, 0.58), 13.0, true)
	draw_line(Vector2(W - 112, opp_y - 40), Vector2(OPP_X + 18, opp_y + 30),
		Color(0.96, 0.76, 0.58), 13.0, true)
	_draw_paddle(Vector2(PLAYER_X, player_y), Color(0.88, 0.24, 0.22), 1.0)
	_draw_paddle(Vector2(OPP_X, opp_y), Color(0.14, 0.14, 0.18), -1.0)
	# ball trail, shadow, ball (raised by its height)
	for i in range(trail.size()):
		var tp: Vector2 = trail[i]
		var a: float = float(i) / float(maxi(trail.size(), 1)) * 0.4
		circ(tp, 9.0, Color(1.0, 0.72, 0.30, a))
	circ(ball_pos + Vector2(6, 8), 13.0 + ball_h * 0.05, Color(0, 0, 0, 0.30))
	var ball_draw: Vector2 = ball_pos + Vector2(0, -ball_h * 0.5)
	var ball_r: float = 14.0 + ball_h * 0.035
	circ(ball_draw, ball_r, Color(0.98, 0.62, 0.20))
	circ(ball_draw + Vector2(-ball_r * 0.35, -ball_r * 0.38), ball_r * 0.34,
		Color(1.0, 0.85, 0.55))
	ring(ball_draw, ball_r, Color(0.70, 0.38, 0.12), 2.5)
	# spin indicator
	if state == "rally" and absf(spin) > 60.0:
		var spin_dir: float = 1.0 if spin > 0.0 else -1.0
		draw_arc(ball_draw, ball_r + 11.0, time * 9.0 * spin_dir,
			time * 9.0 * spin_dir + 3.6, 22, Color(1.0, 0.85, 0.35, 0.9), 4.0, true)
		txt("SPIN", ball_draw.x, ball_draw.y - ball_r - 22.0, 22,
			Color(1.0, 0.85, 0.35), 90)
	# big point scores on dark pills over the crowd
	rr(Rect2(28, top_pad + 6, 136, 74), Color(0.08, 0.12, 0.28, 0.92), 16)
	txt("%d" % player_points, 96, top_pad + 52, 48, Color(0.98, 0.55, 0.42), 130)
	txt("YOU", 96, top_pad + 74, 21, Color(1, 1, 1, 0.85), 130)
	rr(Rect2(W - 164, top_pad + 6, 136, 74), Color(0.08, 0.12, 0.28, 0.92), 16)
	txt("%d" % opp_points, W - 96, top_pad + 52, 48, Color(0.55, 0.80, 1.0), 130)
	txt("OPP", W - 96, top_pad + 74, 21, Color(1, 1, 1, 0.85), 130)
	if state == "rally" and rally_hits >= 4:
		txt("RALLY x%d" % rally_hits, W * 0.5, top_pad + 128, 30,
			Color(1.0, 0.88, 0.40), 260)
	# serve indicator
	if state == "serve":
		var sp: Vector2 = Vector2(PLAYER_X, player_y - 86) if server == 0 \
			else Vector2(OPP_X, opp_y - 86)
		star(sp + Vector2(0, sin(time * 5.0) * 4.0), 16, Color(1.0, 0.85, 0.30), time)
		txt("SERVE", sp.x, sp.y - 28, 24, Color(1.0, 0.85, 0.30), 120)
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.9
		star(pos, 11.0 * a + 3.0, Color(col.r, col.g, col.b, a))
	# message / hint pill
	var pill := Rect2(W * 0.5 - 370, H - 66, 740, 52)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.10, 0.18, 0.38, 0.95), 17)
		txt(msg, W * 0.5, H - 32, 28, Color.WHITE, 720)
	else:
		rr(pill, Color(0, 0, 0, 0.40), 17)
		txt("Drag your paddle - swipe through the ball for spin!",
			W * 0.5, H - 32, 27, Color(1, 1, 1, 0.95), 720)
	if state == "banner":
		txt("ROUND WON!", W * 0.5, H * 0.50, 66, Color(0.50, 1.0, 0.58), 760)

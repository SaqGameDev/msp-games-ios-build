extends "res://scripts/game_base.gd"
## Volleyball Beach Rally — landscape 1280x720. Drag along your half of the
## sand to get under the ball: first touch auto-bumps a set toward the net,
## then tap in the spike window to smash it. The AI digs, sets and spikes
## back, sharper every set. Rally scoring, first to 7 takes the set,
## best of three sets wins the match. Net and out balls are faults.

var set_i: int = 1
var my_points: int = 0
var opp_points: int = 0
var my_sets: int = 0
var opp_sets: int = 0
var target_points: int = 7
var state: String = "serve"  # serve | rally | point | banner
var state_t: float = 0.0
var server: int = 0  # 0 player, 1 opponent
var ball_pos: Vector2 = Vector2(320, 430)
var ball_vel: Vector2 = Vector2.ZERO
var ball_spin: float = 0.0
var last_touch: int = -1
var touches_side: int = 0
var touch_cooldown: float = 0.0
var spiked: bool = false
var net_fault: bool = false
var player_x: float = 320.0
var player_target_x: float = 320.0
var ai_x: float = 960.0
var dragging: bool = false
var spikes: int = 0
var digs: int = 0
var trail: Array = []
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var pending_set: int = 0  # 0 none, 1 player, 2 opponent

const GROUND_Y: float = 618.0
const NET_X: float = 640.0
const NET_TOP: float = 368.0
const COURT_L: float = 92.0
const COURT_R: float = 1188.0
const GRAV: float = 880.0
const BALL_R: float = 19.0

func meta() -> Dictionary:
	return {"title": "Volleyball Beach Rally", "tagline": "Bump, set, SPIKE!",
		"howto": ["Drag to run under the ball on your side.",
			"First touch bumps a set up by the net.",
			"Tap in the glowing window to spike it down!",
			"First to 7 wins the set. Best of 3 sets!"],
		"bg": Color(0.35, 0.75, 0.95), "accent": Color(0.98, 0.55, 0.22),
		"accent2": Color(0.98, 0.85, 0.30)}

func start_game() -> void:
	set_i = 1
	my_sets = 0
	opp_sets = 0
	spikes = 0
	digs = 0
	_load_set()

func _load_set() -> void:
	my_points = 0
	opp_points = 0
	target_points = 7
	server = 0 if set_i % 2 == 1 else 1
	player_x = 320.0
	player_target_x = 320.0
	ai_x = 960.0
	particles = []
	pending_set = 0
	msg = "Set %d: first to %d. %s" % [set_i, target_points,
		"Your serve coming up!" if server == 0 else "Opponent to serve - get ready!"]
	if set_i == 3:
		msg = "Deciding set! First to %d takes the match!" % target_points
	msg_t = 2.8
	_setup_serve()
	_update_hud()

func _setup_serve() -> void:
	state = "serve"
	state_t = 1.15
	last_touch = -1
	touches_side = 0
	touch_cooldown = 0.0
	spiked = false
	net_fault = false
	trail = []
	if server == 0:
		ball_pos = Vector2(player_x, GROUND_Y - 185.0)
	else:
		ball_pos = Vector2(ai_x, GROUND_Y - 185.0)
	ball_vel = Vector2.ZERO
	_update_hud()

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("SET %d   YOU %d - %d OPP   SETS %d-%d" % [set_i, my_points,
		opp_points, my_sets, opp_sets])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _add(n: int) -> void:
	if ctx != null:
		ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-210, 210),
			rng.randf_range(-300, -40)), "t": 0.0, "col": col})

func _launch_to(target: Vector2, flight: float) -> void:
	ball_vel = Vector2((target.x - ball_pos.x) / flight,
		(target.y - ball_pos.y - 0.5 * GRAV * flight * flight) / flight)

func _serve_ball() -> void:
	state = "rally"
	last_touch = server
	touches_side = 1
	touch_cooldown = 0.35
	spiked = false
	var target_x: float = 0.0
	if server == 0:
		ball_pos = Vector2(player_x, GROUND_Y - 195.0)
		target_x = rng.randf_range(790.0, 1120.0)
	else:
		ball_pos = Vector2(ai_x, GROUND_Y - 195.0)
		target_x = rng.randf_range(160.0, 490.0)
	_launch_to(Vector2(target_x, GROUND_Y - 40.0), 1.08)
	ball_vel.y -= 55.0  # clear the net tape
	_sfx("hit", 1.05)

func _spike_window() -> bool:
	return state == "rally" and last_touch == 0 and touches_side >= 1 \
		and ball_pos.x > 420.0 and ball_pos.x < NET_X - 8.0 \
		and ball_pos.y < 415.0 and ball_vel.y > -190.0 \
		and absf(player_x - ball_pos.x) < 230.0

func _player_bump() -> void:
	# first touch: float a set up beside the net
	last_touch = 0
	touches_side = 1
	touch_cooldown = 0.55
	spiked = false
	digs += 1
	_add(10)
	_launch_to(Vector2(548.0, 288.0), 0.88)
	_sfx("pop", 1.15)
	_burst(ball_pos, Color(1.0, 0.92, 0.60), 8)
	msg = "Set is up - run in and TAP to spike!"
	msg_t = 1.3

func _player_lob() -> void:
	last_touch = 0
	touches_side = 2
	touch_cooldown = 0.55
	var target_x: float = rng.randf_range(800.0, 1130.0)
	_launch_to(Vector2(target_x, GROUND_Y - 30.0), 1.02)
	ball_vel.y -= 70.0
	_sfx("pop", 0.95)
	msg = "Lobbed over - reset on defence!"
	msg_t = 1.2

func _spike() -> void:
	if not _spike_window():
		return
	spikes += 1
	last_touch = 0
	touches_side = 2
	touch_cooldown = 0.6
	spiked = true
	var quality: float = clampf((415.0 - ball_pos.y) / 170.0, 0.0, 1.0)
	ball_vel = Vector2(720.0 + quality * 300.0, 60.0 + quality * 190.0)
	_add(25 + int(quality * 35.0))
	_sfx("power", 1.0 + quality * 0.3)
	_burst(ball_pos, Color(1.0, 0.62, 0.30), 16)
	msg = "SPIKE!" if quality < 0.75 else "MONSTER SPIKE!"
	msg_t = 1.1

func _ai_touch() -> void:
	last_touch = 1
	touch_cooldown = 0.55
	var err_chance: float = maxf(0.16 - float(set_i) * 0.035, 0.05)
	if spiked:
		err_chance += 0.30  # digging a spike is hard
	spiked = false
	if rng.randf() < err_chance:
		if rng.randf() < 0.5:
			# into the net
			ball_vel = Vector2(-260.0, -240.0)
			msg = "Opponent nets it!"
		else:
			# long and out
			_launch_to(Vector2(rng.randf_range(-140.0, 40.0), GROUND_Y - 20.0), 1.0)
			msg = "Opponent hits it long!"
		msg_t = 1.4
		touches_side = 2
		_sfx("pop", 0.8)
		return
	touches_side = 2
	if ball_pos.x < 850.0 and ball_pos.y < 410.0 and rng.randf() < 0.45 + float(set_i) * 0.12:
		# AI jump spike at a spot away from the player
		var aim: float = 190.0 if player_x > 360.0 else 500.0
		aim += rng.randf_range(-50.0, 50.0)
		var flight: float = 0.52
		_launch_to(Vector2(aim, GROUND_Y - 10.0), flight)
		spiked = true
		_sfx("power", 0.9)
		msg = "Incoming spike - get under it!"
		msg_t = 1.1
	else:
		var aim2: float = rng.randf_range(150.0, 520.0)
		if absf(aim2 - player_x) < 150.0:
			aim2 = clampf(aim2 + (220.0 if aim2 < player_x else -220.0), 130.0, 550.0)
		_launch_to(Vector2(aim2, GROUND_Y - 30.0), 1.04 - float(set_i) * 0.05)
		ball_vel.y -= 65.0
		_sfx("hit", 0.9)
	_burst(ball_pos, Color(0.70, 0.88, 1.0), 7)

func _point(winner: int, reason: String) -> void:
	if state != "rally":
		return
	state = "point"
	state_t = 1.35
	server = winner
	if winner == 0:
		my_points += 1
		_add(100)
		_sfx("coin")
		msg = "Point to you! %s" % reason
		_burst(ball_pos + Vector2(0, -24), Color(0.55, 1.0, 0.62), 16)
	else:
		opp_points += 1
		_sfx("bad")
		msg = "Opponent point. %s" % reason
	msg_t = 1.6
	if my_points >= target_points:
		pending_set = 1
	elif opp_points >= target_points:
		pending_set = 2
	_update_hud()

func _after_point() -> void:
	if pending_set == 1:
		pending_set = 0
		my_sets += 1
		var bonus: int = 300 + set_i * 120
		_add(bonus)
		_sfx("win")
		msg = "Set won %d-%d! Bonus +%d" % [my_points, opp_points, bonus]
		msg_t = 2.1
		state = "banner"
		state_t = 2.1
		_update_hud()
	elif pending_set == 2:
		pending_set = 0
		opp_sets += 1
		_update_hud()
		if opp_sets >= 2:
			if ctx != null:
				ctx.end_game(false, "MATCH LOST %d-%d IN SETS" % [my_sets, opp_sets])
		else:
			msg = "Set lost %d-%d. Win the next one!" % [my_points, opp_points]
			msg_t = 2.1
			state = "banner"
			state_t = 2.1
	else:
		_setup_serve()

func _predict_landing_x() -> float:
	# time until the ball falls to hand height
	var target_y: float = GROUND_Y - 120.0
	var disc: float = ball_vel.y * ball_vel.y + 2.0 * GRAV * (target_y - ball_pos.y)
	if disc < 0.0:
		return ball_pos.x
	var t: float = (-ball_vel.y + sqrt(disc)) / GRAV
	if t < 0.0:
		t = 0.0
	return ball_pos.x + ball_vel.x * t

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if touch_cooldown > 0.0:
		touch_cooldown -= delta
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 600.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.9:
			kept.append(d)
	particles = kept
	# player runs toward the drag target
	player_x = move_toward(player_x, player_target_x, 1350.0 * delta)
	# AI positioning
	var ai_target: float = 960.0
	if state == "rally" and (ball_pos.x > NET_X - 60.0 or ball_vel.x > 0.0):
		ai_target = clampf(_predict_landing_x(), 700.0, 1170.0)
	ai_x = move_toward(ai_x, ai_target, (360.0 + float(set_i) * 60.0) * delta)
	if state == "banner":
		state_t -= delta
		if state_t <= 0.0:
			if my_sets >= 2:
				if ctx != null:
					ctx.end_game(true, "BEACH CHAMPIONS!")
			else:
				set_i += 1
				_load_set()
		return
	if state == "serve":
		if server == 0:
			ball_pos = Vector2(player_x, GROUND_Y - 185.0 + sin(time * 4.0) * 5.0)
		else:
			ball_pos = Vector2(ai_x, GROUND_Y - 185.0 + sin(time * 4.0) * 5.0)
		state_t -= delta
		if state_t <= 0.0:
			_serve_ball()
		return
	if state == "point":
		ball_vel.y += GRAV * delta
		ball_pos += ball_vel * delta * 0.35
		if ball_pos.y > GROUND_Y - BALL_R:
			ball_pos.y = GROUND_Y - BALL_R
		state_t -= delta
		if state_t <= 0.0:
			_after_point()
		return
	# rally physics, sub-stepped so spikes cannot tunnel
	trail.append(ball_pos)
	if trail.size() > 14:
		trail.pop_front()
	var steps: int = 4
	var sdt: float = delta / float(steps)
	for s in range(steps):
		if state != "rally":
			break
		var prev: Vector2 = ball_pos
		ball_vel.y += GRAV * sdt
		ball_pos += ball_vel * sdt
		ball_spin += ball_vel.x * sdt * 0.02
		# net collision
		var crossed: bool = (prev.x < NET_X and ball_pos.x >= NET_X) \
			or (prev.x > NET_X and ball_pos.x <= NET_X)
		if crossed and ball_pos.y > NET_TOP and ball_pos.y < GROUND_Y:
			ball_pos.x = NET_X + (-BALL_R if prev.x < NET_X else BALL_R)
			ball_vel.x = -ball_vel.x * 0.22
			ball_vel.y = maxf(ball_vel.y, 60.0)
			net_fault = true
			_sfx("tap", 0.7)
			continue
		# crossing cleanly resets the touch count for the receiving side
		if crossed and ball_pos.y <= NET_TOP:
			touches_side = 0
			spiked = spiked and ball_vel.length() > 620.0
		# player contact
		var hands := Vector2(player_x, GROUND_Y - 128.0)
		if touch_cooldown <= 0.0 and ball_pos.x < NET_X - 6.0 \
				and ball_pos.distance_to(hands) < 86.0 and ball_vel.y > -260.0:
			if touches_side == 0:
				_player_bump()
			elif not _spike_window():
				_player_lob()
			continue
		# AI contact (smaller radius against spikes)
		var ai_hands := Vector2(ai_x, GROUND_Y - 128.0)
		var ai_radius: float = 52.0 if spiked else 84.0
		if touch_cooldown <= 0.0 and ball_pos.x > NET_X + 6.0 \
				and ball_pos.distance_to(ai_hands) < ai_radius and ball_vel.y > -260.0:
			_ai_touch()
			continue
		# ground = point decided
		if ball_pos.y >= GROUND_Y - BALL_R:
			ball_pos.y = GROUND_Y - BALL_R
			var in_court: bool = ball_pos.x >= COURT_L and ball_pos.x <= COURT_R
			if net_fault:
				_point(1 - last_touch, "Into the net - fault!")
			elif not in_court:
				_point(1 - last_touch, "Out! Fault.")
			elif ball_pos.x < NET_X:
				_point(1, "It drops on your sand.")
			else:
				_point(0, "It drops on their sand!")
			break
		if ball_pos.x < -90.0 or ball_pos.x > W + 90.0:
			_point(1 - last_touch, "Out! Fault.")
			break

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		dragging = true
		var p: Vector2 = press_pos(event)
		if _spike_window():
			_spike()
		player_target_x = clampf(p.x, 110.0, 585.0)
	elif event is InputEventScreenDrag and dragging:
		var p2: Vector2 = press_pos(event)
		player_target_x = clampf(p2.x, 110.0, 585.0)
	elif is_release(event):
		dragging = false

func smoke_exercise() -> Dictionary:
	# Bump a set up, then spike from the window; ball must rocket right.
	state = "rally"
	player_x = 520.0
	player_target_x = 520.0
	ball_pos = Vector2(520, GROUND_Y - 150.0)
	ball_vel = Vector2(0, 200)
	touches_side = 0
	last_touch = 1
	_player_bump()
	var bumped: bool = touches_side == 1 and ball_vel.y < 0.0
	ball_pos = Vector2(548, 300)
	ball_vel = Vector2(0, 40)
	touch_cooldown = 0.0
	var in_window: bool = _spike_window()
	_spike()
	for i in range(20):
		process_game(1.0 / 60.0)
	var ok: bool = bumped and in_window and spikes >= 1 and ball_vel.x > 300.0
	return {"ok": ok, "spikes": spikes, "digs": digs, "set": set_i}

# --- drawing ---
func _draw_player(x: float, shirt: Color, flip: float, arms_up: bool,
		phase: float) -> void:
	var hip := Vector2(x, GROUND_Y - 104.0)
	var shoulder := hip + Vector2(flip * 6.0, -76.0)
	var run: float = sin(phase) * 16.0
	draw_line(hip, Vector2(x - 34.0 - run, GROUND_Y - 4), Color(0.96, 0.76, 0.58), 17.0, true)
	draw_line(hip, Vector2(x + 34.0 + run, GROUND_Y - 4), Color(0.96, 0.76, 0.58), 17.0, true)
	rr(Rect2(hip + Vector2(-30, -16), Vector2(60, 36)), Color(0.16, 0.30, 0.55), 9)
	draw_line(hip, shoulder, shirt, 44.0, true)
	var skin := Color(0.96, 0.76, 0.58)
	if arms_up:
		draw_line(shoulder, Vector2(x - 26, GROUND_Y - 238), skin, 14.0, true)
		draw_line(shoulder, Vector2(x + 30, GROUND_Y - 242), skin, 14.0, true)
		circ(Vector2(x - 26, GROUND_Y - 240), 11, skin)
		circ(Vector2(x + 30, GROUND_Y - 244), 11, skin)
	else:
		draw_line(shoulder, Vector2(x - 44, GROUND_Y - 128), skin, 14.0, true)
		draw_line(shoulder, Vector2(x + 46, GROUND_Y - 132), skin, 14.0, true)
	var head := shoulder + Vector2(flip * 4.0, -40.0)
	circ(head, 26, skin)
	draw_arc(head, 26, PI * 1.0, PI * 2.0, 22, Color(0.20, 0.14, 0.10), 12.0, true)
	rr(Rect2(head + Vector2(-26, -14), Vector2(52, 11)), Color(0.98, 0.55, 0.22), 5)
	circ(Vector2(x, GROUND_Y + 8), 44, Color(0, 0, 0, 0.16))

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.30, 0.70, 0.95), Color(0.72, 0.90, 0.98))
	circ(Vector2(112, top_pad + 76), 46, Color(1.0, 0.90, 0.42))
	circ(Vector2(112, top_pad + 76), 66, Color(1.0, 0.90, 0.42, 0.28))
	for i in range(4):
		var cx: float = 300.0 + float(i) * 270.0 + sin(time * 0.3 + float(i)) * 14.0
		circ(Vector2(cx, top_pad + 62 + float(i % 2) * 40.0), 28, Color(1, 1, 1, 0.9))
		circ(Vector2(cx + 34, top_pad + 70 + float(i % 2) * 40.0), 22, Color(1, 1, 1, 0.9))
	# sea strip + distant sailboats
	draw_rect(Rect2(0, 392, W, 66), Color(0.16, 0.58, 0.82))
	for i in range(24):
		var wx: float = fmod(float(i) * 90.0 + time * 26.0, W + 100.0) - 50.0
		draw_arc(Vector2(wx, 420 + float(i % 3) * 14.0), 16, PI * 1.08, PI * 1.92, 12,
			Color(1, 1, 1, 0.55), 3.0, true)
	for i in range(3):
		var bx: float = 240.0 + float(i) * 380.0 + sin(time * 0.5 + float(i) * 2.0) * 10.0
		draw_colored_polygon(PackedVector2Array([Vector2(bx, 448),
			Vector2(bx + 54, 448), Vector2(bx + 42, 462), Vector2(bx + 10, 462)]),
			Color(0.85, 0.35, 0.30))
		draw_colored_polygon(PackedVector2Array([Vector2(bx + 27, 448),
			Vector2(bx + 27, 404), Vector2(bx + 50, 448)]), Color.WHITE)
	# sand court
	draw_rect(Rect2(0, 458, W, H - 458), Color(0.97, 0.86, 0.60))
	draw_rect(Rect2(0, 458, W, 14), Color(0.99, 0.92, 0.72))
	for i in range(46):
		var sx: float = fmod(float(i) * 137.0, W)
		var sy: float = 500.0 + fmod(float(i) * 71.0, 190.0)
		circ(Vector2(sx, sy), 3.5, Color(0.88, 0.74, 0.48))
	rr(Rect2(COURT_L, GROUND_Y + 6, COURT_R - COURT_L, 12), Color(0.25, 0.55, 0.90), 6)
	draw_line(Vector2(COURT_L, 520), Vector2(COURT_L, GROUND_Y + 12),
		Color(0.25, 0.55, 0.90, 0.7), 6.0)
	draw_line(Vector2(COURT_R, 520), Vector2(COURT_R, GROUND_Y + 12),
		Color(0.25, 0.55, 0.90, 0.7), 6.0)
	# palm trees
	for px in [52.0, W - 52.0]:
		var sway: float = sin(time * 1.2 + px) * 6.0
		draw_line(Vector2(px, GROUND_Y + 30), Vector2(px + sway, 330),
			Color(0.55, 0.40, 0.26), 17.0, true)
		for i in range(6):
			var ang: float = -PI * 0.92 + float(i) * PI * 0.17
			var tip := Vector2(px + sway + cos(ang) * 108.0, 330 + sin(ang) * 62.0 + 26.0)
			draw_line(Vector2(px + sway, 330), tip, Color(0.28, 0.68, 0.36), 11.0, true)
		circ(Vector2(px + sway - 12, 344), 11, Color(0.45, 0.32, 0.20))
		circ(Vector2(px + sway + 12, 346), 11, Color(0.45, 0.32, 0.20))
	# net
	rr(Rect2(NET_X - 5, NET_TOP - 16, 10, GROUND_Y - NET_TOP + 22),
		Color(0.20, 0.24, 0.34, 0.92), 4)
	var ny: float = NET_TOP + 8.0
	while ny < GROUND_Y:
		draw_line(Vector2(NET_X - 16, ny), Vector2(NET_X + 16, ny),
			Color(1, 1, 1, 0.45), 2.5)
		ny += 22.0
	rr(Rect2(NET_X - 20, NET_TOP - 18, 40, 15), Color.WHITE, 5)
	rr(Rect2(NET_X - 8, NET_TOP - 92, 16, 78), Color(0.92, 0.30, 0.28), 5)
	# landing shadow marker on the player's side
	if state == "rally" and ball_pos.x < NET_X and ball_vel.y > -80.0:
		var land_x: float = clampf(_predict_landing_x(), 40.0, NET_X - 20.0)
		ring(Vector2(land_x, GROUND_Y + 14), 26.0 + sin(time * 8.0) * 4.0,
			Color(0.92, 0.35, 0.25, 0.85), 5.0)
	# players
	var my_arms: bool = state == "rally" and ball_pos.x < NET_X \
		and absf(ball_pos.x - player_x) < 240.0
	var ai_arms: bool = state == "rally" and ball_pos.x > NET_X \
		and absf(ball_pos.x - ai_x) < 240.0
	_draw_player(player_x, Color(0.98, 0.55, 0.22), 1.0, my_arms, time * 9.0)
	_draw_player(ai_x, Color(0.25, 0.55, 0.92), -1.0, ai_arms, time * 9.0 + 2.0)
	txt("YOU", player_x, GROUND_Y + 52, 25, Color(0.80, 0.38, 0.14), 140)
	txt("OPP", ai_x, GROUND_Y + 52, 25, Color(0.16, 0.38, 0.72), 140)
	# ball trail, shadow, ball
	for i in range(trail.size()):
		var tp: Vector2 = trail[i]
		var a: float = float(i) / float(maxi(trail.size(), 1)) * 0.35
		circ(tp, 12.0, Color(1.0, 0.80, 0.45, a))
	var shadow_scale: float = clampf(1.0 - (GROUND_Y - ball_pos.y) / 700.0, 0.35, 1.0)
	circ(Vector2(ball_pos.x + 8, GROUND_Y + 14), 24.0 * shadow_scale,
		Color(0, 0, 0, 0.20))
	circ(ball_pos, BALL_R, Color.WHITE)
	draw_arc(ball_pos, BALL_R * 0.78, ball_spin, ball_spin + 2.1, 20,
		Color(0.98, 0.55, 0.22), 7.0, true)
	draw_arc(ball_pos, BALL_R * 0.78, ball_spin + PI, ball_spin + PI + 2.1, 20,
		Color(0.25, 0.55, 0.92), 7.0, true)
	ring(ball_pos, BALL_R, Color(0.55, 0.45, 0.35), 2.5)
	# spike window prompt
	if _spike_window():
		var pulse: float = 1.0 + sin(time * 14.0) * 0.07
		ring(ball_pos, 46.0 * pulse, Color(1.0, 0.45, 0.20), 7.0)
		rr(Rect2(W * 0.5 - 190, 196, 380, 72), Color(0.92, 0.38, 0.16, 0.96), 20)
		txt("TAP TO SPIKE!", W * 0.5, 246, 42, Color.WHITE, 370)
	if state == "serve":
		var sp: Vector2 = Vector2(player_x, GROUND_Y - 268) if server == 0 \
			else Vector2(ai_x, GROUND_Y - 268)
		star(sp + Vector2(0, sin(time * 5.0) * 4.0), 16, Color(1.0, 0.85, 0.30), time)
		txt("SERVE", sp.x, sp.y - 28, 24, Color(0.80, 0.45, 0.14), 130)
	# score pills
	rr(Rect2(28, top_pad + 8, 150, 78), Color(0.98, 0.55, 0.22, 0.95), 16)
	txt("%d" % my_points, 103, top_pad + 54, 48, Color.WHITE, 144)
	txt("YOU  sets %d" % my_sets, 103, top_pad + 78, 20, Color.WHITE, 144)
	rr(Rect2(W - 178, top_pad + 8, 150, 78), Color(0.25, 0.55, 0.92, 0.95), 16)
	txt("%d" % opp_points, W - 103, top_pad + 54, 48, Color.WHITE, 144)
	txt("OPP  sets %d" % opp_sets, W - 103, top_pad + 78, 20, Color.WHITE, 144)
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a2: float = 1.0 - float(d["t"]) / 0.9
		star(pos, 11.0 * a2 + 3.0, Color(col.r, col.g, col.b, a2))
	var pill := Rect2(W * 0.5 - 400, H - 58, 800, 48)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.14, 0.34, 0.55, 0.95), 15)
		txt(msg, W * 0.5, H - 26, 28, Color.WHITE, 780)
	else:
		rr(pill, Color(0, 0, 0, 0.38), 15)
		txt("Drag under the ball - bump, set, spike!", W * 0.5, H - 26, 27,
			Color(1, 1, 1, 0.95), 780)
	if state == "banner":
		txt("SET OVER!", W * 0.5, H * 0.42, 66, Color(0.98, 0.85, 0.30), 720)

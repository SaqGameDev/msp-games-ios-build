extends "res://scripts/game_base.gd"
## Darts Tavern League — portrait 720x1280. 501 countdown legs against the
## house AI, first to 3 legs takes the league. Drag to position your aim:
## the crosshair wobbles, and the wobble shrinks the longer you hold still.
## Release (or quick-tap) to throw. Land on exactly zero to take the leg;
## overshoot or leave 1 and you bust back to your visit start.

var level: int = 1  # leg number, AI sharpens each leg
var state: String = "aim"  # aim | fly | ai | banner
var state_t: float = 0.0
var player_left: int = 501
var ai_left: int = 501
var player_legs: int = 0
var ai_legs: int = 0
var darts_left: int = 3
var ai_darts_left: int = 3
var ai_visit_start: int = 501
var visit_start: int = 501
var visit_scored: int = 0
var aim_pos: Vector2 = Vector2(360, 470)
var aiming: bool = false
var press_time: float = 0.0
var still_t: float = 0.0  # seconds the aim has been held still
var last_aim: Vector2 = Vector2(360, 470)
var wobble_phase: float = 0.0
var thrown: Array = []  # {pos, mine} darts stuck in the board this visit
var fly_from: Vector2 = Vector2.ZERO
var fly_to: Vector2 = Vector2.ZERO
var fly_t: float = 0.0
var fly_mine: bool = true
var ai_timer: float = 0.0
var last_dart_text: String = ""
var particles: Array = []  # {pos, vel, t, col}
var msg: String = ""
var msg_t: float = 0.0

const BOARD_C: Vector2 = Vector2(360, 512)
const BOARD_R: float = 252.0
const SECTORS: Array = [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8,
	11, 14, 9, 12, 5]

func meta() -> Dictionary:
	return {"title": "Darts Tavern League", "tagline": "501 down to exactly zero.",
		"howto": ["Drag to aim. Hold still to steady the wobble.",
			"Release to throw - a quick tap throws wobbly!",
			"Treble 20s and bulls score big. 3 darts a visit.",
			"Hit exactly zero to win the leg. Bust = reset!"],
		"bg": Color(0.16, 0.10, 0.06), "accent": Color(0.95, 0.75, 0.30),
		"accent2": Color(0.85, 0.30, 0.25)}

func start_game() -> void:
	level = 1
	player_legs = 0
	ai_legs = 0
	_load_leg()

func _load_leg() -> void:
	player_left = 501
	ai_left = 501
	darts_left = 3
	visit_start = 501
	visit_scored = 0
	thrown = []
	state = "aim"
	aiming = false
	aim_pos = BOARD_C + Vector2(0, -BOARD_R * 0.57)
	last_aim = aim_pos
	still_t = 0.0
	last_dart_text = ""
	msg = "Leg %d: you throw first. 501 to zero!" % level
	if level == 2:
		msg = "Leg 2: the house player is warming up."
	elif level >= 4:
		msg = "Leg %d: the AI is ruthless now." % level
	msg_t = 2.8
	_update_hud()

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("LEG %d   LEGS YOU %d - %d AI" % [level, player_legs, ai_legs])

func _wobble_amp() -> float:
	var base: float = 34.0 + float(level) * 2.0
	var steady: float = clampf(still_t / 1.6, 0.0, 1.0)
	return lerpf(base, 5.0, steady)

func _wobble_offset() -> Vector2:
	var amp: float = _wobble_amp()
	return Vector2(sin(wobble_phase * 2.3) + sin(wobble_phase * 5.1) * 0.45,
		cos(wobble_phase * 1.9) + sin(wobble_phase * 4.3) * 0.45) * amp * 0.62

func _score_at(p: Vector2) -> Dictionary:
	# Returns {score, label} for a dart landing at p.
	var rel: Vector2 = p - BOARD_C
	var r: float = rel.length() / BOARD_R
	if r > 1.0:
		return {"score": 0, "label": "MISS"}
	if r < 0.075:
		return {"score": 50, "label": "BULLSEYE 50!"}
	if r < 0.17:
		return {"score": 25, "label": "OUTER BULL 25"}
	var ang: float = atan2(rel.x, -rel.y)  # 0 at top, clockwise
	if ang < 0.0:
		ang += TAU
	var idx: int = int(floor((ang + PI / 20.0) / (TAU / 20.0))) % 20
	var base: int = int(SECTORS[idx])
	if r >= 0.90:
		return {"score": base * 2, "label": "DOUBLE %d" % base}
	if r >= 0.50 and r <= 0.62:
		return {"score": base * 3, "label": "TREBLE %d" % base}
	return {"score": base, "label": "%d" % base}

func _point_for_score(need: int) -> Vector2:
	# A board point that scores exactly `need` (for AI checkouts / hints).
	if need == 50:
		return BOARD_C
	if need == 25:
		return BOARD_C + Vector2(BOARD_R * 0.12, 0)
	if need >= 1 and need <= 20:
		return _sector_point(need, 0.76)
	if need % 2 == 0 and need / 2 >= 1 and need / 2 <= 20:
		return _sector_point(need / 2, 0.95)
	if need % 3 == 0 and need / 3 >= 1 and need / 3 <= 20:
		return _sector_point(need / 3, 0.56)
	return BOARD_C + Vector2(0, -BOARD_R * 0.56)  # treble 20

func _sector_point(base: int, r_frac: float) -> Vector2:
	var idx: int = SECTORS.find(base)
	if idx < 0:
		idx = 0
	var ang: float = float(idx) * TAU / 20.0
	return BOARD_C + Vector2(sin(ang), -cos(ang)) * BOARD_R * r_frac

func _checkout_hint() -> String:
	if player_left > 170 or player_left == 1:
		return ""
	if player_left <= 60:
		var d: Dictionary = _score_at(_point_for_score(player_left))
		if int(d["score"]) == player_left:
			return "Checkout: %s" % str(d["label"])
	return "Set up a finish!"

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-180, 180),
			rng.randf_range(-280, -40)), "t": 0.0, "col": col})

func _throw_dart_at(p: Vector2, mine: bool) -> void:
	fly_from = Vector2(W * 0.5, H - 210.0) if mine else Vector2(W - 90.0, 330.0)
	fly_to = p
	fly_t = 0.0
	fly_mine = mine
	state = "fly"
	ctx.sfx("jump", 1.35)

func _resolve_dart() -> void:
	var d: Dictionary = _score_at(fly_to)
	var scored: int = int(d["score"])
	var label: String = str(d["label"])
	thrown.append({"pos": fly_to, "mine": fly_mine})
	ctx.sfx("hit", 0.85)
	if fly_mine:
		last_dart_text = label
		var new_left: int = player_left - scored
		if new_left < 0 or new_left == 1:
			# bust: whole visit wiped, back to visit start
			ctx.add_score(-visit_scored)
			player_left = visit_start
			visit_scored = 0
			darts_left = 0
			ctx.sfx("bad")
			msg = "BUST with %s! Back to %d." % [label, visit_start]
			msg_t = 2.2
			_end_player_visit()
			return
		player_left = new_left
		visit_scored += scored
		darts_left -= 1
		ctx.add_score(scored)
		if scored >= 40:
			ctx.sfx("coin", 1.1)
			_burst(fly_to, Color(1.0, 0.85, 0.35), 14)
			msg = "%s! %d left." % [label, player_left]
		else:
			msg = "%s - %d left." % [label, player_left]
		msg_t = 1.6
		if player_left == 0:
			_leg_won(true)
			return
		if darts_left <= 0:
			_end_player_visit()
		else:
			state = "aim"
			still_t = 0.0
			aiming = false
	else:
		var ai_new: int = ai_left - scored
		if ai_new < 0 or ai_new == 1:
			ai_left = ai_visit_start
			ai_darts_left = 0
			msg = "AI busts with %s! Back to %d." % [label, ai_visit_start]
			msg_t = 2.0
			_end_ai_visit()
			return
		ai_left = ai_new
		ai_darts_left -= 1
		msg = "AI hits %s - %d left." % [label, ai_left]
		msg_t = 1.5
		if ai_left == 0:
			_leg_won(false)
			return
		if ai_darts_left <= 0:
			_end_ai_visit()
		else:
			state = "ai"
			ai_timer = 0.85
	_update_hud()

func _end_player_visit() -> void:
	thrown = []
	ai_darts_left = 3
	ai_visit_start = ai_left
	state = "ai"
	ai_timer = 1.0
	msg = "AI to throw - %d to get." % ai_left
	msg_t = 1.6
	_update_hud()

func _end_ai_visit() -> void:
	thrown = []
	darts_left = 3
	visit_start = player_left
	visit_scored = 0
	state = "aim"
	aiming = false
	still_t = 0.0
	var hint: String = _checkout_hint()
	msg = "Your throw - %d left. %s" % [player_left, hint]
	msg_t = 2.0
	_update_hud()

func _leg_won(mine: bool) -> void:
	if mine:
		player_legs += 1
		var bonus: int = 400 + level * 120
		ctx.add_score(bonus)
		ctx.sfx("win")
		msg = "LEG WON! Checkout bonus +%d" % bonus
		_burst(BOARD_C, Color(0.50, 1.0, 0.60), 26)
	else:
		ai_legs += 1
		ctx.sfx("lose")
		msg = "AI takes the leg."
	msg_t = 2.2
	state = "banner"
	state_t = 2.1
	_update_hud()

func _ai_throw() -> void:
	var target: Vector2
	if ai_left <= 60:
		target = _point_for_score(ai_left)
	elif ai_left <= 110:
		target = _point_for_score(60) if ai_left - 60 != 1 else _sector_point(19, 0.56)
	else:
		target = _sector_point(20, 0.56)
	# AI error shrinks every leg
	var sigma: float = maxf(15.0, 46.0 - float(level) * 6.0)
	var err: Vector2 = Vector2(rng.randf_range(-sigma, sigma),
		rng.randf_range(-sigma, sigma))
	_throw_dart_at(target + err, false)

func process_game(delta: float) -> void:
	super.process_game(delta)
	wobble_phase += delta
	if msg_t > 0.0:
		msg_t -= delta
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 700.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.85:
			kept.append(d)
	particles = kept
	if state == "aim" and aiming:
		if aim_pos.distance_to(last_aim) < 2.5:
			still_t += delta
		else:
			still_t = maxf(still_t - delta * 2.5, 0.0)
		last_aim = aim_pos
	elif state == "fly":
		fly_t += delta / 0.34
		if fly_t >= 1.0:
			_resolve_dart()
	elif state == "ai":
		ai_timer -= delta
		if ai_timer <= 0.0:
			_ai_throw()
	elif state == "banner":
		state_t -= delta
		if state_t <= 0.0:
			if player_legs >= 3:
				ctx.end_game(true, "TAVERN LEAGUE CHAMPION!")
			elif ai_legs >= 3:
				ctx.end_game(false, "AI WINS THE LEAGUE %d-%d" % [ai_legs, player_legs])
			else:
				level += 1
				_load_leg()

func handle_input(event: InputEvent) -> void:
	if state != "aim":
		return
	if is_press(event):
		var p: Vector2 = press_pos(event)
		aiming = true
		press_time = time
		still_t = 0.0
		aim_pos = p + Vector2(0, -86)
		last_aim = aim_pos
		ctx.sfx("tap", 0.9)
	elif event is InputEventScreenDrag and aiming:
		var p2: Vector2 = press_pos(event)
		aim_pos = p2 + Vector2(0, -86)
	elif is_release(event) and aiming:
		aiming = false
		# release throws; a quick tap throws with full wobble
		var landing: Vector2 = aim_pos + _wobble_offset()
		_throw_dart_at(landing, true)

func smoke_exercise() -> Dictionary:
	# Bullseye from 501, then a bust: 10 left, treble 20 must reset to 10.
	player_legs = 0
	ai_legs = 0
	_load_leg()
	_throw_dart_at(BOARD_C, true)
	for i in range(60):
		process_game(1.0 / 60.0)
		if state == "aim":
			break
	var after_bull: int = player_left
	player_left = 10
	visit_start = 10
	visit_scored = 0
	darts_left = 3
	state = "aim"
	_throw_dart_at(_sector_point(20, 0.56), true)
	for i in range(90):
		process_game(1.0 / 60.0)
		if state == "ai":
			break
	var ok: bool = after_bull == 451 and player_left == 10 and state == "ai"
	var left_now: int = player_left
	start_game()
	return {"ok": ok, "after_bull": after_bull, "after_bust": left_now,
		"level": level, "score": ctx.score}

# --- drawing ---
func _draw_board() -> void:
	# cabinet + surround
	rr(Rect2(BOARD_C - Vector2(BOARD_R + 46, BOARD_R + 46),
		Vector2((BOARD_R + 46) * 2, (BOARD_R + 46) * 2)), Color(0.30, 0.19, 0.10), 26)
	circ(BOARD_C, BOARD_R + 30, Color(0.10, 0.10, 0.12))
	# sectors
	for idx in range(20):
		var a0: float = float(idx) * TAU / 20.0 - PI / 20.0
		var a1: float = float(idx + 1) * TAU / 20.0 - PI / 20.0
		var dark: bool = idx % 2 == 0
		var base_col: Color = Color(0.13, 0.12, 0.13) if dark \
			else Color(0.92, 0.85, 0.68)
		var ring_col: Color = Color(0.82, 0.22, 0.20) if dark \
			else Color(0.16, 0.55, 0.32)
		_draw_wedge(a0, a1, 0.17, 1.0, base_col)
		_draw_wedge(a0, a1, 0.90, 1.0, ring_col)
		_draw_wedge(a0, a1, 0.50, 0.62, ring_col)
	# wire rings + bull
	for frac in [0.17, 0.50, 0.62, 0.90, 1.0]:
		var f: float = float(frac)
		ring(BOARD_C, BOARD_R * f, Color(0.75, 0.78, 0.82, 0.8), 2.5)
	circ(BOARD_C, BOARD_R * 0.17, Color(0.16, 0.55, 0.32))
	circ(BOARD_C, BOARD_R * 0.075, Color(0.85, 0.20, 0.18))
	ring(BOARD_C, BOARD_R * 0.075, Color(0.75, 0.78, 0.82, 0.8), 2.5)
	# numbers
	for idx in range(20):
		var ang: float = float(idx) * TAU / 20.0
		var np: Vector2 = BOARD_C + Vector2(sin(ang), -cos(ang)) * (BOARD_R + 17.0)
		txt(str(int(SECTORS[idx])), np.x, np.y + 9, 25, Color(0.95, 0.88, 0.70), 52)

func _draw_wedge(a0: float, a1: float, r0: float, r1: float, col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	var steps: int = 4
	for i in range(steps + 1):
		var a: float = lerpf(a0, a1, float(i) / float(steps))
		pts.append(BOARD_C + Vector2(sin(a), -cos(a)) * BOARD_R * r1)
	for i in range(steps, -1, -1):
		var a2: float = lerpf(a0, a1, float(i) / float(steps))
		pts.append(BOARD_C + Vector2(sin(a2), -cos(a2)) * BOARD_R * r0)
	draw_colored_polygon(pts, col)

func _draw_dart(p: Vector2, mine: bool, scale_f: float) -> void:
	var flight: Color = Color(0.92, 0.30, 0.25) if mine else Color(0.30, 0.55, 0.95)
	var tail: Vector2 = p + Vector2(34, 40) * scale_f
	draw_line(p, tail, Color(0.80, 0.82, 0.86), 6.0 * scale_f, true)
	var f1: PackedVector2Array = PackedVector2Array([tail,
		tail + Vector2(26, 4) * scale_f, tail + Vector2(8, 22) * scale_f])
	var f2: PackedVector2Array = PackedVector2Array([tail,
		tail + Vector2(2, 28) * scale_f, tail + Vector2(22, 24) * scale_f])
	draw_colored_polygon(f1, flight)
	draw_colored_polygon(f2, flight.darkened(0.25))
	circ(p, 4.5 * scale_f, Color(0.25, 0.25, 0.28))

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.24, 0.15, 0.09), Color(0.13, 0.08, 0.05))
	# tavern wall planks + hanging lamps
	for i in range(8):
		draw_line(Vector2(float(i) * 96.0, top_pad), Vector2(float(i) * 96.0, H),
			Color(0, 0, 0, 0.22), 4.0)
	for i in range(3):
		var lx: float = 130.0 + float(i) * 230.0
		draw_line(Vector2(lx, top_pad), Vector2(lx, top_pad + 42),
			Color(0.10, 0.08, 0.06), 5.0)
		circ(Vector2(lx, top_pad + 58), 17, Color(1.0, 0.82, 0.45))
		circ(Vector2(lx, top_pad + 58), 34, Color(1.0, 0.82, 0.45, 0.16))
	# chalk scoreboard
	var sb: Rect2 = Rect2(46, 824, W - 92, 150)
	rr(sb, Color(0.10, 0.20, 0.16), 16)
	rr_outline(sb, Color(0.55, 0.38, 0.20), 16, 6)
	txt("YOU", 190, 876, 30, Color(0.75, 0.95, 0.80), 220)
	txt("AI", W - 190, 876, 30, Color(0.75, 0.85, 1.0), 220)
	txt("%d" % player_left, 190, 946, 64, Color.WHITE, 260)
	txt("%d" % ai_left, W - 190, 946, 64, Color.WHITE, 260)
	draw_line(Vector2(W * 0.5, 844), Vector2(W * 0.5, 956),
		Color(1, 1, 1, 0.35), 3.0)
	# leg pips
	for i in range(3):
		circ(Vector2(150.0 + float(i) * 40.0, 1006), 13,
			Color(0.45, 1.0, 0.55) if i < player_legs else Color(1, 1, 1, 0.20))
		circ(Vector2(W - 230.0 + float(i) * 40.0, 1006), 13,
			Color(0.45, 0.70, 1.0) if i < ai_legs else Color(1, 1, 1, 0.20))
	txt("LEGS", W * 0.5, 1016, 26, Color(1, 1, 1, 0.85), 160)
	_draw_board()
	# stuck darts
	for t in thrown:
		var td: Dictionary = t
		var tp: Vector2 = td["pos"]
		_draw_dart(tp, bool(td["mine"]), 0.85)
	# flying dart grows toward the board
	if state == "fly":
		var t: float = clampf(fly_t, 0.0, 1.0)
		var fp: Vector2 = fly_from.lerp(fly_to, t)
		fp.y -= sin(t * PI) * 60.0
		_draw_dart(fp, fly_mine, lerpf(1.7, 0.85, t))
	# aim crosshair with wobble + steadiness ring
	if state == "aim":
		var ap: Vector2 = aim_pos + _wobble_offset()
		var amp: float = _wobble_amp()
		ring(ap, amp + 16.0, Color(1.0, 0.80, 0.30, 0.55), 3.5)
		ring(ap, 17.0, Color(1.0, 0.80, 0.30), 4.5)
		draw_line(ap + Vector2(-30, 0), ap + Vector2(-9, 0),
			Color(1.0, 0.80, 0.30), 4.0, true)
		draw_line(ap + Vector2(9, 0), ap + Vector2(30, 0),
			Color(1.0, 0.80, 0.30), 4.0, true)
		draw_line(ap + Vector2(0, -30), ap + Vector2(0, -9),
			Color(1.0, 0.80, 0.30), 4.0, true)
		draw_line(ap + Vector2(0, 9), ap + Vector2(0, 30),
			Color(1.0, 0.80, 0.30), 4.0, true)
		var steady: float = clampf(still_t / 1.6, 0.0, 1.0)
		draw_arc(ap, 44.0, -PI * 0.5, -PI * 0.5 + steady * TAU, 36,
			Color(0.45, 1.0, 0.60), 6.0, true)
		if aiming and steady > 0.85:
			txt("STEADY!", ap.x, ap.y - 62, 28, Color(0.45, 1.0, 0.60), 200)
	# darts in hand
	if state == "aim" or state == "fly":
		for i in range(darts_left):
			_draw_dart(Vector2(120.0 + float(i) * 64.0, 1086), true, 1.05)
		txt("DARTS", 184, 1180, 24, Color(1, 1, 1, 0.85), 180)
	if last_dart_text != "" and (state == "aim" or state == "ai"):
		txt("Last: " + last_dart_text, W - 170, 1110, 30,
			Color(1.0, 0.88, 0.45), 320)
	var hint2: String = _checkout_hint()
	if hint2 != "" and state == "aim":
		txt(hint2, W - 170, 1156, 27, Color(0.55, 1.0, 0.70), 340)
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.85
		star(pos, 10.0 * a + 3.0, Color(col.r, col.g, col.b, a))
	# message / hint pill
	var pill: Rect2 = Rect2(30, H - 62, W - 60, 50)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.16, 0.10, 0.05, 0.96), 17)
		txt(msg, W * 0.5, H - 29, 26, Color.WHITE, W - 84)
	else:
		rr(pill, Color(0, 0, 0, 0.42), 17)
		var hint: String = "Drag to aim, hold still, release to throw!"
		if state == "ai":
			hint = "AI is throwing..."
		txt(hint, W * 0.5, H - 29, 26, Color(1, 1, 1, 0.95), W - 84)
	if state == "banner":
		txt("LEG DONE!", W * 0.5, H * 0.40, 60, Color(0.50, 1.0, 0.60), 560)

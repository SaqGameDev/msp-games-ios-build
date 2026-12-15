extends "res://scripts/game_base.gd"
## Clock Reading Railway — landscape 1280x720. You are the station clock
## keeper. The departure board shows when each train leaves; set the big
## analog station clock to exactly that time with the hour and minute
## buttons, then ring DEPART. Five trains, each with trickier minutes.
## Wrong departures and missed trains cost hearts.

const DESTINATIONS: Array = ["Maple Town", "Harbor City", "Pine Valley", "Sunny Port", "Capital City"]
const ROUND_TIME: Array = [80.0, 75.0, 70.0, 65.0, 65.0]
const BTN_LABELS: Array = ["-1 HOUR", "+1 HOUR", "-5 MIN", "+5 MIN", "-1 MIN", "+1 MIN"]
const BTN_DELTAS: Array = [-60, 60, -5, 5, -1, 1]
const CLOCK_C: Vector2 = Vector2(322, 408)
const CLOCK_R: float = 196.0

var round_i: int = 0
var hearts: int = 3
var departed: int = 0
var target_min: int = 270      # minutes since 12:00, 0..719
var clock_min: int = 60        # what the analog clock currently shows
var time_left: float = 80.0
var state: String = "play"
var state_t: float = 0.0
var train_x: float = -260.0
var flash_btn: int = -1
var flash_t: float = 0.0
var shake_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
	return {"title": "Clock Reading Railway", "tagline": "Set the station clock, send the train!",
		"howto": ["The board shows the departure time.", "Use the buttons to set the analog clock to match.",
			"Short hand = hours, long hand = minutes.",
			"Press DEPART when exact. Send all 5 trains!"],
		"bg": Color(0.10, 0.16, 0.34), "accent": Color(0.99, 0.80, 0.35),
		"accent2": Color(0.92, 0.45, 0.38)}

func start_game() -> void:
	round_i = 0
	hearts = 3
	departed = 0
	particles = []
	_setup_round()
	msg = "First train to %s leaves at %s. Set the clock!" % [
		str(DESTINATIONS[0]), _fmt(target_min)]
	msg_t = 3.4

func _fmt(mins: int) -> String:
	var m: int = ((mins % 720) + 720) % 720
	var h: int = m / 60
	var hour12: int = h % 12
	if hour12 == 0:
		hour12 = 12
	return "%d:%02d" % [hour12, m % 60]

func _setup_round() -> void:
	state = "play"
	shake_t = 0.0
	flash_btn = -1
	train_x = 860.0
	var hour: int = rng.randi_range(1, 12) % 12
	var minute: int = 0
	match round_i:
		0:
			minute = [0, 30][rng.randi_range(0, 1)]
		1:
			minute = [0, 15, 30, 45][rng.randi_range(0, 3)]
		2:
			minute = rng.randi_range(0, 11) * 5
		3:
			minute = rng.randi_range(0, 11) * 5
		_:
			minute = rng.randi_range(0, 59)
	target_min = hour * 60 + minute
	# Start the clock clearly wrong, but within reach of the buttons.
	var offset: int = 0
	match round_i:
		0:
			offset = [60, 120, 180, 660, 600][rng.randi_range(0, 4)]
		1:
			offset = [45, 90, 135, 675, 630][rng.randi_range(0, 4)]
		2:
			offset = rng.randi_range(25, 150)
			if rng.randf() < 0.5:
				offset = -offset
		_:
			offset = rng.randi_range(17, 170)
			if rng.randf() < 0.5:
				offset = -offset
	clock_min = ((target_min + offset) % 720 + 720) % 720
	time_left = float(ROUND_TIME[round_i])
	_update_hud()

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("TRAIN %d/5   DEPARTED %d   HEARTS %d   %ds" % [round_i + 1,
		departed, hearts, int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _add(n: int) -> void:
	if ctx != null:
		ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-230, 230),
			rng.randf_range(-330, -60)), "t": 0.0, "col": col})

func _btn_rect(i: int) -> Rect2:
	var col: int = i % 2
	var row: int = i / 2
	return Rect2(606.0 + float(col) * 322.0, 288.0 + float(row) * 96.0, 302.0, 84.0)

func _depart_rect() -> Rect2:
	return Rect2(606, 584, 624, 92)

func _adjust(delta_min: int, btn: int = -1) -> void:
	if state != "play":
		return
	clock_min = ((clock_min + delta_min) % 720 + 720) % 720
	flash_btn = btn
	flash_t = 0.22
	_sfx("ui", 1.15 if delta_min > 0 else 0.9)
	_burst(CLOCK_C, Color(0.99, 0.85, 0.45), 3)

func _signed_diff() -> int:
	# Minutes the clock must move forward to reach the target, in -360..360.
	var d: int = ((target_min - clock_min) % 720 + 720) % 720
	if d > 360:
		d -= 720
	return d

func _check_departure() -> void:
	if state != "play":
		return
	if clock_min == target_min:
		departed += 1
		var bonus: int = 250 + int(time_left) * 4
		_add(bonus)
		state = "depart"
		state_t = 2.4
		train_x = 40.0
		_sfx("win", 0.98 + float(round_i) * 0.05)
		_sfx("power", 0.8)
		_burst(Vector2(920, 560), Color(0.99, 0.85, 0.45), 26)
		msg = "Exactly %s! The %s train departs. +%d" % [_fmt(target_min), str(DESTINATIONS[round_i]), bonus]
		msg_t = 2.6
		_update_hud()
	else:
		hearts -= 1
		shake_t = 0.6
		_sfx("bad")
		var d: int = _signed_diff()
		var size_word: String = "a little"
		if absi(d) > 60:
			size_word = "much"
		elif absi(d) > 15:
			size_word = "quite a bit"
		if d > 0:
			msg = "Not yet! Your clock is %s slow for the %s train." % [
				size_word, _fmt(target_min)]
		else:
			msg = "Too soon! Your clock is %s fast for the %s train." % [
				size_word, _fmt(target_min)]
		msg_t = 3.0
		_update_hud()
		if hearts <= 0:
			state = "over"
			if ctx != null:
				ctx.end_game(false, "STATION IN CHAOS")

func _advance() -> void:
	round_i += 1
	if round_i >= 5:
		state = "over"
		if ctx != null:
			ctx.end_game(true, "ALL TRAINS ON TIME!")
		return
	_setup_round()
	msg = "Next: %s at %s. Reset the clock!" % [str(DESTINATIONS[round_i]), _fmt(target_min)]
	msg_t = 3.2

func _missed_train() -> void:
	hearts -= 1
	_sfx("hurt")
	if hearts <= 0:
		state = "over"
		msg = "The %s train left without your signal..." % str(DESTINATIONS[round_i])
		msg_t = 3.0
		_update_hud()
		if ctx != null:
			ctx.end_game(false, "TOO MANY MISSED TRAINS")
		return
	time_left = 35.0
	msg = "You missed the slot! Heart lost - 35s to set %s." % _fmt(target_min)
	msg_t = 3.2
	_update_hud()

func process_game(delta: float) -> void:
	time += delta
	if msg_t > 0.0:
		msg_t -= delta
	if flash_t > 0.0:
		flash_t -= delta
	if shake_t > 0.0:
		shake_t -= delta
	if state == "play":
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			_missed_train()
		_update_hud()
	elif state == "depart":
		state_t -= delta
		train_x += delta * 520.0
		if state_t <= 0.0:
			_advance()
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 600.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 1.05:
			kept.append(d)
	particles = kept

func handle_input(event: InputEvent) -> void:
	if not is_press(event):
		return
	var p: Vector2 = press_pos(event)
	if _depart_rect().has_point(p):
		_check_departure()
		return
	for i in range(6):
		if _btn_rect(i).has_point(p):
			_adjust(int(BTN_DELTAS[i]), i)
			return

func smoke_exercise() -> Dictionary:
	# Drive the clock to the target with the real buttons, then depart.
	var guard: int = 0
	while clock_min != target_min and guard < 900:
		guard += 1
		var d: int = _signed_diff()
		var btn: int = 5
		if d >= 60:
			btn = 1
		elif d >= 5:
			btn = 3
		elif d >= 1:
			btn = 5
		elif d <= -60:
			btn = 0
		elif d <= -5:
			btn = 2
		else:
			btn = 4
		handle_input(_fake_press(_btn_rect(btn).get_center()))
	var set_ok: bool = clock_min == target_min
	handle_input(_fake_press(_depart_rect().get_center()))
	var ok: bool = set_ok and departed == 1 and state == "depart"
	if ok:
		_advance()
	return {"ok": ok and round_i == 1, "departed": departed, "target": _fmt(target_min)}

func _fake_press(p: Vector2) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.pressed = true
	e.position = p
	return e

func _draw_clock() -> void:
	var shake: float = sin(time * 64.0) * 5.0 if shake_t > 0.0 else 0.0
	var c: Vector2 = CLOCK_C + Vector2(shake, 0)
	# post and housing
	rr(Rect2(c.x - 16, c.y + CLOCK_R - 6, 32, 92), Color(0.30, 0.24, 0.20), 8)
	circ(c + Vector2(0, 10), CLOCK_R + 18.0, Color(0, 0, 0, 0.35))
	circ(c, CLOCK_R + 16.0, Color(0.72, 0.30, 0.26))
	circ(c, CLOCK_R + 4.0, Color(0.99, 0.80, 0.35))
	circ(c, CLOCK_R, Color(0.99, 0.97, 0.90))
	# minute ticks and hour numbers
	for i in range(60):
		var ang: float = float(i) * TAU / 60.0 - PI * 0.5
		var is_hour: bool = i % 5 == 0
		var r0: float = CLOCK_R - (26.0 if is_hour else 14.0)
		draw_line(c + Vector2(cos(ang), sin(ang)) * r0, c + Vector2(cos(ang), sin(ang)) * (CLOCK_R - 8.0),
			Color(0.22, 0.24, 0.34), 6.0 if is_hour else 3.0, true)
	for h in range(1, 13):
		var ang2: float = float(h) * TAU / 12.0 - PI * 0.5
		var p: Vector2 = c + Vector2(cos(ang2), sin(ang2)) * (CLOCK_R - 52.0)
		txt(str(h), p.x, p.y + 15, 40, Color(0.16, 0.20, 0.36), 70)
	# hands: short hour hand, long minute hand
	var hour_frac: float = float(clock_min) / 720.0
	var min_frac: float = float(clock_min % 60) / 60.0
	var h_ang: float = hour_frac * TAU - PI * 0.5
	var m_ang: float = min_frac * TAU - PI * 0.5
	draw_line(c, c + Vector2(cos(h_ang), sin(h_ang)) * CLOCK_R * 0.52, Color(0.16, 0.20, 0.36), 17.0, true)
	draw_line(c, c + Vector2(cos(m_ang), sin(m_ang)) * CLOCK_R * 0.80, Color(0.78, 0.28, 0.24), 11.0, true)
	circ(c, 17, Color(0.99, 0.80, 0.35))
	circ(c, 8, Color(0.45, 0.32, 0.10))
	# glass highlight
	draw_arc(c, CLOCK_R - 24.0, PI * 1.12, PI * 1.52, 28, Color(1, 1, 1, 0.55), 13.0, true)
	txt("STATION CLOCK", c.x, c.y - CLOCK_R - 34.0, 26, Color(1, 1, 1, 0.92), 340)

func _draw_train(x: float) -> void:
	var base_y: float = 668.0
	# locomotive
	rr(Rect2(x, base_y - 74, 190, 58), Color(0.30, 0.52, 0.78), 14)
	rr(Rect2(x + 128, base_y - 116, 62, 104), Color(0.24, 0.42, 0.66), 12)
	rr(Rect2(x + 140, base_y - 104, 38, 34), Color(0.78, 0.90, 0.99), 7)
	rr(Rect2(x + 16, base_y - 104, 30, 34), Color(0.22, 0.24, 0.34), 7)
	rr(Rect2(x - 8, base_y - 30, 214, 18), Color(0.85, 0.36, 0.32), 8)
	star(Vector2(x + 66, base_y - 45), 20, Color(0.99, 0.85, 0.45), 0.0)
	for wx in [x + 36.0, x + 96.0, x + 156.0]:
		circ(Vector2(wx, base_y - 12), 17, Color(0.18, 0.20, 0.28))
		circ(Vector2(wx, base_y - 12), 7, Color(0.85, 0.80, 0.70))
	# carriage behind
	rr(Rect2(x - 196, base_y - 88, 176, 72), Color(0.42, 0.72, 0.50), 14)
	for i in range(3):
		rr(Rect2(x - 176.0 + float(i) * 56.0, base_y - 74, 40, 34), Color(0.85, 0.93, 0.99), 7)
	for wx2 in [x - 156.0, x - 64.0]:
		circ(Vector2(wx2, base_y - 12), 17, Color(0.18, 0.20, 0.28))
		circ(Vector2(wx2, base_y - 12), 7, Color(0.85, 0.80, 0.70))
	if state == "depart":
		for i in range(4):
			var sx: float = x + 31.0 - float(i) * 26.0
			var sy: float = base_y - 118.0 - float(i) * 16.0
			circ(Vector2(sx, sy), 13.0 + float(i) * 5.0, Color(1, 1, 1, 0.55))

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.14, 0.24, 0.52), Color(0.55, 0.48, 0.62))
	# dusk sky, moon, distant rooftops
	circ(Vector2(1180, 150), 38, Color(0.99, 0.95, 0.80))
	circ(Vector2(1164, 140), 32, Color(0.20, 0.30, 0.56))
	for i in range(40):
		var sx: float = fmod(float(i) * 173.0, W)
		var sy: float = 104.0 + fmod(float(i) * 97.0, 190.0)
		circ(Vector2(sx, sy), 2.0, Color(1, 1, 1, 0.5))
	for i in range(6):
		var bx: float = float(i) * 226.0 - 30.0
		var bh: float = 90.0 + fmod(float(i) * 67.0, 80.0)
		rr(Rect2(bx, 560.0 - bh, 190, bh + 110), Color(0.16, 0.20, 0.38, 0.85), 6)
		for wy in range(3):
			for wx in range(3):
				if (i + wy + wx) % 3 != 0:
					rr(Rect2(bx + 26.0 + float(wx) * 56.0, 584.0 - bh + float(wy) * 52.0, 26, 32),
						Color(0.99, 0.82, 0.45, 0.85), 4)
	# platform and track
	rr(Rect2(0, 600, W, 120), Color(0.34, 0.30, 0.34), 0)
	rr(Rect2(0, 600, W, 14), Color(0.99, 0.80, 0.35), 0)
	for i in range(22):
		rr(Rect2(14.0 + float(i) * 60.0, 676, 38, 12), Color(0.42, 0.32, 0.22), 4)
	draw_line(Vector2(0, 664), Vector2(W, 664), Color(0.82, 0.84, 0.88), 6.0, true)
	draw_line(Vector2(0, 690), Vector2(W, 690), Color(0.82, 0.84, 0.88), 6.0, true)
	_draw_clock()
	# departure board
	var board := Rect2(606, 108, 624, 162)
	rr(board, Color(0.08, 0.12, 0.26, 0.96), 18)
	rr_outline(board, Color(0.99, 0.80, 0.35), 18, 4)
	txt("DEPARTURES", 918, 150, 30, Color(0.99, 0.85, 0.45), 580)
	txt(str(DESTINATIONS[round_i]), 918, 208, 52, Color.WHITE, 580)
	txt("leaves at  %s" % _fmt(target_min), 918, 256, 42, Color(0.62, 0.95, 0.72), 580)
	# hearts and countdown on the board corner
	for i in range(3):
		var hx: float = 646.0 + float(i) * 42.0
		var hcol: Color = Color(0.94, 0.40, 0.44) if i < hearts else Color(1, 1, 1, 0.22)
		circ(Vector2(hx - 9, 136), 11, hcol)
		circ(Vector2(hx + 9, 136), 11, hcol)
		var tri := PackedVector2Array([Vector2(hx - 18, 143), Vector2(hx + 18, 143), Vector2(hx, 167)])
		draw_colored_polygon(tri, hcol)
	var total: float = float(ROUND_TIME[round_i])
	var tfrac: float = clampf(time_left / total, 0.0, 1.0)
	rr(Rect2(1066, 124, 140, 18), Color(1, 1, 1, 0.18), 9)
	rr(Rect2(1066, 124, 140.0 * tfrac, 18),
		Color(0.62, 0.95, 0.72) if time_left > 15.0 else Color(0.95, 0.42, 0.38), 9)
	# adjust buttons
	for i in range(6):
		var r: Rect2 = _btn_rect(i)
		var is_plus: bool = int(BTN_DELTAS[i]) > 0
		var bg: Color = Color(0.30, 0.58, 0.86) if is_plus else Color(0.55, 0.44, 0.78)
		if i == flash_btn and flash_t > 0.0:
			bg = bg.lightened(0.35)
		rr(Rect2(r.position + Vector2(0, 6), r.size), Color(0, 0, 0, 0.35), 16)
		rr(r, bg, 16)
		rr_outline(r, Color(1, 1, 1, 0.85), 16, 3)
		txt(str(BTN_LABELS[i]), r.get_center().x, r.get_center().y + 16, 42, Color.WHITE, 290)
	# depart button
	var dr: Rect2 = _depart_rect()
	var dcol: Color = Color(0.42, 0.78, 0.42) if state == "play" \
		else Color(0.45, 0.48, 0.45)
	rr(Rect2(dr.position + Vector2(0, 6), dr.size), Color(0, 0, 0, 0.35), 18)
	rr(dr, dcol, 18)
	rr_outline(dr, Color.WHITE, 18, 3)
	txt("DEPART!", dr.get_center().x, dr.get_center().y + 18, 52, Color.WHITE, 600)
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 1.05
		circ(pos, 6.0 * a + 2.0, Color(col.r, col.g, col.b, a))
	var pill := Rect2(60, 614, 500, 46)
	rr(pill, Color(0.08, 0.12, 0.28, 0.94), 14)
	var line: String = msg if msg_t > 0.0 and msg != "" else "Short hand hours, long hand minutes."
	txt(line, 310, 644, 23, Color.WHITE, 480)
	# The departing train rolls across the foreground track.
	if state == "depart":
		_draw_train(train_x)

extends "res://scripts/game_base.gd"
## Binary Bit Workshop — landscape 1280x720. Flip the chunky bit switches
## on the workbench so their place values add up to the target number,
## then press CHECK. Benches grow from 4 bits to 6 to 8. Build 12 target
## numbers to win; a wrong CHECK costs a heart. 240 seconds on the clock.

const LEVEL_BITS: Array = [4, 6, 8]
const GOAL: int = 12
const TIME_LIMIT: float = 240.0

var level: int = 0
var hearts: int = 3
var solved: int = 0
var streak: int = 0
var time_left: float = TIME_LIMIT
var state: String = "play"  # play | feedback | over
var state_t: float = 0.0
var target: int = 13
var bits: Array = []  # bools, index 0 = highest place value
var last_check_ok: bool = false
var checks: int = 0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
	return {"title": "Binary Bit Workshop",
		"tagline": "Flip the bits. Build the number!",
		"howto": ["Each switch is worth its place value: 8, 4, 2, 1...",
			"Flip switches ON so the values add up to the target.",
			"Press CHECK when your total matches the target.",
			"Build 12 numbers. Wrong checks cost a heart!"],
		"bg": Color(0.10, 0.14, 0.22), "accent": Color(0.45, 0.90, 0.95),
		"accent2": Color(0.99, 0.80, 0.35)}

func start_game() -> void:
	level = 0
	hearts = 3
	solved = 0
	streak = 0
	checks = 0
	time_left = TIME_LIMIT
	state = "play"
	particles = []
	msg = "First order on the bench. Flip those bits!"
	msg_t = 3.0
	_new_target()
	_update_hud()

func bit_count() -> int:
	return int(LEVEL_BITS[level])

func place_value(i: int) -> int:
	return 1 << (bit_count() - 1 - i)

func current_value() -> int:
	var total: int = 0
	for i in range(bits.size()):
		if bool(bits[i]):
			total += place_value(i)
	return total

func binary_string() -> String:
	var out: String = ""
	for i in range(bits.size()):
		out += "1" if bool(bits[i]) else "0"
	return out

func _set_target(value: int) -> void:
	target = value
	bits = []
	for i in range(bit_count()):
		bits.append(false)
	state = "play"

func _new_target() -> void:
	level = mini(solved / 4, 2)
	var n: int = bit_count()
	var hi: int = (1 << n) - 1
	var lo: int = 3
	if level == 1:
		lo = 9
	elif level == 2:
		lo = 33
	var value: int = rng.randi_range(lo, hi)
	_set_target(value)

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("BUILT %d/%d   BENCH %d (%d BITS)   HEARTS %d   %ds" % [solved, GOAL,
		level + 1, bit_count(), hearts, int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _add(n: int) -> void:
	if ctx != null:
		ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-240, 240),
			rng.randf_range(-300, -40)), "t": 0.0, "col": col})

func _bit_rect(i: int) -> Rect2:
	var n: int = bit_count()
	var cell: float = 132.0
	var total_w: float = cell * float(n)
	var x0: float = (W - total_w) * 0.5
	return Rect2(x0 + float(i) * cell + 8.0, 318.0, cell - 16.0, 196.0)

func _check_rect() -> Rect2:
	return Rect2(W - 330.0, 556.0, 270.0, 96.0)

func _clear_rect() -> Rect2:
	return Rect2(W - 620.0, 556.0, 250.0, 96.0)

func toggle_bit(i: int) -> bool:
	if state != "play" or i < 0 or i >= bits.size():
		return false
	bits[i] = not bool(bits[i])
	_sfx("tap", 1.15 if bool(bits[i]) else 0.8)
	var r: Rect2 = _bit_rect(i)
	_burst(Vector2(r.position.x + r.size.x * 0.5, r.position.y + 40.0),
		Color(0.45, 0.90, 0.95) if bool(bits[i]) else Color(0.6, 0.65, 0.75), 7)
	return true

func press_check() -> bool:
	if state != "play":
		return false
	checks += 1
	var value: int = current_value()
	if value == target:
		last_check_ok = true
		solved += 1
		streak += 1
		var pts: int = 70 + level * 50 + mini(streak, 10) * 5
		_add(pts)
		_sfx("coin", 0.95 + float(mini(streak, 8)) * 0.05)
		_burst(Vector2(W * 0.5, 300.0), Color(0.55, 0.95, 0.65), 30)
		msg = "%s = %d. Perfect build! +%d" % [binary_string(), target, pts]
		msg_t = 2.4
		state = "feedback"
		state_t = 1.1
		_update_hud()
		return true
	last_check_ok = false
	hearts -= 1
	streak = 0
	_sfx("bad")
	var hint: String = "too big" if value > target else "too small"
	msg = "You built %d - %s! Target is %d." % [value, hint, target]
	msg_t = 2.8
	if hearts <= 0:
		state = "over"
		_sfx("lose")
		_update_hud()
		if ctx != null:
			ctx.end_game(false, "WORKSHOP SHUT DOWN")
	else:
		_update_hud()
	return false

func _after_feedback() -> void:
	if solved >= GOAL:
		state = "over"
		_sfx("win")
		if ctx != null:
			ctx.end_game(true, "MASTER OF BITS!")
		return
	var old_level: int = level
	_new_target()
	if level > old_level:
		_sfx("power")
		msg = "Bigger bench! Now %d bits, values to %d." % [bit_count(), place_value(0)]
		msg_t = 2.8
		_burst(Vector2(W * 0.5, 240.0), Color(0.99, 0.80, 0.35), 34)
	_update_hud()

func process_game(delta: float) -> void:
	time += delta
	if msg_t > 0.0:
		msg_t -= delta
	if state == "feedback":
		state_t -= delta
		if state_t <= 0.0:
			_after_feedback()
	elif state == "play":
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			state = "over"
			_sfx("lose")
			_update_hud()
			if ctx != null:
				ctx.end_game(false, "SHIFT OVER - %d BUILT" % solved)
			return
		_update_hud()
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 620.0 * delta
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
	for i in range(bits.size()):
		if _bit_rect(i).has_point(p):
			toggle_bit(i)
			return
	if _check_rect().has_point(p):
		press_check()
		return
	if _clear_rect().has_point(p) and state == "play":
		for i in range(bits.size()):
			bits[i] = false
		_sfx("ui", 0.8)
		return
	_sfx("ui", 0.7)

func smoke_exercise() -> Dictionary:
	# Bench 1 has 4 bits (8,4,2,1): build 13 = 1101 and check it.
	level = 0
	_set_target(13)
	toggle_bit(0)
	toggle_bit(1)
	toggle_bit(3)
	var built_ok: bool = current_value() == 13 and binary_string() == "1101"
	var before: int = solved
	var checked: bool = press_check()
	return {"ok": built_ok and checked and solved == before + 1,
		"solved": solved, "value": current_value()}

func _draw_hearts() -> void:
	for i in range(3):
		var hx: float = 64.0 + float(i) * 50.0
		var hcol: Color = Color(0.92, 0.36, 0.42) if i < hearts else Color(1, 1, 1, 0.22)
		circ(Vector2(hx - 10, top_pad + 58), 13, hcol)
		circ(Vector2(hx + 10, top_pad + 58), 13, hcol)
		var tri := PackedVector2Array([Vector2(hx - 21, top_pad + 66),
			Vector2(hx + 21, top_pad + 66), Vector2(hx, top_pad + 94)])
		draw_colored_polygon(tri, hcol)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.13, 0.18, 0.30), Color(0.07, 0.10, 0.18))
	# pegboard wall with holes and hanging tools
	rr(Rect2(36, top_pad + 6, W - 72, 470), Color(0.16, 0.22, 0.36), 16)
	for gx in range(24):
		for gy in range(9):
			circ(Vector2(80.0 + float(gx) * 50.0, top_pad + 40.0 + float(gy) * 50.0),
				4.0, Color(0, 0, 0, 0.35))
	for i in range(3):
		var tx: float = 120.0 + float(i) * 60.0
		rr(Rect2(tx, top_pad + 26, 10, 64), Color(0.75, 0.78, 0.85, 0.8), 5)
		circ(Vector2(tx + 5, top_pad + 100), 13, Color(0.99, 0.80, 0.35, 0.85))
	# workbench surface
	rr(Rect2(0, 522, W, H - 522), Color(0.36, 0.24, 0.14), 0)
	rr(Rect2(0, 522, W, 16), Color(0.50, 0.34, 0.19), 0)
	for i in range(6):
		rr(Rect2(40.0 + float(i) * 210.0, 600.0 + float((i * 29) % 60), 150, 6),
			Color(0.28, 0.18, 0.10), 3)
	# progress, hearts, timer
	rr(Rect2(56, top_pad + 12, 520, 20), Color(0, 0, 0, 0.45), 10)
	rr(Rect2(56, top_pad + 12, 520.0 * float(solved) / float(GOAL), 20),
		Color(0.45, 0.90, 0.95), 10)
	_draw_hearts()
	var tfrac: float = clampf(time_left / TIME_LIMIT, 0.0, 1.0)
	rr(Rect2(W - 476, top_pad + 12, 420, 20), Color(0, 0, 0, 0.45), 10)
	rr(Rect2(W - 476, top_pad + 12, 420.0 * tfrac, 20),
		Color(0.55, 0.95, 0.65) if time_left > 30.0 else Color(0.95, 0.42, 0.38), 10)
	txt("BENCH %d - %d BITS" % [level + 1, bit_count()], W - 266, top_pad + 66,
		25, Color(1, 1, 1, 0.92), 420)
	if streak >= 3:
		txt("STREAK x%d" % streak, 300, top_pad + 66, 25, Color(0.99, 0.85, 0.45), 220)
	# target order card and live total display
	var card := Rect2(W * 0.5 - 330.0, top_pad + 84.0, 660, 112)
	rr(Rect2(card.position.x, card.position.y + 8, card.size.x, card.size.y),
		Color(0, 0, 0, 0.35), 18)
	rr(card, Color(0.10, 0.16, 0.26), 18)
	rr_outline(card, Color(0.45, 0.90, 0.95), 18, 4)
	txt("TARGET", W * 0.5 - 170, card.position.y + 44, 26,
		Color(0.45, 0.90, 0.95), 260)
	txt(str(target), W * 0.5 - 170, card.position.y + 104, 62, Color.WHITE, 280)
	var value: int = current_value()
	var vcol: Color = Color(0.55, 0.95, 0.65) if value == target else Color(0.99, 0.85, 0.45)
	txt("YOUR TOTAL", W * 0.5 + 170, card.position.y + 44, 26,
		Color(0.99, 0.80, 0.35), 280)
	txt(str(value), W * 0.5 + 170, card.position.y + 104, 62, vcol, 280)
	txt("=", W * 0.5, card.position.y + 96, 48, Color(1, 1, 1, 0.7), 80)
	# bit switches
	for i in range(bits.size()):
		var r: Rect2 = _bit_rect(i)
		var on: bool = bool(bits[i])
		rr(Rect2(r.position.x, r.position.y + 8, r.size.x, r.size.y),
			Color(0, 0, 0, 0.35), 16)
		rr(r, Color(0.16, 0.38, 0.44) if on else Color(0.20, 0.24, 0.34), 16)
		rr_outline(r, Color(0.45, 0.90, 0.95) if on else Color(0.45, 0.50, 0.62), 16, 4)
		var cx: float = r.position.x + r.size.x * 0.5
		if on:
			circ(Vector2(cx, r.position.y + 42), 30, Color(0.55, 0.95, 0.65, 0.35))
		circ(Vector2(cx, r.position.y + 42), 17,
			Color(0.55, 0.95, 0.65) if on else Color(0.35, 0.38, 0.46))
		txt("1" if on else "0", cx, r.position.y + 54, 34,
			Color(0.08, 0.20, 0.12) if on else Color(0.75, 0.78, 0.85), 80)
		# toggle lever
		rr(Rect2(cx - 34, r.position.y + 78, 68, 74), Color(0.08, 0.10, 0.16), 12)
		var knob_y: float = r.position.y + 84.0 if on else r.position.y + 112.0
		rr(Rect2(cx - 27, knob_y, 54, 34),
			Color(0.99, 0.80, 0.35) if on else Color(0.55, 0.58, 0.68), 10)
		txt("ON" if on else "OFF", cx, r.position.y + 186, 24,
			Color(0.55, 0.95, 0.65) if on else Color(0.70, 0.74, 0.84), 100)
		txt(str(place_value(i)), cx, r.position.y - 14, 36,
			Color(0.99, 0.85, 0.45) if on else Color(1, 1, 1, 0.75), 110)
	txt(binary_string(), W * 0.5, 548, 30, Color(0.45, 0.90, 0.95), 500)
	# buttons
	var cr: Rect2 = _clear_rect()
	rr(cr, Color(0.30, 0.34, 0.44), 18)
	rr_outline(cr, Color(0.70, 0.74, 0.84), 18, 3)
	txt("CLEAR", cr.position.x + cr.size.x * 0.5, cr.position.y + 62, 36,
		Color.WHITE, cr.size.x - 20.0)
	var kr: Rect2 = _check_rect()
	var kcol: Color = Color(0.24, 0.62, 0.36) if value == target else Color(0.20, 0.48, 0.30)
	rr(kr, kcol, 18)
	rr_outline(kr, Color(0.55, 0.95, 0.65), 18, 4)
	txt("CHECK", kr.position.x + kr.size.x * 0.5, kr.position.y + 64, 42,
		Color.WHITE, kr.size.x - 20.0)
	for p in particles:
		var pd: Dictionary = p
		var pos2: Vector2 = pd["pos"]
		var col: Color = pd["col"]
		var a: float = 1.0 - float(pd["t"]) / 1.05
		circ(pos2, 6.0 * a + 2.0, Color(col.r, col.g, col.b, a))
	var pill := Rect2(44, 556, 560, 96)
	rr(pill, Color(0.08, 0.12, 0.20, 0.95), 16)
	var line: String = msg if msg_t > 0.0 and msg != "" else "Add the ON values to hit the target."
	txt(line, 324, 614, 27, Color.WHITE, 530)

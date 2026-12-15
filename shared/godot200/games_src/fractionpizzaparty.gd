extends "res://scripts/game_base.gd"
## Fraction Pizza Party — portrait 720x1280. Customers order a fraction of
## a pizza. The pizza is already cut into slices: tap slices to select the
## amount ordered, then press SERVE. Later customers order fractions that
## do not match the cut, so equivalent fractions matter (2/4 = 1/2).
## Serve 8 customers before patience or hearts run out.

# [order denominator, slices the pizza is cut into]
const SPECS: Array = [[4, 4], [3, 3], [2, 4], [6, 6], [3, 6], [8, 8],
	[4, 8], [3, 12]]
const NAMES: Array = ["Mia", "Leo", "Zoe", "Sam", "Ivy", "Max", "Ada", "Ben"]
const SHIRT_COLS: Array = [Color(0.92, 0.45, 0.42), Color(0.35, 0.65, 0.92),
	Color(0.55, 0.82, 0.45), Color(0.95, 0.70, 0.30), Color(0.75, 0.50, 0.92),
	Color(0.40, 0.82, 0.78), Color(0.92, 0.55, 0.72), Color(0.60, 0.62, 0.95)]
const CENTER: Vector2 = Vector2(360, 640)
const RADIUS: float = 225.0

var round_i: int = 0
var hearts: int = 3
var served: int = 0
var order_num: int = 3
var order_den: int = 4
var pizza_den: int = 4
var selected: Array = [false, false, false, false, false, false, false,
	false, false, false, false, false]
var patience: float = 36.0
var patience_max: float = 36.0
var state: String = "play"
var state_t: float = 0.0
var serve_flash_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
	return {"title": "Fraction Pizza Party",
		"tagline": "Serve exactly the fraction ordered!",
		"howto": ["Each customer orders a fraction of a pizza.",
			"Tap slices to select them, then press SERVE.",
			"Watch out: 2/4 of a pizza is the same as 1/2!",
			"Serve all 8 customers before patience runs out."],
		"bg": Color(0.30, 0.14, 0.10), "accent": Color(0.99, 0.72, 0.32),
		"accent2": Color(0.92, 0.42, 0.36)}

func start_game() -> void:
	round_i = 0
	hearts = 3
	served = 0
	particles = []
	_setup_round()
	msg = "%s wants %d/%d of the pizza. Tap slices!" % [str(NAMES[0]),
		order_num, order_den]
	msg_t = 3.2

func _gcd(a: int, b: int) -> int:
	var x: int = a
	var y: int = b
	while y != 0:
		var t: int = x % y
		x = y
		y = t
	return x

func _setup_round() -> void:
	state = "play"
	serve_flash_t = 0.0
	var spec: Array = SPECS[round_i]
	order_den = int(spec[0])
	pizza_den = int(spec[1])
	# Pick a numerator that keeps the order fraction in lowest terms.
	var options: Array = []
	for n in range(1, order_den):
		if _gcd(n, order_den) == 1:
			options.append(n)
	order_num = int(options[rng.randi_range(0, options.size() - 1)])
	for i in range(selected.size()):
		selected[i] = false
	patience_max = maxf(38.0 - float(round_i) * 1.6, 26.0)
	patience = patience_max
	_update_hud()

func _needed_slices() -> int:
	# pizza_den is always a multiple of order_den, so this is exact.
	return order_num * pizza_den / order_den

func _selected_count() -> int:
	var n: int = 0
	for i in range(pizza_den):
		if bool(selected[i]):
			n += 1
	return n

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("CUSTOMER %d/8   SERVED %d   HEARTS %d" % [round_i + 1,
		served, hearts])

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

func _serve_rect() -> Rect2:
	return Rect2(360, 962, 300, 100)

func _clear_rect() -> Rect2:
	return Rect2(60, 962, 260, 100)

func _toggle_slice(i: int) -> void:
	if state != "play" or i < 0 or i >= pizza_den:
		return
	selected[i] = not bool(selected[i])
	_sfx("pop", 1.05 if bool(selected[i]) else 0.8)
	var ang: float = -PI * 0.5 + (float(i) + 0.5) * TAU / float(pizza_den)
	_burst(CENTER + Vector2(cos(ang), sin(ang)) * RADIUS * 0.62,
		Color(0.99, 0.80, 0.40), 5)

func _clear_selection() -> void:
	if state != "play":
		return
	for i in range(selected.size()):
		selected[i] = false
	_sfx("ui", 0.8)
	msg = "Selection cleared. Start tapping slices again."
	msg_t = 1.6

func _serve() -> void:
	if state != "play":
		return
	var count: int = _selected_count()
	if count == 0:
		_sfx("ui", 0.7)
		msg = "Select some slices first, then serve!"
		msg_t = 2.0
		return
	# Equivalent fractions count: count/pizza_den == order_num/order_den.
	if count * order_den == order_num * pizza_den:
		served += 1
		var bonus: int = 150 + int(patience) * 5
		_add(bonus)
		state = "served"
		state_t = 1.9
		_sfx("win", 0.98 + float(round_i) * 0.04)
		_burst(CENTER, Color(0.99, 0.80, 0.40), 30)
		_burst(Vector2(140, 250), Color(0.60, 0.95, 0.65), 18)
		if count == order_num and pizza_den == order_den:
			msg = "Exactly %d/%d! %s is delighted. +%d" % [order_num,
				order_den, str(NAMES[round_i]), bonus]
		else:
			msg = "%d/%d equals %d/%d! %s is delighted. +%d" % [count,
				pizza_den, order_num, order_den, str(NAMES[round_i]), bonus]
		msg_t = 2.4
		_update_hud()
	else:
		hearts -= 1
		serve_flash_t = 0.6
		patience = maxf(patience - 6.0, 4.0)
		_sfx("bad")
		if count * order_den < order_num * pizza_den:
			msg = "Too little: %d/%d is less than %d/%d. Add slices!" % [count,
				pizza_den, order_num, order_den]
		else:
			msg = "Too much: %d/%d is more than %d/%d. Remove slices!" % [count,
				pizza_den, order_num, order_den]
		msg_t = 2.8
		_update_hud()
		if hearts <= 0:
			state = "over"
			if ctx != null:
				ctx.end_game(false, "CUSTOMERS WALK OUT")

func _advance() -> void:
	round_i += 1
	if round_i >= 8:
		state = "over"
		if ctx != null:
			ctx.end_game(true, "PIZZA PARTY LEGEND!")
		return
	_setup_round()
	msg = "%s orders %d/%d. This pizza is cut in %d!" % [str(NAMES[round_i]),
		order_num, order_den, pizza_den]
	msg_t = 3.0

func _patience_out() -> void:
	hearts -= 1
	_sfx("hurt")
	if hearts <= 0:
		state = "over"
		msg = "%s storms out hungry..." % str(NAMES[round_i])
		msg_t = 3.0
		_update_hud()
		if ctx != null:
			ctx.end_game(false, "PATIENCE EXHAUSTED")
		return
	msg = "%s gave up waiting! Heart lost - next customer." % str(NAMES[round_i])
	msg_t = 2.8
	_update_hud()
	state = "served"
	state_t = 1.6

func process_game(delta: float) -> void:
	time += delta
	if msg_t > 0.0:
		msg_t -= delta
	if serve_flash_t > 0.0:
		serve_flash_t -= delta
	if state == "play":
		patience -= delta
		if patience <= 0.0:
			patience = 0.0
			_patience_out()
	elif state == "served":
		state_t -= delta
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
	if _serve_rect().has_point(p):
		_serve()
		return
	if _clear_rect().has_point(p):
		_clear_selection()
		return
	var rel: Vector2 = p - CENTER
	if rel.length() <= RADIUS + 16.0 and rel.length() >= 26.0:
		var ang: float = atan2(rel.y, rel.x) + PI * 0.5
		if ang < 0.0:
			ang += TAU
		var idx: int = int(ang / TAU * float(pizza_den)) % pizza_den
		_toggle_slice(idx)

func smoke_exercise() -> Dictionary:
	# Select exactly the needed slices through the tap path, then serve.
	var need: int = _needed_slices()
	for i in range(need):
		var ang: float = -PI * 0.5 + (float(i) + 0.5) * TAU / float(pizza_den)
		var p: Vector2 = CENTER + Vector2(cos(ang), sin(ang)) * RADIUS * 0.62
		handle_input(_fake_press(p))
	var picked: int = _selected_count()
	handle_input(_fake_press(_serve_rect().get_center()))
	var ok: bool = picked == need and served == 1 and state == "served"
	if ok:
		_advance()
	return {"ok": ok and round_i == 1, "served": served, "round": round_i}

func _fake_press(p: Vector2) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.pressed = true
	e.position = p
	return e

func _draw_customer() -> void:
	var shirt: Color = SHIRT_COLS[round_i % SHIRT_COLS.size()]
	var cx: float = 138.0
	var cy: float = 238.0
	var bob: float = sin(time * 2.6) * 4.0
	# body and head
	rr(Rect2(cx - 58, cy + 50 + bob, 116, 78), shirt, 26)
	circ(Vector2(cx, cy + bob), 56, Color(0.98, 0.80, 0.62))
	# hair cap
	draw_arc(Vector2(cx, cy + bob), 56, PI * 1.02, PI * 1.98, 32,
		Color(0.36, 0.24, 0.14), 26.0, true)
	# eyes and mouth (smile fades as patience drains)
	var happy: float = clampf(patience / patience_max, 0.0, 1.0)
	circ(Vector2(cx - 20, cy - 6 + bob), 6, Color(0.16, 0.12, 0.10))
	circ(Vector2(cx + 20, cy - 6 + bob), 6, Color(0.16, 0.12, 0.10))
	var mouth_y: float = cy + 16.0 + bob
	if state == "served":
		draw_arc(Vector2(cx, mouth_y), 20, 0.15 * PI, 0.85 * PI, 24,
			Color(0.55, 0.25, 0.18), 6.0, true)
	elif happy > 0.35:
		draw_arc(Vector2(cx, mouth_y), 17, 0.2 * PI, 0.8 * PI, 24,
			Color(0.55, 0.25, 0.18), 5.0, true)
	else:
		draw_arc(Vector2(cx, mouth_y + 22), 15, 1.2 * PI, 1.8 * PI, 24,
			Color(0.55, 0.25, 0.18), 5.0, true)
	circ(Vector2(cx - 34, cy + 12 + bob), 10, Color(0.98, 0.62, 0.55, 0.65))
	circ(Vector2(cx + 34, cy + 12 + bob), 10, Color(0.98, 0.62, 0.55, 0.65))
	txt(str(NAMES[round_i]), cx, cy + 162, 30, Color.WHITE, 180)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.42, 0.20, 0.14), Color(0.24, 0.12, 0.10))
	# pizzeria wall tiles and hanging lamps
	for row in range(4):
		for col in range(6):
			var tx: float = float(col) * 122.0 + 8.0
			var ty: float = top_pad + 14.0 + float(row) * 62.0
			rr(Rect2(tx, ty, 112, 54), Color(1, 1, 1, 0.05), 8)
	for i in range(3):
		var lx: float = 130.0 + float(i) * 230.0
		draw_line(Vector2(lx, top_pad), Vector2(lx, top_pad + 34),
			Color(0, 0, 0, 0.5), 4.0, true)
		circ(Vector2(lx, top_pad + 52), 30, Color(1.0, 0.82, 0.45, 0.28))
		circ(Vector2(lx, top_pad + 48), 15, Color(1.0, 0.88, 0.55))
	_draw_customer()
	# order speech bubble
	var bubble := Rect2(232, 150, 440, 196)
	rr(bubble, Color(0.99, 0.96, 0.88), 22)
	rr_outline(bubble, Color(0.72, 0.48, 0.26), 22, 4)
	var tail := PackedVector2Array([Vector2(232, 268), Vector2(196, 292),
		Vector2(232, 306)])
	draw_colored_polygon(tail, Color(0.99, 0.96, 0.88))
	txt("I would like", 452, 196, 30, Color(0.45, 0.30, 0.18), 410)
	txt("%d/%d" % [order_num, order_den], 452, 272, 84,
		Color(0.78, 0.26, 0.20), 410)
	txt("of the pizza, please!", 452, 322, 30, Color(0.45, 0.30, 0.18), 410)
	# patience bar
	rr(Rect2(232, 358, 428, 20), Color(0, 0, 0, 0.45), 10)
	var pfrac: float = clampf(patience / patience_max, 0.0, 1.0)
	rr(Rect2(232, 358, 428.0 * pfrac, 20),
		Color(0.55, 0.90, 0.50) if patience > 10.0 else Color(0.95, 0.42, 0.38), 10)
	# hearts
	for i in range(3):
		var hx: float = 612.0 + float(i) * 42.0
		var hcol: Color = Color(0.94, 0.38, 0.42) if i < hearts else Color(1, 1, 1, 0.22)
		circ(Vector2(hx - 9, 404), 11, hcol)
		circ(Vector2(hx + 9, 404), 11, hcol)
		var tri := PackedVector2Array([Vector2(hx - 18, 411), Vector2(hx + 18, 411),
			Vector2(hx, 435)])
		draw_colored_polygon(tri, hcol)
	txt("PIZZA CUT IN %d" % pizza_den, 150, 422, 26, Color(1, 1, 1, 0.92), 280)
	# wooden board and pizza
	circ(CENTER + Vector2(0, 12), RADIUS + 30.0, Color(0, 0, 0, 0.35))
	circ(CENTER, RADIUS + 28.0, Color(0.62, 0.44, 0.26))
	circ(CENTER, RADIUS + 14.0, Color(0.85, 0.62, 0.36))
	for i in range(pizza_den):
		var a0: float = -PI * 0.5 + float(i) * TAU / float(pizza_den)
		var a1: float = -PI * 0.5 + float(i + 1) * TAU / float(pizza_den)
		var is_sel: bool = bool(selected[i])
		var wedge := PackedVector2Array()
		wedge.append(CENTER)
		var steps: int = 14
		for k in range(steps + 1):
			var ang: float = lerpf(a0, a1, float(k) / float(steps))
			wedge.append(CENTER + Vector2(cos(ang), sin(ang)) * RADIUS)
		var cheese: Color = Color(0.99, 0.76, 0.32) if is_sel \
			else Color(0.93, 0.80, 0.55)
		if not is_sel and i % 2 == 1:
			cheese = Color(0.89, 0.74, 0.48)
		draw_colored_polygon(wedge, cheese)
		# toppings: pepperoni and basil, brighter on selected slices
		var mid: float = (a0 + a1) * 0.5
		var pep: Vector2 = CENTER + Vector2(cos(mid), sin(mid)) * RADIUS * 0.62
		var pep_col: Color = Color(0.80, 0.28, 0.24) if is_sel \
			else Color(0.72, 0.45, 0.40, 0.8)
		circ(pep, 27, pep_col)
		circ(pep + Vector2(-8, -8), 8, Color(1, 1, 1, 0.35))
		var basil: Vector2 = CENTER + Vector2(cos(mid + 0.16), sin(mid + 0.16)) \
			* RADIUS * 0.34
		circ(basil, 12, Color(0.32, 0.66, 0.34) if is_sel else Color(0.45, 0.62, 0.45, 0.8))
		draw_line(CENTER, CENTER + Vector2(cos(a0), sin(a0)) * RADIUS,
			Color(0.70, 0.50, 0.28), 5.0, true)
	ring(CENTER, RADIUS, Color(0.78, 0.55, 0.30), 10.0)
	circ(CENTER, 15, Color(0.85, 0.62, 0.36))
	# selected readout
	var count: int = _selected_count()
	rr(Rect2(160, 902, 400, 48), Color(0, 0, 0, 0.45), 14)
	txt("SELECTED: %d/%d" % [count, pizza_den], 360, 936, 34,
		Color(0.99, 0.88, 0.55), 380)
	# buttons
	var cr: Rect2 = _clear_rect()
	rr(Rect2(cr.position + Vector2(0, 6), cr.size), Color(0, 0, 0, 0.35), 18)
	rr(cr, Color(0.45, 0.38, 0.36), 18)
	rr_outline(cr, Color(1, 1, 1, 0.7), 18, 3)
	txt("CLEAR", cr.get_center().x, cr.get_center().y + 15, 42, Color.WHITE, 240)
	var sr: Rect2 = _serve_rect()
	var serve_col: Color = Color(0.88, 0.32, 0.28) if serve_flash_t > 0.0 \
		else Color(0.42, 0.78, 0.42)
	rr(Rect2(sr.position + Vector2(0, 6), sr.size), Color(0, 0, 0, 0.35), 18)
	rr(sr, serve_col, 18)
	rr_outline(sr, Color.WHITE, 18, 3)
	txt("SERVE!", sr.get_center().x, sr.get_center().y + 16, 48, Color.WHITE, 280)
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 1.05
		circ(pos, 6.0 * a + 2.0, Color(col.r, col.g, col.b, a))
	var pill := Rect2(40, 1084, W - 80, 56)
	rr(pill, Color(0.16, 0.08, 0.06, 0.94), 14)
	var line: String = msg if msg_t > 0.0 and msg != "" else "Tap slices to match the order."
	txt(line, W * 0.5, 1120, 26, Color.WHITE, W - 110.0)
	txt("Equivalent fractions are equal amounts: 2/4 = 3/6 = 1/2", W * 0.5, 1188,
		25, Color(1, 1, 1, 0.75), W - 80.0)

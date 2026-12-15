extends "res://scripts/game_base.gd"
## Math Equation Balance — landscape 1280x720. A giant balance scale holds
## an unfinished equation on its left pan and the target weight on its right.
## Tap number tiles to drop them into the empty slots. When every slot is
## full the scale judges: balanced means the two sides are equal. Five
## rounds from simple addition to multiply-then-subtract. A wrong full
## equation costs a heart; the clock is always ticking.

const ROUND_NAMES: Array = ["Add It Up", "Take It Away", "Times Table",
	"Multiply and Add", "Multiply and Subtract"]
const TILE_COLS: Array = [Color(0.92, 0.45, 0.38), Color(0.95, 0.65, 0.28),
	Color(0.50, 0.82, 0.42), Color(0.32, 0.68, 0.92), Color(0.62, 0.48, 0.92),
	Color(0.92, 0.52, 0.72)]

var round_i: int = 0
var hearts: int = 3
var time_left: float = 240.0
var state: String = "play"
var state_t: float = 0.0
var ops: Array = ["+"]            # operators between slots
var solution: Array = [3, 4]      # one known-good filling
var target: int = 7
var slots: Array = [-1, -1]       # tray tile index per slot, -1 = empty
var tray: Array = []              # {value, used}
var beam_ang: float = 0.0
var shake_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
	return {"title": "Math Equation Balance", "tagline": "Make both sides weigh the same!",
		"howto": ["Tap number tiles to fill the empty slots.", "Tap a filled slot to take its tile back.",
			"When all slots are full, the scale checks the balance.",
			"Balance 5 equations. Wrong balances cost a heart!"],
		"bg": Color(0.14, 0.12, 0.34), "accent": Color(0.99, 0.80, 0.35),
		"accent2": Color(0.45, 0.85, 0.95)}

func start_game() -> void:
	round_i = 0
	hearts = 3
	time_left = 240.0
	particles = []
	_setup_round()
	msg = "Round 1: fill the slots so both sides balance!"
	msg_t = 3.2

func _setup_round() -> void:
	state = "play"
	beam_ang = 0.0
	shake_t = 0.0
	match round_i:
		0:
			ops = ["+"]
			solution = [rng.randi_range(3, 19), rng.randi_range(3, 19)]
		1:
			ops = ["-"]
			var a: int = rng.randi_range(14, 34)
			solution = [a, rng.randi_range(2, a - 3)]
		2:
			ops = ["x"]
			solution = [rng.randi_range(3, 9), rng.randi_range(3, 9)]
		3:
			ops = ["x", "+"]
			solution = [rng.randi_range(2, 8), rng.randi_range(2, 8), rng.randi_range(2, 15)]
		_:
			ops = ["x", "-"]
			var a2: int = rng.randi_range(3, 9)
			var b2: int = rng.randi_range(3, 9)
			solution = [a2, b2, rng.randi_range(2, mini(20, a2 * b2 - 2))]
	target = _eval(solution)
	slots = []
	for i in range(solution.size()):
		slots.append(-1)
	# Tray: the solution tiles plus three believable decoys.
	var values: Array = []
	for v in solution:
		values.append(int(v))
	var guard: int = 0
	while values.size() < solution.size() + 3 and guard < 200:
		guard += 1
		var base: int = int(solution[rng.randi_range(0, solution.size() - 1)])
		var cand: int = base + rng.randi_range(-6, 6)
		if cand >= 2 and not values.has(cand):
			values.append(cand)
	while values.size() < solution.size() + 3:
		values.append(values.size() + 11)
	values.shuffle()
	tray = []
	for v in values:
		tray.append({"value": int(v), "used": false})
	_update_hud()

func _eval(nums: Array) -> int:
	# Left-to-right with multiplication first, matching school order.
	var vals: Array = []
	var rest_ops: Array = []
	for i in range(nums.size()):
		vals.append(int(nums[i]))
	for o in ops:
		rest_ops.append(str(o))
	var i: int = 0
	while i < rest_ops.size():
		if str(rest_ops[i]) == "x":
			vals[i] = int(vals[i]) * int(vals[i + 1])
			vals.remove_at(i + 1)
			rest_ops.remove_at(i)
		else:
			i += 1
	var total: int = int(vals[0])
	for k in range(rest_ops.size()):
		if str(rest_ops[k]) == "+":
			total += int(vals[k + 1])
		else:
			total -= int(vals[k + 1])
	return total

func _slot_values() -> Array:
	var out: Array = []
	for s in slots:
		var ti: int = int(s)
		if ti < 0:
			out.append(0)
		else:
			var d: Dictionary = tray[ti]
			out.append(int(d["value"]))
	return out

func _all_filled() -> bool:
	for s in slots:
		if int(s) < 0:
			return false
	return true

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("ROUND %d/5   %s   HEARTS %d   %ds" % [round_i + 1,
		str(ROUND_NAMES[round_i]).to_upper(), hearts,
		int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _add(n: int) -> void:
	if ctx != null:
		ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-240, 240),
			rng.randf_range(-340, -60)), "t": 0.0, "col": col})

func _slot_rect(i: int) -> Rect2:
	# Equation row centred: slots and operators alternate, then = target.
	var n: int = slots.size()
	var cell: float = 118.0
	var total_w: float = float(n) * cell + float(n) * 76.0 + 150.0
	var x0: float = W * 0.5 - total_w * 0.5
	return Rect2(x0 + float(i) * (cell + 76.0), 128.0, cell, 104.0)

func _tray_rect(i: int) -> Rect2:
	var n: int = tray.size()
	var w: float = 132.0
	var gap: float = 18.0
	var total_w: float = float(n) * w + float(n - 1) * gap
	var x0: float = W * 0.5 - total_w * 0.5
	return Rect2(x0 + float(i) * (w + gap), 588.0, w, 96.0)

func _tap_tile(i: int) -> void:
	if state != "play" or i < 0 or i >= tray.size():
		return
	var d: Dictionary = tray[i]
	if bool(d["used"]):
		return
	for s in range(slots.size()):
		if int(slots[s]) < 0:
			slots[s] = i
			d["used"] = true
			_add(10)
			_sfx("pop", 0.9 + float(s) * 0.12)
			_burst(_slot_rect(s).get_center(), Color(0.99, 0.85, 0.45), 6)
			if _all_filled():
				_check_balance()
			return
	_sfx("ui", 0.7)
	msg = "All slots are full - tap a slot to take a tile back."
	msg_t = 2.0

func _tap_slot(i: int) -> void:
	if state != "play" or i < 0 or i >= slots.size():
		return
	var ti: int = int(slots[i])
	if ti < 0:
		return
	slots[i] = -1
	var d: Dictionary = tray[ti]
	d["used"] = false
	_sfx("ui", 0.85)
	msg = "Tile returned to the tray."
	msg_t = 1.4

func _check_balance() -> void:
	var left: int = _eval(_slot_values())
	if left == target:
		var bonus: int = 250 + round_i * 60
		_add(bonus)
		state = "clear"
		state_t = 2.0
		_sfx("win", 1.0 + float(round_i) * 0.06)
		_burst(Vector2(300, 420), Color(0.55, 0.95, 0.60), 24)
		_burst(Vector2(980, 420), Color(0.99, 0.85, 0.40), 24)
		msg = "Perfectly balanced: %d = %d! Bonus +%d" % [left, target, bonus]
		msg_t = 2.0
	else:
		hearts -= 1
		shake_t = 0.7
		_sfx("bad")
		if left > target:
			msg = "Left side is heavier: %d is more than %d. Swap a tile!" % [left, target]
		else:
			msg = "Right side is heavier: %d is less than %d. Swap a tile!" % [left, target]
		msg_t = 2.8
		_update_hud()
		if hearts <= 0:
			state = "over"
			if ctx != null:
				ctx.end_game(false, "THE SCALE TIPS OVER")

func _advance() -> void:
	round_i += 1
	if round_i >= 5:
		state = "over"
		if ctx != null:
			ctx.end_game(true, "MASTER OF BALANCE!")
		return
	_setup_round()
	msg = "Round %d: %s!" % [round_i + 1, str(ROUND_NAMES[round_i])]
	msg_t = 2.8

func process_game(delta: float) -> void:
	time += delta
	if msg_t > 0.0:
		msg_t -= delta
	if shake_t > 0.0:
		shake_t -= delta
	if state == "play":
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			state = "over"
			_update_hud()
			if ctx != null:
				ctx.end_game(false, "OUT OF TIME")
			return
		_update_hud()
	elif state == "clear":
		state_t -= delta
		if state_t <= 0.0:
			_advance()
	# Beam tilts toward the heavier side (empty slots count as zero).
	var left: int = _eval(_slot_values())
	var diff: float = clampf(float(left - target), -30.0, 30.0)
	var want: float = -diff * 0.006
	if state == "clear":
		want = 0.0
	beam_ang = lerpf(beam_ang, want, clampf(delta * 5.0, 0.0, 1.0))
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
	for i in range(tray.size()):
		if _tray_rect(i).has_point(p):
			_tap_tile(i)
			return
	for i in range(slots.size()):
		if _slot_rect(i).has_point(p):
			_tap_slot(i)
			return

func smoke_exercise() -> Dictionary:
	# Place the known solution tiles, in slot order, through the tap path.
	for s in range(solution.size()):
		var want: int = int(solution[s])
		for i in range(tray.size()):
			var d: Dictionary = tray[i]
			if not bool(d["used"]) and int(d["value"]) == want:
				handle_input(_fake_press(_tray_rect(i).get_center()))
				break
	var balanced: bool = state == "clear" and _eval(_slot_values()) == target
	if balanced:
		_advance()
	return {"ok": balanced and round_i == 1, "round": round_i, "hearts": hearts}

func _fake_press(p: Vector2) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.pressed = true
	e.position = p
	return e

func _draw_pan(cx: float, top_y: float, label: String, sub: String, col: Color) -> void:
	# Chains from beam end down to a hanging pan.
	draw_line(Vector2(cx, top_y), Vector2(cx - 78, top_y + 86), Color(0.85, 0.80, 0.65), 4.0, true)
	draw_line(Vector2(cx, top_y), Vector2(cx + 78, top_y + 86), Color(0.85, 0.80, 0.65), 4.0, true)
	var pan := PackedVector2Array([Vector2(cx - 105, top_y + 86),
		Vector2(cx + 105, top_y + 86), Vector2(cx + 66, top_y + 132),
		Vector2(cx - 66, top_y + 132)])
	draw_colored_polygon(pan, col)
	rr(Rect2(cx - 105, top_y + 78, 210, 16), col.lightened(0.25), 8)
	txt(label, cx, top_y + 66, 54, Color.WHITE, 240)
	txt(sub, cx, top_y + 168, 24, Color(1, 1, 1, 0.85), 260)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.16, 0.14, 0.40), Color(0.30, 0.20, 0.52))
	for i in range(46):
		var sx: float = fmod(float(i) * 197.0, W)
		var sy: float = 104.0 + fmod(float(i) * 131.0, 430.0)
		circ(Vector2(sx, sy), 2.2, Color(1, 1, 1, 0.35))
	# equation panel
	rr(Rect2(150, 108, 980, 144), Color(0.10, 0.10, 0.30, 0.92), 20)
	rr_outline(Rect2(150, 108, 980, 144), Color(0.99, 0.80, 0.35, 0.7), 20, 3)
	for i in range(slots.size()):
		var r: Rect2 = _slot_rect(i)
		var ti: int = int(slots[i])
		if ti < 0:
			rr(r, Color(1, 1, 1, 0.10), 16)
			rr_outline(r, Color(1, 1, 1, 0.65), 16, 3)
			txt("?", r.get_center().x, r.get_center().y + 22, 58, Color(1, 1, 1, 0.55), 110)
		else:
			var d: Dictionary = tray[ti]
			var col: Color = TILE_COLS[ti % TILE_COLS.size()]
			rr(Rect2(r.position + Vector2(0, 6), r.size), Color(0, 0, 0, 0.35), 16)
			rr(r, col, 16)
			rr_outline(r, Color.WHITE, 16, 3)
			txt(str(int(d["value"])), r.get_center().x, r.get_center().y + 24, 60, Color.WHITE, 110)
		if i < ops.size():
			var ox: float = r.end.x + 38.0
			txt(str(ops[i]), ox, r.get_center().y + 22, 58, Color(0.99, 0.85, 0.45), 76)
	var last: Rect2 = _slot_rect(slots.size() - 1)
	txt("=", last.end.x + 38.0, last.get_center().y + 22, 58, Color(0.99, 0.85, 0.45), 76)
	var target_rect := Rect2(last.end.x + 76.0, 128, 118, 104)
	rr(target_rect, Color(0.99, 0.80, 0.35), 16)
	rr_outline(target_rect, Color.WHITE, 16, 3)
	txt(str(target), target_rect.get_center().x, target_rect.get_center().y + 24,
		60, Color(0.25, 0.18, 0.04), 110)
	# scale: pillar, beam, pans
	var pivot := Vector2(640, 336)
	var shake: float = sin(time * 60.0) * 5.0 if shake_t > 0.0 else 0.0
	var ang: float = beam_ang + shake * 0.004
	var beam_l: Vector2 = pivot + Vector2(cos(PI + ang), sin(PI + ang)) * 340.0
	var beam_r: Vector2 = pivot + Vector2(cos(ang), sin(ang)) * 340.0
	rr(Rect2(612, 336, 56, 196), Color(0.45, 0.38, 0.62), 12)
	rr(Rect2(520, 524, 240, 34), Color(0.36, 0.30, 0.52), 12)
	rr(Rect2(560, 496, 160, 34), Color(0.42, 0.35, 0.58), 10)
	draw_line(beam_l, beam_r, Color(0.99, 0.80, 0.35), 16.0, true)
	circ(pivot, 26, Color(0.99, 0.80, 0.35))
	circ(pivot, 13, Color(0.55, 0.40, 0.10))
	star(pivot + Vector2(0, 118), 20, Color(0.99, 0.85, 0.40), time * 0.6)
	var left: int = _eval(_slot_values())
	var left_label: String = str(left) if _all_filled() else "?"
	_draw_pan(beam_l.x, beam_l.y + 8.0, left_label, "YOUR SIDE", Color(0.32, 0.68, 0.92))
	_draw_pan(beam_r.x, beam_r.y + 8.0, str(target), "TARGET",
		Color(0.92, 0.55, 0.35))
	# hearts
	for i in range(3):
		var hx: float = 64.0 + float(i) * 48.0
		var hcol: Color = Color(0.92, 0.36, 0.42) if i < hearts else Color(1, 1, 1, 0.22)
		circ(Vector2(hx - 10, 140), 13, hcol)
		circ(Vector2(hx + 10, 140), 13, hcol)
		var tri := PackedVector2Array([Vector2(hx - 21, 148), Vector2(hx + 21, 148),
			Vector2(hx, 176)])
		draw_colored_polygon(tri, hcol)
	txt("TAP TILES TO FILL THE SLOTS", 640, 578, 24, Color(1, 1, 1, 0.8), 700)
	# tray
	for i in range(tray.size()):
		var r2: Rect2 = _tray_rect(i)
		var d2: Dictionary = tray[i]
		var col2: Color = TILE_COLS[i % TILE_COLS.size()]
		if bool(d2["used"]):
			rr(r2, Color(1, 1, 1, 0.08), 16)
			rr_outline(r2, Color(1, 1, 1, 0.25), 16, 2)
			txt(str(int(d2["value"])), r2.get_center().x, r2.get_center().y + 20,
				48, Color(1, 1, 1, 0.30), 124)
		else:
			rr(Rect2(r2.position + Vector2(0, 6), r2.size), Color(0, 0, 0, 0.35), 16)
			rr(r2, col2, 16)
			rr_outline(r2, Color(1, 1, 1, 0.85), 16, 3)
			circ(r2.position + Vector2(24, 22), 7, Color(1, 1, 1, 0.45))
			txt(str(int(d2["value"])), r2.get_center().x, r2.get_center().y + 20,
				52, Color.WHITE, 124)
	for p in particles:
		var d3: Dictionary = p
		var pos: Vector2 = d3["pos"]
		var col3: Color = d3["col"]
		var a: float = 1.0 - float(d3["t"]) / 1.05
		circ(pos, 6.0 * a + 2.0, Color(col3.r, col3.g, col3.b, a))
	if state == "clear":
		txt("BALANCED!", 640, 300, 56, Color(0.60, 0.98, 0.65), 600)
	var pill := Rect2(190, 262, 900, 42)
	rr(pill, Color(0.08, 0.08, 0.26, 0.92), 14)
	var line: String = msg if msg_t > 0.0 and msg != "" else "Equal sides keep the beam level."
	txt(line, 640, 290, 24, Color.WHITE, 880)

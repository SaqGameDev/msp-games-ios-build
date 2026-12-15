extends "res://scripts/game_base.gd"
## Roman Numeral Ruins — portrait 720x1280. A carved stone gate shows a
## Roman numeral (sometimes a decimal number instead). Tap the matching
## answer stone to swing the gate open. Numbers grow across three levels
## (to 50, to 200, to 1000). Open 15 gates to win; 3 hearts, 240 seconds.

const LEVEL_MAX: Array = [50, 200, 1000]
const GOAL: int = 15
const TIME_LIMIT: float = 240.0

var level: int = 0
var hearts: int = 3
var correct: int = 0
var streak: int = 0
var time_left: float = TIME_LIMIT
var state: String = "play"  # play | feedback | over
var state_t: float = 0.0
var target: int = 14
var reverse: bool = false
var choices: Array = []  # ints (decimal values behind each stone)
var correct_idx: int = 0
var picked_idx: int = -1
var gate_open: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
	return {"title": "Roman Numeral Ruins",
		"tagline": "Read the stones. Open the gates!",
		"howto": ["Each ruin gate is carved with a Roman numeral.",
			"Tap the stone showing the same number in digits.",
			"Sometimes it flips: digits on the gate, Roman stones.",
			"Open 15 gates before time or hearts run out!"],
		"bg": Color(0.16, 0.13, 0.10), "accent": Color(0.95, 0.78, 0.42),
		"accent2": Color(0.55, 0.85, 0.65)}

func start_game() -> void:
	level = 0
	hearts = 3
	correct = 0
	streak = 0
	time_left = TIME_LIMIT
	state = "play"
	particles = []
	msg = "The first gate awaits, explorer."
	msg_t = 3.0
	_new_question()
	_update_hud()

# ---------- Roman numerals ----------
func to_roman(n: int) -> String:
	var vals: Array = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1]
	var syms: Array = ["M", "CM", "D", "CD", "C", "XC", "L", "XL", "X", "IX", "V", "IV", "I"]
	var out: String = ""
	var rest: int = n
	for i in range(vals.size()):
		var v: int = int(vals[i])
		while rest >= v:
			out += String(syms[i])
			rest -= v
	return out

func from_roman(s: String) -> int:
	var table: Dictionary = {"I": 1, "V": 5, "X": 10, "L": 50, "C": 100, "D": 500, "M": 1000}
	var total: int = 0
	var prev: int = 0
	for i in range(s.length() - 1, -1, -1):
		var ch: String = s.substr(i, 1)
		var v: int = int(table.get(ch, 0))
		if v < prev:
			total -= v
		else:
			total += v
			prev = v
	return total

func _distractors(value: int) -> Array:
	var offsets: Array = [1, -1, 2, -2, 5, -5, 10, -10, 4, -4, 50, -50, 100, -100]
	# shuffle offsets
	for i in range(offsets.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = int(offsets[i])
		offsets[i] = offsets[j]
		offsets[j] = tmp
	var out: Array = [value]
	for i in range(offsets.size()):
		if out.size() >= 4:
			break
		var cand: int = value + int(offsets[i])
		if cand >= 1 and cand <= 3999 and not out.has(cand):
			out.append(cand)
	var bump: int = 3
	while out.size() < 4:
		if not out.has(value + bump):
			out.append(value + bump)
		bump += 1
	for i in range(out.size() - 1, 0, -1):
		var j2: int = rng.randi_range(0, i)
		var tmp2: int = int(out[i])
		out[i] = out[j2]
		out[j2] = tmp2
	return out

func _set_question(value: int, is_reverse: bool) -> void:
	target = value
	reverse = is_reverse
	choices = _distractors(value)
	correct_idx = choices.find(value)
	picked_idx = -1
	gate_open = 0.0
	state = "play"

func _new_question() -> void:
	level = mini(correct / 5, 2)
	var hi: int = int(LEVEL_MAX[level])
	var lo: int = 2
	if level == 1:
		lo = 21
	elif level == 2:
		lo = 101
	var value: int = rng.randi_range(lo, hi)
	var is_reverse: bool = correct >= 2 and rng.randf() < 0.35
	_set_question(value, is_reverse)

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("GATES %d/%d   LEVEL %d   HEARTS %d   %ds" % [correct, GOAL,
		level + 1, hearts, int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _add(n: int) -> void:
	if ctx != null:
		ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-240, 240),
			rng.randf_range(-320, -40)), "t": 0.0, "col": col})

func _choice_rect(i: int) -> Rect2:
	var col: int = i % 2
	var row: int = i / 2
	return Rect2(56.0 + float(col) * 324.0, 742.0 + float(row) * 168.0, 284.0, 140.0)

func answer(i: int) -> bool:
	if state != "play" or i < 0 or i >= choices.size():
		return false
	picked_idx = i
	state = "feedback"
	state_t = 1.05
	if i == correct_idx:
		correct += 1
		streak += 1
		var pts: int = 60 + level * 40 + mini(streak, 10) * 5
		_add(pts)
		_sfx("coin", 0.95 + float(mini(streak, 8)) * 0.05)
		_burst(Vector2(W * 0.5, 470.0), Color(0.95, 0.82, 0.45), 26)
		msg = "%s = %d. Gate open! +%d" % [to_roman(target), target, pts]
		msg_t = 2.2
		_update_hud()
		return true
	hearts -= 1
	streak = 0
	_sfx("hurt")
	_burst(Vector2(W * 0.5, 470.0), Color(0.92, 0.42, 0.36), 16)
	msg = "Stone trap! %s = %d." % [to_roman(target), target]
	msg_t = 2.6
	_update_hud()
	return false

func _after_feedback() -> void:
	if correct >= GOAL:
		state = "over"
		_sfx("win")
		if ctx != null:
			ctx.end_game(true, "TREASURE OF THE RUINS!")
		return
	if hearts <= 0:
		state = "over"
		_sfx("lose")
		if ctx != null:
			ctx.end_game(false, "THE RUINS KEEP THEIR SECRET")
		return
	var old_level: int = level
	_new_question()
	if level > old_level:
		_sfx("power")
		msg = "Deeper ruins! Numerals up to %d." % int(LEVEL_MAX[level])
		msg_t = 2.6
		_burst(Vector2(W * 0.5, 360.0), Color(0.55, 0.90, 0.65), 30)
	_update_hud()

func process_game(delta: float) -> void:
	time += delta
	if msg_t > 0.0:
		msg_t -= delta
	if state == "feedback":
		state_t -= delta
		if picked_idx == correct_idx:
			gate_open = minf(gate_open + delta * 1.6, 1.0)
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
				ctx.end_game(false, "TORCH BURNED OUT - %d GATES" % correct)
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
	for i in range(choices.size()):
		if _choice_rect(i).has_point(p):
			answer(i)
			return
	_sfx("ui", 0.7)

func smoke_exercise() -> Dictionary:
	var math_ok: bool = to_roman(1994) == "MCMXCIV" and to_roman(49) == "XLIX" \
		and to_roman(2026) == "MMXXVI" and from_roman("MCMXCIV") == 1994 \
		and from_roman(to_roman(888)) == 888
	var before: int = correct
	_set_question(1994, false)
	var tapped: bool = answer(correct_idx)
	return {"ok": math_ok and tapped and correct == before + 1,
		"correct": correct, "level": level + 1}

func _draw_hearts() -> void:
	for i in range(3):
		var hx: float = 70.0 + float(i) * 50.0
		var hcol: Color = Color(0.92, 0.36, 0.42) if i < hearts else Color(1, 1, 1, 0.22)
		circ(Vector2(hx - 10, top_pad + 62), 13, hcol)
		circ(Vector2(hx + 10, top_pad + 62), 13, hcol)
		var tri := PackedVector2Array([Vector2(hx - 21, top_pad + 70),
			Vector2(hx + 21, top_pad + 70), Vector2(hx, top_pad + 98)])
		draw_colored_polygon(tri, hcol)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.30, 0.22, 0.14), Color(0.13, 0.10, 0.08))
	# distant ruined columns and jungle silhouettes
	for i in range(5):
		var cx0: float = 40.0 + float(i) * 165.0
		var ch: float = 190.0 + float((i * 53) % 90)
		rr(Rect2(cx0, top_pad + 250.0 - ch, 44, ch), Color(0.22, 0.18, 0.13, 0.85), 6)
		rr(Rect2(cx0 - 8, top_pad + 242.0 - ch, 60, 18), Color(0.26, 0.21, 0.15, 0.9), 5)
	for i in range(7):
		var lx: float = 30.0 + float(i) * 110.0
		circ(Vector2(lx, top_pad + 46.0 + float((i * 37) % 40)), 46.0,
			Color(0.14, 0.30, 0.16, 0.75))
	# progress, hearts, timer
	rr(Rect2(56, top_pad + 14, W - 112, 20), Color(0, 0, 0, 0.45), 10)
	rr(Rect2(56, top_pad + 14, (W - 112.0) * float(correct) / float(GOAL), 20),
		Color(0.95, 0.78, 0.42), 10)
	_draw_hearts()
	var tfrac: float = clampf(time_left / TIME_LIMIT, 0.0, 1.0)
	rr(Rect2(240, top_pad + 52, 424, 18), Color(0, 0, 0, 0.45), 9)
	rr(Rect2(240, top_pad + 52, 424.0 * tfrac, 18),
		Color(0.55, 0.85, 0.65) if time_left > 30.0 else Color(0.95, 0.42, 0.38), 9)
	txt("LEVEL %d - NUMERALS TO %d" % [level + 1, int(LEVEL_MAX[level])],
		452, top_pad + 100, 24, Color(1, 1, 1, 0.92), 440)
	if streak >= 3:
		txt("STREAK x%d" % streak, 120, top_pad + 126, 25, Color(0.99, 0.85, 0.45), 210)
	# stone gate: pillars, lintel, doors that swing with gate_open
	var gy: float = top_pad + 150.0
	rr(Rect2(86, gy + 60, 92, 330), Color(0.48, 0.42, 0.34), 10)
	rr(Rect2(W - 178, gy + 60, 92, 330), Color(0.48, 0.42, 0.34), 10)
	for i in range(5):
		var by: float = gy + 92.0 + float(i) * 62.0
		rr(Rect2(96, by, 72, 8), Color(0.36, 0.31, 0.25), 4)
		rr(Rect2(W - 168, by, 72, 8), Color(0.36, 0.31, 0.25), 4)
	rr(Rect2(64, gy, W - 128, 84), Color(0.55, 0.48, 0.38), 12)
	rr_outline(Rect2(64, gy, W - 128, 84), Color(0.95, 0.78, 0.42), 12, 4)
	var prompt: String = str(target) if reverse else to_roman(target)
	var psize: int = 64
	if prompt.length() > 6:
		psize = 48
	txt(prompt, W * 0.5, gy + 60, psize, Color(0.20, 0.15, 0.08), W - 170.0)
	# doorway darkness + glow, doors slide apart
	rr(Rect2(178, gy + 84, W - 356, 306), Color(0.05, 0.04, 0.05), 8)
	if gate_open > 0.02:
		rr(Rect2(178, gy + 84, (W - 356.0) * gate_open, 306),
			Color(0.99, 0.85, 0.45, 0.28 + 0.4 * gate_open), 8)
		star(Vector2(W * 0.5, gy + 230), 34.0 * gate_open + 6.0,
			Color(0.99, 0.88, 0.50), time * 1.2)
	var door_w: float = (W - 356.0) * 0.5 * (1.0 - gate_open)
	rr(Rect2(178, gy + 84, door_w, 306), Color(0.40, 0.34, 0.27), 6)
	rr(Rect2(W - 178 - door_w, gy + 84, door_w, 306), Color(0.40, 0.34, 0.27), 6)
	for i in range(4):
		var dy: float = gy + 130.0 + float(i) * 66.0
		rr(Rect2(186, dy, maxf(door_w - 16.0, 0.0), 7), Color(0.30, 0.25, 0.20), 3)
		rr(Rect2(W - 170 - door_w, dy, maxf(door_w - 16.0, 0.0), 7),
			Color(0.30, 0.25, 0.20), 3)
	# torches with flicker
	for side in range(2):
		var tx: float = 52.0 if side == 0 else W - 52.0
		rr(Rect2(tx - 6, gy + 190, 12, 70), Color(0.35, 0.22, 0.12), 5)
		var fl: float = 1.0 + sin(time * 11.0 + float(side) * 2.4) * 0.16
		circ(Vector2(tx, gy + 168), 30.0 * fl, Color(1.0, 0.62, 0.20, 0.30))
		circ(Vector2(tx, gy + 170), 16.0 * fl, Color(1.0, 0.72, 0.28))
		circ(Vector2(tx, gy + 176), 8.0 * fl, Color(1.0, 0.92, 0.60))
	txt("Which stone matches the gate?" if not reverse else "Which Roman stone matches?",
		W * 0.5, 722, 28, Color(1, 1, 1, 0.95), 640)
	# answer stones
	for i in range(choices.size()):
		var r: Rect2 = _choice_rect(i)
		var val: int = int(choices[i])
		var body: Color = Color(0.52, 0.46, 0.38)
		if state == "feedback" and i == correct_idx:
			body = Color(0.34, 0.66, 0.40)
		elif state == "feedback" and i == picked_idx:
			body = Color(0.78, 0.32, 0.28)
		rr(Rect2(r.position.x, r.position.y + 8, r.size.x, r.size.y),
			Color(0, 0, 0, 0.35), 18)
		rr(r, body, 18)
		rr_outline(r, Color(0.95, 0.78, 0.42) if i == picked_idx else Color(0.30, 0.26, 0.20),
			18, 4)
		rr(Rect2(r.position.x + 14, r.position.y + 12, r.size.x - 28, 10),
			Color(1, 1, 1, 0.18), 5)
		var label: String = to_roman(val) if reverse else str(val)
		var lsize: int = 54
		if label.length() > 5:
			lsize = 40
		txt(label, r.position.x + r.size.x * 0.5, r.position.y + 92, lsize,
			Color(0.16, 0.12, 0.07), r.size.x - 24.0)
	for p in particles:
		var pd: Dictionary = p
		var pos2: Vector2 = pd["pos"]
		var col: Color = pd["col"]
		var a: float = 1.0 - float(pd["t"]) / 1.05
		circ(pos2, 6.0 * a + 2.0, Color(col.r, col.g, col.b, a))
	var pill := Rect2(50, H - 118, W - 100, 56)
	rr(pill, Color(0.10, 0.08, 0.06, 0.94), 14)
	var line: String = msg if msg_t > 0.0 and msg != "" else "I=1  V=5  X=10  L=50  C=100  D=500  M=1000"
	txt(line, W * 0.5, H - 82, 25, Color.WHITE, W - 130.0)

extends "res://scripts/game_base.gd"
## Synonym Bridge Builder — landscape 1280x720. A cart is rolling toward a
## broken bridge over the river. Each correct synonym lays one plank; finish
## the bridge before the cart arrives. Four bridges, longer and faster each
## time. Wrong picks shake loose 4 seconds; if the cart reaches the gap you
## lose a heart. Three lost hearts ends the run.

# [prompt, correct synonym, distractor, distractor, distractor]
const PAIRS: Array = [
	["happy", "joyful", "sad", "angry", "tired"],
	["big", "huge", "tiny", "narrow", "weak"],
	["fast", "quick", "slow", "late", "still"],
	["smart", "clever", "silly", "rude", "shy"],
	["brave", "bold", "afraid", "quiet", "gentle"],
	["begin", "start", "finish", "wait", "hide"],
	["end", "finish", "start", "open", "grow"],
	["bright", "radiant", "dull", "dark", "plain"],
	["calm", "peaceful", "noisy", "wild", "busy"],
	["strong", "mighty", "weak", "soft", "small"],
	["small", "tiny", "huge", "wide", "loud"],
	["glad", "pleased", "sorry", "bored", "cross"],
	["rich", "wealthy", "poor", "plain", "empty"],
	["neat", "tidy", "messy", "dirty", "rough"],
	["loud", "noisy", "silent", "soft", "calm"],
	["hard", "difficult", "easy", "soft", "smooth"],
	["easy", "simple", "hard", "tricky", "heavy"],
	["funny", "amusing", "serious", "dull", "sad"],
	["pretty", "beautiful", "plain", "ugly", "dull"],
	["angry", "furious", "calm", "happy", "kind"],
	["tired", "weary", "awake", "fresh", "lively"],
	["hungry", "starving", "full", "thirsty", "sleepy"],
	["cold", "chilly", "warm", "hot", "sunny"],
	["hot", "scorching", "cold", "cool", "rainy"],
	["wet", "soaked", "dry", "dusty", "clean"],
	["old", "ancient", "new", "young", "fresh"],
	["kind", "caring", "cruel", "rude", "selfish"],
	["rude", "impolite", "polite", "kind", "gentle"],
	["polite", "courteous", "rude", "loud", "proud"],
	["shy", "timid", "bold", "loud", "brave"],
	["scared", "afraid", "brave", "calm", "safe"],
	["safe", "secure", "risky", "lost", "broken"],
	["broken", "shattered", "fixed", "whole", "new"],
	["whole", "entire", "part", "half", "broken"],
	["near", "close", "far", "distant", "apart"],
	["far", "distant", "near", "close", "beside"],
]
const PLANKS_NEEDED: Array = [5, 6, 7, 8]
const ROUND_TIME: Array = [48.0, 46.0, 44.0, 42.0]
const RIVER_NAMES: Array = ["Pebble Creek", "Willow River", "Granite Gorge", "Thunder Falls"]

var round_i: int = 0
var hearts: int = 3
var planks_laid: int = 0
var time_left: float = 48.0
var state: String = "play"
var state_t: float = 0.0
var deck: Array = []
var deck_pos: int = 0
var prompt: String = "happy"
var options: Array = ["joyful", "sad", "angry", "tired"]
var correct_i: int = 0
var wrong_i: int = -1
var wrong_t: float = 0.0
var good_i: int = -1
var good_t: float = 0.0
var cart_x: float = 90.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
	return {"title": "Synonym Bridge Builder",
		"tagline": "Right words lay the planks!",
		"howto": ["A cart is rolling toward the broken bridge.",
			"Tap the word that means the same as the sign word.",
			"Each correct synonym lays one plank. Wrong picks cost 4s.",
			"Finish all 4 bridges before the cart arrives!"],
		"bg": Color(0.10, 0.24, 0.38), "accent": Color(0.99, 0.78, 0.32),
		"accent2": Color(0.45, 0.85, 0.55)}

func start_game() -> void:
	round_i = 0
	hearts = 3
	particles = []
	deck = []
	for i in range(PAIRS.size()):
		deck.append(i)
	deck.shuffle()
	deck_pos = 0
	_setup_round()
	msg = "Bridge 1: %s. Pick synonyms to lay planks!" % str(RIVER_NAMES[0])
	msg_t = 3.2

func _setup_round() -> void:
	planks_laid = 0
	time_left = float(ROUND_TIME[round_i])
	state = "play"
	wrong_i = -1
	good_i = -1
	cart_x = 90.0
	_next_prompt()
	_update_hud()

func _next_prompt() -> void:
	if deck_pos >= deck.size():
		deck.shuffle()
		deck_pos = 0
	var pair: Array = PAIRS[int(deck[deck_pos])]
	deck_pos += 1
	prompt = str(pair[0])
	options = [str(pair[1]), str(pair[2]), str(pair[3]), str(pair[4])]
	options.shuffle()
	correct_i = options.find(str(pair[1]))

func _needed() -> int:
	return int(PLANKS_NEEDED[round_i])

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("BRIDGE %d/4   PLANKS %d/%d   HEARTS %d   %ds" % [round_i + 1,
		planks_laid, _needed(), hearts, int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _add(n: int) -> void:
	if ctx != null:
		ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-230, 230),
			rng.randf_range(-320, -60)), "t": 0.0, "col": col})

func _option_rect(i: int) -> Rect2:
	return Rect2(70.0 + float(i) * 300.0, 566.0, 276.0, 96.0)

func _gap_left() -> float:
	return 430.0

func _gap_right() -> float:
	return 1010.0

func _plank_rect(i: int) -> Rect2:
	var slot_w: float = (_gap_right() - _gap_left()) / float(_needed())
	return Rect2(_gap_left() + float(i) * slot_w + 3.0, 392.0, slot_w - 6.0, 30.0)

func _choose(i: int) -> void:
	if state != "play" or i < 0 or i >= options.size():
		return
	if i == correct_i:
		planks_laid += 1
		good_i = i
		good_t = 0.45
		_add(50)
		_sfx("good", 0.95 + float(planks_laid) * 0.05)
		var pr: Rect2 = _plank_rect(planks_laid - 1)
		_burst(pr.get_center(), Color(0.99, 0.85, 0.40), 12)
		msg = "\"%s\" means \"%s\" - plank laid!" % [str(options[i]), prompt]
		msg_t = 1.8
		if planks_laid >= _needed():
			_bridge_done()
		else:
			_next_prompt()
	else:
		wrong_i = i
		wrong_t = 0.55
		time_left -= 4.0
		_sfx("bad")
		msg = "\"%s\" does not mean \"%s\". The cart rolls faster!" % [str(options[i]), prompt]
		msg_t = 2.2
	_update_hud()

func _bridge_done() -> void:
	var bonus: int = 200 + int(time_left) * 5
	_add(bonus)
	state = "cross"
	state_t = 2.2
	_sfx("win", 1.0 + float(round_i) * 0.06)
	_burst(Vector2(720, 380), Color(0.55, 0.95, 0.60), 36)
	msg = "Bridge complete! The cart crosses safely. Bonus +%d" % bonus
	msg_t = 2.2

func _advance() -> void:
	round_i += 1
	if round_i >= 4:
		state = "over"
		if ctx != null:
			ctx.end_game(true, "ALL BRIDGES BUILT!")
		return
	_setup_round()
	msg = "Bridge %d: %s - %d planks needed!" % [round_i + 1,
		str(RIVER_NAMES[round_i]), _needed()]
	msg_t = 3.0

func _cart_arrives() -> void:
	hearts -= 1
	_sfx("hurt")
	_burst(Vector2(_gap_left() - 30.0, 400.0), Color(0.95, 0.45, 0.40), 22)
	if hearts <= 0:
		state = "over"
		msg = "The cart tumbles into the river..."
		msg_t = 3.0
		_update_hud()
		if ctx != null:
			ctx.end_game(false, "BRIDGE UNFINISHED")
		return
	time_left = float(ROUND_TIME[round_i]) * 0.45
	msg = "The cart skids to a stop! Heart lost - hurry and finish!"
	msg_t = 3.0
	_update_hud()

func process_game(delta: float) -> void:
	time += delta
	if msg_t > 0.0:
		msg_t -= delta
	if wrong_t > 0.0:
		wrong_t -= delta
	if good_t > 0.0:
		good_t -= delta
	if state == "play":
		time_left -= delta
		var total: float = float(ROUND_TIME[round_i])
		var frac: float = clampf(1.0 - time_left / total, 0.0, 1.0)
		cart_x = lerpf(90.0, _gap_left() - 86.0, frac)
		if time_left <= 0.0:
			time_left = 0.0
			_cart_arrives()
		_update_hud()
	elif state == "cross":
		state_t -= delta
		cart_x = lerpf(_gap_left() - 86.0, 1140.0, clampf(1.0 - state_t / 2.2, 0.0, 1.0))
		if state_t <= 0.0:
			_advance()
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
	for i in range(4):
		if _option_rect(i).has_point(p):
			_choose(i)
			return

func smoke_exercise() -> Dictionary:
	var before: int = planks_laid
	var r: Rect2 = _option_rect(correct_i)
	# Tap the correct synonym through the real input path.
	handle_input(_fake_press(r.get_center()))
	var ok: bool = planks_laid == before + 1 and state == "play"
	return {"ok": ok, "prompt": prompt, "planks": planks_laid}

func _fake_press(p: Vector2) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.pressed = true
	e.position = p
	return e

func _draw_cart(x: float, ground_y: float) -> void:
	var bounce: float = sin(time * 14.0) * 2.0 if state == "play" or state == "cross" else 0.0
	var by: float = ground_y - 58.0 + bounce
	# crates
	rr(Rect2(x - 52, by - 46, 46, 46), Color(0.72, 0.50, 0.28), 6)
	rr_outline(Rect2(x - 52, by - 46, 46, 46), Color(0.45, 0.30, 0.16), 6, 3)
	rr(Rect2(x - 2, by - 38, 40, 38), Color(0.80, 0.58, 0.34), 6)
	rr_outline(Rect2(x - 2, by - 38, 40, 38), Color(0.45, 0.30, 0.16), 6, 3)
	# bed and driver
	rr(Rect2(x - 64, by, 128, 18), Color(0.50, 0.34, 0.18), 6)
	circ(Vector2(x + 44, by - 34), 17, Color(0.98, 0.80, 0.62))
	rr(Rect2(x + 26, by - 52, 36, 12), Color(0.85, 0.30, 0.28), 6)
	rr(Rect2(x + 30, by - 20, 28, 22), Color(0.25, 0.55, 0.80), 7)
	# wheels
	for wx in [x - 40.0, x + 40.0]:
		circ(Vector2(wx, ground_y - 24.0), 24, Color(0.30, 0.20, 0.12))
		circ(Vector2(wx, ground_y - 24.0), 10, Color(0.85, 0.70, 0.45))
		var ang: float = x * 0.045
		draw_line(Vector2(wx, ground_y - 24.0),
			Vector2(wx + cos(ang) * 20.0, ground_y - 24.0 + sin(ang) * 20.0),
			Color(0.85, 0.70, 0.45), 5.0, true)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.35, 0.62, 0.88), Color(0.75, 0.90, 0.98))
	# sun and clouds
	circ(Vector2(1160, 150), 46, Color(1.0, 0.90, 0.45))
	circ(Vector2(1160, 150), 60, Color(1.0, 0.90, 0.45, 0.25))
	for i in range(4):
		var cx: float = fmod(float(i) * 360.0 + time * 14.0, 1420.0) - 70.0
		var cy: float = 130.0 + float(i % 2) * 46.0
		circ(Vector2(cx, cy), 30, Color(1, 1, 1, 0.9))
		circ(Vector2(cx + 36, cy + 6), 24, Color(1, 1, 1, 0.9))
		circ(Vector2(cx - 36, cy + 8), 22, Color(1, 1, 1, 0.9))
	# far hills
	for i in range(5):
		var hx: float = float(i) * 300.0 + 60.0
		circ(Vector2(hx, 470), 190, Color(0.45, 0.72, 0.50, 0.75))
	# river
	rr(Rect2(_gap_left() - 10, 430, _gap_right() - _gap_left() + 20, 130),
		Color(0.16, 0.48, 0.78), 10)
	for i in range(7):
		var wy: float = 458.0 + float(i) * 15.0
		var off: float = fmod(time * 60.0 + float(i) * 90.0, 120.0)
		for k in range(5):
			var wx2: float = _gap_left() + 30.0 + float(k) * 120.0 + off - 60.0
			if wx2 > _gap_left() + 16.0 and wx2 < _gap_right() - 40.0:
				draw_line(Vector2(wx2, wy), Vector2(wx2 + 34, wy),
					Color(1, 1, 1, 0.45), 4.0, true)
	# cliffs
	rr(Rect2(0, 392, _gap_left(), 168), Color(0.55, 0.42, 0.30), 8)
	rr(Rect2(_gap_right(), 392, W - _gap_right(), 168), Color(0.55, 0.42, 0.30), 8)
	rr(Rect2(0, 392, _gap_left(), 26), Color(0.40, 0.72, 0.38), 8)
	rr(Rect2(_gap_right(), 392, W - _gap_right(), 26), Color(0.40, 0.72, 0.38), 8)
	for i in range(9):
		var rx: float = 30.0 + float(i) * 46.0
		circ(Vector2(rx, 470.0 + fmod(float(i) * 53.0, 70.0)), 9, Color(0, 0, 0, 0.14))
		var rx2: float = _gap_right() + 26.0 + float(i % 5) * 48.0
		circ(Vector2(rx2, 466.0 + fmod(float(i) * 61.0, 74.0)), 9, Color(0, 0, 0, 0.14))
	# bridge posts and ropes
	for px in [_gap_left() - 8.0, _gap_right() + 8.0]:
		rr(Rect2(px - 9, 330, 18, 92), Color(0.42, 0.29, 0.16), 6)
	var rope_pts := PackedVector2Array()
	for i in range(25):
		var t: float = float(i) / 24.0
		var rx3: float = lerpf(_gap_left() - 8.0, _gap_right() + 8.0, t)
		var ry: float = 336.0 + sin(t * PI) * 26.0
		rope_pts.append(Vector2(rx3, ry))
	draw_polyline(rope_pts, Color(0.35, 0.24, 0.14), 5.0, true)
	# plank slots
	for i in range(_needed()):
		var pr: Rect2 = _plank_rect(i)
		if i < planks_laid:
			rr(pr, Color(0.78, 0.56, 0.32), 6)
			rr_outline(pr, Color(0.48, 0.33, 0.17), 6, 3)
			draw_line(pr.position + Vector2(8, 15), pr.end - Vector2(8, 15),
				Color(0.60, 0.42, 0.22), 3.0, true)
			circ(pr.position + Vector2(12, 15), 3.5, Color(0.35, 0.24, 0.14))
			circ(pr.end - Vector2(12, 15), 3.5, Color(0.35, 0.24, 0.14))
		else:
			rr(pr, Color(1, 1, 1, 0.20), 6)
			rr_outline(pr, Color(1, 1, 1, 0.55), 6, 2)
	_draw_cart(cart_x, 418.0)
	# prompt sign
	var sign := Rect2(390, 108, 500, 118)
	rr(Rect2(626, 226, 28, 74), Color(0.42, 0.29, 0.16), 6)
	rr(sign, Color(0.98, 0.93, 0.80), 18)
	rr_outline(sign, Color(0.55, 0.38, 0.20), 18, 5)
	txt("WHICH WORD MEANS THE SAME AS", 640, 146, 24, Color(0.45, 0.32, 0.18), 480)
	txt("\"%s\"?" % prompt, 640, 204, 58, Color(0.16, 0.30, 0.52), 480)
	# hearts and timer bar
	for i in range(3):
		var hx2: float = 60.0 + float(i) * 48.0
		var hcol: Color = Color(0.92, 0.32, 0.36) if i < hearts else Color(0, 0, 0, 0.25)
		circ(Vector2(hx2 - 10, 132), 13, hcol)
		circ(Vector2(hx2 + 10, 132), 13, hcol)
		var tri := PackedVector2Array([Vector2(hx2 - 21, 140), Vector2(hx2 + 21, 140),
			Vector2(hx2, 168)])
		draw_colored_polygon(tri, hcol)
	var total: float = float(ROUND_TIME[round_i])
	var tfrac: float = clampf(time_left / total, 0.0, 1.0)
	rr(Rect2(40, 196, 300, 22), Color(0, 0, 0, 0.35), 11)
	rr(Rect2(40, 196, 300.0 * tfrac, 22),
		Color(0.45, 0.85, 0.55) if time_left > 12.0 else Color(0.95, 0.40, 0.35), 11)
	txt(str(RIVER_NAMES[round_i]), 190, 188, 26, Color(0.12, 0.30, 0.42), 320)
	# option planks
	for i in range(4):
		var r: Rect2 = _option_rect(i)
		if i == wrong_i and wrong_t > 0.0:
			r.position.x += sin(time * 70.0) * 6.0
		var bg: Color = Color(0.82, 0.60, 0.34)
		if i == wrong_i and wrong_t > 0.0:
			bg = Color(0.88, 0.38, 0.34)
		elif i == good_i and good_t > 0.0:
			bg = Color(0.48, 0.85, 0.52)
		rr(Rect2(r.position + Vector2(0, 7), r.size), Color(0, 0, 0, 0.28), 16)
		rr(r, bg, 16)
		rr_outline(r, Color(0.48, 0.33, 0.17), 16, 4)
		draw_line(r.position + Vector2(16, 26), r.end - Vector2(16, 70),
			Color(0, 0, 0, 0.13), 3.0, true)
		draw_line(r.position + Vector2(16, 70), r.end - Vector2(16, 26),
			Color(0, 0, 0, 0.13), 3.0, true)
		txt(str(options[i]), r.get_center().x, r.get_center().y + 16, 44,
			Color(0.22, 0.14, 0.06), 260)
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 1.05
		circ(pos, 6.0 * a + 2.0, Color(col.r, col.g, col.b, a))
	if state == "cross":
		txt("CROSSING!", 720, 320, 52, Color(0.16, 0.55, 0.30), 480)
	var pill := Rect2(190, 514, 900, 44)
	rr(pill, Color(0.08, 0.20, 0.32, 0.92), 14)
	var line: String = msg if msg_t > 0.0 and msg != "" else "Tap the synonym to lay the next plank."
	txt(line, 640, 543, 25, Color.WHITE, 880)

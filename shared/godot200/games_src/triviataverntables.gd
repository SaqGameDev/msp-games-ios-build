extends "res://scripts/game_base.gd"
## Trivia Tavern Tables — portrait 720x1280. Quiz night at the tavern:
## answer category questions to win tables for your team. Every 3 correct
## answers wins a table; win all 5 tables (15 correct) to take the night.
## 20 seconds per question, 3 hearts for wrong or slow answers.

const GOAL_TABLES: int = 5
const PER_TABLE: int = 3
const QUESTION_TIME: float = 20.0
# category, question, correct answer, three wrong answers
const BANK: Array = [
	["GEOGRAPHY", "What is the capital of Australia?", "Canberra", "Sydney", "Perth", "Darwin"],
	["GEOGRAPHY", "Which is the largest hot desert on Earth?", "Sahara", "Gobi", "Mojave", "Kalahari"],
	["GEOGRAPHY", "What is the capital city of Canada?", "Ottawa", "Toronto", "Vancouver", "Calgary"],
	["GEOGRAPHY", "Which is the smallest continent?", "Australia", "Europe", "Africa", "Antarctica"],
	["SCIENCE", "What does the chemical symbol H2O stand for?", "Water", "Salt", "Oxygen", "Hydrogen gas"],
	["SCIENCE", "Which planet is known as the Red Planet?", "Mars", "Venus", "Jupiter", "Mercury"],
	["SCIENCE", "Which gas do plants absorb from the air?", "Carbon dioxide", "Oxygen", "Nitrogen", "Helium"],
	["SCIENCE", "At sea level, water boils at what temperature?", "100 C", "80 C", "90 C", "120 C"],
	["SPORT", "How many players does a soccer team field?", "11", "9", "10", "12"],
	["SPORT", "How many rings are on the Olympic flag?", "5", "4", "6", "7"],
	["SPORT", "A marathon is closest to how many kilometres?", "42", "26", "32", "52"],
	["SPORT", "In tennis, a score of zero is called what?", "Love", "Deuce", "Ace", "Fault"],
	["FOOD", "Sushi comes from which country?", "Japan", "China", "Thailand", "Korea"],
	["FOOD", "Guacamole is mainly made from what?", "Avocado", "Tomato", "Pepper", "Onion"],
	["FOOD", "Which spice is made from dried orchid pods?", "Vanilla", "Cinnamon", "Nutmeg", "Paprika"],
	["FOOD", "Tofu is made from which bean?", "Soybean", "Kidney bean", "Chickpea", "Lentil"],
	["ANIMALS", "Which is the fastest land animal?", "Cheetah", "Lion", "Horse", "Gazelle"],
	["ANIMALS", "A baby frog is called a what?", "Tadpole", "Froglet egg", "Polliwog pup", "Newt"],
	["ANIMALS", "Which is the largest mammal in the world?", "Blue whale", "Elephant", "Giraffe", "Hippo"],
	["ANIMALS", "Giant pandas mainly eat which plant?", "Bamboo", "Eucalyptus", "Grass", "Berries"],
]
func _cat_color(cat: String) -> Color:
	match cat:
		"GEOGRAPHY":
			return Color(0.35, 0.75, 0.95)
		"SCIENCE":
			return Color(0.55, 0.90, 0.60)
		"SPORT":
			return Color(0.98, 0.62, 0.35)
		"FOOD":
			return Color(0.95, 0.45, 0.55)
		"ANIMALS":
			return Color(0.80, 0.65, 0.98)
	return Color.WHITE

var hearts: int = 3
var correct: int = 0
var streak: int = 0
var state: String = "play"  # play | feedback | over
var state_t: float = 0.0
var time_left: float = QUESTION_TIME
var order: Array = []
var order_pos: int = 0
var current: int = 0  # index into BANK
var choices: Array = []  # answer strings
var correct_idx: int = 0
var picked_idx: int = -1
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
	return {"title": "Trivia Tavern Tables",
		"tagline": "Win every table on quiz night!",
		"howto": ["Questions come from five categories.",
			"Tap the right answer before the timer drains.",
			"Every 3 correct answers wins your team a table.",
			"Win all 5 tables to take quiz night!"],
		"bg": Color(0.20, 0.12, 0.08), "accent": Color(0.99, 0.78, 0.40),
		"accent2": Color(0.55, 0.85, 0.65)}

func start_game() -> void:
	hearts = 3
	correct = 0
	streak = 0
	state = "play"
	particles = []
	order = []
	for i in range(BANK.size()):
		order.append(i)
	_shuffle(order)
	order_pos = 0
	msg = "Quiz night begins! First question..."
	msg_t = 3.0
	_new_question()
	_update_hud()

func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = int(arr[i])
		arr[i] = arr[j]
		arr[j] = tmp

func tables_won() -> int:
	return mini(correct / PER_TABLE, GOAL_TABLES)

func _entry() -> Array:
	var e: Array = BANK[current]
	return e

func category() -> String:
	return String(_entry()[0])

func question_text() -> String:
	return String(_entry()[1])

func correct_answer() -> String:
	return String(_entry()[2])

func _new_question() -> void:
	if order_pos >= order.size():
		_shuffle(order)
		order_pos = 0
	current = int(order[order_pos])
	order_pos += 1
	var e: Array = _entry()
	choices = [String(e[2]), String(e[3]), String(e[4]), String(e[5])]
	for i in range(choices.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = String(choices[i])
		choices[i] = choices[j]
		choices[j] = tmp
	correct_idx = choices.find(correct_answer())
	picked_idx = -1
	time_left = QUESTION_TIME
	state = "play"

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("TABLES %d/%d   CORRECT %d   HEARTS %d   %ds" % [tables_won(),
		GOAL_TABLES, correct, hearts, int(ceil(maxf(time_left, 0.0)))])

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
	return Rect2(76.0, 640.0 + float(i) * 112.0, W - 152.0, 94.0)

func answer(i: int) -> bool:
	if state != "play" or i < 0 or i >= choices.size():
		return false
	picked_idx = i
	state = "feedback"
	state_t = 1.15
	if i == correct_idx:
		var tables_before: int = tables_won()
		correct += 1
		streak += 1
		var pts: int = 60 + int(time_left) * 2 + mini(streak, 10) * 5
		_add(pts)
		_sfx("coin", 0.95 + float(mini(streak, 8)) * 0.05)
		_burst(Vector2(W * 0.5, 520.0), Color(0.99, 0.82, 0.45), 24)
		if tables_won() > tables_before:
			_sfx("power")
			msg = "Table %d won for your team! +%d" % [tables_won(), pts]
		else:
			msg = "Correct - %s! +%d" % [correct_answer(), pts]
		msg_t = 2.4
		_update_hud()
		return true
	hearts -= 1
	streak = 0
	_sfx("hurt")
	msg = "Nope - the answer was %s." % correct_answer()
	msg_t = 2.6
	_update_hud()
	return false

func _time_out() -> void:
	picked_idx = -2
	state = "feedback"
	state_t = 1.15
	hearts -= 1
	streak = 0
	_sfx("bad")
	msg = "Too slow! The answer was %s." % correct_answer()
	msg_t = 2.6
	_update_hud()

func _after_feedback() -> void:
	if tables_won() >= GOAL_TABLES:
		state = "over"
		_sfx("win")
		if ctx != null:
			ctx.end_game(true, "QUIZ NIGHT CHAMPIONS!")
		return
	if hearts <= 0:
		state = "over"
		_sfx("lose")
		if ctx != null:
			ctx.end_game(false, "LAST TABLE LOST - %d WON" % tables_won())
		return
	_new_question()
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
			_time_out()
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
	var bank_ok: bool = BANK.size() >= 18 and correct_answer() != ""
	var before: int = correct
	var tapped: bool = answer(correct_idx)
	return {"ok": bank_ok and tapped and correct == before + 1,
		"correct": correct, "category": category()}

func _wrap(s: String, max_chars: int) -> Array:
	var lines: Array = []
	var words: PackedStringArray = s.split(" ")
	var line: String = ""
	for i in range(words.size()):
		var w: String = words[i]
		if line == "":
			line = w
		elif line.length() + 1 + w.length() <= max_chars:
			line += " " + w
		else:
			lines.append(line)
			line = w
	if line != "":
		lines.append(line)
	return lines

func _draw_table(cx: float, cy: float, won: bool, fill_frac: float) -> void:
	# chairs
	for side in range(2):
		var chx: float = cx - 52.0 if side == 0 else cx + 52.0
		rr(Rect2(chx - 13, cy - 16, 26, 44), Color(0.36, 0.22, 0.12), 7)
	# round table top with a gold rim once won
	circ(Vector2(cx, cy + 6), 46, Color(0, 0, 0, 0.35))
	circ(Vector2(cx, cy), 46, Color(0.55, 0.36, 0.18))
	ring(Vector2(cx, cy), 46, Color(0.99, 0.80, 0.35) if won else Color(0.40, 0.26, 0.14), 5.0)
	circ(Vector2(cx, cy), 34, Color(0.66, 0.45, 0.24))
	if won:
		star(Vector2(cx, cy), 20, Color(0.99, 0.85, 0.45), time * 0.6)
	elif fill_frac > 0.0:
		for i in range(PER_TABLE):
			var dx: float = -20.0 + float(i) * 20.0
			var lit: bool = float(i) < fill_frac * float(PER_TABLE)
			circ(Vector2(cx + dx, cy), 8,
				Color(0.55, 0.95, 0.65) if lit else Color(1, 1, 1, 0.30))

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.32, 0.20, 0.12), Color(0.16, 0.10, 0.07))
	# wooden wall planks
	for i in range(8):
		var px: float = float(i) * 92.0
		rr(Rect2(px, top_pad, 6, H - top_pad), Color(0, 0, 0, 0.22), 3)
	# hanging lamps
	for i in range(3):
		var lx: float = 130.0 + float(i) * 230.0
		var sway: float = sin(time * 1.6 + float(i) * 2.1) * 7.0
		draw_line(Vector2(lx, top_pad), Vector2(lx + sway, top_pad + 54),
			Color(0.25, 0.16, 0.09), 5.0)
		circ(Vector2(lx + sway, top_pad + 78), 40, Color(1.0, 0.78, 0.40, 0.28))
		circ(Vector2(lx + sway, top_pad + 78), 19, Color(1.0, 0.84, 0.48))
		rr(Rect2(lx + sway - 26, top_pad + 52, 52, 14), Color(0.30, 0.20, 0.11), 6)
	# barrels in the corners
	for side in range(2):
		var bx: float = 16.0 if side == 0 else W - 86.0
		rr(Rect2(bx, H - 300, 70, 150), Color(0.45, 0.29, 0.15), 20)
		rr(Rect2(bx, H - 268, 70, 10), Color(0.25, 0.16, 0.09), 5)
		rr(Rect2(bx, H - 196, 70, 10), Color(0.25, 0.16, 0.09), 5)
	# progress, hearts, streak
	rr(Rect2(56, top_pad + 104, W - 112, 20), Color(0, 0, 0, 0.45), 10)
	rr(Rect2(56, top_pad + 104,
		(W - 112.0) * float(correct) / float(GOAL_TABLES * PER_TABLE), 20),
		Color(0.99, 0.78, 0.40), 10)
	for i in range(3):
		var hx: float = 70.0 + float(i) * 50.0
		var hcol: Color = Color(0.92, 0.36, 0.42) if i < hearts else Color(1, 1, 1, 0.25)
		circ(Vector2(hx - 10, top_pad + 152), 13, hcol)
		circ(Vector2(hx + 10, top_pad + 152), 13, hcol)
		var tri := PackedVector2Array([Vector2(hx - 21, top_pad + 160),
			Vector2(hx + 21, top_pad + 160), Vector2(hx, top_pad + 188)])
		draw_colored_polygon(tri, hcol)
	txt("TABLES WON %d / %d" % [tables_won(), GOAL_TABLES], 452, top_pad + 170,
		26, Color(1, 1, 1, 0.95), 420)
	if streak >= 3:
		txt("STREAK x%d" % streak, 120, top_pad + 214, 25, Color(0.99, 0.85, 0.45), 210)
	# the five tavern tables
	for i in range(GOAL_TABLES):
		var tcx: float = 96.0 + float(i) * 132.0
		var tcy: float = top_pad + 262.0
		var won: bool = i < tables_won()
		var fill: float = 0.0
		if i == tables_won():
			fill = float(correct % PER_TABLE) / float(PER_TABLE)
		_draw_table(tcx, tcy, won, fill)
	# category pill + question timer
	var cat: String = category()
	var cat_col: Color = _cat_color(cat)
	rr(Rect2(W * 0.5 - 150, 428, 300, 48), cat_col, 24)
	txt(cat, W * 0.5, 462, 30, Color(0.14, 0.09, 0.05), 290)
	var tfrac: float = clampf(time_left / QUESTION_TIME, 0.0, 1.0)
	rr(Rect2(76, 492, W - 152, 18), Color(0, 0, 0, 0.45), 9)
	rr(Rect2(76, 492, (W - 152.0) * tfrac, 18),
		Color(0.55, 0.95, 0.65) if time_left > 6.0 else Color(0.95, 0.42, 0.38), 9)
	# question card
	var card := Rect2(56, 524, W - 112, 100)
	rr(Rect2(card.position.x, card.position.y + 7, card.size.x, card.size.y),
		Color(0, 0, 0, 0.35), 18)
	rr(card, Color(0.96, 0.90, 0.78), 18)
	rr_outline(card, Color(0.99, 0.78, 0.40), 18, 4)
	var lines: Array = _wrap(question_text(), 34)
	for i in range(lines.size()):
		var ly: float = card.position.y + 44.0 + float(i) * 38.0
		if lines.size() == 1:
			ly = card.position.y + 64.0
		txt(String(lines[i]), W * 0.5, ly, 34, Color(0.22, 0.14, 0.08), W - 150.0)
	# answer buttons
	var letters: Array = ["A", "B", "C", "D"]
	for i in range(choices.size()):
		var r: Rect2 = _choice_rect(i)
		var body: Color = Color(0.30, 0.19, 0.11, 0.97)
		if state == "feedback" and i == correct_idx:
			body = Color(0.24, 0.58, 0.34)
		elif state == "feedback" and i == picked_idx:
			body = Color(0.78, 0.30, 0.28)
		rr(Rect2(r.position.x, r.position.y + 6, r.size.x, r.size.y),
			Color(0, 0, 0, 0.35), 16)
		rr(r, body, 16)
		rr_outline(r, Color(0.99, 0.78, 0.40) if i == picked_idx else cat_col, 16, 3)
		circ(Vector2(r.position.x + 46, r.position.y + 47), 27, cat_col)
		txt(String(letters[i]), r.position.x + 46, r.position.y + 60, 34,
			Color(0.14, 0.09, 0.05), 60)
		txt(String(choices[i]), r.position.x + r.size.x * 0.5 + 30.0,
			r.position.y + 62, 36, Color.WHITE, r.size.x - 130.0)
	for p in particles:
		var pd: Dictionary = p
		var pos2: Vector2 = pd["pos"]
		var col: Color = pd["col"]
		var a: float = 1.0 - float(pd["t"]) / 1.05
		circ(pos2, 6.0 * a + 2.0, Color(col.r, col.g, col.b, a))
	var pill := Rect2(50, H - 104, W - 100, 56)
	rr(pill, Color(0.14, 0.09, 0.06, 0.95), 14)
	var line: String = msg if msg_t > 0.0 and msg != "" else "Three right answers win a table."
	txt(line, W * 0.5, H - 68, 25, Color.WHITE, W - 130.0)

extends "res://scripts/game_base.gd"
## Anagram Atlas — unscramble travel destinations against the clock.

const MAX_STAGE: int = 5
const WORDS_PER_STAGE: int = 2
const POOLS: Array = [
	[["ROME", "Capital of Italy"], ["PERU", "Home of Machu Picchu"],
		["OSLO", "Capital of Norway"], ["CUBA", "Caribbean island nation"],
		["BALI", "Island of the Gods"]],
	[["TOKYO", "Capital of Japan"], ["PARIS", "City of Light"],
		["CAIRO", "City by the pyramids"], ["SEOUL", "Capital of South Korea"],
		["DELHI", "Capital city of India"]],
	[["LONDON", "Home of Big Ben"], ["MADRID", "Capital of Spain"],
		["SYDNEY", "Harbour city down under"], ["BERLIN", "Capital of Germany"],
		["LISBON", "Capital of Portugal"]],
	[["BANGKOK", "Capital of Thailand"], ["TORONTO", "Canada's biggest city"],
		["NAIROBI", "Capital of Kenya"], ["CHICAGO", "The Windy City"],
		["ATLANTA", "Capital of Georgia, USA"]],
	[["ISTANBUL", "City on two continents"], ["BUDAPEST", "Capital of Hungary"],
		["HELSINKI", "Capital of Finland"], ["MONTREAL", "French-speaking Canada"],
		["VALENCIA", "Spanish city of oranges"]]]

var stage: int = 1
var solved_in_stage: int = 0
var total_solved: int = 0
var word: String = ""
var clue: String = ""
var tiles: Array = []
var slots: Array = []
var used_words: Array = []
var time_left: float = 150.0
var time_max: float = 150.0
var hints: int = 3
var mistakes: int = 0
var message: String = ""
var msg_timer: float = 0.0
var shake: float = 0.0
var celebrate: float = 0.0
var particles: Array = []
var over: bool = false
var hud_sec: int = -1

func meta() -> Dictionary:
	return {"title": "Anagram Atlas", "tagline": "Unscramble the world, one city at a time.",
		"howto": ["Tap letter tiles to spell the travel destination.",
			"Use the clue — tap a placed letter to send it back.",
			"Solve 2 places per stage across 5 stages.",
			"Beat the clock! Hints help when you're stuck."],
		"bg": Color(0.07, 0.20, 0.30), "accent": Color(0.99, 0.72, 0.30),
		"accent2": Color(0.40, 0.90, 0.80)}

func start_game() -> void:
	stage = 1
	solved_in_stage = 0
	total_solved = 0
	used_words.clear()
	time_max = 150.0
	time_left = time_max
	hints = 3
	mistakes = 0
	over = false
	particles.clear()
	_next_word()
	message = "Stage 1 — where are we headed?"
	msg_timer = 2.4
	_update_hud(true)

func _next_word() -> void:
	var pool: Array = POOLS[stage - 1]
	var choices: Array = []
	for entry in pool:
		var pair: Array = entry
		if not used_words.has(String(pair[0])):
			choices.append(pair)
	if choices.is_empty():
		choices = pool.duplicate()
	var pick: Array = choices[rng.randi_range(0, choices.size() - 1)]
	word = String(pick[0])
	clue = String(pick[1])
	used_words.append(word)
	_build_tiles()

func _build_tiles() -> void:
	var letters: Array = []
	for i in range(word.length()):
		letters.append(word.substr(i, 1))
	for attempt in range(24):
		letters.shuffle()
		var joined: String = ""
		for ch in letters:
			joined += String(ch)
		if joined != word:
			break
	tiles.clear()
	for i in range(letters.size()):
		tiles.append({"letter": String(letters[i]), "used": false})
	slots.clear()
	for i in range(word.length()):
		slots.append(-1)

func _update_hud(force: bool = false) -> void:
	var sec: int = int(ceil(time_left))
	if force or sec != hud_sec:
		hud_sec = sec
		ctx.set_hud("STAGE %d/%d   %ds" % [stage, MAX_STAGE, sec])

func process_game(delta: float) -> void:
	super.process_game(delta)
	if over:
		return
	msg_timer = maxf(0.0, msg_timer - delta)
	shake = maxf(0.0, shake - delta * 3.0)
	celebrate = maxf(0.0, celebrate - delta)
	_update_particles(delta)
	time_left -= delta
	_update_hud()
	if time_left <= 0.0:
		time_left = 0.0
		over = true
		ctx.sfx("lose", 0.9)
		ctx.end_game(false, "OUT OF TIME, TRAVELLER!")
	queue_redraw()

func current_answer() -> String:
	var s: String = ""
	for idx in slots:
		var ti: int = int(idx)
		if ti >= 0:
			var t: Dictionary = tiles[ti]
			s += String(t["letter"])
	return s

func tap_tile(ti: int) -> bool:
	if over or ti < 0 or ti >= tiles.size():
		return false
	var t: Dictionary = tiles[ti]
	if bool(t["used"]):
		return false
	for s in range(slots.size()):
		if int(slots[s]) == -1:
			slots[s] = ti
			t["used"] = true
			ctx.sfx("tap", 1.0 + float(s) * 0.05)
			_check_answer()
			return true
	return false

func tap_slot(s: int) -> bool:
	if over or s < 0 or s >= slots.size():
		return false
	var ti: int = int(slots[s])
	if ti == -1:
		return false
	slots[s] = -1
	var t: Dictionary = tiles[ti]
	t["used"] = false
	ctx.sfx("ui", 0.85)
	return true

func _check_answer() -> void:
	for idx in slots:
		if int(idx) == -1:
			return
	if current_answer() == word:
		_word_solved()
	else:
		mistakes += 1
		shake = 1.0
		time_left = maxf(1.0, time_left - 4.0)
		message = "Not quite — minus 4 seconds!"
		msg_timer = 1.8
		ctx.sfx("bad", 0.85)
		_update_hud(true)

func _word_solved() -> void:
	var gained: int = word.length() * 30 + stage * 20
	ctx.add_score(gained)
	total_solved += 1
	solved_in_stage += 1
	celebrate = 1.0
	_burst(Vector2(W * 0.5, H * 0.36))
	ctx.sfx("coin", 1.1)
	if stage >= MAX_STAGE and solved_in_stage >= WORDS_PER_STAGE:
		ctx.add_score(int(time_left) * 3)
		over = true
		ctx.sfx("win", 1.0)
		ctx.end_game(true, "WORLD EXPLORER!")
		return
	if solved_in_stage >= WORDS_PER_STAGE:
		stage += 1
		solved_in_stage = 0
		time_left = minf(time_max, time_left + 25.0)
		message = "%s! +%d — Stage %d, +25s" % [word, gained, stage]
		ctx.sfx("power", 1.1)
	else:
		message = "%s! +%d points" % [word, gained]
	msg_timer = 2.2
	_next_word()
	_update_hud(true)

func use_hint() -> bool:
	if over or hints <= 0:
		if hints <= 0:
			message = "No hints left!"
			msg_timer = 1.4
			ctx.sfx("bad", 0.9)
		return false
	var pos: int = -1
	for s in range(slots.size()):
		var ti: int = int(slots[s])
		if ti == -1:
			pos = s
			break
		var t: Dictionary = tiles[ti]
		if String(t["letter"]) != word.substr(s, 1):
			pos = s
			break
	if pos == -1:
		return false
	for s in range(pos, slots.size()):
		tap_slot(s)
	var need: String = word.substr(pos, 1)
	for ti in range(tiles.size()):
		var t: Dictionary = tiles[ti]
		if not bool(t["used"]) and String(t["letter"]) == need:
			hints -= 1
			message = "Hint: letter %d is %s" % [pos + 1, need]
			msg_timer = 1.8
			ctx.sfx("power", 1.2)
			tap_tile(ti)
			return true
	return false

func clear_slots() -> void:
	for s in range(slots.size()):
		tap_slot(s)
	ctx.sfx("ui", 0.8)

func shuffle_tiles() -> void:
	var free_letters: Array = []
	for t in tiles:
		var d: Dictionary = t
		if not bool(d["used"]):
			free_letters.append(String(d["letter"]))
	free_letters.shuffle()
	var k: int = 0
	for t in tiles:
		var d: Dictionary = t
		if not bool(d["used"]):
			d["letter"] = String(free_letters[k])
			k += 1
	ctx.sfx("ui", 1.1)

func handle_input(event: InputEvent) -> void:
	if over or not is_press(event):
		return
	var p: Vector2 = press_pos(event)
	for s in range(slots.size()):
		if slot_rect(s).has_point(p):
			tap_slot(s)
			return
	for ti in range(tiles.size()):
		if tile_rect(ti).has_point(p):
			tap_tile(ti)
			return
	if hint_rect().has_point(p):
		use_hint()
	elif shuffle_rect().has_point(p):
		shuffle_tiles()
	elif clear_rect().has_point(p):
		clear_slots()

func slot_rect(s: int) -> Rect2:
	var n: int = maxi(word.length(), 1)
	var size: float = minf(88.0, (W * 0.78) / float(n))
	var total: float = size * float(n) + 10.0 * float(n - 1)
	var x0: float = (W - total) * 0.5
	return Rect2(x0 + float(s) * (size + 10.0), top_pad + 118.0, size, size)

func tile_rect(ti: int) -> Rect2:
	var n: int = maxi(tiles.size(), 1)
	var size: float = minf(92.0, (W * 0.82) / float(n))
	var total: float = size * float(n) + 12.0 * float(n - 1)
	var x0: float = (W - total) * 0.5
	return Rect2(x0 + float(ti) * (size + 12.0), H - 196.0, size, size)

func hint_rect() -> Rect2:
	return Rect2(W * 0.06, H - 78.0, 190.0, 58.0)

func shuffle_rect() -> Rect2:
	return Rect2(W * 0.5 - 105.0, H - 78.0, 210.0, 58.0)

func clear_rect() -> Rect2:
	return Rect2(W * 0.94 - 190.0, H - 78.0, 190.0, 58.0)

func _burst(center: Vector2) -> void:
	var cols: Array = [Color(0.99, 0.72, 0.30), Color(0.40, 0.90, 0.80),
		Color(0.98, 0.50, 0.55), Color(0.55, 0.80, 0.98)]
	for i in range(36):
		var ang: float = rng.randf_range(0.0, TAU)
		var spd: float = rng.randf_range(60.0, 280.0)
		particles.append({"pos": center, "vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": rng.randf_range(0.5, 1.1), "col": cols[rng.randi_range(0, 3)],
			"r": rng.randf_range(4.0, 8.0)})

func _update_particles(delta: float) -> void:
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		var life: float = float(d["life"]) - delta
		if life <= 0.0:
			continue
		var pos: Vector2 = d["pos"]
		var vel: Vector2 = d["vel"]
		vel.y += 300.0 * delta
		d["pos"] = pos + vel * delta
		d["vel"] = vel
		d["life"] = life
		kept.append(d)
	particles = kept

func smoke_exercise() -> Dictionary:
	if stage >= MAX_STAGE and solved_in_stage >= WORDS_PER_STAGE - 1:
		stage = MAX_STAGE - 1
	clear_slots()
	var before: int = ctx.score
	var before_solved: int = total_solved
	for pos in range(word.length()):
		var need: String = word.substr(pos, 1)
		for ti in range(tiles.size()):
			var t: Dictionary = tiles[ti]
			if not bool(t["used"]) and String(t["letter"]) == need:
				tap_tile(ti)
				break
	var ok: bool = total_solved > before_solved and ctx.score > before
	return {"ok": ok, "solved": total_solved, "stage": stage, "score": ctx.score}

func _draw_button(r: Rect2, label: String, col: Color) -> void:
	rr(Rect2(r.position + Vector2(0, 5), r.size), Color(0, 0, 0, 0.35), 16)
	rr(r, col, 16)
	rr(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.45)), Color(1, 1, 1, 0.20), 16)
	txt(label, r.get_center().x, r.get_center().y + 11.0, 30, Color(0.10, 0.14, 0.20))

func _draw() -> void:
	grad_bg(Color(0.10, 0.32, 0.45), Color(0.05, 0.14, 0.26))
	# dotted travel route with pins
	var route: Array = [Vector2(W * 0.08, top_pad + 60.0), Vector2(W * 0.30, top_pad + 34.0),
		Vector2(W * 0.52, top_pad + 62.0), Vector2(W * 0.74, top_pad + 34.0),
		Vector2(W * 0.92, top_pad + 60.0)]
	for i in range(route.size() - 1):
		var a: Vector2 = route[i]
		var b: Vector2 = route[i + 1]
		for k in range(9):
			var p: Vector2 = a.lerp(b, float(k) / 8.0)
			circ(p, 4.0, Color(1, 1, 1, 0.45))
	for i in range(route.size()):
		var p: Vector2 = route[i]
		var done: bool = i < stage - 1 or (i == stage - 1 and solved_in_stage > 0)
		var col: Color = Color(0.45, 0.92, 0.55) if done else Color(0.99, 0.55, 0.40)
		circ(p, 15.0, col)
		circ(p, 6.0, Color.WHITE)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-10, 8), p + Vector2(10, 8),
			p + Vector2(0, 30)]), col)
	# clue panel
	var panel: Rect2 = Rect2(W * 0.20, top_pad + 84.0, W * 0.60, 0.0)
	txt("CLUE:  " + clue, W * 0.5, panel.position.y + 8.0, 36, Color(0.99, 0.88, 0.55))
	if msg_timer > 0.0 and message != "":
		txt(message, W * 0.5, top_pad + 252.0, 30, Color(1, 1, 1, 0.95))
	# answer slots
	var shake_x: float = sin(time * 55.0) * 9.0 * shake
	for s in range(slots.size()):
		var r: Rect2 = slot_rect(s)
		r.position.x += shake_x
		var ti: int = int(slots[s])
		rr(Rect2(r.position + Vector2(0, 6), r.size), Color(0, 0, 0, 0.35), 16)
		if ti == -1:
			rr(r, Color(1, 1, 1, 0.14), 16)
			rr_outline(r, Color(1, 1, 1, 0.55), 16, 3)
			txt("_", r.get_center().x, r.get_center().y + 16.0, 44, Color(1, 1, 1, 0.5))
		else:
			var t: Dictionary = tiles[ti]
			var col: Color = Color(0.45, 0.92, 0.55) if celebrate > 0.0 else Color(0.99, 0.82, 0.35)
			rr(r, col, 16)
			txt(String(t["letter"]), r.get_center().x, r.get_center().y + 20.0, 54,
				Color(0.12, 0.16, 0.22))
	# progress stamps
	txt("Places found: %d / %d" % [total_solved, MAX_STAGE * WORDS_PER_STAGE],
		W * 0.5, H - 228.0, 30, Color(1, 1, 1, 0.85))
	# letter tiles
	for ti in range(tiles.size()):
		var t: Dictionary = tiles[ti]
		var r: Rect2 = tile_rect(ti)
		if bool(t["used"]):
			rr(r, Color(1, 1, 1, 0.08), 16)
			rr_outline(r, Color(1, 1, 1, 0.18), 16, 2)
		else:
			rr(Rect2(r.position + Vector2(0, 6), r.size), Color(0, 0, 0, 0.35), 16)
			rr(r, Color(0.96, 0.94, 0.88), 16)
			rr(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.42)), Color(1, 1, 1, 0.55), 16)
			txt(String(t["letter"]), r.get_center().x, r.get_center().y + 21.0, 56,
				Color(0.10, 0.22, 0.34))
	# timer bar
	var frac: float = clampf(time_left / time_max, 0.0, 1.0)
	rr(Rect2(W * 0.06, top_pad + 8.0, W * 0.88, 14.0), Color(0, 0, 0, 0.45), 7)
	var tcol: Color = Color(0.40, 0.90, 0.80) if frac > 0.25 else Color(0.98, 0.42, 0.35)
	rr(Rect2(W * 0.06, top_pad + 8.0, W * 0.88 * frac, 14.0), tcol, 7)
	# buttons
	_draw_button(hint_rect(), "HINT x%d" % hints,
		Color(0.99, 0.72, 0.30) if hints > 0 else Color(0.55, 0.55, 0.55))
	_draw_button(shuffle_rect(), "SHUFFLE", Color(0.40, 0.90, 0.80))
	_draw_button(clear_rect(), "CLEAR", Color(0.98, 0.60, 0.55))
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		circ(pos, float(d["r"]), Color(col, clampf(float(d["life"]), 0.0, 1.0)))

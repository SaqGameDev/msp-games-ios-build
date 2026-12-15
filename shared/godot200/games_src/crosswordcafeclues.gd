extends "res://scripts/game_base.gd"
## Crossword Cafe Clues — solve interlocking mini-crosswords from the cafe menu.

const MAX_LEVEL: int = 3
const MAX_MISTAKES: int = 6
const KB_ROWS: Array = ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"]

var level: int = 1
var entries: Array = []
var cells: Dictionary = {}
var filled: Dictionary = {}
var locked: Dictionary = {}
var cols: int = 7
var rows: int = 6
var sel_r: int = 0
var sel_c: int = 0
var sel_entry: int = 0
var mistakes: int = 0
var hints: int = 5
var time_left: float = 360.0
var time_max: float = 360.0
var message: String = ""
var msg_timer: float = 0.0
var shake: float = 0.0
var particles: Array = []
var over: bool = false
var hud_sec: int = -1

func meta() -> Dictionary:
	return {"title": "Crossword Cafe Clues", "tagline": "Coffee, cake and clever clues.",
		"howto": ["Tap a square, then tap letters to fill the word.",
			"Tap the same square again to switch across / down.",
			"Wrong full words count as mistakes — 6 ends the shift.",
			"Solve all 3 cafe crosswords before time runs out!"],
		"bg": Color(0.24, 0.14, 0.10), "accent": Color(0.99, 0.72, 0.35),
		"accent2": Color(0.55, 0.88, 0.65)}

func _level_data(lv: int) -> Array:
	if lv == 1:
		return [
			{"w": "COFFEE", "r": 0, "c": 1, "d": 0, "clue": "Morning brew"},
			{"w": "SCONE", "r": 2, "c": 0, "d": 0, "clue": "Jam's best friend"},
			{"w": "LATTE", "r": 4, "c": 2, "d": 0, "clue": "Milky espresso"},
			{"w": "COCOA", "r": 0, "c": 1, "d": 1, "clue": "Chocolate drink"},
			{"w": "SOUP", "r": 2, "c": 0, "d": 1, "clue": "Served with a roll"},
			{"w": "EGGS", "r": 0, "c": 6, "d": 1, "clue": "Scrambled or fried"}]
	if lv == 2:
		return [
			{"w": "WAFFLE", "r": 0, "c": 2, "d": 0, "clue": "Grid-pattern breakfast"},
			{"w": "POPPY", "r": 2, "c": 1, "d": 0, "clue": "Seed on a bagel"},
			{"w": "CAKE", "r": 4, "c": 0, "d": 0, "clue": "Birthday treat"},
			{"w": "APPLE", "r": 0, "c": 3, "d": 1, "clue": "Pie fruit"},
			{"w": "ECLAIR", "r": 0, "c": 7, "d": 1, "clue": "Cream-filled pastry"},
			{"w": "SUGAR", "r": 5, "c": 3, "d": 0, "clue": "Sweetens your tea"}]
	return [
		{"w": "CROISSANT", "r": 0, "c": 1, "d": 0, "clue": "Flaky French pastry"},
		{"w": "PASTA", "r": 2, "c": 0, "d": 0, "clue": "Noodles, Italian style"},
		{"w": "MATCHA", "r": 4, "c": 0, "d": 0, "clue": "Green tea powder"},
		{"w": "AVOCADO", "r": 6, "c": 0, "d": 0, "clue": "On toast, smashed"},
		{"w": "RISOTTO", "r": 0, "c": 2, "d": 1, "clue": "Creamy rice dish"},
		{"w": "TIRAMISU", "r": 0, "c": 9, "d": 1, "clue": "Coffee-soaked dessert"},
		{"w": "NUTELLA", "r": 0, "c": 8, "d": 1, "clue": "Hazelnut spread"}]

func start_game() -> void:
	level = 1; mistakes = 0
	hints = 5; time_max = 360.0
	time_left = time_max; over = false
	particles.clear(); _load_level()
	message = "Puzzle 1 — today's menu!"; msg_timer = 2.4
	_update_hud(true)

func _key(r: int, c: int) -> String:
	return str(r) + "," + str(c)

func _load_level() -> void:
	entries.clear(); cells.clear()
	filled.clear(); locked.clear()
	cols = 0; rows = 0
	var data: Array = _level_data(level); var num: int = 0
	var start_nums: Dictionary = {}
	for raw in data:
		var src: Dictionary = raw; var w: String = String(src["w"])
		var r0: int = int(src["r"]); var c0: int = int(src["c"])
		var dirn: int = int(src["d"]); var sk: String = _key(r0, c0)
		if not start_nums.has(sk):
			num += 1; start_nums[sk] = num
		entries.append({"w": w, "r": r0, "c": c0, "d": dirn, "clue": String(src["clue"]), "num": int(start_nums[sk]), "solved": false, "wrong": false})
		for i in range(w.length()):
			var r: int = r0 + (i if dirn == 1 else 0); var c: int = c0 + (i if dirn == 0 else 0)
			cells[_key(r, c)] = w.substr(i, 1); rows = maxi(rows, r + 1)
			cols = maxi(cols, c + 1)
	var first: Dictionary = entries[0]; sel_entry = 0
	sel_r = int(first["r"]); sel_c = int(first["c"])
	_update_hud(true)

func _update_hud(force: bool = false) -> void:
	var sec: int = int(ceil(time_left))
	if force or sec != hud_sec:
		hud_sec = sec; ctx.set_hud("PUZZLE %d/%d   %ds" % [level, MAX_LEVEL, sec])

func process_game(delta: float) -> void:
	super.process_game(delta)
	if over:
		return
	msg_timer = maxf(0.0, msg_timer - delta); shake = maxf(0.0, shake - delta * 3.0)
	_update_particles(delta); time_left -= delta
	_update_hud()
	if time_left <= 0.0:
		time_left = 0.0; over = true
		ctx.sfx("lose", 0.9); ctx.end_game(false, "THE CAFE CLOSES!")
	queue_redraw()

func _entry_cells(e: Dictionary) -> Array:
	var out: Array = []; var w: String = String(e["w"])
	var r0: int = int(e["r"]); var c0: int = int(e["c"])
	var dirn: int = int(e["d"])
	for i in range(w.length()):
		out.append(Vector2i(r0 + (i if dirn == 1 else 0), c0 + (i if dirn == 0 else 0)))
	return out

func _entries_at(r: int, c: int) -> Array:
	var out: Array = []
	for i in range(entries.size()):
		var e: Dictionary = entries[i]
		for cell in _entry_cells(e):
			var v: Vector2i = cell
			if v.x == r and v.y == c:
				out.append(i)
				break
	return out

func select_cell(r: int, c: int) -> bool:
	if not cells.has(_key(r, c)):
		return false
	var here: Array = _entries_at(r, c)
	if here.is_empty():
		return false
	if r == sel_r and c == sel_c and here.size() > 1 and here.has(sel_entry):
		for idx in here:
			if int(idx) != sel_entry:
				sel_entry = int(idx)
				break
	elif not here.has(sel_entry) or r != sel_r or c != sel_c:
		# Prefer an unsolved entry, across first (data lists across first).
		sel_entry = int(here[0])
		for idx in here:
			var e: Dictionary = entries[int(idx)]
			if not bool(e["solved"]):
				sel_entry = int(idx)
				break
	sel_r = r; sel_c = c
	ctx.sfx("ui", 1.05)
	return true

func fill_letter(ch: String) -> bool:
	if over:
		return false
	var k: String = _key(sel_r, sel_c)
	if not cells.has(k) or locked.has(k):
		_advance()
		return false
	filled[k] = ch; ctx.sfx("tap", 1.1)
	_after_edit(sel_r, sel_c); _advance()
	return true

func erase_letter() -> void:
	if over:
		return
	var k: String = _key(sel_r, sel_c)
	if filled.has(k) and not locked.has(k):
		filled.erase(k); ctx.sfx("ui", 0.8)
		_after_edit(sel_r, sel_c)
	else:
		_retreat(); var k2: String = _key(sel_r, sel_c)
		if filled.has(k2) and not locked.has(k2):
			filled.erase(k2); _after_edit(sel_r, sel_c)

func _advance() -> void:
	var e: Dictionary = entries[sel_entry]; var list: Array = _entry_cells(e)
	var pos: int = -1
	for i in range(list.size()):
		var v: Vector2i = list[i]
		if v.x == sel_r and v.y == sel_c:
			pos = i
			break
	for i in range(pos + 1, list.size()):
		var v: Vector2i = list[i]
		if not locked.has(_key(v.x, v.y)):
			sel_r = v.x; sel_c = v.y
			return

func _retreat() -> void:
	var e: Dictionary = entries[sel_entry]; var list: Array = _entry_cells(e)
	for i in range(list.size()):
		var v: Vector2i = list[i]
		if v.x == sel_r and v.y == sel_c and i > 0:
			var prev: Vector2i = list[i - 1]; sel_r = prev.x
			sel_c = prev.y
			return

func _after_edit(r: int, c: int) -> void:
	for idx in _entries_at(r, c):
		var e: Dictionary = entries[int(idx)]
		if bool(e["solved"]):
			continue
		var w: String = String(e["w"]); var guess: String = ""
		var full: bool = true
		for cell in _entry_cells(e):
			var v: Vector2i = cell; var k: String = _key(v.x, v.y)
			if filled.has(k):
				guess += String(filled[k])
			else:
				full = false
		if not full:
			e["wrong"] = false
		elif guess == w:
			_entry_solved(e)
			if over:
				return
		elif not bool(e["wrong"]):
			e["wrong"] = true; mistakes += 1
			shake = 1.0; message = "That word isn't on the menu! (%d/%d)" % [mistakes, MAX_MISTAKES]
			msg_timer = 2.0; ctx.sfx("bad", 0.85)
			if mistakes >= MAX_MISTAKES:
				over = true; ctx.sfx("lose", 0.9)
				ctx.end_game(false, "TOO MANY MIX-UPS!")
				return

func _entry_solved(e: Dictionary) -> void:
	e["solved"] = true; e["wrong"] = false
	var w: String = String(e["w"])
	for cell in _entry_cells(e):
		var v: Vector2i = cell; locked[_key(v.x, v.y)] = true
	ctx.add_score(w.length() * 25 + level * 20); message = "%s — correct!" % w
	msg_timer = 1.8; ctx.sfx("coin", 1.1)
	_burst(cell_center(sel_r, sel_c))
	for other in entries:
		var o: Dictionary = other
		if not bool(o["solved"]):
			return
	# Whole puzzle solved.
	ctx.add_score(150 * level)
	if level >= MAX_LEVEL:
		ctx.add_score(int(time_left) * 2); over = true
		ctx.sfx("win", 1.0); ctx.end_game(true, "CROSSWORD CHEF!")
		return
	level += 1; time_left = minf(time_max, time_left + 60.0)
	_load_level(); message = "Puzzle complete! Puzzle %d, +60s" % level
	msg_timer = 2.4; ctx.sfx("power", 1.1)

func use_hint() -> bool:
	if over or hints <= 0:
		if hints <= 0:
			message = "No hints left!"; msg_timer = 1.4
			ctx.sfx("bad", 0.9)
		return false
	var k: String = _key(sel_r, sel_c)
	if locked.has(k) or (filled.has(k) and String(filled[k]) == String(cells[k])):
		_advance(); k = _key(sel_r, sel_c)
		if locked.has(k):
			return false
	hints -= 1; filled[k] = String(cells[k])
	ctx.sfx("power", 1.2); message = "Hint served! %d left." % hints
	msg_timer = 1.6; _after_edit(sel_r, sel_c)
	_advance()
	return true

func cell_size() -> float:
	var avail_w: float = W * 0.52; var avail_h: float = H - top_pad - 238.0
	return minf(avail_w / float(maxi(cols, 1)), avail_h / float(maxi(rows, 1)))

func board_origin() -> Vector2:
	var cs: float = cell_size(); var bw: float = cs * float(cols)
	return Vector2((W * 0.56 - bw) * 0.5 + 12.0, top_pad + 44.0)

func cell_rect(r: int, c: int) -> Rect2:
	var cs: float = cell_size(); var o: Vector2 = board_origin()
	var shake_x: float = sin(time * 55.0) * 6.0 * shake
	return Rect2(o.x + float(c) * cs + shake_x, o.y + float(r) * cs, cs - 3.0, cs - 3.0)

func cell_center(r: int, c: int) -> Vector2:
	return cell_rect(r, c).get_center()

func key_rect(row: int, idx: int) -> Rect2:
	var letters: String = String(KB_ROWS[row]); var n: int = letters.length()
	var kw: float = minf(104.0, (W * 0.86) / 10.0); var total: float = kw * float(n) + 8.0 * float(n - 1)
	var x0: float = (W - total) * 0.5
	if row == 2:
		x0 -= kw * 1.1
	return Rect2(x0 + float(idx) * (kw + 8.0), H - 172.0 + float(row) * 56.0, kw, 50.0)

func del_rect() -> Rect2:
	var r: Rect2 = key_rect(2, 6)
	return Rect2(r.position.x + r.size.x + 10.0, r.position.y, 118.0, 50.0)

func hint_rect() -> Rect2:
	return Rect2(W - 196.0, top_pad + 44.0, 168.0, 54.0)

func handle_input(event: InputEvent) -> void:
	if over or not is_press(event):
		return
	var p: Vector2 = press_pos(event)
	if hint_rect().has_point(p):
		use_hint()
		return
	if del_rect().has_point(p):
		erase_letter()
		return
	for row in range(KB_ROWS.size()):
		var letters: String = String(KB_ROWS[row])
		for idx in range(letters.length()):
			if key_rect(row, idx).has_point(p):
				fill_letter(letters.substr(idx, 1))
				return
	for r in range(rows):
		for c in range(cols):
			if cells.has(_key(r, c)) and cell_rect(r, c).has_point(p):
				select_cell(r, c)
				return

func _burst(center: Vector2) -> void:
	var cols2: Array = [Color(0.99, 0.72, 0.35), Color(0.55, 0.88, 0.65), Color(0.98, 0.55, 0.60), Color(0.98, 0.92, 0.75)]
	for i in range(30):
		var ang: float = rng.randf_range(0.0, TAU); var spd: float = rng.randf_range(50.0, 240.0)
		particles.append({"pos": center, "vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": rng.randf_range(0.5, 1.0), "col": cols2[rng.randi_range(0, 3)],
			"r": rng.randf_range(3.5, 7.5)})

func _update_particles(delta: float) -> void:
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p; var life: float = float(d["life"]) - delta
		if life <= 0.0:
			continue
		var pos: Vector2 = d["pos"]; var vel: Vector2 = d["vel"]
		vel.y += 280.0 * delta; d["pos"] = pos + vel * delta
		d["vel"] = vel; d["life"] = life
		kept.append(d)
	particles = kept

func smoke_exercise() -> Dictionary:
	var solved_before: int = 0
	for other in entries:
		var o: Dictionary = other
		if bool(o["solved"]):
			solved_before += 1
	var first_entry: Dictionary = entries[0]
	if solved_before >= entries.size() - 1:
		level = 1; _load_level()
	elif bool(first_entry["solved"]):
		_load_level()
	var before: int = ctx.score; var e: Dictionary = entries[0]
	var w: String = String(e["w"]); sel_entry = 0
	for cell in _entry_cells(e):
		var v: Vector2i = cell; sel_r = v.x
		sel_c = v.y; var k: String = _key(v.x, v.y)
		if not locked.has(k):
			filled[k] = String(cells[k]); _after_edit(v.x, v.y)
			if over:
				break
	var solved: bool = bool(e["solved"])
	return {"ok": solved and ctx.score > before, "word": w, "level": level, "score": ctx.score}

func _draw() -> void:
	grad_bg(Color(0.36, 0.22, 0.15), Color(0.18, 0.10, 0.08))
	# cafe awning stripes
	for i in range(16):
		var col: Color = Color(0.80, 0.30, 0.28) if i % 2 == 0 else Color(0.97, 0.92, 0.82)
		rr(Rect2(float(i) * W / 16.0, top_pad, W / 16.0 + 2.0, 26.0), col, 6)
	# timer + status
	var frac: float = clampf(time_left / time_max, 0.0, 1.0); rr(Rect2(28.0, top_pad + 32.0, W * 0.50, 12.0), Color(0, 0, 0, 0.45), 6)
	var tcol: Color = Color(0.55, 0.88, 0.65) if frac > 0.25 else Color(0.98, 0.42, 0.35)
	rr(Rect2(28.0, top_pad + 32.0, W * 0.50 * frac, 12.0), tcol, 6); var solved_count: int = 0
	for e in entries:
		var d: Dictionary = e
		if bool(d["solved"]):
			solved_count += 1
	txt_left("Words %d/%d   Mistakes %d/%d" % [solved_count, entries.size(), mistakes, MAX_MISTAKES], 28.0, H - 186.0, 27, Color(1, 1, 1, 0.88))
	# board panel
	var o: Vector2 = board_origin(); var cs: float = cell_size()
	var board: Rect2 = Rect2(o - Vector2(12, 12), Vector2(cs * float(cols) + 21.0, cs * float(rows) + 21.0))
	rr(Rect2(board.position + Vector2(0, 8), board.size), Color(0, 0, 0, 0.40), 20); rr(board, Color(0.30, 0.19, 0.13), 20)
	rr_outline(board, Color(0.99, 0.72, 0.35, 0.5), 20, 3)
	# highlighted entry cells
	var hl: Dictionary = {}; var sel_e: Dictionary = entries[sel_entry]
	for cell in _entry_cells(sel_e):
		var v: Vector2i = cell; hl[_key(v.x, v.y)] = true
	# cells
	var nums: Dictionary = {}
	for e in entries:
		var d: Dictionary = e; nums[_key(int(d["r"]), int(d["c"]))] = int(d["num"])
	for r in range(rows):
		for c in range(cols):
			var k: String = _key(r, c)
			if not cells.has(k):
				continue
			var rect: Rect2 = cell_rect(r, c); var bg: Color = Color(0.98, 0.96, 0.90)
			if locked.has(k):
				bg = Color(0.72, 0.94, 0.72)
			elif hl.has(k):
				bg = Color(0.99, 0.90, 0.62)
			if r == sel_r and c == sel_c:
				bg = Color(0.99, 0.78, 0.35)
			rr(rect, bg, 8)
			if nums.has(k):
				txt_left(str(int(nums[k])), rect.position.x + 5.0, rect.position.y + 20.0, 19, Color(0.45, 0.32, 0.20))
			if filled.has(k):
				txt(String(filled[k]), rect.get_center().x, rect.get_center().y + cs * 0.20, int(cs * 0.58), Color(0.16, 0.11, 0.08))
	# clue panel
	var px: float = W * 0.585; var pw: float = W - px - 24.0
	var panel: Rect2 = Rect2(px, top_pad + 108.0, pw, H - top_pad - 300.0)
	rr(Rect2(panel.position + Vector2(0, 7), panel.size), Color(0, 0, 0, 0.35), 18); rr(panel, Color(0.97, 0.93, 0.84), 18)
	txt_left("TODAY'S CLUES", px + 20.0, panel.position.y + 36.0, 29, Color(0.45, 0.26, 0.14)); var cy: float = panel.position.y + 68.0
	for i in range(entries.size()):
		var e: Dictionary = entries[i]; var dir_word: String = "Across" if int(e["d"]) == 0 else "Down"
		var label: String = "%d %s: %s" % [int(e["num"]), dir_word, String(e["clue"])]
		if i == sel_entry:
			rr(Rect2(px + 10.0, cy - 27.0, pw - 20.0, 38.0), Color(0.99, 0.85, 0.50), 10)
		var col: Color = Color(0.35, 0.65, 0.38) if bool(e["solved"]) else Color(0.25, 0.17, 0.12)
		if bool(e["solved"]):
			label = "%d %s: %s (done)" % [int(e["num"]), dir_word, String(e["w"])]
		txt_left(label, px + 20.0, cy, 25, col); cy += 36.0
	if msg_timer > 0.0 and message != "":
		txt(message, px + pw * 0.5, panel.position.y + panel.size.y - 16.0, 27, Color(0.99, 0.88, 0.60), pw + 40.0)
	# hint button
	var hr: Rect2 = hint_rect(); rr(Rect2(hr.position + Vector2(0, 5), hr.size), Color(0, 0, 0, 0.35), 15)
	rr(hr, Color(0.99, 0.72, 0.35) if hints > 0 else Color(0.55, 0.55, 0.55), 15)
	txt("HINT x%d" % hints, hr.get_center().x, hr.get_center().y + 11.0, 30, Color(0.20, 0.12, 0.06))
	# keyboard
	for row in range(KB_ROWS.size()):
		var letters: String = String(KB_ROWS[row])
		for idx in range(letters.length()):
			var r: Rect2 = key_rect(row, idx); rr(Rect2(r.position + Vector2(0, 4), r.size), Color(0, 0, 0, 0.35), 12)
			rr(r, Color(0.97, 0.94, 0.88), 12); txt(letters.substr(idx, 1), r.get_center().x, r.get_center().y + 12.0, 34, Color(0.20, 0.13, 0.09))
	var dr: Rect2 = del_rect(); rr(Rect2(dr.position + Vector2(0, 4), dr.size), Color(0, 0, 0, 0.35), 12)
	rr(dr, Color(0.90, 0.45, 0.42), 12); txt("DEL", dr.get_center().x, dr.get_center().y + 12.0, 32, Color.WHITE)
	for p in particles:
		var d: Dictionary = p; var pos: Vector2 = d["pos"]
		var col: Color = d["col"]; circ(pos, float(d["r"]), Color(col, clampf(float(d["life"]), 0.0, 1.0)))

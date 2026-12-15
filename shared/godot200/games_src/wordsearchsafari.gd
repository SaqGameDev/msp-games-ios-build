extends "res://scripts/game_base.gd"
## Word Search Safari — hunt hidden animal names in the letter savanna.

const MAX_LEVEL: int = 3
const LEVEL_WORDS: Array = [
	["LION", "ZEBRA", "GIRAFFE", "HIPPO", "RHINO"],
	["ELEPHANT", "GORILLA", "CHEETAH", "BUFFALO", "MONKEY", "PANDA"],
	["CROCODILE", "FLAMINGO", "LEOPARD", "OSTRICH", "BABOON", "JAGUAR", "HYENA"]]
const LEVEL_SIZE: Array = [[9, 8], [10, 9], [11, 9]]
const LEVEL_TIME: Array = [150.0, 170.0, 190.0]

var level: int = 1
var cols: int = 9
var rows: int = 8
var grid: Array = []
var placements: Array = []
var found_cells: Dictionary = {}
var sel_start: Vector2i = Vector2i(-1, -1)
var sel_end: Vector2i = Vector2i(-1, -1)
var press_cell: Vector2i = Vector2i(-1, -1)
var press_point: Vector2 = Vector2.ZERO
var dragging: bool = false
var time_left: float = 150.0
var time_max: float = 150.0
var message: String = ""
var msg_timer: float = 0.0
var shake: float = 0.0
var particles: Array = []
var over: bool = false
var hud_sec: int = -1

func meta() -> Dictionary:
	return {"title": "Word Search Safari", "tagline": "Spot the animals hiding in the letters.",
		"howto": ["Tap the first and last letter of an animal's name.",
			"Or drag across the whole word to select it.",
			"Words hide across, down, backwards and diagonally.",
			"Find every animal in 3 safaris before time runs out!"],
		"bg": Color(0.55, 0.38, 0.16), "accent": Color(0.99, 0.75, 0.30),
		"accent2": Color(0.45, 0.80, 0.45)}

func start_game() -> void:
	level = 1
	over = false
	particles.clear()
	_load_level()
	message = "Safari 1 — find 5 animals!"
	msg_timer = 2.4

func _dirs_for_level() -> Array:
	if level == 1:
		return [Vector2i(0, 1), Vector2i(1, 0)]
	if level == 2:
		return [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]
	return [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

func _load_level() -> void:
	var size: Array = LEVEL_SIZE[level - 1]
	cols = int(size[0])
	rows = int(size[1])
	time_max = float(LEVEL_TIME[level - 1])
	time_left = time_max
	sel_start = Vector2i(-1, -1)
	sel_end = Vector2i(-1, -1)
	found_cells.clear()
	placements.clear()
	grid.clear()
	for r in range(rows):
		var row: Array = []
		for c in range(cols):
			row.append("")
		grid.append(row)
	var words: Array = LEVEL_WORDS[level - 1]
	var dirs: Array = _dirs_for_level()
	for raw in words:
		var w: String = String(raw)
		_place_word(w, dirs)
	var alphabet: String = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
	for r in range(rows):
		var row: Array = grid[r]
		for c in range(cols):
			if String(row[c]) == "":
				row[c] = alphabet.substr(rng.randi_range(0, 25), 1)
	_update_hud(true)

func _place_word(w: String, dirs: Array) -> void:
	for attempt in range(2000):
		var d: Vector2i = dirs[rng.randi_range(0, dirs.size() - 1)]
		var r0: int = rng.randi_range(0, rows - 1)
		var c0: int = rng.randi_range(0, cols - 1)
		var r1: int = r0 + d.x * (w.length() - 1)
		var c1: int = c0 + d.y * (w.length() - 1)
		if r1 < 0 or r1 >= rows or c1 < 0 or c1 >= cols:
			continue
		var fits: bool = true
		for i in range(w.length()):
			var row: Array = grid[r0 + d.x * i]
			var cur: String = String(row[c0 + d.y * i])
			if cur != "" and cur != w.substr(i, 1):
				fits = false
				break
		if not fits:
			continue
		for i in range(w.length()):
			var row: Array = grid[r0 + d.x * i]
			row[c0 + d.y * i] = w.substr(i, 1)
		placements.append({"word": w, "r": r0, "c": c0, "dr": d.x, "dc": d.y, "found": false})
		return
	# Deterministic fallback: first row, left to right (should never trigger).
	for i in range(mini(w.length(), cols)):
		var row: Array = grid[0]
		row[i] = w.substr(i, 1)
	placements.append({"word": w, "r": 0, "c": 0, "dr": 0, "dc": 1, "found": false})

func _update_hud(force: bool = false) -> void:
	var sec: int = int(ceil(time_left))
	if force or sec != hud_sec:
		hud_sec = sec
		ctx.set_hud("SAFARI %d/%d   %ds" % [level, MAX_LEVEL, sec])

func process_game(delta: float) -> void:
	super.process_game(delta)
	if over:
		return
	msg_timer = maxf(0.0, msg_timer - delta)
	shake = maxf(0.0, shake - delta * 3.0)
	_update_particles(delta)
	time_left -= delta
	_update_hud()
	if time_left <= 0.0:
		time_left = 0.0
		over = true
		ctx.sfx("lose", 0.9)
		ctx.end_game(false, "THE SUN SETS ON SAFARI!")
	queue_redraw()

func found_count() -> int:
	var n: int = 0
	for p in placements:
		var d: Dictionary = p
		if bool(d["found"]):
			n += 1
	return n

func _line_cells(a: Vector2i, b: Vector2i) -> Array:
	var out: Array = []
	var dr: int = b.x - a.x
	var dc: int = b.y - a.y
	if dr == 0 and dc == 0:
		return out
	if dr != 0 and dc != 0 and absi(dr) != absi(dc):
		return out
	var steps: int = maxi(absi(dr), absi(dc))
	var sr: int = _signi(dr)
	var sc: int = _signi(dc)
	for i in range(steps + 1):
		out.append(Vector2i(a.x + sr * i, a.y + sc * i))
	return out

func _signi(v: int) -> int:
	if v > 0:
		return 1
	if v < 0:
		return -1
	return 0

func try_select(a: Vector2i, b: Vector2i) -> bool:
	if over:
		return false
	var line: Array = _line_cells(a, b)
	if line.size() < 3:
		return false
	var s: String = ""
	for cell in line:
		var v: Vector2i = cell
		var row: Array = grid[v.x]
		s += String(row[v.y])
	var rev: String = ""
	for i in range(s.length() - 1, -1, -1):
		rev += s.substr(i, 1)
	for p in placements:
		var d: Dictionary = p
		var w: String = String(d["word"])
		if not bool(d["found"]) and (s == w or rev == w):
			d["found"] = true
			for cell in line:
				var v: Vector2i = cell
				found_cells[str(v.x) + "," + str(v.y)] = true
			var gained: int = w.length() * 30 + level * 25
			ctx.add_score(gained)
			message = "%s spotted! +%d" % [w, gained]
			msg_timer = 2.0
			ctx.sfx("coin", 1.1)
			_burst(cell_center(b.x, b.y))
			sel_start = Vector2i(-1, -1)
			sel_end = Vector2i(-1, -1)
			if found_count() >= placements.size():
				_level_complete()
			return true
	shake = 1.0
	time_left = maxf(1.0, time_left - 5.0)
	message = "No animal there — minus 5 seconds!"
	msg_timer = 1.8
	ctx.sfx("bad", 0.85)
	sel_start = Vector2i(-1, -1)
	sel_end = Vector2i(-1, -1)
	_update_hud(true)
	return false

func _level_complete() -> void:
	ctx.add_score(int(time_left) + 100 * level)
	if level >= MAX_LEVEL:
		over = true
		ctx.sfx("win", 1.0)
		ctx.end_game(true, "SAFARI LEGEND!")
		return
	level += 1
	_load_level()
	message = "Safari complete! Safari %d begins." % level
	msg_timer = 2.4
	ctx.sfx("power", 1.1)

func cell_size() -> float:
	return minf((W * 0.60) / float(cols), (H - top_pad - 64.0) / float(rows))

func board_origin() -> Vector2:
	var cs: float = cell_size()
	return Vector2(36.0, top_pad + 40.0 + maxf(0.0, (H - top_pad - 64.0 - cs * float(rows)) * 0.5))

func cell_rect(r: int, c: int) -> Rect2:
	var cs: float = cell_size()
	var o: Vector2 = board_origin()
	var shake_x: float = sin(time * 55.0) * 5.0 * shake
	return Rect2(o.x + float(c) * cs + shake_x, o.y + float(r) * cs, cs - 3.0, cs - 3.0)

func cell_center(r: int, c: int) -> Vector2:
	return cell_rect(r, c).get_center()

func cell_at(p: Vector2) -> Vector2i:
	for r in range(rows):
		for c in range(cols):
			if cell_rect(r, c).has_point(p):
				return Vector2i(r, c)
	return Vector2i(-1, -1)

func handle_input(event: InputEvent) -> void:
	if over:
		return
	if is_press(event):
		var p: Vector2 = press_pos(event)
		var cell: Vector2i = cell_at(p)
		if cell.x == -1:
			return
		press_cell = cell
		press_point = p
		dragging = false
		if sel_start.x != -1 and cell != sel_start:
			try_select(sel_start, cell)
			press_cell = Vector2i(-1, -1)
		else:
			sel_start = cell
			sel_end = cell
			ctx.sfx("ui", 1.1)
	elif event is InputEventScreenDrag:
		var p: Vector2 = press_pos(event)
		if press_cell.x != -1 and p.distance_to(press_point) > cell_size() * 0.7:
			dragging = true
			var cell: Vector2i = cell_at(p)
			if cell.x != -1:
				sel_end = cell
	elif is_release(event):
		if dragging and press_cell.x != -1 and sel_end != press_cell:
			try_select(press_cell, sel_end)
		dragging = false
		press_cell = Vector2i(-1, -1)

func _burst(center: Vector2) -> void:
	var cols2: Array = [Color(0.99, 0.75, 0.30), Color(0.45, 0.80, 0.45),
		Color(0.98, 0.55, 0.40), Color(0.98, 0.92, 0.75)]
	for i in range(32):
		var ang: float = rng.randf_range(0.0, TAU)
		var spd: float = rng.randf_range(50.0, 260.0)
		particles.append({"pos": center, "vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": rng.randf_range(0.5, 1.0), "col": cols2[rng.randi_range(0, 3)],
			"r": rng.randf_range(3.5, 7.5)})

func _update_particles(delta: float) -> void:
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		var life: float = float(d["life"]) - delta
		if life <= 0.0:
			continue
		var pos: Vector2 = d["pos"]
		var vel: Vector2 = d["vel"]
		vel.y += 280.0 * delta
		d["pos"] = pos + vel * delta
		d["vel"] = vel
		d["life"] = life
		kept.append(d)
	particles = kept

func smoke_exercise() -> Dictionary:
	if found_count() >= placements.size() - 1:
		level = 1
		_load_level()
	var before: int = ctx.score
	var before_found: int = found_count()
	for p in placements:
		var d: Dictionary = p
		if bool(d["found"]):
			continue
		var w: String = String(d["word"])
		var a: Vector2i = Vector2i(int(d["r"]), int(d["c"]))
		var b: Vector2i = Vector2i(a.x + int(d["dr"]) * (w.length() - 1),
			a.y + int(d["dc"]) * (w.length() - 1))
		var ok: bool = try_select(a, b)
		return {"ok": ok and found_count() > before_found and ctx.score > before,
			"word": w, "found": found_count(), "level": level, "score": ctx.score}
	return {"ok": false, "found": found_count(), "score": ctx.score}

func _draw() -> void:
	grad_bg(Color(0.98, 0.72, 0.38), Color(0.72, 0.42, 0.20))
	circ(Vector2(W * 0.90, top_pad + 52.0), 44.0, Color(0.99, 0.85, 0.40, 0.9))
	circ(Vector2(W * 0.90, top_pad + 52.0), 60.0, Color(0.99, 0.85, 0.40, 0.25))
	# distant hills + acacia silhouettes
	draw_colored_polygon(PackedVector2Array([Vector2(0, H), Vector2(0, H - 70.0),
		Vector2(W * 0.35, H - 120.0), Vector2(W * 0.70, H - 60.0), Vector2(W, H - 110.0),
		Vector2(W, H)]), Color(0.45, 0.30, 0.16, 0.55))
	for tx in [W * 0.66, W * 0.96]:
		var x: float = float(tx)
		draw_line(Vector2(x, H - 40.0), Vector2(x, H - 130.0), Color(0.30, 0.20, 0.12), 9.0, true)
		circ(Vector2(x, H - 142.0), 46.0, Color(0.32, 0.48, 0.24, 0.9))
		circ(Vector2(x - 38.0, H - 128.0), 32.0, Color(0.32, 0.48, 0.24, 0.9))
		circ(Vector2(x + 38.0, H - 128.0), 32.0, Color(0.32, 0.48, 0.24, 0.9))
	# timer bar
	var frac: float = clampf(time_left / time_max, 0.0, 1.0)
	rr(Rect2(36.0, top_pad + 14.0, W * 0.60, 14.0), Color(0, 0, 0, 0.40), 7)
	var tcol: Color = Color(0.45, 0.85, 0.45) if frac > 0.25 else Color(0.95, 0.35, 0.30)
	rr(Rect2(36.0, top_pad + 14.0, W * 0.60 * frac, 14.0), tcol, 7)
	# board
	var o: Vector2 = board_origin()
	var cs: float = cell_size()
	var board: Rect2 = Rect2(o - Vector2(12, 12), Vector2(cs * float(cols) + 21.0, cs * float(rows) + 21.0))
	rr(Rect2(board.position + Vector2(0, 8), board.size), Color(0, 0, 0, 0.35), 20)
	rr(board, Color(0.98, 0.93, 0.80), 20)
	rr_outline(board, Color(0.55, 0.36, 0.18), 20, 3)
	var sel_line: Dictionary = {}
	if sel_start.x != -1 and sel_end.x != -1:
		for cell in _line_cells(sel_start, sel_end):
			var v: Vector2i = cell
			sel_line[str(v.x) + "," + str(v.y)] = true
		if sel_line.is_empty():
			sel_line[str(sel_start.x) + "," + str(sel_start.y)] = true
	for r in range(rows):
		var row: Array = grid[r]
		for c in range(cols):
			var rect: Rect2 = cell_rect(r, c)
			var k: String = str(r) + "," + str(c)
			if found_cells.has(k):
				rr(rect, Color(0.62, 0.90, 0.58), 9)
			elif sel_line.has(k):
				rr(rect, Color(0.99, 0.82, 0.40), 9)
			else:
				rr(rect, Color(1, 1, 1, 0.45), 9)
			if sel_start.x == r and sel_start.y == c:
				rr_outline(rect, Color(0.90, 0.45, 0.20), 9, 4)
			txt(String(row[c]), rect.get_center().x, rect.get_center().y + cs * 0.19,
				int(cs * 0.54), Color(0.25, 0.16, 0.09))
	# word list panel
	var px: float = W * 0.655
	var pw: float = W - px - 28.0
	var panel: Rect2 = Rect2(px, top_pad + 118.0, pw, 64.0 + float(placements.size()) * 46.0)
	rr(Rect2(panel.position + Vector2(0, 7), panel.size), Color(0, 0, 0, 0.30), 18)
	rr(panel, Color(0.30, 0.20, 0.12, 0.92), 18)
	txt_left("ANIMALS %d/%d" % [found_count(), placements.size()], px + 22.0,
		panel.position.y + 40.0, 30, Color(0.99, 0.85, 0.50))
	var wy: float = panel.position.y + 86.0
	for p in placements:
		var d: Dictionary = p
		var is_found: bool = bool(d["found"])
		var col: Color = Color(0.55, 0.95, 0.60) if is_found else Color(0.98, 0.94, 0.85)
		txt_left(String(d["word"]), px + 34.0, wy, 32, col)
		circ(Vector2(px + 20.0, wy - 10.0), 6.0, col)
		if is_found:
			draw_line(Vector2(px + 32.0, wy - 10.0), Vector2(px + pw - 24.0, wy - 10.0),
				Color(0.55, 0.95, 0.60, 0.8), 4.0, true)
		wy += 46.0
	if msg_timer > 0.0 and message != "":
		txt(message, px + pw * 0.5, panel.position.y + panel.size.y + 40.0, 28,
			Color(1, 1, 1, 0.95), pw + 30.0)
	txt("Tap first + last letter, or drag", px + pw * 0.5, H - 24.0, 25,
		Color(1, 1, 1, 0.85), pw + 30.0)
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		circ(pos, float(d["r"]), Color(col, clampf(float(d["life"]), 0.0, 1.0)))

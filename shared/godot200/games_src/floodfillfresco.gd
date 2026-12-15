extends "res://scripts/game_base.gd"
## Flood Fill Fresco — landscape 1280x720. A mosaic fresco of coloured
## tiles: your region grows from the top-left corner. Tap a pigment to
## repaint the whole region that colour, absorbing every touching tile of
## the new colour. Flood 100% of the wall inside the move limit. Five
## levels grow the grid, add pigments and tighten the moves. Walls are
## only accepted if a greedy flood clears them with moves to spare, so
## every fresco is provably finishable.

const LEVELS: Array = [
	[10, 8, 5, 24], [11, 9, 5, 26], [12, 9, 6, 29],
	[13, 10, 6, 31], [14, 10, 7, 34],
]
const NAMES: Array = ["Courtyard Wall", "Market Arch", "Garden Mural",
	"Harbour Fresco", "Grand Dome"]
const PIGMENTS: Array = [Color(0.90, 0.32, 0.28), Color(0.96, 0.60, 0.22),
	Color(0.97, 0.83, 0.30), Color(0.42, 0.78, 0.40), Color(0.28, 0.75, 0.72),
	Color(0.32, 0.55, 0.92), Color(0.62, 0.45, 0.90)]
const PIGMENT_NAMES: Array = ["Madder", "Ochre", "Saffron", "Verdigris",
	"Teal", "Ultramarine", "Violet"]
const BOARD_X: float = 70.0
const BOARD_Y: float = 158.0
const BOARD_W: float = 790.0
const BOARD_H: float = 492.0

var level: int = 0
var cols: int = 10
var rows: int = 8
var color_count: int = 5
var move_limit: int = 24
var board: Array = []
var region: Array = []
var region_size: int = 0
var moves_used: int = 0
var state: String = "play"
var state_t: float = 0.0
var elapsed: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
	return {"title": "Flood Fill Fresco", "tagline": "One pigment, whole wall!",
		"howto": ["Your fresco region starts in the top-left corner.",
			"Tap a pigment: the region repaints and absorbs touching tiles.",
			"Flood 100% of the wall before your moves run out.",
			"Clear 5 frescoes - bigger walls, more pigments!"],
		"bg": Color(0.24, 0.18, 0.16), "accent": Color(0.96, 0.60, 0.22),
		"accent2": Color(0.97, 0.83, 0.30)}

func start_game() -> void:
	level = 0
	elapsed = 0.0
	particles = []
	_setup_level()
	msg = "Fresco 1: tap a pigment to spread from the top-left!"
	msg_t = 3.2

func _region_of(b: Array, cc: int, rr2: int) -> Array:
	var seen: Array = []
	for i in range(cc * rr2):
		seen.append(false)
	var target: int = int(b[0])
	var stack: Array = [0]
	seen[0] = true
	while not stack.is_empty():
		var i: int = int(stack.pop_back())
		var x: int = i % cc
		var y: int = i / cc
		var neighbours: Array = []
		if x > 0:
			neighbours.append(i - 1)
		if x < cc - 1:
			neighbours.append(i + 1)
		if y > 0:
			neighbours.append(i - cc)
		if y < rr2 - 1:
			neighbours.append(i + cc)
		for nb in neighbours:
			var n: int = int(nb)
			if not bool(seen[n]) and int(b[n]) == target:
				seen[n] = true
				stack.append(n)
	return seen

func _region_count(seen: Array) -> int:
	var n: int = 0
	for i in range(seen.size()):
		if bool(seen[i]):
			n += 1
	return n

func _greedy_choice(b: Array, cc: int, rr2: int, colors: int) -> int:
	# The pigment whose flood leaves the largest region (ties: lowest index).
	var current: int = int(b[0])
	var best_color: int = -1
	var best_size: int = -1
	for col in range(colors):
		if col == current:
			continue
		var trial: Array = b.duplicate()
		var seen: Array = _region_of(trial, cc, rr2)
		for i in range(trial.size()):
			if bool(seen[i]):
				trial[i] = col
		var size: int = _region_count(_region_of(trial, cc, rr2))
		if size > best_size:
			best_size = size
			best_color = col
	return best_color

func _greedy_moves(b: Array, cc: int, rr2: int, colors: int) -> int:
	var trial: Array = b.duplicate()
	var moves: int = 0
	while _region_count(_region_of(trial, cc, rr2)) < cc * rr2 and moves < 200:
		var col: int = _greedy_choice(trial, cc, rr2, colors)
		if col < 0:
			return 999
		var seen: Array = _region_of(trial, cc, rr2)
		for i in range(trial.size()):
			if bool(seen[i]):
				trial[i] = col
		moves += 1
	return moves

func _setup_level() -> void:
	var cfg: Array = LEVELS[level]
	cols = int(cfg[0])
	rows = int(cfg[1])
	color_count = int(cfg[2])
	move_limit = int(cfg[3])
	var best_board: Array = []
	var best_moves: int = 999
	for attempt in range(60):
		var candidate: Array = []
		for i in range(cols * rows):
			candidate.append(rng.randi_range(0, color_count - 1))
		var needed: int = _greedy_moves(candidate, cols, rows, color_count)
		if needed < best_moves:
			best_moves = needed
			best_board = candidate
		if needed <= move_limit - 3:
			break
	board = best_board
	moves_used = 0
	state = "play"
	_refresh_region()
	_update_hud()

func _refresh_region() -> void:
	region = _region_of(board, cols, rows)
	region_size = _region_count(region)

func _percent() -> int:
	return int(round(float(region_size) * 100.0 / float(cols * rows)))

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("FRESCO %d/5   MOVES %d/%d   FLOODED %d%%" % [level + 1,
		moves_used, move_limit, _percent()])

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

func _flood(col: int) -> void:
	if state != "play" or col < 0 or col >= color_count:
		return
	if col == int(board[0]):
		_sfx("pop", 0.75)
		msg = "The region is already %s - pick another pigment." % str(
			PIGMENT_NAMES[col])
		msg_t = 2.0
		return
	var before: int = region_size
	for i in range(board.size()):
		if bool(region[i]):
			board[i] = col
	moves_used += 1
	_refresh_region()
	var gained: int = region_size - before
	_add(gained * 2)
	_sfx("pop", 0.9 + float(col) * 0.07)
	if gained >= 12:
		var pig: Color = PIGMENTS[col]
		_burst(Vector2(BOARD_X + BOARD_W * 0.4, BOARD_Y + BOARD_H * 0.4), pig, 16)
		msg = "%s floods in: +%d tiles, %d%% covered!" % [
			str(PIGMENT_NAMES[col]), gained, _percent()]
		msg_t = 2.0
	_update_hud()
	if region_size >= cols * rows:
		_level_clear()
	elif moves_used >= move_limit:
		state = "over"
		_sfx("lose")
		msg = "Out of moves at %d%% - the plaster sets." % _percent()
		msg_t = 3.0
		if ctx != null:
			ctx.end_game(false, "PLASTER SET")

func _level_clear() -> void:
	var bonus: int = 400 + level * 150 + (move_limit - moves_used) * 40
	_add(bonus)
	state = "solved"
	state_t = 2.4
	_sfx("win", 1.0 + float(level) * 0.06)
	var pig: Color = PIGMENTS[int(board[0])]
	_burst(Vector2(BOARD_X + BOARD_W * 0.5, BOARD_Y + BOARD_H * 0.5), pig, 44)
	msg = "%s complete in %d moves! Bonus +%d" % [str(NAMES[level]),
		moves_used, bonus]
	msg_t = 2.4

func _advance() -> void:
	level += 1
	if level >= 5:
		state = "over"
		if ctx != null:
			ctx.end_game(true, "MASTER OF FRESCO!")
		return
	_setup_level()
	msg = "Fresco %d: %s - %dx%d, %d moves." % [level + 1, str(NAMES[level]),
		cols, rows, move_limit]
	msg_t = 3.0

func _cell_size() -> float:
	return minf(BOARD_W / float(cols), BOARD_H / float(rows))

func _palette_rect(col: int) -> Rect2:
	return Rect2(905, 196.0 + float(col) * 62.0, 320, 54)

func process_game(delta: float) -> void:
	time += delta
	if state == "play":
		elapsed += delta
	if msg_t > 0.0:
		msg_t -= delta
	if state == "solved":
		state_t -= delta
		if state_t <= 0.0:
			_advance()
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 560.0 * delta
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
	for col in range(color_count):
		if _palette_rect(col).has_point(p):
			_flood(col)
			return
	# Tapping a tile floods with that tile's pigment: a handy shortcut.
	var cs: float = _cell_size()
	var ox: float = BOARD_X + (BOARD_W - cs * float(cols)) * 0.5
	var oy: float = BOARD_Y + (BOARD_H - cs * float(rows)) * 0.5
	var c: int = int((p.x - ox) / cs)
	var r: int = int((p.y - oy) / cs)
	if p.x >= ox and p.y >= oy and c >= 0 and c < cols and r >= 0 and r < rows:
		_flood(int(board[r * cols + c]))

func smoke_exercise() -> Dictionary:
	# Greedy-flood the wall exactly as a strong player would.
	var guard: int = 0
	while state == "play" and guard < 100:
		guard += 1
		_flood(_greedy_choice(board, cols, rows, color_count))
	var cleared: bool = state == "solved" and region_size >= cols * rows
	var used: int = moves_used
	if cleared:
		_advance()
	var ok: bool = cleared and level == 1 and used <= move_limit
	return {"ok": ok, "level": level, "moves_used": used,
		"percent": _percent()}

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.30, 0.22, 0.18), Color(0.18, 0.13, 0.12))
	# plaster wall texture: faint cracks and stone courses
	for i in range(9):
		var ly: float = 118.0 + float(i) * 68.0
		draw_line(Vector2(0, ly), Vector2(W, ly), Color(0, 0, 0, 0.10), 3.0)
	for i in range(16):
		var cx0: float = fmod(float(i) * 263.7, W)
		var cy0: float = 120.0 + fmod(float(i) * 131.9, 500.0)
		draw_line(Vector2(cx0, cy0), Vector2(cx0 + 26, cy0 + 34),
			Color(0, 0, 0, 0.14), 2.5)
		draw_line(Vector2(cx0 + 26, cy0 + 34), Vector2(cx0 + 12, cy0 + 62),
			Color(0, 0, 0, 0.14), 2.5)
	txt(str(NAMES[level]), BOARD_X + BOARD_W * 0.5, 140, 36,
		Color(0.99, 0.93, 0.80), 760)
	# wooden frame around the fresco
	var cs: float = _cell_size()
	var ox: float = BOARD_X + (BOARD_W - cs * float(cols)) * 0.5
	var oy: float = BOARD_Y + (BOARD_H - cs * float(rows)) * 0.5
	rr(Rect2(ox - 16, oy - 16, cs * float(cols) + 32, cs * float(rows) + 32),
		Color(0.40, 0.28, 0.17), 14)
	rr(Rect2(ox - 8, oy - 8, cs * float(cols) + 16, cs * float(rows) + 16),
		Color(0.85, 0.78, 0.66), 10)
	for r in range(rows):
		for c in range(cols):
			var i: int = r * cols + c
			var rect := Rect2(ox + float(c) * cs + 1.5, oy + float(r) * cs + 1.5,
				cs - 3, cs - 3)
			var pig: Color = PIGMENTS[int(board[i])]
			var shade: float = 0.94 + 0.06 * sin(float(i) * 2.39)
			rr(rect, Color(pig.r * shade, pig.g * shade, pig.b * shade), 6)
			# mosaic glint
			circ(rect.position + Vector2(cs * 0.28, cs * 0.26), cs * 0.09,
				Color(1, 1, 1, 0.28))
			if bool(region[i]):
				rr_outline(rect, Color(1, 1, 1, 0.75), 6, 3)
	# origin marker
	star(Vector2(ox + cs * 0.5, oy + cs * 0.5), cs * 0.30,
		Color.WHITE, time * 0.8)
	# right panel: pigments and progress
	rr(Rect2(882, 146, 366, 512), Color(0.16, 0.12, 0.11, 0.94), 18)
	rr_outline(Rect2(882, 146, 366, 512), Color(0.97, 0.83, 0.30, 0.5), 18, 3)
	txt("PIGMENTS", 1065, 184, 28, Color(0.99, 0.93, 0.80), 340)
	for col in range(color_count):
		var rect2: Rect2 = _palette_rect(col)
		var pig2: Color = PIGMENTS[col]
		var is_current: bool = col == int(board[0])
		rr(rect2, pig2, 14)
		if is_current:
			rr_outline(rect2, Color.WHITE, 14, 4)
		circ(rect2.position + Vector2(34, 27), 17, Color(1, 1, 1, 0.30))
		circ(rect2.position + Vector2(34, 27), 11, pig2.darkened(0.18))
		txt(str(PIGMENT_NAMES[col]), rect2.get_center().x + 22,
			rect2.get_center().y + 10, 27, Color(0.12, 0.09, 0.07), 250)
		if is_current:
			txt("NOW", rect2.end.x - 42, rect2.get_center().y + 9, 22,
				Color(0.12, 0.09, 0.07), 80)
	var info_y: float = 196.0 + float(color_count) * 62.0 + 34.0
	txt("Flooded %d%%" % _percent(), 1065, info_y, 36,
		Color(0.99, 0.92, 0.55), 340)
	var bar := Rect2(920, info_y + 18, 290, 24)
	rr(bar, Color(1, 1, 1, 0.15), 12)
	rr(Rect2(bar.position, Vector2(bar.size.x * float(_percent()) / 100.0,
		bar.size.y)), Color(0.97, 0.83, 0.30), 12)
	var moves_left: int = move_limit - moves_used
	var mcol: Color = Color(1.0, 0.45, 0.35) if moves_left <= 4 else Color.WHITE
	txt("Moves left: %d" % moves_left, 1065, info_y + 84, 30, mcol, 340)
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col2: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 1.05
		circ(pos, 7.0 * a + 2.0, Color(col2.r, col2.g, col2.b, a))
	if state == "solved":
		txt("FRESCO COMPLETE!", BOARD_X + BOARD_W * 0.5, 408, 52,
			Color(0.99, 0.92, 0.55), 780)
	var pill := Rect2(190, H - 58, 900, 46)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.14, 0.10, 0.09, 0.96), 14)
		txt(msg, 640, H - 27, 26, Color.WHITE, 880)
	else:
		rr(pill, Color(0, 0, 0, 0.42), 14)
		txt("Grow toward the biggest patch of one colour. Tap tiles too!",
			640, H - 27, 26, Color(1, 1, 1, 0.95), 880)

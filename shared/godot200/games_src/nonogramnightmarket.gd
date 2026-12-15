extends "res://scripts/game_base.gd"
## Nonogram Night Market — landscape 1280x720. Fill cells from the row and
## column number clues to reveal five glowing market pictures. FILL paints,
## X marks cells you know are empty; drag to paint a run. CHECK judges the
## grid: any wrong fill is a mistake, three mistakes close the market.

const COLS: int = 10
const ROWS: int = 8
const CELL: float = 52.0
const OX: float = 400.0
const OY: float = 205.0
const NAMES: Array = ["Paper Lantern", "Koi Fish", "Festival Star",
	"Tea House", "River Boat"]
const PATTERNS: Array = [
	["...####...", "..######..", ".########.", ".##....##.",
	 ".########.", ".########.", "..######..", "...####..."],
	["....##....", "..######.#", ".#########", "##########",
	 ".#########", "..######..", "....##....", "..##..##.."],
	["....##....", "....##....", ".########.", "..######..",
	 "...####...", "..##..##..", ".##....##.", "##......##"],
	["....##....", "...####...", "..######..", ".########.",
	 ".##.##.##.", ".########.", ".##....##.", ".########."],
	["....#.....", "....##....", "....###...", "....####..",
	 "....#.....", ".########.", "..######..", "...####..."],
]
const INK: Array = [Color(0.98, 0.45, 0.25), Color(0.98, 0.62, 0.20),
	Color(0.99, 0.84, 0.28), Color(0.55, 0.85, 0.45), Color(0.35, 0.75, 0.95)]
const BTN_FILL := Rect2(955, 215, 285, 72)
const BTN_X := Rect2(955, 302, 285, 72)
const BTN_CHECK := Rect2(955, 405, 285, 84)
const BTN_CLEAR := Rect2(955, 505, 285, 64)

var level: int = 0
var solution: Array = []
var player: Array = []
var wrong_marks: Array = []
var row_clues: Array = []
var col_clues: Array = []
var mode: int = 1
var mistakes: int = 0
var state: String = "play"
var state_t: float = 0.0
var elapsed: float = 0.0
var dragging: bool = false
var paint_value: int = 1
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
	return {"title": "Nonogram Night Market", "tagline": "Clues in, lanterns out!",
		"howto": ["Numbers show runs of filled cells in each row and column.",
			"Tap or drag to paint. FILL paints, X marks known empties.",
			"Press CHECK when done: wrong fills cost a mistake.",
			"Reveal all 5 market pictures. 3 mistakes ends the night!"],
		"bg": Color(0.07, 0.08, 0.22), "accent": Color(0.98, 0.55, 0.25),
		"accent2": Color(0.99, 0.84, 0.35)}

func start_game() -> void:
	level = 0
	mistakes = 0
	elapsed = 0.0
	particles = []
	_setup_level()
	msg = "Picture 1: follow the clues to light the lantern!"
	msg_t = 3.0

func _idx(c: int, r: int) -> int:
	return r * COLS + c

func _setup_level() -> void:
	solution = []
	player = []
	wrong_marks = []
	var rows: Array = PATTERNS[level]
	for r in range(ROWS):
		var line: String = str(rows[r])
		for c in range(COLS):
			solution.append(1 if line.substr(c, 1) == "#" else 0)
			player.append(0)
			wrong_marks.append(false)
	row_clues = []
	for r in range(ROWS):
		var runs: Array = []
		var run: int = 0
		for c in range(COLS):
			if int(solution[_idx(c, r)]) == 1:
				run += 1
			elif run > 0:
				runs.append(run)
				run = 0
		if run > 0:
			runs.append(run)
		if runs.is_empty():
			runs.append(0)
		row_clues.append(runs)
	col_clues = []
	for c in range(COLS):
		var runs2: Array = []
		var run2: int = 0
		for r in range(ROWS):
			if int(solution[_idx(c, r)]) == 1:
				run2 += 1
			elif run2 > 0:
				runs2.append(run2)
				run2 = 0
		if run2 > 0:
			runs2.append(run2)
		if runs2.is_empty():
			runs2.append(0)
		col_clues.append(runs2)
	mode = 1
	state = "play"
	dragging = false
	_update_hud()

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("PICTURE %d/5   MISTAKES %d/3   %s" % [level + 1, mistakes,
		str(NAMES[level]).to_upper()])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _add(n: int) -> void:
	if ctx != null:
		ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-260, 260),
			rng.randf_range(-360, -60)), "t": 0.0, "col": col})

func _cell_at(p: Vector2) -> Vector2i:
	var c: int = int((p.x - OX) / CELL)
	var r: int = int((p.y - OY) / CELL)
	if p.x < OX or p.y < OY or c < 0 or c >= COLS or r < 0 or r >= ROWS:
		return Vector2i(-1, -1)
	return Vector2i(c, r)

func _paint(c: int, r: int, value: int) -> void:
	if state != "play":
		return
	var i: int = _idx(c, r)
	if int(player[i]) != value:
		player[i] = value
		wrong_marks[i] = false
		_sfx("tap", 0.9 + float(value) * 0.15)

func _check() -> void:
	if state != "play":
		return
	var wrong: int = 0
	var missing: int = 0
	for i in range(COLS * ROWS):
		wrong_marks[i] = false
		if int(player[i]) == 1 and int(solution[i]) == 0:
			wrong += 1
			wrong_marks[i] = true
		elif int(player[i]) != 1 and int(solution[i]) == 1:
			missing += 1
	if wrong > 0:
		mistakes += 1
		_sfx("bad")
		_update_hud()
		if mistakes >= 3:
			state = "over"
			msg = "Three mistakes - the market lanterns go dark."
			msg_t = 3.0
			if ctx != null:
				ctx.end_game(false, "MARKET CLOSED")
		else:
			msg = "%d wrong fill%s glowing red. Mistake %d of 3!" % [wrong,
				"s" if wrong > 1 else "", mistakes]
			msg_t = 3.0
		return
	if missing > 0:
		_sfx("pop")
		msg = "No wrong fills! %d cell%s still to find." % [missing,
			"s" if missing > 1 else ""]
		msg_t = 3.0
		return
	var bonus: int = 400 + level * 100 + (3 - mistakes) * 50
	_add(bonus)
	state = "solved"
	state_t = 2.4
	_sfx("win", 1.0 + float(level) * 0.06)
	var ink: Color = INK[level]
	_burst(Vector2(OX + COLS * CELL * 0.5, OY + ROWS * CELL * 0.5), ink, 42)
	msg = "%s revealed! Bonus +%d" % [str(NAMES[level]), bonus]
	msg_t = 2.4

func _advance() -> void:
	level += 1
	if level >= 5:
		state = "over"
		if ctx != null:
			ctx.end_game(true, "ALL 5 PICTURES LIT!")
		return
	_setup_level()
	msg = "Picture %d: %s. Read the clues!" % [level + 1, str(NAMES[level])]
	msg_t = 3.0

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
		vel.y += 620.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 1.1:
			kept.append(d)
	particles = kept

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		var p: Vector2 = press_pos(event)
		if BTN_FILL.has_point(p):
			mode = 1
			_sfx("ui")
			return
		if BTN_X.has_point(p):
			mode = 2
			_sfx("ui")
			return
		if BTN_CHECK.has_point(p):
			_check()
			return
		if BTN_CLEAR.has_point(p):
			if state == "play":
				for i in range(player.size()):
					player[i] = 0
					wrong_marks[i] = false
				_sfx("pop", 0.8)
				msg = "Grid cleared. Fresh start on this picture."
				msg_t = 2.0
			return
		var cell: Vector2i = _cell_at(p)
		if cell.x >= 0 and state == "play":
			var cur: int = int(player[_idx(cell.x, cell.y)])
			paint_value = 0 if cur == mode else mode
			dragging = true
			_paint(cell.x, cell.y, paint_value)
	elif event is InputEventScreenDrag:
		if dragging and state == "play":
			var drag_event: InputEventScreenDrag = event
			var cell2: Vector2i = _cell_at(drag_event.position)
			if cell2.x >= 0:
				_paint(cell2.x, cell2.y, paint_value)
	elif is_release(event):
		dragging = false

func smoke_exercise() -> Dictionary:
	# Paint the exact solution, CHECK it, and verify the picture clears.
	for i in range(COLS * ROWS):
		player[i] = int(solution[i])
	_check()
	var solved_ok: bool = state == "solved"
	if solved_ok:
		_advance()
	var ok: bool = solved_ok and level == 1 and mistakes == 0
	return {"ok": ok, "level": level, "mistakes": mistakes,
		"picture": str(NAMES[level])}

func _draw_lantern(p: Vector2, col: Color, sway: float) -> void:
	var c: Vector2 = p + Vector2(sin(time * 1.6 + sway) * 6.0, 0)
	draw_line(Vector2(p.x, 96), c + Vector2(0, -34), Color(0, 0, 0, 0.55), 3.0)
	circ(c, 40, Color(col.r, col.g, col.b, 0.20))
	rr(Rect2(c + Vector2(-26, -34), Vector2(52, 68)), col, 22)
	rr(Rect2(c + Vector2(-26, -34), Vector2(52, 14)), Color(0, 0, 0, 0.22), 7)
	draw_line(c + Vector2(-14, -30), c + Vector2(-14, 30),
		Color(0, 0, 0, 0.18), 3.0)
	draw_line(c + Vector2(14, -30), c + Vector2(14, 30),
		Color(0, 0, 0, 0.18), 3.0)
	circ(c, 13, Color(1.0, 0.95, 0.75, 0.9))
	draw_line(c + Vector2(0, 34), c + Vector2(0, 54), Color(0.99, 0.84, 0.35), 4.0)

func _draw_button(rect: Rect2, label: String, active: bool, col: Color) -> void:
	var bg: Color = col if active else Color(1, 1, 1, 0.13)
	rr(rect, bg, 16)
	if active:
		rr_outline(rect, Color.WHITE, 16, 3)
	var tcol: Color = Color(0.10, 0.08, 0.18) if active else Color.WHITE
	txt(label, rect.get_center().x, rect.get_center().y + 11, 30, tcol, rect.size.x - 12)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.05, 0.06, 0.20), Color(0.16, 0.10, 0.30))
	for i in range(70):
		var sx: float = fmod(float(i) * 173.3, W)
		var sy: float = 104.0 + fmod(float(i) * 97.7, 430.0)
		var tw: float = 0.35 + 0.35 * sin(time * 2.2 + float(i) * 1.7)
		circ(Vector2(sx, sy), 2.2, Color(1, 1, 1, tw))
	circ(Vector2(1185, 150), 34, Color(0.98, 0.95, 0.82))
	circ(Vector2(1172, 140), 30, Color(0.07, 0.08, 0.24))
	_draw_lantern(Vector2(70, 205), Color(0.98, 0.45, 0.25), 0.0)
	_draw_lantern(Vector2(160, 300), Color(0.99, 0.80, 0.30), 1.4)
	_draw_lantern(Vector2(75, 420), Color(0.45, 0.85, 0.70), 2.8)
	_draw_lantern(Vector2(170, 520), Color(0.95, 0.45, 0.65), 4.1)
	# market stalls along the bottom
	for i in range(5):
		var bx: float = 20.0 + float(i) * 262.0
		rr(Rect2(bx, 668, 230, 52), Color(0.10, 0.07, 0.20), 6)
		var awn: Color = INK[i]
		for s in range(6):
			var stripe: Color = awn if s % 2 == 0 else Color(0.95, 0.92, 0.85)
			draw_rect(Rect2(bx + float(s) * 38.3, 652, 38.3, 20),
				Color(stripe.r, stripe.g, stripe.b, 0.85))
	txt(str(NAMES[level]), 660, 140, 38, Color(1.0, 0.90, 0.60), 560)
	# board backing
	rr(Rect2(OX - 148, OY - 92, COLS * CELL + 160, ROWS * CELL + 104),
		Color(0.10, 0.10, 0.26, 0.92), 18)
	rr_outline(Rect2(OX - 148, OY - 92, COLS * CELL + 160, ROWS * CELL + 104),
		Color(0.99, 0.80, 0.35, 0.55), 18, 3)
	var ink: Color = INK[level]
	# column clues, bottom-aligned above the grid
	for c in range(COLS):
		var runs: Array = col_clues[c]
		for k in range(runs.size()):
			var y: float = OY - 14.0 - float(runs.size() - 1 - k) * 27.0
			txt(str(int(runs[k])), OX + float(c) * CELL + CELL * 0.5, y, 25,
				Color(0.95, 0.93, 0.85), CELL)
	# row clues, right-aligned beside the grid
	for r in range(ROWS):
		var runs2: Array = row_clues[r]
		var label: String = ""
		for k in range(runs2.size()):
			if k > 0:
				label += " "
			label += str(int(runs2[k]))
		txt(label, OX - 78, OY + float(r) * CELL + CELL * 0.5 + 9, 25,
			Color(0.95, 0.93, 0.85), 140)
	# cells
	for r in range(ROWS):
		for c in range(COLS):
			var i: int = _idx(c, r)
			var rect := Rect2(OX + float(c) * CELL + 1.5, OY + float(r) * CELL + 1.5,
				CELL - 3, CELL - 3)
			var base: Color = Color(0.16, 0.16, 0.34) if (c + r) % 2 == 0 \
				else Color(0.19, 0.18, 0.38)
			rr(rect, base, 7)
			var v: int = int(player[i])
			if state == "solved" and int(solution[i]) == 1:
				var glow: float = 0.85 + 0.15 * sin(time * 6.0 + float(c + r))
				rr(rect, Color(ink.r * glow + 0.15, ink.g * glow + 0.12,
					ink.b * glow + 0.08), 7)
				circ(rect.get_center(), 7, Color(1, 1, 1, 0.55))
			elif v == 1:
				rr(rect, ink, 7)
				circ(rect.get_center() + Vector2(-9, -9), 6, Color(1, 1, 1, 0.35))
			elif v == 2:
				var ctr: Vector2 = rect.get_center()
				draw_line(ctr + Vector2(-13, -13), ctr + Vector2(13, 13),
					Color(0.85, 0.85, 0.95, 0.75), 5.0, true)
				draw_line(ctr + Vector2(13, -13), ctr + Vector2(-13, 13),
					Color(0.85, 0.85, 0.95, 0.75), 5.0, true)
			if bool(wrong_marks[i]):
				rr_outline(rect, Color(1.0, 0.30, 0.25), 7, 4)
	# heavier lines every 5 cells
	for k in range(3):
		var lx: float = OX + float(k * 5) * CELL
		draw_line(Vector2(lx, OY), Vector2(lx, OY + ROWS * CELL),
			Color(1, 1, 1, 0.30), 3.0)
	# right panel
	rr(Rect2(938, 140, 318, 500), Color(0.09, 0.09, 0.24, 0.92), 18)
	txt("MODE", 1097, 182, 26, Color(1, 1, 1, 0.75), 300)
	_draw_button(BTN_FILL, "FILL", mode == 1, ink)
	_draw_button(BTN_X, "X  MARK", mode == 2, Color(0.85, 0.85, 0.95))
	_draw_button(BTN_CHECK, "CHECK", true, Color(0.45, 0.90, 0.55))
	_draw_button(BTN_CLEAR, "CLEAR", false, Color.WHITE)
	for i in range(3):
		var lx2: float = 1032.0 + float(i) * 66.0
		var alive: bool = i >= mistakes
		var lcol: Color = Color(0.98, 0.55, 0.25) if alive else Color(1, 1, 1, 0.18)
		rr(Rect2(lx2 - 17, 592, 34, 42), lcol, 14)
		if alive:
			circ(Vector2(lx2, 613), 8, Color(1.0, 0.95, 0.75))
	txt("mistakes left", 1097, 660, 22, Color(1, 1, 1, 0.75), 300)
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 1.1
		star(pos, 10.0 * a + 3.0, Color(col.r, col.g, col.b, a), float(d["t"]) * 3.0)
	if state == "solved":
		txt("PICTURE LIT!", 660, 176, 44, Color(0.99, 0.88, 0.40), 600)
	var pill := Rect2(240, H - 62, 800, 48)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.08, 0.07, 0.22, 0.95), 15)
		txt(msg, 640, H - 30, 26, Color.WHITE, 780)
	else:
		rr(pill, Color(0, 0, 0, 0.42), 15)
		txt("Runs of filled cells, in order, with gaps between.", 640, H - 30, 26,
			Color(1, 1, 1, 0.95), 780)

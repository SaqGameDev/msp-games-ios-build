extends "res://scripts/game_base.gd"
## Sudoku Garden Paths — landscape 1280x720. A full 9x9 sudoku planted in
## garden beds: each 3x3 box is a flower bed, rows are stone paths. Tap a
## cell, then a number on the pad. Wrong digits wilt a flower (3 mistakes
## lose); 3 hints per game. Clear three boards, each with more cells dug
## out, to win. Boards are proven puzzles shuffled by digit, row-band and
## column-stack permutations, so every board has exactly one solution.

const CELL: float = 58.0
const OX: float = 86.0
const OY: float = 138.0
const PUZZLES: Array = [
	"003020600900305001001806400008102900700000008006708200002609500800203009005010300",
	"530070000600195000098000060800060003400803001700020006060000280000419005000080079",
	"800000000003600000070090200050007000000045700000100030001000068008500010090000400",
]
const SOLUTIONS: Array = [
	"483921657967345821251876493548132976729564138136798245372689514814253769695417382",
	"534678912672195348198342567859761423426853791713924856961537284287419635345286179",
	"812753649943682175675491283154237896369845721287169534521974368438526917796318452",
]
const BOARD_NAMES: Array = ["Seedling Bed", "Blooming Beds", "Master Garden"]
const BTN_ERASE := Rect2(700, 548, 250, 74)
const BTN_HINT := Rect2(972, 548, 250, 74)
const DIGIT_COLS: Array = [Color(0.92, 0.35, 0.35), Color(0.95, 0.60, 0.22),
	Color(0.95, 0.80, 0.25), Color(0.45, 0.80, 0.38), Color(0.30, 0.75, 0.60),
	Color(0.30, 0.65, 0.90), Color(0.50, 0.45, 0.92), Color(0.85, 0.45, 0.80),
	Color(0.92, 0.50, 0.62)]

var board_i: int = 0
var values: Array = []
var given: Array = []
var solution: Array = []
var selected: int = -1
var mistakes: int = 0
var hints_left: int = 3
var state: String = "play"
var state_t: float = 0.0
var elapsed: float = 0.0
var wrong_cell: int = -1
var wrong_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
	return {"title": "Sudoku Garden Paths", "tagline": "Plant every number once!",
		"howto": ["Tap a soil cell, then tap a number to plant it.",
			"Each row, column and 3x3 bed needs digits 1 to 9 once.",
			"Wrong digits wilt a flower: 3 mistakes ends the game.",
			"Clear 3 garden boards to win. You have 3 hints."],
		"bg": Color(0.10, 0.28, 0.16), "accent": Color(0.55, 0.90, 0.45),
		"accent2": Color(0.99, 0.80, 0.35)}

func start_game() -> void:
	board_i = 0
	mistakes = 0
	hints_left = 3
	elapsed = 0.0
	particles = []
	_setup_board()
	msg = "Board 1: the Seedling Bed. Tap a cell, then a number!"
	msg_t = 3.0

func _shuffled_order() -> Array:
	# Row/column order that keeps a sudoku valid: shuffle the three bands,
	# then shuffle inside each band.
	var bands: Array = [0, 1, 2]
	bands.shuffle()
	var order: Array = []
	for b in range(3):
		var inside: Array = [0, 1, 2]
		inside.shuffle()
		for k in range(3):
			order.append(int(bands[b]) * 3 + int(inside[k]))
	return order

func _setup_board() -> void:
	var digits: Array = [1, 2, 3, 4, 5, 6, 7, 8, 9]
	digits.shuffle()
	var row_order: Array = _shuffled_order()
	var col_order: Array = _shuffled_order()
	var puzzle: String = str(PUZZLES[board_i])
	var solved: String = str(SOLUTIONS[board_i])
	values = []
	given = []
	solution = []
	for r in range(9):
		for c in range(9):
			var src: int = int(row_order[r]) * 9 + int(col_order[c])
			var p_digit: int = int(puzzle.substr(src, 1))
			var s_digit: int = int(solved.substr(src, 1))
			solution.append(int(digits[s_digit - 1]))
			if p_digit == 0:
				values.append(0)
				given.append(false)
			else:
				values.append(int(digits[p_digit - 1]))
				given.append(true)
	selected = -1
	for i in range(81):
		if int(values[i]) == 0:
			selected = i
			break
	state = "play"
	wrong_cell = -1
	_update_hud()

func _blanks_left() -> int:
	var n: int = 0
	for i in range(81):
		if int(values[i]) == 0:
			n += 1
	return n

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("BOARD %d/3   MISTAKES %d/3   HINTS %d   %s" % [board_i + 1,
		mistakes, hints_left, str(BOARD_NAMES[board_i]).to_upper()])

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

func _cell_center(i: int) -> Vector2:
	var c: int = i % 9
	var r: int = i / 9
	return Vector2(OX + float(c) * CELL + CELL * 0.5,
		OY + float(r) * CELL + CELL * 0.5)

func _enter_digit(digit: int) -> void:
	if state != "play" or selected < 0:
		return
	if bool(given[selected]):
		_sfx("pop", 0.7)
		msg = "That flower is already planted - pick an empty cell."
		msg_t = 2.0
		return
	if int(values[selected]) == digit:
		return
	if digit == int(solution[selected]):
		values[selected] = digit
		_add(15)
		_sfx("good", 0.95 + float(digit) * 0.03)
		var col: Color = DIGIT_COLS[digit - 1]
		_burst(_cell_center(selected), col, 8)
		if _blanks_left() == 0:
			_board_clear()
		else:
			_advance_selection()
	else:
		mistakes += 1
		wrong_cell = selected
		wrong_t = 0.9
		_sfx("bad")
		_update_hud()
		if mistakes >= 3:
			state = "over"
			msg = "Three wilted flowers - the garden gate closes."
			msg_t = 3.0
			if ctx != null:
				ctx.end_game(false, "GARDEN WILTED")
		else:
			msg = "That digit wilts here. Mistake %d of 3." % mistakes
			msg_t = 2.4

func _advance_selection() -> void:
	for step in range(1, 82):
		var i: int = (selected + step) % 81
		if int(values[i]) == 0:
			selected = i
			return

func _board_clear() -> void:
	var bonus: int = 500 + board_i * 250 + (3 - mistakes) * 60
	_add(bonus)
	state = "solved"
	state_t = 2.4
	_sfx("win", 1.0 + float(board_i) * 0.07)
	_burst(Vector2(OX + CELL * 4.5, OY + CELL * 4.5), Color(0.99, 0.80, 0.35), 44)
	msg = "%s in full bloom! Bonus +%d" % [str(BOARD_NAMES[board_i]), bonus]
	msg_t = 2.4
	_update_hud()

func _advance() -> void:
	board_i += 1
	if board_i >= 3:
		state = "over"
		if ctx != null:
			ctx.end_game(true, "MASTER GARDENER!")
		return
	_setup_board()
	msg = "Board %d: %s - more soil to fill!" % [board_i + 1,
		str(BOARD_NAMES[board_i])]
	msg_t = 3.0

func _use_hint() -> void:
	if state != "play":
		return
	if hints_left <= 0:
		_sfx("pop", 0.7)
		msg = "No hints left - trust the paths!"
		msg_t = 2.0
		return
	var target: int = selected
	if target < 0 or int(values[target]) != 0:
		target = -1
		for i in range(81):
			if int(values[i]) == 0:
				target = i
				break
	if target < 0:
		return
	hints_left -= 1
	selected = target
	values[target] = int(solution[target])
	_sfx("power")
	_burst(_cell_center(target), Color(0.99, 0.88, 0.40), 14)
	msg = "Hint planted a %d. %d hints left." % [int(solution[target]), hints_left]
	msg_t = 2.4
	_update_hud()
	if _blanks_left() == 0:
		_board_clear()
	else:
		_advance_selection()

func _pad_rect(digit: int) -> Rect2:
	var k: int = digit - 1
	var col: int = k % 3
	var row: int = k / 3
	return Rect2(700.0 + float(col) * 178.0, 196.0 + float(row) * 116.0, 166, 104)

func process_game(delta: float) -> void:
	time += delta
	if state == "play":
		elapsed += delta
	if msg_t > 0.0:
		msg_t -= delta
	if wrong_t > 0.0:
		wrong_t -= delta
	if state == "solved":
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
	if BTN_ERASE.has_point(p):
		if state == "play" and selected >= 0 and not bool(given[selected]) \
				and int(values[selected]) != 0:
			values[selected] = 0
			_sfx("pop", 0.8)
			msg = "Cell dug back up."
			msg_t = 1.6
		return
	if BTN_HINT.has_point(p):
		_use_hint()
		return
	for digit in range(1, 10):
		if _pad_rect(digit).has_point(p):
			_enter_digit(digit)
			return
	var c: int = int((p.x - OX) / CELL)
	var r: int = int((p.y - OY) / CELL)
	if p.x >= OX and p.y >= OY and c >= 0 and c < 9 and r >= 0 and r < 9:
		selected = r * 9 + c
		_sfx("ui", 1.1)

func smoke_exercise() -> Dictionary:
	# Plant the full solution through the real entry path, then advance.
	var guard: int = 0
	while _blanks_left() > 0 and guard < 200:
		guard += 1
		for i in range(81):
			if int(values[i]) == 0:
				selected = i
				break
		_enter_digit(int(solution[selected]))
	var solved_ok: bool = state == "solved" and _blanks_left() == 0
	if solved_ok:
		_advance()
	var ok: bool = solved_ok and board_i == 1 and mistakes == 0
	return {"ok": ok, "board": board_i, "mistakes": mistakes,
		"blanks_next": _blanks_left()}

func _draw_flower(p: Vector2, col: Color, scale_f: float) -> void:
	for k in range(5):
		var ang: float = float(k) * TAU / 5.0 - PI * 0.5
		circ(p + Vector2(cos(ang), sin(ang)) * 9.0 * scale_f, 7.5 * scale_f, col)
	circ(p, 5.5 * scale_f, Color(1.0, 0.90, 0.45))

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.16, 0.42, 0.24), Color(0.08, 0.26, 0.15))
	# hedges and scattered flowers around the beds
	for i in range(26):
		var fx: float = fmod(float(i) * 211.7, W)
		var fy: float = 112.0 + fmod(float(i) * 149.3, 560.0)
		if fx > OX - 30 and fx < OX + CELL * 9 + 30 and fy > OY - 30 \
				and fy < OY + CELL * 9 + 30:
			continue
		if fx > 660 and fy > 120 and fy < 650:
			continue
		var fcol: Color = DIGIT_COLS[i % 9]
		_draw_flower(Vector2(fx, fy), Color(fcol.r, fcol.g, fcol.b, 0.75), 0.9)
	rr(Rect2(0, 676, W, 44), Color(0.06, 0.20, 0.11))
	for i in range(32):
		var gx: float = float(i) * 41.0 + 12.0
		draw_line(Vector2(gx, 690), Vector2(gx + sin(time * 2.0 + float(i)) * 4.0, 664),
			Color(0.35, 0.75, 0.38), 4.0, true)
	txt(str(BOARD_NAMES[board_i]), OX + CELL * 4.5, 128, 34,
		Color(0.95, 1.0, 0.88), 520)
	# board backing: wooden frame
	rr(Rect2(OX - 14, OY - 14, CELL * 9 + 28, CELL * 9 + 28),
		Color(0.42, 0.30, 0.18), 16)
	var sel_r: int = selected / 9 if selected >= 0 else -1
	var sel_c: int = selected % 9 if selected >= 0 else -1
	var sel_digit: int = int(values[selected]) if selected >= 0 else 0
	for r in range(9):
		for c in range(9):
			var i: int = r * 9 + c
			var rect := Rect2(OX + float(c) * CELL + 1.5, OY + float(r) * CELL + 1.5,
				CELL - 3, CELL - 3)
			var bed: int = (r / 3 + c / 3) % 2
			var base: Color = Color(0.62, 0.85, 0.52) if bed == 0 \
				else Color(0.48, 0.76, 0.42)
			if selected >= 0 and (r == sel_r or c == sel_c
					or (r / 3 == sel_r / 3 and c / 3 == sel_c / 3)):
				base = base.lightened(0.22)
			if sel_digit != 0 and int(values[i]) == sel_digit and i != selected:
				base = Color(0.99, 0.90, 0.55)
			rr(rect, base, 6)
			# soil speckle
			circ(rect.position + Vector2(12, 44), 3, Color(0, 0, 0, 0.10))
			circ(rect.position + Vector2(44, 14), 3, Color(0, 0, 0, 0.10))
			var v: int = int(values[i])
			if v != 0:
				var ctr: Vector2 = rect.get_center()
				if bool(given[i]):
					_draw_flower(ctr + Vector2(0, -13), Color(0.98, 0.55, 0.70), 0.85)
					txt(str(v), ctr.x, ctr.y + 24, 34, Color(0.16, 0.30, 0.14), CELL)
				else:
					var dcol: Color = DIGIT_COLS[v - 1]
					_draw_flower(ctr + Vector2(0, -13), dcol, 0.85)
					txt(str(v), ctr.x, ctr.y + 24, 34, Color(0.10, 0.22, 0.42), CELL)
			if i == wrong_cell and wrong_t > 0.0:
				rr(rect, Color(0.95, 0.30, 0.25, 0.55), 6)
				txt("X", rect.get_center().x, rect.get_center().y + 14, 38,
					Color.WHITE, CELL)
	# bed dividers
	for k in range(4):
		var lx: float = OX + float(k * 3) * CELL
		draw_line(Vector2(lx, OY), Vector2(lx, OY + CELL * 9),
			Color(0.30, 0.20, 0.12), 5.0)
		var ly: float = OY + float(k * 3) * CELL
		draw_line(Vector2(OX, ly), Vector2(OX + CELL * 9, ly),
			Color(0.30, 0.20, 0.12), 5.0)
	if selected >= 0:
		var sc: int = selected % 9
		var sr: int = selected / 9
		var pulse: float = 3.0 + sin(time * 5.0) * 1.2
		rr_outline(Rect2(OX + float(sc) * CELL + 1, OY + float(sr) * CELL + 1,
			CELL - 2, CELL - 2), Color(0.99, 0.80, 0.25), 7, int(pulse) + 2)
	# right panel: number pad
	rr(Rect2(678, 122, 566, 530), Color(0.09, 0.24, 0.14, 0.94), 18)
	rr_outline(Rect2(678, 122, 566, 530), Color(0.75, 0.95, 0.60, 0.5), 18, 3)
	txt("PLANT A NUMBER", 961, 172, 30, Color(0.95, 1.0, 0.88), 540)
	var counts: Array = [0, 0, 0, 0, 0, 0, 0, 0, 0]
	for i in range(81):
		if int(values[i]) != 0:
			counts[int(values[i]) - 1] = int(counts[int(values[i]) - 1]) + 1
	for digit in range(1, 10):
		var rect2: Rect2 = _pad_rect(digit)
		var placed: int = int(counts[digit - 1])
		var done: bool = placed >= 9
		var dcol2: Color = DIGIT_COLS[digit - 1]
		var bg: Color = Color(1, 1, 1, 0.16) if done else dcol2
		rr(rect2, bg, 16)
		if sel_digit == digit:
			rr_outline(rect2, Color.WHITE, 16, 4)
		_draw_flower(rect2.get_center() + Vector2(0, -24),
			Color(1, 1, 1, 0.85) if not done else Color(1, 1, 1, 0.35), 1.0)
		txt(str(digit), rect2.get_center().x, rect2.get_center().y + 34, 44,
			Color(0.10, 0.14, 0.10) if not done else Color(1, 1, 1, 0.45), 160)
		txt("%d/9" % placed, rect2.end.x - 34, rect2.position.y + 26, 22,
			Color(0, 0, 0, 0.55) if not done else Color(1, 1, 1, 0.4), 64)
	rr(BTN_ERASE, Color(1, 1, 1, 0.16), 16)
	txt("ERASE", BTN_ERASE.get_center().x, BTN_ERASE.get_center().y + 11, 30,
		Color.WHITE, 240)
	rr(BTN_HINT, Color(0.99, 0.80, 0.35) if hints_left > 0 else Color(1, 1, 1, 0.16), 16)
	txt("HINT x%d" % hints_left, BTN_HINT.get_center().x,
		BTN_HINT.get_center().y + 11, 30,
		Color(0.16, 0.12, 0.04) if hints_left > 0 else Color(1, 1, 1, 0.5), 240)
	# wilted-flower mistake pips
	for i in range(3):
		var px: float = 1160.0 + float(i) * 42.0
		if i < mistakes:
			_draw_flower(Vector2(px, 152), Color(0.55, 0.45, 0.40, 0.6), 1.0)
		else:
			_draw_flower(Vector2(px, 152), Color(0.98, 0.55, 0.70), 1.0)
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 1.05
		circ(pos, 6.0 * a + 2.0, Color(col.r, col.g, col.b, a))
	if state == "solved":
		txt("FULL BLOOM!", OX + CELL * 4.5, OY + CELL * 4.5, 56,
			Color(0.99, 0.88, 0.40), 540)
	var pill := Rect2(190, H - 58, 900, 46)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.07, 0.20, 0.11, 0.96), 14)
		txt(msg, 640, H - 27, 26, Color.WHITE, 880)
	else:
		rr(pill, Color(0, 0, 0, 0.40), 14)
		txt("%d cells of soil left on this board." % _blanks_left(), 640, H - 27,
			26, Color(1, 1, 1, 0.95), 880)

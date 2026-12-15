extends "res://scripts/game_base.gd"
## Firefly Field Flags — landscape 1280x720. Minesweeper in a dusk meadow:
## dig tiles to wake fireflies, numbers count the hidden traps touching a
## tile, and plant little field flags where you deduce a trap sleeps. The
## first dig is always safe and empty ground floods open. Clear three
## fields with more traps each time; dig one trap and the night ends.

const COLS: int = 12
const ROWS: int = 8
const CELL: float = 64.0
const OX: float = 64.0
const OY: float = 146.0
const TRAPS: Array = [12, 18, 24]
const FIELD_NAMES: Array = ["Dusk Meadow", "Firefly Hollow", "Trap Thicket"]
const BTN_DIG := Rect2(905, 215, 320, 82)
const BTN_FLAG := Rect2(905, 312, 320, 82)
const NUM_COLS: Array = [Color(0.35, 0.65, 0.98), Color(0.35, 0.85, 0.45),
	Color(0.95, 0.45, 0.35), Color(0.65, 0.50, 0.95), Color(0.98, 0.65, 0.25),
	Color(0.35, 0.85, 0.85), Color(0.95, 0.55, 0.75), Color(0.92, 0.92, 0.92)]

var field: int = 0
var traps: Array = []
var revealed: Array = []
var flagged: Array = []
var clues: Array = []
var placed: bool = false
var mode: int = 0
var flags_used: int = 0
var revealed_count: int = 0
var state: String = "play"
var state_t: float = 0.0
var elapsed: float = 0.0
var boom_cell: int = -1
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
	return {"title": "Firefly Field Flags", "tagline": "Dig soft, flag smart!",
		"howto": ["Tap DIG mode tiles to wake the fireflies below.",
			"Numbers count hidden traps touching that tile.",
			"Switch to FLAG and mark tiles you believe hide traps.",
			"Clear 3 fields. Digging a trap ends the night!"],
		"bg": Color(0.08, 0.16, 0.24), "accent": Color(0.99, 0.88, 0.40),
		"accent2": Color(0.55, 0.90, 0.55)}

func start_game() -> void:
	field = 0
	elapsed = 0.0
	particles = []
	_setup_field()
	msg = "Field 1: your first dig is always safe. Wake the fireflies!"
	msg_t = 3.2

func _idx(c: int, r: int) -> int:
	return r * COLS + c

func _setup_field() -> void:
	traps = []
	revealed = []
	flagged = []
	clues = []
	for i in range(COLS * ROWS):
		traps.append(false)
		revealed.append(false)
		flagged.append(false)
		clues.append(0)
	placed = false
	mode = 0
	flags_used = 0
	revealed_count = 0
	boom_cell = -1
	state = "play"
	_update_hud()

func _trap_total() -> int:
	return int(TRAPS[field])

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("FIELD %d/3   TRAPS %d   FLAGS %d   %s" % [field + 1,
		_trap_total(), flags_used, str(FIELD_NAMES[field]).to_upper()])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _add(n: int) -> void:
	if ctx != null:
		ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-200, 200),
			rng.randf_range(-300, -40)), "t": 0.0, "col": col})

func _place_traps(safe_c: int, safe_r: int) -> void:
	var candidates: Array = []
	for r in range(ROWS):
		for c in range(COLS):
			if absi(c - safe_c) <= 1 and absi(r - safe_r) <= 1:
				continue
			candidates.append(_idx(c, r))
	candidates.shuffle()
	for k in range(_trap_total()):
		traps[int(candidates[k])] = true
	for r in range(ROWS):
		for c in range(COLS):
			var n: int = 0
			for dr in range(-1, 2):
				for dc in range(-1, 2):
					var nc: int = c + dc
					var nr: int = r + dr
					if nc >= 0 and nc < COLS and nr >= 0 and nr < ROWS \
							and bool(traps[_idx(nc, nr)]):
						n += 1
			clues[_idx(c, r)] = n
	placed = true

func _dig(c: int, r: int) -> void:
	if state != "play":
		return
	var start: int = _idx(c, r)
	if bool(revealed[start]) or bool(flagged[start]):
		return
	if not placed:
		_place_traps(c, r)
	if bool(traps[start]):
		boom_cell = start
		revealed[start] = true
		state = "boom"
		state_t = 1.8
		_sfx("hit", 0.7)
		_burst(Vector2(OX + float(c) * CELL + CELL * 0.5,
			OY + float(r) * CELL + CELL * 0.5), Color(0.98, 0.45, 0.25), 36)
		msg = "Snap! A trap! The fireflies scatter..."
		msg_t = 2.4
		return
	var stack: Array = [start]
	var opened: int = 0
	while not stack.is_empty():
		var i: int = int(stack.pop_back())
		if bool(revealed[i]) or bool(flagged[i]) or bool(traps[i]):
			continue
		revealed[i] = true
		revealed_count += 1
		opened += 1
		if int(clues[i]) == 0:
			var cc: int = i % COLS
			var rr2: int = i / COLS
			for dr in range(-1, 2):
				for dc in range(-1, 2):
					var nc: int = cc + dc
					var nr: int = rr2 + dr
					if nc >= 0 and nc < COLS and nr >= 0 and nr < ROWS:
						stack.append(_idx(nc, nr))
	_add(opened * 5)
	_sfx("pop", 1.0 + minf(float(opened), 20.0) * 0.015)
	if opened >= 8:
		msg = "A whole drift of fireflies wakes! +%d" % (opened * 5)
		msg_t = 1.8
		_burst(Vector2(OX + float(c) * CELL + CELL * 0.5,
			OY + float(r) * CELL + CELL * 0.5), Color(0.99, 0.92, 0.45), 18)
	if revealed_count >= COLS * ROWS - _trap_total():
		_field_clear()

func _toggle_flag(c: int, r: int) -> void:
	if state != "play":
		return
	var i: int = _idx(c, r)
	if bool(revealed[i]):
		return
	flagged[i] = not bool(flagged[i])
	flags_used += 1 if bool(flagged[i]) else -1
	_sfx("tap", 1.25 if bool(flagged[i]) else 0.85)
	_update_hud()

func _apply_cell(c: int, r: int) -> void:
	if mode == 0:
		_dig(c, r)
	else:
		_toggle_flag(c, r)

func _field_clear() -> void:
	var bonus: int = 400 + field * 250
	_add(bonus)
	state = "solved"
	state_t = 2.4
	_sfx("win", 1.0 + float(field) * 0.07)
	_burst(Vector2(OX + COLS * CELL * 0.5, OY + ROWS * CELL * 0.5),
		Color(0.99, 0.92, 0.45), 46)
	msg = "%s clear - every safe tile glowing! Bonus +%d" % [
		str(FIELD_NAMES[field]), bonus]
	msg_t = 2.4

func _advance() -> void:
	field += 1
	if field >= 3:
		state = "over"
		if ctx != null:
			ctx.end_game(true, "ALL FIELDS GLOWING!")
		return
	_setup_field()
	msg = "Field %d: %s, %d traps hiding." % [field + 1,
		str(FIELD_NAMES[field]), _trap_total()]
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
	elif state == "boom":
		state_t -= delta
		if state_t <= 0.0:
			state = "over"
			if ctx != null:
				ctx.end_game(false, "TRAPPED!")
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 520.0 * delta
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
	if BTN_DIG.has_point(p):
		mode = 0
		_sfx("ui")
		return
	if BTN_FLAG.has_point(p):
		mode = 1
		_sfx("ui", 1.15)
		return
	var c: int = int((p.x - OX) / CELL)
	var r: int = int((p.y - OY) / CELL)
	if p.x >= OX and p.y >= OY and c >= 0 and c < COLS and r >= 0 and r < ROWS:
		_apply_cell(c, r)

func smoke_exercise() -> Dictionary:
	# Dig the safe centre, flag one real trap, then dig every safe tile.
	_dig(6, 4)
	var flagged_ok: bool = false
	for i in range(COLS * ROWS):
		if bool(traps[i]):
			mode = 1
			_apply_cell(i % COLS, i / COLS)
			flagged_ok = flags_used == 1 and bool(flagged[i])
			break
	mode = 0
	for r in range(ROWS):
		for c in range(COLS):
			var i: int = _idx(c, r)
			if not bool(traps[i]) and not bool(revealed[i]):
				_dig(c, r)
	var cleared: bool = state == "solved"
	if cleared:
		_advance()
	var ok: bool = cleared and flagged_ok and field == 1
	return {"ok": ok, "field": field, "flagged_ok": flagged_ok,
		"revealed": revealed_count}

func _draw_flag(ctr: Vector2) -> void:
	draw_line(ctr + Vector2(-8, 18), ctr + Vector2(-8, -20),
		Color(0.92, 0.88, 0.78), 5.0, true)
	draw_colored_polygon(PackedVector2Array([ctr + Vector2(-8, -20),
		ctr + Vector2(20, -11), ctr + Vector2(-8, -2)]),
		Color(0.95, 0.32, 0.28))
	circ(ctr + Vector2(-8, 19), 5, Color(0.45, 0.34, 0.22))

func _draw_trap(ctr: Vector2, sprung: bool) -> void:
	var steel: Color = Color(0.98, 0.45, 0.25) if sprung else Color(0.75, 0.78, 0.85)
	ring(ctr, 19, steel, 6.0)
	for k in range(8):
		var ang: float = float(k) * TAU / 8.0
		var tip: Vector2 = ctr + Vector2(cos(ang), sin(ang)) * 26.0
		draw_line(ctr + Vector2(cos(ang), sin(ang)) * 17.0, tip, steel, 5.0, true)
	circ(ctr, 7, Color(0.25, 0.25, 0.32))

func _draw_button(rect: Rect2, label: String, active: bool, col: Color) -> void:
	var bg: Color = col if active else Color(1, 1, 1, 0.13)
	rr(rect, bg, 16)
	if active:
		rr_outline(rect, Color.WHITE, 16, 3)
	txt(label, rect.get_center().x, rect.get_center().y + 12, 32,
		Color(0.10, 0.12, 0.16) if active else Color.WHITE, rect.size.x - 12)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.07, 0.13, 0.28), Color(0.10, 0.24, 0.20))
	for i in range(60):
		var sx: float = fmod(float(i) * 191.3, W)
		var sy: float = 102.0 + fmod(float(i) * 83.9, 300.0)
		circ(Vector2(sx, sy), 2.0,
			Color(1, 1, 1, 0.30 + 0.30 * sin(time * 2.0 + float(i) * 2.1)))
	circ(Vector2(1208, 138), 30, Color(0.98, 0.95, 0.82))
	circ(Vector2(1196, 129), 26, Color(0.08, 0.15, 0.29))
	# distant tree line
	for i in range(14):
		var tx: float = 30.0 + float(i) * 94.0
		var th: float = 54.0 + fmod(float(i) * 37.0, 40.0)
		draw_colored_polygon(PackedVector2Array([Vector2(tx, 146),
			Vector2(tx + 34, 146 - th), Vector2(tx + 68, 146)]),
			Color(0.05, 0.14, 0.13))
	txt(str(FIELD_NAMES[field]), OX + COLS * CELL * 0.5, 134, 34,
		Color(0.95, 1.0, 0.88), 700)
	rr(Rect2(OX - 12, OY - 12, COLS * CELL + 24, ROWS * CELL + 24),
		Color(0.07, 0.18, 0.14, 0.95), 16)
	for r in range(ROWS):
		for c in range(COLS):
			var i: int = _idx(c, r)
			var rect := Rect2(OX + float(c) * CELL + 1.5, OY + float(r) * CELL + 1.5,
				CELL - 3, CELL - 3)
			var ctr: Vector2 = rect.get_center()
			if bool(revealed[i]):
				var soil: Color = Color(0.30, 0.38, 0.26) if (c + r) % 2 == 0 \
					else Color(0.27, 0.35, 0.24)
				rr(rect, soil, 8)
				if bool(traps[i]):
					_draw_trap(ctr, i == boom_cell)
				else:
					# a waking firefly drifting over the tile
					var drift := Vector2(sin(time * 1.7 + float(i) * 1.31) * 13.0,
						cos(time * 2.3 + float(i) * 0.97) * 10.0 - 8.0)
					var glow: float = 0.55 + 0.45 * sin(time * 3.4 + float(i) * 2.7)
					circ(ctr + drift, 13.0 * glow + 5.0,
						Color(0.99, 0.92, 0.45, 0.20 * glow))
					circ(ctr + drift, 4.5, Color(1.0, 0.95, 0.60))
					var clue: int = int(clues[i])
					if clue > 0:
						var ncol: Color = NUM_COLS[clue - 1]
						txt(str(clue), ctr.x, ctr.y + 24, 34, ncol, CELL)
			else:
				var grass: Color = Color(0.20, 0.48, 0.28) if (c + r) % 2 == 0 \
					else Color(0.17, 0.43, 0.25)
				if state == "boom" and bool(traps[i]):
					grass = Color(0.38, 0.30, 0.26)
				rr(rect, grass, 8)
				# grass blades, deterministic per tile
				for b in range(3):
					var bx: float = rect.position.x + 14.0 + float(b) * 18.0 \
						+ fmod(float(i * 7 + b * 13), 7.0)
					var sway: float = sin(time * 2.2 + float(i + b)) * 3.0
					draw_line(Vector2(bx, rect.end.y - 8),
						Vector2(bx + sway, rect.end.y - 26),
						Color(0.42, 0.78, 0.42, 0.8), 3.5, true)
				if bool(flagged[i]):
					_draw_flag(ctr)
				elif state == "boom" and bool(traps[i]):
					_draw_trap(ctr, false)
	# right panel
	rr(Rect2(882, 146, 366, 512), Color(0.07, 0.16, 0.20, 0.94), 18)
	rr_outline(Rect2(882, 146, 366, 512), Color(0.99, 0.88, 0.40, 0.5), 18, 3)
	txt("TOOL", 1065, 192, 27, Color(1, 1, 1, 0.78), 340)
	_draw_button(BTN_DIG, "DIG", mode == 0, Color(0.55, 0.90, 0.55))
	_draw_button(BTN_FLAG, "FLAG", mode == 1, Color(0.98, 0.55, 0.40))
	var safe_total: int = COLS * ROWS - _trap_total()
	txt("Fireflies awake", 1065, 452, 26, Color(1, 1, 1, 0.82), 340)
	txt("%d / %d" % [revealed_count, safe_total], 1065, 502, 44,
		Color(0.99, 0.92, 0.50), 340)
	var bar := Rect2(920, 522, 290, 24)
	rr(bar, Color(1, 1, 1, 0.15), 12)
	var frac: float = float(revealed_count) / float(safe_total)
	rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)),
		Color(0.99, 0.88, 0.40), 12)
	txt("Flags planted: %d of %d traps" % [flags_used, _trap_total()], 1065, 592,
		25, Color(1, 1, 1, 0.85), 350)
	txt("Time %d:%02d" % [int(elapsed) / 60, int(elapsed) % 60], 1065, 632, 25,
		Color(1, 1, 1, 0.70), 340)
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 1.05
		circ(pos, 6.0 * a + 2.0, Color(col.r, col.g, col.b, a))
	if state == "solved":
		txt("FIELD CLEAR!", OX + COLS * CELL * 0.5, OY + ROWS * CELL * 0.5, 58,
			Color(0.99, 0.92, 0.50), 760)
	elif state == "boom":
		txt("SNAP!", OX + COLS * CELL * 0.5, OY + ROWS * CELL * 0.5, 64,
			Color(1.0, 0.45, 0.32), 760)
	var pill := Rect2(190, H - 58, 900, 46)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.06, 0.14, 0.16, 0.96), 14)
		txt(msg, 640, H - 27, 26, Color.WHITE, 880)
	else:
		rr(pill, Color(0, 0, 0, 0.42), 14)
		txt("A number counts every trap touching that tile, corners included.",
			640, H - 27, 26, Color(1, 1, 1, 0.95), 880)

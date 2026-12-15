extends "res://scripts/game_base.gd"
## Moon Cheese Mine — portrait 720x1280. Dig through the moon's cheese,
## grab gems (deeper = richer), mind the cracked cells, and get back to
## the surface hatch before your oxygen runs out. 5 shifts.

var level: int = 1
var fails: int = 0
var quota: int = 4
var banked: int = 0
var carried: int = 0
var carried_value: int = 0
var oxygen: float = 100.0
var shift_t: float = 150.0
var cells: Array = []          # {dug, gem, crack, shade}
var player_col: int = 3
var player_row: int = -1       # -1 = surface hatch
var visual_pos: Vector2 = Vector2.ZERO
var banner_t: float = -1.0
var shake_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []      # {pos, vel, t, col}
var lrng := RandomNumberGenerator.new()

const COLS := 7
const ROWS := 9
const CELL := 86.0
const ORIGIN := Vector2(59, 268)
const HATCH_COL := 3

func meta() -> Dictionary:
	return {"title": "Moon Cheese Mine", "tagline": "Dig deep. Breathe easy. Bank the gems.",
		"howto": ["Tap a neighbouring cell to dig or move.",
			"Collect gems - deeper rows are worth more.",
			"Cracked cheese costs extra oxygen. Watch the bar!",
			"Return to the hatch to bank gems. 5 shifts."],
		"bg": Color(0.08, 0.10, 0.28), "accent": Color(0.99, 0.80, 0.30),
		"accent2": Color(0.45, 0.90, 0.95)}

func start_game() -> void:
	level = 1
	fails = 0
	_load_level()

func _load_level() -> void:
	quota = 3 + level
	banked = 0
	carried = 0
	carried_value = 0
	oxygen = 100.0
	shift_t = 170.0 - float(level) * 10.0
	banner_t = -1.0
	shake_t = 0.0
	particles = []
	player_col = HATCH_COL
	player_row = -1
	visual_pos = hatch_pos()
	lrng.seed = 3300 + level * 811
	cells = []
	for row in range(ROWS):
		for col in range(COLS):
			cells.append({"dug": false, "gem": false, "crack": false,
				"shade": lrng.randf_range(-0.05, 0.05)})
	# scatter gems, richer deeper; guarantee quota + spares
	var gem_spots: Array = []
	for row in range(1, ROWS):
		for col in range(COLS):
			gem_spots.append(row * COLS + col)
	for i in range(gem_spots.size() - 1, 0, -1):
		var j: int = lrng.randi_range(0, i)
		var tmp: int = gem_spots[i]
		gem_spots[i] = gem_spots[j]
		gem_spots[j] = tmp
	var gem_count: int = quota + 6
	for i in range(mini(gem_count, gem_spots.size())):
		var idx: int = gem_spots[i]
		var c: Dictionary = cells[idx]
		c["gem"] = true
		cells[idx] = c
	# cracked cells: visible warning, never in the top row
	var crack_chance: float = 0.10 + float(level) * 0.02
	for row in range(1, ROWS):
		for col in range(COLS):
			if lrng.randf() < crack_chance:
				var c: Dictionary = cells[row * COLS + col]
				c["crack"] = true
				cells[row * COLS + col] = c
	msg = "Shift %d: bank %d gems. Dig below the hatch!" % [level, quota]
	msg_t = 3.4
	_update_hud()

func _update_hud() -> void:
	ctx.set_hud("SHIFT %d/5   GEMS %d/%d   FAILS %d/3" % [level, banked, quota, fails])

func cell_rect(col: int, row: int) -> Rect2:
	return Rect2(ORIGIN + Vector2(col * CELL, row * CELL), Vector2(CELL - 5, CELL - 5))

func cell_center(col: int, row: int) -> Vector2:
	return cell_rect(col, row).get_center()

func hatch_pos() -> Vector2:
	return Vector2(ORIGIN.x + HATCH_COL * CELL + CELL * 0.5 - 2.0, ORIGIN.y - 44.0)

func player_target_pos() -> Vector2:
	if player_row < 0:
		return hatch_pos()
	return cell_center(player_col, player_row)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-140, 140),
			rng.randf_range(-200, -30)), "t": 0.0, "col": col})

func try_move(col: int, row: int) -> bool:
	if banner_t >= 0.0:
		return false
	var dist: int = absi(col - player_col) + absi(row - player_row)
	if dist != 1:
		return false
	if row == -1:
		if col != HATCH_COL:
			return false
		# back at the surface: bank everything, refill oxygen
		player_col = col
		player_row = -1
		oxygen = 100.0
		ctx.sfx("power")
		if carried > 0:
			banked += carried
			ctx.add_score(carried_value)
			ctx.sfx("coin")
			_burst(hatch_pos(), Color(0.45, 0.95, 0.95), 12)
			msg = "Banked %d gems! +%d  (%d/%d)" % [carried, carried_value, banked, quota]
			carried = 0
			carried_value = 0
			msg_t = 2.6
			_update_hud()
			if banked >= quota:
				_level_done()
		else:
			msg = "Oxygen refilled. Dive back in!"
			msg_t = 1.8
		return true
	if col < 0 or col >= COLS or row < 0 or row >= ROWS:
		return false
	var idx: int = row * COLS + col
	var c: Dictionary = cells[idx]
	var dug: bool = c["dug"]
	var cost: float = 1.0
	if not dug:
		cost = 3.5 + float(row) * 0.55
		if bool(c["crack"]):
			cost += 6.0
			shake_t = 0.45
			ctx.sfx("hurt")
			msg = "Cracked cheese! Extra oxygen lost!"
			msg_t = 2.2
		c["dug"] = true
		ctx.sfx("hit", rng.randf_range(0.8, 1.1))
		_burst(cell_center(col, row), Color(0.99, 0.82, 0.35), 6)
		if bool(c["gem"]):
			c["gem"] = false
			carried += 1
			var value: int = 50 + row * 30
			carried_value += value
			ctx.sfx("coin", 1.15)
			_burst(cell_center(col, row), Color(0.45, 0.95, 0.95), 10)
			msg = "Gem! Worth %d - carry it to the hatch." % value
			msg_t = 2.2
		cells[idx] = c
	else:
		ctx.sfx("tap", 0.9)
	player_col = col
	player_row = row
	oxygen -= cost
	if oxygen <= 0.0:
		_rescue()
	elif oxygen < 26.0 and msg_t <= 0.0:
		msg = "Oxygen low! Head back to the hatch!"
		msg_t = 2.0
		ctx.sfx("bad")
	return true

func _rescue() -> void:
	fails += 1
	carried = 0
	carried_value = 0
	player_col = HATCH_COL
	player_row = -1
	oxygen = 100.0
	shake_t = 0.6
	ctx.sfx("lose")
	_update_hud()
	if fails >= 3:
		ctx.end_game(false, "RESCUED TOO MANY TIMES!")
	else:
		msg = "Out of oxygen! Rescue drone saved you (%d/3)." % fails
		msg_t = 3.0

func _level_done() -> void:
	var bonus: int = 300 + level * 150 + int(shift_t) * 2
	ctx.add_score(bonus)
	ctx.sfx("win")
	banner_t = 1.9
	msg = "Shift complete! Bonus +%d" % bonus
	msg_t = 1.9

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if shake_t > 0.0:
		shake_t -= delta
	visual_pos = visual_pos.lerp(player_target_pos(), minf(1.0, delta * 9.0))
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 480.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.8:
			kept.append(d)
	particles = kept
	if banner_t >= 0.0:
		banner_t -= delta
		if banner_t < 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "MOON CHEESE TYCOON!")
			else:
				_load_level()
		return
	shift_t -= delta
	if shift_t <= 0.0:
		if banked >= quota:
			_level_done()
		else:
			ctx.end_game(false, "SHIFT OVER - QUOTA MISSED")

func handle_input(event: InputEvent) -> void:
	if not is_press(event):
		return
	var p: Vector2 = press_pos(event)
	# hatch tap
	if Rect2(hatch_pos() - Vector2(52, 40), Vector2(104, 80)).has_point(p):
		try_move(HATCH_COL, -1)
		return
	for row in range(ROWS):
		for col in range(COLS):
			if cell_rect(col, row).has_point(p):
				if not try_move(col, row):
					msg = "Tap a cell right next to you."
					msg_t = 1.5
					ctx.sfx("ui")
				return

func smoke_exercise() -> Dictionary:
	# dig straight down from the hatch and verify we moved + spent oxygen
	player_col = HATCH_COL
	player_row = -1
	oxygen = 100.0
	var moved: bool = try_move(HATCH_COL, 0)
	var ok: bool = moved and player_row == 0 and oxygen < 100.0
	return {"ok": ok, "row": player_row, "oxygen": int(oxygen), "level": level,
		"score": ctx.score}

# --- drawing ---
func _draw_gem(c: Vector2, s: float) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.75, -s * 0.2),
		c + Vector2(s * 0.45, s), c + Vector2(-s * 0.45, s), c + Vector2(-s * 0.75, -s * 0.2)])
	draw_colored_polygon(pts, Color(0.35, 0.92, 0.95))
	var facet := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.4, 0),
		c + Vector2(0, s), c + Vector2(-s * 0.4, 0)])
	draw_colored_polygon(facet, Color(0.70, 0.98, 1.0))
	star(c + Vector2(s * 0.5, -s * 0.7), 8.0 + sin(time * 6.0) * 2.5, Color(1, 1, 1, 0.9))

func _draw_miner(c: Vector2) -> void:
	var bob: float = sin(time * 4.0) * 2.5
	# suit body + backpack
	rr(Rect2(c + Vector2(-19, -6 + bob), Vector2(38, 40)), Color(0.95, 0.55, 0.20), 13)
	rr(Rect2(c + Vector2(-30, -2 + bob), Vector2(13, 32)), Color(0.75, 0.78, 0.85), 6)
	rr(Rect2(c + Vector2(-13, 4 + bob), Vector2(26, 16)), Color(0.98, 0.80, 0.30), 6)
	# legs
	draw_line(c + Vector2(-10, 32 + bob), c + Vector2(-13, 46), Color(0.85, 0.48, 0.18), 11.0, true)
	draw_line(c + Vector2(10, 32 + bob), c + Vector2(13, 46), Color(0.85, 0.48, 0.18), 11.0, true)
	# arm + pickaxe
	var swing_a: float = sin(time * 3.2) * 0.35
	var hand: Vector2 = c + Vector2(24, 8 + bob)
	draw_line(c + Vector2(15, 2 + bob), hand, Color(0.95, 0.55, 0.20), 11.0, true)
	var tip: Vector2 = hand + Vector2(26, -20).rotated(swing_a)
	draw_line(hand, tip, Color(0.55, 0.38, 0.22), 7.0, true)
	draw_arc(tip, 17.0, PI * 0.85 + swing_a, PI * 1.95 + swing_a, 16,
		Color(0.80, 0.83, 0.90), 7.0, true)
	# helmet bubble + face
	circ(c + Vector2(0, -24 + bob), 24, Color(0.75, 0.92, 1.0, 0.45))
	circ(c + Vector2(0, -21 + bob), 15, Color(0.98, 0.80, 0.62))
	circ(c + Vector2(-6, -24 + bob), 3.2, Color(0.16, 0.14, 0.12))
	circ(c + Vector2(6, -24 + bob), 3.2, Color(0.16, 0.14, 0.12))
	draw_arc(c + Vector2(0, -16 + bob), 7.0, PI * 0.15, PI * 0.85, 12,
		Color(0.5, 0.28, 0.2), 3.5, true)
	ring(c + Vector2(0, -24 + bob), 24, Color(0.90, 0.95, 1.0, 0.9), 4.0)
	# carried gems pouch
	if carried > 0:
		circ(c + Vector2(-26, 26 + bob), 13, Color(0.45, 0.30, 0.55))
		txt(str(carried), c.x - 26, c.y + 33 + bob, 22, Color.WHITE, 40)

func _draw() -> void:
	grad_bg(Color(0.10, 0.13, 0.36), Color(0.05, 0.06, 0.20))
	# stars + Earth
	var star_rng := RandomNumberGenerator.new()
	star_rng.seed = 777
	for i in range(70):
		var sx: float = star_rng.randf_range(0.0, W)
		var sy: float = star_rng.randf_range(0.0, 250.0)
		var tw: float = 0.45 + 0.55 * absf(sin(time * 2.0 + float(i)))
		circ(Vector2(sx, sy), star_rng.randf_range(1.5, 3.2), Color(1, 1, 1, tw))
	circ(Vector2(632, 178), 40, Color(0.30, 0.60, 0.95))
	circ(Vector2(618, 164), 15, Color(0.40, 0.85, 0.50))
	circ(Vector2(648, 192), 12, Color(0.40, 0.85, 0.50))
	circ(Vector2(640, 172), 9, Color(1, 1, 1, 0.8))
	ring(Vector2(632, 178), 40, Color(0.65, 0.85, 1.0, 0.7), 3.0)
	# oxygen + shift timer bars
	txt("O2", 56, top_pad + 40, 30, Color(0.65, 0.95, 1.0), 70)
	rr(Rect2(96, top_pad + 14, 330, 32), Color(0, 0, 0, 0.45), 16)
	var o2_col: Color = Color(0.35, 0.85, 0.95) if oxygen > 45.0 else (
		Color(0.98, 0.78, 0.25) if oxygen > 24.0 else Color(0.95, 0.35, 0.30))
	if oxygen > 1.0:
		rr(Rect2(100, top_pad + 18, 322.0 * clampf(oxygen, 0.0, 100.0) / 100.0, 24), o2_col, 12)
	txt("TIME %d" % maxi(0, int(ceil(shift_t))), 520, top_pad + 40, 30, Color.WHITE, 170)
	txt("CARRYING %d gems (%d)" % [carried, carried_value], 212, top_pad + 82, 26,
		Color(0.75, 0.95, 1.0), 400)
	# moon surface + hatch
	rr(Rect2(0, ORIGIN.y - 58, W, 62), Color(0.72, 0.74, 0.82), 0)
	for i in range(7):
		circ(Vector2(52 + i * 104, ORIGIN.y - 26 + (i % 2) * 14), 15, Color(0.60, 0.62, 0.72))
	var hp: Vector2 = hatch_pos()
	rr(Rect2(hp - Vector2(56, 34), Vector2(112, 62)), Color(0.45, 0.50, 0.62), 14)
	rr(Rect2(hp - Vector2(44, 26), Vector2(88, 46)), Color(0.30, 0.85, 0.55), 10)
	ring(hp + Vector2(0, -3), 17, Color(1, 1, 1, 0.9), 5.0)
	draw_line(hp + Vector2(-17, -3), hp + Vector2(17, -3), Color(1, 1, 1, 0.9), 5.0, true)
	txt("HATCH", hp.x, ORIGIN.y - 68, 24, Color(0.65, 1.0, 0.75), 140)
	# cheese grid
	var shake := Vector2.ZERO
	if shake_t > 0.0:
		shake = Vector2(sin(time * 55.0) * 6.0 * shake_t, cos(time * 47.0) * 4.0 * shake_t)
	for row in range(ROWS):
		for col in range(COLS):
			var idx: int = row * COLS + col
			var c: Dictionary = cells[idx]
			var rect: Rect2 = cell_rect(col, row)
			rect.position += shake
			var center: Vector2 = rect.get_center()
			if bool(c["dug"]):
				rr(rect, Color(0.16, 0.12, 0.10), 14)
				rr_outline(rect, Color(0.99, 0.80, 0.30, 0.35), 14, 3)
				circ(center + Vector2(-18, 16), 5, Color(0.35, 0.26, 0.16))
				circ(center + Vector2(20, 20), 4, Color(0.35, 0.26, 0.16))
			else:
				var depth_k: float = float(row) / float(ROWS)
				var base: Color = Color(0.99, 0.80, 0.30).lerp(Color(0.92, 0.58, 0.16), depth_k)
				base = base.lightened(float(c["shade"]))
				rr(rect, base, 14)
				# cheese holes
				var hole_rng := RandomNumberGenerator.new()
				hole_rng.seed = 500 + idx * 37
				for k in range(3):
					var hx: float = hole_rng.randf_range(-26.0, 26.0)
					var hy: float = hole_rng.randf_range(-26.0, 26.0)
					circ(center + Vector2(hx, hy), hole_rng.randf_range(6.0, 11.0),
						base.darkened(0.18))
				if bool(c["gem"]):
					# gem glinting through the cheese so digging is a choice
					_draw_gem(center + Vector2(16, -14), 13.0)
				if bool(c["crack"]):
					var crack_col := Color(0.45, 0.28, 0.10)
					draw_polyline(PackedVector2Array([center + Vector2(-30, -28),
						center + Vector2(-12, -10), center + Vector2(-20, 8),
						center + Vector2(-4, 28)]), crack_col, 4.0, true)
					draw_polyline(PackedVector2Array([center + Vector2(28, -24),
						center + Vector2(12, -6), center + Vector2(22, 14),
						center + Vector2(8, 30)]), crack_col, 4.0, true)
					draw_line(center + Vector2(-12, -10), center + Vector2(12, -6),
						crack_col, 3.5, true)
			# depth value hint on the left edge rows
			if col == 0:
				txt(str(50 + row * 30), rect.position.x + 24, rect.position.y + 24, 18,
					Color(0.45, 0.30, 0.08, 0.85), 52)
	# highlight tappable neighbours
	if banner_t < 0.0:
		var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		for v in dirs:
			var d: Vector2i = v
			var nc: int = player_col + d.x
			var nr: int = player_row + d.y
			var pulse: float = 0.45 + sin(time * 5.0) * 0.25
			if nr == -1 and nc == HATCH_COL:
				rr_outline(Rect2(hp - Vector2(58, 36), Vector2(116, 66)),
					Color(0.55, 1.0, 0.70, pulse + 0.3), 16, 5)
			elif nc >= 0 and nc < COLS and nr >= 0 and nr < ROWS:
				rr_outline(cell_rect(nc, nr).grow(2), Color(1, 1, 1, pulse), 16, 4)
	_draw_miner(visual_pos + shake)
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.8
		star(pos, 10.0 * a + 3.0, Color(col.r, col.g, col.b, a))
	# legend + message pill
	var pill := Rect2(40, H - 108, W - 80, 64)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.08, 0.10, 0.30, 0.94), 20)
		txt(msg, 360, H - 66, 27, Color.WHITE, 630)
	else:
		rr(pill, Color(1, 1, 1, 0.14), 20)
		_draw_gem(Vector2(96, H - 76), 15)
		txt("= gem (deeper pays more)    cracked = extra O2", 392, H - 66, 25,
			Color(1, 1, 1, 0.95), 560)
	if banner_t >= 0.0:
		txt("SHIFT CLEAR!", 360, 620, 64, Color(0.55, 1.0, 0.75), 640)

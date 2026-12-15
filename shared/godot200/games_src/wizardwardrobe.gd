extends "res://scripts/game_base.gd"
## Wizard Wardrobe — portrait 720x1280. A customer order card shows a hat,
## robe and cloak colour plus a magic symbol. Tap the wardrobe rows (or the
## wizard himself) to dress him to match, then ring the bell to submit.
## 5 levels: more colours, more symbols, more orders, less time.

var level: int = 1
var orders_done: int = 0
var quota: int = 3
var time_left: float = 90.0
var streak: int = 0
var best_streak: int = 0
var order: Array = [0, 1, 2, 0]      # hat, robe, cloak colour idx, symbol idx
var sel: Array = [0, 0, 0, 0]        # current selection, same layout
var palette_n: int = 4
var symbol_n: int = 3
var banner_t: float = -1.0
var happy_t: float = 0.0             # wizard celebration timer
var shake_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var lrng := RandomNumberGenerator.new()

const COLOR_NAMES: Array = ["Crimson", "Royal", "Emerald", "Amber", "Violet", "Teal"]
const COLORS: Array = [Color(0.86, 0.24, 0.28), Color(0.26, 0.44, 0.92),
	Color(0.22, 0.74, 0.40), Color(0.96, 0.70, 0.16), Color(0.60, 0.34, 0.88),
	Color(0.16, 0.76, 0.78)]
const SYMBOL_NAMES: Array = ["Star", "Moon", "Sun", "Gem"]
const PART_NAMES: Array = ["HAT", "ROBE", "CLOAK", "SYMBOL"]
const ROW_Y: Array = [452.0, 586.0, 720.0, 854.0]
const BELL := Rect2(190, 992, 340, 92)

func meta() -> Dictionary:
	return {"title": "Wizard Wardrobe", "tagline": "Dress the wizard to order!",
		"howto": ["Read the order card: hat, robe, cloak + symbol.",
			"Tap a wardrobe row to pick that colour or symbol.",
			"Tap the wizard's hat, robe or cloak to cycle it.",
			"Ring the BELL to submit. Clear 5 levels of orders!"],
		"bg": Color(0.14, 0.10, 0.28), "accent": Color(0.98, 0.78, 0.25),
		"accent2": Color(0.62, 0.42, 0.95)}

func start_game() -> void:
	level = 1
	streak = 0
	best_streak = 0
	_load_level()

func _load_level() -> void:
	quota = int([3, 4, 4, 5, 6][level - 1])
	palette_n = int([4, 4, 5, 5, 6][level - 1])
	symbol_n = 3 if level < 3 else 4
	time_left = float([95.0, 90.0, 85.0, 82.0, 80.0][level - 1])
	orders_done = 0
	banner_t = -1.0
	happy_t = 0.0
	shake_t = 0.0
	particles = []
	lrng.seed = 3100 + level * 911
	sel = [0, 0, 0, 0]
	_new_order()
	msg = "Level %d: fill %d outfit orders!" % [level, quota]
	msg_t = 3.0
	_update_hud()

func _update_hud() -> void:
	ctx.set_hud("LEVEL %d/5  ORDERS %d/%d  STREAK %d" % [level, orders_done, quota, streak])

func _new_order() -> void:
	order = [lrng.randi_range(0, palette_n - 1), lrng.randi_range(0, palette_n - 1),
		lrng.randi_range(0, palette_n - 1), lrng.randi_range(0, symbol_n - 1)]
	# never hand the player an already-correct outfit
	var same: bool = true
	for i in range(4):
		var o: int = order[i]
		var s: int = sel[i]
		if o != s:
			same = false
	if same:
		var first: int = order[0]
		order[0] = (first + 1) % palette_n

func correct_count() -> int:
	var n: int = 0
	for i in range(4):
		var o: int = order[i]
		var s: int = sel[i]
		if o == s:
			n += 1
	return n

func set_part(part: int, idx: int) -> void:
	if banner_t >= 0.0:
		return
	sel[part] = idx
	ctx.sfx("pop", 0.9 + float(part) * 0.12)
	_burst(Vector2(528, 300), Color(1.0, 0.90, 0.45), 4)

func cycle_part(part: int) -> void:
	var cur: int = sel[part]
	var n: int = symbol_n if part == 3 else palette_n
	set_part(part, (cur + 1) % n)

func submit() -> bool:
	if banner_t >= 0.0:
		return false
	var correct: int = correct_count()
	if correct == 4:
		streak += 1
		best_streak = maxi(best_streak, streak)
		orders_done += 1
		var pts: int = 200 + int(time_left) + (streak - 1) * 50
		ctx.add_score(pts)
		ctx.sfx("coin")
		ctx.sfx("good")
		happy_t = 1.1
		_burst(Vector2(528, 280), Color(1.0, 0.85, 0.30), 22)
		_burst(Vector2(528, 280), Color(0.62, 0.42, 0.95), 14)
		msg = "Perfect outfit! +%d (streak %d)" % [pts, streak]
		msg_t = 2.2
		_update_hud()
		if orders_done >= quota:
			var bonus: int = 250 + level * 100 + int(time_left) * 2
			ctx.add_score(bonus)
			ctx.sfx("win")
			banner_t = 1.9
			msg = "Wardrobe cleared! Bonus +%d" % bonus
			msg_t = 1.9
		else:
			_new_order()
		return true
	streak = 0
	shake_t = 0.45
	time_left = maxf(0.0, time_left - 5.0)
	ctx.sfx("bad")
	msg = "Not quite: %d of 4 match. -5 seconds!" % correct
	msg_t = 2.2
	_update_hud()
	return false

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-240, 240),
			rng.randf_range(-300, 30)), "t": 0.0, "col": col})

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if happy_t > 0.0:
		happy_t -= delta
	if shake_t > 0.0:
		shake_t -= delta
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 520.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.95:
			kept.append(d)
	particles = kept
	if banner_t >= 0.0:
		banner_t -= delta
		if banner_t < 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "MASTER OF THE WARDROBE!")
			else:
				_load_level()
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		ctx.end_game(false, "THE CUSTOMERS LEFT UN-DRESSED")

func _row_rect(part: int, idx: int) -> Rect2:
	var n: int = symbol_n if part == 3 else palette_n
	var cell_w: float = 560.0 / float(n)
	var y: float = ROW_Y[part]
	return Rect2(140.0 + float(idx) * cell_w, y, cell_w - 12.0, 96.0)

func handle_input(event: InputEvent) -> void:
	if not is_press(event) or banner_t >= 0.0:
		return
	var p: Vector2 = press_pos(event)
	if BELL.has_point(p):
		submit()
		return
	for part in range(4):
		var n: int = symbol_n if part == 3 else palette_n
		for idx in range(n):
			if _row_rect(part, idx).has_point(p):
				set_part(part, idx)
				return
	# tapping the wizard cycles that garment
	if p.distance_to(Vector2(528, 205)) < 78.0:
		cycle_part(0)
	elif p.distance_to(Vector2(528, 330)) < 72.0:
		cycle_part(1)
	elif p.x > 408.0 and p.x < 650.0 and p.y > 250.0 and p.y < 420.0:
		cycle_part(2)
	else:
		ctx.sfx("ui")
		msg = "Tap a row to choose, then ring the bell!"
		msg_t = 1.4

func smoke_exercise() -> Dictionary:
	# dress the wizard exactly as ordered and submit; score must rise
	var before_score: int = ctx.score
	var before_orders: int = orders_done
	for i in range(4):
		var o: int = order[i]
		sel[i] = o
	var ok_submit: bool = submit()
	var ok: bool = ok_submit and ctx.score > before_score and orders_done == before_orders + 1
	return {"ok": ok, "orders": orders_done, "quota": quota, "level": level,
		"score": ctx.score}

# --- drawing ---
func _draw_symbol(idx: int, p: Vector2, r: float, col: Color) -> void:
	match idx:
		0:
			star(p, r, col)
		1:
			circ(p, r * 0.92, col)
			circ(p + Vector2(r * 0.45, -r * 0.25), r * 0.78, Color(0.16, 0.12, 0.32))
		2:
			circ(p, r * 0.58, col)
			for i in range(8):
				var ang: float = float(i) * TAU / 8.0
				var dir := Vector2(cos(ang), sin(ang))
				draw_line(p + dir * r * 0.72, p + dir * r * 1.05, col, 5.0, true)
		3:
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r),
				p + Vector2(r * 0.78, -r * 0.15), p + Vector2(0, r),
				p + Vector2(-r * 0.78, -r * 0.15)]), col)
			draw_line(p + Vector2(-r * 0.78, -r * 0.15), p + Vector2(r * 0.78, -r * 0.15),
				Color(1, 1, 1, 0.65), 3.0, true)

func _draw_wizard(cx: float, base_y: float, s: float, outfit: Array, face: bool) -> void:
	var hat_i: int = outfit[0]
	var robe_i: int = outfit[1]
	var cloak_i: int = outfit[2]
	var sym_i: int = outfit[3]
	var hat_col: Color = COLORS[hat_i]
	var robe_col: Color = COLORS[robe_i]
	var cloak_col: Color = COLORS[cloak_i]
	var bounce: float = 0.0
	if face and happy_t > 0.0:
		bounce = -absf(sin(time * 14.0)) * 14.0
	var shake_x: float = sin(time * 55.0) * 7.0 * shake_t if face else 0.0
	var c := Vector2(cx + shake_x, base_y + bounce)
	# cloak behind everything
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-62, -118) * s, c + Vector2(62, -118) * s,
		c + Vector2(96, 62) * s, c + Vector2(-96, 62) * s]), cloak_col.darkened(0.08))
	# robe
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-40, -122) * s, c + Vector2(40, -122) * s,
		c + Vector2(66, 62) * s, c + Vector2(-66, 62) * s]), robe_col)
	# belt + symbol on chest
	rr(Rect2(c + Vector2(-46, -34) * s, Vector2(92, 15) * s), Color(0.30, 0.20, 0.12), 6)
	rr(Rect2(c + Vector2(-11, -36) * s, Vector2(22, 19) * s), Color(0.98, 0.80, 0.25), 4)
	_draw_symbol(sym_i, c + Vector2(0, -78) * s, 27.0 * s, Color(1.0, 0.92, 0.55))
	# arms + wand
	draw_line(c + Vector2(-42, -104) * s, c + Vector2(-82, -52) * s, robe_col.darkened(0.15), 20.0 * s, true)
	var wand_tip: Vector2 = c + Vector2(104, -140) * s
	draw_line(c + Vector2(42, -104) * s, c + Vector2(78, -92) * s, robe_col.darkened(0.15), 20.0 * s, true)
	draw_line(c + Vector2(72, -88) * s, wand_tip, Color(0.42, 0.28, 0.16), 7.0 * s, true)
	star(wand_tip, 17.0 * s, Color(1.0, 0.86, 0.30), sin(time * 3.0) * 0.4)
	# head, beard, face
	circ(c + Vector2(0, -152) * s, 40.0 * s, Color(0.98, 0.80, 0.64))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-34, -138) * s, c + Vector2(34, -138) * s,
		c + Vector2(0, -58) * s]), Color(0.94, 0.94, 0.97))
	circ(c + Vector2(-14, -158) * s, 5.0 * s, Color(0.16, 0.14, 0.20))
	circ(c + Vector2(14, -158) * s, 5.0 * s, Color(0.16, 0.14, 0.20))
	circ(c + Vector2(-25, -142) * s, 8.0 * s, Color(0.98, 0.62, 0.58, 0.55))
	circ(c + Vector2(25, -142) * s, 8.0 * s, Color(0.98, 0.62, 0.58, 0.55))
	if face and happy_t > 0.0:
		draw_arc(c + Vector2(0, -140) * s, 13.0 * s, 0.15 * PI, 0.85 * PI, 20,
			Color(0.45, 0.25, 0.20), 4.0 * s, true)
	# hat: floppy cone + brim + symbol badge
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-46, -178) * s, c + Vector2(46, -178) * s,
		c + Vector2(30, -258) * s, c + Vector2(66, -286) * s,
		c + Vector2(8, -292) * s]), hat_col)
	rr(Rect2(c + Vector2(-72, -188) * s, Vector2(144, 20) * s), hat_col.darkened(0.18), 10)
	_draw_symbol(sym_i, c + Vector2(2, -224) * s, 17.0 * s, Color(1.0, 0.92, 0.55))

func _draw() -> void:
	grad_bg(Color(0.20, 0.14, 0.42), Color(0.10, 0.07, 0.24))
	# twinkling stars + hanging lanterns
	for i in range(36):
		var sx: float = fmod(float(i * 173 + 41), W)
		var sy: float = top_pad + fmod(float(i * 97 + 13), 300.0)
		var tw: float = 0.35 + 0.65 * absf(sin(time * 2.0 + float(i) * 1.7))
		star(Vector2(sx, sy), 6.0, Color(1, 1, 1, 0.5 * tw))
	for lx in [70.0, 650.0]:
		draw_line(Vector2(lx, top_pad), Vector2(lx, top_pad + 46), Color(0, 0, 0, 0.5), 4.0)
		circ(Vector2(lx, top_pad + 66), 30, Color(1.0, 0.80, 0.35, 0.22))
		circ(Vector2(lx, top_pad + 66), 17, Color(1.0, 0.84, 0.42))
	# floor rug
	rr(Rect2(60, 404, 600, 30), Color(0.45, 0.18, 0.38), 15)
	rr(Rect2(90, 410, 540, 18), Color(0.62, 0.26, 0.48), 9)
	# order card
	var card := Rect2(24, top_pad + 16, 296, 272)
	rr(card.grow(4), Color(0, 0, 0, 0.30), 20)
	rr(card, Color(0.98, 0.94, 0.84), 18)
	rr(Rect2(card.position, Vector2(card.size.x, 48)), Color(0.62, 0.42, 0.95), 18)
	txt("ORDER CARD", card.get_center().x, card.position.y + 34, 30, Color.WHITE, 290)
	_draw_wizard(card.get_center().x - 62, card.position.y + 236, 0.52, order, false)
	var labels: Array = ["Hat", "Robe", "Cloak", "Mark"]
	for i in range(4):
		var oi: int = order[i]
		var name_s: String = SYMBOL_NAMES[oi] if i == 3 else COLOR_NAMES[oi]
		var ly: float = card.position.y + 92.0 + float(i) * 46.0
		txt_left(labels[i] + ":", card.position.x + 158, ly, 25, Color(0.30, 0.24, 0.42))
		if i < 3:
			var col: Color = COLORS[oi]
			circ(Vector2(card.position.x + 176, ly + 20), 13, col)
			ring(Vector2(card.position.x + 176, ly + 20), 13, Color(0.30, 0.24, 0.42), 3.0)
		else:
			_draw_symbol(oi, Vector2(card.position.x + 176, ly + 20), 15.0, Color(0.62, 0.42, 0.95))
		txt_left(name_s, card.position.x + 198, ly + 28, 24, Color(0.30, 0.24, 0.42))
	# the wizard on his rug
	circ(Vector2(528, 408), 86, Color(0, 0, 0, 0.25))
	_draw_wizard(528, 348, 1.0, sel, true)
	txt("YOUR WIZARD", 528, top_pad + 40, 26, Color(1, 1, 1, 0.9), 300)
	# wardrobe rows
	for part in range(4):
		var y: float = ROW_Y[part]
		var part_name: String = PART_NAMES[part]
		txt(part_name, 70, y + 60, 28, Color(1, 1, 1, 0.92), 128)
		var n: int = symbol_n if part == 3 else palette_n
		for idx in range(n):
			var rect: Rect2 = _row_rect(part, idx)
			var cur: int = sel[part]
			var chosen: bool = cur == idx
			rr(rect.grow(3), Color(0, 0, 0, 0.30), 18)
			if part < 3:
				var col: Color = COLORS[idx]
				rr(rect, col, 16)
				rr(Rect2(rect.position, Vector2(rect.size.x, 26)), col.lightened(0.22), 16)
				if part == 0:
					draw_colored_polygon(PackedVector2Array([
						rect.get_center() + Vector2(-24, 22), rect.get_center() + Vector2(24, 22),
						rect.get_center() + Vector2(6, -26)]), Color(1, 1, 1, 0.85))
				elif part == 1:
					draw_colored_polygon(PackedVector2Array([
						rect.get_center() + Vector2(-14, -26), rect.get_center() + Vector2(14, -26),
						rect.get_center() + Vector2(24, 26), rect.get_center() + Vector2(-24, 26)]),
						Color(1, 1, 1, 0.85))
				else:
					draw_colored_polygon(PackedVector2Array([
						rect.get_center() + Vector2(-20, -24), rect.get_center() + Vector2(20, -24),
						rect.get_center() + Vector2(28, 26), rect.get_center() + Vector2(-28, 26)]),
						Color(1, 1, 1, 0.55))
			else:
				rr(rect, Color(0.24, 0.18, 0.46), 16)
				_draw_symbol(idx, rect.get_center(), 30.0, Color(1.0, 0.88, 0.40))
			if chosen:
				rr_outline(rect.grow(5), Color(1.0, 0.86, 0.30), 20, 6)
				circ(rect.position + Vector2(rect.size.x - 6, 6), 17, Color(0.35, 0.85, 0.45))
				txt("✓", rect.position.x + rect.size.x - 6, rect.position.y + 15, 26, Color.WHITE, 40)
	# timer strip above the bell
	var tfrac: float = clampf(time_left / 95.0, 0.0, 1.0)
	rr(Rect2(60, 966, 600, 16), Color(0, 0, 0, 0.45), 8)
	var tcol: Color = Color(0.95, 0.35, 0.30) if time_left < 15.0 else Color(0.45, 0.90, 0.55)
	rr(Rect2(60, 966, 600.0 * tfrac, 16), tcol, 8)
	txt("%ds" % int(ceil(time_left)), 360, 960, 26, Color.WHITE, 160)
	# bell button
	var pulse: float = 1.0 + sin(time * 4.0) * 0.02
	var bell: Rect2 = BELL.grow((pulse - 1.0) * 200.0)
	rr(bell.grow(4), Color(0, 0, 0, 0.35), 26)
	rr(bell, Color(0.98, 0.78, 0.25), 24)
	circ(bell.get_center() + Vector2(-118, -4), 24, Color(0.85, 0.60, 0.12))
	rr(Rect2(bell.get_center() + Vector2(-142, 12), Vector2(48, 12)), Color(0.85, 0.60, 0.12), 6)
	txt("RING THE BELL!", bell.get_center().x + 26, bell.get_center().y + 15, 38,
		Color(0.24, 0.16, 0.04), 300)
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.95
		star(pos, 11.0 * a + 3.0, Color(col.r, col.g, col.b, a), float(d["t"]) * 3.0)
	# message pill
	var pill := Rect2(40, 1112, 640, 62)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.16, 0.10, 0.34, 0.94), 20)
		txt(msg, 360, 1152, 29, Color.WHITE, 620)
	else:
		rr(pill, Color(0, 0, 0, 0.38), 20)
		txt("Match all 4: hat, robe, cloak, symbol!", 360, 1152, 28,
			Color(1, 1, 1, 0.95), 620)
	if banner_t >= 0.0:
		txt("LEVEL CLEAR!", 360, 700, 66, Color(0.55, 1.0, 0.60), 660)

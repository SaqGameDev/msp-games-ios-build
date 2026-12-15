extends "res://scripts/game_base.gd"
## Mushroom Market — plant spores, harvest at peak glow, sell into the ticker.

const PLOT_COST := 10
const DAY_TIME := 150.0
const PEAK_START := 12.0
const PEAK_END := 20.0
const WILT_AT := 34.0
const CAP_COLORS := [Color(0.92, 0.32, 0.30), Color(0.62, 0.38, 0.95),
	Color(0.25, 0.75, 0.85), Color(0.98, 0.55, 0.25), Color(0.95, 0.45, 0.70)]

var day: int = 1
var coins: int = 100
var earnings: int = 0
var target: int = 320
var day_left: float = DAY_TIME
var price: float = 18.0
var prev_price: float = 18.0
var price_t: float = 0.0
var price_hist: Array = []
var plots: Array = []  # {age: float (-1 empty), golden: bool, cap: int}
var basket_count: int = 0
var basket_grade: float = 0.0
var basket_peak: int = 0
var particles: Array = []
var floaters: Array = []
var banner: String = ""
var banner_t: float = 0.0
var ended: bool = false

func meta() -> Dictionary:
	return {"title": "Mushroom Market", "tagline": "Grow glowing. Sell high.",
		"howto": ["Tap an empty plot to plant spores for 10 coins.",
			"Mushrooms grow: small, then PEAK glowing, then overripe.",
			"Tap to harvest. Peak grade pays best - golden pays triple!",
			"Watch the price ticker and tap SELL before the day ends."],
		"bg": Color(0.10, 0.20, 0.14), "accent": Color(0.98, 0.55, 0.30), "accent2": Color(0.55, 0.95, 0.55)}

func _ensure_plots() -> void:
	if plots.size() == 9:
		return
	plots.clear()
	for i in range(9):
		plots.append({"age": -1.0, "golden": false, "cap": i % CAP_COLORS.size()})

func plot_rect(i: int) -> Rect2:
	var cell := (W - 84.0 - 28.0) / 3.0
	var col := i % 3
	var row := i / 3
	return Rect2(42.0 + col * (cell + 14.0), top_pad + 222.0 + row * 214.0, cell, 200.0)

func sell_rect() -> Rect2:
	return Rect2(W * 0.52, top_pad + 884.0, W * 0.42, 108.0)

func basket_value() -> int:
	return int(round(price * basket_grade))

func start_game() -> void:
	day = 1
	coins = 100
	earnings = 0
	target = 320
	day_left = DAY_TIME
	price = 18.0
	prev_price = 18.0
	price_t = 0.0
	price_hist.clear()
	for i in range(18):
		price_hist.append(18.0 + sin(i * 0.7) * 2.0)
	plots.clear()
	_ensure_plots()
	basket_count = 0
	basket_grade = 0.0
	basket_peak = 0
	particles.clear()
	floaters.clear()
	banner = "DAY 1 - EARN %d COINS!" % target
	banner_t = 2.4
	ended = false
	ctx.set_hud("DAY 1")

func plant_plot(i: int) -> bool:
	_ensure_plots()
	var p: Dictionary = plots[i]
	if p.age >= 0.0 or coins < PLOT_COST or ended:
		return false
	coins -= PLOT_COST
	p.age = 0.0
	p.golden = rng.randf() < 0.09
	p.cap = rng.randi_range(0, CAP_COLORS.size() - 1)
	plots[i] = p
	ctx.sfx("pop", 1.15)
	_burst(plot_rect(i).get_center() + Vector2(0, 34), Color(0.65, 0.90, 0.45), 7)
	return true

func grade_for(age: float, golden: bool) -> float:
	if age >= PEAK_START and age < PEAK_END:
		return 3.0 if golden else 1.0
	if age >= PEAK_END:
		return 1.2 if golden else 0.55
	return 0.45

func harvest_plot(i: int) -> bool:
	_ensure_plots()
	var p: Dictionary = plots[i]
	if p.age < 3.0 or ended:
		return false
	var g := grade_for(p.age, p.golden)
	var peak: bool = p.age >= PEAK_START and p.age < PEAK_END
	basket_count += 1
	basket_grade += g
	if peak:
		basket_peak += 1
		ctx.add_score(10)
	var c := plot_rect(i).get_center()
	var label := "PEAK!" if peak else ("OVER" if p.age >= PEAK_END else "YOUNG")
	if p.golden and peak:
		label = "GOLDEN x3!"
	_add_floater(c + Vector2(0, -70), label,
		Color(1.0, 0.85, 0.30) if peak else Color(0.85, 0.85, 0.80))
	_burst(c, Color(1.0, 0.85, 0.35) if peak else Color(0.80, 0.75, 0.65), 12 if peak else 6)
	ctx.sfx("good" if peak else "tap", 1.25 if peak else 0.95)
	p.age = -1.0
	p.golden = false
	plots[i] = p
	return true

func sell_basket() -> int:
	if basket_count <= 0 or ended:
		return 0
	var gain := maxi(1, basket_value())
	coins += gain
	earnings += gain
	ctx.add_score(gain)
	ctx.sfx("coin", 1.1)
	_add_floater(Vector2(W * 0.73, top_pad + 850.0), "+%d" % gain, Color(1.0, 0.88, 0.35))
	_burst(sell_rect().get_center(), Color(1.0, 0.85, 0.30), 16)
	basket_count = 0
	basket_grade = 0.0
	basket_peak = 0
	if earnings >= target:
		_win_day()
	return gain

func _win_day() -> void:
	if day >= 5:
		ended = true
		ctx.sfx("win")
		ctx.end_game(true, "MARKET MASTER!")
		return
	day += 1
	earnings = 0
	target = 320 + (day - 1) * 220
	day_left = DAY_TIME
	coins += 50
	banner = "DAY %d - EARN %d! +50 BONUS" % [day, target]
	banner_t = 2.8
	ctx.sfx("win")
	ctx.set_hud("DAY %d" % day)

func _burst(pos: Vector2, col: Color, n: int) -> void:
	for k in range(n):
		particles.append({"pos": pos, "vel": Vector2(rng.randf_range(-130, 130), rng.randf_range(-220, -40)),
			"life": rng.randf_range(0.4, 0.8), "color": col})

func _add_floater(pos: Vector2, s: String, col: Color) -> void:
	floaters.append({"pos": pos, "text": s, "life": 1.15, "color": col})

func process_game(delta: float) -> void:
	super.process_game(delta)
	if ended:
		return
	_ensure_plots()
	day_left -= delta
	banner_t = maxf(0.0, banner_t - delta)
	# price ticker: mean-reverting random walk
	price_t -= delta
	if price_t <= 0.0:
		price_t = 1.1
		prev_price = price
		var shock := 0.0
		if rng.randf() < 0.07:
			shock = rng.randf_range(-6.0, 7.0)
		price = clampf(price + (18.0 - price) * 0.05 + rng.randf_range(-3.0, 3.0) + shock, 8.0, 36.0)
		price_hist.append(price)
		while price_hist.size() > 36:
			price_hist.remove_at(0)
	# growth / wilting
	for i in range(9):
		var p: Dictionary = plots[i]
		if p.age >= 0.0:
			p.age += delta
			if p.age >= WILT_AT:
				p.age = -1.0
				p.golden = false
				_add_floater(plot_rect(i).get_center() + Vector2(0, -60), "WILTED", Color(0.75, 0.70, 0.65))
				ctx.sfx("bad", 0.8)
			plots[i] = p
	# never soft-lock: broke, empty basket, nothing growing -> seed loan
	if coins < PLOT_COST and basket_count == 0:
		var growing := false
		for p in plots:
			if p.age >= 0.0:
				growing = true
		if not growing:
			coins += 50
			banner = "SEED LOAN +50 - KEEP GROWING!"
			banner_t = 2.4
			ctx.sfx("power")
	for i in range(particles.size() - 1, -1, -1):
		var pt: Dictionary = particles[i]
		pt.life -= delta
		pt.pos += pt.vel * delta
		pt.vel.y += 560.0 * delta
		if pt.life <= 0.0:
			particles.remove_at(i)
		else:
			particles[i] = pt
	for i in range(floaters.size() - 1, -1, -1):
		var f: Dictionary = floaters[i]
		f.life -= delta
		f.pos.y -= 52.0 * delta
		if f.life <= 0.0:
			floaters.remove_at(i)
		else:
			floaters[i] = f
	if day_left <= 0.0:
		ended = true
		ctx.sfx("lose")
		ctx.end_game(false, "MARKET CLOSED")

func handle_input(event: InputEvent) -> void:
	if not is_press(event) or ended:
		return
	var pos := press_pos(event)
	if sell_rect().has_point(pos):
		if sell_basket() == 0:
			ctx.sfx("bad", 0.9)
			_add_floater(sell_rect().get_center() + Vector2(0, -76), "BASKET EMPTY", Color(1.0, 0.6, 0.5))
		return
	for i in range(9):
		if plot_rect(i).has_point(pos):
			var p: Dictionary = plots[i]
			if p.age < 0.0:
				if not plant_plot(i):
					ctx.sfx("bad", 0.9)
					_add_floater(plot_rect(i).get_center() + Vector2(0, -70), "NEED 10", Color(1.0, 0.6, 0.5))
			elif not harvest_plot(i):
				ctx.sfx("tap", 0.8)
				_add_floater(plot_rect(i).get_center() + Vector2(0, -70), "TOO SMALL", Color(0.9, 0.9, 0.85))
			return

func smoke_exercise() -> Dictionary:
	_ensure_plots()
	ended = false
	coins = maxi(coins, 100)
	basket_count = 0
	basket_grade = 0.0
	basket_peak = 0
	var p: Dictionary = plots[0]
	p.age = -1.0
	p.golden = false
	plots[0] = p
	if not plant_plot(0):
		return {"ok": false, "reason": "plant failed"}
	p = plots[0]
	p.age = PEAK_START + 1.0
	plots[0] = p
	if not harvest_plot(0) or basket_count != 1:
		return {"ok": false, "reason": "harvest failed"}
	var before := coins
	var gain := sell_basket()
	return {"ok": gain > 0 and coins > before and basket_count == 0, "gain": gain, "coins": coins}

func _mushroom(center: Vector2, age: float, golden: bool, cap_idx: int) -> void:
	var grow := clampf(age / PEAK_START, 0.18, 1.0)
	if age >= PEAK_END:
		grow = 1.0
	var cap_w := 118.0 * grow
	var cap_h := 62.0 * grow
	var stem_h := 78.0 * grow
	var base := center + Vector2(0, 62)
	var peak: bool = age >= PEAK_START and age < PEAK_END
	var over: bool = age >= PEAK_END
	if peak:
		var pulse := 0.5 + 0.5 * sin(time * 6.0 + center.x * 0.02)
		circ(base + Vector2(0, -stem_h * 0.7), cap_w * (0.85 + pulse * 0.18),
			Color(1.0, 0.88, 0.35, 0.16 + pulse * 0.14))
		ring(base + Vector2(0, -stem_h * 0.7), cap_w * 0.92, Color(1.0, 0.88, 0.35, 0.55))
	# stem
	var stem_col := Color(0.92, 0.86, 0.74) if not over else Color(0.72, 0.68, 0.58)
	rr(Rect2(base.x - cap_w * 0.20, base.y - stem_h, cap_w * 0.40, stem_h), stem_col, int(cap_w * 0.16))
	# cap (semicircle dome, droops when overripe)
	var cap_col: Color = Color(1.0, 0.78, 0.18) if golden else CAP_COLORS[cap_idx % CAP_COLORS.size()]
	if over and not golden:
		cap_col = cap_col.darkened(0.35)
	var cap_c := base + Vector2(0, -stem_h)
	var pts := PackedVector2Array()
	for k in range(17):
		var a := PI + PI * float(k) / 16.0
		var droop := 14.0 * grow if over else 0.0
		pts.append(cap_c + Vector2(cos(a) * cap_w * 0.5, sin(a) * cap_h + droop * absf(cos(a))))
	draw_colored_polygon(pts, cap_col)
	rr(Rect2(cap_c.x - cap_w * 0.5, cap_c.y - 5, cap_w, 12), cap_col.darkened(0.18), 6)
	# spots
	for off in [Vector2(-0.28, -0.55), Vector2(0.05, -0.82), Vector2(0.30, -0.45)]:
		circ(cap_c + Vector2(off.x * cap_w, off.y * cap_h), cap_w * 0.085, Color(1, 1, 1, 0.85))
	# face
	if grow > 0.45:
		var ey := base.y - stem_h * 0.55
		circ(Vector2(base.x - cap_w * 0.11, ey), 5.5, Color(0.16, 0.12, 0.10))
		circ(Vector2(base.x + cap_w * 0.11, ey), 5.5, Color(0.16, 0.12, 0.10))
		if peak:
			star(cap_c + Vector2(cap_w * 0.42, -cap_h * 0.9), 13.0, Color(1.0, 0.90, 0.40), time * 1.5)

func _draw() -> void:
	grad_bg(Color(0.09, 0.22, 0.15), Color(0.16, 0.32, 0.18))
	_ensure_plots()
	# --- price ticker panel ---
	var panel := Rect2(36, top_pad + 10, W - 72, 128)
	rr(panel, Color(0.05, 0.10, 0.09, 0.92), 22)
	rr_outline(panel, Color(0.55, 0.95, 0.55, 0.5), 22, 3)
	txt_left("MUSHROOM PRICE", panel.position.x + 24, panel.position.y + 40, 27, Color(0.75, 0.95, 0.80))
	var up := price >= prev_price
	var tri := Vector2(panel.position.x + 252, panel.position.y + 30)
	if up:
		draw_colored_polygon(PackedVector2Array([tri + Vector2(0, -13), tri + Vector2(13, 10), tri + Vector2(-13, 10)]),
			Color(0.45, 0.95, 0.50))
	else:
		draw_colored_polygon(PackedVector2Array([tri + Vector2(0, 13), tri + Vector2(13, -10), tri + Vector2(-13, -10)]),
			Color(0.98, 0.45, 0.40))
	txt("%d" % int(round(price)), W - 110, panel.position.y + 58, 62,
		Color(0.45, 0.95, 0.50) if up else Color(0.98, 0.50, 0.45))
	txt("coins each", W - 110, panel.position.y + 92, 24, Color(0.80, 0.85, 0.80))
	# graph
	var gx := panel.position.x + 24.0
	var gw := W - 72.0 - 190.0
	var gy := panel.position.y + 52.0
	var gh := 60.0
	for k in range(3):
		var yy := gy + gh * float(k) / 2.0
		draw_line(Vector2(gx, yy), Vector2(gx + gw, yy), Color(1, 1, 1, 0.10), 2.0)
	if price_hist.size() >= 2:
		var prev_pt := Vector2.ZERO
		for i in range(price_hist.size()):
			var fx := gx + gw * float(i) / float(price_hist.size() - 1)
			var fy := gy + gh - clampf((float(price_hist[i]) - 8.0) / 28.0, 0.0, 1.0) * gh
			var pt := Vector2(fx, fy)
			if i > 0:
				draw_line(prev_pt, pt, Color(0.55, 0.98, 0.60), 4.0, true)
			prev_pt = pt
		circ(prev_pt, 7, Color(0.85, 1.0, 0.85))
	# --- stats + day timer ---
	var sy := top_pad + 178.0
	txt_left("COINS %d" % coins, 42, sy, 34, Color(1.0, 0.88, 0.40))
	txt("DAY %d  EARN %d/%d" % [day, earnings, target], W * 0.58, sy, 32, Color.WHITE)
	var secs := maxi(0, int(ceil(day_left)))
	txt("%d:%02d" % [secs / 60, secs % 60], W - 76, sy, 34,
		Color(1.0, 0.45, 0.40) if day_left < 20.0 else Color(0.85, 0.95, 0.90))
	rr(Rect2(42, sy + 14, W - 84, 16), Color(0, 0, 0, 0.40), 8)
	rr(Rect2(42, sy + 14, (W - 84) * clampf(day_left / DAY_TIME, 0.0, 1.0), 16),
		Color(1.0, 0.45, 0.40) if day_left < 20.0 else Color(0.55, 0.95, 0.55), 8)
	# --- plots ---
	for i in range(9):
		var r := plot_rect(i)
		var p: Dictionary = plots[i]
		rr(r, Color(0.34, 0.23, 0.14), 24)
		rr(Rect2(r.position + Vector2(8, 8), r.size - Vector2(16, 16)), Color(0.42, 0.29, 0.17), 19)
		for k in range(3):
			var fy := r.position.y + 52.0 + k * 52.0
			draw_line(Vector2(r.position.x + 22, fy), Vector2(r.position.x + r.size.x - 22, fy),
				Color(0.30, 0.20, 0.12, 0.8), 7.0, true)
		var c := r.get_center()
		if p.age < 0.0:
			var pulse := 0.6 + 0.4 * sin(time * 3.0 + i)
			circ(c + Vector2(0, -16), 30, Color(0.55, 0.95, 0.55, 0.20 * pulse + 0.12))
			txt("+", c.x, c.y + 2, 56, Color(0.75, 1.0, 0.75, 0.55 + 0.4 * pulse))
			txt("PLANT 10", c.x, c.y + 56, 28, Color(1, 1, 1, 0.85))
		else:
			_mushroom(c, p.age, p.golden, p.cap)
			# stage label + growth bar
			var label := "GROWING"
			var lcol := Color(0.85, 0.95, 0.85)
			if p.age >= PEAK_END:
				label = "OVERRIPE"
				lcol = Color(1.0, 0.65, 0.45)
			elif p.age >= PEAK_START:
				label = "PEAK - TAP!"
				lcol = Color(1.0, 0.90, 0.40)
			elif p.age < 3.0:
				label = "SPROUT"
			txt(label, c.x, r.position.y + 34, 27, lcol)
			var bw := r.size.x - 36.0
			rr(Rect2(r.position.x + 18, r.position.y + r.size.y - 24, bw, 11), Color(0, 0, 0, 0.45), 5)
			var frac := clampf(p.age / PEAK_END, 0.0, 1.0)
			rr(Rect2(r.position.x + 18, r.position.y + r.size.y - 24, bw * frac, 11),
				Color(1.0, 0.88, 0.35) if p.age >= PEAK_START else Color(0.55, 0.95, 0.55), 5)
			# peak zone marker on the bar
			var mx := r.position.x + 18 + bw * (PEAK_START / PEAK_END)
			draw_line(Vector2(mx, r.position.y + r.size.y - 28), Vector2(mx, r.position.y + r.size.y - 9),
				Color.WHITE, 3.0)
	# --- basket + sell ---
	var bp := Rect2(36, top_pad + 866, W - 72, 144)
	rr(bp, Color(0.10, 0.16, 0.11, 0.92), 24)
	rr_outline(bp, Color(1, 1, 1, 0.18), 24, 3)
	txt_left("BASKET x%d" % basket_count, 64, bp.position.y + 56, 38, Color.WHITE)
	txt_left("%d peak grade" % basket_peak, 64, bp.position.y + 98, 28, Color(0.85, 0.95, 0.85))
	var sr := sell_rect()
	var can_sell := basket_count > 0
	var glow := 0.5 + 0.5 * sin(time * 5.0) if can_sell else 0.0
	rr(sr, Color(0.95, 0.62, 0.16) if can_sell else Color(0.35, 0.38, 0.35), 24)
	if can_sell:
		rr_outline(sr, Color(1.0, 0.90, 0.45, 0.5 + glow * 0.5), 24, 4)
	txt("SELL  +%d" % basket_value(), sr.get_center().x, sr.get_center().y + 4, 46,
		Color.WHITE if can_sell else Color(1, 1, 1, 0.55))
	txt("at price %d" % int(round(price)), sr.get_center().x, sr.get_center().y + 42, 26,
		Color(1, 1, 1, 0.85 if can_sell else 0.45))
	txt("Harvest glowing PEAK mushrooms, sell when the ticker climbs!", W * 0.5, H - 42, 27,
		Color(1, 1, 1, 0.80))
	if banner_t > 0.0 and banner != "":
		var a := clampf(banner_t, 0.0, 1.0)
		rr(Rect2(60, H * 0.44, W - 120, 84), Color(0.05, 0.12, 0.08, 0.88 * a), 24)
		txt(banner, W * 0.5, H * 0.44 + 56, 38, Color(1.0, 0.92, 0.55, a))
	for pt in particles:
		var col: Color = pt.color
		circ(pt.pos, 6.5, Color(col, clampf(pt.life * 1.6, 0.0, 1.0)))
	for f in floaters:
		var col2: Color = f.color
		txt(f.text, f.pos.x, f.pos.y, 34, Color(col2, clampf(f.life, 0.0, 1.0)))

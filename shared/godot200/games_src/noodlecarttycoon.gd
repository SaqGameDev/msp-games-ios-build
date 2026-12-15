extends "res://scripts/game_base.gd"
## Noodle Cart Tycoon — build each bowl in exact ticket order before patience runs out.

const NAMES := ["Miso", "Spicy", "Shoyu", "Thin", "Thick", "Egg", "Pork", "Onion", "Nori"]
const CATS := ["BROTH", "BROTH", "BROTH", "NOODLE", "NOODLE", "TOPPING", "TOPPING", "TOPPING", "TOPPING"]
const COLORS := [Color(0.96, 0.76, 0.42), Color(0.92, 0.30, 0.22), Color(0.55, 0.34, 0.20),
	Color(0.98, 0.90, 0.62), Color(0.94, 0.78, 0.45), Color(1.0, 0.85, 0.35),
	Color(0.95, 0.55, 0.55), Color(0.45, 0.85, 0.45), Color(0.16, 0.35, 0.30)]
const SKIN := [Color(0.98, 0.80, 0.62), Color(0.85, 0.60, 0.42), Color(0.62, 0.42, 0.30), Color(1.0, 0.88, 0.72)]
const HAIR := [Color(0.16, 0.12, 0.10), Color(0.45, 0.26, 0.14), Color(0.85, 0.65, 0.30), Color(0.55, 0.20, 0.35)]

var served: int = 0
var walkouts: int = 0
var customers: Array = []  # {order, progress, patience, patience_max, variant, phase}
var selected: int = 0
var spawn_t: float = 0.0
var shake_t: float = 0.0
var flash_idx: int = -1
var flash_t: float = 0.0
var flash_good: bool = true
var floaters: Array = []  # {pos, text, col, t}

func meta() -> Dictionary:
	return {"title": "Noodle Cart Tycoon", "tagline": "Every bowl, exactly as ordered.",
		"howto": ["Tap a customer to select their ticket.",
			"Tap ingredients in the exact ticket order.",
			"Wrong taps cost 3 seconds of patience.",
			"Serve 12 bowls to win the day. 3 walkouts ends it."],
		"bg": Color(0.24, 0.10, 0.08), "accent": Color(1.0, 0.62, 0.25), "accent2": Color(0.98, 0.85, 0.40)}

func start_game() -> void:
	served = 0
	walkouts = 0
	customers.clear()
	floaters.clear()
	selected = 0
	spawn_t = 0.0
	shake_t = 0.0
	flash_idx = -1
	flash_t = 0.0
	for i in range(3):
		_spawn_customer()
	ctx.set_hud("SERVED 0/12   WALKOUTS 0/3")

func _order_len() -> int:
	if served < 4:
		return 3
	if served < 8:
		return 4
	return 5

func _spawn_customer() -> void:
	var order: Array = [rng.randi_range(0, 2), rng.randi_range(3, 4)]
	var toppings: Array = [5, 6, 7, 8]
	for i in range(toppings.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: int = toppings[i]
		toppings[i] = toppings[j]
		toppings[j] = tmp
	for k in range(_order_len() - 2):
		order.append(toppings[k])
	var patience_max := maxf(22.0, 34.0 - float(served)) * rng.randf_range(0.92, 1.08)
	customers.append({"order": order, "progress": 0, "patience": patience_max,
		"patience_max": patience_max, "variant": rng.randi_range(0, 3),
		"phase": rng.randf_range(0.0, TAU)})

func _card_rect(i: int) -> Rect2:
	return Rect2(24.0 + float(i) * 229.0, top_pad + 14.0, 213.0, 318.0)

func _tile_rect(i: int) -> Rect2:
	var col := i % 3
	var row := i / 3
	return Rect2(24.0 + float(col) * 228.0, 858.0 + float(row) * 132.0, 214.0, 118.0)

func _add_floater(pos: Vector2, text: String, col: Color) -> void:
	floaters.append({"pos": pos, "text": text, "col": col, "t": 1.1})

func _fix_selected() -> void:
	if customers.is_empty():
		selected = 0
	else:
		selected = clampi(selected, 0, customers.size() - 1)

func _walkout(idx: int) -> void:
	var r := _card_rect(idx)
	_add_floater(Vector2(r.get_center().x, r.position.y + 70.0), "WALKOUT!", Color(1.0, 0.42, 0.35))
	customers.remove_at(idx)
	walkouts += 1
	_fix_selected()
	ctx.sfx("hurt")
	if walkouts >= 3:
		ctx.end_game(false, "TOO MANY WALKOUTS")

func _serve(idx: int) -> void:
	var c: Dictionary = customers[idx]
	var frac := clampf(float(c.patience) / float(c.patience_max), 0.0, 1.0)
	var coins: int = 40 + c.order.size() * 15 + int(frac * 50.0)
	var r := _card_rect(idx)
	_add_floater(Vector2(r.get_center().x, r.position.y + 70.0), "+%d" % coins, Color(1.0, 0.85, 0.35))
	customers.remove_at(idx)
	served += 1
	_fix_selected()
	ctx.add_score(coins)
	ctx.sfx("coin", rng.randf_range(0.98, 1.12))
	if served >= 12:
		ctx.add_score((3 - walkouts) * 100)
		ctx.sfx("win")
		ctx.end_game(true, "DAY COMPLETE!")

func tap_ingredient(idx: int) -> bool:
	if customers.is_empty():
		return false
	_fix_selected()
	var c: Dictionary = customers[selected]
	flash_idx = idx
	flash_t = 0.35
	if idx == int(c.order[c.progress]):
		c.progress = int(c.progress) + 1
		customers[selected] = c
		flash_good = true
		ctx.sfx("pop", 0.95 + float(c.progress) * 0.09)
		if int(c.progress) >= c.order.size():
			_serve(selected)
		return true
	flash_good = false
	shake_t = 0.35
	c.patience = float(c.patience) - 3.0
	customers[selected] = c
	_add_floater(Vector2(W * 0.5, 520.0), "WRONG! -3s", Color(1.0, 0.45, 0.38))
	ctx.sfx("bad", 0.7)
	if float(c.patience) <= 0.0:
		_walkout(selected)
	return false

func process_game(delta: float) -> void:
	super.process_game(delta)
	shake_t = maxf(0.0, shake_t - delta)
	flash_t = maxf(0.0, flash_t - delta)
	for i in range(floaters.size() - 1, -1, -1):
		var f: Dictionary = floaters[i]
		f.t = float(f.t) - delta
		f.pos.y -= 46.0 * delta
		floaters[i] = f
		if float(f.t) <= 0.0:
			floaters.remove_at(i)
	if customers.size() < 3 and served < 12:
		spawn_t -= delta
		if spawn_t <= 0.0:
			spawn_t = 1.4
			_spawn_customer()
	for i in range(customers.size() - 1, -1, -1):
		var c: Dictionary = customers[i]
		c.patience = float(c.patience) - delta
		customers[i] = c
		if float(c.patience) <= 0.0:
			_walkout(i)
			if walkouts >= 3:
				return
	ctx.set_hud("SERVED %d/12   WALKOUTS %d/3" % [served, walkouts])

func handle_input(event: InputEvent) -> void:
	if not is_press(event):
		return
	var p := press_pos(event)
	for i in range(customers.size()):
		if _card_rect(i).has_point(p):
			selected = i
			ctx.sfx("ui", 1.05)
			return
	for i in range(9):
		if _tile_rect(i).has_point(p):
			tap_ingredient(i)
			return

func smoke_exercise() -> Dictionary:
	if customers.is_empty():
		_spawn_customer()
	selected = 0
	var c: Dictionary = customers[0]
	c.patience = c.patience_max
	c.progress = 0
	customers[0] = c
	var order: Array = c.order.duplicate()
	var before_score: int = ctx.score
	var before_served: int = served
	for idx in order:
		tap_ingredient(int(idx))
	return {"ok": served > before_served and ctx.score > before_score,
		"served": served, "score": ctx.score}

func _draw_face(center: Vector2, variant: int, frac: float) -> void:
	circ(center, 42.0, SKIN[variant])
	var hair_pts := PackedVector2Array()
	for k in range(13):
		var a := PI + float(k) / 12.0 * PI
		hair_pts.append(center + Vector2(cos(a), sin(a)) * 44.0)
	hair_pts.append(center + Vector2(44, -6))
	hair_pts.append(center + Vector2(-44, -6))
	draw_colored_polygon(hair_pts, HAIR[variant])
	circ(center + Vector2(-15, 2), 4.5, Color(0.12, 0.10, 0.10))
	circ(center + Vector2(15, 2), 4.5, Color(0.12, 0.10, 0.10))
	circ(center + Vector2(-26, 16), 8.0, Color(1.0, 0.62, 0.55, 0.55))
	circ(center + Vector2(26, 16), 8.0, Color(1.0, 0.62, 0.55, 0.55))
	if frac > 0.35:
		draw_arc(center + Vector2(0, 10), 15.0, 0.25, PI - 0.25, 20, Color(0.35, 0.18, 0.14), 4.0, true)
	else:
		draw_arc(center + Vector2(0, 30), 13.0, PI + 0.35, TAU - 0.35, 20, Color(0.35, 0.18, 0.14), 4.0, true)

func _draw_customers() -> void:
	for i in range(customers.size()):
		var c: Dictionary = customers[i]
		var r := _card_rect(i)
		var frac := clampf(float(c.patience) / float(c.patience_max), 0.0, 1.0)
		var bob := sin(time * 2.4 + float(c.phase)) * 3.0
		rr(r, Color(0.98, 0.94, 0.86) if i == selected else Color(0.88, 0.83, 0.74), 20)
		if i == selected:
			rr_outline(r, Color(1.0, 0.62, 0.25), 20, 6)
			txt("SERVING", r.get_center().x, r.position.y + 26.0, 22, Color(0.78, 0.36, 0.10))
		_draw_face(Vector2(r.get_center().x, r.position.y + 72.0 + bob), int(c.variant), frac)
		var bar := Rect2(r.position.x + 16.0, r.position.y + 122.0, r.size.x - 32.0, 16.0)
		rr(bar, Color(0.25, 0.18, 0.14, 0.35), 8)
		var pcol := Color(0.42, 0.82, 0.42) if frac > 0.45 else (Color(1.0, 0.72, 0.28) if frac > 0.22 else Color(0.94, 0.32, 0.26))
		if frac > 0.01:
			rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), pcol, 8)
		for s in range(c.order.size()):
			var ing := int(c.order[s])
			var chip := Rect2(r.position.x + 18.0, r.position.y + 148.0 + float(s) * 33.0, r.size.x - 36.0, 30.0)
			var done := s < int(c.progress)
			var is_next := i == selected and s == int(c.progress)
			rr(chip, Color(COLORS[ing], 0.35 if done else 0.92), 9)
			if is_next:
				rr_outline(chip.grow(2.0 + sin(time * 6.0) * 1.5), Color(1.0, 0.55, 0.18), 10, 4)
			var label_col := Color(0.30, 0.24, 0.20, 0.65) if done else Color(0.16, 0.11, 0.09)
			if ing == 8 and not done:
				label_col = Color.WHITE
			txt("%d. %s" % [s + 1, NAMES[ing]], chip.get_center().x, chip.get_center().y + 8.0, 22, label_col)
			if done:
				draw_line(chip.position + Vector2(10, 15), chip.position + Vector2(chip.size.x - 10, 15),
					Color(0.30, 0.24, 0.20, 0.7), 3.0, true)

func _draw_bowl() -> void:
	var shake := sin(time * 75.0) * 7.0 * shake_t / 0.35 if shake_t > 0.0 else 0.0
	var center := Vector2(W * 0.5 + shake, 638.0)
	# steam
	for k in range(3):
		var sx := center.x - 70.0 + float(k) * 70.0
		var rise := fmod(time * 34.0 + float(k) * 26.0, 78.0)
		circ(Vector2(sx + sin(time * 3.0 + float(k) * 2.0) * 9.0, center.y - 58.0 - rise),
			13.0 + rise * 0.14, Color(1, 1, 1, 0.20 * (1.0 - rise / 78.0)))
	# bowl body
	draw_colored_polygon(PackedVector2Array([center + Vector2(-178, -34), center + Vector2(178, -34),
		center + Vector2(112, 78), center + Vector2(-112, 78)]), Color(0.72, 0.20, 0.16))
	draw_colored_polygon(PackedVector2Array([center + Vector2(-178, -34), center + Vector2(178, -34),
		center + Vector2(158, 6), center + Vector2(-158, 6)]), Color(0.85, 0.28, 0.20))
	rr(Rect2(center.x - 72, center.y + 78, 144, 20), Color(0.45, 0.13, 0.11), 8)
	# rim + contents
	var rim := PackedVector2Array()
	for k in range(33):
		var a := float(k) / 32.0 * TAU
		rim.append(center + Vector2(cos(a) * 178.0, -34.0 + sin(a) * 40.0))
	draw_colored_polygon(rim, Color(0.96, 0.92, 0.84))
	var inner := PackedVector2Array()
	for k in range(33):
		var a := float(k) / 32.0 * TAU
		inner.append(center + Vector2(cos(a) * 158.0, -34.0 + sin(a) * 33.0))
	var c: Dictionary = customers[selected] if not customers.is_empty() else {}
	var progress := int(c.progress) if not c.is_empty() else 0
	if progress >= 1:
		draw_colored_polygon(inner, COLORS[int(c.order[0])])
	else:
		draw_colored_polygon(inner, Color(0.82, 0.78, 0.70))
	if progress >= 2:
		var noodle_col: Color = COLORS[int(c.order[1])]
		for k in range(4):
			var ny := center.y - 52.0 + float(k) * 13.0
			var pts := PackedVector2Array()
			for s in range(17):
				var fx := -118.0 + float(s) * 14.75
				pts.append(Vector2(center.x + fx, ny + sin(float(s) * 1.4 + float(k)) * 5.0))
			draw_polyline(pts, noodle_col, 7.0, true)
	for s in range(2, progress):
		var ing := int(c.order[s])
		for k in range(5):
			var ang := float(k) * TAU / 5.0 + float(s) * 0.9
			var p := center + Vector2(cos(ang) * 92.0, -34.0 + sin(ang) * 19.0)
			if ing == 5:
				circ(p, 17.0, Color.WHITE)
				circ(p, 8.0, COLORS[ing])
			elif ing == 8:
				rr(Rect2(p - Vector2(15, 11), Vector2(30, 22)), COLORS[ing], 4)
			else:
				circ(p, 13.0, COLORS[ing])
				circ(p + Vector2(-4, -4), 4.5, Color(1, 1, 1, 0.55))
	# chopsticks
	draw_line(center + Vector2(88, -118), center + Vector2(168, -30), Color(0.45, 0.28, 0.16), 9.0, true)
	draw_line(center + Vector2(122, -124), center + Vector2(182, -38), Color(0.55, 0.35, 0.20), 9.0, true)

func _draw_tile_icon(idx: int, center: Vector2) -> void:
	var col: Color = COLORS[idx]
	if idx < 3:
		draw_colored_polygon(PackedVector2Array([center + Vector2(-30, -8), center + Vector2(30, -8),
			center + Vector2(18, 20), center + Vector2(-18, 20)]), Color(0.96, 0.92, 0.84))
		var surf := PackedVector2Array()
		for k in range(17):
			var a := float(k) / 16.0 * TAU
			surf.append(center + Vector2(cos(a) * 27.0, -8.0 + sin(a) * 8.0))
		draw_colored_polygon(surf, col)
	elif idx < 5:
		for row in range(3):
			var pts := PackedVector2Array()
			for s in range(13):
				pts.append(center + Vector2(-30.0 + float(s) * 5.0,
					-16.0 + float(row) * 15.0 + sin(float(s) * 1.5 + float(row)) * 4.0))
			draw_polyline(pts, col, 6.0, true)
	elif idx == 5:
		circ(center, 25.0, Color.WHITE)
		circ(center, 12.0, col)
	elif idx == 8:
		rr(Rect2(center - Vector2(24, 19), Vector2(48, 38)), col, 6)
		draw_line(center + Vector2(-24, -6), center + Vector2(24, -6), Color(1, 1, 1, 0.25), 4.0, true)
	else:
		for k in range(4):
			var p := center + Vector2(-16.0 + float(k % 2) * 32.0, -13.0 + float(k / 2) * 26.0)
			circ(p, 15.0, col)
			circ(p + Vector2(-5, -5), 5.0, Color(1, 1, 1, 0.5))

func _draw_tiles() -> void:
	for i in range(9):
		var r := _tile_rect(i)
		var base := Color(0.99, 0.95, 0.88)
		if flash_idx == i and flash_t > 0.0:
			base = Color(0.62, 0.92, 0.62) if flash_good else Color(0.96, 0.52, 0.46)
		rr(Rect2(r.position + Vector2(0, 6), r.size), Color(0, 0, 0, 0.28), 18)
		rr(r, base, 18)
		rr(Rect2(r.position, Vector2(r.size.x, 14)), COLORS[i], 7)
		_draw_tile_icon(i, Vector2(r.position.x + 46.0, r.get_center().y + 8.0))
		txt(NAMES[i], r.position.x + 140.0, r.get_center().y + 8.0, 31, Color(0.20, 0.13, 0.10), 140.0)
		txt(CATS[i], r.position.x + 140.0, r.get_center().y + 38.0, 19, Color(0.48, 0.38, 0.30), 140.0)

func _draw() -> void:
	grad_bg(Color(0.36, 0.16, 0.11), Color(0.20, 0.09, 0.07))
	for i in range(6):
		draw_line(Vector2(float(i) * 144.0, top_pad), Vector2(float(i) * 144.0, 845.0),
			Color(1.0, 0.75, 0.45, 0.08), 5.0, true)
	_draw_customers()
	# next-step prompt
	if not customers.is_empty():
		_fix_selected()
		var c: Dictionary = customers[selected]
		if int(c.progress) < c.order.size():
			var ing := int(c.order[c.progress])
			txt("NEXT: %s %s" % [NAMES[ing], CATS[ing].to_lower()], W * 0.5, 500.0, 36, Color(1.0, 0.88, 0.62))
	else:
		txt("New customers coming...", W * 0.5, 500.0, 32, Color(1.0, 0.88, 0.62))
	# counter
	rr(Rect2(0, 742, W, 104), Color(0.48, 0.29, 0.16), 0)
	rr(Rect2(0, 742, W, 16), Color(0.66, 0.42, 0.24), 0)
	for i in range(5):
		draw_line(Vector2(0, 778.0 + float(i) * 16.0), Vector2(W, 778.0 + float(i) * 16.0),
			Color(0.36, 0.21, 0.12, 0.6), 3.0, true)
	_draw_bowl()
	txt("Tap ingredients in ticket order", W * 0.5, 830.0, 25, Color(1.0, 0.92, 0.78, 0.85))
	_draw_tiles()
	for f in floaters:
		var col: Color = f.col
		col.a = clampf(float(f.t) / 1.1, 0.0, 1.0)
		txt(f.text, f.pos.x, f.pos.y, 40, col)

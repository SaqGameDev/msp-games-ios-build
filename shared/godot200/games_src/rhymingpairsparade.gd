extends "res://scripts/game_base.gd"
## Rhyming Pairs Parade — flip cards and match the words that rhyme.

const MAX_LEVEL: int = 3
const LEVEL_PAIRS: Array = [
	[["CAT", "HAT"], ["DOG", "FROG"], ["CAKE", "SNAKE"], ["MOON", "SPOON"]],
	[["STAR", "CAR"], ["BEE", "TREE"], ["FOX", "BOX"], ["PIG", "WIG"], ["BEAR", "CHAIR"], ["BOAT", "GOAT"]],
	[["CAT", "HAT"], ["DOG", "FROG"], ["CAKE", "SNAKE"], ["MOON", "SPOON"], ["STAR", "CAR"], ["BEE", "TREE"], ["FOX", "BOX"], ["PIG", "WIG"]]]
const LEVEL_TIME: Array = [90.0, 115.0, 140.0]
const CARD_COLORS: Array = [
	Color(0.98, 0.50, 0.52), Color(0.99, 0.72, 0.32), Color(0.55, 0.88, 0.50),
	Color(0.40, 0.75, 0.98), Color(0.70, 0.55, 0.98), Color(0.98, 0.60, 0.85)]

var level: int = 1
var cards: Array = []
var cols: int = 4
var first_pick: int = -1
var second_pick: int = -1
var mismatch_timer: float = 0.0
var matched_pairs: int = 0
var total_pairs: int = 4
var moves: int = 0
var combo: int = 0
var time_left: float = 90.0
var time_max: float = 90.0
var message: String = ""
var msg_timer: float = 0.0
var particles: Array = []
var over: bool = false
var hud_sec: int = -1

func meta() -> Dictionary:
	return {"title": "Rhyming Pairs Parade", "tagline": "Flip, remember, and rhyme!",
		"howto": ["Tap a card to flip it over.",
			"Find its rhyming partner — CAT matches HAT!",
			"Remember where cards hide. Combos score more.",
			"Match every pair in 3 parades before time runs out!"],
		"bg": Color(0.35, 0.20, 0.55), "accent": Color(0.99, 0.78, 0.32),
		"accent2": Color(0.98, 0.55, 0.75)}

func start_game() -> void:
	level = 1
	over = false
	particles.clear()
	_load_level()
	message = "Parade 1 — find 4 rhyming pairs!"
	msg_timer = 2.4

func _load_level() -> void:
	var pairs: Array = LEVEL_PAIRS[level - 1]
	total_pairs = pairs.size()
	cols = 4 if total_pairs >= 6 else 2
	if total_pairs == 6:
		cols = 3
	cards.clear()
	for pi in range(pairs.size()):
		var pair: Array = pairs[pi]
		for side in range(2):
			cards.append({"word": String(pair[side]), "pair": pi, "face": false, "matched": false, "flip": 0.0, "col": CARD_COLORS[(pi * 2 + side) % CARD_COLORS.size()]})
	cards.shuffle()
	first_pick = -1
	second_pick = -1
	mismatch_timer = 0.0
	matched_pairs = 0
	moves = 0
	combo = 0
	time_max = float(LEVEL_TIME[level - 1])
	time_left = time_max
	_update_hud(true)

func _update_hud(force: bool = false) -> void:
	var sec: int = int(ceil(time_left))
	if force or sec != hud_sec:
		hud_sec = sec
		ctx.set_hud("PARADE %d/%d   %ds" % [level, MAX_LEVEL, sec])

func process_game(delta: float) -> void:
	super.process_game(delta)
	if over:
		return
	msg_timer = maxf(0.0, msg_timer - delta)
	_update_particles(delta)
	for card in cards:
		var d: Dictionary = card
		var target: float = 1.0 if (bool(d["face"]) or bool(d["matched"])) else 0.0
		var f: float = float(d["flip"])
		if f < target:
			d["flip"] = minf(target, f + delta * 5.0)
		elif f > target:
			d["flip"] = maxf(target, f - delta * 5.0)
	if mismatch_timer > 0.0:
		mismatch_timer -= delta
		if mismatch_timer <= 0.0:
			_flip_back()
	time_left -= delta
	_update_hud()
	if time_left <= 0.0:
		time_left = 0.0
		over = true
		ctx.sfx("lose", 0.9)
		ctx.end_game(false, "THE PARADE MARCHES ON...")
	queue_redraw()

func _flip_back() -> void:
	if first_pick >= 0:
		var a: Dictionary = cards[first_pick]
		a["face"] = false
	if second_pick >= 0:
		var b: Dictionary = cards[second_pick]
		b["face"] = false
	first_pick = -1
	second_pick = -1

func tap_card(idx: int) -> bool:
	if over or idx < 0 or idx >= cards.size() or mismatch_timer > 0.0:
		return false
	var card: Dictionary = cards[idx]
	if bool(card["face"]) or bool(card["matched"]):
		return false
	card["face"] = true
	ctx.sfx("pop", 1.05)
	if first_pick == -1:
		first_pick = idx
		return true
	second_pick = idx
	moves += 1
	var first: Dictionary = cards[first_pick]
	if int(first["pair"]) == int(card["pair"]):
		first["matched"] = true
		card["matched"] = true
		matched_pairs += 1
		combo += 1
		var gained: int = 100 + combo * 25 + level * 20
		ctx.add_score(gained)
		message = "%s + %s rhyme! +%d" % [String(first["word"]), String(card["word"]), gained]
		msg_timer = 2.0
		ctx.sfx("coin", 1.0 + float(combo) * 0.06)
		_burst(card_rect(idx).get_center())
		_burst(card_rect(first_pick).get_center())
		first_pick = -1
		second_pick = -1
		if matched_pairs >= total_pairs:
			_level_complete()
		return true
	combo = 0
	mismatch_timer = 0.95
	message = "%s and %s don't rhyme..." % [String(first["word"]), String(card["word"])]
	msg_timer = 1.4
	ctx.sfx("bad", 0.9)
	return true

func _level_complete() -> void:
	ctx.add_score(int(time_left) * 2 + 100 * level)
	if level >= MAX_LEVEL:
		over = true
		ctx.sfx("win", 1.0)
		ctx.end_game(true, "RHYME PARADE CHAMPION!")
		return
	level += 1
	_load_level()
	message = "Parade complete! Parade %d — %d pairs!" % [level, total_pairs]
	msg_timer = 2.4
	ctx.sfx("power", 1.1)

func rows_count() -> int:
	return int(ceil(float(cards.size()) / float(cols)))

func card_rect(idx: int) -> Rect2:
	var rows_n: int = maxi(rows_count(), 1)
	var area: Rect2 = Rect2(W * 0.06, top_pad + 118.0, W * 0.88, H - top_pad - 250.0)
	var gap: float = 16.0
	var cw: float = (area.size.x - gap * float(cols - 1)) / float(cols)
	var ch: float = (area.size.y - gap * float(rows_n - 1)) / float(rows_n)
	var col: int = idx % cols
	var row: int = idx / cols
	return Rect2(area.position.x + float(col) * (cw + gap), area.position.y + float(row) * (ch + gap), cw, ch)

func handle_input(event: InputEvent) -> void:
	if over or not is_press(event):
		return
	var p: Vector2 = press_pos(event)
	for i in range(cards.size()):
		if card_rect(i).has_point(p):
			tap_card(i)
			return

func _burst(center: Vector2) -> void:
	for i in range(26):
		var ang: float = rng.randf_range(0.0, TAU)
		var spd: float = rng.randf_range(50.0, 240.0)
		var col: Color = CARD_COLORS[rng.randi_range(0, CARD_COLORS.size() - 1)]
		particles.append({"pos": center, "vel": Vector2(cos(ang), sin(ang)) * spd, "life": rng.randf_range(0.5, 1.0), "col": col, "r": rng.randf_range(3.5, 7.5)})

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
	if mismatch_timer > 0.0:
		mismatch_timer = 0.0
		_flip_back()
	elif first_pick != -1:
		_flip_back()
	if matched_pairs >= total_pairs - 1:
		level = 1
		_load_level()
	var before: int = ctx.score
	var before_matched: int = matched_pairs
	for i in range(cards.size()):
		var a: Dictionary = cards[i]
		if bool(a["matched"]):
			continue
		for j in range(cards.size()):
			if i == j:
				continue
			var b: Dictionary = cards[j]
			if not bool(b["matched"]) and int(b["pair"]) == int(a["pair"]):
				tap_card(i)
				tap_card(j)
				var ok: bool = matched_pairs > before_matched and ctx.score > before
				return {"ok": ok, "matched": matched_pairs, "level": level, "score": ctx.score}
	return {"ok": false, "matched": matched_pairs, "score": ctx.score}

func _draw() -> void:
	grad_bg(Color(0.45, 0.28, 0.68), Color(0.22, 0.12, 0.42))
	# parade bunting
	for row_i in range(2):
		var y0: float = top_pad + 18.0 + float(row_i) * 44.0
		var sag: float = 34.0
		var prev: Vector2 = Vector2(-10.0, y0)
		for i in range(1, 25):
			var t: float = float(i) / 24.0
			var p: Vector2 = Vector2(W * t, y0 + sin(t * PI) * sag)
			draw_line(prev, p, Color(1, 1, 1, 0.55), 3.0, true)
			prev = p
		for i in range(12):
			var t: float = (float(i) + 0.5) / 12.0
			var p: Vector2 = Vector2(W * t, y0 + sin(t * PI) * sag)
			var col: Color = CARD_COLORS[(i + row_i * 3) % CARD_COLORS.size()]
			draw_colored_polygon(PackedVector2Array([p + Vector2(-20, 0), p + Vector2(20, 0), p + Vector2(0, 38)]), col)
	# timer + status
	var frac: float = clampf(time_left / time_max, 0.0, 1.0)
	rr(Rect2(W * 0.10, top_pad + 100.0, W * 0.80, 14.0), Color(0, 0, 0, 0.40), 7)
	var tcol: Color = Color(0.55, 0.92, 0.60) if frac > 0.25 else Color(0.98, 0.42, 0.35)
	rr(Rect2(W * 0.10, top_pad + 100.0, W * 0.80 * frac, 14.0), tcol, 7)
	if msg_timer > 0.0 and message != "":
		txt(message, W * 0.5, H - 92.0, 34, Color(0.99, 0.90, 0.60))
	txt("Pairs %d/%d    Moves %d    Combo x%d" % [matched_pairs, total_pairs, moves, combo], W * 0.5, H - 42.0, 30, Color(1, 1, 1, 0.88))
	for i in range(cards.size()):
		_draw_card(i)
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		circ(pos, float(d["r"]), Color(col, clampf(float(d["life"]), 0.0, 1.0)))

func _draw_card(idx: int) -> void:
	var card: Dictionary = cards[idx]
	var r: Rect2 = card_rect(idx)
	var flip: float = float(card["flip"])
	var squash: float = absf(flip * 2.0 - 1.0)
	squash = maxf(squash, 0.12)
	var w2: float = r.size.x * squash
	var rect: Rect2 = Rect2(r.get_center().x - w2 * 0.5, r.position.y, w2, r.size.y)
	rr(Rect2(rect.position + Vector2(0, 7), rect.size), Color(0, 0, 0, 0.35), 20)
	var show_face: bool = flip > 0.5
	if not show_face:
		rr(rect, Color(0.30, 0.18, 0.55), 20)
		rr_outline(rect, Color(0.99, 0.78, 0.32, 0.8), 20, 3)
		if squash > 0.6:
			star(rect.get_center() + Vector2(0, -18), 34.0, Color(0.99, 0.78, 0.32), time * 0.6)
			txt("?", rect.get_center().x, rect.get_center().y + 62.0, 44, Color(1, 1, 1, 0.9))
		return
	var matched: bool = bool(card["matched"])
	rr(rect, Color(0.80, 0.97, 0.80) if matched else Color(0.98, 0.97, 0.93), 20)
	var col: Color = card["col"]
	rr_outline(rect, Color(0.40, 0.85, 0.45) if matched else col, 20, 5 if matched else 3)
	if squash > 0.55:
		var center: Vector2 = Vector2(rect.get_center().x, rect.position.y + rect.size.y * 0.40)
		_draw_icon(String(card["word"]), center, minf(rect.size.x, rect.size.y) * 0.30, col)
		var word: String = String(card["word"])
		var fsize: int = 40 if word.length() <= 4 else 34
		txt(word, rect.get_center().x, rect.position.y + rect.size.y - 24.0, fsize, Color(0.22, 0.14, 0.35), rect.size.x)
		if matched:
			star(Vector2(rect.position.x + rect.size.x - 22.0, rect.position.y + 24.0), 15.0, Color(0.99, 0.78, 0.32))

func _draw_icon(word: String, c: Vector2, s: float, col: Color) -> void:
	match word:
		"CAT":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.7, -s * 0.3), c + Vector2(-s * 0.65, -s * 0.95), c + Vector2(-s * 0.1, -s * 0.6)]), col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.7, -s * 0.3), c + Vector2(s * 0.65, -s * 0.95), c + Vector2(s * 0.1, -s * 0.6)]), col)
			circ(c, s * 0.72, col)
			circ(c + Vector2(-s * 0.28, -s * 0.1), s * 0.10, Color(0.15, 0.12, 0.20))
			circ(c + Vector2(s * 0.28, -s * 0.1), s * 0.10, Color(0.15, 0.12, 0.20))
			circ(c + Vector2(0, s * 0.22), s * 0.11, Color(0.98, 0.55, 0.65))
		"HAT":
			rr(Rect2(c.x - s * 0.45, c.y - s * 0.85, s * 0.9, s * 1.05), col, 10)
			rr(Rect2(c.x - s * 0.45, c.y + s * 0.02, s * 0.9, s * 0.22), Color(0.22, 0.14, 0.35), 6)
			rr(Rect2(c.x - s * 0.95, c.y + s * 0.20, s * 1.9, s * 0.24), col, 12)
		"DOG":
			circ(c + Vector2(-s * 0.72, -s * 0.25), s * 0.34, col.darkened(0.25))
			circ(c + Vector2(s * 0.72, -s * 0.25), s * 0.34, col.darkened(0.25))
			circ(c, s * 0.72, col)
			circ(c + Vector2(0, s * 0.30), s * 0.34, Color(0.98, 0.94, 0.86))
			circ(c + Vector2(0, s * 0.18), s * 0.14, Color(0.15, 0.12, 0.20))
			circ(c + Vector2(-s * 0.30, -s * 0.22), s * 0.10, Color(0.15, 0.12, 0.20))
			circ(c + Vector2(s * 0.30, -s * 0.22), s * 0.10, Color(0.15, 0.12, 0.20))
		"FROG":
			circ(c + Vector2(-s * 0.42, -s * 0.55), s * 0.30, col)
			circ(c + Vector2(s * 0.42, -s * 0.55), s * 0.30, col)
			circ(c + Vector2(-s * 0.42, -s * 0.55), s * 0.15, Color.WHITE)
			circ(c + Vector2(s * 0.42, -s * 0.55), s * 0.15, Color.WHITE)
			circ(c + Vector2(0, s * 0.12), s * 0.72, col)
			draw_arc(c + Vector2(0, s * 0.05), s * 0.42, 0.25, PI - 0.25, 24, Color(0.15, 0.30, 0.16), 5.0, true)
		"CAKE":
			rr(Rect2(c.x - s * 0.85, c.y - s * 0.05, s * 1.7, s * 0.75), col, 10)
			rr(Rect2(c.x - s * 0.85, c.y - s * 0.05, s * 1.7, s * 0.26), Color(0.98, 0.94, 0.86), 10)
			rr(Rect2(c.x - s * 0.08, c.y - s * 0.72, s * 0.16, s * 0.62), Color(0.98, 0.60, 0.70), 5)
			circ(c + Vector2(0, -s * 0.85), s * 0.17, Color(0.99, 0.75, 0.30))
		"SNAKE":
			for i in range(5):
				var t: float = float(i) / 4.0
				var p: Vector2 = c + Vector2(lerpf(-s * 0.8, s * 0.55, t), sin(t * PI * 1.6) * s * 0.38)
				circ(p, s * 0.30, col)
			circ(c + Vector2(s * 0.78, -s * 0.28), s * 0.34, col)
			circ(c + Vector2(s * 0.86, -s * 0.38), s * 0.09, Color(0.15, 0.12, 0.20))
			draw_line(c + Vector2(s * 1.05, -s * 0.22), c + Vector2(s * 1.30, -s * 0.22), Color(0.95, 0.35, 0.40), 5.0, true)
		"MOON":
			circ(c, s * 0.80, Color(0.99, 0.85, 0.42))
			circ(c + Vector2(s * 0.42, -s * 0.28), s * 0.68, Color(0.98, 0.97, 0.93))
			star(c + Vector2(s * 0.62, s * 0.55), s * 0.24, Color(0.99, 0.78, 0.32))
		"SPOON":
			circ(c + Vector2(0, -s * 0.48), s * 0.44, col)
			circ(c + Vector2(0, -s * 0.48), s * 0.30, col.lightened(0.35))
			rr(Rect2(c.x - s * 0.11, c.y - s * 0.12, s * 0.22, s * 0.95), col, 9)
		"STAR":
			star(c, s * 0.95, Color(0.99, 0.78, 0.32))
			star(c, s * 0.55, Color(0.99, 0.88, 0.50))
		"CAR":
			rr(Rect2(c.x - s * 0.95, c.y - s * 0.05, s * 1.9, s * 0.55), col, 14)
			rr(Rect2(c.x - s * 0.55, c.y - s * 0.62, s * 1.1, s * 0.62), col, 14)
			rr(Rect2(c.x - s * 0.42, c.y - s * 0.52, s * 0.84, s * 0.42), Color(0.75, 0.90, 0.98), 8)
			circ(c + Vector2(-s * 0.58, s * 0.52), s * 0.26, Color(0.16, 0.14, 0.22))
			circ(c + Vector2(s * 0.58, s * 0.52), s * 0.26, Color(0.16, 0.14, 0.22))
		"BEE":
			circ(c + Vector2(-s * 0.35, -s * 0.62), s * 0.38, Color(0.85, 0.93, 0.99, 0.9))
			circ(c + Vector2(s * 0.35, -s * 0.62), s * 0.38, Color(0.85, 0.93, 0.99, 0.9))
			circ(c, s * 0.72, Color(0.99, 0.80, 0.30))
			rr(Rect2(c.x - s * 0.30, c.y - s * 0.68, s * 0.24, s * 1.36), Color(0.20, 0.16, 0.14), 8)
			rr(Rect2(c.x + s * 0.22, c.y - s * 0.62, s * 0.24, s * 1.24), Color(0.20, 0.16, 0.14), 8)
		"TREE":
			rr(Rect2(c.x - s * 0.14, c.y + s * 0.15, s * 0.28, s * 0.75), Color(0.50, 0.32, 0.18), 7)
			circ(c + Vector2(0, -s * 0.42), s * 0.68, Color(0.35, 0.72, 0.38))
			circ(c + Vector2(-s * 0.48, -s * 0.05), s * 0.46, Color(0.42, 0.80, 0.44))
			circ(c + Vector2(s * 0.48, -s * 0.05), s * 0.46, Color(0.42, 0.80, 0.44))
			circ(c + Vector2(-s * 0.25, -s * 0.45), s * 0.11, Color(0.95, 0.35, 0.38))
			circ(c + Vector2(s * 0.30, -s * 0.20), s * 0.11, Color(0.95, 0.35, 0.38))
		"FOX":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.75, -s * 0.35), c + Vector2(-s * 0.70, -s * 1.0), c + Vector2(-s * 0.05, -s * 0.62)]), Color(0.95, 0.52, 0.25))
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.75, -s * 0.35), c + Vector2(s * 0.70, -s * 1.0), c + Vector2(s * 0.05, -s * 0.62)]), Color(0.95, 0.52, 0.25))
			circ(c, s * 0.74, Color(0.95, 0.52, 0.25))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.55, s * 0.15), c + Vector2(s * 0.55, s * 0.15), c + Vector2(0, s * 0.85)]), Color(0.98, 0.94, 0.86))
			circ(c + Vector2(0, s * 0.62), s * 0.13, Color(0.15, 0.12, 0.20))
			circ(c + Vector2(-s * 0.34, -s * 0.18), s * 0.10, Color(0.15, 0.12, 0.20))
			circ(c + Vector2(s * 0.34, -s * 0.18), s * 0.10, Color(0.15, 0.12, 0.20))
		"BOX":
			rr(Rect2(c.x - s * 0.80, c.y - s * 0.55, s * 1.6, s * 1.25), Color(0.78, 0.58, 0.36), 8)
			rr(Rect2(c.x - s * 0.80, c.y - s * 0.55, s * 1.6, s * 0.30), Color(0.66, 0.47, 0.28), 8)
			rr(Rect2(c.x - s * 0.12, c.y - s * 0.55, s * 0.24, s * 1.25), Color(0.88, 0.70, 0.46), 5)
		"PIG":
			circ(c + Vector2(-s * 0.55, -s * 0.58), s * 0.28, Color(0.97, 0.62, 0.72))
			circ(c + Vector2(s * 0.55, -s * 0.58), s * 0.28, Color(0.97, 0.62, 0.72))
			circ(c, s * 0.76, Color(0.98, 0.72, 0.80))
			circ(c + Vector2(0, s * 0.20), s * 0.34, Color(0.97, 0.58, 0.70))
			circ(c + Vector2(-s * 0.13, s * 0.20), s * 0.08, Color(0.55, 0.28, 0.38))
			circ(c + Vector2(s * 0.13, s * 0.20), s * 0.08, Color(0.55, 0.28, 0.38))
			circ(c + Vector2(-s * 0.34, -s * 0.28), s * 0.10, Color(0.15, 0.12, 0.20))
			circ(c + Vector2(s * 0.34, -s * 0.28), s * 0.10, Color(0.15, 0.12, 0.20))
		"WIG":
			circ(c + Vector2(0, -s * 0.25), s * 0.78, col)
			for i in range(5):
				var x: float = c.x + (float(i) - 2.0) * s * 0.36
				circ(Vector2(x, c.y + s * 0.38), s * 0.30, col)
			circ(c + Vector2(0, s * 0.05), s * 0.48, Color(0.98, 0.85, 0.70))
			circ(c + Vector2(-s * 0.18, s * 0.02), s * 0.08, Color(0.15, 0.12, 0.20))
			circ(c + Vector2(s * 0.18, s * 0.02), s * 0.08, Color(0.15, 0.12, 0.20))
		"BEAR":
			circ(c + Vector2(-s * 0.58, -s * 0.58), s * 0.30, Color(0.55, 0.38, 0.24))
			circ(c + Vector2(s * 0.58, -s * 0.58), s * 0.30, Color(0.55, 0.38, 0.24))
			circ(c, s * 0.76, Color(0.65, 0.46, 0.30))
			circ(c + Vector2(0, s * 0.32), s * 0.36, Color(0.90, 0.76, 0.58))
			circ(c + Vector2(0, s * 0.20), s * 0.14, Color(0.15, 0.12, 0.20))
			circ(c + Vector2(-s * 0.32, -s * 0.24), s * 0.10, Color(0.15, 0.12, 0.20))
			circ(c + Vector2(s * 0.32, -s * 0.24), s * 0.10, Color(0.15, 0.12, 0.20))
		"CHAIR":
			rr(Rect2(c.x - s * 0.62, c.y - s * 0.95, s * 1.24, s * 0.95), col, 12)
			rr(Rect2(c.x - s * 0.75, c.y + s * 0.02, s * 1.5, s * 0.30), col.darkened(0.15), 10)
			rr(Rect2(c.x - s * 0.65, c.y + s * 0.32, s * 0.20, s * 0.62), Color(0.40, 0.28, 0.18), 6)
			rr(Rect2(c.x + s * 0.45, c.y + s * 0.32, s * 0.20, s * 0.62), Color(0.40, 0.28, 0.18), 6)
		"BOAT":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.95, s * 0.25),
				c + Vector2(s * 0.95, s * 0.25), c + Vector2(s * 0.60, s * 0.80),
				c + Vector2(-s * 0.60, s * 0.80)]), Color(0.70, 0.42, 0.24))
			draw_line(c + Vector2(0, s * 0.25), c + Vector2(0, -s * 0.95), Color(0.40, 0.28, 0.18), 7.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.08, -s * 0.92), c + Vector2(s * 0.08, s * 0.18), c + Vector2(s * 0.78, s * 0.18)]), Color(0.98, 0.94, 0.86))
		"GOAT":
			draw_arc(c + Vector2(-s * 0.55, -s * 0.62), s * 0.34, PI * 0.6, PI * 1.9, 20, Color(0.85, 0.78, 0.62), 9.0, true)
			draw_arc(c + Vector2(s * 0.55, -s * 0.62), s * 0.34, PI * 1.1, PI * 2.4, 20, Color(0.85, 0.78, 0.62), 9.0, true)
			circ(c, s * 0.72, Color(0.94, 0.90, 0.82))
			circ(c + Vector2(0, s * 0.38), s * 0.34, Color(0.98, 0.94, 0.86))
			circ(c + Vector2(-s * 0.30, -s * 0.18), s * 0.10, Color(0.15, 0.12, 0.20))
			circ(c + Vector2(s * 0.30, -s * 0.18), s * 0.10, Color(0.15, 0.12, 0.20))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.16, s * 0.55), c + Vector2(s * 0.16, s * 0.55), c + Vector2(0, s * 0.98)]), Color(0.85, 0.78, 0.62))
		_:
			star(c, s * 0.85, col)

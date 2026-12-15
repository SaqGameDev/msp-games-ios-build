extends "res://scripts/game_base.gd"
## Geography Pin Drop — landscape 1280x720. A place is named; tap the
## stylized world map to drop your pin as close to it as you can. Points
## fall off with distance (1000 for a bullseye). Eight rounds, 30 seconds
## each; finish with 3500+ points to earn the explorer's badge.

const ROUNDS: int = 8
const WIN_SCORE: int = 3500
const ROUND_TIME: float = 30.0
# name, normalized x, normalized y on the map panel
const PLACES: Array = [
	["London", 0.472, 0.270], ["Paris", 0.483, 0.305], ["Cairo", 0.548, 0.420],
	["Tokyo", 0.848, 0.375], ["Sydney", 0.868, 0.795], ["New York", 0.262, 0.355],
	["Los Angeles", 0.148, 0.400], ["Rio de Janeiro", 0.352, 0.720],
	["Cape Town", 0.525, 0.815], ["Mumbai", 0.672, 0.475],
	["Reykjavik", 0.425, 0.185], ["Anchorage", 0.095, 0.225],
	["Buenos Aires", 0.318, 0.825], ["Moscow", 0.595, 0.235],
]
# Simplified continent outlines as normalized point lists.
const CONTINENTS: Array = [
	[[0.06, 0.20], [0.16, 0.13], [0.27, 0.16], [0.30, 0.24], [0.28, 0.34],
		[0.24, 0.42], [0.20, 0.50], [0.16, 0.46], [0.12, 0.38], [0.07, 0.30]],
	[[0.27, 0.55], [0.34, 0.52], [0.39, 0.60], [0.37, 0.72], [0.33, 0.86],
		[0.30, 0.92], [0.28, 0.76], [0.26, 0.63]],
	[[0.44, 0.22], [0.50, 0.17], [0.56, 0.20], [0.55, 0.30], [0.50, 0.34],
		[0.45, 0.31]],
	[[0.46, 0.40], [0.55, 0.37], [0.60, 0.45], [0.58, 0.62], [0.54, 0.80],
		[0.50, 0.82], [0.46, 0.64], [0.44, 0.50]],
	[[0.56, 0.18], [0.72, 0.13], [0.86, 0.20], [0.88, 0.32], [0.80, 0.42],
		[0.74, 0.55], [0.70, 0.66], [0.66, 0.52], [0.60, 0.42], [0.55, 0.30]],
	[[0.79, 0.70], [0.88, 0.68], [0.91, 0.78], [0.86, 0.86], [0.79, 0.82]],
]

var round_idx: int = 0
var total_points: int = 0
var order: Array = []
var state: String = "aim"  # aim | reveal | over
var time_left: float = ROUND_TIME
var pin: Vector2 = Vector2(-1, -1)
var last_points: int = 0
var last_dist: float = 0.0
var best_points: int = 0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
	return {"title": "Geography Pin Drop",
		"tagline": "How close can you pin it?",
		"howto": ["A place is named on the side panel.",
			"Tap the world map to drop your pin on it.",
			"Closer pins score more - 1000 for a bullseye!",
			"8 rounds. Score 3500+ to win the badge."],
		"bg": Color(0.08, 0.20, 0.34), "accent": Color(0.95, 0.45, 0.38),
		"accent2": Color(0.99, 0.82, 0.42)}

func start_game() -> void:
	round_idx = 0
	total_points = 0
	best_points = 0
	last_points = 0
	order = []
	for i in range(PLACES.size()):
		order.append(i)
	for i in range(order.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = int(order[i])
		order[i] = order[j]
		order[j] = tmp
	particles = []
	msg = "First place named. Drop your pin!"
	msg_t = 3.0
	_begin_round()
	_update_hud()

func _map_rect() -> Rect2:
	return Rect2(44.0, top_pad + 42.0, 902.0, 452.0)

func _place() -> Array:
	var idx: int = int(order[mini(round_idx, ROUNDS - 1)])
	var entry: Array = PLACES[idx]
	return entry

func place_name() -> String:
	return String(_place()[0])

func target_pos() -> Vector2:
	var r: Rect2 = _map_rect()
	var entry: Array = _place()
	return Vector2(r.position.x + float(entry[1]) * r.size.x,
		r.position.y + float(entry[2]) * r.size.y)

func _begin_round() -> void:
	state = "aim"
	time_left = ROUND_TIME
	pin = Vector2(-1, -1)
	last_points = 0
	last_dist = 0.0

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("ROUND %d/%d   POINTS %d   TARGET %d   %ds" % [
		mini(round_idx + 1, ROUNDS), ROUNDS, total_points, WIN_SCORE,
		int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _add(n: int) -> void:
	if ctx != null:
		ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220),
			rng.randf_range(-300, -40)), "t": 0.0, "col": col})

func points_for_distance(dist_px: float) -> int:
	return clampi(int(round(1000.0 * exp(-dist_px / 175.0))), 0, 1000)

func drop_pin(p: Vector2) -> int:
	if state != "aim":
		return -1
	var r: Rect2 = _map_rect()
	if not r.has_point(p):
		return -1
	pin = p
	last_dist = p.distance_to(target_pos())
	last_points = points_for_distance(last_dist)
	total_points += last_points
	best_points = maxi(best_points, last_points)
	_add(last_points)
	state = "reveal"
	if last_points >= 900:
		_sfx("coin", 1.15)
		msg = "Bullseye! %s pinned for %d points!" % [place_name(), last_points]
		_burst(target_pos(), Color(0.99, 0.85, 0.45), 30)
	elif last_points >= 550:
		_sfx("good")
		msg = "Close! %s was right there. +%d" % [place_name(), last_points]
		_burst(target_pos(), Color(0.55, 0.95, 0.65), 18)
	elif last_points >= 250:
		_sfx("pop")
		msg = "In the neighbourhood of %s. +%d" % [place_name(), last_points]
	else:
		_sfx("bad", 0.85)
		msg = "Way off - %s is marked in gold. +%d" % [place_name(), last_points]
	msg_t = 4.0
	_update_hud()
	return last_points

func _next_rect() -> Rect2:
	return Rect2(982.0, 540.0, 254.0, 92.0)

func next_round() -> bool:
	if state != "reveal":
		return false
	round_idx += 1
	if round_idx >= ROUNDS:
		state = "over"
		var won: bool = total_points >= WIN_SCORE
		_sfx("win" if won else "lose")
		_update_hud()
		if ctx != null:
			if won:
				ctx.end_game(true, "EXPLORER'S BADGE EARNED!")
			else:
				ctx.end_game(false, "LOST AT SEA - %d POINTS" % total_points)
		return true
	_begin_round()
	msg = "Round %d: find %s." % [round_idx + 1, place_name()]
	msg_t = 3.0
	_sfx("ui")
	_update_hud()
	return true

func process_game(delta: float) -> void:
	time += delta
	if msg_t > 0.0:
		msg_t -= delta
	if state == "aim":
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			# Time out: pin drops in the far corner, scoring ~nothing.
			var r: Rect2 = _map_rect()
			drop_pin(Vector2(r.position.x + 6.0, r.position.y + r.size.y - 6.0))
			msg = "Time up! %s is marked in gold." % place_name()
			msg_t = 4.0
		_update_hud()
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 620.0 * delta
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
	if state == "aim":
		if drop_pin(p) < 0:
			_sfx("ui", 0.7)
	elif state == "reveal":
		if _next_rect().has_point(p):
			next_round()
		else:
			_sfx("ui", 0.7)

func smoke_exercise() -> Dictionary:
	var pts: int = drop_pin(target_pos())
	var ok: bool = pts >= 950 and state == "reveal" and total_points >= 950
	return {"ok": ok, "points": pts, "place": place_name()}

func _draw_pin(p: Vector2, col: Color, label: String) -> void:
	var bob: float = sin(time * 4.0) * 3.0
	var tip: Vector2 = p
	var head: Vector2 = p + Vector2(0, -44.0 + bob)
	var tri := PackedVector2Array([head + Vector2(-17, 12), head + Vector2(17, 12), tip])
	draw_colored_polygon(tri, col)
	circ(head, 21, col)
	circ(head, 10, Color.WHITE)
	if label != "":
		txt(label, head.x, head.y - 34.0, 25, Color.WHITE, 300)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.10, 0.24, 0.42), Color(0.06, 0.14, 0.28))
	var r: Rect2 = _map_rect()
	# progress + round timer across the top
	rr(Rect2(44, top_pad + 8, 902, 20), Color(0, 0, 0, 0.45), 10)
	rr(Rect2(44, top_pad + 8, 902.0 * float(round_idx) / float(ROUNDS), 20),
		Color(0.99, 0.82, 0.42), 10)
	# ocean panel with graticule
	rr(Rect2(r.position.x, r.position.y + 8, r.size.x, r.size.y), Color(0, 0, 0, 0.35), 18)
	rr(r, Color(0.16, 0.42, 0.66), 18)
	for i in range(1, 8):
		var gx: float = r.position.x + r.size.x * float(i) / 8.0
		draw_line(Vector2(gx, r.position.y + 10), Vector2(gx, r.position.y + r.size.y - 10),
			Color(1, 1, 1, 0.14), 2.0)
	for i in range(1, 5):
		var gy: float = r.position.y + r.size.y * float(i) / 5.0
		draw_line(Vector2(r.position.x + 10, gy), Vector2(r.position.x + r.size.x - 10, gy),
			Color(1, 1, 1, 0.14), 2.0)
	# continents
	var land_cols: Array = [Color(0.42, 0.72, 0.42), Color(0.36, 0.68, 0.38),
		Color(0.55, 0.75, 0.45), Color(0.82, 0.70, 0.42), Color(0.48, 0.72, 0.40),
		Color(0.85, 0.62, 0.38)]
	for ci in range(CONTINENTS.size()):
		var pts := PackedVector2Array()
		var outline: Array = CONTINENTS[ci]
		for k in range(outline.size()):
			var pt: Array = outline[k]
			pts.append(Vector2(r.position.x + float(pt[0]) * r.size.x,
				r.position.y + float(pt[1]) * r.size.y))
		draw_colored_polygon(pts, land_cols[ci])
	# compass rose
	var comp: Vector2 = Vector2(r.position.x + 62.0, r.position.y + r.size.y - 58.0)
	ring(comp, 34, Color(1, 1, 1, 0.55), 3.0)
	star(comp, 30, Color(0.99, 0.85, 0.45, 0.9), time * 0.15)
	txt("N", comp.x, comp.y - 44.0, 24, Color.WHITE, 60)
	rr_outline(r, Color(0.99, 0.82, 0.42), 18, 4)
	# reveal: line from pin to truth, both pins
	if state == "reveal" or state == "over":
		if pin.x >= 0.0:
			var tp: Vector2 = target_pos()
			var steps: int = 18
			for i in range(steps):
				if i % 2 == 0:
					var a: Vector2 = pin.lerp(tp, float(i) / float(steps))
					var b: Vector2 = pin.lerp(tp, float(i + 1) / float(steps))
					draw_line(a, b, Color.WHITE, 4.0)
			ring(tp, 30.0 + sin(time * 5.0) * 5.0, Color(0.99, 0.85, 0.45), 5.0)
			_draw_pin(tp, Color(0.95, 0.72, 0.20), place_name())
			_draw_pin(pin, Color(0.92, 0.36, 0.32), "YOU")
	# side panel
	var panel := Rect2(966.0, top_pad + 42.0, 286.0, 452.0)
	rr(panel, Color(0.08, 0.16, 0.28, 0.96), 18)
	rr_outline(panel, Color(0.45, 0.75, 0.95), 18, 3)
	txt("FIND THIS PLACE", 1109, panel.position.y + 52, 25,
		Color(0.45, 0.85, 0.95), 270)
	txt(place_name(), 1109, panel.position.y + 118, 42, Color.WHITE, 274)
	txt("ROUND %d / %d" % [mini(round_idx + 1, ROUNDS), ROUNDS], 1109,
		panel.position.y + 176, 28, Color(1, 1, 1, 0.9), 260)
	txt("POINTS", 1109, panel.position.y + 232, 24, Color(0.99, 0.82, 0.42), 240)
	txt(str(total_points), 1109, panel.position.y + 290, 56,
		Color(0.99, 0.85, 0.45), 260)
	txt("Badge at %d" % WIN_SCORE, 1109, panel.position.y + 330, 24,
		Color(1, 1, 1, 0.85), 260)
	if state == "aim":
		var tfrac: float = clampf(time_left / ROUND_TIME, 0.0, 1.0)
		rr(Rect2(996, panel.position.y + 356, 226, 20), Color(0, 0, 0, 0.45), 10)
		rr(Rect2(996, panel.position.y + 356, 226.0 * tfrac, 20),
			Color(0.55, 0.95, 0.65) if time_left > 8.0 else Color(0.95, 0.42, 0.38), 10)
		txt("%d seconds" % int(ceil(time_left)), 1109, panel.position.y + 410, 26,
			Color.WHITE, 240)
	elif state == "reveal":
		txt("+%d points" % last_points, 1109, panel.position.y + 386, 34,
			Color(0.55, 0.95, 0.65), 260)
		var nr: Rect2 = _next_rect()
		rr(nr, Color(0.24, 0.62, 0.36), 18)
		rr_outline(nr, Color(0.55, 0.95, 0.65), 18, 4)
		var label: String = "FINISH" if round_idx >= ROUNDS - 1 else "NEXT PLACE"
		txt(label, nr.position.x + nr.size.x * 0.5, nr.position.y + 60, 34,
			Color.WHITE, nr.size.x - 16.0)
	for p in particles:
		var pd: Dictionary = p
		var pos2: Vector2 = pd["pos"]
		var col: Color = pd["col"]
		var a: float = 1.0 - float(pd["t"]) / 1.05
		circ(pos2, 6.0 * a + 2.0, Color(col.r, col.g, col.b, a))
	var pill := Rect2(44, H - 104, 902, 62)
	rr(pill, Color(0.06, 0.12, 0.22, 0.95), 16)
	var line: String = msg if msg_t > 0.0 and msg != "" else "Tap the map where you think it is."
	txt(line, 495, H - 64, 27, Color.WHITE, 870)

extends "res://scripts/game_base.gd"
## Penguin Parcel Chutes — tap a lane to hop its lowest parcel one chute right.

const COLORS := [Color(0.95, 0.35, 0.35), Color(0.30, 0.65, 1.0),
	Color(0.35, 0.90, 0.50), Color(1.0, 0.80, 0.25)]
const NAMES := ["RED", "BLUE", "GREEN", "YELLOW"]

var parcels: Array = []  # {lane, color, y, x, hop}
var lives: int = 3
var streak: int = 0
var best_streak: int = 0
var elapsed: float = 0.0
var spawn_t: float = 1.0
var bin_flash: Array = [0.0, 0.0, 0.0, 0.0]
var bin_good: Array = [true, true, true, true]
var particles: Array = []
var floaters: Array = []
var scroll: float = 0.0
var ended: bool = false
var hud_second: int = -1

func meta() -> Dictionary:
	return {"title": "Penguin Parcel Chutes", "tagline": "Sort the parcels. Mind the ice.",
		"howto": ["Parcels slide down 4 ice chutes to the bins below.",
			"TAP A LANE: its lowest parcel hops one chute RIGHT.",
			"From the far-right chute it wraps to the far left.",
			"Match parcel colour to bin colour. 3 wrong = game over."],
		"bg": Color(0.10, 0.22, 0.38), "accent": Color(0.45, 0.85, 1.0), "accent2": Color(1.0, 0.80, 0.25)}

func lane_x(l: int) -> float:
	return W * (0.195 + 0.203 * l)

func lane_w() -> float:
	return W * 0.175

func spawn_y() -> float:
	return top_pad + 78.0

func bin_y() -> float:
	return H - 108.0

func speed() -> float:
	return 92.0 + minf(elapsed * 1.15, 148.0)

func start_game() -> void:
	parcels.clear()
	lives = 3
	streak = 0
	best_streak = 0
	elapsed = 0.0
	spawn_t = 0.9
	bin_flash = [0.0, 0.0, 0.0, 0.0]
	bin_good = [true, true, true, true]
	particles.clear()
	floaters.clear()
	scroll = 0.0
	ended = false
	hud_second = -1
	ctx.set_hud("LIVES 3  STREAK 0")

func spawn_parcel(color: int, lane: int) -> void:
	parcels.append({"lane": lane, "color": color, "y": spawn_y(), "x": lane_x(lane), "hop": 0.0})

func shift_lane(lane: int) -> bool:
	# The one control: lowest (nearest the bins) parcel in the tapped lane hops right.
	var best := -1
	var best_y := -1.0
	for i in range(parcels.size()):
		var p: Dictionary = parcels[i]
		if p.lane == lane and p.y > best_y and p.y < bin_y() - 24.0:
			best = i
			best_y = p.y
	if best == -1:
		return false
	var p: Dictionary = parcels[best]
	p.lane = (int(p.lane) + 1) % 4
	p.hop = 1.0
	parcels[best] = p
	ctx.sfx("jump", 1.05)
	_burst(Vector2(p.x, p.y + 34), Color(0.85, 0.95, 1.0), 6)
	return true

func _burst(pos: Vector2, col: Color, n: int) -> void:
	for k in range(n):
		particles.append({"pos": pos, "vel": Vector2(rng.randf_range(-150, 150), rng.randf_range(-190, -30)),
			"life": rng.randf_range(0.35, 0.7), "color": col})

func _add_floater(pos: Vector2, s: String, col: Color) -> void:
	floaters.append({"pos": pos, "text": s, "life": 1.0, "color": col})

func _resolve(p: Dictionary) -> void:
	var lane: int = p.lane
	bin_flash[lane] = 0.55
	if p.color == lane:
		bin_good[lane] = true
		streak += 1
		best_streak = maxi(best_streak, streak)
		var gain := 100 + (streak - 1) * 15
		ctx.add_score(gain)
		ctx.sfx("coin", 1.0 + minf(streak * 0.04, 0.4))
		_add_floater(Vector2(lane_x(lane), bin_y() - 26), "+%d" % gain, Color(1.0, 0.92, 0.50))
		_burst(Vector2(lane_x(lane), bin_y() + 20), COLORS[lane], 14)
	else:
		bin_good[lane] = false
		streak = 0
		lives -= 1
		ctx.sfx("hurt")
		_add_floater(Vector2(lane_x(lane), bin_y() - 26), "WRONG BIN!", Color(1.0, 0.55, 0.48))
		_burst(Vector2(lane_x(lane), bin_y() + 20), Color(0.9, 0.95, 1.0), 12)
		if lives <= 0 and not ended:
			ended = true
			ctx.sfx("lose")
			ctx.end_game(ctx.score >= 1500, "CHUTES JAMMED")
	ctx.set_hud("LIVES %d  STREAK %d" % [maxi(lives, 0), streak])

func process_game(delta: float) -> void:
	super.process_game(delta)
	if ended:
		return
	elapsed += delta
	scroll = fmod(scroll + speed() * delta, 76.0)
	for i in range(4):
		bin_flash[i] = maxf(0.0, float(bin_flash[i]) - delta)
	# spawning: slow at first, faster and denser over time
	spawn_t -= delta
	if spawn_t <= 0.0:
		var blocked := false
		for p in parcels:
			if p.y < spawn_y() + 118.0:
				blocked = true
		if blocked:
			spawn_t = 0.35
		else:
			spawn_t = maxf(1.15, 2.7 - elapsed * 0.013) * rng.randf_range(0.85, 1.15)
			spawn_parcel(rng.randi_range(0, 3), rng.randi_range(0, 3))
			ctx.sfx("pop", 0.85)
	for i in range(parcels.size() - 1, -1, -1):
		var p: Dictionary = parcels[i]
		p.y += speed() * delta
		p.hop = maxf(0.0, float(p.hop) - delta * 2.6)
		p.x = lerpf(float(p.x), lane_x(int(p.lane)), minf(1.0, delta * 7.5))
		if p.y >= bin_y() + 26.0:
			parcels.remove_at(i)
			_resolve(p)
			if ended:
				return
		else:
			parcels[i] = p
	for i in range(particles.size() - 1, -1, -1):
		var pt: Dictionary = particles[i]
		pt.life -= delta
		pt.pos += pt.vel * delta
		pt.vel.y += 520.0 * delta
		if pt.life <= 0.0:
			particles.remove_at(i)
		else:
			particles[i] = pt
	for i in range(floaters.size() - 1, -1, -1):
		var f: Dictionary = floaters[i]
		f.life -= delta
		f.pos.y -= 48.0 * delta
		if f.life <= 0.0:
			floaters.remove_at(i)
		else:
			floaters[i] = f
	var sec := int(elapsed)
	if sec != hud_second:
		hud_second = sec
		ctx.set_hud("LIVES %d  STREAK %d" % [maxi(lives, 0), streak])

func handle_input(event: InputEvent) -> void:
	if not is_press(event) or ended:
		return
	var pos := press_pos(event)
	if pos.y < top_pad or pos.y > bin_y() + 6.0:
		return
	var lane := clampi(int(round((pos.x / W - 0.195) / 0.203)), 0, 3)
	if not shift_lane(lane):
		ctx.sfx("tap", 0.75)

func smoke_exercise() -> Dictionary:
	parcels.clear()
	lives = 3
	streak = 0
	ended = false
	elapsed = 0.0
	spawn_t = 99.0
	spawn_parcel(2, 0)  # green parcel in red chute: two hops right to green
	if not shift_lane(0) or not shift_lane(1):
		return {"ok": false, "reason": "shift failed"}
	var p: Dictionary = parcels[0]
	if int(p.lane) != 2:
		return {"ok": false, "reason": "wrong lane after hops"}
	p.y = bin_y() + 30.0
	p.x = lane_x(2)
	parcels[0] = p
	var before: int = ctx.score
	process_game(0.016)
	return {"ok": ctx.score > before and parcels.is_empty() and lives == 3 and streak == 1,
		"score": ctx.score}

func _shape_mark(center: Vector2, r: float, kind: int, col: Color) -> void:
	match kind:
		0:
			circ(center, r, col)
		1:
			draw_colored_polygon(PackedVector2Array([center + Vector2(0, -r), center + Vector2(r * 0.8, 0),
				center + Vector2(0, r), center + Vector2(-r * 0.8, 0)]), col)
		2:
			star(center, r * 1.1, col, 0.0)
		3:
			rr(Rect2(center - Vector2(r * 0.8, r * 0.8), Vector2(r * 1.6, r * 1.6)), col, int(r * 0.3))

func _penguin(center: Vector2, s: float, scarf: Color, wave: float) -> void:
	# flippers
	var flap := sin(time * 6.0 + wave) * 0.35
	draw_colored_polygon(PackedVector2Array([center + Vector2(-s * 0.62, -s * 0.1),
		center + Vector2(-s * (1.05 + flap * 0.3), s * 0.35), center + Vector2(-s * 0.5, s * 0.55)]),
		Color(0.13, 0.16, 0.24))
	draw_colored_polygon(PackedVector2Array([center + Vector2(s * 0.62, -s * 0.1),
		center + Vector2(s * (1.05 - flap * 0.3), s * 0.35), center + Vector2(s * 0.5, s * 0.55)]),
		Color(0.13, 0.16, 0.24))
	# body + belly (overlapping circles read as an egg body)
	circ(center + Vector2(0, s * 0.25), s * 0.78, Color(0.16, 0.20, 0.30))
	circ(center + Vector2(0, -s * 0.45), s * 0.58, Color(0.16, 0.20, 0.30))
	circ(center + Vector2(0, s * 0.38), s * 0.52, Color(0.97, 0.98, 1.0))
	circ(center + Vector2(0, -s * 0.38), s * 0.42, Color(0.97, 0.98, 1.0))
	# scarf
	rr(Rect2(center.x - s * 0.52, center.y - s * 0.08, s * 1.04, s * 0.30), scarf, int(s * 0.14))
	rr(Rect2(center.x + s * 0.28, center.y + s * 0.16, s * 0.26, s * 0.52), scarf.darkened(0.12), int(s * 0.1))
	# eyes + beak
	circ(center + Vector2(-s * 0.20, -s * 0.50), s * 0.085, Color(0.08, 0.10, 0.14))
	circ(center + Vector2(s * 0.20, -s * 0.50), s * 0.085, Color(0.08, 0.10, 0.14))
	draw_colored_polygon(PackedVector2Array([center + Vector2(-s * 0.17, -s * 0.34),
		center + Vector2(s * 0.17, -s * 0.34), center + Vector2(0, -s * 0.12)]), Color(1.0, 0.62, 0.20))
	# feet
	rr(Rect2(center.x - s * 0.55, center.y + s * 0.95, s * 0.45, s * 0.16), Color(1.0, 0.62, 0.20), int(s * 0.08))
	rr(Rect2(center.x + s * 0.10, center.y + s * 0.95, s * 0.45, s * 0.16), Color(1.0, 0.62, 0.20), int(s * 0.08))

func _draw() -> void:
	grad_bg(Color(0.16, 0.36, 0.58), Color(0.08, 0.20, 0.38))
	# distant ice hills + snow dots
	for i in range(7):
		var hx := i * W / 6.0
		circ(Vector2(hx, top_pad + 26), 120.0 + (i % 3) * 36.0, Color(0.75, 0.88, 0.98, 0.35))
	for i in range(26):
		var sx := fmod(i * 173.0 + time * 22.0, W)
		var sy := top_pad + fmod(i * 97.0 + time * 34.0, H - top_pad)
		circ(Vector2(sx, sy), 3.0, Color(1, 1, 1, 0.55))
	var lw := lane_w()
	# chutes
	for l in range(4):
		var x := lane_x(l)
		var top_y := top_pad + 34.0
		rr(Rect2(x - lw * 0.5, top_y, lw, bin_y() - top_y + 30), Color(0.78, 0.90, 0.99, 0.30), 26)
		rr_outline(Rect2(x - lw * 0.5, top_y, lw, bin_y() - top_y + 30), Color(0.90, 0.97, 1.0, 0.55), 26, 3)
		# scrolling chevrons show flow
		var cy := top_y + 26.0 + scroll
		while cy < bin_y() - 6.0:
			draw_polyline(PackedVector2Array([Vector2(x - 34, cy), Vector2(x, cy + 20), Vector2(x + 34, cy)]),
				Color(1, 1, 1, 0.28), 6.0, true)
			cy += 76.0
		# tap switch: arrow pill at chute head, pulses when a parcel waits in lane
		var has := false
		for p in parcels:
			if int(p.lane) == l:
				has = true
		var pulse := 0.5 + 0.5 * sin(time * 6.0) if has else 0.0
		var pill := Rect2(x - 58, top_pad + 40, 116, 44)
		rr(pill, Color(COLORS[l], 0.55 + pulse * 0.45), 22)
		rr_outline(pill, Color(1, 1, 1, 0.65 + pulse * 0.35), 22, 3)
		var ac := pill.get_center()
		draw_colored_polygon(PackedVector2Array([ac + Vector2(-8, -13), ac + Vector2(20, 0), ac + Vector2(-8, 13)]),
			Color.WHITE)
		rr(Rect2(ac.x - 30, ac.y - 6, 24, 12), Color.WHITE, 5)
	# dispatcher penguin watches from the left bank
	_penguin(Vector2(66, top_pad + 210), 52.0, Color(0.95, 0.35, 0.35), 0.0)
	txt("TAP A LANE", 66, top_pad + 330, 24, Color(1, 1, 1, 0.85))
	txt("hop right >>", 66, top_pad + 362, 22, Color(1, 1, 1, 0.70))
	txt("SPEED x%.1f" % (speed() / 92.0), W - 84, top_pad + 210, 26, Color(1, 1, 1, 0.85))
	txt("BEST x%d" % best_streak, W - 84, top_pad + 246, 26, Color(1.0, 0.90, 0.50, 0.9))
	for i in range(3):
		var hp := Vector2(W - 132 + i * 48, top_pad + 300)
		star(hp, 19.0, Color(1.0, 0.45, 0.45) if i < lives else Color(1, 1, 1, 0.22), 0.0)
	# parcels
	for p in parcels:
		var hop_arc := sin(clampf(float(p.hop), 0.0, 1.0) * PI) * 26.0
		var c := Vector2(float(p.x), float(p.y) - hop_arc)
		var col: Color = COLORS[int(p.color)]
		var matched: bool = int(p.color) == int(p.lane)
		if matched:
			ring(c, 56.0 + sin(time * 7.0) * 4.0, Color(0.55, 1.0, 0.60, 0.75))
		rr(Rect2(c.x - 46, c.y - 40, 92, 80), Color(0.82, 0.64, 0.42), 12)
		rr_outline(Rect2(c.x - 46, c.y - 40, 92, 80), Color(0.55, 0.40, 0.24), 12, 4)
		# coloured tape cross + label with shape mark
		rr(Rect2(c.x - 46, c.y - 11, 92, 22), col, 4)
		rr(Rect2(c.x - 11, c.y - 40, 22, 80), Color(col, 0.75), 4)
		circ(c, 27, Color(0.98, 0.97, 0.92))
		_shape_mark(c, 16.0, int(p.color), col)
	# bins + catcher penguins
	for l in range(4):
		var x := lane_x(l)
		var flash := clampf(float(bin_flash[l]) * 1.8, 0.0, 1.0)
		var col: Color = COLORS[l]
		if flash > 0.0:
			col = col.lerp(Color(0.55, 1.0, 0.60) if bin_good[l] else Color(1.0, 0.30, 0.28), flash)
		var br := Rect2(x - lw * 0.52, bin_y(), lw * 1.04, 88)
		draw_colored_polygon(PackedVector2Array([br.position + Vector2(6, 0),
			br.position + Vector2(br.size.x - 6, 0), br.position + Vector2(br.size.x - 26, br.size.y),
			br.position + Vector2(26, br.size.y)]), col.darkened(0.15))
		rr(Rect2(br.position.x - 6, br.position.y - 12, br.size.x + 12, 26), col, 12)
		_shape_mark(Vector2(x - 52, bin_y() + 50), 17.0, l, Color.WHITE)
		txt(NAMES[l], x + 26, bin_y() + 62, 30, Color.WHITE)
		_penguin(Vector2(x + lw * 0.52 + 6, bin_y() + 34), 30.0, COLORS[l], float(l) * 1.7)
	for pt in particles:
		var pcol: Color = pt.color
		circ(pt.pos, 6.0, Color(pcol, clampf(pt.life * 1.7, 0.0, 1.0)))
	for f in floaters:
		var fcol: Color = f.color
		txt(f.text, f.pos.x, f.pos.y, 36, Color(fcol, clampf(f.life, 0.0, 1.0)))

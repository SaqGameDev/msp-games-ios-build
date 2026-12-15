extends "res://scripts/game_base.gd"
## Rhythm Bakery — tap falling notes on the beat across 4 lanes.

const LANES := 4
const LANE_COLORS := [Color(1.0, 0.55, 0.65), Color(1.0, 0.80, 0.40),
	Color(0.55, 0.95, 0.70), Color(0.50, 0.80, 1.0)]

var day: int = 1
var song_t: float = 0.0
var beat: float = 0.5
var song_len: float = 46.0
var notes: Array = []  # {lane, hit, judged}
var combo: int = 0
var best_combo: int = 0
var oven: float = 70.0
var judgement: String = ""
var judge_t: float = 0.0
var lane_flash: Array = [0.0, 0.0, 0.0, 0.0]

func meta() -> Dictionary:
	return {"title": "Rhythm Bakery", "tagline": "Bake to the beat.",
		"howto": ["Pastries fall down four lanes.",
			"Tap a lane as its pastry crosses the counter line.",
			"Perfect taps build your combo. Misses cool the oven.",
			"Keep the oven hot until the song ends."],
		"bg": Color(0.29, 0.12, 0.21), "accent": Color(1.0, 0.67, 0.78), "accent2": Color(1.0, 0.89, 0.55)}

func lane_x(l: int) -> float:
	return W * (0.155 + 0.23 * l)

func hit_y() -> float:
	return H * 0.82

func start_game() -> void:
	day = 1
	_load_day()

func _load_day() -> void:
	song_t = 0.0
	beat = clampf(0.54 - day * 0.02, 0.38, 0.54)
	song_len = 44.0
	combo = 0
	oven = 70.0
	judgement = ""
	notes.clear()
	var crng := RandomNumberGenerator.new()
	crng.seed = 3000 + day * 91
	var t := 2.0
	while t < song_len - 2.0:
		var density := 0.62 + day * 0.04
		if crng.randf() < density:
			notes.append({"lane": crng.randi_range(0, LANES - 1), "hit": t, "judged": false})
			if day >= 3 and crng.randf() < 0.20:
				notes.append({"lane": crng.randi_range(0, LANES - 1), "hit": t + beat * 0.5, "judged": false})
		t += beat
	ctx.set_hud("DAY %d" % day)

func process_game(delta: float) -> void:
	super.process_game(delta)
	song_t += delta
	judge_t = maxf(0.0, judge_t - delta)
	for l in range(LANES):
		lane_flash[l] = maxf(0.0, lane_flash[l] - delta * 3.0)
	for n in notes:
		if not n.judged and song_t > n.hit + 0.20:
			n.judged = true
			combo = 0
			oven -= 7.0
			judgement = "MISS"
			judge_t = 0.6
			ctx.sfx("bad", 0.85)
	if oven <= 0.0:
		ctx.end_game(false, "THE OVEN WENT COLD")
		return
	if song_t >= song_len:
		ctx.add_score(int(oven) * 3 + best_combo * 10)
		ctx.sfx("win")
		day += 1
		if day > 7:
			ctx.end_game(true, "BAKERY LEGEND!")
		else:
			_load_day()

func tap_lane(l: int) -> bool:
	lane_flash[l] = 1.0
	var best: Dictionary = {}
	var best_dt := 0.21
	for n in notes:
		if n.judged or n.lane != l:
			continue
		var dt: float = absf(song_t - n.hit)
		if dt < best_dt:
			best_dt = dt
			best = n
	if best.is_empty():
		ctx.sfx("tap", 0.8)
		return false
	best.judged = true
	combo += 1
	best_combo = maxi(best_combo, combo)
	if best_dt <= 0.085:
		judgement = "PERFECT!"
		ctx.add_score(60 + combo * 2)
		oven = minf(100.0, oven + 2.4)
		ctx.sfx("coin", 1.0 + minf(combo * 0.012, 0.35))
	else:
		judgement = "GOOD"
		ctx.add_score(30 + combo)
		oven = minf(100.0, oven + 1.2)
		ctx.sfx("pop", 1.05)
	judge_t = 0.6
	return true

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		var p := press_pos(event)
		var l := clampi(int(p.x / W * LANES), 0, LANES - 1)
		tap_lane(l)

func smoke_exercise() -> Dictionary:
	notes.append({"lane": 1, "hit": song_t, "judged": false})
	var before: int = ctx.score
	var ok := tap_lane(1)
	return {"ok": ok and ctx.score > before, "score": ctx.score}

func _pastry(p: Vector2, col: Color, s: float) -> void:
	circ(p, s, col)
	circ(p + Vector2(-s * 0.45, s * 0.22), s * 0.62, col)
	circ(p + Vector2(s * 0.45, s * 0.22), s * 0.62, col)
	circ(p + Vector2(0, -s * 0.55), s * 0.34, Color(0.86, 0.16, 0.30))
	circ(p + Vector2(-s * 0.3, -s * 0.18), s * 0.13, Color(1, 1, 1, 0.75))

func _draw() -> void:
	grad_bg(Color(0.32, 0.14, 0.24), Color(0.18, 0.07, 0.17))
	var lane_w := W / LANES
	for l in range(LANES):
		var x := lane_x(l)
		var col: Color = LANE_COLORS[l]
		draw_rect(Rect2(l * lane_w + 4, top_pad, lane_w - 8, H - top_pad),
			Color(col, 0.10 + lane_flash[l] * 0.22))
		draw_line(Vector2(x, top_pad), Vector2(x, H), Color(col, 0.35), 3.0, true)
		# receptor
		ring(Vector2(x, hit_y()), 52, Color(col, 0.9), 6.0)
		circ(Vector2(x, hit_y()), 52, Color(col, lane_flash[l] * 0.35))
	# counter line
	draw_line(Vector2(0, hit_y()), Vector2(W, hit_y()), Color(1, 1, 1, 0.55), 4.0, true)
	# notes: fall so they reach hit_y exactly at hit time
	var fall_time := 2.1
	for n in notes:
		if n.judged:
			continue
		var dt: float = n.hit - song_t
		if dt > fall_time or dt < -0.2:
			continue
		var y := hit_y() - (dt / fall_time) * (hit_y() - top_pad - 40.0)
		_pastry(Vector2(lane_x(n.lane), y), LANE_COLORS[n.lane], 40)
	# judgement + combo
	if judge_t > 0.0:
		var jcol := Color(0.55, 1.0, 0.70) if judgement == "PERFECT!" else \
			(Color(1.0, 0.85, 0.45) if judgement == "GOOD" else Color(1.0, 0.45, 0.40))
		txt(judgement, W * 0.5, H * 0.34, 58, jcol)
	if combo >= 4:
		txt("%d COMBO" % combo, W * 0.5, H * 0.40, 42, Color.WHITE)
	# oven meter + song progress
	var mw := W - 160.0
	rr(Rect2(80, H - 96, mw, 20), Color(0, 0, 0, 0.45), 10)
	rr(Rect2(80, H - 96, mw * clampf(oven / 100.0, 0.0, 1.0), 20),
		Color(1.0, 0.55, 0.30) if oven > 30.0 else Color(1.0, 0.35, 0.30), 10)
	txt("OVEN", W * 0.5, H - 108, 24, Color(1, 1, 1, 0.75))
	rr(Rect2(80, H - 56, mw, 12), Color(0, 0, 0, 0.45), 6)
	rr(Rect2(80, H - 56, mw * clampf(song_t / song_len, 0.0, 1.0), 12), Color(1.0, 0.67, 0.78), 6)

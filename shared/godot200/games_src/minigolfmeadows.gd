extends "res://scripts/game_base.gd"
## Mini Golf Meadows — landscape 1280x720. Pull back anywhere to aim and
## set power, release to putt. Real rolling physics: friction, wall and
## bumper bounces, sand traps, water hazards (+1 stroke), sloped greens.
## 5 holes with pars; finish at or under par + 5 to win the meadow cup.

var hole: int = 1
var strokes: int = 0
var total_strokes: int = 0
var par_total: int = 0
var ball := Vector2(200, 400)
var vel := Vector2.ZERO
var last_shot := Vector2(200, 400)
var rolling: bool = false
var sunk: bool = false
var banner_t: float = -1.0
var aiming: bool = false
var aim_start := Vector2.ZERO
var aim_now := Vector2.ZERO
var splash_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

const COURSE := Rect2(56, 118, 1168, 548)
const BALL_R := 13.0
const CUP_R := 17.0
const FRICTION := 190.0
const MAX_POWER := 980.0
# each hole: tee, cup, par, walls [rect...], sand [rect...], water [rect...],
# slope {rect, accel} (accel Vector2.ZERO = flat)
const HOLES: Array = [
	{"tee": Vector2(180, 400), "cup": Vector2(1080, 400), "par": 2,
		"walls": [Rect2(560, 300, 36, 200)], "sand": [], "water": [],
		"slope": Rect2(0, 0, 0, 0), "accel": Vector2.ZERO},
	{"tee": Vector2(180, 560), "cup": Vector2(1090, 220), "par": 3,
		"walls": [Rect2(420, 118, 36, 300), Rect2(820, 380, 36, 286)],
		"sand": [Rect2(600, 470, 180, 110)], "water": [],
		"slope": Rect2(0, 0, 0, 0), "accel": Vector2.ZERO},
	{"tee": Vector2(180, 220), "cup": Vector2(1090, 560), "par": 3,
		"walls": [Rect2(620, 300, 240, 36)],
		"sand": [Rect2(300, 470, 170, 110)],
		"water": [Rect2(560, 430, 200, 236)],
		"slope": Rect2(0, 0, 0, 0), "accel": Vector2.ZERO},
	{"tee": Vector2(180, 400), "cup": Vector2(1100, 400), "par": 3,
		"walls": [Rect2(400, 118, 36, 250), Rect2(400, 470, 36, 196),
			Rect2(840, 118, 36, 250), Rect2(840, 470, 36, 196)],
		"sand": [Rect2(560, 330, 150, 140)], "water": [],
		"slope": Rect2(880, 118, 344, 548), "accel": Vector2(-95, 0)},
	{"tee": Vector2(170, 600), "cup": Vector2(1100, 190), "par": 4,
		"walls": [Rect2(360, 300, 36, 366), Rect2(640, 118, 36, 330),
			Rect2(920, 360, 36, 306)],
		"sand": [Rect2(740, 500, 160, 110)],
		"water": [Rect2(450, 150, 150, 120)],
		"slope": Rect2(56, 118, 330, 548), "accel": Vector2(0, 85)},
]

func meta() -> Dictionary:
	return {"title": "Mini Golf Meadows", "tagline": "Five holes. One tiny cup.",
		"howto": ["Pull back anywhere to aim: longer pull, more power.",
			"Release to putt. Watch sand, water and slopes!",
			"Water costs +1 stroke and drops you back.",
			"Sink all 5 holes at par +5 or better to win."],
		"bg": Color(0.14, 0.42, 0.24), "accent": Color(0.98, 0.82, 0.30),
		"accent2": Color(0.95, 0.45, 0.40)}

func start_game() -> void:
	hole = 1
	total_strokes = 0
	par_total = 0
	for h in HOLES:
		var d: Dictionary = h
		par_total += int(d["par"])
	_load_hole()

func _hole_data() -> Dictionary:
	var d: Dictionary = HOLES[hole - 1]
	return d

func _load_hole() -> void:
	var d: Dictionary = _hole_data()
	ball = d["tee"]
	last_shot = ball
	vel = Vector2.ZERO
	rolling = false
	sunk = false
	strokes = 0
	aiming = false
	banner_t = -1.0
	splash_t = 0.0
	particles = []
	var par: int = d["par"]
	msg = "Hole %d of 5 - par %d. Pull back and release to putt!" % [hole, par]
	msg_t = 3.2
	_update_hud()

func _update_hud() -> void:
	var d: Dictionary = _hole_data()
	var par: int = d["par"]
	var diff: int = total_strokes - _par_so_far()
	var diff_s: String = "E" if diff == 0 else ("%+d" % diff)
	ctx.set_hud("HOLE %d/5  PAR %d  STROKES %d  TOTAL %s" % [hole, par, strokes, diff_s])

func _par_so_far() -> int:
	var s: int = 0
	for i in range(hole - 1):
		var d: Dictionary = HOLES[i]
		s += int(d["par"])
	return s

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-200, 200),
			rng.randf_range(-280, -40)), "t": 0.0, "col": col})

func shoot(v: Vector2) -> bool:
	if rolling or sunk or banner_t >= 0.0:
		return false
	if v.length() < 60.0:
		return false
	last_shot = ball
	vel = v.limit_length(MAX_POWER)
	rolling = true
	strokes += 1
	ctx.sfx("hit", 0.9)
	_update_hud()
	return true

func _in_rects(p: Vector2, rects: Array) -> bool:
	for r in rects:
		var rect: Rect2 = r
		if rect.has_point(p):
			return true
	return false

func _hole_finished() -> void:
	var d: Dictionary = _hole_data()
	var par: int = d["par"]
	total_strokes += strokes
	var diff: int = strokes - par
	var label: String = "Par!"
	if diff <= -2:
		label = "EAGLE!"
	elif diff == -1:
		label = "BIRDIE!"
	elif diff == 1:
		label = "Bogey."
	elif diff >= 2:
		label = "+%d. Ouch." % diff
	var pts: int = maxi(100, 600 - diff * 200)
	ctx.add_score(pts)
	ctx.sfx("win" if diff <= 0 else "good")
	msg = "Hole %d: %d strokes (par %d) - %s +%d" % [hole, strokes, par, label, pts]
	msg_t = 2.4
	banner_t = 2.0
	_update_hud()

func _step_ball(delta: float) -> void:
	if not rolling:
		return
	var d: Dictionary = _hole_data()
	var cup: Vector2 = d["cup"]
	var sand: Array = d["sand"]
	var water: Array = d["water"]
	var walls: Array = d["walls"]
	var slope: Rect2 = d["slope"]
	var accel: Vector2 = d["accel"]
	# sub-step so fast balls cannot tunnel through walls or the cup
	var steps: int = maxi(1, int(vel.length() * delta / 8.0) + 1)
	var dt: float = delta / float(steps)
	for s in range(steps):
		if slope.size.x > 0.0 and slope.has_point(ball):
			vel += accel * dt
		var fric: float = FRICTION * (3.4 if _in_rects(ball, sand) else 1.0)
		var speed: float = vel.length()
		if speed > 0.0:
			vel = vel.normalized() * maxf(0.0, speed - fric * dt)
		ball += vel * dt
		# course edges
		if ball.x < COURSE.position.x + BALL_R:
			ball.x = COURSE.position.x + BALL_R
			vel.x = absf(vel.x) * 0.72
			ctx.sfx("tap", 0.8)
		elif ball.x > COURSE.position.x + COURSE.size.x - BALL_R:
			ball.x = COURSE.position.x + COURSE.size.x - BALL_R
			vel.x = -absf(vel.x) * 0.72
			ctx.sfx("tap", 0.8)
		if ball.y < COURSE.position.y + BALL_R:
			ball.y = COURSE.position.y + BALL_R
			vel.y = absf(vel.y) * 0.72
			ctx.sfx("tap", 0.8)
		elif ball.y > COURSE.position.y + COURSE.size.y - BALL_R:
			ball.y = COURSE.position.y + COURSE.size.y - BALL_R
			vel.y = -absf(vel.y) * 0.72
			ctx.sfx("tap", 0.8)
		# bumper walls (circle vs rect)
		for r in walls:
			var rect: Rect2 = r
			var closest := Vector2(clampf(ball.x, rect.position.x, rect.position.x + rect.size.x),
				clampf(ball.y, rect.position.y, rect.position.y + rect.size.y))
			var away: Vector2 = ball - closest
			var dist: float = away.length()
			if dist < BALL_R:
				if dist < 0.01:
					away = Vector2(0, -1)
					dist = 1.0
				var n: Vector2 = away / dist
				ball = closest + n * BALL_R
				if vel.dot(n) < 0.0:
					vel = vel.bounce(n) * 0.74
					ctx.sfx("hit", 1.15)
		# water hazard
		if _in_rects(ball, water):
			splash_t = 0.8
			strokes += 1
			ctx.sfx("bad")
			_burst(ball, Color(0.45, 0.80, 1.0), 16)
			ball = last_shot
			vel = Vector2.ZERO
			rolling = false
			msg = "SPLASH! +1 stroke, back to your last lie."
			msg_t = 2.4
			_update_hud()
			return
		# the cup: too hot and it lips out
		var cup_dist: float = ball.distance_to(cup)
		if cup_dist < CUP_R:
			if vel.length() < 300.0:
				ball = cup
				vel = Vector2.ZERO
				rolling = false
				sunk = true
				ctx.sfx("coin")
				_burst(cup, Color(1.0, 0.88, 0.35), 20)
				_hole_finished()
				return
			else:
				vel *= 0.55
				msg = "Too hot! It lipped out..."
				msg_t = 1.4
	if vel.length() < 14.0:
		vel = Vector2.ZERO
		rolling = false
		var d2: Dictionary = _hole_data()
		var par: int = d2["par"]
		if strokes >= par + 5 and not sunk:
			msg = "Picked up at +%d. Next hole!" % (strokes - par)
			msg_t = 2.2
			sunk = true
			_hole_finished()
		else:
			msg = "Stroke %d done. Line up the next putt." % strokes
			msg_t = 1.6
			_update_hud()

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if splash_t > 0.0:
		splash_t -= delta
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var v: Vector2 = d["vel"]
		v.y += 540.0 * delta
		d["vel"] = v
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + v * delta
		if float(d["t"]) < 0.9:
			kept.append(d)
	particles = kept
	if banner_t >= 0.0:
		banner_t -= delta
		if banner_t < 0.0:
			hole += 1
			if hole > 5:
				var diff: int = total_strokes - par_total
				if diff <= 5:
					ctx.end_game(true, "MEADOW CUP CHAMPION! (%+d)" % diff)
				else:
					ctx.end_game(false, "THE MEADOW WINS (%+d)" % diff)
			else:
				_load_hole()
		return
	_step_ball(delta)

func _aim_vector() -> Vector2:
	# pull back: shot goes opposite the drag, power grows with pull length
	var pull: Vector2 = aim_start - aim_now
	return pull * 3.1

func handle_input(event: InputEvent) -> void:
	if rolling or sunk or banner_t >= 0.0:
		return
	if is_press(event):
		aiming = true
		aim_start = press_pos(event)
		aim_now = aim_start
	elif event is InputEventScreenDrag and aiming:
		aim_now = press_pos(event)
	elif is_release(event) and aiming:
		aim_now = press_pos(event)
		aiming = false
		var v: Vector2 = _aim_vector()
		if v.length() >= 70.0:
			shoot(v)
		else:
			msg = "Pull back further for more power!"
			msg_t = 1.3
			ctx.sfx("ui")

func smoke_exercise() -> Dictionary:
	# place the ball on a clear line left of the cup and putt it in for real
	var d: Dictionary = _hole_data()
	var cup: Vector2 = d["cup"]
	ball = cup + Vector2(-115, 0)
	last_shot = ball
	vel = Vector2.ZERO
	rolling = false
	sunk = false
	var before_strokes: int = strokes
	var shot: bool = shoot(Vector2(275, 0))
	var guard: int = 0
	while rolling and guard < 300:
		_step_ball(1.0 / 60.0)
		guard += 1
	var ok: bool = shot and strokes == before_strokes + 1 and sunk
	return {"ok": ok, "sunk": sunk, "strokes": strokes, "hole": hole,
		"score": ctx.score}

# --- drawing ---
func _draw() -> void:
	grad_bg(Color(0.22, 0.55, 0.30), Color(0.13, 0.40, 0.22))
	# meadow flowers outside the course
	for i in range(40):
		var fx: float = fmod(float(i * 149 + 30), W)
		var fy: float = top_pad + fmod(float(i * 67 + 9), H - top_pad - 20.0)
		if COURSE.grow(6).has_point(Vector2(fx, fy)):
			continue
		var cols: Array = [Color(1.0, 0.85, 0.40), Color(0.98, 0.60, 0.72), Color(1, 1, 1)]
		var col: Color = cols[i % 3]
		circ(Vector2(fx, fy), 5, col)
		circ(Vector2(fx, fy), 2, Color(0.98, 0.70, 0.20))
	var d: Dictionary = _hole_data()
	var cup: Vector2 = d["cup"]
	var tee: Vector2 = d["tee"]
	var walls: Array = d["walls"]
	var sand: Array = d["sand"]
	var water: Array = d["water"]
	var slope: Rect2 = d["slope"]
	var accel: Vector2 = d["accel"]
	# course: mowing stripes + wooden rim
	rr(COURSE.grow(10), Color(0.45, 0.32, 0.20), 26)
	rr(COURSE, Color(0.34, 0.72, 0.38), 20)
	for i in range(9):
		if i % 2 == 0:
			continue
		var sx: float = COURSE.position.x + float(i) * COURSE.size.x / 9.0
		draw_rect(Rect2(sx, COURSE.position.y, COURSE.size.x / 9.0, COURSE.size.y),
			Color(1, 1, 1, 0.055))
	rr_outline(COURSE, Color(0.24, 0.55, 0.30), 20, 4)
	# slope zone with direction chevrons
	if slope.size.x > 0.0:
		rr(slope, Color(0.55, 0.85, 0.45, 0.35), 16)
		var dir: Vector2 = accel.normalized()
		var side := Vector2(-dir.y, dir.x)
		for i in range(4):
			var c: Vector2 = slope.get_center() + side * (float(i) - 1.5) * 90.0 \
				+ dir * sin(time * 2.4 + float(i)) * 10.0
			if not COURSE.has_point(c):
				continue
			draw_line(c - side * 26.0 - dir * 12.0, c + dir * 20.0,
				Color(1, 1, 1, 0.65), 7.0, true)
			draw_line(c + side * 26.0 - dir * 12.0, c + dir * 20.0,
				Color(1, 1, 1, 0.65), 7.0, true)
		txt("SLOPE", slope.get_center().x, slope.position.y + 34, 24,
			Color(1, 1, 1, 0.8), 200)
	# water
	for r in water:
		var rect: Rect2 = r
		rr(rect, Color(0.22, 0.58, 0.92), 18)
		rr_outline(rect, Color(0.55, 0.82, 1.0), 18, 4)
		for i in range(4):
			var wy: float = rect.position.y + 26.0 + float(i) * (rect.size.y - 44.0) / 3.0
			var wob: float = sin(time * 2.6 + float(i) * 1.8) * 8.0
			draw_arc(Vector2(rect.get_center().x + wob, wy), 30.0, 0.15 * PI, 0.85 * PI,
				18, Color(1, 1, 1, 0.55), 4.0, true)
	# sand
	for r in sand:
		var rect: Rect2 = r
		rr(rect, Color(0.95, 0.85, 0.58), 26)
		rr_outline(rect, Color(0.85, 0.72, 0.42), 26, 4)
		for i in range(14):
			var px: float = rect.position.x + fmod(float(i * 47 + 18), rect.size.x - 24.0) + 12.0
			var py: float = rect.position.y + fmod(float(i * 31 + 11), rect.size.y - 24.0) + 12.0
			circ(Vector2(px, py), 3.5, Color(0.82, 0.68, 0.40))
	# bumper walls: hedge blocks with flowers
	for r in walls:
		var rect: Rect2 = r
		rr(rect.grow(3), Color(0, 0, 0, 0.20), 14)
		rr(rect, Color(0.18, 0.48, 0.26), 12)
		rr(Rect2(rect.position, Vector2(rect.size.x, 16)), Color(0.28, 0.62, 0.34), 12)
		var n: int = maxi(2, int(maxf(rect.size.x, rect.size.y) / 44.0))
		for i in range(n):
			var t: float = (float(i) + 0.5) / float(n)
			var p: Vector2 = rect.position + Vector2(rect.size.x * t, rect.size.y * t) \
				if rect.size.x > rect.size.y else rect.position + Vector2(rect.size.x * 0.5, rect.size.y * t)
			circ(p, 6, Color(0.98, 0.62, 0.74))
			circ(p, 2.5, Color(1.0, 0.88, 0.40))
	# tee marker
	circ(tee, 20, Color(1, 1, 1, 0.30))
	ring(tee, 20, Color(1, 1, 1, 0.65), 3.0)
	# cup + flag
	circ(cup + Vector2(0, 4), CUP_R + 5.0, Color(0, 0, 0, 0.22))
	circ(cup, CUP_R, Color(0.10, 0.14, 0.12))
	ring(cup, CUP_R, Color(1, 1, 1, 0.85), 3.5)
	var wave: float = sin(time * 4.0) * 6.0
	draw_line(cup, cup + Vector2(0, -86), Color(0.92, 0.92, 0.95), 5.0, true)
	draw_colored_polygon(PackedVector2Array([
		cup + Vector2(0, -86), cup + Vector2(52, -72 + wave), cup + Vector2(0, -56)]),
		Color(0.94, 0.34, 0.30))
	txt("%d" % hole, cup.x + 18, cup.y - 62 + wave * 0.5, 26, Color.WHITE, 60)
	# aim preview: dotted line + power meter
	if aiming and not rolling and not sunk:
		var v: Vector2 = _aim_vector()
		var power: float = clampf(v.length() / MAX_POWER, 0.0, 1.0)
		if v.length() > 30.0:
			var dir: Vector2 = v.normalized()
			for i in range(1, 11):
				var p: Vector2 = ball + dir * float(i) * (26.0 + power * 34.0)
				if not COURSE.has_point(p):
					break
				circ(p, 7.0 - float(i) * 0.45, Color(1, 1, 1, 0.85 - float(i) * 0.06))
			# pull-back rubber band
			draw_line(ball, aim_now, Color(1, 1, 1, 0.40), 4.0, true)
			circ(aim_now, 12, Color(1, 1, 1, 0.55))
		var meter := Rect2(76, COURSE.position.y + COURSE.size.y - 44, 260, 20)
		rr(meter, Color(0, 0, 0, 0.45), 10)
		var pcol: Color = Color(0.45, 0.90, 0.50).lerp(Color(0.95, 0.35, 0.28), power)
		rr(Rect2(meter.position, Vector2(meter.size.x * power, meter.size.y)), pcol, 10)
		txt("POWER", 206, meter.position.y - 6, 22, Color.WHITE, 200)
	# ball (shrinks into the cup when sunk)
	if not sunk or banner_t >= 0.0:
		var br: float = BALL_R * (0.45 if sunk else 1.0)
		circ(ball + Vector2(3, 5), br, Color(0, 0, 0, 0.25))
		circ(ball, br, Color(0.99, 0.99, 1.0))
		circ(ball + Vector2(-4, -5), br * 0.38, Color(1, 1, 1, 0.9))
		circ(ball + Vector2(4, 3), 2.6, Color(0.75, 0.78, 0.85))
		circ(ball + Vector2(-2, 6), 2.6, Color(0.75, 0.78, 0.85))
		if not rolling and not sunk and not aiming:
			ring(ball, 24.0 + sin(time * 4.0) * 4.0, Color(1, 1, 1, 0.75), 4.0)
	if splash_t > 0.0:
		txt("SPLASH!", 640, 380, 58, Color(0.55, 0.85, 1.0), 500)
	# particles
	for p in particles:
		var pd: Dictionary = p
		var pos: Vector2 = pd["pos"]
		var col: Color = pd["col"]
		var a: float = 1.0 - float(pd["t"]) / 0.9
		star(pos, 11.0 * a + 3.0, Color(col.r, col.g, col.b, a))
	# scorecard strip
	var card_y: float = H - 44.0
	for i in range(5):
		var hd: Dictionary = HOLES[i]
		var hpar: int = hd["par"]
		var cx: float = 96.0 + float(i) * 86.0
		var done_hole: bool = i + 1 < hole or (i + 1 == hole and sunk)
		var bg: Color = Color(0.98, 0.82, 0.30) if i + 1 == hole else Color(0, 0, 0, 0.38)
		rr(Rect2(cx - 38, card_y - 26, 76, 40), bg, 12)
		var tc: Color = Color(0.20, 0.16, 0.04) if i + 1 == hole else Color.WHITE
		txt("H%d p%d%s" % [i + 1, hpar, " ✓" if done_hole else ""], cx, card_y + 3, 23, tc, 80)
	# message pill
	var pill := Rect2(560, H - 72, 680, 56)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.10, 0.30, 0.16, 0.94), 20)
		txt(msg, 900, H - 36, 26, Color.WHITE, 660)
	else:
		rr(pill, Color(0, 0, 0, 0.36), 20)
		txt("Pull back to aim, release to putt.", 900, H - 36, 26,
			Color(1, 1, 1, 0.95), 660)
	if banner_t >= 0.0 and hole <= 5:
		txt("HOLE %d DONE!" % hole, 640, 340, 62, Color(1.0, 0.92, 0.45), 700)

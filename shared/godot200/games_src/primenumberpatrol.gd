extends "res://scripts/game_base.gd"
## Prime Number Patrol — portrait 720x1280. Number badges drift down the
## patrol road. Tap only the prime badges (numbers with exactly two
## divisors: 1 and themselves). Tapping a composite, or letting a prime
## slip past the checkpoint, costs a heart. Catch 12 primes to level up:
## bigger numbers, faster badges. Catch 36 to win the shift.

const LANES: Array = [110.0, 270.0, 450.0, 610.0]
const LEVEL_MAX: Array = [30, 60, 99]
const LEVEL_SPEED: Array = [165.0, 205.0, 250.0]
const LEVEL_SPAWN: Array = [0.95, 0.78, 0.64]
const GOAL: int = 36

var level: int = 0
var hearts: int = 3
var caught: int = 0
var caught_level: int = 0
var streak: int = 0
var time_left: float = 150.0
var state: String = "play"
var state_t: float = 0.0
var badges: Array = []   # {pos, num, speed, wob, flash}
var spawn_t: float = 0.4
var road_off: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
	return {"title": "Prime Number Patrol",
		"tagline": "Tap the primes, wave the rest through!",
		"howto": ["Number badges drift down the patrol road.",
			"Tap only primes: 2, 3, 5, 7, 11, 13 and so on.",
			"1 is NOT prime. Composites cost a heart if tapped.",
			"Letting a prime escape also costs a heart. Catch 36!"],
		"bg": Color(0.07, 0.10, 0.26), "accent": Color(0.99, 0.80, 0.35),
		"accent2": Color(0.45, 0.85, 0.95)}

func start_game() -> void:
	level = 0
	hearts = 3
	caught = 0
	caught_level = 0
	streak = 0
	time_left = 150.0
	state = "play"
	badges = []
	particles = []
	spawn_t = 0.35
	road_off = 0.0
	msg = "Shift started! Tap the prime badges only."
	msg_t = 3.0
	_update_hud()

func is_prime(n: int) -> bool:
	if n < 2:
		return false
	var d: int = 2
	while d * d <= n:
		if n % d == 0:
			return false
		d += 1
	return true

func _random_prime() -> int:
	var hi: int = int(LEVEL_MAX[level])
	var pool: Array = []
	for n in range(2, hi + 1):
		if is_prime(n):
			pool.append(n)
	return int(pool[rng.randi_range(0, pool.size() - 1)])

func _random_composite() -> int:
	var hi: int = int(LEVEL_MAX[level])
	# Level 2+ sneaks in the number 1, the classic prime impostor.
	if level >= 1 and rng.randf() < 0.14:
		return 1
	var pool: Array = []
	for n in range(4, hi + 1):
		if not is_prime(n):
			pool.append(n)
	return int(pool[rng.randi_range(0, pool.size() - 1)])

func _spawn_badge(force_num: int = -1, at: Vector2 = Vector2(-1, -1)) -> void:
	var num: int = force_num
	if num < 0:
		if rng.randf() < 0.46:
			num = _random_prime()
		else:
			num = _random_composite()
	var lane_x: float = float(LANES[rng.randi_range(0, LANES.size() - 1)])
	var pos: Vector2 = at
	if pos.x < 0.0:
		pos = Vector2(lane_x, top_pad + 176.0)
	var speed: float = float(LEVEL_SPEED[level]) * rng.randf_range(0.85, 1.18)
	badges.append({"pos": pos, "num": num, "speed": speed,
		"wob": rng.randf_range(0.0, TAU), "flash": 0.0})

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("PRIMES %d/%d   LEVEL %d   HEARTS %d   %ds" % [caught, GOAL,
		level + 1, hearts, int(ceil(maxf(time_left, 0.0)))])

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

func _lose_heart(why: String) -> void:
	hearts -= 1
	streak = 0
	_sfx("hurt")
	msg = why
	msg_t = 2.6
	_update_hud()
	if hearts <= 0 and state == "play":
		state = "over"
		if ctx != null:
			ctx.end_game(false, "PATROL OVERWHELMED")

func tap_at(p: Vector2) -> bool:
	if state != "play":
		return false
	var best_i: int = -1
	var best_d: float = 92.0
	for i in range(badges.size()):
		var d: Dictionary = badges[i]
		var pos: Vector2 = d["pos"]
		var dist: float = p.distance_to(pos)
		if dist < best_d:
			best_d = dist
			best_i = i
	if best_i < 0:
		_sfx("ui", 0.7)
		return false
	var badge: Dictionary = badges[best_i]
	var num: int = int(badge["num"])
	var bpos: Vector2 = badge["pos"]
	badges.remove_at(best_i)
	if is_prime(num):
		caught += 1
		caught_level += 1
		streak += 1
		var pts: int = 40 + level * 20
		_add(pts)
		_sfx("coin", 0.95 + float(mini(streak, 8)) * 0.05)
		_burst(bpos, Color(0.99, 0.85, 0.40), 16)
		msg = "%d is prime! +%d" % [num, pts]
		msg_t = 1.6
		if streak > 0 and streak % 5 == 0:
			_add(75)
			_sfx("power")
			msg = "Streak of %d! Bonus +75" % streak
			msg_t = 2.0
		if caught >= GOAL:
			state = "over"
			_update_hud()
			if ctx != null:
				ctx.end_game(true, "PRIME PATROL CHAMPION!")
			return true
		if caught_level >= 12 and level < 2:
			level += 1
			caught_level = 0
			state = "levelup"
			state_t = 1.8
			_sfx("win", 1.0 + float(level) * 0.08)
			msg = "Level %d! Numbers up to %d, badges faster!" % [level + 1,
				int(LEVEL_MAX[level])]
			msg_t = 2.6
			_burst(Vector2(W * 0.5, H * 0.42), Color(0.55, 0.95, 0.65), 34)
		_update_hud()
		return true
	_burst(bpos, Color(0.95, 0.42, 0.38), 14)
	if num == 1:
		_lose_heart("1 is not prime - it has only one divisor!")
	else:
		_lose_heart("%d is not prime - it divides evenly by smaller numbers." % num)
	return false

func process_game(delta: float) -> void:
	time += delta
	road_off = fmod(road_off + delta * 150.0, 120.0)
	if msg_t > 0.0:
		msg_t -= delta
	if state == "levelup":
		state_t -= delta
		if state_t <= 0.0:
			state = "play"
	if state == "play":
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			state = "over"
			_update_hud()
			if ctx != null:
				ctx.end_game(false, "SHIFT ENDED - %d PRIMES" % caught)
			return
		spawn_t -= delta
		if spawn_t <= 0.0 and badges.size() < 9:
			spawn_t = float(LEVEL_SPAWN[level]) * rng.randf_range(0.8, 1.2)
			_spawn_badge()
		for i in range(badges.size() - 1, -1, -1):
			var d: Dictionary = badges[i]
			var pos: Vector2 = d["pos"]
			pos.y += float(d["speed"]) * delta
			pos.x += sin(time * 2.2 + float(d["wob"])) * 16.0 * delta
			d["pos"] = pos
			if pos.y > H - 118.0:
				var num: int = int(d["num"])
				badges.remove_at(i)
				if is_prime(num):
					_burst(Vector2(pos.x, H - 130.0), Color(0.95, 0.42, 0.38), 12)
					_lose_heart("Prime %d slipped past the checkpoint!" % num)
					if state != "play":
						break
				else:
					_add(5)
					_sfx("pop", 0.75)
		_update_hud()
	var kept: Array = []
	for p in particles:
		var d2: Dictionary = p
		d2["t"] = float(d2["t"]) + delta
		var vel: Vector2 = d2["vel"]
		vel.y += 600.0 * delta
		d2["vel"] = vel
		var pos2: Vector2 = d2["pos"]
		d2["pos"] = pos2 + vel * delta
		if float(d2["t"]) < 1.05:
			kept.append(d2)
	particles = kept

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
	# Verify the prime test itself, then tap a guaranteed prime badge.
	var math_ok: bool = is_prime(2) and is_prime(97) and not is_prime(1) \
		and not is_prime(91) and not is_prime(51) and is_prime(29)
	var before: int = caught
	_spawn_badge(13, Vector2(W * 0.5, H * 0.5))
	var tapped: bool = tap_at(Vector2(W * 0.5, H * 0.5))
	return {"ok": math_ok and tapped and caught == before + 1,
		"caught": caught, "level": level + 1}

func _draw_badge(pos: Vector2, num: int, wob: float) -> void:
	var bob: float = sin(time * 3.0 + wob) * 4.0
	var c: Vector2 = pos + Vector2(0, bob)
	# shield body
	var shield := PackedVector2Array()
	for i in range(24):
		var t: float = float(i) / 24.0
		var ang: float = t * TAU
		var rx: float = 56.0
		var ry: float = 62.0
		var px: float = c.x + cos(ang) * rx
		var py: float = c.y + sin(ang) * ry
		if sin(ang) > 0.55:
			px = lerpf(px, c.x, (sin(ang) - 0.55) * 1.1)
			py += (sin(ang) - 0.55) * 26.0
		shield.append(Vector2(px, py))
	draw_colored_polygon(shield, Color(0, 0, 0, 0.35))
	var shield2 := PackedVector2Array()
	for p in shield:
		shield2.append(p + Vector2(0, -6))
	draw_colored_polygon(shield2, Color(0.16, 0.26, 0.58))
	# gold rim: redraw shield scaled down in gold, then navy core
	var rim := PackedVector2Array()
	for p in shield2:
		rim.append(c + Vector2(0, -6) + (p - c - Vector2(0, -6)) * 0.88)
	draw_colored_polygon(rim, Color(0.99, 0.80, 0.35))
	var core := PackedVector2Array()
	for p in shield2:
		core.append(c + Vector2(0, -6) + (p - c - Vector2(0, -6)) * 0.76)
	draw_colored_polygon(core, Color(0.13, 0.22, 0.50))
	star(c + Vector2(0, -34), 13, Color(0.99, 0.85, 0.45), time * 0.8 + wob)
	txt(str(num), c.x, c.y + 24, 52, Color.WHITE, 104)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.08, 0.12, 0.32), Color(0.16, 0.24, 0.48))
	# road
	rr(Rect2(36, top_pad + 8, W - 72, H - top_pad - 8), Color(0.16, 0.17, 0.24), 18)
	rr(Rect2(36, top_pad + 8, 14, H - top_pad - 8), Color(0.99, 0.80, 0.35, 0.8), 7)
	rr(Rect2(W - 50, top_pad + 8, 14, H - top_pad - 8), Color(0.99, 0.80, 0.35, 0.8), 7)
	for lane in range(3):
		var lx: float = 180.0 + float(lane) * 180.0
		var y: float = top_pad + 20.0 - road_off
		while y < H - 110.0:
			rr(Rect2(lx - 5, y, 10, 58), Color(1, 1, 1, 0.35), 5)
			y += 120.0
	# street lamps
	for i in range(4):
		var ly: float = top_pad + 150.0 + float(i) * 260.0
		for lx2 in [22.0, W - 22.0]:
			circ(Vector2(lx2, ly), 26, Color(1.0, 0.88, 0.50, 0.20))
			circ(Vector2(lx2, ly), 9, Color(1.0, 0.90, 0.55))
	# checkpoint barrier at the bottom
	rr(Rect2(36, H - 112, W - 72, 16), Color(0.92, 0.36, 0.32), 8)
	for i in range(8):
		var bx: float = 60.0 + float(i) * 80.0
		var stripe := PackedVector2Array([Vector2(bx, H - 112), Vector2(bx + 34, H - 112),
			Vector2(bx + 18, H - 96), Vector2(bx - 16, H - 96)])
		draw_colored_polygon(stripe, Color.WHITE)
	txt("CHECKPOINT - PRIMES MUST NOT PASS", W * 0.5, H - 66, 25,
		Color(1, 1, 1, 0.92), 640)
	# progress + hearts + timer
	rr(Rect2(60, top_pad + 18, W - 120, 20), Color(0, 0, 0, 0.45), 10)
	rr(Rect2(60, top_pad + 18, (W - 120.0) * float(caught) / float(GOAL), 20),
		Color(0.55, 0.95, 0.65), 10)
	for i in range(3):
		var hx: float = 76.0 + float(i) * 48.0
		var hcol: Color = Color(0.92, 0.36, 0.42) if i < hearts else Color(1, 1, 1, 0.22)
		circ(Vector2(hx - 10, top_pad + 66), 13, hcol)
		circ(Vector2(hx + 10, top_pad + 66), 13, hcol)
		var tri := PackedVector2Array([Vector2(hx - 21, top_pad + 74),
			Vector2(hx + 21, top_pad + 74), Vector2(hx, top_pad + 102)])
		draw_colored_polygon(tri, hcol)
	var tfrac: float = clampf(time_left / 150.0, 0.0, 1.0)
	rr(Rect2(240, top_pad + 56, 420, 18), Color(0, 0, 0, 0.45), 9)
	rr(Rect2(240, top_pad + 56, 420.0 * tfrac, 18),
		Color(0.45, 0.85, 0.95) if time_left > 25.0 else Color(0.95, 0.42, 0.38), 9)
	txt("LEVEL %d - NUMBERS TO %d" % [level + 1, int(LEVEL_MAX[level])],
		450, top_pad + 104, 24, Color(1, 1, 1, 0.9), 440)
	if streak >= 3:
		txt("STREAK x%d" % streak, 130, top_pad + 132, 26,
			Color(0.99, 0.85, 0.45), 220)
	for d in badges:
		var bd: Dictionary = d
		var pos: Vector2 = bd["pos"]
		_draw_badge(pos, int(bd["num"]), float(bd["wob"]))
	for p in particles:
		var pd: Dictionary = p
		var pos2: Vector2 = pd["pos"]
		var col: Color = pd["col"]
		var a: float = 1.0 - float(pd["t"]) / 1.05
		circ(pos2, 6.0 * a + 2.0, Color(col.r, col.g, col.b, a))
	if state == "levelup":
		rr(Rect2(90, H * 0.38, W - 180, 130), Color(0.08, 0.16, 0.38, 0.95), 20)
		rr_outline(Rect2(90, H * 0.38, W - 180, 130), Color(0.99, 0.80, 0.35), 20, 4)
		txt("LEVEL %d!" % (level + 1), W * 0.5, H * 0.38 + 62, 54,
			Color(0.99, 0.85, 0.45), 520)
		txt("Numbers up to %d" % int(LEVEL_MAX[level]), W * 0.5, H * 0.38 + 104,
			30, Color.WHITE, 520)
	var pill := Rect2(50, H - 196, W - 100, 48)
	rr(pill, Color(0.06, 0.10, 0.28, 0.94), 14)
	var line: String = msg if msg_t > 0.0 and msg != "" else "Prime = only 1 and itself divide it."
	txt(line, W * 0.5, H - 164, 25, Color.WHITE, W - 130.0)

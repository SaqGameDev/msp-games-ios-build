extends "res://scripts/game_base.gd"
## Traffic Tango — landscape 1280x720. Cars stream through a 4-way
## intersection; tap a car to stop or release it so nobody collides.
## Score for every car that exits. 3 crashes ends the dance. 5 levels.

var level: int = 1
var strikes: int = 0
var exited: int = 0
var quota: int = 14
var cars: Array = []           # {dir, pos, speed, base, stopped, col, near_cd}
var spawn_t: float = 0.0
var banner_t: float = -1.0
var shake_t: float = 0.0
var near_cd_global: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []      # {pos, vel, t, col}
var lrng := RandomNumberGenerator.new()

const CENTER := Vector2(640, 360)
const ROAD_HALF := 104.0       # half width of each road
const CAR_LEN := 82.0
const CAR_WID := 42.0
# dir 0: west->east (lane y 412), 1: east->west (y 308),
# dir 2: north->south (lane x 588), 3: south->north (x 692)
const LANE_POS: Array = [Vector2(-70, 412), Vector2(1350, 308),
	Vector2(588, -70), Vector2(692, 790)]
const DIR_VEC: Array = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
const CAR_COLORS: Array = [Color(0.92, 0.32, 0.30), Color(0.28, 0.55, 0.95),
	Color(0.98, 0.78, 0.22), Color(0.35, 0.80, 0.45), Color(0.90, 0.50, 0.78),
	Color(0.30, 0.82, 0.85), Color(0.96, 0.55, 0.22), Color(0.65, 0.50, 0.95)]

func meta() -> Dictionary:
	return {"title": "Traffic Tango", "tagline": "You are the traffic light now.",
		"howto": ["Cars stream through the crossing from all sides.",
			"Tap a car to STOP it. Tap again to let it GO.",
			"Every car that exits safely scores. Near misses bonus!",
			"Clear the quota on 5 levels. 3 crashes and it's over."],
		"bg": Color(0.16, 0.30, 0.22), "accent": Color(0.98, 0.80, 0.25),
		"accent2": Color(0.92, 0.35, 0.32)}

func start_game() -> void:
	level = 1
	strikes = 0
	_load_level()

func _spawn_interval() -> float:
	return maxf(0.85, 2.3 - float(level) * 0.30)

func _car_speed() -> float:
	return 128.0 + float(level) * 20.0

func _load_level() -> void:
	quota = 10 + level * 4
	exited = 0
	cars = []
	particles = []
	banner_t = -1.0
	shake_t = 0.0
	near_cd_global = 0.0
	lrng.seed = 1500 + level * 733
	spawn_t = 1.2
	# two starter cars on crossing paths so the dance begins at once
	spawn_car(0)
	spawn_car(2)
	msg = "Level %d: get %d cars through safely!" % [level, quota]
	msg_t = 3.0
	_update_hud()

func _update_hud() -> void:
	ctx.set_hud("LEVEL %d/5   THROUGH %d/%d   CRASHES %d/3" % [level, exited, quota, strikes])

func spawn_car(dir: int) -> bool:
	var start: Vector2 = LANE_POS[dir]
	for c in cars:
		var d: Dictionary = c
		if int(d["dir"]) == dir:
			var pos: Vector2 = d["pos"]
			if pos.distance_to(start) < 150.0:
				return false
	var base: float = _car_speed() * lrng.randf_range(0.88, 1.12)
	cars.append({"dir": dir, "pos": start, "speed": base, "base": base,
		"stopped": false, "col": lrng.randi_range(0, CAR_COLORS.size() - 1),
		"near_cd": 0.0, "honk": lrng.randf_range(0.0, TAU)})
	return true

func _spawn_random() -> void:
	var dirs: Array = [0, 1, 2, 3]
	for i in range(dirs.size() - 1, 0, -1):
		var j: int = lrng.randi_range(0, i)
		var tmp: int = dirs[i]
		dirs[i] = dirs[j]
		dirs[j] = tmp
	for v in dirs:
		var dir: int = v
		if spawn_car(dir):
			return

func toggle_car(i: int) -> bool:
	if i < 0 or i >= cars.size() or banner_t >= 0.0:
		return false
	var c: Dictionary = cars[i]
	c["stopped"] = not bool(c["stopped"])
	cars[i] = c
	if bool(c["stopped"]):
		ctx.sfx("tap", 0.8)
		msg = "STOP! Brake lights on."
	else:
		ctx.sfx("tap", 1.25)
		msg = "GO! Rolling again."
	msg_t = 1.1
	return true

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220),
			rng.randf_range(-260, 40)), "t": 0.0, "col": col})

func _in_intersection(pos: Vector2) -> bool:
	return absf(pos.x - CENTER.x) < ROAD_HALF + 26.0 and absf(pos.y - CENTER.y) < ROAD_HALF + 26.0

func _level_done() -> void:
	var bonus: int = 300 + level * 150
	ctx.add_score(bonus)
	ctx.sfx("win")
	banner_t = 1.9
	msg = "Traffic flowing! Bonus +%d" % bonus
	msg_t = 1.9

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if shake_t > 0.0:
		shake_t -= delta
	if near_cd_global > 0.0:
		near_cd_global -= delta
	var kept_p: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 560.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.9:
			kept_p.append(d)
	particles = kept_p
	if banner_t >= 0.0:
		banner_t -= delta
		if banner_t < 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "TRAFFIC TANGO MASTER!")
			else:
				_load_level()
		return
	# spawning
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = _spawn_interval() * lrng.randf_range(0.8, 1.25)
		_spawn_random()
	# movement with queueing behind the car ahead
	for i in range(cars.size()):
		var c: Dictionary = cars[i]
		var dir: int = c["dir"]
		var pos: Vector2 = c["pos"]
		var fwd: Vector2 = DIR_VEC[dir]
		var target: float = 0.0 if bool(c["stopped"]) else float(c["base"])
		for j in range(cars.size()):
			if j == i:
				continue
			var o: Dictionary = cars[j]
			if int(o["dir"]) != dir:
				continue
			var opos: Vector2 = o["pos"]
			var gap: float = (opos - pos).dot(fwd)
			if gap > 0.0 and gap < CAR_LEN + 34.0:
				target = minf(target, float(o["speed"]) * clampf((gap - CAR_LEN) / 34.0, 0.0, 1.0))
		var speed: float = c["speed"]
		var accel: float = 340.0 if target < speed else 190.0
		speed = move_toward(speed, target, accel * delta)
		c["speed"] = speed
		c["pos"] = pos + fwd * speed * delta
		if float(c["near_cd"]) > 0.0:
			c["near_cd"] = float(c["near_cd"]) - delta
		cars[i] = c
	# exits
	var kept: Array = []
	for c in cars:
		var d: Dictionary = c
		var pos: Vector2 = d["pos"]
		if pos.x < -110.0 or pos.x > 1390.0 or pos.y < -110.0 or pos.y > 830.0:
			exited += 1
			ctx.add_score(100)
			ctx.sfx("good", rng.randf_range(0.95, 1.15))
			_burst(Vector2(clampf(pos.x, 30.0, 1250.0), clampf(pos.y, 120.0, 690.0)),
				Color(0.45, 0.95, 0.55), 5)
			msg = "Through! %d of %d." % [exited, quota]
			msg_t = 1.2
			_update_hud()
			if exited >= quota and banner_t < 0.0:
				_level_done()
		else:
			kept.append(d)
	cars = kept
	# collisions + near misses between crossing cars
	var crashed: Array = []
	for i in range(cars.size()):
		for j in range(i + 1, cars.size()):
			var a: Dictionary = cars[i]
			var b: Dictionary = cars[j]
			var da: int = a["dir"]
			var db: int = b["dir"]
			if (da < 2) == (db < 2):
				continue  # same road, no crossing conflict
			var pa: Vector2 = a["pos"]
			var pb: Vector2 = b["pos"]
			if not _in_intersection(pa) or not _in_intersection(pb):
				continue
			var dist: float = pa.distance_to(pb)
			if dist < 54.0:
				if not crashed.has(i):
					crashed.append(i)
				if not crashed.has(j):
					crashed.append(j)
			elif dist < 92.0 and near_cd_global <= 0.0 and float(a["speed"]) > 40.0 \
					and float(b["speed"]) > 40.0:
				near_cd_global = 2.5
				ctx.add_score(40)
				ctx.sfx("power", 1.2)
				msg = "NEAR MISS! +40 - phew!"
				msg_t = 1.6
				_burst((pa + pb) * 0.5, Color(1.0, 0.88, 0.40), 7)
	if not crashed.is_empty():
		strikes += 1
		shake_t = 0.6
		ctx.sfx("hit")
		ctx.sfx("hurt")
		var survivors: Array = []
		for i in range(cars.size()):
			if crashed.has(i):
				var d: Dictionary = cars[i]
				var pos: Vector2 = d["pos"]
				_burst(pos, Color(1.0, 0.55, 0.20), 14)
				_burst(pos, Color(0.45, 0.45, 0.48), 8)
			else:
				survivors.append(cars[i])
		cars = survivors
		_update_hud()
		if strikes >= 3:
			ctx.end_game(false, "GRIDLOCK! TOO MANY CRASHES")
		else:
			msg = "CRASH! %d of 3 strikes. Stop cars earlier!" % strikes
			msg_t = 2.6

func handle_input(event: InputEvent) -> void:
	if not is_press(event):
		return
	var p: Vector2 = press_pos(event)
	var best: int = -1
	var best_d: float = 86.0
	for i in range(cars.size()):
		var c: Dictionary = cars[i]
		var pos: Vector2 = c["pos"]
		var d: float = p.distance_to(pos)
		if d < best_d:
			best_d = d
			best = i
	if best >= 0:
		toggle_car(best)
	else:
		msg = "Tap a car to stop or release it."
		msg_t = 1.3
		ctx.sfx("ui")

func smoke_exercise() -> Dictionary:
	# stop the first car and verify its state flipped
	if cars.is_empty():
		spawn_car(0)
	if cars.is_empty():
		return {"ok": false}
	var c: Dictionary = cars[0]
	var before: bool = c["stopped"]
	var toggled: bool = toggle_car(0)
	var after_d: Dictionary = cars[0]
	var after: bool = after_d["stopped"]
	var ok: bool = toggled and after != before
	return {"ok": ok, "stopped": after, "cars": cars.size(), "level": level,
		"score": ctx.score}

# --- drawing ---
func _draw_car(c: Dictionary) -> void:
	var dir: int = c["dir"]
	var pos: Vector2 = c["pos"]
	var fwd: Vector2 = DIR_VEC[dir]
	var side: Vector2 = Vector2(-fwd.y, fwd.x)
	var col: Color = CAR_COLORS[int(c["col"])]
	var stopped: bool = c["stopped"]
	var bob: float = sin(time * 9.0 + float(c["honk"])) * (1.2 if float(c["speed"]) > 30.0 else 0.0)
	var centre: Vector2 = pos + side * bob
	# shadow + body
	var shadow := PackedVector2Array()
	var body := PackedVector2Array()
	for sgn in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]:
		var s: Vector2 = sgn
		shadow.append(centre + Vector2(4, 6) + fwd * s.x * CAR_LEN * 0.5 + side * s.y * CAR_WID * 0.5)
		body.append(centre + fwd * s.x * CAR_LEN * 0.5 + side * s.y * CAR_WID * 0.5)
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.28))
	draw_colored_polygon(body, col)
	# rounded nose + cabin
	circ(centre + fwd * CAR_LEN * 0.42, CAR_WID * 0.46, col)
	circ(centre - fwd * CAR_LEN * 0.42, CAR_WID * 0.44, col.darkened(0.10))
	var cabin := PackedVector2Array()
	for sgn in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]:
		var s: Vector2 = sgn
		cabin.append(centre - fwd * 2.0 + fwd * s.x * 20.0 + side * s.y * CAR_WID * 0.38)
	draw_colored_polygon(cabin, Color(0.62, 0.85, 0.98))
	draw_line(centre + fwd * 12.0 + side * CAR_WID * 0.38,
		centre + fwd * 12.0 - side * CAR_WID * 0.38, col.darkened(0.25), 5.0, true)
	# wheels
	for fx in [26.0, -26.0]:
		for sy in [1.0, -1.0]:
			circ(centre + fwd * fx + side * sy * CAR_WID * 0.5, 9, Color(0.14, 0.14, 0.16))
			circ(centre + fwd * fx + side * sy * CAR_WID * 0.5, 4, Color(0.75, 0.78, 0.82))
	# headlights + brake lights
	for sy in [1.0, -1.0]:
		circ(centre + fwd * CAR_LEN * 0.52 + side * sy * CAR_WID * 0.30, 6,
			Color(1.0, 0.95, 0.65))
		var brake: Color = Color(1.0, 0.15, 0.12) if stopped else Color(0.55, 0.18, 0.16)
		if stopped:
			circ(centre - fwd * CAR_LEN * 0.52 + side * sy * CAR_WID * 0.30, 12,
				Color(1.0, 0.2, 0.15, 0.35))
		circ(centre - fwd * CAR_LEN * 0.52 + side * sy * CAR_WID * 0.30, 6, brake)
	# stop / go badge
	var badge: Vector2 = centre + Vector2(0, -46) + Vector2(0, sin(time * 4.0 + float(c["honk"])) * 3.0)
	if stopped:
		circ(badge, 19, Color(0.92, 0.28, 0.25))
		ring(badge, 19, Color.WHITE, 4.0)
		rr(Rect2(badge + Vector2(-9, -10), Vector2(6, 20)), Color.WHITE, 3)
		rr(Rect2(badge + Vector2(3, -10), Vector2(6, 20)), Color.WHITE, 3)
	else:
		circ(badge, 17, Color(0.30, 0.80, 0.42, 0.92))
		ring(badge, 17, Color.WHITE, 3.5)
		draw_colored_polygon(PackedVector2Array([badge + fwd * 10.0,
			badge - fwd * 7.0 + side * 8.0, badge - fwd * 7.0 - side * 8.0]), Color.WHITE)

func _draw_building(rect: Rect2, col: Color, seed_i: int) -> void:
	rr(rect.grow(5), Color(0, 0, 0, 0.20), 14)
	rr(rect, col, 12)
	rr(Rect2(rect.position, Vector2(rect.size.x, 26)), col.darkened(0.22), 12)
	var wrng := RandomNumberGenerator.new()
	wrng.seed = 900 + seed_i * 131
	var cols_n: int = int(rect.size.x / 52.0)
	var rows_n: int = int((rect.size.y - 40.0) / 52.0)
	for cx in range(cols_n):
		for cy in range(rows_n):
			var lit: bool = wrng.randf() < 0.55
			rr(Rect2(rect.position + Vector2(16 + cx * 52, 42 + cy * 52), Vector2(30, 34)),
				Color(1.0, 0.90, 0.55) if lit else Color(0.55, 0.72, 0.88), 6)

func _draw() -> void:
	grad_bg(Color(0.38, 0.62, 0.40), Color(0.26, 0.48, 0.32))
	var shake := Vector2.ZERO
	if shake_t > 0.0:
		shake = Vector2(sin(time * 58.0) * 8.0 * shake_t, cos(time * 49.0) * 5.0 * shake_t)
	# corner blocks: buildings + trees
	_draw_building(Rect2(36, 116, 300, 128) , Color(0.92, 0.68, 0.52), 1)
	_draw_building(Rect2(944, 116, 300, 128), Color(0.62, 0.72, 0.92), 2)
	_draw_building(Rect2(36, 500, 300, 128), Color(0.78, 0.62, 0.88), 3)
	_draw_building(Rect2(944, 500, 300, 128), Color(0.95, 0.80, 0.50), 4)
	for i in range(8):
		var tx: float = 90.0 + float(i % 4) * 330.0 + (60.0 if i >= 4 else 0.0)
		var ty: float = 486.0 if i < 4 else 262.0
		if absf(tx - CENTER.x) < 190.0:
			continue
		circ(Vector2(tx, ty) + shake, 26, Color(0.24, 0.55, 0.30))
		circ(Vector2(tx - 14, ty + 10) + shake, 18, Color(0.30, 0.65, 0.36))
		circ(Vector2(tx + 14, ty + 10) + shake, 18, Color(0.30, 0.65, 0.36))
	# roads
	var road_col := Color(0.24, 0.25, 0.30)
	draw_rect(Rect2(0, CENTER.y - ROAD_HALF, W, ROAD_HALF * 2), road_col)
	draw_rect(Rect2(CENTER.x - ROAD_HALF, 0, ROAD_HALF * 2, H), road_col)
	# kerbs
	draw_rect(Rect2(0, CENTER.y - ROAD_HALF - 8, W, 8), Color(0.85, 0.86, 0.88))
	draw_rect(Rect2(0, CENTER.y + ROAD_HALF, W, 8), Color(0.85, 0.86, 0.88))
	draw_rect(Rect2(CENTER.x - ROAD_HALF - 8, 0, 8, H), Color(0.85, 0.86, 0.88))
	draw_rect(Rect2(CENTER.x + ROAD_HALF, 0, 8, H), Color(0.85, 0.86, 0.88))
	# centre dashes (skipping the box)
	var dash_x: float = 16.0
	while dash_x < W - 40.0:
		if absf(dash_x + 24.0 - CENTER.x) > ROAD_HALF + 30.0:
			rr(Rect2(dash_x, CENTER.y - 5, 48, 10), Color(0.98, 0.85, 0.35), 5)
		dash_x += 84.0
	var dash_y: float = 16.0
	while dash_y < H - 40.0:
		if absf(dash_y + 24.0 - CENTER.y) > ROAD_HALF + 30.0:
			rr(Rect2(CENTER.x - 5, dash_y, 10, 48), Color(0.98, 0.85, 0.35), 5)
		dash_y += 84.0
	# crosswalks
	for i in range(5):
		var off: float = -76.0 + float(i) * 38.0
		rr(Rect2(CENTER.x - ROAD_HALF - 44, CENTER.y + off - 11, 34, 22), Color(1, 1, 1, 0.85), 4)
		rr(Rect2(CENTER.x + ROAD_HALF + 10, CENTER.y + off - 11, 34, 22), Color(1, 1, 1, 0.85), 4)
		rr(Rect2(CENTER.x + off - 11, CENTER.y - ROAD_HALF - 44, 22, 34), Color(1, 1, 1, 0.85), 4)
		rr(Rect2(CENTER.x + off - 11, CENTER.y + ROAD_HALF + 10, 22, 34), Color(1, 1, 1, 0.85), 4)
	# junction box
	rr_outline(Rect2(CENTER - Vector2(ROAD_HALF, ROAD_HALF),
		Vector2(ROAD_HALF * 2, ROAD_HALF * 2)), Color(0.98, 0.85, 0.35, 0.55), 6, 4)
	# cars (with shake offset applied via a translated copy of pos)
	for c in cars:
		var d: Dictionary = c
		var copy: Dictionary = d.duplicate()
		var pos: Vector2 = d["pos"]
		copy["pos"] = pos + shake
		_draw_car(copy)
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.9
		star(pos + shake, 12.0 * a + 3.0, Color(col.r, col.g, col.b, a))
	# strike markers
	for i in range(3):
		var c: Vector2 = Vector2(70 + i * 54, top_pad + 40)
		var col: Color = Color(0.95, 0.32, 0.28) if i < strikes else Color(1, 1, 1, 0.35)
		circ(c, 21, Color(0, 0, 0, 0.35))
		draw_line(c + Vector2(-10, -10), c + Vector2(10, 10), col, 7.0, true)
		draw_line(c + Vector2(10, -10), c + Vector2(-10, 10), col, 7.0, true)
	txt("CRASHES", 124, top_pad + 86, 22, Color(1, 1, 1, 0.85), 150)
	# message pill / instruction
	var pill := Rect2(300, H - 96, 680, 60)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.10, 0.16, 0.12, 0.92), 20)
		txt(msg, 640, H - 56, 28, Color.WHITE, 660)
	else:
		rr(pill, Color(0, 0, 0, 0.38), 20)
		txt("Tap a car: STOP / GO - keep the crossing clear!", 640, H - 56, 27,
			Color(1, 1, 1, 0.95), 660)
	if banner_t >= 0.0:
		txt("LEVEL CLEAR!", 640, 300, 64, Color(0.55, 1.0, 0.60), 700)

extends "res://scripts/game_base.gd"
## BMX Hill Balance — landscape 1280x720. The throttle is automatic: hold
## the left or right side to lean. Crests launch you into the air, where
## leaning rotates the bike - land with both wheels matched to the slope,
## throw backflips for bonus points, and never land on your head. Reach
## the finish flag on 5 hill courses.

var level: int = 1
var state: String = "ride"  # ride | crash | banner
var state_t: float = 0.0
var rider_x: float = 0.0  # world units along the course
var rider_y: float = 0.0  # world y of the bike (screen-style, down is +)
var vel_x: float = 420.0
var vel_y: float = 0.0
var bike_angle: float = 0.0  # radians, 0 = level, + = nose down
var grounded: bool = true
var air_t: float = 0.0
var air_rot: float = 0.0  # accumulated rotation this jump, for flips
var flips_total: int = 0
var clean_landings: int = 0
var lives: int = 3
var goal_x: float = 9000.0
var hold_dir: float = 0.0  # -1 lean back, 1 lean forward
var stars: Array = []  # {x, h, taken} collectibles above the terrain
var stars_got: int = 0
var particles: Array = []  # {pos, vel, t, col} in screen space
var msg: String = ""
var msg_t: float = 0.0
var dist_mark: float = 0.0
var wheel_spin: float = 0.0

const RIDER_SCREEN_X: float = 420.0
const GRAVITY: float = 1550.0
const CLEAN_WIN: float = 0.46  # radians of angle error still clean
const SKETCH_WIN: float = 0.92

func meta() -> Dictionary:
	return {"title": "BMX Hill Balance", "tagline": "Lean, launch, land it clean.",
		"howto": ["Throttle is automatic. Hold a side to lean.",
			"Crests launch you - lean in the air to rotate.",
			"Match the slope to land clean. Flip for bonus!",
			"Head-first landings crash. 5 courses to win."],
		"bg": Color(0.30, 0.55, 0.85), "accent": Color(1.0, 0.72, 0.22),
		"accent2": Color(0.45, 0.95, 0.55)}

func start_game() -> void:
	level = 1
	lives = 3
	flips_total = 0
	stars_got = 0
	_load_course()

func _load_course() -> void:
	state = "ride"
	rider_x = 0.0
	vel_x = 400.0 + float(level) * 22.0
	vel_y = 0.0
	grounded = true
	air_t = 0.0
	air_rot = 0.0
	hold_dir = 0.0
	goal_x = 7800.0 + float(level) * 1500.0
	dist_mark = 0.0
	rider_y = _terrain_y(0.0)
	bike_angle = _slope_angle(0.0)
	stars = []
	var sx: float = 900.0
	while sx < goal_x - 400.0:
		stars.append({"x": sx, "h": rng.randf_range(70.0, 175.0), "taken": false})
		sx += rng.randf_range(750.0, 1150.0)
	msg = "Course %d: reach the flag at %dm!" % [level, int(goal_x / 10.0)]
	if level == 3:
		msg = "Course 3: bigger hills, bigger air!"
	elif level == 5:
		msg = "Final course: mountain country. Send it!"
	msg_t = 3.0
	_update_hud()

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("COURSE %d/5   %d/%dm   FLIPS %d   LIVES %d" % [level,
		int(rider_x / 10.0), int(goal_x / 10.0), flips_total, lives])

func _terrain_y(x: float) -> float:
	# Rolling hills; amplitude grows with level and ramps in after the start.
	var amp: float = (74.0 + float(level) * 17.0) \
		* clampf(x / 1400.0, 0.0, 1.0)
	var base: float = 470.0
	return base + sin(x * 0.0042 + float(level) * 1.7) * amp \
		+ sin(x * 0.0091 + 2.3) * amp * 0.42 \
		+ sin(x * 0.0019) * amp * 0.55

func _slope_angle(x: float) -> float:
	var d: float = 26.0
	return atan2(_terrain_y(x + d) - _terrain_y(x - d), d * 2.0)

func _screen_y(world_y: float) -> float:
	# Camera keeps the rider near a fixed height, easing with terrain.
	var cam: float = _terrain_y(rider_x) - 430.0
	return world_y - cam

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220),
			rng.randf_range(-320, -40)), "t": 0.0, "col": col})

func _angle_diff(a: float, b: float) -> float:
	var d: float = fmod(a - b + PI, TAU)
	if d < 0.0:
		d += TAU
	return d - PI

func _crash(reason: String) -> void:
	lives -= 1
	state = "crash"
	state_t = 1.5
	hold_dir = 0.0
	ctx.sfx("hurt")
	ctx.sfx("bad", 0.85)
	_burst(Vector2(RIDER_SCREEN_X, _screen_y(rider_y)), Color(0.85, 0.65, 0.45), 20)
	msg = reason
	msg_t = 1.9
	_update_hud()

func _land() -> void:
	var slope: float = _slope_angle(rider_x)
	var err: float = absf(_angle_diff(bike_angle, slope))
	var flips: int = int(absf(air_rot) / TAU)
	grounded = true
	rider_y = _terrain_y(rider_x)
	vel_y = 0.0
	if err > SKETCH_WIN:
		_crashes_landing(err)
		return
	if flips > 0:
		flips_total += flips
		var pts: int = flips * 350
		ctx.add_score(pts)
		ctx.sfx("power")
		msg = ("BACKFLIP x%d! +%d" % [flips, pts]) if air_rot < 0.0 \
			else ("FRONTFLIP x%d! +%d" % [flips, pts])
		msg_t = 1.8
		_burst(Vector2(RIDER_SCREEN_X, _screen_y(rider_y) - 60.0),
			Color(1.0, 0.85, 0.35), 18)
	if err <= CLEAN_WIN:
		clean_landings += 1
		ctx.add_score(60)
		ctx.sfx("good")
		if flips == 0:
			msg = "Clean landing! +60"
			msg_t = 1.2
		vel_x = minf(vel_x * 1.06, 780.0)
	else:
		ctx.add_score(15)
		ctx.sfx("hit", 0.8)
		vel_x *= 0.55
		if flips == 0:
			msg = "Sketchy landing - speed lost!"
			msg_t = 1.4
		_burst(Vector2(RIDER_SCREEN_X, _screen_y(rider_y)), Color(0.85, 0.65, 0.45), 12)
	bike_angle = slope
	air_rot = 0.0
	air_t = 0.0
	_update_hud()

func _crashes_landing(err: float) -> void:
	var upside_down: bool = err > PI * 0.62
	if upside_down:
		_crash("Landed on your head!")
	else:
		_crash("Cased it - wheels nowhere near the slope!")

func _course_done() -> void:
	var bonus: int = 350 + level * 180 + lives * 60
	ctx.add_score(bonus)
	ctx.sfx("win")
	state = "banner"
	state_t = 2.0
	msg = "Course %d done! Bonus +%d" % [level, bonus]
	msg_t = 2.0
	_burst(Vector2(RIDER_SCREEN_X, _screen_y(rider_y) - 90.0),
		Color(0.50, 1.0, 0.60), 24)

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 760.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.85:
			kept.append(d)
	particles = kept
	if state == "banner":
		rider_x += vel_x * 0.5 * delta
		rider_y = _terrain_y(rider_x)
		bike_angle = _slope_angle(rider_x)
		state_t -= delta
		if state_t <= 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "BMX HILL CHAMPION!")
			else:
				_load_course()
		return
	if state == "crash":
		state_t -= delta
		if state_t <= 0.0:
			if lives <= 0:
				ctx.end_game(false, "WRECKED ON COURSE %d" % level)
			else:
				rider_x = maxf(rider_x - 160.0, 0.0)
				rider_y = _terrain_y(rider_x)
				bike_angle = _slope_angle(rider_x)
				vel_x = 380.0
				vel_y = 0.0
				grounded = true
				air_rot = 0.0
				state = "ride"
				msg = "Back on the bike - %d lives left." % lives
				msg_t = 1.6
				_update_hud()
		return
	# --- riding ---
	var slope: float = _slope_angle(rider_x)
	if grounded:
		# throttle + gravity along the slope; lean trims speed a little
		vel_x += (230.0 - sin(slope) * 620.0) * delta
		vel_x = clampf(vel_x, 300.0, 800.0)
		rider_x += vel_x * delta
		var ground_y: float = _terrain_y(rider_x)
		# launch off a crest: climbing now, slope falling away just ahead
		var slope_ahead: float = _slope_angle(rider_x + 175.0)
		if slope < -0.16 and slope_ahead > 0.10 and vel_x > 370.0:
			grounded = false
			air_t = 0.0
			air_rot = 0.0
			vel_y = tan(slope) * vel_x - 250.0 - vel_x * 0.20
			rider_y = ground_y - 4.0
			ctx.sfx("jump", 1.05)
		else:
			rider_y = ground_y
			# lean on the ground tilts off the slope; too far back = loop out
			var target: float = slope + hold_dir * 0.38
			bike_angle = lerpf(bike_angle, target, clampf(7.0 * delta, 0.0, 1.0))
			if hold_dir < 0.0 and slope < -0.42 and vel_x > 640.0:
				_crash("Looped out backwards on the climb!")
				return
		wheel_spin += vel_x * delta * 0.045
		if rng.randf() < delta * 10.0:
			particles.append({"pos": Vector2(RIDER_SCREEN_X - 40.0,
				_screen_y(rider_y) + 6.0),
				"vel": Vector2(rng.randf_range(-160.0, -70.0),
					rng.randf_range(-90.0, -20.0)), "t": 0.0,
				"col": Color(0.85, 0.70, 0.50, 0.8)})
	else:
		air_t += delta
		var rot_speed: float = hold_dir * 4.9
		bike_angle += rot_speed * delta
		air_rot += rot_speed * delta
		vel_y += GRAVITY * delta
		rider_x += vel_x * delta
		rider_y += vel_y * delta
		wheel_spin += delta * 9.0
		var ground_y2: float = _terrain_y(rider_x)
		if air_t > 0.14 and vel_y > 0.0 and rider_y >= ground_y2:
			_land()
			if state != "ride":
				return
	# distance score + HUD refresh
	if rider_x - dist_mark >= 250.0:
		dist_mark = rider_x
		ctx.add_score(10)
		_update_hud()
	# star collectibles
	for i in range(stars.size()):
		var sd: Dictionary = stars[i]
		if bool(sd["taken"]):
			continue
		var star_y: float = _terrain_y(float(sd["x"])) - float(sd["h"])
		if absf(float(sd["x"]) - rider_x) < 52.0 \
				and absf(star_y - (rider_y - 46.0)) < 72.0:
			sd["taken"] = true
			stars[i] = sd
			stars_got += 1
			ctx.add_score(80)
			ctx.sfx("coin", 1.2)
			msg = "Star +80!"
			msg_t = 1.0
			_burst(Vector2(RIDER_SCREEN_X, _screen_y(rider_y) - 50.0),
				Color(1.0, 0.88, 0.40), 12)
	if rider_x >= goal_x:
		_course_done()

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		var p: Vector2 = press_pos(event)
		hold_dir = -1.0 if p.x < W * 0.5 else 1.0
		ctx.sfx("tap", 0.9)
	elif event is InputEventScreenDrag:
		var p2: Vector2 = press_pos(event)
		hold_dir = -1.0 if p2.x < W * 0.5 else 1.0
	elif is_release(event):
		hold_dir = 0.0

func smoke_exercise() -> Dictionary:
	# Go airborne, lean back to rotate, then level out onto the slope and
	# verify a clean landing registers without crashing.
	lives = 3
	_load_course()
	rider_x = 2600.0
	rider_y = _terrain_y(rider_x) - 260.0
	vel_x = 460.0
	vel_y = -120.0
	grounded = false
	air_t = 0.2
	air_rot = 0.0
	bike_angle = _slope_angle(rider_x)
	var press: InputEventScreenTouch = InputEventScreenTouch.new()
	press.pressed = true
	press.position = Vector2(150.0, 420.0)
	handle_input(press)
	var angle_before: float = bike_angle
	for i in range(18):
		process_game(1.0 / 60.0)
	var rotated: bool = bike_angle < angle_before - 0.5
	var release: InputEventScreenTouch = InputEventScreenTouch.new()
	release.pressed = false
	release.position = Vector2(150.0, 420.0)
	handle_input(release)
	# settle: match the slope just above the ground and drop in
	var clean_before: int = clean_landings
	rider_y = _terrain_y(rider_x) - 26.0
	vel_y = 260.0
	bike_angle = _slope_angle(rider_x)
	air_rot = 0.0
	for i in range(90):
		process_game(1.0 / 60.0)
		if grounded:
			break
	var ok: bool = rotated and clean_landings > clean_before and state == "ride"
	var clean_now: int = clean_landings
	start_game()
	return {"ok": ok, "clean_landings": clean_now, "level": level,
		"score": ctx.score}

# --- drawing ---
func _draw_terrain() -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	var step: float = 26.0
	var x: float = -40.0
	while x <= W + 40.0:
		var wx: float = rider_x + (x - RIDER_SCREEN_X)
		pts.append(Vector2(x, _screen_y(_terrain_y(wx))))
		x += step
	var fill: PackedVector2Array = PackedVector2Array(pts)
	fill.append(Vector2(W + 40, H))
	fill.append(Vector2(-40, H))
	draw_colored_polygon(fill, Color(0.45, 0.32, 0.20))
	# grass lip
	draw_polyline(pts, Color(0.35, 0.78, 0.38), 15.0, true)
	draw_polyline(pts, Color(0.55, 0.92, 0.50), 6.0, true)
	# dirt speckles, deterministic per segment
	for i in range(26):
		var seg: int = int((rider_x - RIDER_SCREEN_X) / 90.0) + i
		var sx: float = float(seg) * 90.0 - (rider_x - RIDER_SCREEN_X)
		var sy: float = _screen_y(_terrain_y(rider_x + (sx - RIDER_SCREEN_X)))
		var depth: float = 34.0 + float((seg * 37) % 70)
		circ(Vector2(sx + float((seg * 53) % 40), sy + depth),
			5.0 + float((seg * 29) % 6), Color(0.36, 0.25, 0.16, 0.8))
	# trees + rocks on the ridge
	for i in range(8):
		var seg2: int = int((rider_x - RIDER_SCREEN_X) / 520.0) + i
		var tx: float = float(seg2) * 520.0 + 180.0 - (rider_x - RIDER_SCREEN_X)
		if tx < -90.0 or tx > W + 90.0:
			continue
		var ty: float = _screen_y(_terrain_y(rider_x + (tx - RIDER_SCREEN_X)))
		if seg2 % 3 == 0:
			draw_colored_polygon(PackedVector2Array([
				Vector2(tx - 34, ty), Vector2(tx + 30, ty),
				Vector2(tx + 6, ty - 44)]), Color(0.55, 0.57, 0.62))
		else:
			draw_line(Vector2(tx, ty), Vector2(tx, ty - 52),
				Color(0.40, 0.28, 0.17), 11.0, true)
			circ(Vector2(tx, ty - 82), 36, Color(0.22, 0.62, 0.32))
			circ(Vector2(tx - 26, ty - 58), 26, Color(0.28, 0.70, 0.36))
			circ(Vector2(tx + 26, ty - 58), 26, Color(0.18, 0.55, 0.28))

func _draw_bike() -> void:
	var p: Vector2 = Vector2(RIDER_SCREEN_X, _screen_y(rider_y))
	circ(Vector2(RIDER_SCREEN_X, _screen_y(_terrain_y(rider_x)) + 12),
		56.0, Color(0, 0, 0, 0.25))
	if state == "crash":
		draw_set_transform(p + Vector2(0, -16), 2.4, Vector2.ONE)
	else:
		draw_set_transform(p, bike_angle, Vector2.ONE)
	# wheels
	for wx in [-46.0, 46.0]:
		var wpos: Vector2 = Vector2(float(wx), 0)
		ring(wpos, 27.0, Color(0.14, 0.14, 0.17), 9.0)
		for s in range(3):
			var a: float = wheel_spin + float(s) * TAU / 3.0
			draw_line(wpos - Vector2(cos(a), sin(a)) * 23.0,
				wpos + Vector2(cos(a), sin(a)) * 23.0,
				Color(0.75, 0.78, 0.82), 3.5, true)
		circ(wpos, 6, Color(0.85, 0.88, 0.92))
	# frame
	draw_line(Vector2(-46, 0), Vector2(-6, -34), Color(0.92, 0.38, 0.18), 8.0, true)
	draw_line(Vector2(-6, -34), Vector2(34, -40), Color(0.92, 0.38, 0.18), 8.0, true)
	draw_line(Vector2(34, -40), Vector2(46, 0), Color(0.80, 0.30, 0.14), 8.0, true)
	draw_line(Vector2(-6, -34), Vector2(2, -4), Color(0.80, 0.30, 0.14), 7.0, true)
	draw_line(Vector2(34, -40), Vector2(40, -58), Color(0.25, 0.25, 0.30), 7.0, true)
	draw_line(Vector2(28, -60), Vector2(52, -56), Color(0.25, 0.25, 0.30), 7.0, true)
	rr(Rect2(-22, -44, 30, 9), Color(0.16, 0.16, 0.20), 4)
	# rider
	var hip: Vector2 = Vector2(-8, -66)
	draw_line(hip, Vector2(2, -8), Color(0.20, 0.26, 0.48), 14.0, true)
	draw_line(hip, Vector2(-20, -16), Color(0.20, 0.26, 0.48), 14.0, true)
	var shoulder: Vector2 = Vector2(16, -104)
	draw_line(hip, shoulder, Color(0.16, 0.62, 0.85), 26.0, true)
	draw_line(shoulder, Vector2(42, -58), Color(0.96, 0.76, 0.58), 11.0, true)
	circ(shoulder + Vector2(8, -24), 19, Color(0.96, 0.76, 0.58))
	draw_arc(shoulder + Vector2(8, -27), 20, PI * 0.95, PI * 2.05, 20,
		Color(0.95, 0.72, 0.20), 13.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.42, 0.72, 0.96), Color(0.82, 0.93, 0.98))
	circ(Vector2(150, top_pad + 62), 42, Color(1.0, 0.90, 0.45))
	ring(Vector2(150, top_pad + 62), 56, Color(1.0, 0.90, 0.45, 0.4), 6.0)
	for i in range(5):
		var cx: float = fmod(float(i) * 340.0 - rider_x * 0.08, W + 320.0) - 160.0
		var cy: float = top_pad + 44.0 + float(i % 3) * 36.0
		circ(Vector2(cx, cy), 29, Color(1, 1, 1, 0.88))
		circ(Vector2(cx + 34, cy + 6), 22, Color(1, 1, 1, 0.88))
		circ(Vector2(cx - 34, cy + 8), 20, Color(1, 1, 1, 0.88))
	# mountain layers
	for layer in range(2):
		var pts: PackedVector2Array = PackedVector2Array()
		pts.append(Vector2(-40, H))
		var par: float = 0.14 + float(layer) * 0.13
		var base_y: float = 470.0 - float(layer) * 60.0
		for i in range(13):
			var mx: float = float(i) / 12.0 * (W + 80.0) - 40.0
			var my: float = base_y - absf(sin((mx + rider_x * par) * 0.006
				+ float(layer) * 2.0)) * (150.0 - float(layer) * 40.0)
			pts.append(Vector2(mx, my))
		pts.append(Vector2(W + 40, H))
		var mcol: Color = Color(0.45, 0.60, 0.82, 0.75) if layer == 0 \
			else Color(0.34, 0.55, 0.62, 0.85)
		draw_colored_polygon(pts, mcol)
	_draw_terrain()
	# finish flag
	var flag_sx: float = goal_x - rider_x + RIDER_SCREEN_X
	if flag_sx > -120.0 and flag_sx < W + 120.0:
		var fy: float = _screen_y(_terrain_y(goal_x))
		draw_line(Vector2(flag_sx, fy), Vector2(flag_sx, fy - 190),
			Color(0.20, 0.20, 0.24), 9.0, true)
		for row in range(3):
			for col_i in range(4):
				var dark: bool = (row + col_i) % 2 == 0
				draw_rect(Rect2(flag_sx + float(col_i) * 22.0,
					fy - 190.0 + float(row) * 22.0, 22, 22),
					Color(0.12, 0.12, 0.14) if dark else Color.WHITE)
		txt("FINISH", flag_sx + 44, fy - 206, 30, Color.WHITE, 190)
	# stars
	for i in range(stars.size()):
		var sd: Dictionary = stars[i]
		if bool(sd["taken"]):
			continue
		var sx: float = float(sd["x"]) - rider_x + RIDER_SCREEN_X
		if sx < -70.0 or sx > W + 70.0:
			continue
		var sy: float = _screen_y(_terrain_y(float(sd["x"])) - float(sd["h"]))
		star(Vector2(sx, sy + sin(time * 3.5 + float(sd["x"]) * 0.01) * 6.0),
			24.0, Color(1.0, 0.85, 0.30), time * 1.6)
	# landing guide while airborne: slope line under the bike
	if not grounded and state == "ride":
		var gy: float = _screen_y(_terrain_y(rider_x))
		var slope: float = _slope_angle(rider_x)
		var dirv: Vector2 = Vector2(cos(slope), sin(slope))
		var centre: Vector2 = Vector2(RIDER_SCREEN_X, gy)
		draw_line(centre - dirv * 86.0, centre + dirv * 86.0,
			Color(0.50, 1.0, 0.60, 0.85), 6.0, true)
		var err: float = absf(_angle_diff(bike_angle, slope))
		var guide_col: Color = Color(0.50, 1.0, 0.60) if err <= CLEAN_WIN \
			else (Color(1.0, 0.85, 0.35) if err <= SKETCH_WIN \
			else Color(1.0, 0.40, 0.32))
		ring(Vector2(RIDER_SCREEN_X, _screen_y(rider_y) - 52.0), 40.0,
			guide_col, 5.0)
		if absf(air_rot) > PI * 1.2:
			txt("FLIP!", RIDER_SCREEN_X, _screen_y(rider_y) - 118, 36,
				Color(1.0, 0.88, 0.40), 220)
	_draw_bike()
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.85
		circ(pos, 6.0 * a + 2.0, Color(col.r, col.g, col.b, a * 0.9))
	# lean indicators
	if hold_dir < 0.0:
		rr(Rect2(18, H * 0.5 - 60, 74, 120), Color(1, 1, 1, 0.28), 18)
		txt("<", 55, H * 0.5 + 18, 52, Color.WHITE, 74)
	if hold_dir > 0.0:
		rr(Rect2(W - 92, H * 0.5 - 60, 74, 120), Color(1, 1, 1, 0.28), 18)
		txt(">", W - 55, H * 0.5 + 18, 52, Color.WHITE, 74)
	# progress + lives
	var prog: Rect2 = Rect2(40, top_pad + 14, 400, 20)
	rr(prog, Color(0, 0, 0, 0.42), 10)
	rr(Rect2(prog.position, Vector2(prog.size.x
		* clampf(rider_x / goal_x, 0.0, 1.0), prog.size.y)),
		Color(0.50, 0.95, 0.55), 10)
	txt("COURSE %d" % level, 150, top_pad + 62, 26, Color.WHITE, 240)
	for i in range(lives):
		circ(Vector2(W - 60 - float(i) * 44.0, top_pad + 30), 15,
			Color(0.95, 0.40, 0.35))
		circ(Vector2(W - 66 - float(i) * 44.0, top_pad + 24), 5,
			Color(1, 1, 1, 0.7))
	txt("STARS %d" % stars_got, W - 150, top_pad + 84, 27,
		Color(1.0, 0.88, 0.40), 240)
	# message / hint pill
	var pill: Rect2 = Rect2(W * 0.5 - 380, H - 50, 760, 42)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.10, 0.26, 0.42, 0.96), 16)
		txt(msg, W * 0.5, H - 21, 27, Color.WHITE, 740)
	else:
		rr(pill, Color(0, 0, 0, 0.40), 16)
		txt("Hold left / right to lean - match the green slope line!",
			W * 0.5, H - 21, 26, Color(1, 1, 1, 0.95), 740)
	if state == "banner":
		txt("COURSE DONE!", W * 0.5, H * 0.38, 60, Color(0.50, 1.0, 0.60), 720)
	if state == "crash":
		txt("CRASH!", W * 0.5, H * 0.38, 62, Color(1.0, 0.48, 0.38), 620)

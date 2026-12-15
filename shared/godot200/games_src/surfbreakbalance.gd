extends "res://scripts/game_base.gd"
## Surf Break Balance — landscape 1280x720. Hold the left or right side (or
## drag) to shift your weight on the wave face. Lean climbs or drops you on
## the face where the shells sit, but gusts keep shoving you off balance:
## stay near the sweet zone or the balance meter empties and you wipe out.
## Ride through tube sections for bonus points across 5 waves.

var level: int = 1
var state: String = "ride"  # ride | banner | wipeout
var state_t: float = 0.0
var lean: float = 0.0  # -100 (high on face) .. 100 (low on face)
var lean_vel: float = 0.0
var gust: float = 0.0  # current drift force pushing lean
var gust_t: float = 0.0
var stability: float = 100.0
var lives: int = 3
var distance: float = 0.0  # metres ridden this wave
var goal: float = 900.0
var speed: float = 260.0  # scroll px/s, rises with level and distance
var scroll: float = 0.0
var in_tube: bool = false
var tube_t: float = 0.0  # seconds until tube state flips
var shells: Array = []  # {x, lane(lean value), taken}
var shell_timer: float = 1.2
var shells_got: int = 0
var hold_dir: float = 0.0  # -1 left held, 1 right held, 0 none
var dragging: bool = false
var last_drag_x: float = 0.0
var spray: Array = []  # {pos, vel, t, col}
var msg: String = ""
var msg_t: float = 0.0
var score_dist_mark: float = 0.0

const SURFER_X: float = 430.0
const FACE_TOP: float = 250.0
const FACE_BOT: float = 590.0
const SWEET: float = 38.0
const DANGER: float = 62.0

func meta() -> Dictionary:
	return {"title": "Surf Break Balance", "tagline": "Shift your weight. Stay on the face.",
		"howto": ["Hold left or right side (or drag) to shift weight.",
			"Leaning climbs or drops you on the wave face.",
			"Grab shells, but stay near the green sweet zone.",
			"Empty balance meter = wipeout. Ride 5 waves!"],
		"bg": Color(0.05, 0.35, 0.55), "accent": Color(1.0, 0.75, 0.25),
		"accent2": Color(0.35, 0.95, 0.85)}

func start_game() -> void:
	level = 1
	lives = 3
	shells_got = 0
	_load_wave()

func _load_wave() -> void:
	state = "ride"
	lean = 0.0
	lean_vel = 0.0
	gust = 0.0
	gust_t = 1.4
	stability = 100.0
	distance = 0.0
	score_dist_mark = 0.0
	goal = 850.0 + float(level) * 170.0
	speed = 250.0 + float(level) * 34.0
	shells = []
	shell_timer = 1.0
	in_tube = false
	tube_t = rng.randf_range(7.0, 10.0)
	hold_dir = 0.0
	dragging = false
	msg = "Wave %d: ride %dm! Hold a side to shift weight." % [level, int(goal)]
	if level == 3:
		msg = "Wave 3: stronger gusts, longer tubes!"
	elif level == 5:
		msg = "Final wave: big swell, fast face. Hold on!"
	msg_t = 3.0
	_update_hud()

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("WAVE %d/5   %d/%dm   SHELLS %d   LIVES %d" % [level,
		int(distance), int(goal), shells_got, lives])

func _surfer_y() -> float:
	var t: float = clampf((lean + 100.0) / 200.0, 0.0, 1.0)
	return lerpf(FACE_TOP, FACE_BOT, t)

func _burst(p: Vector2, col: Color, n: int, spread: float) -> void:
	for i in range(n):
		spray.append({"pos": p, "vel": Vector2(rng.randf_range(-spread, spread),
			rng.randf_range(-spread * 1.2, -30.0)), "t": 0.0, "col": col})

func _spawn_shell() -> void:
	var lane: float = rng.randf_range(-78.0, 78.0)
	shells.append({"x": W + 60.0, "lane": lane, "taken": false,
		"gold": rng.randf() < 0.22})

func _wipeout() -> void:
	lives -= 1
	state = "wipeout"
	state_t = 1.6
	hold_dir = 0.0
	ctx.sfx("hurt")
	ctx.sfx("bad", 0.8)
	_burst(Vector2(SURFER_X, _surfer_y()), Color(1, 1, 1), 26, 240.0)
	msg = "WIPEOUT! Balance gone."
	msg_t = 1.8
	_update_hud()

func _wave_done() -> void:
	var bonus: int = 300 + level * 150 + int(stability) * 2
	ctx.add_score(bonus)
	ctx.sfx("win")
	state = "banner"
	state_t = 2.0
	msg = "Wave %d ridden! Bonus +%d" % [level, bonus]
	msg_t = 2.0
	_burst(Vector2(SURFER_X, _surfer_y() - 40.0), Color(1.0, 0.85, 0.35), 22, 220.0)

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	var kept: Array = []
	for p in spray:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 700.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.85:
			kept.append(d)
	spray = kept
	if state == "banner":
		scroll += speed * 0.55 * delta
		state_t -= delta
		if state_t <= 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "SURF BREAK CHAMPION!")
			else:
				_load_wave()
		return
	if state == "wipeout":
		scroll += speed * 0.3 * delta
		state_t -= delta
		if state_t <= 0.0:
			if lives <= 0:
				ctx.end_game(false, "WIPED OUT ON WAVE %d" % level)
			else:
				lean = 0.0
				lean_vel = 0.0
				stability = 72.0
				gust_t = 1.2
				state = "ride"
				msg = "Back on the board - %d lives left." % lives
				msg_t = 1.8
				_update_hud()
		return
	# --- riding ---
	var cur_speed: float = speed + distance * 0.045
	scroll += cur_speed * delta
	distance += cur_speed * delta * 0.055
	if distance - score_dist_mark >= 25.0:
		score_dist_mark = distance
		ctx.add_score(5)
		_update_hud()
	# gusts shove the lean around; stronger per wave and inside the tube
	gust_t -= delta
	if gust_t <= 0.0:
		gust_t = rng.randf_range(1.3, 2.4)
		var power: float = 46.0 + float(level) * 13.0
		if in_tube:
			power *= 1.45
		gust = rng.randf_range(-power, power)
		if absf(gust) > power * 0.78:
			msg = "Big gust - counter it!"
			msg_t = 1.1
	lean_vel += (gust + hold_dir * 265.0) * delta
	lean_vel = lerpf(lean_vel, 0.0, clampf(2.6 * delta, 0.0, 1.0))
	lean = clampf(lean + lean_vel * delta, -112.0, 112.0)
	if lean <= -112.0 or lean >= 112.0:
		lean_vel = 0.0
	# balance meter: drains outside the danger line, refills in the sweet zone
	var alean: float = absf(lean)
	if alean > DANGER:
		stability -= (alean - DANGER) * 0.85 * delta
		if rng.randf() < delta * 14.0:
			_burst(Vector2(SURFER_X - 30.0, _surfer_y() + 16.0),
				Color(1, 1, 1, 0.9), 2, 130.0)
	elif alean < SWEET:
		stability = minf(stability + 13.0 * delta, 100.0)
	else:
		stability = minf(stability + 3.0 * delta, 100.0)
	if stability <= 0.0:
		stability = 0.0
		_wipeout()
		return
	# tube sections come and go
	tube_t -= delta
	if tube_t <= 0.0:
		in_tube = not in_tube
		if in_tube:
			tube_t = rng.randf_range(4.5, 6.5)
			msg = "TUBE! Stay balanced for bonus points!"
			ctx.sfx("power")
		else:
			tube_t = rng.randf_range(7.0, 11.0)
			msg = "Out of the tube - clean!"
			ctx.sfx("good")
		msg_t = 1.7
	if in_tube and alean < SWEET:
		ctx.add_score(int(28.0 * delta) + (1 if rng.randf() < 0.5 else 0))
	# shells ride the face toward the surfer
	shell_timer -= delta
	if shell_timer <= 0.0:
		shell_timer = rng.randf_range(1.5, 2.6)
		_spawn_shell()
	var kept_shells: Array = []
	for s in shells:
		var sd: Dictionary = s
		sd["x"] = float(sd["x"]) - cur_speed * delta
		var sx: float = float(sd["x"])
		var lane: float = float(sd["lane"])
		if not bool(sd["taken"]) and absf(sx - SURFER_X) < 46.0 \
				and absf(lane - lean) < 30.0:
			sd["taken"] = true
			shells_got += 1
			var pts: int = 120 if bool(sd["gold"]) else 50
			if in_tube:
				pts *= 2
			ctx.add_score(pts)
			ctx.sfx("coin", 1.15 if bool(sd["gold"]) else 1.0)
			msg = "Shell +%d!" % pts
			msg_t = 1.0
			var sy: float = lerpf(FACE_TOP, FACE_BOT, (lane + 100.0) / 200.0)
			_burst(Vector2(SURFER_X, sy), Color(1.0, 0.80, 0.45), 10, 150.0)
			_update_hud()
		if sx > -70.0 and not bool(sd["taken"]):
			kept_shells.append(sd)
	shells = kept_shells
	# board spray while carving
	if rng.randf() < delta * 22.0:
		spray.append({"pos": Vector2(SURFER_X - 46.0, _surfer_y() + 20.0),
			"vel": Vector2(rng.randf_range(-190.0, -90.0),
				rng.randf_range(-150.0, -40.0)), "t": 0.0,
			"col": Color(1, 1, 1, 0.85)})
	if distance >= goal:
		_wave_done()

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		var p: Vector2 = press_pos(event)
		dragging = true
		last_drag_x = p.x
		hold_dir = -1.0 if p.x < W * 0.5 else 1.0
		ctx.sfx("tap", 0.9)
	elif event is InputEventScreenDrag and dragging:
		var p2: Vector2 = press_pos(event)
		var dx: float = p2.x - last_drag_x
		last_drag_x = p2.x
		lean_vel += dx * 2.4
		hold_dir = -1.0 if p2.x < W * 0.5 else 1.0
	elif is_release(event):
		dragging = false
		hold_dir = 0.0

func smoke_exercise() -> Dictionary:
	# Lean hard right, hold the left side to counter, and grab a shell placed
	# right on the surfer's lane. Verify lean falls and the shell is taken.
	state = "ride"
	lives = 3
	stability = 100.0
	lean = 72.0
	lean_vel = 0.0
	gust = 0.0
	gust_t = 99.0
	in_tube = false
	tube_t = 99.0
	distance = 0.0
	shells = [{"x": SURFER_X + 30.0, "lane": 66.0, "taken": false, "gold": false}]
	var before_shells: int = shells_got
	var press: InputEventScreenTouch = InputEventScreenTouch.new()
	press.pressed = true
	press.position = Vector2(160.0, 420.0)
	handle_input(press)
	for i in range(90):
		process_game(1.0 / 60.0)
	var release: InputEventScreenTouch = InputEventScreenTouch.new()
	release.pressed = false
	release.position = Vector2(160.0, 420.0)
	handle_input(release)
	var ok: bool = lean < 40.0 and shells_got > before_shells and state == "ride"
	var got: int = shells_got
	var lean_now: float = lean
	start_game()
	return {"ok": ok, "lean": lean_now, "shells": got, "level": level,
		"score": ctx.score}

# --- drawing ---
func _draw_shell(p: Vector2, gold: bool) -> void:
	var col: Color = Color(1.0, 0.78, 0.25) if gold else Color(1.0, 0.72, 0.62)
	var pts: PackedVector2Array = PackedVector2Array()
	pts.append(p + Vector2(0, 16))
	for i in range(9):
		var ang: float = PI + float(i) * PI / 8.0
		pts.append(p + Vector2(cos(ang) * 24.0, sin(ang) * 22.0 + 8.0))
	draw_colored_polygon(pts, col)
	for i in range(5):
		var ang2: float = PI + float(i) * PI / 4.0
		draw_line(p + Vector2(0, 14), p + Vector2(cos(ang2) * 22.0,
			sin(ang2) * 20.0 + 8.0), Color(0.72, 0.40, 0.30, 0.8), 3.0, true)
	circ(p + Vector2(0, 14), 6.0, Color(1, 1, 1, 0.85))
	if gold:
		star(p + Vector2(16, -18), 9.0, Color(1.0, 0.92, 0.45), time * 2.0)

func _draw_surfer(p: Vector2) -> void:
	var tilt: float = clampf(lean, -100.0, 100.0) * 0.0042
	var wob: float = sin(time * 7.0) * clampf(absf(lean) / 100.0, 0.0, 1.0) * 0.10
	draw_set_transform(p, tilt + wob, Vector2.ONE)
	# board
	var board: PackedVector2Array = PackedVector2Array([
		Vector2(-78, 18), Vector2(58, 10), Vector2(86, 2), Vector2(60, 20),
		Vector2(-70, 27)])
	draw_colored_polygon(board, Color(1.0, 0.72, 0.20))
	draw_line(Vector2(-70, 20), Vector2(66, 11), Color(0.85, 0.30, 0.22), 5.0, true)
	# legs, torso, arms counter-balancing against the lean
	var arm_swing: float = clampf(-lean * 0.55, -46.0, 46.0)
	draw_line(Vector2(-16, 12), Vector2(-30, -34), Color(0.14, 0.30, 0.55), 15.0, true)
	draw_line(Vector2(22, 10), Vector2(16, -36), Color(0.14, 0.30, 0.55), 15.0, true)
	draw_line(Vector2(-8, -32), Vector2(2, -84), Color(0.92, 0.32, 0.28), 30.0, true)
	draw_line(Vector2(0, -76), Vector2(-52, -92 + arm_swing), Color(0.96, 0.76, 0.58), 12.0, true)
	draw_line(Vector2(0, -76), Vector2(54, -92 - arm_swing), Color(0.96, 0.76, 0.58), 12.0, true)
	circ(Vector2(4, -104), 19.0, Color(0.96, 0.76, 0.58))
	draw_arc(Vector2(4, -107), 19.0, PI * 1.02, PI * 1.98, 20,
		Color(0.18, 0.12, 0.08), 11.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.35, 0.72, 0.95), Color(0.75, 0.92, 0.98))
	# sun + clouds
	circ(Vector2(W - 170, top_pad + 66), 44, Color(1.0, 0.90, 0.45))
	ring(Vector2(W - 170, top_pad + 66), 58, Color(1.0, 0.90, 0.45, 0.45), 6.0)
	for i in range(5):
		var cx: float = fmod(float(i) * 330.0 - scroll * 0.12, W + 320.0) - 160.0
		var cy: float = top_pad + 46.0 + float(i % 3) * 34.0
		circ(Vector2(cx, cy), 30, Color(1, 1, 1, 0.85))
		circ(Vector2(cx + 36, cy + 6), 24, Color(1, 1, 1, 0.85))
		circ(Vector2(cx - 36, cy + 8), 22, Color(1, 1, 1, 0.85))
	# distant headland
	draw_colored_polygon(PackedVector2Array([Vector2(0, 300), Vector2(240, 208),
		Vector2(470, 300)]), Color(0.30, 0.55, 0.48, 0.75))
	# the wave: big curling face filling the lower scene
	var face: PackedVector2Array = PackedVector2Array()
	face.append(Vector2(0, H))
	face.append(Vector2(0, 330))
	for i in range(25):
		var fx: float = float(i) / 24.0 * W
		var fy: float = 330.0 - sin(float(i) / 24.0 * PI) * 118.0 \
			+ sin(scroll * 0.01 + float(i) * 0.9) * 7.0
		face.append(Vector2(fx, fy))
	face.append(Vector2(W, 330))
	face.append(Vector2(W, H))
	draw_colored_polygon(face, Color(0.06, 0.55, 0.72))
	# face bands showing the rideable lanes
	for band in range(5):
		var by: float = FACE_TOP + float(band) * 86.0
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(17):
			var bx: float = float(i) / 16.0 * W
			pts.append(Vector2(bx, by + sin(scroll * 0.008 + float(i) * 0.8
				+ float(band)) * 9.0))
		draw_polyline(pts, Color(0.35, 0.85, 0.92, 0.35), 10.0, true)
	# foam crest
	for i in range(26):
		var fx2: float = fmod(float(i) * 57.0 - scroll * 0.9, W + 80.0) - 40.0
		var fy2: float = 318.0 - sin(clampf(fx2, 0.0, W) / W * PI) * 112.0
		circ(Vector2(fx2, fy2), 15.0 + float(i % 3) * 5.0, Color(1, 1, 1, 0.9))
	# whitewater at the base
	draw_rect(Rect2(0, H - 58, W, 58), Color(0.85, 0.97, 1.0, 0.9))
	for i in range(20):
		var wx: float = fmod(float(i) * 74.0 - scroll * 1.25, W + 90.0) - 45.0
		circ(Vector2(wx, H - 56.0 + sin(time * 5.0 + float(i)) * 5.0), 17.0,
			Color(1, 1, 1, 0.95))
	# shells on the face
	for s in shells:
		var sd: Dictionary = s
		var sy: float = lerpf(FACE_TOP, FACE_BOT,
			(float(sd["lane"]) + 100.0) / 200.0)
		_draw_shell(Vector2(float(sd["x"]), sy + sin(time * 4.0
			+ float(sd["x"]) * 0.02) * 5.0), bool(sd["gold"]))
	# tube barrel overlay
	if in_tube:
		draw_arc(Vector2(SURFER_X + 60, 400), 300.0, PI * 0.72, PI * 1.72, 40,
			Color(0.05, 0.42, 0.62, 0.55), 120.0, true)
		draw_arc(Vector2(SURFER_X + 60, 400), 238.0, PI * 0.78, PI * 1.66, 40,
			Color(1, 1, 1, 0.75), 16.0, true)
		txt("TUBE!", SURFER_X + 60, 168, 40, Color(1.0, 0.90, 0.40), 240)
	# surfer (hidden mid-wipeout under the foam)
	if state != "wipeout":
		_draw_surfer(Vector2(SURFER_X, _surfer_y()))
	else:
		_draw_shell(Vector2(SURFER_X, _surfer_y() + 30.0), false)
		txt("WIPEOUT!", W * 0.5, H * 0.44, 62, Color(1.0, 0.45, 0.35), 620)
	# spray particles
	for p in spray:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.85
		circ(pos, 6.0 * a + 2.0, Color(col.r, col.g, col.b, a * 0.9))
	# hold-side indicators
	if hold_dir < 0.0:
		rr(Rect2(18, H * 0.5 - 60, 74, 120), Color(1, 1, 1, 0.28), 18)
		txt("<", 55, H * 0.5 + 18, 52, Color.WHITE, 74)
	if hold_dir > 0.0:
		rr(Rect2(W - 92, H * 0.5 - 60, 74, 120), Color(1, 1, 1, 0.28), 18)
		txt(">", W - 55, H * 0.5 + 18, 52, Color.WHITE, 74)
	# balance meter: needle over danger/sweet zones + stability bar
	var meter: Rect2 = Rect2(W * 0.5 - 300, top_pad + 12, 600, 30)
	rr(meter, Color(0.85, 0.25, 0.20, 0.92), 14)
	var sweet_rect: Rect2 = Rect2(meter.position.x + meter.size.x
		* (0.5 - SWEET / 224.0), meter.position.y,
		meter.size.x * (SWEET * 2.0 / 224.0), meter.size.y)
	rr(sweet_rect, Color(0.30, 0.90, 0.45), 8)
	var danger_l: Rect2 = Rect2(meter.position.x + meter.size.x
		* (0.5 - DANGER / 224.0), meter.position.y,
		meter.size.x * ((DANGER - SWEET) / 224.0), meter.size.y)
	var danger_r: Rect2 = Rect2(meter.position.x + meter.size.x
		* (0.5 + SWEET / 224.0), meter.position.y,
		meter.size.x * ((DANGER - SWEET) / 224.0), meter.size.y)
	rr(danger_l, Color(1.0, 0.75, 0.25), 4)
	rr(danger_r, Color(1.0, 0.75, 0.25), 4)
	var needle_x: float = meter.position.x + meter.size.x \
		* clampf(0.5 + lean / 224.0, 0.0, 1.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(needle_x - 13, meter.position.y - 4),
		Vector2(needle_x + 13, meter.position.y - 4),
		Vector2(needle_x, meter.position.y + 26)]), Color.WHITE)
	txt("BALANCE", W * 0.5, meter.position.y + 58, 24, Color.WHITE, 220)
	var stab: Rect2 = Rect2(W * 0.5 - 300, meter.position.y + 66, 600, 16)
	rr(stab, Color(0, 0, 0, 0.45), 8)
	var stab_col: Color = Color(0.35, 0.95, 0.85) if stability > 35.0 \
		else Color(1.0, 0.40, 0.30)
	rr(Rect2(stab.position, Vector2(stab.size.x * stability / 100.0,
		stab.size.y)), stab_col, 8)
	# wave progress
	var prog: Rect2 = Rect2(40, top_pad + 16, 300, 18)
	rr(prog, Color(0, 0, 0, 0.45), 9)
	rr(Rect2(prog.position, Vector2(prog.size.x
		* clampf(distance / goal, 0.0, 1.0), prog.size.y)),
		Color(1.0, 0.80, 0.30), 9)
	txt("WAVE %d" % level, 190, top_pad + 62, 26, Color.WHITE, 300)
	# lives as mini boards
	for i in range(lives):
		rr(Rect2(W - 70 - float(i) * 34.0, top_pad + 14, 16, 52),
			Color(1.0, 0.72, 0.20), 8)
	# message / hint pill
	var pill: Rect2 = Rect2(W * 0.5 - 380, H - 50, 760, 42)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.04, 0.30, 0.45, 0.95), 16)
		txt(msg, W * 0.5, H - 21, 27, Color.WHITE, 740)
	else:
		rr(pill, Color(0, 0, 0, 0.38), 16)
		txt("Hold left / right to shift weight - stay in the green!",
			W * 0.5, H - 21, 26, Color(1, 1, 1, 0.95), 740)
	if state == "banner":
		txt("WAVE RIDDEN!", W * 0.5, H * 0.42, 60, Color(0.45, 1.0, 0.60), 700)

extends "res://scripts/game_base.gd"
## Skate Park Trickline — landscape 1280x720. You auto-roll through the park;
## tap exactly as each marked feature reaches the sweet ring to ollie the
## gap, grind the rail or flip off the kicker. Chain clean tricks to build
## your combo multiplier, bail on bad timing, and hit each park's score
## target before the run ends. 5 parks, faster every time.

var level: int = 1
var state: String = "roll"  # roll | bail | banner
var state_t: float = 0.0
var world_x: float = 0.0
var speed: float = 430.0
var run_length: float = 9000.0
var target_score: int = 1500
var run_score: int = 0  # score earned this park (ctx score is cumulative)
var combo: int = 0
var best_combo: int = 0
var lives: int = 3
var tricks_landed: int = 0
var features: Array = []  # {x, type, done}
var trick_t: float = 0.0  # >0 while a trick animation plays
var trick_kind: String = ""
var air_h: float = 0.0
var invuln_t: float = 0.0
var particles: Array = []  # {pos, vel, t, col}
var msg: String = ""
var msg_t: float = 0.0
var last_result: String = ""
var result_t: float = 0.0

const SKATER_X: float = 360.0
const GROUND_Y: float = 598.0
const PERFECT_WIN: float = 34.0
const GOOD_WIN: float = 86.0
const BAIL_WIN: float = 168.0

func meta() -> Dictionary:
	return {"title": "Skate Park Trickline", "tagline": "Time the tap. Chain the combo.",
		"howto": ["You auto-roll - tap as a feature hits the ring.",
			"Ollie gaps, grind rails, flip off kickers.",
			"Perfect timing builds your combo multiplier.",
			"Bad timing = bail. Hit the target in 5 parks!"],
		"bg": Color(0.20, 0.16, 0.38), "accent": Color(1.0, 0.62, 0.20),
		"accent2": Color(0.35, 0.90, 0.95)}

func start_game() -> void:
	level = 1
	lives = 3
	best_combo = 0
	_load_park()

func _load_park() -> void:
	state = "roll"
	world_x = 0.0
	speed = 410.0 + float(level) * 46.0
	run_score = 0
	combo = 0
	tricks_landed = 0
	trick_t = 0.0
	air_h = 0.0
	invuln_t = 0.0
	target_score = 1200 + level * 650
	features = []
	var kinds: Array = ["ollie", "grind", "flip"]
	var count: int = 11 + level * 2
	var fx: float = 1150.0
	for i in range(count):
		var kind: String = str(kinds[rng.randi_range(0, 2)])
		features.append({"x": fx, "type": kind, "done": false})
		fx += rng.randf_range(620.0, 820.0) - float(level) * 26.0
	run_length = fx + 700.0
	msg = "Park %d: score %d before the run ends!" % [level, target_score]
	if level == 3:
		msg = "Park 3: faster roll, tighter timing!"
	elif level == 5:
		msg = "Final park: full speed. Chain everything!"
	msg_t = 3.0
	_update_hud()

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("PARK %d/5   RUN %d/%d   COMBO x%d   LIVES %d" % [level,
		run_score, target_score, maxi(combo, 1), lives])

func _feature_screen_x(f: Dictionary) -> float:
	return float(f["x"]) - world_x + SKATER_X

func _next_feature() -> int:
	for i in range(features.size()):
		var f: Dictionary = features[i]
		if not bool(f["done"]):
			return i
	return -1

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-210, 210),
			rng.randf_range(-320, -40)), "t": 0.0, "col": col})

func _trick_name(kind: String, perfect: bool) -> String:
	if kind == "ollie":
		return "PERFECT OLLIE!" if perfect else "Ollie!"
	if kind == "grind":
		return "PERFECT GRIND!" if perfect else "Grind!"
	return "PERFECT KICKFLIP!" if perfect else "Kickflip!"

func _land_trick(kind: String, perfect: bool) -> void:
	combo += 1
	best_combo = maxi(best_combo, combo)
	tricks_landed += 1
	var base: int = 120
	if kind == "grind":
		base = 160
	elif kind == "flip":
		base = 200
	if perfect:
		base = int(float(base) * 1.8)
	var pts: int = base * maxi(combo, 1)
	run_score += pts
	ctx.add_score(pts)
	trick_kind = kind
	trick_t = 0.62
	last_result = "%s +%d" % [_trick_name(kind, perfect), pts]
	result_t = 1.3
	ctx.sfx("good" if perfect else "pop", 1.0 + float(mini(combo, 8)) * 0.05)
	if perfect:
		ctx.sfx("coin", 1.15)
		_burst(Vector2(SKATER_X, GROUND_Y - 90.0), Color(1.0, 0.85, 0.35), 16)
	elif kind == "grind":
		_burst(Vector2(SKATER_X, GROUND_Y - 26.0), Color(1.0, 0.70, 0.30), 12)
	msg = ("Combo x%d - keep chaining!" % combo) if combo >= 3 else ""
	msg_t = 1.2 if combo >= 3 else 0.0
	_update_hud()

func _bail(reason: String) -> void:
	if invuln_t > 0.0:
		return
	lives -= 1
	combo = 0
	state = "bail"
	state_t = 1.35
	trick_t = 0.0
	air_h = 0.0
	ctx.sfx("hurt")
	ctx.sfx("bad", 0.85)
	_burst(Vector2(SKATER_X, GROUND_Y - 50.0), Color(1.0, 0.55, 0.40), 18)
	msg = reason
	msg_t = 1.8
	last_result = "BAIL!"
	result_t = 1.3
	_update_hud()

func _tap_trick() -> void:
	if state != "roll":
		return
	var idx: int = _next_feature()
	if idx < 0:
		# plain ollie between features, no penalty
		trick_kind = "ollie"
		trick_t = 0.5
		ctx.sfx("jump", 1.1)
		return
	var f: Dictionary = features[idx]
	var sx: float = _feature_screen_x(f)
	var dist: float = absf(sx - SKATER_X)
	if dist > BAIL_WIN:
		trick_kind = "ollie"
		trick_t = 0.5
		ctx.sfx("jump", 1.1)
		return
	f["done"] = true
	features[idx] = f
	var kind: String = str(f["type"])
	if dist <= PERFECT_WIN:
		_land_trick(kind, true)
	elif dist <= GOOD_WIN:
		_land_trick(kind, false)
	else:
		var early: bool = sx > SKATER_X
		_bail("Too %s! Bail on the %s." % ["early" if early else "late", kind])

func _run_finished() -> void:
	if run_score >= target_score:
		var bonus: int = 300 + level * 150 + best_combo * 40
		ctx.add_score(bonus)
		ctx.sfx("win")
		state = "banner"
		state_t = 2.0
		msg = "Park %d cleared! Bonus +%d" % [level, bonus]
		msg_t = 2.0
		_burst(Vector2(SKATER_X, GROUND_Y - 120.0), Color(0.50, 1.0, 0.60), 24)
	else:
		ctx.end_game(false, "PARK %d: %d OF %d" % [level, run_score, target_score])

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if result_t > 0.0:
		result_t -= delta
	if invuln_t > 0.0:
		invuln_t -= delta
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
	# trick airtime arc
	if trick_t > 0.0:
		trick_t -= delta
		var phase: float = clampf(1.0 - trick_t / 0.62, 0.0, 1.0)
		var peak: float = 118.0
		if trick_kind == "grind":
			peak = 34.0
		elif trick_kind == "flip":
			peak = 150.0
		air_h = sin(phase * PI) * peak
		if trick_t <= 0.0:
			air_h = 0.0
	if state == "banner":
		world_x += speed * 0.5 * delta
		state_t -= delta
		if state_t <= 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "TRICKLINE CHAMPION!")
			else:
				_load_park()
		return
	if state == "bail":
		state_t -= delta
		if state_t <= 0.0:
			if lives <= 0:
				ctx.end_game(false, "TOO MANY BAILS IN PARK %d" % level)
			else:
				state = "roll"
				invuln_t = 1.2
				msg = "Back up - %d lives left." % lives
				msg_t = 1.6
				_update_hud()
		return
	# rolling
	var cur_speed: float = speed + world_x * 0.006
	world_x += cur_speed * delta
	# features that roll past untapped
	for i in range(features.size()):
		var f: Dictionary = features[i]
		if bool(f["done"]):
			continue
		var sx: float = _feature_screen_x(f)
		if sx < SKATER_X - GOOD_WIN:
			f["done"] = true
			features[i] = f
			var kind: String = str(f["type"])
			if kind == "flip":
				combo = 0
				msg = "Rolled past the kicker - combo lost."
				msg_t = 1.5
				ctx.sfx("bad", 0.9)
				_update_hud()
			else:
				_bail("No %s - straight into it!" % kind)
				return
	if world_x >= run_length:
		_run_finished()

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		_tap_trick()

func smoke_exercise() -> Dictionary:
	# Park a grind rail dead in the sweet ring and tap: must land perfect,
	# build combo, then keep rolling without bailing.
	lives = 3
	_load_park()
	world_x = 2000.0
	features = [{"x": world_x, "type": "grind", "done": false},
		{"x": world_x + 4000.0, "type": "ollie", "done": false}]
	run_length = world_x + 8000.0
	var before: int = tricks_landed
	_tap_trick()
	var landed: bool = tricks_landed > before and combo >= 1
	for i in range(60):
		process_game(1.0 / 60.0)
	var ok: bool = landed and state == "roll" and run_score > 0
	var got: int = run_score
	start_game()
	return {"ok": ok, "run_score": got, "level": level, "score": ctx.score}

# --- drawing ---
func _draw_feature(f: Dictionary) -> void:
	var sx: float = _feature_screen_x(f)
	if sx < -260.0 or sx > W + 260.0:
		return
	var kind: String = str(f["type"])
	var done: bool = bool(f["done"])
	var alpha: float = 0.45 if done else 1.0
	if kind == "ollie":
		# gap with cones either side
		draw_rect(Rect2(sx - 78, GROUND_Y, 156, 30), Color(0.08, 0.08, 0.14, alpha))
		for side in [-1.0, 1.0]:
			var s: float = float(side)
			var cone: PackedVector2Array = PackedVector2Array([
				Vector2(sx + s * 104.0 - 20, GROUND_Y),
				Vector2(sx + s * 104.0 + 20, GROUND_Y),
				Vector2(sx + s * 104.0, GROUND_Y - 52)])
			draw_colored_polygon(cone, Color(0.98, 0.48, 0.16, alpha))
			draw_line(Vector2(sx + s * 104.0 - 12, GROUND_Y - 22),
				Vector2(sx + s * 104.0 + 12, GROUND_Y - 22),
				Color(1, 1, 1, alpha), 7.0, true)
		txt("OLLIE", sx, GROUND_Y - 86, 27, Color(1.0, 0.80, 0.35, alpha), 170)
	elif kind == "grind":
		# handrail
		draw_line(Vector2(sx - 120, GROUND_Y - 58), Vector2(sx + 120, GROUND_Y - 58),
			Color(0.82, 0.86, 0.92, alpha), 11.0, true)
		draw_line(Vector2(sx - 96, GROUND_Y - 58), Vector2(sx - 96, GROUND_Y),
			Color(0.55, 0.60, 0.68, alpha), 9.0, true)
		draw_line(Vector2(sx + 96, GROUND_Y - 58), Vector2(sx + 96, GROUND_Y),
			Color(0.55, 0.60, 0.68, alpha), 9.0, true)
		draw_line(Vector2(sx, GROUND_Y - 58), Vector2(sx, GROUND_Y),
			Color(0.55, 0.60, 0.68, alpha), 9.0, true)
		txt("GRIND", sx, GROUND_Y - 96, 27, Color(0.45, 0.92, 0.98, alpha), 170)
	else:
		# kicker ramp
		var ramp: PackedVector2Array = PackedVector2Array([
			Vector2(sx - 110, GROUND_Y), Vector2(sx + 70, GROUND_Y),
			Vector2(sx + 70, GROUND_Y - 96)])
		draw_colored_polygon(ramp, Color(0.42, 0.36, 0.62, alpha))
		draw_line(Vector2(sx - 110, GROUND_Y), Vector2(sx + 70, GROUND_Y - 96),
			Color(1.0, 0.62, 0.20, alpha), 9.0, true)
		txt("FLIP", sx - 10, GROUND_Y - 126, 27, Color(1.0, 0.62, 0.85, alpha), 170)
	# timing ring shrinks onto the feature as it nears the skater
	if not done:
		var dist: float = absf(sx - SKATER_X)
		if dist < 560.0:
			var rr2: float = 46.0 + dist * 0.16
			var col: Color = Color(0.50, 1.0, 0.60) if dist <= PERFECT_WIN \
				else (Color(1.0, 0.85, 0.35) if dist <= GOOD_WIN \
				else Color(1, 1, 1, 0.55))
			ring(Vector2(sx, GROUND_Y - 44), rr2, col, 4.5)

func _draw_skater() -> void:
	var p: Vector2 = Vector2(SKATER_X, GROUND_Y - air_h)
	var crouch: float = 0.0
	if state == "roll" and trick_t <= 0.0:
		crouch = 8.0 + sin(time * 6.0) * 3.0
	# shadow
	circ(Vector2(SKATER_X, GROUND_Y + 14), 52.0 - air_h * 0.14,
		Color(0, 0, 0, 0.30))
	if state == "bail":
		# sprawled on the concrete, board skittering away
		draw_line(p + Vector2(-46, -12), p + Vector2(38, -22),
			Color(0.20, 0.72, 0.55), 26.0, true)
		circ(p + Vector2(58, -30), 19, Color(0.96, 0.76, 0.58))
		draw_line(p + Vector2(-40, -14), p + Vector2(-84, -44),
			Color(0.22, 0.24, 0.38), 14.0, true)
		draw_line(p + Vector2(-30, -10), p + Vector2(-70, 2),
			Color(0.22, 0.24, 0.38), 14.0, true)
		var bx: float = SKATER_X + 130.0 + sin(time * 9.0) * 8.0
		draw_line(Vector2(bx - 44, GROUND_Y - 6), Vector2(bx + 44, GROUND_Y - 12),
			Color(0.95, 0.45, 0.20), 10.0, true)
		return
	# board (flips under the feet during a kickflip)
	var board_rot: float = 0.0
	if trick_t > 0.0 and trick_kind == "flip":
		board_rot = (1.0 - trick_t / 0.62) * TAU
	elif trick_t > 0.0 and trick_kind == "grind":
		board_rot = -0.06
	draw_set_transform(p + Vector2(0, -8), board_rot, Vector2.ONE)
	rr(Rect2(-56, -7, 112, 13), Color(0.95, 0.45, 0.20), 6)
	draw_line(Vector2(-56, 0), Vector2(56, 0), Color(1.0, 0.85, 0.35), 4.0, true)
	circ(Vector2(-36, 10), 8, Color(0.16, 0.16, 0.20))
	circ(Vector2(36, 10), 8, Color(0.16, 0.16, 0.20))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# legs / torso / arms
	var hip: Vector2 = p + Vector2(0, -58 + crouch)
	draw_line(hip, p + Vector2(-34, -14), Color(0.22, 0.24, 0.38), 15.0, true)
	draw_line(hip, p + Vector2(34, -14), Color(0.22, 0.24, 0.38), 15.0, true)
	var shoulder: Vector2 = hip + Vector2(10, -56)
	draw_line(hip, shoulder, Color(0.20, 0.72, 0.55), 28.0, true)
	var arm_lift: float = -26.0 if trick_t > 0.0 else 6.0
	draw_line(shoulder, shoulder + Vector2(-46, arm_lift),
		Color(0.96, 0.76, 0.58), 12.0, true)
	draw_line(shoulder, shoulder + Vector2(48, arm_lift * 0.6),
		Color(0.96, 0.76, 0.58), 12.0, true)
	circ(shoulder + Vector2(6, -30), 20, Color(0.96, 0.76, 0.58))
	draw_arc(shoulder + Vector2(6, -33), 20, PI * 1.02, PI * 1.98, 20,
		Color(0.92, 0.30, 0.25), 12.0, true)
	rr(Rect2(shoulder + Vector2(12, -40), Vector2(30, 9)), Color(0.92, 0.30, 0.25), 4)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.98, 0.58, 0.38), Color(0.36, 0.26, 0.55))
	circ(Vector2(W - 200, top_pad + 78), 46, Color(1.0, 0.85, 0.45))
	# skyline parallax
	for i in range(9):
		var bx: float = fmod(float(i) * 190.0 - world_x * 0.18, W + 240.0) - 120.0
		var bh: float = 130.0 + float((i * 53) % 110)
		draw_rect(Rect2(bx, GROUND_Y - bh, 130, bh), Color(0.22, 0.18, 0.40, 0.85))
		for wy in range(4):
			for wx in range(3):
				if (i + wy + wx) % 3 != 0:
					draw_rect(Rect2(bx + 16.0 + float(wx) * 38.0,
						GROUND_Y - bh + 18.0 + float(wy) * 34.0, 18, 22),
						Color(1.0, 0.85, 0.45, 0.75))
	# background halfpipe + ramps silhouette
	var hp_x: float = fmod(500.0 - world_x * 0.35, W + 700.0) - 350.0
	draw_arc(Vector2(hp_x, GROUND_Y - 30), 190.0, PI * 0.08, PI * 0.92, 36,
		Color(0.30, 0.34, 0.55, 0.8), 26.0, true)
	# concrete ground with scrolling seams + graffiti stripes
	draw_rect(Rect2(0, GROUND_Y, W, H - GROUND_Y), Color(0.42, 0.43, 0.50))
	draw_rect(Rect2(0, GROUND_Y, W, 12), Color(0.58, 0.59, 0.66))
	for i in range(14):
		var gx: float = fmod(float(i) * 118.0 - world_x, W + 140.0) - 70.0
		draw_line(Vector2(gx, GROUND_Y + 14), Vector2(gx - 26, H),
			Color(0, 0, 0, 0.20), 4.0)
	for i in range(6):
		var sx2: float = fmod(float(i) * 330.0 - world_x * 1.0, W + 260.0) - 130.0
		var cols: Array = [Color(0.95, 0.45, 0.20, 0.5), Color(0.35, 0.90, 0.95, 0.5),
			Color(1.0, 0.85, 0.35, 0.5)]
		var gcol: Color = cols[i % 3]
		rr(Rect2(sx2, GROUND_Y + 56, 150, 20), gcol, 9)
	# sweet-spot marker under the skater
	draw_colored_polygon(PackedVector2Array([
		Vector2(SKATER_X - 26, GROUND_Y + 34), Vector2(SKATER_X + 26, GROUND_Y + 34),
		Vector2(SKATER_X, GROUND_Y + 12)]), Color(0.50, 1.0, 0.60, 0.9))
	# features, then skater
	for i in range(features.size()):
		var f: Dictionary = features[i]
		_draw_feature(f)
	_draw_skater()
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.85
		star(pos, 10.0 * a + 3.0, Color(col.r, col.g, col.b, a))
	# run progress + target bar
	var prog: Rect2 = Rect2(40, top_pad + 14, 380, 20)
	rr(prog, Color(0, 0, 0, 0.45), 10)
	rr(Rect2(prog.position, Vector2(prog.size.x
		* clampf(world_x / run_length, 0.0, 1.0), prog.size.y)),
		Color(0.45, 0.90, 0.98), 10)
	txt("RUN", 80, top_pad + 62, 24, Color.WHITE, 90)
	var tbar: Rect2 = Rect2(40, top_pad + 72, 380, 20)
	rr(tbar, Color(0, 0, 0, 0.45), 10)
	var tcol: Color = Color(0.50, 1.0, 0.60) if run_score >= target_score \
		else Color(1.0, 0.75, 0.30)
	rr(Rect2(tbar.position, Vector2(tbar.size.x
		* clampf(float(run_score) / float(maxi(target_score, 1)), 0.0, 1.0),
		tbar.size.y)), tcol, 10)
	txt("TARGET %d" % target_score, 140, top_pad + 120, 24, Color.WHITE, 220)
	# combo + lives
	if combo >= 2:
		txt("COMBO x%d" % combo, W - 190, top_pad + 52, 42,
			Color(1.0, 0.85, 0.35), 340)
	for i in range(lives):
		circ(Vector2(W - 60 - float(i) * 44.0, top_pad + 92), 15,
			Color(0.95, 0.40, 0.35))
		circ(Vector2(W - 66 - float(i) * 44.0, top_pad + 86), 5,
			Color(1, 1, 1, 0.7))
	if result_t > 0.0 and last_result != "":
		var rcol: Color = Color(1.0, 0.50, 0.40) if last_result == "BAIL!" \
			else Color(0.55, 1.0, 0.65)
		txt(last_result, W * 0.5, top_pad + 128, 46, rcol, 760)
	# message / hint pill
	var pill: Rect2 = Rect2(W * 0.5 - 380, H - 50, 760, 42)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.16, 0.12, 0.34, 0.96), 16)
		txt(msg, W * 0.5, H - 21, 27, Color.WHITE, 740)
	else:
		rr(pill, Color(0, 0, 0, 0.40), 16)
		txt("Tap when the feature reaches the green ring!",
			W * 0.5, H - 21, 26, Color(1, 1, 1, 0.95), 740)
	if state == "banner":
		txt("PARK CLEARED!", W * 0.5, H * 0.40, 60, Color(0.50, 1.0, 0.60), 720)

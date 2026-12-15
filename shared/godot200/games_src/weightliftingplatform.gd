extends "res://scripts/game_base.gd"
## Weightlifting Platform — portrait 720x1280. Each lift is three timing
## bars: GRIP, PULL, LOCKOUT. Tap to stop the sweeping marker in the green
## zone (yellow is shaky, red drops the bar). The weight climbs 10 kg per
## made lift, bars speed up and green shrinks, and lockout wobbles. Three
## failed attempts ends the meet; clear 8 lifts for the title.

var round_i: int = 1
var weight_kg: int = 60
var fails_left: int = 3
var lifts_made: int = 0
var phase: int = 0  # 0 grip, 1 pull, 2 lockout
var phase_results: Array = []  # 0 pending, 1 green, 2 yellow, 3 red
var marker: float = 0.0  # 0..1 along the bar
var marker_dir: float = 1.0
var green_center: float = 0.5
var state: String = "aim"  # aim | celebrate | drop | banner
var state_t: float = 0.0
var lock_t: float = 0.0  # brief pause between phases
var bar_lift: float = 0.0  # 0 floor .. 1 overhead, animated
var shake: float = 0.0
var perfects: int = 0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

const TARGET_LIFTS: int = 8
const PHASE_NAMES: Array = ["GRIP", "PULL", "LOCKOUT"]
const BAR_RECT := Rect2(60, 1010, 600, 64)
const PLATFORM_Y: float = 900.0

func meta() -> Dictionary:
	return {"title": "Weightlifting Platform", "tagline": "Grip. Pull. Lock it out!",
		"howto": ["Tap to stop each bar: GRIP, PULL, then LOCKOUT.",
			"Stop in the green. Yellow wobbles, red drops it!",
			"Weight rises 10 kg per lift, bars get faster.",
			"3 failed attempts ends it. Make 8 lifts to win!"],
		"bg": Color(0.16, 0.14, 0.30), "accent": Color(0.98, 0.55, 0.22),
		"accent2": Color(0.45, 0.90, 0.60)}

func start_game() -> void:
	round_i = 1
	weight_kg = 60
	fails_left = 3
	lifts_made = 0
	perfects = 0
	particles = []
	_setup_lift()
	msg = "Opening lift: %d kg. Stop the GRIP bar in green!" % weight_kg
	msg_t = 3.0

func _setup_lift() -> void:
	phase = 0
	phase_results = [0, 0, 0]
	state = "aim"
	lock_t = 0.0
	bar_lift = 0.0
	shake = 0.0
	_new_bar()
	_update_hud()

func _new_bar() -> void:
	marker = 0.0 if rng.randf() < 0.5 else 1.0
	marker_dir = 1.0 if marker < 0.5 else -1.0
	green_center = rng.randf_range(0.32, 0.68)

func _green_half() -> float:
	return maxf(0.105 - float(round_i) * 0.006 - float(phase) * 0.008, 0.045)

func _marker_speed() -> float:
	return 0.78 + float(round_i) * 0.075 + float(phase) * 0.24

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("%d KG   LIFT %d/%d   FAILS %d" % [weight_kg, lifts_made,
		TARGET_LIFTS, fails_left])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _add(n: int) -> void:
	if ctx != null:
		ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-240, 240),
			rng.randf_range(-380, -80)), "t": 0.0, "col": col})

func _effective_marker() -> float:
	var m: float = marker
	if phase == 2 and state == "aim":
		# lockout wobble, worse after a shaky pull
		var wob: float = 0.045 + (0.05 if int(phase_results[1]) == 2 else 0.0)
		m += sin(time * 9.0) * wob
	return clampf(m, 0.0, 1.0)

func _stop_bar() -> void:
	if state != "aim" or lock_t > 0.0:
		return
	var m: float = _effective_marker()
	var dist: float = absf(m - green_center)
	var gh: float = _green_half()
	var result: int = 3
	if dist <= gh:
		result = 1
	elif dist <= gh + 0.13:
		result = 2
	phase_results[phase] = result
	var phase_name: String = str(PHASE_NAMES[phase])
	if result == 1:
		var center_bonus: int = int((1.0 - dist / gh) * 40.0)
		_add(50 + center_bonus)
		if center_bonus >= 32:
			perfects += 1
			msg = "%s PERFECT! +%d" % [phase_name, 50 + center_bonus]
			_sfx("coin", 1.2)
		else:
			msg = "%s locked in green! +%d" % [phase_name, 50 + center_bonus]
			_sfx("good")
		msg_t = 1.4
		_burst(Vector2(W * 0.5, 640), Color(0.55, 1.0, 0.62), 10)
	elif result == 2:
		_add(20)
		shake = 0.7
		msg = "%s shaky - hold on!" % phase_name
		msg_t = 1.4
		_sfx("pop", 0.8)
	else:
		_fail_lift(phase_name)
		return
	if phase >= 2:
		_make_lift()
	else:
		phase += 1
		lock_t = 0.45
		_new_bar()

func _make_lift() -> void:
	lifts_made += 1
	var bonus: int = 150 + weight_kg * 2
	_add(bonus)
	state = "celebrate"
	state_t = 1.9
	_sfx("win", 1.1)
	_burst(Vector2(W * 0.5, 430), Color(1.0, 0.88, 0.35), 30)
	msg = "%d kg MADE! Bonus +%d" % [weight_kg, bonus]
	msg_t = 1.9
	_update_hud()

func _fail_lift(phase_name: String) -> void:
	fails_left -= 1
	state = "drop"
	state_t = 1.7
	shake = 1.0
	_sfx("hurt")
	_burst(Vector2(W * 0.5, PLATFORM_Y - 60), Color(0.85, 0.85, 0.90), 18)
	msg = "%s missed - bar dropped! %d attempts left." % [phase_name, fails_left]
	msg_t = 1.8
	_update_hud()

func _after_lift() -> void:
	if lifts_made >= TARGET_LIFTS:
		if ctx != null:
			ctx.end_game(true, "%d KG CHAMPION!" % weight_kg)
		return
	if fails_left <= 0:
		if ctx != null:
			ctx.end_game(false, "OUT OF ATTEMPTS")
		return
	if state == "celebrate":
		round_i += 1
		weight_kg += 10
		msg = "Next: %d kg. Bars faster, green smaller!" % weight_kg
	else:
		msg = "Same weight: %d kg. You have got this!" % weight_kg
	msg_t = 2.2
	_setup_lift()

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if shake > 0.0:
		shake = maxf(shake - delta * 1.4, 0.0)
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 680.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.95:
			kept.append(d)
	particles = kept
	# bar height follows phase progress
	var target_lift: float = 0.0
	if state == "celebrate":
		target_lift = 1.0
	elif state == "aim":
		target_lift = float(phase) * 0.38
	bar_lift = move_toward(bar_lift, target_lift, delta * 2.6)
	match state:
		"aim":
			if lock_t > 0.0:
				lock_t -= delta
			else:
				marker += marker_dir * _marker_speed() * delta
				if marker >= 1.0:
					marker = 1.0
					marker_dir = -1.0
				elif marker <= 0.0:
					marker = 0.0
					marker_dir = 1.0
		"celebrate", "drop":
			state_t -= delta
			if state_t <= 0.0:
				_after_lift()

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		_stop_bar()

func smoke_exercise() -> Dictionary:
	# Stop all three bars dead-centre and verify the lift is made.
	_setup_lift()
	for i in range(3):
		lock_t = 0.0
		marker = green_center
		_stop_bar()
	var ok: bool = state == "celebrate" and lifts_made >= 1
	return {"ok": ok, "lifts": lifts_made, "weight": weight_kg,
		"perfects": perfects}

# --- drawing ---
func _draw_lifter() -> void:
	var cx: float = W * 0.5
	var wob: float = sin(time * 26.0) * 7.0 * shake
	if phase == 2 and state == "aim":
		wob += sin(time * 9.0) * 4.0
	var crouch: float = (1.0 - bar_lift) * 46.0
	var hip := Vector2(cx + wob * 0.4, PLATFORM_Y - 190.0 + crouch)
	var shoulder := hip + Vector2(wob * 0.6, -105.0 + crouch * 0.4)
	var bar_y: float = lerpf(PLATFORM_Y - 52.0, 352.0, bar_lift) + wob
	var hand_l := Vector2(cx - 118.0 + wob, bar_y)
	var hand_r := Vector2(cx + 118.0 + wob, bar_y)
	# legs (split stance under load)
	var foot_l := Vector2(cx - 96.0, PLATFORM_Y)
	var foot_r := Vector2(cx + 96.0, PLATFORM_Y)
	var knee_l := Vector2(cx - 104.0, PLATFORM_Y - 96.0 + crouch * 0.5)
	var knee_r := Vector2(cx + 104.0, PLATFORM_Y - 96.0 + crouch * 0.5)
	var skin := Color(0.96, 0.76, 0.58)
	draw_line(hip, knee_l, skin, 26.0, true)
	draw_line(knee_l, foot_l, skin, 22.0, true)
	draw_line(hip, knee_r, skin, 26.0, true)
	draw_line(knee_r, foot_r, skin, 22.0, true)
	rr(Rect2(foot_l + Vector2(-30, -14), Vector2(62, 20)), Color(0.98, 0.45, 0.25), 8)
	rr(Rect2(foot_r + Vector2(-32, -14), Vector2(62, 20)), Color(0.98, 0.45, 0.25), 8)
	# singlet torso + belt
	draw_line(hip, shoulder, Color(0.85, 0.22, 0.28), 62.0, true)
	rr(Rect2(hip + Vector2(-38, -22), Vector2(76, 26)), Color(0.16, 0.16, 0.22), 8)
	circ(shoulder + Vector2(0, 34), 17, Color(1.0, 0.88, 0.35))
	# arms to the bar
	draw_line(shoulder + Vector2(-24, 6), hand_l, skin, 21.0, true)
	draw_line(shoulder + Vector2(24, 6), hand_r, skin, 21.0, true)
	# head, straining face
	var head := shoulder + Vector2(wob * 0.5, -52.0)
	circ(head, 34, skin)
	draw_arc(head, 34, PI * 1.02, PI * 1.98, 24, Color(0.14, 0.11, 0.09), 14.0, true)
	circ(head + Vector2(-12, -2), 4.5, Color(0.12, 0.10, 0.10))
	circ(head + Vector2(12, -2), 4.5, Color(0.12, 0.10, 0.10))
	if state == "celebrate":
		draw_arc(head + Vector2(0, 8), 15, 0.25, PI - 0.25, 18,
			Color(0.35, 0.16, 0.12), 5.0, true)
	else:
		draw_line(head + Vector2(-13, 16), head + Vector2(13, 16),
			Color(0.35, 0.16, 0.12), 6.0, true)
	# barbell: plates grow with the weight
	var plate_r: float = 52.0 + float(weight_kg - 60) * 0.55
	var bar_l := Vector2(cx - 238.0 + wob, bar_y)
	var bar_r := Vector2(cx + 238.0 + wob, bar_y)
	draw_line(bar_l, bar_r, Color(0.80, 0.83, 0.90), 11.0, true)
	var plate_cols: Array = [Color(0.88, 0.25, 0.28), Color(0.25, 0.50, 0.95),
		Color(0.98, 0.80, 0.28), Color(0.30, 0.80, 0.45)]
	var n_plates: int = clampi(2 + (weight_kg - 60) / 20, 2, 5)
	for i in range(n_plates):
		var off: float = 196.0 - float(i) * 27.0
		var pr: float = plate_r - float(i) * 9.0
		var pcol: Color = plate_cols[i % plate_cols.size()]
		circ(Vector2(cx - off + wob, bar_y), pr, pcol)
		circ(Vector2(cx + off + wob, bar_y), pr, pcol)
		ring(Vector2(cx - off + wob, bar_y), pr, Color(0, 0, 0, 0.28), 4.0)
		ring(Vector2(cx + off + wob, bar_y), pr, Color(0, 0, 0, 0.28), 4.0)
	circ(hand_l, 14, skin)
	circ(hand_r, 14, skin)
	if state == "celebrate":
		for i in range(3):
			star(Vector2(cx - 190.0 + float(i) * 190.0, 268.0 + sin(time * 6.0 + float(i)) * 10.0),
				22, Color(1.0, 0.88, 0.35), time + float(i))

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.15, 0.13, 0.30), Color(0.26, 0.20, 0.42))
	# arena lights + crowd
	for i in range(4):
		var lx: float = 90.0 + float(i) * 180.0
		draw_colored_polygon(PackedVector2Array([Vector2(lx, top_pad + 6),
			Vector2(lx - 95, 760), Vector2(lx + 95, 760)]),
			Color(1.0, 0.95, 0.70, 0.07))
		circ(Vector2(lx, top_pad + 16), 17, Color(1.0, 0.95, 0.72))
	for row in range(3):
		for i in range(26):
			var cx2: float = 18.0 + float(i) * 27.5 + float(row % 2) * 13.0
			var cy: float = top_pad + 58.0 + float(row) * 34.0 \
				+ sin(time * 4.5 + float(i) * 0.7 + float(row)) * 2.5
			var palette: Array = [Color(0.92, 0.50, 0.42), Color(0.50, 0.68, 0.95),
				Color(0.98, 0.86, 0.48), Color(0.60, 0.90, 0.62)]
			var ccol: Color = palette[(i + row * 2) % palette.size()]
			circ(Vector2(cx2, cy), 9, ccol)
	rr(Rect2(W * 0.5 - 200, top_pad + 168, 400, 52), Color(0.85, 0.25, 0.28), 12)
	txt("%d KG" % weight_kg, W * 0.5, top_pad + 207, 40, Color.WHITE, 390)
	# platform
	rr(Rect2(70, PLATFORM_Y, W - 140, 42), Color(0.62, 0.44, 0.28), 8)
	rr(Rect2(70, PLATFORM_Y, W - 140, 12), Color(0.78, 0.58, 0.38), 6)
	draw_rect(Rect2(0, PLATFORM_Y + 42, W, H - PLATFORM_Y - 42), Color(0.20, 0.18, 0.32))
	_draw_lifter()
	# phase chips
	for i in range(3):
		var chip := Rect2(70.0 + float(i) * 200.0, 936, 180, 52)
		var res: int = int(phase_results[i])
		var chip_col := Color(1, 1, 1, 0.14)
		if i == phase and state == "aim":
			chip_col = Color(0.98, 0.80, 0.28)
		elif res == 1:
			chip_col = Color(0.30, 0.80, 0.42)
		elif res == 2:
			chip_col = Color(0.95, 0.72, 0.25)
		elif res == 3:
			chip_col = Color(0.88, 0.30, 0.28)
		rr(chip, chip_col, 14)
		var label: String = str(PHASE_NAMES[i])
		if res == 1:
			label += " OK"
		elif res == 2:
			label += " ~"
		elif res == 3:
			label += " X"
		var tcol: Color = Color(0.10, 0.08, 0.16) if chip_col.a > 0.5 and i == phase \
			else Color.WHITE
		txt(label, chip.get_center().x, chip.get_center().y + 11, 28, tcol, 176)
	# timing bar with zones
	rr(BAR_RECT.grow(8), Color(0, 0, 0, 0.45), 20)
	rr(BAR_RECT, Color(0.88, 0.30, 0.28), 16)
	var gh: float = _green_half()
	var y_half: float = gh + 0.13
	var gx: float = BAR_RECT.position.x + BAR_RECT.size.x * (green_center - y_half)
	rr(Rect2(gx, BAR_RECT.position.y, BAR_RECT.size.x * y_half * 2.0, BAR_RECT.size.y),
		Color(0.98, 0.80, 0.28), 12)
	var gx2: float = BAR_RECT.position.x + BAR_RECT.size.x * (green_center - gh)
	rr(Rect2(gx2, BAR_RECT.position.y, BAR_RECT.size.x * gh * 2.0, BAR_RECT.size.y),
		Color(0.32, 0.88, 0.45), 10)
	var center_x: float = BAR_RECT.position.x + BAR_RECT.size.x * green_center
	draw_line(Vector2(center_x, BAR_RECT.position.y + 6),
		Vector2(center_x, BAR_RECT.end.y - 6), Color.WHITE, 4.0)
	if state == "aim":
		var mx: float = BAR_RECT.position.x + BAR_RECT.size.x * _effective_marker()
		draw_colored_polygon(PackedVector2Array([
			Vector2(mx, BAR_RECT.position.y - 26), Vector2(mx - 17, BAR_RECT.position.y - 56),
			Vector2(mx + 17, BAR_RECT.position.y - 56)]), Color.WHITE)
		rr(Rect2(mx - 7, BAR_RECT.position.y - 8, 14, BAR_RECT.size.y + 16),
			Color.WHITE, 7)
		ring(Vector2(mx, BAR_RECT.get_center().y), 17, Color(0.12, 0.12, 0.20), 5.0)
		var prompt: String = "TAP in the green - %s!" % str(PHASE_NAMES[phase])
		if phase == 2:
			prompt = "LOCKOUT wobbles - TAP in the green!"
		txt(prompt, W * 0.5, 1108, 31, Color.WHITE, 660)
	# attempts (barbell icons) + lifts progress
	for i in range(3):
		var ax: float = 92.0 + float(i) * 58.0
		var acol: Color = Color(0.98, 0.55, 0.22) if i < fails_left else Color(1, 1, 1, 0.22)
		draw_line(Vector2(ax - 20, 1146), Vector2(ax + 20, 1146), acol, 6.0, true)
		circ(Vector2(ax - 20, 1146), 13, acol)
		circ(Vector2(ax + 20, 1146), 13, acol)
	txt("attempts", 150, 1186, 22, Color(1, 1, 1, 0.8), 200)
	for i in range(TARGET_LIFTS):
		var px: float = 330.0 + float(i) * 44.0
		var pcol: Color = Color(0.45, 0.90, 0.60) if i < lifts_made else Color(1, 1, 1, 0.22)
		circ(Vector2(px, 1146), 15, pcol)
	txt("lifts made", 484, 1186, 22, Color(1, 1, 1, 0.8), 240)
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.95
		star(pos, 11.0 * a + 3.0, Color(col.r, col.g, col.b, a))
	var pill := Rect2(36, H - 76, W - 72, 54)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.16, 0.14, 0.34, 0.95), 17)
		txt(msg, W * 0.5, H - 41, 27, Color.WHITE, W - 100)
	else:
		rr(pill, Color(0, 0, 0, 0.42), 17)
		txt("Chalk up. Breathe. Own the platform!", W * 0.5, H - 41, 27,
			Color(1, 1, 1, 0.95), W - 100)
	if state == "celebrate":
		txt("LIFT MADE!", W * 0.5, 300, 60, Color(0.55, 1.0, 0.62), 640)
	elif state == "drop":
		txt("NO LIFT", W * 0.5, 300, 60, Color(1.0, 0.45, 0.38), 640)

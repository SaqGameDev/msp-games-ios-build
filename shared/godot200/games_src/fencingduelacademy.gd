extends "res://scripts/game_base.gd"
## Fencing Duel Academy — landscape 1280x720. The opponent telegraphs a high
## or low strike; parry the matching zone (tap top/bottom half, or swipe
## up/down) before the blade lands, then tap in the opening to riposte.
## First to 5 touches wins the bout; 5 opponents, each faster, and from
## bout 3 they feint — switching line mid-telegraph.

var level: int = 1
var my_touches: int = 0
var opp_touches: int = 0
var target_touches: int = 5
var state: String = "idle"  # idle | telegraph | riposte | point | banner
var state_t: float = 0.0
var attack_high: bool = true
var feinted: bool = false
var feint_at: float = -1.0
var telegraph_total: float = 1.0
var riposte_total: float = 0.9
var parry_flash: int = 0  # 0 none, 1 high, 2 low
var parry_flash_t: float = 0.0
var parry_good: bool = false
var lunge_t: float = 0.0  # opponent lunge animation
var my_lunge_t: float = 0.0
var hurt_t: float = 0.0
var drag_accum: float = 0.0
var dragging: bool = false
var parries: int = 0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var pending: int = 0  # 0 none, 1 bout won, 2 bout lost

const MY_X: float = 430.0
const OPP_X: float = 850.0
const FLOOR_Y: float = 598.0
const NAMES: Array = ["Novice Nico", "Cadet Cara", "Foilist Finn", "Maestro Mara", "Champion Cato"]

func meta() -> Dictionary:
	return {"title": "Fencing Duel Academy", "tagline": "Read the blade. Parry. Riposte!",
		"howto": ["Watch the telegraph: HIGH or LOW strike coming.",
			"Tap the top or bottom half (or swipe) to parry that line.",
			"After a parry, tap fast in the opening to riposte!",
			"First to 5 touches wins. Beat all 5 fencers!"],
		"bg": Color(0.10, 0.12, 0.24), "accent": Color(0.98, 0.80, 0.28),
		"accent2": Color(0.45, 0.85, 0.95)}

func start_game() -> void:
	level = 1
	parries = 0
	_load_bout()

func _load_bout() -> void:
	my_touches = 0
	opp_touches = 0
	target_touches = 5
	particles = []
	pending = 0
	state = "idle"
	state_t = 1.1
	var name_s: String = str(NAMES[level - 1])
	msg = "Bout %d vs %s - first to %d touches!" % [level, name_s, target_touches]
	if level == 3:
		msg = "Bout 3: %s feints! Watch for the switch!" % name_s
	elif level == 5:
		msg = "Final bout vs %s - lightning fast!" % name_s
	msg_t = 2.6
	_update_hud()

func _update_hud() -> void:
	if ctx == null:
		return
	var name_s: String = str(NAMES[level - 1])
	ctx.set_hud("BOUT %d/5 %s   YOU %d - %d OPP" % [level, name_s.to_upper(), my_touches, opp_touches])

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

func _start_telegraph() -> void:
	state = "telegraph"
	attack_high = rng.randf() < 0.5
	feinted = false
	telegraph_total = maxf(1.18 - float(level) * 0.13, 0.52)
	state_t = telegraph_total
	feint_at = -1.0
	if level >= 3 and rng.randf() < 0.38 + float(level) * 0.05:
		feint_at = telegraph_total * rng.randf_range(0.35, 0.6)
	_sfx("tap", 0.8)

func _parry(high: bool) -> void:
	if state != "telegraph":
		return
	parry_flash = 1 if high else 2
	parry_flash_t = 0.35
	if high == attack_high:
		parry_good = true
		parries += 1
		_add(20)
		state = "riposte"
		riposte_total = maxf(1.0 - float(level) * 0.07, 0.62)
		state_t = riposte_total
		msg = "Parried! TAP NOW to riposte!"
		msg_t = riposte_total
		_sfx("hit", 1.5)
		_burst(Vector2(MY_X + 150, 300.0 if attack_high else 470.0),
			Color(1.0, 0.88, 0.35), 12)
	else:
		parry_good = false
		_get_hit("Wrong line - the blade slips through!")

func _riposte() -> void:
	if state != "riposte":
		return
	my_lunge_t = 0.45
	var speed_bonus: int = int(state_t / riposte_total * 60.0)
	my_touches += 1
	_add(100 + speed_bonus)
	_sfx("coin")
	_burst(Vector2(OPP_X - 60, 360), Color(0.55, 1.0, 0.60), 18)
	msg = "Touch! Riposte lands +%d" % (100 + speed_bonus)
	msg_t = 1.5
	_after_touch()

func _get_hit(reason: String) -> void:
	opp_touches += 1
	hurt_t = 0.5
	lunge_t = 0.45
	_sfx("hurt")
	_burst(Vector2(MY_X + 40, 380), Color(1.0, 0.45, 0.40), 14)
	msg = reason
	msg_t = 1.6
	_after_touch()

func _after_touch() -> void:
	state = "point"
	state_t = 1.25
	if my_touches >= target_touches:
		pending = 1
	elif opp_touches >= target_touches:
		pending = 2
	_update_hud()

func _after_point() -> void:
	if pending == 1:
		pending = 0
		var bonus: int = 300 + level * 150
		_add(bonus)
		_sfx("win")
		msg = "Bout won %d-%d! Bonus +%d" % [my_touches, opp_touches, bonus]
		msg_t = 2.0
		state = "banner"
		state_t = 2.0
	elif pending == 2:
		pending = 0
		if ctx != null:
			ctx.end_game(false, "BOUT %d LOST %d-%d" % [level, my_touches, opp_touches])
	else:
		state = "idle"
		state_t = rng.randf_range(0.55, 1.05) - float(level) * 0.05

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if parry_flash_t > 0.0:
		parry_flash_t -= delta
	if lunge_t > 0.0:
		lunge_t -= delta
	if my_lunge_t > 0.0:
		my_lunge_t -= delta
	if hurt_t > 0.0:
		hurt_t -= delta
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 640.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.9:
			kept.append(d)
	particles = kept
	match state:
		"idle":
			state_t -= delta
			if state_t <= 0.0:
				_start_telegraph()
		"telegraph":
			state_t -= delta
			if feint_at > 0.0 and not feinted and state_t <= feint_at:
				feinted = true
				attack_high = not attack_high
				msg = "Feint! The line switches!"
				msg_t = 0.7
				_sfx("pop", 1.3)
			if state_t <= 0.0:
				_get_hit("Too slow - touch against you!")
		"riposte":
			state_t -= delta
			if state_t <= 0.0:
				msg = "Opening closed - opponent recovers."
				msg_t = 1.3
				_sfx("bad", 0.9)
				state = "idle"
				state_t = 0.8
		"point":
			state_t -= delta
			if state_t <= 0.0:
				_after_point()
		"banner":
			state_t -= delta
			if state_t <= 0.0:
				level += 1
				if level > 5:
					if ctx != null:
						ctx.end_game(true, "ACADEMY CHAMPION!")
				else:
					_load_bout()

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		dragging = true
		drag_accum = 0.0
		var p: Vector2 = press_pos(event)
		if state == "riposte":
			_riposte()
		elif state == "telegraph":
			_parry(p.y < H * 0.52)
	elif event is InputEventScreenDrag and dragging:
		var drag_ev: InputEventScreenDrag = event
		var rel: Vector2 = drag_ev.relative
		drag_accum += rel.y
		if state == "telegraph" and absf(drag_accum) > 70.0:
			_parry(drag_accum < 0.0)
			drag_accum = 0.0
	elif is_release(event):
		dragging = false
		drag_accum = 0.0

func smoke_exercise() -> Dictionary:
	# Force a high telegraph, parry it, then riposte; a touch must land.
	var before: int = my_touches
	state = "telegraph"
	attack_high = true
	telegraph_total = 1.0
	state_t = 0.9
	feint_at = -1.0
	_parry(true)
	var in_riposte: bool = state == "riposte"
	_riposte()
	for i in range(30):
		process_game(1.0 / 60.0)
	var ok: bool = in_riposte and my_touches == before + 1
	return {"ok": ok, "touches": my_touches, "parries": parries, "level": level}

# --- drawing ---
func _draw_fencer(x: float, flip: float, suit: Color, trim: Color,
		blade_ang: float, lunge: float, bob: float, mask_col: Color) -> void:
	var hip := Vector2(x + flip * lunge * 46.0, FLOOR_Y - 150.0 + bob)
	var shoulder := hip + Vector2(flip * 16.0, -92.0)
	# legs: en-garde stance, front leg bent, back leg extended
	var front_foot := Vector2(x + flip * (86.0 + lunge * 70.0), FLOOR_Y)
	var front_knee := Vector2(x + flip * (52.0 + lunge * 40.0), FLOOR_Y - 78.0)
	var back_foot := Vector2(x - flip * 96.0, FLOOR_Y)
	draw_line(hip, front_knee, suit, 21.0, true)
	draw_line(front_knee, front_foot, suit, 18.0, true)
	draw_line(hip, back_foot, suit, 19.0, true)
	circ(front_foot + Vector2(flip * 8, -4), 11, trim)
	circ(back_foot + Vector2(-flip * 8, -4), 11, trim)
	# torso jacket
	draw_line(hip, shoulder, suit, 46.0, true)
	draw_line(hip + Vector2(0, -6), shoulder, trim, 10.0, true)
	# back arm swept up for balance
	var back_hand := shoulder + Vector2(-flip * 74.0, -58.0 - lunge * 22.0)
	draw_line(shoulder, back_hand, suit, 15.0, true)
	circ(back_hand, 10, Color(0.96, 0.76, 0.58))
	# sword arm + epee
	var hand := shoulder + Vector2(flip * 78.0, 14.0)
	draw_line(shoulder, hand, suit, 16.0, true)
	circ(hand, 17, trim)  # bell guard
	var tip := hand + Vector2(cos(blade_ang) * flip, sin(blade_ang)) * 218.0
	draw_line(hand, tip, Color(0.88, 0.92, 0.98), 5.0, true)
	circ(tip, 6, Color(1.0, 0.35, 0.30))
	# mask
	var head := shoulder + Vector2(flip * 10.0, -44.0)
	circ(head, 31, mask_col)
	draw_arc(head, 31, -0.5, 2.2, 24, trim, 7.0, true)
	for i in range(4):
		var my: float = head.y - 16.0 + float(i) * 10.0
		draw_line(Vector2(head.x - 24, my), Vector2(head.x + 24, my),
			Color(0, 0, 0, 0.30), 3.0)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.09, 0.11, 0.23), Color(0.17, 0.20, 0.38))
	# academy windows + banners
	for i in range(5):
		var wx: float = 90.0 + float(i) * 250.0
		rr(Rect2(wx, top_pad + 26, 150, 150), Color(0.55, 0.72, 0.92, 0.35), 40)
		rr_outline(Rect2(wx, top_pad + 26, 150, 150), Color(0.85, 0.88, 0.95, 0.6), 40, 4)
		draw_line(Vector2(wx + 75, top_pad + 26), Vector2(wx + 75, top_pad + 176),
			Color(0.85, 0.88, 0.95, 0.5), 4.0)
	rr(Rect2(W * 0.5 - 190, top_pad + 34, 380, 46), Color(0.78, 0.20, 0.22), 10)
	txt("FENCING ACADEMY", W * 0.5, top_pad + 67, 31, Color.WHITE, 370)
	# piste
	draw_rect(Rect2(0, FLOOR_Y, W, H - FLOOR_Y), Color(0.24, 0.26, 0.34))
	rr(Rect2(120, FLOOR_Y - 8, W - 240, 26), Color(0.42, 0.46, 0.56), 8)
	for i in range(9):
		var lx: float = 200.0 + float(i) * 110.0
		draw_line(Vector2(lx, FLOOR_Y - 8), Vector2(lx, FLOOR_Y + 18),
			Color(1, 1, 1, 0.35), 4.0)
	draw_line(Vector2(W * 0.5, FLOOR_Y - 8), Vector2(W * 0.5, FLOOR_Y + 18),
		Color(0.98, 0.80, 0.28), 6.0)
	# parry zones (left side) while a strike is telegraphed
	if state == "telegraph":
		var frac: float = clampf(state_t / telegraph_total, 0.0, 1.0)
		var hi_col := Color(0.45, 0.85, 0.95, 0.16)
		var lo_col := Color(0.98, 0.62, 0.30, 0.16)
		if attack_high:
			hi_col = Color(1.0, 0.30, 0.25, 0.30 + 0.18 * sin(time * 16.0))
		else:
			lo_col = Color(1.0, 0.30, 0.25, 0.30 + 0.18 * sin(time * 16.0))
		rr(Rect2(24, top_pad + 8, 250, 228), hi_col, 18)
		rr(Rect2(24, top_pad + 252, 250, 228), lo_col, 18)
		txt("PARRY HIGH", 149, top_pad + 70, 30, Color.WHITE, 240)
		txt("tap top / swipe up", 149, top_pad + 106, 23, Color(1, 1, 1, 0.8), 240)
		txt("PARRY LOW", 149, top_pad + 314, 30, Color.WHITE, 240)
		txt("tap bottom / swipe down", 149, top_pad + 350, 23, Color(1, 1, 1, 0.8), 240)
		# incoming arrow on the threatened line
		var ay: float = 292.0 if attack_high else 472.0
		var ax: float = OPP_X - 190.0 - frac * 60.0
		draw_colored_polygon(PackedVector2Array([Vector2(ax - 46, ay),
			Vector2(ax, ay - 26), Vector2(ax, ay + 26)]), Color(1.0, 0.32, 0.26))
		txt("HIGH!" if attack_high else "LOW!", W * 0.5, top_pad + 122, 52,
			Color(1.0, 0.42, 0.34), 360)
		# reaction timer bar
		rr(Rect2(W * 0.5 - 180, top_pad + 140, 360, 18), Color(0, 0, 0, 0.45), 9)
		rr(Rect2(W * 0.5 - 180, top_pad + 140, 360.0 * frac, 18),
			Color(0.98, 0.80, 0.28), 9)
	if parry_flash_t > 0.0:
		var fy: float = top_pad + 8.0 if parry_flash == 1 else top_pad + 252.0
		var fc: Color = Color(0.45, 1.0, 0.55, 0.35) if parry_good else Color(1.0, 0.3, 0.25, 0.4)
		rr(Rect2(24, fy, 250, 228), fc, 18)
	# fencers
	var bob: float = sin(time * 3.2) * 4.0
	var my_ang: float = -0.10
	if state == "riposte":
		my_ang = -0.28
	if my_lunge_t > 0.0:
		my_ang = -0.16
	var opp_ang: float = -0.10
	if state == "telegraph":
		opp_ang = -0.55 if attack_high else 0.42
	elif lunge_t > 0.0:
		opp_ang = -0.12
	var my_lunge: float = clampf(my_lunge_t / 0.45, 0.0, 1.0)
	var opp_lunge: float = clampf(lunge_t / 0.45, 0.0, 1.0)
	if state == "telegraph":
		opp_lunge = 0.25 * (1.0 - clampf(state_t / telegraph_total, 0.0, 1.0))
	var my_suit := Color(0.96, 0.96, 0.98)
	if hurt_t > 0.0:
		my_suit = Color(1.0, 0.62, 0.58)
	_draw_fencer(MY_X, 1.0, my_suit, Color(0.20, 0.55, 0.95), my_ang, my_lunge, bob,
		Color(0.30, 0.34, 0.44))
	_draw_fencer(OPP_X, -1.0, Color(0.92, 0.90, 0.86), Color(0.85, 0.25, 0.25), opp_ang,
		opp_lunge, -bob, Color(0.16, 0.16, 0.20))
	txt("YOU", MY_X, FLOOR_Y + 52, 26, Color(0.55, 0.82, 1.0), 160)
	txt(str(NAMES[level - 1]).to_upper(), OPP_X, FLOOR_Y + 52, 26,
		Color(1.0, 0.62, 0.55), 280)
	# touch pips
	for i in range(target_touches):
		var c1: Color = Color(0.45, 0.85, 0.95) if i < my_touches else Color(1, 1, 1, 0.25)
		circ(Vector2(MY_X - 64.0 + float(i) * 32.0, top_pad + 44), 12, c1)
		var c2: Color = Color(1.0, 0.45, 0.38) if i < opp_touches else Color(1, 1, 1, 0.25)
		circ(Vector2(OPP_X - 64.0 + float(i) * 32.0, top_pad + 44), 12, c2)
	# riposte prompt
	if state == "riposte":
		var frac2: float = clampf(state_t / riposte_total, 0.0, 1.0)
		var pulse: float = 1.0 + sin(time * 14.0) * 0.06
		rr(Rect2(W * 0.5 - 230 * pulse, 238, 460 * pulse, 92),
			Color(0.20, 0.72, 0.34, 0.95), 22)
		txt("TAP TO RIPOSTE!", W * 0.5, 298, 46, Color.WHITE, 450)
		rr(Rect2(W * 0.5 - 230, 342, 460, 16), Color(0, 0, 0, 0.45), 8)
		rr(Rect2(W * 0.5 - 230, 342, 460.0 * frac2, 16), Color(0.65, 1.0, 0.70), 8)
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.9
		star(pos, 11.0 * a + 3.0, Color(col.r, col.g, col.b, a))
	var pill := Rect2(W * 0.5 - 400, H - 62, 800, 50)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.10, 0.14, 0.30, 0.95), 16)
		txt(msg, W * 0.5, H - 29, 28, Color.WHITE, 780)
	else:
		rr(pill, Color(0, 0, 0, 0.40), 16)
		txt("En garde... parry the telegraphed line, then riposte!",
			W * 0.5, H - 29, 27, Color(1, 1, 1, 0.95), 780)
	if state == "banner":
		txt("BOUT WON!", W * 0.5, H * 0.46, 68, Color(0.55, 1.0, 0.62), 760)

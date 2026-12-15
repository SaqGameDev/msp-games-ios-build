extends "res://scripts/game_base.gd"
## Marathon Pace Master — portrait 720x1280. A pacing simulation: drag the
## pace slider (or tap - / +) to trade speed against stamina across hills,
## heat, downhills and water stations. Empty the tank and you blow up,
## walking while rivals stream past; three blow-ups is a DNF. Finish on
## the podium to win — score rewards place, time and stamina left.

var progress: float = 0.0
var pace: float = 0.58  # 0..1 effort
var stamina: float = 100.0
var race_t: float = 0.0
var section_idx: int = -1
var blowups: int = 0
var blown_t: float = 0.0  # >0 while walking it off
var finished: bool = false
var dragging_slider: bool = false
var stride: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var rivals: Array = []  # {name, prog, base, col, phase}
var splits_shown: int = 0

const DIST: float = 3400.0
const SECTION_LEN: float = 486.0
# name, drain factor, speed factor, sky tint note index
const SECTIONS: Array = [
	["City Start", 1.0, 1.0], ["Riverside Flat", 0.95, 1.02],
	["The Long Hill", 1.55, 0.86], ["Water Station", 0.55, 0.94],
	["Heat Stretch", 1.45, 0.96], ["Downhill Cruise", 0.70, 1.10],
	["Final Kick", 1.15, 1.0]]
const RIVAL_DEFS: Array = [
	["Amina", 76.5], ["Bruno", 74.5], ["Chika", 73.0],
	["Diego", 71.5], ["Elif", 70.0], ["Farid", 68.0]]
const SLIDER := Rect2(110, 1112, 500, 44)
const MINUS_BTN := Rect2(28, 1096, 72, 76)
const PLUS_BTN := Rect2(620, 1096, 72, 76)

func meta() -> Dictionary:
	return {"title": "Marathon Pace Master", "tagline": "Fast is easy. Finishing fast is art.",
		"howto": ["Drag the pace slider or tap - and + to set effort.",
			"Hard pace drains stamina - hills and heat drain more.",
			"Ease off at water stations to refill the tank.",
			"Empty stamina = blow up! Podium finish wins."],
		"bg": Color(0.98, 0.62, 0.32), "accent": Color(0.98, 0.45, 0.25),
		"accent2": Color(0.20, 0.75, 0.85)}

func start_game() -> void:
	progress = 0.0
	pace = 0.58
	stamina = 100.0
	race_t = 0.0
	section_idx = -1
	blowups = 0
	blown_t = 0.0
	finished = false
	stride = 0.0
	particles = []
	splits_shown = 0
	rivals = []
	var cols: Array = [Color(0.92, 0.30, 0.45), Color(0.25, 0.55, 0.95),
		Color(0.30, 0.80, 0.45), Color(0.95, 0.75, 0.20),
		Color(0.65, 0.40, 0.95), Color(0.95, 0.55, 0.25)]
	for i in range(RIVAL_DEFS.size()):
		var def: Array = RIVAL_DEFS[i]
		var col: Color = cols[i]
		rivals.append({"name": str(def[0]), "prog": rng.randf_range(-30.0, 30.0),
			"base": float(def[1]), "col": col, "phase": rng.randf_range(0.0, TAU),
			"done": false})
	msg = "42.2 km. Pace yourself - the wall is real!"
	msg_t = 3.0
	_update_hud()

func _section() -> int:
	return clampi(int(progress / SECTION_LEN), 0, SECTIONS.size() - 1)

func _place() -> int:
	var ahead: int = 0
	for r in rivals:
		var d: Dictionary = r
		if float(d["prog"]) > progress:
			ahead += 1
	return ahead + 1

func _km() -> float:
	return progress / DIST * 42.2

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("%.1f KM   PLACE %d/7" % [_km(), _place()])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _add(n: int) -> void:
	if ctx != null:
		ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-180, 180),
			rng.randf_range(-320, -60)), "t": 0.0, "col": col})

func _adjust_pace(delta_p: float) -> void:
	pace = clampf(pace + delta_p, 0.05, 1.0)
	_sfx("tap", 0.9 + pace * 0.5)

func _speed() -> float:
	var sec: Array = SECTIONS[_section()]
	var sf: float = float(sec[2])
	if blown_t > 0.0:
		return 26.0
	var tired: float = 1.0
	if stamina < 25.0:
		tired = 0.82 + stamina / 25.0 * 0.18
	return (34.0 + pace * 62.0) * sf * tired

func _blow_up() -> void:
	blowups += 1
	blown_t = 4.5
	_add(-150)
	_sfx("hurt", 0.8)
	_burst(Vector2(W * 0.42, 760), Color(0.70, 0.75, 0.85), 16)
	if blowups >= 3:
		finished = true
		if ctx != null:
			ctx.end_game(false, "DNF - THE WALL WINS")
	else:
		msg = "BLOWN UP! Walking it off... (%d/3)" % blowups
		msg_t = 3.2

func _finish() -> void:
	finished = true
	var place: int = _place()
	var mins: int = int(race_t) / 60
	var secs: int = int(race_t) % 60
	var place_bonus: int = maxi(0, 8 - place) * 220
	var time_bonus: int = maxi(0, int((62.0 - race_t) * 18.0))
	var stam_bonus: int = int(stamina) * 4
	_add(place_bonus + time_bonus + stam_bonus)
	_burst(Vector2(W * 0.5, 520), Color(1.0, 0.85, 0.30), 30)
	if ctx == null:
		return
	if place <= 3:
		ctx.end_game(true, "PODIUM! %d%s IN %d:%02d" % [place,
			"ST" if place == 1 else ("ND" if place == 2 else "RD"), mins, secs])
	else:
		ctx.end_game(false, "FINISHED %dTH IN %d:%02d" % [place, mins, secs])

func process_game(delta: float) -> void:
	super.process_game(delta)
	if finished:
		return
	if msg_t > 0.0:
		msg_t -= delta
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 620.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.9:
			kept.append(d)
	particles = kept
	race_t += delta
	var sec_i: int = _section()
	if sec_i != section_idx:
		section_idx = sec_i
		var sec: Array = SECTIONS[sec_i]
		if race_t > 1.0:
			msg = "%s ahead!" % str(sec[0])
			msg_t = 2.2
			_sfx("pop", 1.1)
	# stamina model
	var sec_now: Array = SECTIONS[sec_i]
	var drain_f: float = float(sec_now[1])
	if blown_t > 0.0:
		blown_t -= delta
		stamina = minf(stamina + 9.0 * delta, 42.0)
		if blown_t <= 0.0:
			msg = "Back running - ease into it!"
			msg_t = 2.0
	else:
		var drain: float = (pace * pace * 3.3 - 0.62) * drain_f
		if sec_i == 3:
			drain -= 2.6  # water station refill
		stamina = clampf(stamina - drain * delta, 0.0, 100.0)
		if stamina <= 0.0:
			_blow_up()
			if finished:
				return
	var spd: float = _speed()
	progress += spd * delta
	stride += delta * (4.0 + pace * 7.0) * (0.45 if blown_t > 0.0 else 1.0)
	# rivals: steady bases with surges, easing on the hill like everyone
	for r in rivals:
		var d: Dictionary = r
		if bool(d["done"]):
			continue
		var rp: float = float(d["prog"])
		var rsec: int = clampi(int(rp / SECTION_LEN), 0, SECTIONS.size() - 1)
		var rsec_arr: Array = SECTIONS[rsec]
		var surge: float = sin(race_t * 0.16 + float(d["phase"])) * 4.5
		var rs: float = (float(d["base"]) + surge) * float(rsec_arr[2])
		rp += rs * delta
		d["prog"] = rp
		if rp >= DIST:
			d["done"] = true
	# 10 km splits score
	var split: int = int(_km() / 10.0)
	if split > splits_shown:
		splits_shown = split
		_add(120)
		msg = "%d km split! Place %d of 7" % [split * 10, _place()]
		msg_t = 2.2
		_sfx("coin", 1.1)
	_update_hud()
	if progress >= DIST:
		progress = DIST
		_finish()

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		var p: Vector2 = press_pos(event)
		if MINUS_BTN.has_point(p):
			_adjust_pace(-0.07)
		elif PLUS_BTN.has_point(p):
			_adjust_pace(0.07)
		elif SLIDER.grow(26).has_point(p):
			dragging_slider = true
			pace = clampf((p.x - SLIDER.position.x) / SLIDER.size.x, 0.05, 1.0)
			_sfx("tap", 0.9 + pace * 0.5)
	elif event is InputEventScreenDrag and dragging_slider:
		var p2: Vector2 = press_pos(event)
		pace = clampf((p2.x - SLIDER.position.x) / SLIDER.size.x, 0.05, 1.0)
	elif is_release(event):
		dragging_slider = false

func smoke_exercise() -> Dictionary:
	# Push the pace up, run two simulated seconds, verify progress + drain.
	var before_prog: float = progress
	var before_stam: float = stamina
	_adjust_pace(0.25)
	for i in range(120):
		process_game(1.0 / 60.0)
	var ok: bool = progress > before_prog + 60.0 and stamina < before_stam \
		and not finished
	return {"ok": ok, "km": snappedf(_km(), 0.1), "stamina": int(stamina),
		"place": _place()}

# --- drawing ---
func _draw_runner(x: float, ground_y: float, scale_f: float, shirt: Color,
		phase: float, blown: bool) -> void:
	var bob: float = absf(sin(phase)) * 10.0 * scale_f
	var hip := Vector2(x, ground_y - 118.0 * scale_f - bob)
	var lean: float = 16.0 * scale_f if not blown else 30.0 * scale_f
	var shoulder := hip + Vector2(lean, -78.0 * scale_f)
	var swing: float = sin(phase) * 52.0 * scale_f
	var knee1 := hip + Vector2(swing * 0.7, 58.0 * scale_f)
	var foot1 := Vector2(x + swing, ground_y - maxf(sin(phase + 1.2), 0.0) * 34.0 * scale_f)
	var knee2 := hip + Vector2(-swing * 0.7, 58.0 * scale_f)
	var foot2 := Vector2(x - swing, ground_y - maxf(sin(phase + PI + 1.2), 0.0) * 34.0 * scale_f)
	var skin := Color(0.96, 0.76, 0.58)
	draw_line(hip, knee2, skin, 15.0 * scale_f, true)
	draw_line(knee2, foot2, skin, 13.0 * scale_f, true)
	draw_line(hip, knee1, skin, 15.0 * scale_f, true)
	draw_line(knee1, foot1, skin, 13.0 * scale_f, true)
	circ(foot1, 10.0 * scale_f, Color(0.98, 0.45, 0.25))
	circ(foot2, 10.0 * scale_f, Color(0.98, 0.45, 0.25))
	rr(Rect2(hip + Vector2(-24, -26) * scale_f, Vector2(50, 34) * scale_f),
		Color(0.16, 0.18, 0.30), int(8.0 * scale_f))
	draw_line(hip, shoulder, shirt, 40.0 * scale_f, true)
	var arm_swing: float = sin(phase + PI) * 34.0 * scale_f
	if blown:
		draw_line(shoulder, shoulder + Vector2(6, 62) * scale_f, skin, 12.0 * scale_f, true)
	else:
		draw_line(shoulder, shoulder + Vector2(arm_swing, 44.0 * scale_f), skin,
			12.0 * scale_f, true)
		draw_line(shoulder, shoulder + Vector2(-arm_swing, 44.0 * scale_f), skin,
			12.0 * scale_f, true)
	var head := shoulder + Vector2(8.0 * scale_f, -34.0 * scale_f)
	circ(head, 24.0 * scale_f, skin)
	draw_arc(head, 24.0 * scale_f, PI * 0.95, PI * 1.95, 20,
		Color(0.16, 0.12, 0.10), 11.0 * scale_f, true)
	rr(Rect2(head + Vector2(-24, -8) * scale_f, Vector2(48, 10) * scale_f),
		Color(0.98, 0.80, 0.28), int(5.0 * scale_f))

func _draw() -> void:
	if ctx == null:
		return
	var sec_i: int = _section()
	var sky_top := Color(0.35, 0.65, 0.95)
	var sky_bot := Color(0.85, 0.92, 0.98)
	if sec_i == 4:
		sky_top = Color(0.98, 0.55, 0.28)
		sky_bot = Color(1.0, 0.82, 0.55)
	elif sec_i == 2:
		sky_top = Color(0.45, 0.62, 0.88)
		sky_bot = Color(0.80, 0.88, 0.94)
	grad_bg(sky_top, sky_bot)
	# sun + clouds scrolling slowly
	var sun_r: float = 62.0 if sec_i == 4 else 48.0
	circ(Vector2(W - 120, top_pad + 110), sun_r, Color(1.0, 0.88, 0.40, 0.95))
	circ(Vector2(W - 120, top_pad + 110), sun_r + 22.0, Color(1.0, 0.88, 0.40, 0.25))
	for i in range(5):
		var cx: float = fmod(float(i) * 210.0 - progress * 0.12, W + 220.0) - 110.0
		var cy: float = top_pad + 70.0 + float(i % 3) * 56.0
		circ(Vector2(cx, cy), 30, Color(1, 1, 1, 0.85))
		circ(Vector2(cx + 34, cy + 6), 24, Color(1, 1, 1, 0.85))
		circ(Vector2(cx - 34, cy + 8), 22, Color(1, 1, 1, 0.85))
	# skyline / hills parallax
	for i in range(8):
		var bx: float = fmod(float(i) * 150.0 - progress * 0.30, W + 180.0) - 90.0
		var bh: float = 120.0 + float((i * 53) % 130)
		if sec_i == 2 or sec_i == 5:
			draw_colored_polygon(PackedVector2Array([Vector2(bx - 110, 700),
				Vector2(bx, 700 - bh - 90.0), Vector2(bx + 110, 700)]),
				Color(0.35, 0.58, 0.42))
		else:
			rr(Rect2(bx - 52, 700 - bh, 104, bh), Color(0.42, 0.52, 0.72), 6)
			for wy in range(4):
				for wx in range(3):
					rr(Rect2(bx - 36 + float(wx) * 28.0, 716 - bh + float(wy) * 34.0, 16, 20),
						Color(1.0, 0.92, 0.60, 0.8), 3)
	# crowd strip
	draw_rect(Rect2(0, 700, W, 64), Color(0.30, 0.42, 0.62))
	for i in range(30):
		var cx2: float = fmod(float(i) * 48.0 - progress * 0.85, W + 60.0) - 30.0
		var palette: Array = [Color(0.95, 0.55, 0.45), Color(0.55, 0.75, 0.98),
			Color(0.98, 0.88, 0.50), Color(0.62, 0.92, 0.65)]
		var ccol: Color = palette[i % palette.size()]
		circ(Vector2(cx2, 726 + sin(time * 5.0 + float(i)) * 3.0), 10, ccol)
		circ(Vector2(cx2 + 22, 750), 10, ccol.darkened(0.15))
	# road
	draw_rect(Rect2(0, 764, W, 240), Color(0.30, 0.31, 0.36))
	draw_line(Vector2(0, 764), Vector2(W, 764), Color(1, 1, 1, 0.7), 5.0)
	for i in range(7):
		var dx: float = fmod(float(i) * 140.0 - progress * 2.4, W + 160.0) - 80.0
		rr(Rect2(dx, 884, 76, 12), Color(1.0, 0.90, 0.45), 6)
	# water station tables / hill sign / heat shimmer props
	if sec_i == 3:
		for i in range(3):
			var tx: float = fmod(float(i) * 320.0 - progress * 2.4, W + 320.0) - 160.0
			rr(Rect2(tx, 812, 120, 16), Color(0.25, 0.65, 0.90), 5)
			draw_line(Vector2(tx + 12, 828), Vector2(tx + 12, 884), Color(0.2, 0.3, 0.4), 8.0)
			draw_line(Vector2(tx + 108, 828), Vector2(tx + 108, 884), Color(0.2, 0.3, 0.4), 8.0)
			for c in range(5):
				rr(Rect2(tx + 10 + float(c) * 22.0, 788, 14, 24), Color.WHITE, 3)
		txt("WATER", W * 0.5, 700 - 14, 34, Color(0.15, 0.55, 0.90), 300)
	# nearby rivals (relative to player), then player
	for r in rivals:
		var d: Dictionary = r
		var rel: float = float(d["prog"]) - progress
		if absf(rel) < 190.0:
			var rx: float = W * 0.42 + rel * 2.6
			var lane_y: float = 948.0 if rel > 0.0 else 1010.0
			var col: Color = d["col"]
			_draw_runner(rx, lane_y, 0.78, col, stride * 0.94 + float(d["phase"]), false)
			txt(str(d["name"]), rx, lane_y + 34, 23, Color.WHITE, 140)
	_draw_runner(W * 0.42, 982, 1.12, Color(0.98, 0.45, 0.25), stride, blown_t > 0.0)
	txt("YOU", W * 0.42, 982 + 40, 26, Color(1.0, 0.85, 0.40), 120)
	if blown_t > 0.0:
		txt("BLOWN UP!", W * 0.5, 560, 58, Color(1.0, 0.35, 0.28), 560)
	# race progress track with all runners
	var track := Rect2(46, top_pad + 26, W - 92, 20)
	rr(track, Color(0, 0, 0, 0.35), 10)
	for i in range(SECTIONS.size() + 1):
		var sx: float = track.position.x + track.size.x * float(i) / float(SECTIONS.size())
		draw_line(Vector2(sx, track.position.y - 6), Vector2(sx, track.position.y + 26),
			Color(1, 1, 1, 0.6), 3.0)
	for r in rivals:
		var d2: Dictionary = r
		var fx: float = track.position.x + track.size.x * clampf(float(d2["prog"]) / DIST, 0.0, 1.0)
		var col2: Color = d2["col"]
		circ(Vector2(fx, track.get_center().y), 11, col2)
		ring(Vector2(fx, track.get_center().y), 11, Color.WHITE, 2.5)
	var my_fx: float = track.position.x + track.size.x * clampf(progress / DIST, 0.0, 1.0)
	star(Vector2(my_fx, track.get_center().y), 17, Color(1.0, 0.85, 0.30), time * 0.6)
	var sec_arr: Array = SECTIONS[sec_i]
	txt("%s   %.1f / 42.2 km" % [str(sec_arr[0]), _km()], W * 0.5, top_pad + 86, 32,
		Color(0.12, 0.20, 0.38), 640)
	# stamina bar
	var stam_rect := Rect2(46, top_pad + 104, W - 92, 34)
	rr(stam_rect, Color(0, 0, 0, 0.40), 14)
	var stam_col := Color(0.35, 0.90, 0.45)
	if stamina < 45.0:
		stam_col = Color(0.98, 0.80, 0.28)
	if stamina < 22.0:
		stam_col = Color(1.0, 0.35, 0.28)
	rr(Rect2(stam_rect.position, Vector2(stam_rect.size.x * stamina / 100.0, 34)),
		stam_col, 14)
	txt("STAMINA %d%%" % int(stamina), W * 0.5, top_pad + 129, 27, Color.WHITE, 400)
	# pace readout + slider + buttons
	var pace_label: String = "EASY"
	if pace > 0.78:
		pace_label = "ALL OUT!"
	elif pace > 0.62:
		pace_label = "TEMPO"
	elif pace > 0.42:
		pace_label = "STEADY"
	txt("PACE %d%%  %s" % [int(pace * 100.0), pace_label], W * 0.5, 1082, 32,
		Color(0.12, 0.20, 0.38), 520)
	rr(MINUS_BTN, Color(0.20, 0.45, 0.80), 18)
	txt("-", MINUS_BTN.get_center().x, MINUS_BTN.get_center().y + 20, 56, Color.WHITE, 72)
	rr(PLUS_BTN, Color(0.98, 0.45, 0.25), 18)
	txt("+", PLUS_BTN.get_center().x, PLUS_BTN.get_center().y + 20, 56, Color.WHITE, 72)
	rr(SLIDER, Color(0, 0, 0, 0.35), 22)
	rr(Rect2(SLIDER.position, Vector2(SLIDER.size.x * pace, SLIDER.size.y)),
		Color(0.98, 0.62, 0.25), 22)
	var knob_x: float = SLIDER.position.x + SLIDER.size.x * pace
	circ(Vector2(knob_x, SLIDER.get_center().y), 34, Color.WHITE)
	ring(Vector2(knob_x, SLIDER.get_center().y), 34, Color(0.98, 0.45, 0.25), 6.0)
	for p in particles:
		var d3: Dictionary = p
		var pos: Vector2 = d3["pos"]
		var col3: Color = d3["col"]
		var a: float = 1.0 - float(d3["t"]) / 0.9
		star(pos, 11.0 * a + 3.0, Color(col3.r, col3.g, col3.b, a))
	var pill := Rect2(36, H - 78, W - 72, 54)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.12, 0.20, 0.38, 0.95), 17)
		txt(msg, W * 0.5, H - 43, 28, Color.WHITE, W - 100)
	else:
		rr(pill, Color(0, 0, 0, 0.42), 17)
		txt("Save something for the final kick!", W * 0.5, H - 43, 27,
			Color(1, 1, 1, 0.95), W - 100)

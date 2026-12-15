extends "res://scripts/game_base.gd"
## Rowing River Regatta — landscape 1280x720. Alternate left/right stroke
## taps (tap the left or right half) in a steady rhythm to row fast and
## straight. Same-side taps veer the shell toward the buoys; strokes on the
## beat build a combo boost. Top two in each heat advance through 4 heats.

var heat: int = 1
var progress: float = 0.0
var speed: float = 0.0
var lateral: float = 0.0  # -1..1 veer inside the lane
var last_side: int = -1  # 0 left, 1 right
var last_stroke_t: float = -10.0
var race_t: float = 0.0
var strokes: int = 0
var perfects: int = 0
var combo: int = 0
var flash_side: int = -1
var flash_t: float = 0.0
var stroke_anim: float = 0.0  # 0..1 oar sweep
var finished: bool = false
var state: String = "race"  # race | banner
var state_t: float = 0.0
var pending_place: int = 0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var rivals: Array = []  # {name, prog, base, col, lane, phase, done}

const DIST_BASE: float = 2150.0
const PLAYER_Y: float = 408.0
const LANE_H: float = 104.0
const RIVAL_DEFS: Array = [
	["Oxford Blue", 0], ["Crimson Crew", 2], ["Emerald Eight", 3]]

func meta() -> Dictionary:
	return {"title": "Rowing River Regatta", "tagline": "Left, right, left, right - fly!",
		"howto": ["Tap LEFT half, then RIGHT half, alternating strokes.",
			"Steady rhythm builds combo speed. Don't spam!",
			"Same-side taps veer you into the buoys.",
			"Finish top 2 to advance. Win the final heat!"],
		"bg": Color(0.10, 0.42, 0.62), "accent": Color(0.98, 0.80, 0.28),
		"accent2": Color(0.45, 0.92, 0.80)}

func _dist() -> float:
	return DIST_BASE + float(heat) * 220.0

func start_game() -> void:
	heat = 1
	_load_heat()

func _load_heat() -> void:
	progress = 0.0
	speed = 0.0
	lateral = 0.0
	last_side = -1
	last_stroke_t = -10.0
	race_t = 0.0
	strokes = 0
	perfects = 0
	combo = 0
	finished = false
	state = "race"
	pending_place = 0
	particles = []
	rivals = []
	var cols: Array = [Color(0.25, 0.45, 0.95), Color(0.88, 0.25, 0.32),
		Color(0.25, 0.78, 0.45)]
	for i in range(RIVAL_DEFS.size()):
		var def: Array = RIVAL_DEFS[i]
		var col: Color = cols[i]
		var base: float = 60.0 + float(heat) * 4.6 + float(i) * 2.4
		rivals.append({"name": str(def[0]), "prog": 0.0, "base": base,
			"col": col, "lane": int(def[1]), "phase": rng.randf_range(0.0, TAU),
			"done": false})
	msg = "Heat %d of 4 - alternate LEFT / RIGHT taps!" % heat
	if heat == 4:
		msg = "FINAL HEAT - the cup is on the line!"
	msg_t = 2.8
	_update_hud()

func _place() -> int:
	var ahead: int = 0
	for r in rivals:
		var d: Dictionary = r
		if float(d["prog"]) > progress:
			ahead += 1
	return ahead + 1

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("HEAT %d/4   PLACE %d/4   %d%%" % [heat, _place(),
		int(progress / _dist() * 100.0)])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _add(n: int) -> void:
	if ctx != null:
		ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-160, 60),
			rng.randf_range(-240, -30)), "t": 0.0, "col": col})

func _stroke(side: int) -> void:
	if state != "race" or finished:
		return
	flash_side = side
	flash_t = 0.28
	stroke_anim = 1.0
	strokes += 1
	var gap: float = race_t - last_stroke_t
	last_stroke_t = race_t
	if side == last_side:
		# same oar again: veer toward that side, weak pull
		lateral = clampf(lateral + (0.38 if side == 1 else -0.38), -1.0, 1.0)
		combo = 0
		speed += 7.0
		msg = "Same side! The shell veers %s!" % ("right" if side == 1 else "left")
		msg_t = 1.2
		_sfx("bad", 0.9)
		_burst(Vector2(430, PLAYER_Y + lateral * 34.0), Color(0.85, 0.95, 1.0), 8)
	else:
		lateral = move_toward(lateral, 0.0, 0.16)
		var power: float = 21.0
		if gap >= 0.42 and gap <= 0.82:
			combo += 1
			perfects += 1
			power = 27.0 + minf(float(combo) * 1.1, 11.0)
			_add(6 + combo)
			if combo > 0 and combo % 8 == 0:
				msg = "Combo x%d - flying!" % combo
				msg_t = 1.2
				_add(40)
			_sfx("good", 1.0 + minf(float(combo) * 0.03, 0.4))
			_burst(Vector2(400, PLAYER_Y + lateral * 34.0),
				Color(0.65, 0.95, 1.0), 7)
		elif gap < 0.42:
			combo = 0
			power = 12.0
			msg = "Too frantic - let the boat run!"
			msg_t = 1.0
			_sfx("tap", 1.3)
		else:
			combo = maxi(combo - 2, 0)
			power = 18.0
			_sfx("tap", 0.95)
		speed = minf(speed + power, 108.0)
	last_side = side

func _finish_heat() -> void:
	finished = true
	var place: int = _place()
	pending_place = place
	var place_bonus: int = maxi(0, 5 - place) * 180
	_add(place_bonus)
	_burst(Vector2(W * 0.5, 380), Color(1.0, 0.88, 0.35), 26)
	if place <= 2:
		_sfx("win")
		msg = "Finished %s! +%d - through to the next heat!" % [
			"1st" if place == 1 else "2nd", place_bonus]
		msg_t = 2.2
		state = "banner"
		state_t = 2.2
	else:
		if ctx != null:
			ctx.end_game(false, "HEAT %d - FINISHED %dTH" % [heat, place])

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if flash_t > 0.0:
		flash_t -= delta
	if stroke_anim > 0.0:
		stroke_anim = maxf(stroke_anim - delta * 2.4, 0.0)
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 560.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.8:
			kept.append(d)
	particles = kept
	if state == "banner":
		state_t -= delta
		if state_t <= 0.0:
			heat += 1
			if heat > 4:
				if ctx != null:
					ctx.end_game(true, "REGATTA CHAMPIONS!")
			else:
				_load_heat()
		return
	if finished:
		return
	race_t += delta
	# drag: veering and buoy scrapes cost speed
	var drag: float = 0.52 + absf(lateral) * 0.55
	if absf(lateral) > 0.82:
		drag += 0.9
		if rng.randf() < delta * 3.0:
			msg = "Scraping the buoys - straighten up!"
			msg_t = 1.0
			_sfx("hurt", 1.2)
	speed = maxf(speed - speed * drag * delta - 4.0 * delta, 0.0)
	progress += speed * delta
	for r in rivals:
		var d2: Dictionary = r
		if bool(d2["done"]):
			continue
		var surge: float = sin(race_t * 0.35 + float(d2["phase"])) * 5.0
		var start_ramp: float = clampf(race_t / 3.0, 0.25, 1.0)
		var rp: float = float(d2["prog"]) + (float(d2["base"]) + surge) * start_ramp * delta
		d2["prog"] = rp
		if rp >= _dist():
			d2["done"] = true
	_update_hud()
	if progress >= _dist():
		progress = _dist()
		_finish_heat()

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		var p: Vector2 = press_pos(event)
		_stroke(0 if p.x < W * 0.5 else 1)

func smoke_exercise() -> Dictionary:
	# Alternate two on-beat strokes and verify the shell surges forward.
	race_t = 1.0
	last_stroke_t = 0.4
	last_side = 1
	var before: float = progress
	_stroke(0)
	race_t += 0.6
	_stroke(1)
	for i in range(60):
		process_game(1.0 / 60.0)
	var ok: bool = strokes >= 2 and progress > before + 20.0 and speed > 5.0
	return {"ok": ok, "strokes": strokes, "perfects": perfects,
		"speed": int(speed), "heat": heat}

# --- drawing ---
func _lane_y(lane: int) -> float:
	return top_pad + 108.0 + float(lane) * LANE_H

func _draw_boat(x: float, y: float, col: Color, phase: float,
		is_player: bool, veer: float) -> void:
	# wake
	for i in range(4):
		var wx: float = x - 150.0 - float(i) * 44.0
		draw_arc(Vector2(wx, y), 20.0 + float(i) * 9.0, -0.7, 0.7, 16,
			Color(1, 1, 1, 0.30 - float(i) * 0.06), 4.0, true)
	# hull (top-down shell)
	var tilt: float = veer * 10.0
	var hull := PackedVector2Array([
		Vector2(x + 170, y + tilt), Vector2(x + 60, y - 21 + tilt * 0.4),
		Vector2(x - 150, y - 13), Vector2(x - 178, y),
		Vector2(x - 150, y + 13), Vector2(x + 60, y + 21 + tilt * 0.4)])
	draw_colored_polygon(hull, col)
	draw_line(Vector2(x - 168, y), Vector2(x + 162, y + tilt),
		Color(1, 1, 1, 0.55), 4.0)
	# rowers + oars
	var sweep: float = sin(phase) * 0.55
	for i in range(4):
		var rx: float = x - 92.0 + float(i) * 56.0
		var ry: float = y + tilt * (float(i) / 4.0)
		circ(Vector2(rx, ry), 15, Color(0.96, 0.76, 0.58))
		rr(Rect2(rx - 14, ry - 9, 28, 18), Color.WHITE, 7)
		var oar_ang: float = sweep + (0.25 if i % 2 == 0 else -0.25)
		var tip_up := Vector2(rx + sin(oar_ang) * 62.0, ry - 66.0)
		var tip_dn := Vector2(rx + sin(oar_ang) * 62.0, ry + 66.0)
		draw_line(Vector2(rx, ry), tip_up, Color(0.55, 0.40, 0.25), 5.0, true)
		draw_line(Vector2(rx, ry), tip_dn, Color(0.55, 0.40, 0.25), 5.0, true)
		rr(Rect2(tip_up + Vector2(-13, -6), Vector2(26, 12)), col, 5)
		rr(Rect2(tip_dn + Vector2(-13, -6), Vector2(26, 12)), col, 5)
	if is_player:
		star(Vector2(x + 196, y + tilt), 15, Color(1.0, 0.85, 0.30), time)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.12, 0.46, 0.66), Color(0.08, 0.34, 0.55))
	# banks with trees + crowd
	draw_rect(Rect2(0, top_pad, W, 66), Color(0.30, 0.62, 0.34))
	draw_rect(Rect2(0, H - 58, W, 58), Color(0.30, 0.62, 0.34))
	for i in range(16):
		var tx: float = fmod(float(i) * 110.0 - progress * 1.6, W + 140.0) - 70.0
		circ(Vector2(tx, top_pad + 30), 26, Color(0.22, 0.52, 0.28))
		circ(Vector2(tx + 18, top_pad + 42), 19, Color(0.28, 0.60, 0.32))
		circ(Vector2(tx + 40, H - 30), 22, Color(0.22, 0.52, 0.28))
	for i in range(40):
		var cx: float = fmod(float(i) * 52.0 - progress * 1.6, W + 80.0) - 40.0
		var palette: Array = [Color(0.95, 0.55, 0.45), Color(0.55, 0.75, 0.98),
			Color(0.98, 0.88, 0.50), Color(0.62, 0.92, 0.65)]
		var ccol: Color = palette[i % palette.size()]
		circ(Vector2(cx, H - 48 + sin(time * 5.0 + float(i) * 0.8) * 2.5), 8, ccol)
	# lane lines + buoys scrolling with the player
	for lane in range(5):
		var ly: float = _lane_y(lane) - LANE_H * 0.5
		if lane == 0:
			ly = top_pad + 66.0
		draw_line(Vector2(0, ly), Vector2(W, ly), Color(1, 1, 1, 0.35), 3.0)
		for i in range(12):
			var bx: float = fmod(float(i) * 130.0 - progress * 2.2, W + 160.0) - 80.0
			var bcol: Color = Color(0.98, 0.45, 0.25) if i % 2 == 0 else Color.WHITE
			circ(Vector2(bx, ly), 8, bcol)
	# finish line when near
	var to_go: float = _dist() - progress
	if to_go < 520.0:
		var fx: float = 470.0 + to_go * 1.55
		for row in range(10):
			for col_i in range(2):
				var ccol2: Color = Color.WHITE if (row + col_i) % 2 == 0 else Color(0.12, 0.12, 0.16)
				draw_rect(Rect2(fx + float(col_i) * 22.0,
					top_pad + 66.0 + float(row) * 52.0, 22, 52), ccol2)
		txt("FINISH", fx + 22, top_pad + 52, 30, Color(1.0, 0.88, 0.40), 200)
	# rival boats (relative x), then player
	for r in rivals:
		var d: Dictionary = r
		var rel: float = float(d["prog"]) - progress
		var rx: float = clampf(470.0 + rel * 1.55, -260.0, W + 260.0)
		var col: Color = d["col"]
		var lane: int = int(d["lane"])
		_draw_boat(rx, _lane_y(lane), col, race_t * 5.2 + float(d["phase"]), false, 0.0)
		if rx > -80.0 and rx < W + 80.0:
			txt(str(d["name"]), rx, _lane_y(lane) - 52, 24, Color.WHITE, 240)
	var my_y: float = PLAYER_Y + lateral * 36.0
	_draw_boat(470, my_y, Color(0.98, 0.72, 0.20), stroke_anim * 2.6, true, lateral)
	txt("YOU", 470, my_y - 56, 26, Color(1.0, 0.88, 0.40), 140)
	# stroke pads
	var pad_l := Rect2(28, H - 168, 300, 96)
	var pad_r := Rect2(W - 328, H - 168, 300, 96)
	var next_side: int = 1 - last_side if last_side >= 0 else 0
	var lc := Color(0.10, 0.30, 0.48, 0.85)
	var rc := Color(0.10, 0.30, 0.48, 0.85)
	if next_side == 0:
		lc = Color(0.20, 0.62, 0.42, 0.92)
	else:
		rc = Color(0.20, 0.62, 0.42, 0.92)
	if flash_t > 0.0 and flash_side == 0:
		lc = Color(0.98, 0.80, 0.28, 0.95)
	if flash_t > 0.0 and flash_side == 1:
		rc = Color(0.98, 0.80, 0.28, 0.95)
	rr(pad_l, lc, 20)
	rr(pad_r, rc, 20)
	txt("< LEFT STROKE", pad_l.get_center().x, pad_l.get_center().y + 12, 34, Color.WHITE, 290)
	txt("RIGHT STROKE >", pad_r.get_center().x, pad_r.get_center().y + 12, 34, Color.WHITE, 290)
	# rhythm + combo meter centre-bottom
	var meter := Rect2(W * 0.5 - 170, H - 158, 340, 26)
	rr(meter, Color(0, 0, 0, 0.45), 13)
	rr(Rect2(meter.position.x + meter.size.x * 0.42 / 1.1, meter.position.y,
		meter.size.x * 0.40 / 1.1, 26), Color(0.40, 0.95, 0.55, 0.85), 8)
	var gap_now: float = clampf(race_t - last_stroke_t, 0.0, 1.1)
	var needle_x: float = meter.position.x + meter.size.x * gap_now / 1.1
	draw_line(Vector2(needle_x, meter.position.y - 6),
		Vector2(needle_x, meter.position.y + 32), Color(1.0, 0.88, 0.35), 6.0)
	txt("RHYTHM", W * 0.5, H - 166, 22, Color(1, 1, 1, 0.9), 200)
	if combo >= 3:
		txt("COMBO x%d" % combo, W * 0.5, H - 104, 34, Color(1.0, 0.88, 0.40), 300)
	# progress strip
	var strip := Rect2(180, top_pad + 14, W - 360, 16)
	rr(strip, Color(0, 0, 0, 0.40), 8)
	for r in rivals:
		var d2: Dictionary = r
		var fx2: float = strip.position.x + strip.size.x * clampf(float(d2["prog"]) / _dist(), 0.0, 1.0)
		var col2: Color = d2["col"]
		circ(Vector2(fx2, strip.get_center().y), 10, col2)
	var my_fx: float = strip.position.x + strip.size.x * clampf(progress / _dist(), 0.0, 1.0)
	star(Vector2(my_fx, strip.get_center().y), 15, Color(1.0, 0.85, 0.30), time * 0.6)
	for p in particles:
		var d3: Dictionary = p
		var pos: Vector2 = d3["pos"]
		var col3: Color = d3["col"]
		var a: float = 1.0 - float(d3["t"]) / 0.8
		circ(pos, 8.0 * a + 2.0, Color(col3.r, col3.g, col3.b, a))
	var pill := Rect2(W * 0.5 - 340, top_pad + 36, 680, 48)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.08, 0.26, 0.42, 0.95), 15)
		txt(msg, W * 0.5, top_pad + 68, 27, Color.WHITE, 660)
	if state == "banner":
		txt("THROUGH!", W * 0.5, H * 0.44, 66, Color(0.55, 1.0, 0.62), 700)

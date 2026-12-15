extends "res://scripts/game_base.gd"
## Spot Seven Differences — landscape 1280x720. Two side-by-side scenes;
## the right one hides 7 changes (color, missing, extra, size). Tap either
## scene on a difference to mark it. Wrong tap costs 5 seconds. 90 seconds
## per round: market, harbor, garden.

var round_i: int = 1
var elements: Array = []  # {kind,x,y,s,ci}
var extras: Array = []  # elements only in the right scene
var diffs: Array = []  # {x,y,found,idx,change,param,extra_idx}
var time_left: float = 90.0
var state: String = "play"  # play | banner | done
var state_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var wrong_marks: Array = []  # {pos(panel coords abs),t}
var particles: Array = []

const ROUND_NAMES: Array = ["MARKET", "HARBOR", "GARDEN"]
const LEFT := Rect2(36, 152, 592, 428)
const RIGHT := Rect2(652, 152, 592, 428)
const PALETTE: Array = [Color(0.92, 0.32, 0.30), Color(0.20, 0.62, 0.72),
	Color(0.62, 0.42, 0.92), Color(0.98, 0.72, 0.22), Color(0.35, 0.78, 0.42),
	Color(0.95, 0.52, 0.72), Color(0.30, 0.48, 0.95), Color(0.96, 0.94, 0.88)]

func meta() -> Dictionary:
	return {"title": "Spot Seven Differences", "tagline": "Same scene? Not quite...",
		"howto": ["Compare the left and right scenes.",
			"Tap a difference on EITHER scene to mark it.",
			"7 differences per scene: colors, missing, extra, size.",
			"Wrong tap: -5 seconds. 90 seconds per round!"],
		"bg": Color(0.14, 0.22, 0.36), "accent": Color(0.98, 0.72, 0.22),
		"accent2": Color(0.35, 0.85, 0.90)}

func _el(kind: String, x: float, y: float, s: float, ci: int) -> Dictionary:
	return {"kind": kind, "x": x, "y": y, "s": s, "ci": ci}

func start_game() -> void:
	round_i = 1
	particles = []
	_setup_round()
	msg = "Round 1: MARKET. Find all 7 differences!"
	msg_t = 3.0

func _setup_round() -> void:
	time_left = 90.0
	state = "play"
	wrong_marks = []
	elements = []
	extras = []
	var raw_diffs: Array = []
	match round_i:
		1:
			elements = [
				_el("sun", 0.12, 0.16, 1.0, 3), _el("cloud", 0.42, 0.13, 1.0, 7),
				_el("cloud", 0.78, 0.18, 0.85, 7), _el("house", 0.16, 0.50, 1.0, 3),
				_el("house", 0.84, 0.48, 0.95, 1), _el("stall", 0.28, 0.68, 1.05, 0),
				_el("stall", 0.56, 0.68, 1.05, 1), _el("stall", 0.82, 0.70, 1.0, 2),
				_el("tree", 0.06, 0.60, 0.95, 4), _el("lamp", 0.42, 0.58, 1.0, 3),
				_el("crate", 0.16, 0.87, 1.0, 3), _el("jar", 0.38, 0.87, 1.0, 2),
				_el("basket", 0.66, 0.87, 1.0, 0), _el("umbrella", 0.93, 0.56, 0.9, 5),
				_el("sign", 0.50, 0.40, 1.0, 4), _el("bird", 0.64, 0.27, 1.0, 6),
				_el("flower", 0.07, 0.91, 1.0, 5), _el("crate", 0.78, 0.89, 0.85, 4)]
			extras = [_el("bird", 0.25, 0.31, 0.9, 0)]
			raw_diffs = [[5, "color", 6], [11, "missing", 0], [-1, "extra", 0],
				[13, "size", 145], [9, "color", 5], [15, "missing", 0],
				[10, "size", 60]]
		2:
			elements = [
				_el("sun", 0.85, 0.15, 1.0, 3), _el("cloud", 0.25, 0.14, 1.0, 7),
				_el("lighthouse", 0.10, 0.52, 1.05, 0), _el("house", 0.34, 0.50, 0.95, 5),
				_el("house", 0.62, 0.48, 0.95, 3), _el("boat", 0.30, 0.78, 1.05, 0),
				_el("boat", 0.58, 0.83, 0.95, 1), _el("boat", 0.84, 0.76, 1.0, 4),
				_el("lamp", 0.46, 0.60, 1.0, 3), _el("crate", 0.18, 0.90, 0.9, 3),
				_el("buoy", 0.72, 0.91, 1.0, 0), _el("bird", 0.48, 0.25, 1.0, 6),
				_el("bird", 0.66, 0.18, 0.9, 2), _el("tree", 0.93, 0.56, 0.9, 4),
				_el("sign", 0.76, 0.58, 0.95, 1), _el("jar", 0.38, 0.90, 0.9, 6),
				_el("stall", 0.90, 0.68, 0.85, 3)]
			extras = [_el("buoy", 0.12, 0.84, 0.95, 3)]
			raw_diffs = [[2, "color", 6], [5, "color", 2], [12, "missing", 0],
				[-1, "extra", 0], [8, "size", 150], [3, "color", 4],
				[16, "missing", 0]]
		_:
			elements = [
				_el("sun", 0.14, 0.15, 1.0, 3), _el("cloud", 0.55, 0.13, 1.0, 7),
				_el("house", 0.50, 0.47, 1.05, 1), _el("tree", 0.14, 0.57, 1.1, 4),
				_el("tree", 0.86, 0.55, 1.1, 4), _el("tree", 0.30, 0.63, 0.8, 4),
				_el("flower", 0.12, 0.87, 1.05, 0), _el("flower", 0.28, 0.91, 1.0, 5),
				_el("flower", 0.72, 0.89, 1.05, 3), _el("flower", 0.89, 0.85, 1.0, 2),
				_el("bench", 0.50, 0.83, 1.05, 3), _el("lamp", 0.36, 0.65, 1.0, 3),
				_el("lamp", 0.66, 0.65, 1.0, 3), _el("bird", 0.74, 0.27, 1.0, 6),
				_el("umbrella", 0.62, 0.75, 0.95, 0), _el("bush", 0.22, 0.79, 1.0, 4),
				_el("bush", 0.81, 0.77, 1.0, 4), _el("sign", 0.44, 0.59, 0.9, 5)]
			extras = [_el("bird", 0.31, 0.25, 0.9, 0)]
			raw_diffs = [[2, "color", 5], [6, "missing", 0], [-1, "extra", 0],
				[10, "size", 150], [11, "color", 6], [4, "color", 3],
				[14, "missing", 0]]
	diffs = []
	for rd in raw_diffs:
		var arr: Array = rd
		var idx: int = int(arr[0])
		var change: String = str(arr[1])
		var param: int = int(arr[2])
		var dx: float = 0.0
		var dy: float = 0.0
		if change == "extra":
			var ex: Dictionary = extras[param]
			dx = float(ex["x"])
			dy = float(ex["y"])
		else:
			var el: Dictionary = elements[idx]
			dx = float(el["x"])
			dy = float(el["y"])
		diffs.append({"x": dx, "y": dy, "found": false, "idx": idx,
			"change": change, "param": param})
	_update_hud()

func _found_count() -> int:
	var n: int = 0
	for d in diffs:
		var dd: Dictionary = d
		if bool(dd["found"]):
			n += 1
	return n

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("%s   FOUND %d/7   TIME %ds   ROUND %d/3" % [
		str(ROUND_NAMES[round_i - 1]), _found_count(),
		maxi(int(ceil(time_left)), 0), round_i])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _say(s: String, t: float = 2.2) -> void:
	msg = s
	msg_t = t

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170, 170),
			rng.randf_range(-260, -40)), "t": 0.0, "col": col})

func _tap_rel(rel: Vector2, panel: Rect2) -> bool:
	if state != "play":
		return false
	# already-found spot: ignore, no penalty
	for d in diffs:
		var dd: Dictionary = d
		if not bool(dd["found"]):
			continue
		var dp: Vector2 = Vector2(float(dd["x"]) * panel.size.x,
			float(dd["y"]) * panel.size.y)
		var tp: Vector2 = Vector2(rel.x * panel.size.x, rel.y * panel.size.y)
		if tp.distance_to(dp) <= 54.0:
			return false
	for i in range(diffs.size()):
		var d2: Dictionary = diffs[i]
		if bool(d2["found"]):
			continue
		var dp2: Vector2 = Vector2(float(d2["x"]) * panel.size.x,
			float(d2["y"]) * panel.size.y)
		var tp2: Vector2 = Vector2(rel.x * panel.size.x, rel.y * panel.size.y)
		if tp2.distance_to(dp2) <= 54.0:
			d2["found"] = true
			diffs[i] = d2
			if ctx != null:
				ctx.add_score(100)
			_sfx("good", 1.0 + float(_found_count()) * 0.06)
			_burst(panel.position + dp2, Color(0.45, 1.0, 0.55), 10)
			_update_hud()
			if _found_count() >= 7:
				var bonus: int = int(time_left) * 5 + 200
				if ctx != null:
					ctx.add_score(bonus)
				_sfx("win", 1.1)
				state = "banner"
				state_t = 2.0
				_say("ALL 7 FOUND! Time bonus +%d" % bonus, 2.0)
			else:
				_say("Got one! %d of 7 found." % _found_count(), 1.4)
			return true
	# wrong tap
	time_left -= 5.0
	wrong_marks.append({"pos": panel.position + Vector2(rel.x * panel.size.x,
		rel.y * panel.size.y), "t": 0.0})
	_sfx("bad")
	_say("No difference there! -5 seconds.", 1.6)
	_update_hud()
	if time_left <= 0.0:
		_time_out()
	return false

func _time_out() -> void:
	if state == "done":
		return
	state = "done"
	_sfx("lose")
	if ctx != null:
		ctx.end_game(false, "TIME UP - %d OF 7 FOUND" % _found_count())

func process_game(delta: float) -> void:
	time += delta
	if msg_t > 0.0:
		msg_t -= delta
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 600.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.85:
			kept.append(d)
	particles = kept
	var kept_m: Array = []
	for m in wrong_marks:
		var md: Dictionary = m
		md["t"] = float(md["t"]) + delta
		if float(md["t"]) < 0.8:
			kept_m.append(md)
	wrong_marks = kept_m
	if state == "play":
		time_left -= delta
		_update_hud()
		if time_left <= 0.0:
			time_left = 0.0
			_time_out()
	elif state == "banner":
		state_t -= delta
		if state_t <= 0.0:
			if round_i >= 3:
				state = "done"
				if ctx != null:
					ctx.end_game(true, "EAGLE EYES!")
			else:
				round_i += 1
				_setup_round()
				_say("Round %d: %s. 7 new differences!" % [round_i,
					str(ROUND_NAMES[round_i - 1])], 2.6)

func handle_input(event: InputEvent) -> void:
	if state != "play" or not is_press(event):
		return
	var pos: Vector2 = press_pos(event)
	for panel in [LEFT, RIGHT]:
		var pr: Rect2 = panel
		if pr.has_point(pos):
			var rel: Vector2 = Vector2((pos.x - pr.position.x) / pr.size.x,
				(pos.y - pr.position.y) / pr.size.y)
			_tap_rel(rel, pr)
			return

func smoke_exercise() -> Dictionary:
	# Tap every difference at its stored position on the left scene.
	var hit: int = 0
	var targets: Array = []
	for d in diffs:
		var dd: Dictionary = d
		targets.append(Vector2(float(dd["x"]), float(dd["y"])))
	for t in targets:
		var rel: Vector2 = t
		if _tap_rel(rel, LEFT):
			hit += 1
	var ok: bool = hit == 7 and _found_count() == 7
	return {"ok": ok, "hit": hit, "found": _found_count(), "round": round_i}

# --- drawing ---
func _draw_el(kind: String, p: Vector2, s: float, col: Color) -> void:
	var u: float = 34.0 * s
	match kind:
		"sun":
			for i in range(8):
				var a: float = float(i) * PI / 4.0 + time * 0.15
				draw_line(p + Vector2(cos(a), sin(a)) * u * 0.85,
					p + Vector2(cos(a), sin(a)) * u * 1.2, col, 5.0, true)
			circ(p, u * 0.78, col)
			circ(p + Vector2(-8, -4) * s, 3.5 * s, Color(0.4, 0.25, 0.05))
			circ(p + Vector2(8, -4) * s, 3.5 * s, Color(0.4, 0.25, 0.05))
			draw_arc(p + Vector2(0, 4) * s, 11 * s, 0.3, PI - 0.3, 14,
				Color(0.4, 0.25, 0.05), 3.5, true)
		"cloud":
			circ(p + Vector2(-26, 6) * s, u * 0.55, col)
			circ(p, u * 0.72, col)
			circ(p + Vector2(28, 7) * s, u * 0.52, col)
			rr(Rect2(p + Vector2(-42, 2) * s, Vector2(84, 22) * s), col, 10)
		"house":
			rr(Rect2(p + Vector2(-42, -6) * s, Vector2(84, 62) * s), col, 5)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-52, -6) * s,
				p + Vector2(0, -52) * s, p + Vector2(52, -6) * s]),
				Color(0.72, 0.30, 0.24))
			rr(Rect2(p + Vector2(-11, 18) * s, Vector2(22, 38) * s),
				Color(0.42, 0.28, 0.16), 4)
			rr(Rect2(p + Vector2(-34, 8) * s, Vector2(18, 18) * s),
				Color(0.80, 0.92, 1.0), 3)
			rr(Rect2(p + Vector2(17, 8) * s, Vector2(18, 18) * s),
				Color(0.80, 0.92, 1.0), 3)
		"stall":
			draw_line(p + Vector2(-46, -34) * s, p + Vector2(-46, 52) * s,
				Color(0.45, 0.32, 0.18), 6.0)
			draw_line(p + Vector2(46, -34) * s, p + Vector2(46, 52) * s,
				Color(0.45, 0.32, 0.18), 6.0)
			for i in range(5):
				var stripe_col: Color = col if i % 2 == 0 else Color(0.97, 0.95, 0.90)
				var x0: float = -56.0 + float(i) * 22.4
				draw_colored_polygon(PackedVector2Array([
					p + Vector2(x0, -52) * s, p + Vector2(x0 + 22.4, -52) * s,
					p + Vector2(x0 + 18, -26) * s, p + Vector2(x0 + 4, -26) * s]),
					stripe_col)
			rr(Rect2(p + Vector2(-50, 16) * s, Vector2(100, 38) * s),
				Color(0.62, 0.44, 0.26), 5)
			for i in range(6):
				var fruit_cols: Array = [Color(0.92, 0.32, 0.30),
					Color(0.98, 0.72, 0.22), Color(0.35, 0.78, 0.42)]
				var fc: Color = fruit_cols[i % 3]
				circ(p + Vector2(-38.0 + float(i) * 15.0, 8) * s, 8.5 * s, fc)
		"tree":
			draw_line(p + Vector2(0, 58) * s, p + Vector2(0, -8) * s,
				Color(0.45, 0.32, 0.18), 11.0 * s)
			circ(p + Vector2(-26, -22) * s, u * 0.72, col)
			circ(p + Vector2(26, -22) * s, u * 0.72, col)
			circ(p + Vector2(0, -48) * s, u * 0.85, col)
			circ(p + Vector2(-14, -40) * s, 6 * s, Color(0.92, 0.32, 0.30))
			circ(p + Vector2(18, -28) * s, 6 * s, Color(0.92, 0.32, 0.30))
		"boat":
			draw_line(p + Vector2(0, 16) * s, p + Vector2(0, -58) * s,
				Color(0.42, 0.28, 0.16), 5.0)
			draw_colored_polygon(PackedVector2Array([p + Vector2(4, -56) * s,
				p + Vector2(4, 12) * s, p + Vector2(44, 12) * s]),
				Color(0.98, 0.96, 0.90))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-4, -44) * s,
				p + Vector2(-4, 12) * s, p + Vector2(-34, 12) * s]),
				Color(0.95, 0.60, 0.30))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-52, 16) * s,
				p + Vector2(52, 16) * s, p + Vector2(36, 44) * s,
				p + Vector2(-36, 44) * s]), col)
		"lighthouse":
			for i in range(4):
				var y0: float = -58.0 + float(i) * 30.0
				var w_top: float = 17.0 + float(i) * 3.5
				var w_bot: float = 17.0 + float(i + 1) * 3.5
				var sc: Color = col if i % 2 == 0 else Color(0.97, 0.95, 0.90)
				draw_colored_polygon(PackedVector2Array([
					p + Vector2(-w_top, y0) * s, p + Vector2(w_top, y0) * s,
					p + Vector2(w_bot, y0 + 30) * s,
					p + Vector2(-w_bot, y0 + 30) * s]), sc)
			rr(Rect2(p + Vector2(-15, -84) * s, Vector2(30, 26) * s),
				Color(1.0, 0.88, 0.40), 4)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-20, -84) * s,
				p + Vector2(0, -104) * s, p + Vector2(20, -84) * s]),
				Color(0.25, 0.22, 0.30))
		"lamp":
			draw_line(p + Vector2(0, 56) * s, p + Vector2(0, -30) * s,
				Color(0.28, 0.30, 0.36), 7.0)
			circ(p + Vector2(0, -42) * s, 17 * s, Color(col.r, col.g, col.b, 0.35))
			circ(p + Vector2(0, -42) * s, 11 * s, col)
			rr(Rect2(p + Vector2(-13, -62) * s, Vector2(26, 9) * s),
				Color(0.28, 0.30, 0.36), 4)
		"crate":
			rr(Rect2(p + Vector2(-30, -26) * s, Vector2(60, 52) * s), col, 5)
			draw_line(p + Vector2(-30, -26) * s, p + Vector2(30, 26) * s,
				Color(0, 0, 0, 0.30), 5.0)
			draw_line(p + Vector2(30, -26) * s, p + Vector2(-30, 26) * s,
				Color(0, 0, 0, 0.30), 5.0)
			rr_outline(Rect2(p + Vector2(-30, -26) * s, Vector2(60, 52) * s),
				Color(0, 0, 0, 0.35), 5, 4)
		"jar":
			rr(Rect2(p + Vector2(-21, -30) * s, Vector2(42, 62) * s), col, 12)
			rr(Rect2(p + Vector2(-15, -42) * s, Vector2(30, 14) * s),
				Color(0.42, 0.28, 0.16), 5)
			rr(Rect2(p + Vector2(-13, -18) * s, Vector2(10, 36) * s),
				Color(1, 1, 1, 0.35), 5)
		"basket":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-36, -8) * s,
				p + Vector2(36, -8) * s, p + Vector2(26, 34) * s,
				p + Vector2(-26, 34) * s]), Color(0.72, 0.52, 0.30))
			for i in range(4):
				circ(p + Vector2(-24.0 + float(i) * 16.0, -14) * s, 10 * s, col)
			draw_arc(p + Vector2(0, -8) * s, 30 * s, PI, TAU, 20,
				Color(0.55, 0.38, 0.20), 5.0, true)
		"umbrella":
			var pts: PackedVector2Array = PackedVector2Array()
			for i in range(13):
				var a: float = PI + float(i) / 12.0 * PI
				pts.append(p + Vector2(cos(a) * 52.0, sin(a) * 40.0 - 6.0) * s)
			draw_colored_polygon(pts, col)
			draw_line(p + Vector2(0, -8) * s, p + Vector2(0, 54) * s,
				Color(0.42, 0.28, 0.16), 5.0)
			draw_arc(p + Vector2(8, 54) * s, 8 * s, 0, PI, 12,
				Color(0.42, 0.28, 0.16), 4.0, true)
		"sign":
			draw_line(p + Vector2(0, 52) * s, p + Vector2(0, -18) * s,
				Color(0.45, 0.32, 0.18), 7.0)
			rr(Rect2(p + Vector2(-38, -52) * s, Vector2(76, 38) * s), col, 7)
			star(p + Vector2(0, -33) * s, 13 * s, Color.WHITE)
		"bird":
			circ(p, u * 0.55, col)
			circ(p + Vector2(20, -14) * s, u * 0.38, col)
			draw_colored_polygon(PackedVector2Array([p + Vector2(32, -16) * s,
				p + Vector2(50, -10) * s, p + Vector2(32, -5) * s]),
				Color(0.98, 0.72, 0.22))
			draw_arc(p + Vector2(-4, -2) * s, 15 * s, PI * 0.9, PI * 1.9, 14,
				Color(0, 0, 0, 0.35), 5.0, true)
			circ(p + Vector2(24, -17) * s, 3.5 * s, Color(0.1, 0.1, 0.12))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-16, 2) * s,
				p + Vector2(-40, -12) * s, p + Vector2(-34, 12) * s]), col)
		"flower":
			draw_line(p + Vector2(0, 34) * s, p + Vector2(0, -6) * s,
				Color(0.30, 0.65, 0.32), 5.0)
			for i in range(6):
				var a2: float = float(i) * PI / 3.0
				circ(p + Vector2(cos(a2), sin(a2)) * 15.0 * s + Vector2(0, -16) * s,
					11 * s, col)
			circ(p + Vector2(0, -16) * s, 9 * s, Color(1.0, 0.88, 0.40))
		"buoy":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-14, -34) * s,
				p + Vector2(14, -34) * s, p + Vector2(26, 30) * s,
				p + Vector2(-26, 30) * s]), col)
			rr(Rect2(p + Vector2(-20, -8) * s, Vector2(40, 15) * s),
				Color(0.97, 0.95, 0.90), 3)
			circ(p + Vector2(0, -42) * s, 8 * s, Color(1.0, 0.88, 0.40))
		"bench":
			for i in range(3):
				rr(Rect2(p + Vector2(-52, -34 + float(i) * 15) * s,
					Vector2(104, 10) * s), col, 4)
			rr(Rect2(p + Vector2(-56, 8) * s, Vector2(112, 12) * s), col, 4)
			draw_line(p + Vector2(-44, 20) * s, p + Vector2(-44, 48) * s,
				Color(0.30, 0.30, 0.34), 7.0)
			draw_line(p + Vector2(44, 20) * s, p + Vector2(44, 48) * s,
				Color(0.30, 0.30, 0.34), 7.0)
		"bush":
			circ(p + Vector2(-26, 8) * s, u * 0.62, col)
			circ(p + Vector2(26, 8) * s, u * 0.62, col)
			circ(p + Vector2(0, -14) * s, u * 0.72, col)
			circ(p + Vector2(-16, -8) * s, 6 * s, Color(0.95, 0.52, 0.72))
			circ(p + Vector2(18, 2) * s, 6 * s, Color(0.98, 0.85, 0.35))

func _diff_for(idx: int) -> Dictionary:
	for d in diffs:
		var dd: Dictionary = d
		if int(dd["idx"]) == idx:
			return dd
	return {}

func _draw_scene(panel: Rect2, modified: bool) -> void:
	# sky + ground/sea per round
	var sky_top: Color = Color(0.55, 0.80, 0.98)
	var sky_bot: Color = Color(0.85, 0.93, 1.0)
	var ground: Color = Color(0.85, 0.72, 0.52)
	if round_i == 2:
		ground = Color(0.20, 0.55, 0.78)
	elif round_i == 3:
		ground = Color(0.45, 0.78, 0.42)
	for i in range(12):
		var t: float = float(i) / 12.0
		draw_rect(Rect2(panel.position.x, panel.position.y + panel.size.y * t * 0.72,
			panel.size.x, panel.size.y * 0.72 / 12.0 + 2.0),
			sky_top.lerp(sky_bot, t))
	draw_rect(Rect2(panel.position.x, panel.position.y + panel.size.y * 0.72,
		panel.size.x, panel.size.y * 0.28), ground)
	if round_i == 2:
		for i in range(14):
			var wx: float = panel.position.x + 24.0 + float(i) * 42.0 \
				+ sin(time * 2.0 + float(i) * 1.7) * 6.0
			draw_line(Vector2(wx, panel.position.y + panel.size.y * 0.80),
				Vector2(wx + 24, panel.position.y + panel.size.y * 0.80),
				Color(1, 1, 1, 0.5), 3.5)
		draw_rect(Rect2(panel.position.x, panel.position.y + panel.size.y * 0.70,
			panel.size.x, 12), Color(0.62, 0.46, 0.30))
	elif round_i == 3:
		draw_colored_polygon(PackedVector2Array([
			panel.position + Vector2(panel.size.x * 0.42, panel.size.y),
			panel.position + Vector2(panel.size.x * 0.48, panel.size.y * 0.72),
			panel.position + Vector2(panel.size.x * 0.56, panel.size.y * 0.72),
			panel.position + Vector2(panel.size.x * 0.64, panel.size.y)]),
			Color(0.90, 0.82, 0.64))
	else:
		for i in range(10):
			draw_line(Vector2(panel.position.x + float(i) * 62.0,
				panel.position.y + panel.size.y * 0.72),
				Vector2(panel.position.x + float(i) * 62.0 - 26.0,
				panel.end.y), Color(0, 0, 0, 0.10), 3.0)
	# elements
	for idx in range(elements.size()):
		var el: Dictionary = elements[idx]
		var ci: int = int(el["ci"])
		var sc: float = float(el["s"])
		if modified:
			var d: Dictionary = _diff_for(idx)
			if not d.is_empty():
				var change: String = str(d["change"])
				if change == "missing":
					continue
				elif change == "color":
					ci = int(d["param"])
				elif change == "size":
					sc = sc * float(d["param"]) / 100.0
		var pos: Vector2 = panel.position + Vector2(float(el["x"]) * panel.size.x,
			float(el["y"]) * panel.size.y)
		var col: Color = PALETTE[ci]
		_draw_el(str(el["kind"]), pos, sc, col)
	if modified:
		for ex in extras:
			var exd: Dictionary = ex
			var pos2: Vector2 = panel.position + Vector2(float(exd["x"]) * panel.size.x,
				float(exd["y"]) * panel.size.y)
			var col2: Color = PALETTE[int(exd["ci"])]
			_draw_el(str(exd["kind"]), pos2, float(exd["s"]), col2)
	rr_outline(panel, Color(1, 1, 1, 0.85), 14, 4)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.12, 0.20, 0.34), Color(0.20, 0.32, 0.48))
	txt("ORIGINAL", LEFT.get_center().x, 140, 28, Color(1, 1, 1, 0.9), 300)
	txt("SPOT THE CHANGES", RIGHT.get_center().x, 140, 28,
		Color(1.0, 0.85, 0.45), 400)
	_draw_scene(LEFT, false)
	_draw_scene(RIGHT, true)
	# found rings on both scenes
	for d in diffs:
		var dd: Dictionary = d
		if not bool(dd["found"]):
			continue
		for panel in [LEFT, RIGHT]:
			var pr: Rect2 = panel
			var c: Vector2 = pr.position + Vector2(float(dd["x"]) * pr.size.x,
				float(dd["y"]) * pr.size.y)
			ring(c, 46.0 + sin(time * 5.0) * 3.0, Color(0.35, 0.95, 0.45), 6.0)
			star(c + Vector2(34, -34), 13, Color(0.45, 1.0, 0.55), time * 2.0)
	for m in wrong_marks:
		var md: Dictionary = m
		var pos: Vector2 = md["pos"]
		var a: float = 1.0 - float(md["t"]) / 0.8
		var xc: Color = Color(0.95, 0.30, 0.28, a)
		draw_line(pos + Vector2(-18, -18), pos + Vector2(18, 18), xc, 7.0, true)
		draw_line(pos + Vector2(18, -18), pos + Vector2(-18, 18), xc, 7.0, true)
	# timer bar + found pips
	var frac: float = clampf(time_left / 90.0, 0.0, 1.0)
	rr(Rect2(36, 596, 760, 26), Color(0, 0, 0, 0.45), 13)
	var bar_col: Color = Color(0.40, 0.90, 0.50) if frac > 0.3 else Color(0.95, 0.35, 0.30)
	rr(Rect2(36, 596, 760.0 * frac, 26), bar_col, 13)
	txt("%ds" % maxi(int(ceil(time_left)), 0), 416, 617, 24, Color.WHITE, 200)
	for i in range(7):
		var px: float = 850.0 + float(i) * 54.0
		var pc: Color = Color(0.40, 0.95, 0.50) if i < _found_count() \
			else Color(1, 1, 1, 0.25)
		circ(Vector2(px, 609), 19, pc)
		txt(str(i + 1), px, 618, 24,
			Color(0.08, 0.20, 0.10) if i < _found_count() else Color(1, 1, 1, 0.8), 40)
	for p in particles:
		var pd: Dictionary = p
		var pos2: Vector2 = pd["pos"]
		var col: Color = pd["col"]
		var a2: float = 1.0 - float(pd["t"]) / 0.85
		star(pos2, 10.0 * a2 + 3.0, Color(col.r, col.g, col.b, a2), time * 3.0)
	if state == "banner":
		txt("ALL 7 FOUND!", W * 0.5, 400, 64, Color(0.50, 1.0, 0.58), 800)
	var pill: Rect2 = Rect2(240, H - 66, W - 480, 52)
	rr(pill, Color(0.08, 0.14, 0.26, 0.95), 16)
	if msg_t > 0.0 and msg != "":
		txt(msg, W * 0.5, H - 32, 26, Color.WHITE, W - 510)
	else:
		txt("%s: %d of 7 found. Tap either scene!" % [
			str(ROUND_NAMES[round_i - 1]), _found_count()],
			W * 0.5, H - 32, 26, Color(1, 1, 1, 0.95), W - 510)

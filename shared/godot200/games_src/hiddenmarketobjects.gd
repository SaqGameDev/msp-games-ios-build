extends "res://scripts/game_base.gd"
## Hidden Market Objects — landscape 1280x720. A busy market of ~60 drawn
## objects on shelves; the bottom list names 8 targets by color + kind
## (e.g. RED APPLE). Tap the matching object to collect it. Wrong tap
## costs 4 seconds, HINT (3 per scene) pulses a target. 3 scenes.

var scene_i: int = 1
var objects: Array = []  # {kind,ci,pos,s,collected,is_target}
var targets: Array = []  # {kind,ci,name,found,obj_idx}
var hints_left: int = 3
var hint_idx: int = -1
var hint_t: float = 0.0
var time_left: float = 75.0
var state: String = "play"  # play | banner | done
var state_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var wrong_marks: Array = []
var particles: Array = []

const SCENE_NAMES: Array = ["FRUIT MARKET", "SPICE BAZAAR", "HARBOR MARKET"]
const KINDS: Array = ["apple", "banana", "fish", "jar", "hat", "star", "key",
	"bell", "gem", "cup", "book", "clock", "umbrella", "flower", "cheese",
	"egg", "lantern", "mushroom", "pumpkin", "kite"]
const COLOR_NAMES: Array = ["RED", "BLUE", "GREEN", "GOLD", "PURPLE", "PINK"]
const PALETTE: Array = [Color(0.92, 0.30, 0.28), Color(0.28, 0.52, 0.95),
	Color(0.32, 0.80, 0.42), Color(0.98, 0.78, 0.22), Color(0.64, 0.42, 0.94),
	Color(0.96, 0.54, 0.74)]
const HINT_RECT := Rect2(1076, 104, 168, 54)

func meta() -> Dictionary:
	return {"title": "Hidden Market Objects", "tagline": "Eight treasures hide in the bustle.",
		"howto": ["The bottom list shows 8 objects to find.",
			"Tap the matching color + object in the market.",
			"Wrong tap: -4 seconds. HINT pulses a target (3x).",
			"Clear 3 market scenes before time runs out!"],
		"bg": Color(0.24, 0.16, 0.30), "accent": Color(0.98, 0.72, 0.25),
		"accent2": Color(0.40, 0.85, 0.60)}

func start_game() -> void:
	scene_i = 1
	particles = []
	_setup_scene()
	msg = "Scene 1: FRUIT MARKET. Find the 8 listed objects!"
	msg_t = 3.0

func _setup_scene() -> void:
	time_left = 75.0
	hints_left = 3
	hint_idx = -1
	hint_t = 0.0
	state = "play"
	wrong_marks = []
	# every identity (kind+color) unique in the scene: 8 targets + 52 decoys
	var identities: Array = []
	for k in range(KINDS.size()):
		for c in range(PALETTE.size()):
			identities.append([k, c])
	identities.shuffle()
	var chosen: Array = identities.slice(0, 60)
	objects = []
	for i in range(60):
		var id: Array = chosen[i]
		var col_i: int = i % 15
		var row_i: int = i / 15
		var pos: Vector2 = Vector2(78.0 + float(col_i) * 80.0
			+ rng.randf_range(-9.0, 9.0),
			232.0 + float(row_i) * 104.0 + rng.randf_range(-8.0, 8.0))
		objects.append({"kind": int(id[0]), "ci": int(id[1]), "pos": pos,
			"s": rng.randf_range(0.88, 1.08), "collected": false,
			"is_target": i < 8})
	objects.shuffle()
	targets = []
	for i in range(objects.size()):
		var o: Dictionary = objects[i]
		if not bool(o["is_target"]):
			continue
		var kind_name: String = str(KINDS[int(o["kind"])]).to_upper()
		targets.append({"kind": int(o["kind"]), "ci": int(o["ci"]),
			"name": "%s %s" % [str(COLOR_NAMES[int(o["ci"])]), kind_name],
			"found": false, "obj_idx": i})
	targets.shuffle()
	_update_hud()

func _found_count() -> int:
	var n: int = 0
	for t in targets:
		var td: Dictionary = t
		if bool(td["found"]):
			n += 1
	return n

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("%s   FOUND %d/8   TIME %ds   HINTS %d" % [
		str(SCENE_NAMES[scene_i - 1]), _found_count(),
		maxi(int(ceil(time_left)), 0), hints_left])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _say(s: String, t: float = 2.2) -> void:
	msg = s
	msg_t = t

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-180, 180),
			rng.randf_range(-280, -40)), "t": 0.0, "col": col})

func _tap_at(pos: Vector2) -> bool:
	if state != "play":
		return false
	# nearest object within reach
	var best: int = -1
	var best_d: float = 46.0
	for i in range(objects.size()):
		var o: Dictionary = objects[i]
		var opos: Vector2 = o["pos"]
		var d: float = pos.distance_to(opos)
		if d < best_d:
			best_d = d
			best = i
	if best >= 0:
		var o2: Dictionary = objects[best]
		if bool(o2["collected"]):
			return false
		if bool(o2["is_target"]):
			o2["collected"] = true
			objects[best] = o2
			for ti in range(targets.size()):
				var td: Dictionary = targets[ti]
				if int(td["obj_idx"]) == best:
					td["found"] = true
					targets[ti] = td
					_say("Found the %s! %d of 8." % [str(td["name"]),
						_found_count()], 1.6)
					break
			if ctx != null:
				ctx.add_score(120)
			_sfx("coin", 1.0 + float(_found_count()) * 0.05)
			var opos2: Vector2 = o2["pos"]
			_burst(opos2, Color(1.0, 0.88, 0.40), 14)
			if hint_idx == best:
				hint_idx = -1
				hint_t = 0.0
			_update_hud()
			if _found_count() >= 8:
				var bonus: int = int(time_left) * 6 + 250
				if ctx != null:
					ctx.add_score(bonus)
				_sfx("win", 1.1)
				state = "banner"
				state_t = 2.0
				_say("ALL 8 FOUND! Time bonus +%d" % bonus, 2.0)
			return true
	# wrong tap in the market area
	if pos.y > 150.0 and pos.y < 612.0:
		time_left -= 4.0
		wrong_marks.append({"pos": pos, "t": 0.0})
		_sfx("bad")
		_say("Not on the list! -4 seconds.", 1.5)
		_update_hud()
		if time_left <= 0.0:
			_time_out()
	return false

func _use_hint() -> void:
	if state != "play":
		return
	if hints_left <= 0:
		_say("No hints left in this scene!")
		_sfx("bad", 0.8)
		return
	var open: Array = []
	for t in targets:
		var td: Dictionary = t
		if not bool(td["found"]):
			open.append(int(td["obj_idx"]))
	if open.is_empty():
		return
	hints_left -= 1
	hint_idx = int(open[rng.randi_range(0, open.size() - 1)])
	hint_t = 2.6
	_sfx("power", 1.1)
	_say("Hint: watch the pulsing ring! (%d left)" % hints_left, 2.0)
	_update_hud()

func _time_out() -> void:
	if state == "done":
		return
	state = "done"
	_sfx("lose")
	if ctx != null:
		ctx.end_game(false, "MARKET CLOSED - %d OF 8 FOUND" % _found_count())

func process_game(delta: float) -> void:
	time += delta
	if msg_t > 0.0:
		msg_t -= delta
	if hint_t > 0.0:
		hint_t -= delta
		if hint_t <= 0.0:
			hint_idx = -1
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
			if scene_i >= 3:
				state = "done"
				if ctx != null:
					ctx.end_game(true, "MASTER MARKET SCOUT!")
			else:
				scene_i += 1
				_setup_scene()
				_say("Scene %d: %s. 8 new objects!" % [scene_i,
					str(SCENE_NAMES[scene_i - 1])], 2.6)

func handle_input(event: InputEvent) -> void:
	if state != "play" or not is_press(event):
		return
	var pos: Vector2 = press_pos(event)
	if HINT_RECT.has_point(pos):
		_use_hint()
		return
	_tap_at(pos)

func smoke_exercise() -> Dictionary:
	# Tap every target object at its stored position.
	var hit: int = 0
	var spots: Array = []
	for t in targets:
		var td: Dictionary = t
		var o: Dictionary = objects[int(td["obj_idx"])]
		var opos: Vector2 = o["pos"]
		spots.append(opos)
	for s in spots:
		var pos: Vector2 = s
		if _tap_at(pos):
			hit += 1
	var ok: bool = hit == 8 and _found_count() == 8
	return {"ok": ok, "hit": hit, "found": _found_count(),
		"objects": objects.size(), "scene": scene_i}

# --- drawing ---
func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(28):
		var a: float = float(i) / 28.0 * TAU
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)

func _draw_obj(kind: int, p: Vector2, s: float, col: Color) -> void:
	var dark: Color = Color(col.r * 0.55, col.g * 0.55, col.b * 0.55)
	match str(KINDS[kind]):
		"apple":
			circ(p + Vector2(0, 4) * s, 21 * s, col)
			draw_line(p + Vector2(0, -14) * s, p + Vector2(3, -26) * s,
				Color(0.42, 0.28, 0.16), 4.5)
			_ellipse(p + Vector2(12, -22) * s, 11 * s, 6 * s,
				Color(0.32, 0.80, 0.42))
			circ(p + Vector2(-7, -3) * s, 6 * s, Color(1, 1, 1, 0.45))
		"banana":
			draw_arc(p + Vector2(0, -12) * s, 24 * s, PI * 0.12, PI * 0.95,
				24, col, 13.0 * s, true)
			draw_arc(p + Vector2(0, -12) * s, 24 * s, PI * 0.12, PI * 0.95,
				24, dark, 3.5, true)
		"fish":
			_ellipse(p, 26 * s, 15 * s, col)
			draw_colored_polygon(PackedVector2Array([p + Vector2(20, 0) * s,
				p + Vector2(38, -15) * s, p + Vector2(38, 15) * s]), dark)
			circ(p + Vector2(-14, -4) * s, 4 * s, Color(0.1, 0.1, 0.14))
			draw_arc(p + Vector2(-4, 0) * s, 11 * s, -1.1, 1.1, 14, dark, 3.5, true)
		"jar":
			rr(Rect2(p + Vector2(-16, -18) * s, Vector2(32, 42) * s), col, 9)
			rr(Rect2(p + Vector2(-12, -28) * s, Vector2(24, 11) * s),
				Color(0.42, 0.28, 0.16), 4)
			rr(Rect2(p + Vector2(-10, -10) * s, Vector2(8, 26) * s),
				Color(1, 1, 1, 0.4), 4)
		"hat":
			var pts: PackedVector2Array = PackedVector2Array()
			for i in range(13):
				var a: float = PI + float(i) / 12.0 * PI
				pts.append(p + Vector2(cos(a) * 21.0, sin(a) * 24.0 + 4.0) * s)
			draw_colored_polygon(pts, col)
			rr(Rect2(p + Vector2(-32, 2) * s, Vector2(64, 10) * s), dark, 5)
			rr(Rect2(p + Vector2(-21, -6) * s, Vector2(42, 8) * s),
				Color(0.98, 0.88, 0.40), 3)
		"star":
			star(p, 26 * s, col, 0.3)
			star(p, 12 * s, Color(1, 1, 1, 0.5), 0.3)
		"key":
			ring(p + Vector2(-14, -10) * s, 13 * s, col, 7.0 * s)
			draw_line(p + Vector2(-5, -1) * s, p + Vector2(24, 24) * s, col, 8.0 * s)
			draw_line(p + Vector2(14, 14) * s, p + Vector2(24, 8) * s, col, 6.0 * s)
			draw_line(p + Vector2(22, 22) * s, p + Vector2(32, 16) * s, col, 6.0 * s)
		"bell":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-9, -24) * s,
				p + Vector2(9, -24) * s, p + Vector2(22, 14) * s,
				p + Vector2(-22, 14) * s]), col)
			rr(Rect2(p + Vector2(-24, 12) * s, Vector2(48, 8) * s), dark, 4)
			circ(p + Vector2(0, 26) * s, 7 * s, dark)
			circ(p + Vector2(0, -29) * s, 6 * s, dark)
		"gem":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-22, -12) * s,
				p + Vector2(22, -12) * s, p + Vector2(0, 26) * s]), col)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-22, -12) * s,
				p + Vector2(-10, -24) * s, p + Vector2(10, -24) * s,
				p + Vector2(22, -12) * s]), Color(1, 1, 1, 0.45))
			draw_line(p + Vector2(-22, -12) * s, p + Vector2(22, -12) * s,
				Color(1, 1, 1, 0.7), 3.0)
		"cup":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-19, -18) * s,
				p + Vector2(19, -18) * s, p + Vector2(14, 22) * s,
				p + Vector2(-14, 22) * s]), col)
			draw_arc(p + Vector2(21, 0) * s, 11 * s, -1.3, 1.3, 16, dark, 5.0, true)
			rr(Rect2(p + Vector2(-19, -24) * s, Vector2(38, 8) * s),
				Color(0.45, 0.30, 0.18), 4)
		"book":
			rr(Rect2(p + Vector2(-18, -25) * s, Vector2(36, 50) * s), col, 4)
			rr(Rect2(p + Vector2(-11, -19) * s, Vector2(25, 38) * s),
				Color(0.98, 0.96, 0.90), 3)
			star(p + Vector2(1, 0) * s, 10 * s, col)
			draw_line(p + Vector2(-18, -25) * s, p + Vector2(-18, 25) * s,
				dark, 5.0)
		"clock":
			circ(p, 24 * s, Color(0.98, 0.97, 0.94))
			ring(p, 24 * s, col, 6.0 * s)
			draw_line(p, p + Vector2(0, -15) * s, Color(0.15, 0.15, 0.2), 4.0)
			draw_line(p, p + Vector2(11, 6) * s, Color(0.15, 0.15, 0.2), 4.0)
			circ(p, 4 * s, dark)
		"umbrella":
			var pts2: PackedVector2Array = PackedVector2Array()
			for i in range(13):
				var a2: float = PI + float(i) / 12.0 * PI
				pts2.append(p + Vector2(cos(a2) * 30.0, sin(a2) * 24.0 - 2.0) * s)
			draw_colored_polygon(pts2, col)
			draw_line(p + Vector2(0, -4) * s, p + Vector2(0, 26) * s,
				Color(0.42, 0.28, 0.16), 4.5)
			draw_arc(p + Vector2(6, 26) * s, 6 * s, 0, PI, 10,
				Color(0.42, 0.28, 0.16), 4.0, true)
		"flower":
			draw_line(p + Vector2(0, 26) * s, p + Vector2(0, -2) * s,
				Color(0.30, 0.65, 0.32), 4.5)
			for i in range(6):
				var a3: float = float(i) * PI / 3.0
				circ(p + Vector2(cos(a3), sin(a3)) * 12.0 * s + Vector2(0, -12) * s,
					9 * s, col)
			circ(p + Vector2(0, -12) * s, 7 * s, Color(1.0, 0.88, 0.40))
		"cheese":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-28, 18) * s,
				p + Vector2(28, 18) * s, p + Vector2(28, -20) * s]), col)
			circ(p + Vector2(14, 6) * s, 7 * s, dark)
			circ(p + Vector2(-6, 12) * s, 5 * s, dark)
			circ(p + Vector2(20, -8) * s, 4.5 * s, dark)
		"egg":
			_ellipse(p, 17 * s, 23 * s, col)
			circ(p + Vector2(-6, -8) * s, 4 * s, Color(1, 1, 1, 0.55))
			circ(p + Vector2(7, 8) * s, 3.5 * s, dark)
			circ(p + Vector2(-8, 12) * s, 3 * s, dark)
		"lantern":
			circ(p, 25 * s, Color(col.r, col.g, col.b, 0.30))
			rr(Rect2(p + Vector2(-15, -20) * s, Vector2(30, 40) * s), col, 10)
			rr(Rect2(p + Vector2(-11, -28) * s, Vector2(22, 9) * s), dark, 4)
			rr(Rect2(p + Vector2(-11, 19) * s, Vector2(22, 8) * s), dark, 4)
			circ(p, 8 * s, Color(1.0, 0.92, 0.60))
		"mushroom":
			var pts3: PackedVector2Array = PackedVector2Array()
			for i in range(13):
				var a4: float = PI + float(i) / 12.0 * PI
				pts3.append(p + Vector2(cos(a4) * 28.0, sin(a4) * 22.0) * s)
			draw_colored_polygon(pts3, col)
			rr(Rect2(p + Vector2(-9, -2) * s, Vector2(18, 26) * s),
				Color(0.96, 0.90, 0.78), 6)
			circ(p + Vector2(-13, -12) * s, 5 * s, Color(1, 1, 1, 0.85))
			circ(p + Vector2(10, -16) * s, 4 * s, Color(1, 1, 1, 0.85))
		"pumpkin":
			circ(p + Vector2(0, 4) * s, 22 * s, col)
			draw_arc(p + Vector2(0, 4) * s, 13 * s, 0, TAU, 24, dark, 3.0, true)
			rr(Rect2(p + Vector2(-4, -28) * s, Vector2(8, 12) * s),
				Color(0.32, 0.62, 0.30), 3)
		"kite":
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -28) * s,
				p + Vector2(20, -4) * s, p + Vector2(0, 24) * s,
				p + Vector2(-20, -4) * s]), col)
			draw_line(p + Vector2(0, -28) * s, p + Vector2(0, 24) * s,
				Color(1, 1, 1, 0.6), 3.0)
			draw_line(p + Vector2(-20, -4) * s, p + Vector2(20, -4) * s,
				Color(1, 1, 1, 0.6), 3.0)
			draw_line(p + Vector2(0, 24) * s, p + Vector2(10, 40) * s,
				dark, 3.0)

func _draw() -> void:
	if ctx == null:
		return
	var themes: Array = [[Color(0.30, 0.20, 0.34), Color(0.48, 0.30, 0.36)],
		[Color(0.36, 0.22, 0.14), Color(0.55, 0.34, 0.20)],
		[Color(0.14, 0.28, 0.42), Color(0.20, 0.42, 0.52)]]
	var theme: Array = themes[scene_i - 1]
	var bg_top: Color = theme[0]
	var bg_bot: Color = theme[1]
	grad_bg(bg_top, bg_bot)
	# striped awning + bunting
	for i in range(16):
		var awn_col: Color = Color(0.92, 0.32, 0.30) if i % 2 == 0 \
			else Color(0.97, 0.94, 0.86)
		var ax: float = float(i) * 80.0
		draw_colored_polygon(PackedVector2Array([Vector2(ax, 158),
			Vector2(ax + 80, 158), Vector2(ax + 68, 196), Vector2(ax + 12, 196)]),
			awn_col)
	for i in range(20):
		var bx: float = 34.0 + float(i) * 64.0
		var by: float = 176.0 + sin(float(i) * 0.9) * 7.0
		var flag_col: Color = PALETTE[i % PALETTE.size()]
		draw_colored_polygon(PackedVector2Array([Vector2(bx, by),
			Vector2(bx + 26, by), Vector2(bx + 13, by + 24)]), flag_col)
	# shelves
	for row_i in range(4):
		var sy: float = 232.0 + float(row_i) * 104.0 + 40.0
		rr(Rect2(30, sy, W - 60, 14), Color(0.52, 0.36, 0.20), 6)
		rr(Rect2(30, sy, W - 60, 5), Color(0.72, 0.52, 0.32), 3)
		for post in range(5):
			var px: float = 60.0 + float(post) * 290.0
			draw_line(Vector2(px, sy + 14), Vector2(px, sy + 34),
				Color(0.42, 0.28, 0.16), 8.0)
	# objects
	for i in range(objects.size()):
		var o: Dictionary = objects[i]
		var pos: Vector2 = o["pos"]
		var col: Color = PALETTE[int(o["ci"])]
		if bool(o["collected"]):
			ring(pos, 36, Color(0.40, 0.95, 0.50), 5.0)
			star(pos + Vector2(26, -26), 13, Color(0.45, 1.0, 0.55), time * 2.0)
		_draw_obj(int(o["kind"]), pos, float(o["s"]), col)
		var initial: String = str(KINDS[int(o["kind"])]).substr(0, 1).to_upper()
		txt(initial, pos.x, pos.y + 46, 17, Color(1, 1, 1, 0.75), 30)
	if hint_idx >= 0 and hint_t > 0.0:
		var ho: Dictionary = objects[hint_idx]
		var hpos: Vector2 = ho["pos"]
		var hr: float = 40.0 + sin(time * 7.0) * 9.0
		ring(hpos, hr, Color(1.0, 0.90, 0.35), 6.0)
		ring(hpos, hr + 14.0, Color(1.0, 0.90, 0.35, 0.45), 4.0)
	for m in wrong_marks:
		var md: Dictionary = m
		var mpos: Vector2 = md["pos"]
		var a: float = 1.0 - float(md["t"]) / 0.8
		var xc: Color = Color(0.95, 0.30, 0.28, a)
		draw_line(mpos + Vector2(-16, -16), mpos + Vector2(16, 16), xc, 7.0, true)
		draw_line(mpos + Vector2(16, -16), mpos + Vector2(-16, 16), xc, 7.0, true)
	# message + hint button
	var pill: Rect2 = Rect2(36, 104, 1000, 54)
	rr(pill, Color(0, 0, 0, 0.45), 16)
	if msg_t > 0.0 and msg != "":
		txt(msg, pill.get_center().x, pill.get_center().y + 10, 27,
			Color.WHITE, 970)
	else:
		txt("%s: find %d more objects!" % [str(SCENE_NAMES[scene_i - 1]),
			8 - _found_count()], pill.get_center().x,
			pill.get_center().y + 10, 27, Color(1, 1, 1, 0.95), 970)
	rr(HINT_RECT, Color(0.98, 0.72, 0.25) if hints_left > 0 else Color(1, 1, 1, 0.25), 16)
	txt("HINT x%d" % hints_left, HINT_RECT.get_center().x,
		HINT_RECT.get_center().y + 11, 30,
		Color(0.22, 0.14, 0.03) if hints_left > 0 else Color(1, 1, 1, 0.7), 162)
	# timer bar
	var frac: float = clampf(time_left / 75.0, 0.0, 1.0)
	rr(Rect2(36, 600, W - 72, 12), Color(0, 0, 0, 0.45), 6)
	var bar_col: Color = Color(0.40, 0.90, 0.50) if frac > 0.3 else Color(0.95, 0.35, 0.30)
	rr(Rect2(36, 600, (W - 72.0) * frac, 12), bar_col, 6)
	# target list
	rr(Rect2(24, 620, W - 48, 88), Color(0.10, 0.08, 0.18, 0.92), 16)
	for i in range(targets.size()):
		var td: Dictionary = targets[i]
		var cell_r: Rect2 = Rect2(36.0 + float(i) * 152.0, 628, 144, 72)
		var found: bool = bool(td["found"])
		rr(cell_r, Color(0.25, 0.62, 0.32, 0.85) if found else Color(1, 1, 1, 0.10), 12)
		var col2: Color = PALETTE[int(td["ci"])]
		_draw_obj(int(td["kind"]), cell_r.get_center() + Vector2(0, -12), 0.72, col2)
		txt(str(td["name"]), cell_r.get_center().x, cell_r.end.y - 8, 19,
			Color(1, 1, 1, 0.65) if found else Color.WHITE, 142)
		if found:
			star(cell_r.position + Vector2(126, 16), 13,
				Color(0.55, 1.0, 0.62), 0.4)
	for p in particles:
		var pd: Dictionary = p
		var pos2: Vector2 = pd["pos"]
		var col3: Color = pd["col"]
		var a2: float = 1.0 - float(pd["t"]) / 0.85
		star(pos2, 10.0 * a2 + 3.0, Color(col3.r, col3.g, col3.b, a2), time * 3.0)
	if state == "banner":
		txt("ALL 8 FOUND!", W * 0.5, 410, 64, Color(1.0, 0.92, 0.50), 800)

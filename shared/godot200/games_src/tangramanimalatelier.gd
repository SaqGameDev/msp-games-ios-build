extends "res://scripts/game_base.gd"
## Tangram Animal Atelier — landscape 1280x720. Seven tangram pieces
## (triangles, square, parallelogram) are dragged onto outlined slots over
## a faint animal silhouette. Tap the selected piece or ROTATE to turn it
## 45 degrees; near its slot with the right rotation it snaps and locks.
## Identical triangles may swap slots. Cat, fish, bird, rabbit, turtle.

var level: int = 1
var pieces: Array = []  # {pos,rot,locked,type,col,slot_taken_by}
var slots: Array = []  # {pos,rot,type,filled}
var selected: int = -1
var dragging: int = -1
var drag_off: Vector2 = Vector2.ZERO
var press_at: Vector2 = Vector2.ZERO
var press_time: float = 0.0
var was_selected: bool = false
var state: String = "play"  # play | banner | done
var state_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

const NAMES: Array = ["CAT", "FISH", "BIRD", "RABBIT", "TURTLE"]
# slot [x, y, rot_steps_of_45] per piece 0..6 for each animal
const SLOT_DATA: Array = [
	[[375, 395, 1], [505, 395, 3], [595, 465, 5], [388, 168, 0],
		[492, 168, 2], [440, 238, 1], [440, 505, 0]],  # cat
	[[375, 355, 1], [500, 355, 3], [645, 355, 2], [440, 238, 0],
		[440, 475, 4], [298, 355, 1], [565, 478, 1]],  # fish
	[[415, 405, 1], [505, 325, 5], [295, 465, 6], [668, 242, 2],
		[462, 518, 4], [592, 242, 1], [440, 540, 0]],  # bird
	[[378, 448, 1], [508, 448, 3], [582, 508, 0], [468, 178, 0],
		[302, 432, 6], [440, 292, 1], [398, 182, 6]],  # rabbit
	[[378, 382, 1], [508, 382, 3], [445, 262, 0], [348, 502, 4],
		[542, 502, 4], [652, 382, 1], [445, 518, 0]],  # turtle
]
const TYPES: Array = [0, 0, 1, 2, 2, 3, 4]  # big,big,med,small,small,square,para
const SHAPES: Array = [
	[[-45, -45], [90, -45], [-45, 90]],  # big triangle
	[[-45, -45], [90, -45], [-45, 90]],
	[[-32, -32], [64, -32], [-32, 64]],  # medium triangle
	[[-22, -22], [44, -22], [-22, 44]],  # small triangle
	[[-25, -25], [25, -25], [25, 25], [-25, 25]],  # square (scaled below)
	[[-56, -27], [19, -27], [56, 27], [-19, 27]],  # parallelogram
]
const PIECE_COLS: Array = [Color(0.95, 0.45, 0.35), Color(0.98, 0.68, 0.25),
	Color(0.98, 0.85, 0.30), Color(0.40, 0.85, 0.45), Color(0.30, 0.75, 0.90),
	Color(0.62, 0.48, 0.95), Color(0.95, 0.50, 0.75)]
const ROTATE_RECT := Rect2(900, 112, 170, 62)
const RESET_RECT := Rect2(1086, 112, 170, 62)
const CANVAS := Rect2(150, 118, 700, 424)

func meta() -> Dictionary:
	return {"title": "Tangram Animal Atelier", "tagline": "Seven pieces. One animal.",
		"howto": ["Drag each tangram piece onto its outline.",
			"Tap the picked piece, or ROTATE, to turn it 45 degrees.",
			"Right place + right angle = it snaps and locks.",
			"Finish all 5 animals in the atelier!"],
		"bg": Color(0.96, 0.90, 0.80), "accent": Color(0.95, 0.45, 0.35),
		"accent2": Color(0.30, 0.75, 0.90)}

func start_game() -> void:
	level = 1
	particles = []
	_setup_level()
	msg = "Atelier open! Build the CAT from 7 pieces."
	msg_t = 3.0

func _shape_points(i: int) -> Array:
	# piece 5 is the square; SHAPES index by type-ish mapping
	var idx: int = i
	if i == 4:
		idx = 3
	elif i == 5:
		idx = 4
	elif i == 6:
		idx = 5
	var raw: Array = SHAPES[idx]
	var out: Array = []
	for c in raw:
		var pair: Array = c
		var v: Vector2 = Vector2(float(pair[0]), float(pair[1]))
		if i == 5:
			v = v * 1.6
		out.append(v)
	return out

func _poly(i: int, pos: Vector2, rot: int) -> PackedVector2Array:
	var ang: float = float(rot) * PI / 4.0
	var pts: PackedVector2Array = PackedVector2Array()
	for c in _shape_points(i):
		var v: Vector2 = c
		pts.append(pos + v.rotated(ang))
	return pts

func _setup_level() -> void:
	selected = -1
	dragging = -1
	state = "play"
	slots = []
	var data: Array = SLOT_DATA[level - 1]
	for i in range(7):
		var s: Array = data[i]
		slots.append({"pos": Vector2(float(s[0]) + 60.0, float(s[1])),
			"rot": int(s[2]), "type": int(TYPES[i]), "filled": false})
	pieces = []
	var order: Array = [0, 1, 2, 3, 4, 5, 6]
	order.shuffle()
	for k in range(7):
		var i: int = int(order[k])
		pieces.append({"id": i, "pos": Vector2(112.0 + float(k) * 176.0, 628.0),
			"rot": rng.randi_range(0, 7), "locked": false,
			"type": int(TYPES[i]), "col": PIECE_COLS[i]})
	_update_hud()

func _locked_count() -> int:
	var n: int = 0
	for p in pieces:
		var d: Dictionary = p
		if bool(d["locked"]):
			n += 1
	return n

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("%s   PIECES %d/7   ANIMAL %d/5" % [str(NAMES[level - 1]),
		_locked_count(), level])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _say(s: String, t: float = 2.2) -> void:
	msg = s
	msg_t = t

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-200, 200),
			rng.randf_range(-300, -50)), "t": 0.0, "col": col})

func _rot_matches(piece: Dictionary, slot: Dictionary) -> bool:
	var pr: int = int(piece["rot"]) % 8
	var sr: int = int(slot["rot"]) % 8
	if int(piece["type"]) == 3:
		return pr % 2 == sr % 2  # square: 90-degree symmetry
	return pr == sr

func _try_snap(idx: int) -> bool:
	var p: Dictionary = pieces[idx]
	if bool(p["locked"]):
		return false
	var pos: Vector2 = p["pos"]
	for si in range(slots.size()):
		var s: Dictionary = slots[si]
		if bool(s["filled"]) or int(s["type"]) != int(p["type"]):
			continue
		var spos: Vector2 = s["pos"]
		if pos.distance_to(spos) <= 52.0 and _rot_matches(p, s):
			p["pos"] = spos
			p["rot"] = int(s["rot"])
			p["locked"] = true
			pieces[idx] = p
			s["filled"] = true
			slots[si] = s
			if ctx != null:
				ctx.add_score(60)
			_burst(spos, Color(1.0, 0.88, 0.40), 12)
			_update_hud()
			if _locked_count() >= 7:
				var bonus: int = 250 + level * 100
				if ctx != null:
					ctx.add_score(bonus)
				_sfx("win", 1.1)
				state = "banner"
				state_t = 2.0
				_say("%s COMPLETE! Bonus +%d" % [str(NAMES[level - 1]), bonus], 2.0)
			else:
				_sfx("good")
				_say("Snapped in! %d pieces to go." % (7 - _locked_count()), 1.4)
			return true
	return false

func _near_slot_wrong_angle(idx: int) -> bool:
	var p: Dictionary = pieces[idx]
	var pos: Vector2 = p["pos"]
	for s in slots:
		var sd: Dictionary = s
		if bool(sd["filled"]) or int(sd["type"]) != int(p["type"]):
			continue
		var spos: Vector2 = sd["pos"]
		if pos.distance_to(spos) <= 52.0:
			return true
	return false

func _rotate_selected() -> void:
	if selected < 0 or selected >= pieces.size():
		_say("Drag or tap a piece first, then ROTATE.")
		_sfx("bad", 0.8)
		return
	var p: Dictionary = pieces[selected]
	if bool(p["locked"]):
		return
	p["rot"] = (int(p["rot"]) + 1) % 8
	pieces[selected] = p
	_sfx("pop", 1.15)
	if _try_snap(selected):
		selected = -1

func _piece_at(pos: Vector2) -> int:
	for k in range(pieces.size() - 1, -1, -1):
		var p: Dictionary = pieces[k]
		if bool(p["locked"]):
			continue
		var ppos: Vector2 = p["pos"]
		var pts: PackedVector2Array = _poly(int(p["id"]), ppos, int(p["rot"]))
		if Geometry2D.is_point_in_polygon(pos, pts) or pos.distance_to(ppos) < 46.0:
			return k
	return -1

func process_game(delta: float) -> void:
	time += delta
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
	if state == "banner":
		state_t -= delta
		if state_t <= 0.0:
			if level >= 5:
				state = "done"
				if ctx != null:
					ctx.end_game(true, "ATELIER MASTER!")
			else:
				level += 1
				_setup_level()
				_say("Next animal: the %s!" % str(NAMES[level - 1]), 2.6)

func handle_input(event: InputEvent) -> void:
	if state != "play":
		return
	if is_press(event):
		var pos: Vector2 = press_pos(event)
		if ROTATE_RECT.has_point(pos):
			_rotate_selected()
			return
		if RESET_RECT.has_point(pos):
			_setup_level()
			_say("Pieces back on the table. Fresh %s!" % str(NAMES[level - 1]))
			_sfx("tap")
			return
		var idx: int = _piece_at(pos)
		if idx >= 0:
			was_selected = idx == selected
			selected = idx
			dragging = idx
			press_at = pos
			press_time = time
			var p: Dictionary = pieces[idx]
			var ppos: Vector2 = p["pos"]
			drag_off = ppos - pos
			# bring to front
			pieces.remove_at(idx)
			pieces.append(p)
			dragging = pieces.size() - 1
			selected = dragging
			_sfx("tap", 1.05)
	elif event is InputEventScreenDrag and dragging >= 0:
		var pos2: Vector2 = press_pos(event)
		var p2: Dictionary = pieces[dragging]
		p2["pos"] = Vector2(clampf(pos2.x + drag_off.x, 60.0, W - 60.0),
			clampf(pos2.y + drag_off.y, 130.0, H - 36.0))
		pieces[dragging] = p2
	elif is_release(event):
		if dragging >= 0:
			var pos3: Vector2 = press_pos(event)
			var tapped: bool = pos3.distance_to(press_at) < 14.0 \
				and time - press_time < 0.45
			if tapped and was_selected:
				_rotate_selected()
			elif not _try_snap(dragging):
				if _near_slot_wrong_angle(dragging):
					_say("Right spot, wrong angle - ROTATE it!")
					_sfx("bad", 0.9)
			dragging = -1

func smoke_exercise() -> Dictionary:
	# Snap every piece onto its own slot (matching type/rotation) directly.
	var snapped: int = 0
	for idx in range(pieces.size()):
		var p: Dictionary = pieces[idx]
		var id: int = int(p["id"])
		var s: Dictionary = slots[id]
		p["pos"] = s["pos"]
		p["rot"] = int(s["rot"])
		pieces[idx] = p
		if _try_snap(idx):
			snapped += 1
	var ok: bool = snapped == 7 and _locked_count() == 7
	return {"ok": ok, "snapped": snapped, "locked": _locked_count(),
		"animal": str(NAMES[level - 1])}

# --- drawing ---
func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(36):
		var a: float = float(i) / 36.0 * TAU
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)

func _draw_silhouette() -> void:
	var col: Color = Color(0.45, 0.32, 0.20, 0.16)
	var cx: float = 500.0
	match level:
		1:  # cat
			_ellipse(Vector2(cx, 420), 150, 130, col)
			circ(Vector2(cx, 245), 82, col)
			draw_colored_polygon(PackedVector2Array([Vector2(cx - 78, 205),
				Vector2(cx - 62, 120), Vector2(cx - 18, 185)]), col)
			draw_colored_polygon(PackedVector2Array([Vector2(cx + 78, 205),
				Vector2(cx + 62, 120), Vector2(cx + 18, 185)]), col)
			draw_arc(Vector2(cx + 165, 470), 62, -1.4, 1.2, 24, col, 26.0, true)
		2:  # fish
			_ellipse(Vector2(cx - 30, 355), 215, 125, col)
			draw_colored_polygon(PackedVector2Array([Vector2(cx + 150, 355),
				Vector2(cx + 265, 255), Vector2(cx + 265, 455)]), col)
			circ(Vector2(cx - 150, 330), 16, Color(1, 1, 1, 0.5))
		3:  # bird
			_ellipse(Vector2(cx - 20, 390), 175, 120, col)
			circ(Vector2(cx + 135, 262), 66, col)
			draw_colored_polygon(PackedVector2Array([Vector2(cx + 190, 245),
				Vector2(cx + 275, 268), Vector2(cx + 190, 292)]), col)
			draw_colored_polygon(PackedVector2Array([Vector2(cx - 165, 420),
				Vector2(cx - 275, 350), Vector2(cx - 250, 500)]), col)
		4:  # rabbit
			_ellipse(Vector2(cx, 440), 160, 118, col)
			circ(Vector2(cx, 300), 80, col)
			_ellipse(Vector2(cx - 42, 178), 30, 92, col)
			_ellipse(Vector2(cx + 42, 178), 30, 92, col)
			circ(Vector2(cx - 165, 445), 42, col)
		5:  # turtle
			_ellipse(Vector2(cx - 20, 395), 205, 140, col)
			circ(Vector2(cx + 215, 382), 52, col)
			_ellipse(Vector2(cx - 130, 522), 62, 30, col)
			_ellipse(Vector2(cx + 95, 522), 62, 30, col)

func _draw_poly(pts: PackedVector2Array, fill: Color, edge: Color,
		width: float) -> void:
	draw_colored_polygon(pts, fill)
	for i in range(pts.size()):
		draw_line(pts[i], pts[(i + 1) % pts.size()], edge, width, true)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.97, 0.92, 0.82), Color(0.90, 0.78, 0.62))
	# atelier wall: framed pictures, shelf with jars, window light
	for i in range(3):
		var fx: float = 70.0 + float(i) * 118.0
		rr(Rect2(fx, 118, 96, 76), Color(0.55, 0.38, 0.22), 6)
		rr(Rect2(fx + 8, 126, 80, 60), Color(0.98, 0.95, 0.88), 4)
		var cols: Array = [Color(0.95, 0.45, 0.35), Color(0.30, 0.75, 0.90),
			Color(0.40, 0.85, 0.45)]
		var fc: Color = cols[i]
		star(Vector2(fx + 48, 156), 22, fc, float(i) * 0.5)
	rr(Rect2(880, 262, 356, 14), Color(0.55, 0.38, 0.22), 6)
	for i in range(5):
		var jx: float = 910.0 + float(i) * 68.0
		var jar_cols: Array = [Color(0.95, 0.45, 0.35), Color(0.98, 0.85, 0.30),
			Color(0.40, 0.85, 0.45), Color(0.30, 0.75, 0.90), Color(0.62, 0.48, 0.95)]
		var jc: Color = jar_cols[i]
		rr(Rect2(jx, 212, 42, 50), jc, 8)
		rr(Rect2(jx + 6, 200, 30, 14), Color(0.35, 0.25, 0.16), 5)
	txt("paint pots", 1058, 300, 22, Color(0.45, 0.32, 0.20, 0.8), 300)
	# canvas easel
	rr(CANVAS.grow(16), Color(0.62, 0.44, 0.26), 14)
	rr(CANVAS, Color(0.99, 0.97, 0.92), 8)
	draw_line(Vector2(300, CANVAS.end.y + 14), Vector2(250, 580),
		Color(0.50, 0.35, 0.20), 13.0)
	draw_line(Vector2(700, CANVAS.end.y + 14), Vector2(750, 580),
		Color(0.50, 0.35, 0.20), 13.0)
	txt("the %s" % str(NAMES[level - 1]), CANVAS.get_center().x, 152, 34,
		Color(0.45, 0.32, 0.20), 500)
	_draw_silhouette()
	# slot outlines (piece id = slot index for shape)
	for si in range(slots.size()):
		var s: Dictionary = slots[si]
		if bool(s["filled"]):
			continue
		var spos: Vector2 = s["pos"]
		var pts: PackedVector2Array = _poly(si, spos, int(s["rot"]))
		var pulse: float = 0.55 + sin(time * 3.0 + float(si)) * 0.18
		_draw_poly(pts, Color(0.45, 0.32, 0.20, 0.08),
			Color(0.45, 0.32, 0.20, pulse), 3.5)
	# table strip with pieces
	rr(Rect2(24, 552, W - 48, 156), Color(0.72, 0.52, 0.32), 18)
	rr(Rect2(24, 552, W - 48, 18), Color(0.85, 0.65, 0.42), 9)
	# locked pieces first, then loose (dragged on top via array order)
	for pass_i in range(2):
		for idx in range(pieces.size()):
			var p: Dictionary = pieces[idx]
			var locked: bool = bool(p["locked"])
			if (pass_i == 0) != locked:
				continue
			var ppos: Vector2 = p["pos"]
			var pts2: PackedVector2Array = _poly(int(p["id"]), ppos, int(p["rot"]))
			var col: Color = p["col"]
			var shadow: PackedVector2Array = PackedVector2Array()
			for v in pts2:
				shadow.append(v + Vector2(5, 7))
			draw_colored_polygon(shadow, Color(0, 0, 0, 0.16))
			_draw_poly(pts2, col, Color(1, 1, 1, 0.9) if locked
				else Color(0.30, 0.20, 0.12, 0.55), 3.5)
			if idx == selected and not locked:
				_draw_poly(pts2, Color(1, 1, 1, 0.0), Color.WHITE, 6.0)
			circ(ppos, 7, Color(1, 1, 1, 0.65))
			if locked:
				star(ppos, 13, Color(1.0, 0.92, 0.45), time * 1.5)
	# buttons
	rr(ROTATE_RECT, Color(0.95, 0.45, 0.35) if selected >= 0 else Color(0.75, 0.68, 0.60), 16)
	txt("ROTATE 45", ROTATE_RECT.get_center().x, ROTATE_RECT.get_center().y + 11, 30,
		Color.WHITE, 166)
	rr(RESET_RECT, Color(0.30, 0.75, 0.90), 16)
	txt("RESET", RESET_RECT.get_center().x, RESET_RECT.get_center().y + 11, 30,
		Color.WHITE, 166)
	for p2 in particles:
		var d: Dictionary = p2
		var pos: Vector2 = d["pos"]
		var col2: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.9
		star(pos, 10.0 * a + 3.0, Color(col2.r, col2.g, col2.b, a), time * 3.0)
	if state == "banner":
		txt("%s COMPLETE!" % str(NAMES[level - 1]), 500, 400, 58,
			Color(0.35, 0.72, 0.30), 760)
	var pill: Rect2 = Rect2(880, 330, 376, 96)
	rr(pill, Color(0.30, 0.20, 0.12, 0.88), 16)
	if msg_t > 0.0 and msg != "":
		txt(msg, pill.get_center().x, pill.get_center().y - 6, 25, Color.WHITE, 356)
		txt("drag - tap picked piece to turn", pill.get_center().x,
			pill.get_center().y + 28, 21, Color(1, 1, 1, 0.75), 356)
	else:
		txt("Drag pieces onto the %s outline." % str(NAMES[level - 1]),
			pill.get_center().x, pill.get_center().y - 6, 25, Color.WHITE, 356)
		txt("tap picked piece to turn 45 deg", pill.get_center().x,
			pill.get_center().y + 28, 21, Color(1, 1, 1, 0.75), 356)

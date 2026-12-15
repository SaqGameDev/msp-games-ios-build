extends "res://scripts/game_base.gd"
## One Stroke Skyline — landscape 1280x720. Trace each skyline drawing in a
## single stroke: tap a glowing start node, then tap (or drag through)
## neighbouring nodes, never retracing a line. Five Eulerian drawings -
## house, star, boat, bridge, castle - each with a stored solution path.
## UNDO steps back, RESET wipes the stroke; getting stuck is recoverable.

const NAMES: Array = ["Little House", "Festival Star", "River Boat",
	"Suspension Bridge", "Castle Keep"]
const NODES: Array = [
	[Vector2(300, 620), Vector2(700, 620), Vector2(700, 380),
		Vector2(300, 380), Vector2(500, 210)],
	[Vector2(500, 180), Vector2(724, 342), Vector2(638, 605),
		Vector2(362, 605), Vector2(276, 342)],
	[Vector2(260, 520), Vector2(740, 520), Vector2(660, 625),
		Vector2(340, 625), Vector2(500, 520), Vector2(500, 225),
		Vector2(680, 465), Vector2(330, 465)],
	[Vector2(190, 500), Vector2(395, 500), Vector2(610, 500),
		Vector2(815, 500), Vector2(395, 255), Vector2(610, 255),
		Vector2(190, 625), Vector2(815, 625)],
	[Vector2(270, 625), Vector2(730, 625), Vector2(730, 380),
		Vector2(270, 380), Vector2(270, 245), Vector2(730, 245),
		Vector2(500, 200), Vector2(500, 320), Vector2(500, 535),
		Vector2(440, 625), Vector2(560, 625), Vector2(500, 462)],
]
const EDGES: Array = [
	[[0, 1], [1, 2], [2, 3], [3, 0], [3, 4], [4, 2], [0, 2]],
	[[0, 2], [2, 4], [4, 1], [1, 3], [3, 0],
	 [0, 1], [1, 2], [2, 3], [3, 4], [4, 0]],
	[[0, 4], [4, 1], [1, 2], [2, 3], [3, 0],
	 [4, 5], [5, 6], [6, 4], [5, 7], [7, 4]],
	[[0, 1], [1, 2], [2, 3], [1, 4], [2, 5], [4, 5], [4, 0],
	 [4, 2], [5, 1], [5, 3], [0, 6], [3, 7], [6, 7]],
	[[0, 9], [9, 8], [8, 10], [10, 1], [1, 2], [2, 5], [5, 6], [6, 4],
	 [4, 3], [3, 0], [3, 7], [7, 2], [7, 6], [7, 11], [11, 8], [3, 2]],
]
const SOLUTIONS: Array = [
	[0, 1, 2, 4, 3, 2, 0, 3],
	[0, 2, 1, 3, 2, 4, 3, 0, 4, 1, 0],
	[5, 6, 4, 0, 3, 2, 1, 4, 7, 5, 4],
	[0, 6, 7, 3, 5, 1, 4, 2, 5, 4, 0, 1, 2, 3],
	[6, 7, 11, 8, 10, 1, 2, 3, 7, 2, 5, 6, 4, 3, 0, 9, 8],
]
const BTN_UNDO := Rect2(940, 300, 300, 80)
const BTN_RESET := Rect2(940, 398, 300, 80)

var level: int = 0
var nodes: Array = []
var edges: Array = []
var used: Array = []
var path: Array = []
var current: int = -1
var used_count: int = 0
var state: String = "play"
var state_t: float = 0.0
var elapsed: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
	return {"title": "One Stroke Skyline", "tagline": "Never lift the pen!",
		"howto": ["Tap a glowing start node to begin your stroke.",
			"Tap or drag to neighbouring nodes along the lines.",
			"Every line exactly once - never retrace your stroke.",
			"UNDO steps back. Finish all 5 skyline drawings!"],
		"bg": Color(0.09, 0.11, 0.30), "accent": Color(0.99, 0.80, 0.32),
		"accent2": Color(0.45, 0.85, 0.95)}

func start_game() -> void:
	level = 0
	elapsed = 0.0
	particles = []
	_setup_level()
	msg = "Drawing 1: the Little House. Start on a glowing node!"
	msg_t = 3.2

func _setup_level() -> void:
	nodes = NODES[level]
	edges = EDGES[level]
	used = []
	for i in range(edges.size()):
		used.append(false)
	path = []
	current = -1
	used_count = 0
	state = "play"
	_update_hud()

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("DRAWING %d/5   LINES %d/%d   %s" % [level + 1, used_count,
		edges.size(), str(NAMES[level]).to_upper()])

func _sfx(n: String, pitch: float = 1.0) -> void:
	if ctx != null:
		ctx.sfx(n, pitch)

func _add(n: int) -> void:
	if ctx != null:
		ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-230, 230),
			rng.randf_range(-330, -50)), "t": 0.0, "col": col})

func _degree(node: int) -> int:
	var d: int = 0
	for e in edges:
		var pair: Array = e
		if int(pair[0]) == node or int(pair[1]) == node:
			d += 1
	return d

func _is_start_node(node: int) -> bool:
	# One-stroke trails must start at an odd-degree node when any exist.
	var any_odd: bool = false
	for i in range(nodes.size()):
		if _degree(i) % 2 == 1:
			any_odd = true
			break
	if not any_odd:
		return true
	return _degree(node) % 2 == 1

func _edge_between(a: int, b: int) -> int:
	for i in range(edges.size()):
		if bool(used[i]):
			continue
		var pair: Array = edges[i]
		if (int(pair[0]) == a and int(pair[1]) == b) \
				or (int(pair[0]) == b and int(pair[1]) == a):
			return i
	return -1

func _moves_left_from(node: int) -> int:
	var n: int = 0
	for i in range(edges.size()):
		if bool(used[i]):
			continue
		var pair: Array = edges[i]
		if int(pair[0]) == node or int(pair[1]) == node:
			n += 1
	return n

func _tap_node(node: int) -> void:
	if state != "play" or node < 0 or node >= nodes.size():
		return
	if current < 0:
		current = node
		path = [node]
		_sfx("tap", 1.1)
		if _is_start_node(node):
			msg = "Good start! Now follow the lines, never retracing."
		else:
			msg = "Bold start - glowing nodes are the natural beginnings."
		msg_t = 2.2
		return
	if node == current:
		return
	var ei: int = _edge_between(current, node)
	if ei < 0:
		_sfx("pop", 0.7)
		msg = "No unused line joins those nodes."
		msg_t = 1.8
		return
	used[ei] = true
	used_count += 1
	current = node
	path.append(node)
	_add(20)
	_sfx("tap", 0.95 + float(used_count) * 0.03)
	var pos: Vector2 = nodes[node]
	_burst(pos, Color(0.99, 0.85, 0.40), 5)
	_update_hud()
	if used_count >= edges.size():
		_level_clear()
	elif _moves_left_from(current) == 0:
		_sfx("bad", 0.9)
		msg = "Stuck! %d lines left - UNDO or RESET to try another route." % (
			edges.size() - used_count)
		msg_t = 3.2

func _undo() -> void:
	if state != "play" or path.size() < 2:
		if state == "play" and path.size() == 1:
			path = []
			current = -1
			_sfx("pop", 0.8)
		return
	var from_node: int = int(path[path.size() - 2])
	var to_node: int = int(path[path.size() - 1])
	for i in range(edges.size()):
		if not bool(used[i]):
			continue
		var pair: Array = edges[i]
		if (int(pair[0]) == from_node and int(pair[1]) == to_node) \
				or (int(pair[0]) == to_node and int(pair[1]) == from_node):
			used[i] = false
			used_count -= 1
			break
	path.pop_back()
	current = from_node
	_sfx("pop", 0.85)
	msg = "Stepped back. %d lines to go." % (edges.size() - used_count)
	msg_t = 1.8
	_update_hud()

func _reset() -> void:
	if state != "play":
		return
	for i in range(used.size()):
		used[i] = false
	path = []
	current = -1
	used_count = 0
	_sfx("pop", 0.75)
	msg = "Fresh page. Start on a glowing node!"
	msg_t = 2.0
	_update_hud()

func _level_clear() -> void:
	var bonus: int = 350 + level * 150
	_add(bonus)
	state = "solved"
	state_t = 2.4
	_sfx("win", 1.0 + float(level) * 0.06)
	_burst(Vector2(500, 400), Color(0.99, 0.85, 0.40), 44)
	msg = "%s drawn in one stroke! Bonus +%d" % [str(NAMES[level]), bonus]
	msg_t = 2.4

func _advance() -> void:
	level += 1
	if level >= 5:
		state = "over"
		if ctx != null:
			ctx.end_game(true, "SKYLINE MASTER!")
		return
	_setup_level()
	msg = "Drawing %d: %s - %d lines, one stroke." % [level + 1,
		str(NAMES[level]), edges.size()]
	msg_t = 3.0

func _node_at(p: Vector2) -> int:
	var best: int = -1
	var best_d: float = 52.0
	for i in range(nodes.size()):
		var pos: Vector2 = nodes[i]
		var d: float = pos.distance_to(p)
		if d < best_d:
			best_d = d
			best = i
	return best

func process_game(delta: float) -> void:
	time += delta
	if state == "play":
		elapsed += delta
	if msg_t > 0.0:
		msg_t -= delta
	if state == "solved":
		state_t -= delta
		if state_t <= 0.0:
			_advance()
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 540.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 1.0:
			kept.append(d)
	particles = kept

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		var p: Vector2 = press_pos(event)
		if BTN_UNDO.has_point(p):
			_undo()
			return
		if BTN_RESET.has_point(p):
			_reset()
			return
		var node: int = _node_at(p)
		if node >= 0:
			_tap_node(node)
	elif event is InputEventScreenDrag:
		var drag_event: InputEventScreenDrag = event
		if current >= 0 and state == "play":
			var node2: int = _node_at(drag_event.position)
			if node2 >= 0 and node2 != current:
				_tap_node(node2)

func smoke_exercise() -> Dictionary:
	# Follow the stored Eulerian solution node by node.
	var solution_path: Array = SOLUTIONS[level]
	for k in range(solution_path.size()):
		_tap_node(int(solution_path[k]))
	var cleared: bool = state == "solved" and used_count >= edges.size()
	var lines: int = used_count
	if cleared:
		_advance()
	var ok: bool = cleared and level == 1
	return {"ok": ok, "level": level, "lines_drawn": lines,
		"next_drawing": str(NAMES[level])}

func _draw_button(rect: Rect2, label: String, col: Color) -> void:
	rr(rect, col, 16)
	txt(label, rect.get_center().x, rect.get_center().y + 12, 32,
		Color(0.10, 0.10, 0.20), rect.size.x - 12)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.07, 0.09, 0.28), Color(0.20, 0.14, 0.38))
	for i in range(80):
		var sx: float = fmod(float(i) * 157.9, W)
		var sy: float = 104.0 + fmod(float(i) * 71.3, 380.0)
		circ(Vector2(sx, sy), 2.1,
			Color(1, 1, 1, 0.30 + 0.32 * sin(time * 2.4 + float(i) * 1.9)))
	circ(Vector2(120, 168), 36, Color(0.98, 0.95, 0.82))
	circ(Vector2(106, 158), 32, Color(0.09, 0.11, 0.31))
	# skyline silhouettes with lit windows
	var heights: Array = [180, 260, 140, 320, 210, 290, 160, 240, 190, 300]
	for i in range(10):
		var bw: float = 128.0
		var bh: float = float(heights[i])
		var bx: float = float(i) * bw
		rr(Rect2(bx + 4, H - bh, bw - 8, bh), Color(0.10, 0.10, 0.24, 0.85), 4)
		for wy in range(6):
			for wx in range(3):
				var seed_v: int = (i * 31 + wy * 7 + wx * 13) % 5
				if seed_v < 2:
					var lit: float = 0.55 + 0.25 * sin(time * 1.3
						+ float(i + wy + wx))
					draw_rect(Rect2(bx + 22 + float(wx) * 36,
						H - bh + 26 + float(wy) * 40, 18, 24),
						Color(0.99, 0.85, 0.45, lit))
	draw_rect(Rect2(0, 648, W, 72), Color(0.06, 0.06, 0.16, 0.9))
	txt(str(NAMES[level]), 500, 142, 38, Color(0.97, 0.94, 0.85), 720)
	# edges: unused pale, drawn stroke glowing gold
	for i in range(edges.size()):
		var pair: Array = edges[i]
		var a: Vector2 = nodes[int(pair[0])]
		var b: Vector2 = nodes[int(pair[1])]
		if bool(used[i]):
			draw_line(a, b, Color(0.99, 0.80, 0.32, 0.35), 17.0, true)
			draw_line(a, b, Color(0.99, 0.84, 0.36), 9.0, true)
		else:
			draw_line(a, b, Color(0.85, 0.90, 1.0, 0.55), 6.0, true)
	# stroke order numbers along the path
	for k in range(path.size()):
		var pos: Vector2 = nodes[int(path[k])]
		if k > 0:
			txt(str(k), pos.x + 24, pos.y - 18, 22,
				Color(0.99, 0.88, 0.50, 0.9), 44)
	# nodes
	for i in range(nodes.size()):
		var pos2: Vector2 = nodes[i]
		var is_current: bool = i == current
		if current < 0 and _is_start_node(i):
			var pulse: float = 26.0 + sin(time * 4.5 + float(i)) * 5.0
			circ(pos2, pulse, Color(0.99, 0.85, 0.40, 0.22))
			star(pos2 + Vector2(0, -36), 13, Color(0.99, 0.88, 0.45),
				time * 1.2 + float(i))
		circ(pos2, 21 if is_current else 16,
			Color(0.99, 0.84, 0.36) if is_current else Color(0.95, 0.96, 1.0))
		ring(pos2, 21 if is_current else 16, Color(0.12, 0.12, 0.30), 4.0)
		circ(pos2, 6, Color(0.16, 0.16, 0.38))
		if is_current:
			ring(pos2, 30.0 + sin(time * 6.0) * 4.0,
				Color(0.99, 0.88, 0.50, 0.85), 4.0)
	# right panel
	rr(Rect2(915, 146, 350, 512), Color(0.09, 0.10, 0.28, 0.94), 18)
	rr_outline(Rect2(915, 146, 350, 512), Color(0.99, 0.80, 0.32, 0.5), 18, 3)
	txt("ONE STROKE", 1090, 196, 30, Color(0.97, 0.94, 0.85), 330)
	txt("%d / %d lines" % [used_count, edges.size()], 1090, 252, 38,
		Color(0.99, 0.88, 0.50), 330)
	var bar := Rect2(955, 268, 270, 20)
	rr(bar, Color(1, 1, 1, 0.15), 10)
	var frac: float = float(used_count) / float(maxi(edges.size(), 1))
	rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)),
		Color(0.99, 0.80, 0.32), 10)
	_draw_button(BTN_UNDO, "UNDO", Color(0.45, 0.85, 0.95))
	_draw_button(BTN_RESET, "RESET", Color(0.98, 0.62, 0.45))
	if current < 0:
		txt("Start on a glowing", 1090, 540, 26, Color(1, 1, 1, 0.88), 330)
		txt("star node.", 1090, 574, 26, Color(1, 1, 1, 0.88), 330)
	elif _moves_left_from(current) == 0 and used_count < edges.size():
		txt("Stuck - UNDO or", 1090, 540, 26, Color(1.0, 0.60, 0.50), 330)
		txt("RESET and reroute.", 1090, 574, 26, Color(1.0, 0.60, 0.50), 330)
	else:
		txt("Keep the pen moving:", 1090, 540, 26, Color(1, 1, 1, 0.88), 330)
		txt("%d lines left." % (edges.size() - used_count), 1090, 574, 26,
			Color(1, 1, 1, 0.88), 330)
	txt("Time %d:%02d" % [int(elapsed) / 60, int(elapsed) % 60], 1090, 626, 24,
		Color(1, 1, 1, 0.65), 330)
	for p in particles:
		var d: Dictionary = p
		var pos3: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"])
		star(pos3, 9.0 * a + 3.0, Color(col.r, col.g, col.b, a),
			float(d["t"]) * 3.0)
	if state == "solved":
		txt("ONE STROKE!", 500, 410, 58, Color(0.99, 0.88, 0.45), 720)
	var pill := Rect2(190, H - 58, 900, 46)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.08, 0.08, 0.26, 0.96), 14)
		txt(msg, 640, H - 27, 26, Color.WHITE, 880)
	else:
		rr(pill, Color(0, 0, 0, 0.42), 14)
		txt("Tap neighbouring nodes - or drag through them.", 640, H - 27, 26,
			Color(1, 1, 1, 0.95), 880)

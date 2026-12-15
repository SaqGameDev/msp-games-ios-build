extends "res://scripts/game_base.gd"
## Harbor Pipes — rotate pipe tiles so water reaches every dock.
## Masks: N=1 E=2 S=4 W=8. A spanning tree guarantees a solution exists.

var cols: int = 4
var rows: int = 5
var masks: Array = []       # current rotation masks [r][c]
var solution: Array = []
var level: int = 1
var rotations: int = 0
var par: int = 10
var flow: Dictionary = {}   # Vector2i -> true
var docks: Array = []       # rows on right edge needing water
var won_t: float = -1.0

const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const BITS := [1, 2, 4, 8]

func meta() -> Dictionary:
	return {"title": "Harbor Pipes", "tagline": "Turn the pipes. Fill the harbor.",
		"howto": ["Tap a pipe tile to rotate it.",
			"Connect the pump on the left to every dock on the right.",
			"Lit pipes carry water. Fewer rotations = more points.",
			"Twelve harbors, growing trickier."],
		"bg": Color(0.04, 0.20, 0.31), "accent": Color(0.31, 0.82, 1.0), "accent2": Color(1.0, 0.80, 0.35)}

func start_game() -> void:
	level = 1
	_load_level()

func _load_level() -> void:
	cols = 4 + mini((level - 1) / 3, 2)
	rows = 5 + mini((level - 1) / 4, 2)
	rotations = 0
	won_t = -1.0
	# spanning tree via random DFS
	solution = []
	for r in range(rows):
		var row: Array = []
		for c in range(cols):
			row.append(0)
		solution.append(row)
	var visited: Dictionary = {}
	var stack: Array = [Vector2i(0, rows / 2)]
	visited[stack[0]] = true
	var lrng := RandomNumberGenerator.new()
	lrng.seed = 5000 + level * 131
	while not stack.is_empty():
		var cur: Vector2i = stack[stack.size() - 1]
		var options: Array = []
		for di in range(4):
			var nb: Vector2i = cur + DIRS[di]
			if nb.x >= 0 and nb.x < cols and nb.y >= 0 and nb.y < rows and not visited.has(nb):
				options.append(di)
		if options.is_empty():
			stack.pop_back()
			continue
		var di: int = options[lrng.randi_range(0, options.size() - 1)]
		var nb: Vector2i = cur + DIRS[di]
		solution[cur.y][cur.x] |= BITS[di]
		solution[nb.y][nb.x] |= BITS[(di + 2) % 4]
		visited[nb] = true
		stack.append(nb)
	# pump stub into left column middle, dock stubs out of right column
	solution[rows / 2][0] |= 8
	docks = [rows / 2]
	if level >= 4:
		docks.append(0)
	if level >= 8:
		docks.append(rows - 1)
	for dr in docks:
		solution[dr][cols - 1] |= 2
	# scramble
	masks = []
	par = 0
	for r in range(rows):
		var row: Array = []
		for c in range(cols):
			var m: int = solution[r][c]
			var turns := lrng.randi_range(0, 3)
			for t in range(turns):
				m = _rot(m)
			if m != solution[r][c]:
				par += 1
			row.append(m)
		masks.append(row)
	_compute_flow()
	if _all_docks_flow():
		# already solved by scramble: twist one tile
		masks[0][0] = _rot(masks[0][0])
		_compute_flow()
	ctx.set_hud("HARBOR %d/12" % level)

func _rot(m: int) -> int:
	return ((m << 1) & 14) | ((m >> 3) & 1)

func _compute_flow() -> void:
	flow.clear()
	var start := Vector2i(0, rows / 2)
	if masks[start.y][start.x] & 8 == 0:
		return
	var queue: Array = [start]
	flow[start] = true
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for di in range(4):
			if masks[cur.y][cur.x] & BITS[di] == 0:
				continue
			var nb: Vector2i = cur + DIRS[di]
			if nb.x < 0 or nb.x >= cols or nb.y < 0 or nb.y >= rows:
				continue
			if flow.has(nb):
				continue
			if masks[nb.y][nb.x] & BITS[(di + 2) % 4] == 0:
				continue
			flow[nb] = true
			queue.append(nb)

func _all_docks_flow() -> bool:
	for dr in docks:
		var cell := Vector2i(cols - 1, dr)
		if not flow.has(cell):
			return false
		if masks[dr][cols - 1] & 2 == 0:
			return false
	return true

func cell_size() -> float:
	return minf((W - 150.0) / cols, (H - top_pad - 230.0) / rows)

func origin() -> Vector2:
	var cs := cell_size()
	return Vector2((W - cs * cols) * 0.5, top_pad + 70.0)

func rotate_cell(c: int, r: int) -> void:
	if won_t >= 0.0:
		return
	masks[r][c] = _rot(masks[r][c])
	rotations += 1
	ctx.sfx("tap", rng.randf_range(0.95, 1.1))
	_compute_flow()
	if _all_docks_flow():
		won_t = 1.1
		var pts := maxi(150, 600 + level * 60 - maxi(0, rotations - par) * 18)
		ctx.add_score(pts)
		ctx.sfx("win")

func process_game(delta: float) -> void:
	super.process_game(delta)
	if won_t >= 0.0:
		won_t -= delta
		if won_t < 0.0:
			level += 1
			if level > 12:
				ctx.end_game(true, "HARBOR MASTER!")
			else:
				_load_level()

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		var cs := cell_size()
		var o := origin()
		var p := press_pos(event)
		var c := int(floor((p.x - o.x) / cs))
		var r := int(floor((p.y - o.y) / cs))
		if c >= 0 and c < cols and r >= 0 and r < rows:
			rotate_cell(c, r)

func smoke_exercise() -> Dictionary:
	# restore solution, verify flow reaches all docks and level completes
	for r in range(rows):
		for c in range(cols):
			masks[r][c] = solution[r][c]
	_compute_flow()
	var ok := _all_docks_flow()
	if ok:
		rotate_cell(0, 0)  # any rotation triggers win check path only if still solved; force:
		masks[0][0] = solution[0][0]
		_compute_flow()
		won_t = 0.01
		process_game(0.02)
	return {"ok": ok, "level": level, "score": ctx.score}

func _draw() -> void:
	grad_bg(Color(0.04, 0.20, 0.34), Color(0.03, 0.13, 0.25))
	var cs := cell_size()
	var o := origin()
	# pump on left
	var pump_y := o.y + (rows / 2 + 0.5) * cs
	rr(Rect2(o.x - 74, pump_y - 44, 62, 88), Color(0.85, 0.45, 0.20), 14)
	circ(Vector2(o.x - 43, pump_y), 21, Color(1.0, 0.80, 0.35))
	circ(Vector2(o.x - 43, pump_y), 9, Color(0.45, 0.26, 0.10))
	txt("PUMP", o.x - 43, pump_y + 74, 24, Color(1, 1, 1, 0.8), 90)
	# docks on right
	for dr in docks:
		var dy: float = o.y + (dr + 0.5) * cs
		var dx := o.x + cols * cs + 12.0
		var lit: bool = flow.has(Vector2i(cols - 1, dr)) and (masks[dr][cols - 1] & 2) != 0
		draw_colored_polygon(PackedVector2Array([Vector2(dx, dy + 26), Vector2(dx + 58, dy + 26),
			Vector2(dx + 44, dy + 48), Vector2(dx + 14, dy + 48)]), Color(0.62, 0.42, 0.24))
		draw_line(Vector2(dx + 29, dy + 26), Vector2(dx + 29, dy - 34), Color(0.45, 0.32, 0.18), 6.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(dx + 29, dy - 34), Vector2(dx + 58, dy - 24),
			Vector2(dx + 29, dy - 12)]), Color(0.31, 0.82, 1.0) if lit else Color(0.55, 0.58, 0.62))
		if lit:
			circ(Vector2(dx + 29, dy), 30, Color(0.31, 0.82, 1.0, 0.25))
	# tiles
	for r in range(rows):
		for c in range(cols):
			var rect := Rect2(o + Vector2(c * cs + 3, r * cs + 3), Vector2(cs - 6, cs - 6))
			rr(rect, Color(0.10, 0.26, 0.40) if (r + c) % 2 == 0 else Color(0.09, 0.23, 0.36), 16)
			var center := o + Vector2((c + 0.5) * cs, (r + 0.5) * cs)
			var lit: bool = flow.has(Vector2i(c, r))
			var pipe_col := Color(0.35, 0.85, 1.0) if lit else Color(0.55, 0.62, 0.70)
			var m: int = masks[r][c]
			for di in range(4):
				if m & BITS[di]:
					var d: Vector2i = DIRS[di]
					draw_line(center, center + Vector2(d.x, d.y) * cs * 0.5, pipe_col, cs * 0.30, true)
					draw_line(center, center + Vector2(d.x, d.y) * cs * 0.5,
						Color(1, 1, 1, 0.35) if lit else Color(1, 1, 1, 0.14), cs * 0.12, true)
			circ(center, cs * 0.17, pipe_col)
			circ(center, cs * 0.08, Color(0.06, 0.16, 0.26))
	txt("ROTATIONS %d   PAR %d" % [rotations, par], W * 0.5, o.y + rows * cs + 62, 36, Color.WHITE)
	if won_t >= 0.0:
		txt("WATER FLOWING!", W * 0.5, o.y - 26, 44, Color(0.45, 1.0, 0.75))

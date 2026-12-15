extends "res://scripts/game_base.gd"
## Gemfall Vale — match-3 with cascades, move limit and a score target.

const COLS := 7
const ROWS := 8
const TYPES := 6
const COLORS := [Color(0.95, 0.30, 0.45), Color(0.30, 0.75, 1.0), Color(0.35, 0.95, 0.55),
	Color(1.0, 0.80, 0.25), Color(0.75, 0.45, 1.0), Color(1.0, 0.55, 0.25)]

var grid: Array = []  # grid[row][col] = type or -1
var selected := Vector2i(-1, -1)
var moves_left: int = 24
var target: int = 3000
var level: int = 1
var busy: float = 0.0
var particles: Array = []
var drag_start := Vector2.ZERO
var drag_cell := Vector2i(-1, -1)

func meta() -> Dictionary:
	return {"title": "Gemfall Vale", "tagline": "Match the gems. Beat the moves.",
		"howto": ["Tap a gem, then tap a neighbour to swap.", "Or swipe a gem toward its neighbour.",
			"Match 3 or more to clear them. Cascades multiply points.",
			"Reach the target score before moves run out."],
		"bg": Color(0.16, 0.06, 0.28), "accent": Color(1.0, 0.43, 0.71), "accent2": Color(0.35, 0.86, 1.0)}

func cell_size() -> float:
	return minf((W - 72.0) / COLS, (H - top_pad - 190.0) / ROWS)

func origin() -> Vector2:
	var cs := cell_size()
	return Vector2((W - cs * COLS) * 0.5, top_pad + 84.0)

func start_game() -> void:
	level = 1
	_new_level()

func _new_level() -> void:
	moves_left = 24
	target = 2600 + level * 700
	selected = Vector2i(-1, -1)
	particles.clear()
	_fill_board()
	ctx.set_hud("LV %d  TARGET %d" % [level, target])

func _fill_board() -> void:
	while true:
		grid.clear()
		for r in range(ROWS):
			var row: Array = []
			for c in range(COLS):
				var t := rng.randi_range(0, TYPES - 1)
				while (c >= 2 and row[c - 1] == t and row[c - 2] == t) or \
						(r >= 2 and grid[r - 1][c] == t and grid[r - 2][c] == t):
					t = rng.randi_range(0, TYPES - 1)
				row.append(t)
			grid.append(row)
		if find_move() != Vector2i(-1, -1):
			return

func _matches() -> Array:
	var found: Dictionary = {}
	for r in range(ROWS):
		var run_t: int = grid[r][0]
		var run_n := 1
		for c in range(1, COLS + 1):
			var t: int = grid[r][c] if c < COLS else -99
			if t == run_t and t >= 0:
				run_n += 1
			else:
				if run_n >= 3 and run_t >= 0:
					for k in range(run_n):
						found[Vector2i(c - 1 - k, r)] = true
				run_t = t
				run_n = 1
	for c in range(COLS):
		var run_t: int = grid[0][c]
		var run_n := 1
		for r in range(1, ROWS + 1):
			var t: int = grid[r][c] if r < ROWS else -99
			if t == run_t and t >= 0:
				run_n += 1
			else:
				if run_n >= 3 and run_t >= 0:
					for k in range(run_n):
						found[Vector2i(c, r - 1 - k)] = true
				run_t = t
				run_n = 1
	return found.keys()

func find_move() -> Vector2i:
	for r in range(ROWS):
		for c in range(COLS):
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var c2: int = c + d.x
				var r2: int = r + d.y
				if c2 >= COLS or r2 >= ROWS:
					continue
				var tmp: int = grid[r][c]
				grid[r][c] = grid[r2][c2]
				grid[r2][c2] = tmp
				var ok := _matches().size() > 0
				tmp = grid[r][c]
				grid[r][c] = grid[r2][c2]
				grid[r2][c2] = tmp
				if ok:
					return Vector2i(c, r)
	return Vector2i(-1, -1)

func try_swap(a: Vector2i, b: Vector2i) -> bool:
	if busy > 0.0:
		return false
	if abs(a.x - b.x) + abs(a.y - b.y) != 1:
		return false
	var tmp: int = grid[a.y][a.x]
	grid[a.y][a.x] = grid[b.y][b.x]
	grid[b.y][b.x] = tmp
	if _matches().is_empty():
		tmp = grid[a.y][a.x]
		grid[a.y][a.x] = grid[b.y][b.x]
		grid[b.y][b.x] = tmp
		ctx.sfx("bad")
		return false
	moves_left -= 1
	ctx.sfx("tap")
	_resolve()
	return true

func _resolve() -> void:
	var cascade := 1
	while true:
		var m := _matches()
		if m.is_empty():
			break
		var cs := cell_size()
		var o := origin()
		for cell_v in m:
			var cell: Vector2i = cell_v
			var t: int = grid[cell.y][cell.x]
			particles.append({"pos": o + Vector2((cell.x + 0.5) * cs, (cell.y + 0.5) * cs),
				"vel": Vector2(rng.randf_range(-90, 90), rng.randf_range(-160, -40)),
				"life": 0.55, "color": COLORS[t] if t >= 0 else Color.WHITE})
			grid[cell.y][cell.x] = -1
		ctx.add_score(m.size() * 30 * cascade + (120 if m.size() >= 4 else 0))
		ctx.sfx("pop", 0.9 + cascade * 0.12)
		cascade += 1
		# gravity + refill
		for c in range(COLS):
			var write := ROWS - 1
			for r in range(ROWS - 1, -1, -1):
				if grid[r][c] >= 0:
					var v: int = grid[r][c]
					grid[r][c] = -1
					grid[write][c] = v
					write -= 1
			while write >= 0:
				grid[write][c] = rng.randi_range(0, TYPES - 1)
				write -= 1
	busy = 0.28
	if find_move() == Vector2i(-1, -1):
		_fill_board()
		ctx.sfx("power")
	_check_end()

func _check_end() -> void:
	ctx.set_hud("LV %d  TARGET %d" % [level, target])
	if ctx.score >= target and moves_left >= 0:
		# target reached: bank remaining moves, next level
		ctx.add_score(moves_left * 40)
		level += 1
		ctx.sfx("win")
		if level > 8:
			ctx.end_game(true, "VALE MASTERED!")
		else:
			_new_level()
	elif moves_left <= 0:
		ctx.end_game(false, "OUT OF MOVES")

func process_game(delta: float) -> void:
	super.process_game(delta)
	busy = maxf(0.0, busy - delta)
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p.life -= delta
		p.pos += p.vel * delta
		p.vel.y += 520.0 * delta
		if p.life <= 0.0:
			particles.remove_at(i)

func cell_at(pos: Vector2) -> Vector2i:
	var cs := cell_size()
	var o := origin()
	var c := int(floor((pos.x - o.x) / cs))
	var r := int(floor((pos.y - o.y) / cs))
	if c < 0 or c >= COLS or r < 0 or r >= ROWS:
		return Vector2i(-1, -1)
	return Vector2i(c, r)

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		drag_start = press_pos(event)
		drag_cell = cell_at(drag_start)
		if drag_cell != Vector2i(-1, -1):
			if selected != Vector2i(-1, -1) and selected != drag_cell:
				if try_swap(selected, drag_cell):
					selected = Vector2i(-1, -1)
					drag_cell = Vector2i(-1, -1)
					return
			selected = drag_cell
			ctx.sfx("tap", 1.2)
	elif event is InputEventScreenDrag and drag_cell != Vector2i(-1, -1):
		var d: Vector2 = press_pos(event) - drag_start
		if d.length() > 42.0:
			var dir := Vector2i(1, 0) if absf(d.x) > absf(d.y) else Vector2i(0, 1)
			if (dir.x == 1 and d.x < 0) or (dir.y == 1 and d.y < 0):
				dir = -dir
			var target_cell := drag_cell + dir
			if target_cell.x >= 0 and target_cell.x < COLS and target_cell.y >= 0 and target_cell.y < ROWS:
				try_swap(drag_cell, target_cell)
			selected = Vector2i(-1, -1)
			drag_cell = Vector2i(-1, -1)

func smoke_exercise() -> Dictionary:
	var mv := find_move()
	if mv == Vector2i(-1, -1):
		return {"ok": false, "reason": "no move"}
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var b: Vector2i = mv + d
		if b.x < 0 or b.x >= COLS or b.y < 0 or b.y >= ROWS:
			continue
		var before: int = moves_left
		if try_swap(mv, b):
			return {"ok": moves_left == before - 1, "score": ctx.score}
	return {"ok": false, "reason": "swap failed"}

func _gem_shape(center: Vector2, r: float, t: int) -> void:
	var col: Color = COLORS[t]
	match t:
		0:
			circ(center, r, col)
			circ(center + Vector2(-r * 0.32, -r * 0.32), r * 0.34, Color(1, 1, 1, 0.55))
		1:
			draw_colored_polygon(PackedVector2Array([center + Vector2(0, -r), center + Vector2(r * 0.8, 0),
				center + Vector2(0, r), center + Vector2(-r * 0.8, 0)]), col)
			draw_colored_polygon(PackedVector2Array([center + Vector2(0, -r), center + Vector2(r * 0.8, 0),
				center, center + Vector2(-r * 0.8, 0)]), Color(1, 1, 1, 0.30))
		2:
			draw_colored_polygon(PackedVector2Array([center + Vector2(0, -r), center + Vector2(r * 0.92, r * 0.75),
				center + Vector2(-r * 0.92, r * 0.75)]), col)
		3:
			rr(Rect2(center - Vector2(r * 0.82, r * 0.82), Vector2(r * 1.64, r * 1.64)), col, int(r * 0.34))
			rr(Rect2(center - Vector2(r * 0.45, r * 0.45), Vector2(r * 0.9, r * 0.9)), Color(1, 1, 1, 0.28), int(r * 0.24))
		4:
			var pts := PackedVector2Array()
			for k in range(6):
				var a := k * TAU / 6.0 + PI / 6.0
				pts.append(center + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(pts, col)
		5:
			star(center, r * 1.05, col, sin(time * 2.0 + center.x * 0.01) * 0.12)

func _draw() -> void:
	grad_bg(Color(0.13, 0.05, 0.25), Color(0.28, 0.08, 0.38))
	var cs := cell_size()
	var o := origin()
	rr(Rect2(o - Vector2(14, 14), Vector2(cs * COLS + 28, cs * ROWS + 28)), Color(0, 0, 0, 0.38), 26)
	for r in range(ROWS):
		for c in range(COLS):
			var center := o + Vector2((c + 0.5) * cs, (r + 0.5) * cs)
			if (r + c) % 2 == 0:
				rr(Rect2(o + Vector2(c * cs + 3, r * cs + 3), Vector2(cs - 6, cs - 6)), Color(1, 1, 1, 0.055), 14)
			var t: int = grid[r][c]
			if t >= 0:
				var pulse := 1.0
				if selected == Vector2i(c, r):
					pulse = 1.10 + sin(time * 9.0) * 0.05
					rr_outline(Rect2(o + Vector2(c * cs + 2, r * cs + 2), Vector2(cs - 4, cs - 4)),
						Color.WHITE, 16, 4)
				_gem_shape(center, cs * 0.36 * pulse, t)
	for p in particles:
		var col: Color = p.color
		circ(p.pos, 7.0, Color(col, clampf(p.life * 1.8, 0.0, 1.0)))
	var by := o.y + cs * ROWS + 58.0
	txt("MOVES LEFT  %d" % moves_left, W * 0.5, by, 40,
		Color(1.0, 0.45, 0.4) if moves_left <= 5 else Color.WHITE)
	# progress to target
	var mw := W - 160.0
	rr(Rect2(80, by + 24, mw, 18), Color(0, 0, 0, 0.45), 9)
	rr(Rect2(80, by + 24, mw * clampf(float(ctx.score) / float(target), 0.0, 1.0), 18),
		Color(1.0, 0.43, 0.71), 9)

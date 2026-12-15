extends "res://scripts/game_base.gd"
## Ancient Aqueduct — place stone channels from the spring to every field.
## Landscape 1280x720. Grid 7x4. Each valley is built backwards from a
## guaranteed solution tree, then inventory = solution pieces + 1-2 spares.
## Masks: N=1 E=2 S=4 W=8. Piece types: 0 straight, 1 corner, 2 bridge, 3 T.

var cols: int = 7
var rows: int = 4
var level: int = 1
var src_row: int = 1
var solution: Array = []      # [r][c] mask, 0 = not on solution tree
var ptype: Array = []         # [r][c] placed piece type, -1 = empty
var prot: Array = []          # [r][c] placed rotation 0-3
var rocks: Dictionary = {}    # Vector2i -> true
var field_cells: Array = []   # Vector2i terminal cell per field
var field_dirs: Array = []    # outward direction index per field
var field_watered: Array = [] # bool per field
var inv: Array = [0, 0, 0, 0]
var selected: int = 0
var remove_mode: bool = false
var attempts: int = 3
var state: int = 0            # 0 building, 1 flowing, 2 won, 3 resetting
var flow_order: Array = []    # Vector2i in BFS reveal order
var revealed: int = 0
var sluice_t: float = 0.0
var state_t: float = 0.0
var last_bonus: int = 0
var msg: String = ""

const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const BITS := [1, 2, 4, 8]
const BASE := [10, 3, 15, 7]  # straight E-W, corner N-E, bridge, T N-E-S
const NAMES := ["STRAIGHT", "CORNER", "BRIDGE", "T-PIPE"]
const SIDE_NAMES := ["top", "right", "bottom", "left"]

func meta() -> Dictionary:
	return {"title": "Ancient Aqueduct", "tagline": "Carry spring water to every field.",
		"howto": ["Tap a piece in the palette, then tap a tile to place it.",
			"Tap a placed piece to rotate it. REMOVE takes pieces back.",
			"OPEN SLUICE sends the water - 3 tries per valley.",
			"Water all 12 valleys. Unused pieces earn a bonus."],
		"bg": Color(0.55, 0.38, 0.20), "accent": Color(0.25, 0.75, 1.0), "accent2": Color(0.45, 0.85, 0.35)}

func start_game() -> void:
	level = 1
	_load_level()

func _load_level() -> void:
	var built := false
	for attempt in range(40):
		if _try_build(attempt):
			built = true
			break
	if not built:
		_fallback()
	_reset_board()
	ctx.set_hud("VALLEY %d/12" % level)

func _try_build(attempt: int) -> bool:
	var lrng := RandomNumberGenerator.new()
	lrng.seed = 9000 + level * 997 + attempt * 37
	src_row = lrng.randi_range(0, rows - 1)
	var start := Vector2i(0, src_row)
	var nfields := 2
	if level >= 9:
		nfields = 4
	elif level >= 4:
		nfields = 3
	field_cells = []
	field_dirs = []
	var guard := 0
	while field_cells.size() < nfields and guard < 200:
		guard += 1
		var side: int = [1, 1, 0, 2][lrng.randi_range(0, 3)]
		var cell := Vector2i.ZERO
		if side == 1:
			cell = Vector2i(cols - 1, lrng.randi_range(0, rows - 1))
		elif side == 0:
			cell = Vector2i(lrng.randi_range(1, cols - 1), 0)
		else:
			cell = Vector2i(lrng.randi_range(1, cols - 1), rows - 1)
		if cell == start or field_cells.has(cell):
			continue
		field_cells.append(cell)
		field_dirs.append(side)
	if field_cells.size() < nfields:
		return false
	rocks = {}
	var nrocks := mini(2 + (level - 1) / 3, 5)
	guard = 0
	while rocks.size() < nrocks and guard < 200:
		guard += 1
		var cell := Vector2i(lrng.randi_range(0, cols - 1), lrng.randi_range(0, rows - 1))
		if cell == start or field_cells.has(cell) or rocks.has(cell):
			continue
		rocks[cell] = true
	# solution tree: spring cell, then a BFS path to each field terminal
	solution = []
	for r in range(rows):
		var row: Array = []
		for c in range(cols):
			row.append(0)
		solution.append(row)
	var tree: Dictionary = {start: true}
	solution[start.y][start.x] = 8
	for fi in range(field_cells.size()):
		var terminal: Vector2i = field_cells[fi]
		if not tree.has(terminal):
			var parent: Dictionary = {}
			var queue: Array = []
			for cell_v in tree.keys():
				parent[cell_v] = cell_v
				queue.append(cell_v)
			while not queue.is_empty():
				var cur: Vector2i = queue.pop_front()
				if cur == terminal:
					break
				var order := [0, 1, 2, 3]
				_shuffle(order, lrng)
				for di in order:
					var nb: Vector2i = cur + DIRS[di]
					if nb.x < 0 or nb.x >= cols or nb.y < 0 or nb.y >= rows:
						continue
					if rocks.has(nb) or parent.has(nb):
						continue
					parent[nb] = cur
					queue.append(nb)
			if not parent.has(terminal):
				return false
			var path: Array = []
			var cur2: Vector2i = terminal
			while parent[cur2] != cur2:
				path.append(cur2)
				cur2 = parent[cur2]
			path.append(cur2)
			path.reverse()
			for i in range(path.size() - 1):
				var a: Vector2i = path[i]
				var b: Vector2i = path[i + 1]
				var di := _dir_index(b - a)
				solution[a.y][a.x] |= BITS[di]
				solution[b.y][b.x] |= BITS[(di + 2) % 4]
				tree[b] = true
		solution[terminal.y][terminal.x] |= BITS[field_dirs[fi]]
	# every solution cell must be a real piece (2+ openings)
	inv = [0, 0, 0, 0]
	var pieces := 0
	for r in range(rows):
		for c in range(cols):
			var m: int = solution[r][c]
			if m == 0:
				continue
			if _popcount(m) < 2:
				return false
			inv[_type_of(m)] += 1
			pieces += 1
	if pieces < nfields + 2:
		return false
	# 1-2 spare pieces on top of the exact solution
	var spares := 1 + (level % 2)
	for i in range(spares):
		var t := lrng.randi_range(0, 3)
		if level >= 6 and i == 0:
			t = 2
		inv[t] += 1
	return true

func _fallback() -> void:
	src_row = 1
	field_cells = [Vector2i(cols - 1, 1)]
	field_dirs = [1]
	rocks = {}
	solution = []
	for r in range(rows):
		var row: Array = []
		for c in range(cols):
			row.append(10 if r == 1 else 0)
		solution.append(row)
	inv = [cols + 1, 1, 0, 0]

func _reset_board() -> void:
	ptype = []
	prot = []
	for r in range(rows):
		var trow: Array = []
		var rrow: Array = []
		for c in range(cols):
			trow.append(-1)
			rrow.append(0)
		ptype.append(trow)
		prot.append(rrow)
	field_watered = []
	for i in range(field_cells.size()):
		field_watered.append(false)
	attempts = 3
	state = 0
	flow_order = []
	revealed = 0
	remove_mode = false
	selected = 0
	for t in range(4):
		if inv[t] > 0:
			selected = t
			break
	msg = "Place pieces from the spring to every green field."

func _shuffle(a: Array, lrng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := lrng.randi_range(0, i)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp

func _dir_index(d: Vector2i) -> int:
	for di in range(4):
		if DIRS[di] == d:
			return di
	return 0

func _popcount(m: int) -> int:
	var n := 0
	for di in range(4):
		if m & BITS[di]:
			n += 1
	return n

func _type_of(m: int) -> int:
	var pc := _popcount(m)
	if pc >= 4:
		return 2
	if pc == 3:
		return 3
	if m == 5 or m == 10:
		return 0
	return 1

func _rot_mask(m: int, turns: int) -> int:
	var out := m
	for i in range(turns % 4):
		out = ((out << 1) & 14) | ((out >> 3) & 1)
	return out

func placed_mask(c: int, r: int) -> int:
	if ptype[r][c] < 0:
		return 0
	return _rot_mask(BASE[ptype[r][c]], prot[r][c])

func _clear_flow() -> void:
	flow_order = []
	revealed = 0
	for i in range(field_watered.size()):
		field_watered[i] = false

func place_piece(c: int, r: int, t: int, turns: int) -> bool:
	if rocks.has(Vector2i(c, r)) or ptype[r][c] >= 0 or inv[t] <= 0:
		return false
	ptype[r][c] = t
	prot[r][c] = turns % 4
	inv[t] -= 1
	_clear_flow()
	return true

func open_sluice() -> void:
	if state != 0:
		return
	attempts -= 1
	_clear_flow()
	# BFS from the spring through matching openings
	var start := Vector2i(0, src_row)
	if placed_mask(start.x, start.y) & 8:
		var seen: Dictionary = {start: true}
		var queue: Array = [start]
		while not queue.is_empty():
			var cur: Vector2i = queue.pop_front()
			flow_order.append(cur)
			var m := placed_mask(cur.x, cur.y)
			for di in range(4):
				if m & BITS[di] == 0:
					continue
				var nb: Vector2i = cur + DIRS[di]
				if nb.x < 0 or nb.x >= cols or nb.y < 0 or nb.y >= rows:
					continue
				if seen.has(nb) or rocks.has(nb):
					continue
				if placed_mask(nb.x, nb.y) & BITS[(di + 2) % 4] == 0:
					continue
				seen[nb] = true
				queue.append(nb)
	state = 1
	sluice_t = 0.0
	revealed = 0
	msg = "The sluice opens..."
	ctx.sfx("power")

func _update_watered() -> void:
	var wet: Dictionary = {}
	for i in range(mini(revealed, flow_order.size())):
		wet[flow_order[i]] = true
	for fi in range(field_cells.size()):
		var cell: Vector2i = field_cells[fi]
		field_watered[fi] = wet.has(cell) and (placed_mask(cell.x, cell.y) & BITS[field_dirs[fi]]) != 0

func _all_watered() -> bool:
	for w in field_watered:
		if not w:
			return false
	return field_watered.size() > 0

func _finish_flow() -> void:
	_update_watered()
	if _all_watered():
		var saved := 0
		for t in range(4):
			saved += inv[t]
		last_bonus = 300 + level * 50 + saved * 40 + attempts * 30
		ctx.add_score(last_bonus)
		ctx.sfx("win")
		state = 2
		state_t = 1.6
		msg = "Valley watered! +%d (pieces saved: %d)" % [last_bonus, saved]
	elif attempts <= 0:
		ctx.sfx("lose")
		state = 3
		state_t = 1.8
		msg = "Out of sluice tries - the valley resets."
	else:
		ctx.sfx("bad")
		state = 0
		var wet := 0
		var dry_side := "right"
		for fi in range(field_cells.size()):
			if field_watered[fi]:
				wet += 1
			else:
				dry_side = SIDE_NAMES[field_dirs[fi]]
		msg = "%d/%d fields watered. Dry field: %s. Check for gaps and turned ends!" % [wet, field_cells.size(), dry_side]

func process_game(delta: float) -> void:
	super.process_game(delta)
	if state == 1:
		sluice_t += delta
		revealed = mini(flow_order.size(), int(sluice_t / 0.14) + 1)
		_update_watered()
		if sluice_t > flow_order.size() * 0.14 + 0.55:
			revealed = flow_order.size()
			_finish_flow()
	elif state == 2:
		state_t -= delta
		if state_t <= 0.0:
			level += 1
			if level > 12:
				ctx.end_game(true, "MASTER OF WATERS!")
			else:
				_load_level()
	elif state == 3:
		state_t -= delta
		if state_t <= 0.0:
			_load_level()

# --- layout (1280x720) ---
func origin() -> Vector2:
	return Vector2(150, 180)

func cell_size() -> float:
	return 100.0

func palette_rect(t: int) -> Rect2:
	return Rect2(960 + (t % 2) * 145, 180 + (t / 2) * 116, 135, 104)

func remove_rect() -> Rect2:
	return Rect2(960, 416, 280, 62)

func sluice_rect() -> Rect2:
	return Rect2(960, 490, 280, 88)

func handle_input(event: InputEvent) -> void:
	if not is_press(event) or state != 0:
		return
	var p := press_pos(event)
	for t in range(4):
		if palette_rect(t).has_point(p):
			selected = t
			remove_mode = false
			ctx.sfx("ui")
			return
	if remove_rect().has_point(p):
		remove_mode = not remove_mode
		ctx.sfx("ui")
		return
	if sluice_rect().has_point(p):
		open_sluice()
		return
	var o := origin()
	var cs := cell_size()
	var c := int(floor((p.x - o.x) / cs))
	var r := int(floor((p.y - o.y) / cs))
	if c < 0 or c >= cols or r < 0 or r >= rows:
		return
	if rocks.has(Vector2i(c, r)):
		ctx.sfx("bad", 0.8)
		msg = "Solid rock - build around it."
		return
	if ptype[r][c] >= 0:
		if remove_mode:
			inv[ptype[r][c]] += 1
			ptype[r][c] = -1
			prot[r][c] = 0
			_clear_flow()
			ctx.sfx("pop")
		else:
			prot[r][c] = (prot[r][c] + 1) % 4
			_clear_flow()
			ctx.sfx("tap", rng.randf_range(0.95, 1.1))
		return
	if remove_mode:
		return
	if inv[selected] <= 0:
		ctx.sfx("bad", 0.8)
		msg = "No %s pieces left!" % NAMES[selected]
		return
	if place_piece(c, r, selected, 0):
		ctx.sfx("tap", rng.randf_range(0.9, 1.05))
		if inv[selected] <= 0:
			for t in range(4):
				if inv[t] > 0:
					selected = t
					break

func smoke_exercise() -> Dictionary:
	# place the exact solution from inventory, open the sluice, verify flow
	var placed := 0
	for r in range(rows):
		for c in range(cols):
			var m: int = solution[r][c]
			if m == 0:
				continue
			var t := _type_of(m)
			var turns := 0
			for k in range(4):
				if _rot_mask(BASE[t], k) == m:
					turns = k
			if place_piece(c, r, t, turns):
				placed += 1
	open_sluice()
	var steps := 0
	while state == 1 and steps < 200:
		process_game(0.1)
		steps += 1
	var ok := state == 2 and _all_watered() and placed > 0
	return {"ok": ok, "placed": placed, "fields": field_cells.size(),
		"level": level, "score": ctx.score}

# --- drawing ---
func _draw_channel(center: Vector2, m: int, cs: float, lit: bool) -> void:
	var stone := Color(0.72, 0.62, 0.48)
	var inner := Color(0.30, 0.78, 1.0) if lit else Color(0.88, 0.80, 0.64)
	for di in range(4):
		if m & BITS[di]:
			var d: Vector2i = DIRS[di]
			var end := center + Vector2(d.x, d.y) * cs * 0.5
			draw_line(center, end, Color(0.45, 0.36, 0.26), cs * 0.46, true)
			draw_line(center, end, stone, cs * 0.38, true)
			draw_line(center, end, inner, cs * 0.24, true)
			if lit:
				draw_line(center, end, Color(1, 1, 1, 0.45), cs * 0.09, true)
	circ(center, cs * 0.21, Color(0.45, 0.36, 0.26))
	circ(center, cs * 0.17, stone)
	circ(center, cs * 0.11, inner)

func _field_rect(fi: int) -> Rect2:
	var cell: Vector2i = field_cells[fi]
	var o := origin()
	var cs := cell_size()
	var cx := o.x + (cell.x + 0.5) * cs
	var cy := o.y + (cell.y + 0.5) * cs
	if field_dirs[fi] == 0:
		return Rect2(cx - 42, o.y - 76, 84, 68)
	if field_dirs[fi] == 2:
		return Rect2(cx - 42, o.y + rows * cs + 8, 84, 64)
	return Rect2(o.x + cols * cs + 8, cy - 36, 84, 72)

func _draw_field(fi: int) -> void:
	var rect := _field_rect(fi)
	var wet: bool = field_watered[fi]
	rr(rect, Color(0.24, 0.62, 0.28) if wet else Color(0.62, 0.55, 0.30), 12)
	for i in range(4):
		var yy := rect.position.y + 12.0 + i * (rect.size.y - 20.0) / 3.0
		draw_line(Vector2(rect.position.x + 8, yy), Vector2(rect.end.x - 8, yy),
			Color(0.16, 0.45, 0.20) if wet else Color(0.48, 0.42, 0.22), 5.0, true)
		for k in range(5):
			var xx := rect.position.x + 14.0 + k * (rect.size.x - 28.0) / 4.0
			draw_line(Vector2(xx, yy), Vector2(xx - 4, yy - 9),
				Color(0.45, 0.90, 0.40) if wet else Color(0.75, 0.68, 0.38), 3.0, true)
	if wet:
		rr(Rect2(rect.position, Vector2(rect.size.x, 16)), Color(0.30, 0.78, 1.0, 0.75), 8)
		star(rect.get_center() + Vector2(0, -6 + sin(time * 4.0 + fi) * 3.0), 15, Color(1.0, 0.88, 0.35))
	else:
		txt("FIELD", rect.get_center().x, rect.get_center().y + 8, 20, Color(1, 1, 1, 0.85), 84)

func _draw() -> void:
	grad_bg(Color(0.98, 0.82, 0.55), Color(0.92, 0.66, 0.40))
	if ptype.is_empty():
		txt("ANCIENT AQUEDUCT", W * 0.5, H * 0.5, 56, Color(0.40, 0.26, 0.12))
		return
	var o := origin()
	var cs := cell_size()
	# distant hills + sun
	circ(Vector2(90, top_pad + 34), 34, Color(1.0, 0.88, 0.42))
	for i in range(6):
		var hx := 120.0 + i * 210.0
		draw_colored_polygon(PackedVector2Array([Vector2(hx - 130, o.y - 6),
			Vector2(hx, o.y - 62 - (i % 3) * 14), Vector2(hx + 130, o.y - 6)]),
			Color(0.80, 0.60, 0.38, 0.55))
	# spring on the left
	var spring_c := Vector2(72, o.y + (src_row + 0.5) * cs)
	rr(Rect2(16, spring_c.y - 52, 112, 104), Color(0.55, 0.46, 0.36), 16)
	circ(spring_c, 40, Color(0.25, 0.75, 1.0))
	circ(spring_c + Vector2(-12, -12), 15, Color(0.65, 0.92, 1.0))
	draw_arc(spring_c, 28.0 + sin(time * 3.0) * 4.0, 0, TAU, 36, Color(1, 1, 1, 0.6), 3.0, true)
	txt("SPRING", 72, spring_c.y + 80, 22, Color(0.35, 0.22, 0.10), 120)
	draw_line(Vector2(126, spring_c.y), Vector2(o.x, spring_c.y), Color(0.45, 0.36, 0.26), 30.0, true)
	draw_line(Vector2(126, spring_c.y), Vector2(o.x, spring_c.y), Color(0.30, 0.78, 1.0), 16.0, true)
	# fields
	for fi in range(field_cells.size()):
		_draw_field(fi)
	# grid
	var wet_set: Dictionary = {}
	for i in range(mini(revealed, flow_order.size())):
		wet_set[flow_order[i]] = true
	for r in range(rows):
		for c in range(cols):
			var rect := Rect2(o + Vector2(c * cs + 3, r * cs + 3), Vector2(cs - 6, cs - 6))
			var cell := Vector2i(c, r)
			if rocks.has(cell):
				rr(rect, Color(0.78, 0.62, 0.42), 14)
				var ctr := rect.get_center()
				draw_colored_polygon(PackedVector2Array([
					ctr + Vector2(-34, 30), ctr + Vector2(-26, -18), ctr + Vector2(-4, -36),
					ctr + Vector2(26, -24), ctr + Vector2(36, 14), ctr + Vector2(18, 32)]),
					Color(0.45, 0.44, 0.48))
				draw_colored_polygon(PackedVector2Array([
					ctr + Vector2(-26, -18), ctr + Vector2(-4, -36), ctr + Vector2(8, -6),
					ctr + Vector2(-12, 8)]), Color(0.62, 0.61, 0.66))
			elif ptype[r][c] >= 0:
				rr(rect, Color(0.82, 0.70, 0.50), 14)
				_draw_channel(rect.get_center(), placed_mask(c, r), cs, wet_set.has(cell))
			else:
				rr(rect, Color(0.90, 0.76, 0.52) if (r + c) % 2 == 0 else Color(0.87, 0.72, 0.48), 14)
				draw_rect(rect.grow(-7), Color(0.65, 0.50, 0.32, 0.5), false, 3.0)
	# right panel
	txt("PIECES", 1100, 162, 30, Color(0.35, 0.22, 0.10), 280)
	for t in range(4):
		var rect := palette_rect(t)
		var is_sel := selected == t and not remove_mode
		rr(rect, Color(1.0, 0.95, 0.80) if is_sel else Color(0.96, 0.86, 0.66), 16)
		if is_sel:
			draw_rect(rect.grow(-3), Color(0.20, 0.65, 0.95), false, 5.0)
		_draw_channel(rect.position + Vector2(40, 52), BASE[t], 66.0, false)
		txt(NAMES[t], rect.position.x + 96, rect.position.y + 42, 19, Color(0.35, 0.22, 0.10), 80)
		txt("x %d" % inv[t], rect.position.x + 96, rect.position.y + 78, 30,
			Color(0.20, 0.55, 0.25) if inv[t] > 0 else Color(0.75, 0.30, 0.25), 80)
	var rrect := remove_rect()
	rr(rrect, Color(0.85, 0.32, 0.26) if remove_mode else Color(0.62, 0.52, 0.42), 16)
	txt("REMOVING - TAP A PIECE" if remove_mode else "REMOVE", rrect.get_center().x,
		rrect.get_center().y + 11, 28, Color.WHITE, 280)
	var srect := sluice_rect()
	rr(srect, Color(0.20, 0.62, 0.32) if state == 0 else Color(0.45, 0.60, 0.48), 18)
	txt("OPEN SLUICE", srect.get_center().x, srect.get_center().y + 2, 36, Color.WHITE, 280)
	txt("TRIES LEFT %d" % maxi(attempts, 0), srect.get_center().x, srect.get_center().y + 36, 24,
		Color(1, 1, 1, 0.9), 280)
	txt("Unused pieces = bonus", 1100, 626, 22, Color(0.40, 0.28, 0.14), 280)
	# message + banners
	rr(Rect2(150, 656, 700, 48), Color(0.40, 0.28, 0.14, 0.85), 14)
	txt(msg, 500, 688, 24, Color.WHITE, 690)
	if state == 2:
		txt("VALLEY WATERED! +%d" % last_bonus, 500, o.y - 22, 42, Color(0.16, 0.55, 0.25), 700)
	elif state == 3:
		txt("THE VALLEY RESETS...", 500, o.y - 22, 40, Color(0.75, 0.30, 0.20), 700)

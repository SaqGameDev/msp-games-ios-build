extends "res://scripts/game_base.gd"
## Clockwork Courier — draw a delivery route through a clockwork city.
## Landscape 1280x720. Drag cell-to-cell from the depot through every door
## within the battery budget, then tap GO. Patrol bots restart their fixed
## patrols the moment you launch and step in sync with the courier: sharing
## a cell with one at the same tick means caught. 10 districts, 3 lives.
## District generation runs a BFS over (cell, doors, patrol phase) so a
## patrol-safe route always exists and the battery is priced from it.

const COLS := 8
const ROWS := 5
const STEP := 0.38  # seconds per cell, courier and patrols alike
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var district: int = 1
var lives: int = 3
var depot: Vector2i = Vector2i(0, 2)
var doors: Array = []          # Vector2i cells to deliver to
var blocked: Dictionary = {}   # Vector2i -> true (buildings)
var patrols: Array = []        # each an Array of Vector2i, ping-ponged
var battery: int = 20
var solution: Array = []       # BFS-proven patrol-safe route (for smoke)
var path: Array = [Vector2i(0, 2)]
var delivered: Dictionary = {}
var state: String = "plan"     # plan / run / caught / complete
var state_t: float = 0.0
var run_tick: int = 0
var run_t: float = 0.0
var preview_t: float = 0.0
var msg: String = "Draw your route!"
var msg_t: float = 0.0
var ended: bool = false
var particles: Array = []

func meta() -> Dictionary:
	return {"title": "Clockwork Courier", "tagline": "Plan the route. Dodge the patrols.",
		"howto": ["Drag from the depot through every door, cell by cell.",
			"Backtrack to undo, or tap CLEAR. Watch the battery!",
			"Tap GO: patrol bots restart and step with you.",
			"Share a cell with a bot and you are caught. Clear 10 districts!"],
		"bg": Color(0.07, 0.10, 0.18), "accent": Color(1.0, 0.78, 0.30),
		"accent2": Color(0.40, 0.90, 1.0)}

func start_game() -> void:
	district = 1
	lives = 3
	ended = false
	particles.clear()
	_load_district()

func _hud() -> void:
	ctx.set_hud("DISTRICT %d/10   LIVES %d" % [district, lives])

func cell_size() -> float:
	return 102.0

func origin() -> Vector2:
	return Vector2(36, top_pad + 22)

func cell_center(cell: Vector2i) -> Vector2:
	var cs := cell_size()
	return origin() + Vector2((cell.x + 0.5) * cs, (cell.y + 0.5) * cs)

func go_rect() -> Rect2:
	return Rect2(912, top_pad + 378, 304, 92)

func clear_rect() -> Rect2:
	return Rect2(912, top_pad + 486, 146, 72)

func undo_rect() -> Rect2:
	return Rect2(1070, top_pad + 486, 146, 72)

# ---------- district generation ----------

func _load_district() -> void:
	var door_count := mini(4 + (district - 1) / 2, 7)
	var block_count := mini(3 + district / 2, 7)
	var patrol_count := mini(1 + (district - 1) / 3, 3)
	var slack := maxi(3, 9 - district)
	solution = []
	for attempt in range(48):
		depot = Vector2i(0, rng.randi_range(0, ROWS - 1))
		doors = []
		var guard := 0
		while doors.size() < door_count and guard < 300:
			guard += 1
			var c := Vector2i(rng.randi_range(2, COLS - 1), rng.randi_range(0, ROWS - 1))
			if c != depot and not doors.has(c) and _manhattan(c, depot) >= 3:
				doors.append(c)
		blocked = {}
		guard = 0
		while blocked.size() < block_count and guard < 300:
			guard += 1
			var c := Vector2i(rng.randi_range(1, COLS - 1), rng.randi_range(0, ROWS - 1))
			if c != depot and not doors.has(c) and not blocked.has(c):
				blocked[c] = true
		patrols = []
		for pi in range(patrol_count):
			var route := _make_patrol()
			if route.size() >= 2:
				patrols.append(route)
		solution = _solve()
		if solution.size() > 1:
			break
	if solution.size() <= 1:
		# guaranteed fallback: open streets, no patrols
		depot = Vector2i(0, 2)
		blocked = {}
		patrols = []
		solution = _solve()
	battery = (solution.size() - 1) + slack
	path = [depot]
	delivered = {}
	state = "plan"
	preview_t = 0.0
	msg = "Draw your route!"
	msg_t = 2.5
	_hud()

func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

func _make_patrol() -> Array:
	for attempt in range(48):
		var start := Vector2i(rng.randi_range(1, COLS - 1), rng.randi_range(0, ROWS - 1))
		var dir: Vector2i = DIRS[rng.randi_range(0, 3)]
		var length := rng.randi_range(3, 5)
		var route: Array = []
		var ok := true
		for k in range(length):
			var c := start + dir * k
			if c.x < 0 or c.x >= COLS or c.y < 0 or c.y >= ROWS \
					or blocked.has(c) or c == depot or doors.has(c):
				ok = false
				break
			route.append(c)
		if ok:
			return route
	return []

func patrol_pos(route: Array, tick: int) -> Vector2i:
	if route.size() <= 1:
		return route[0]
	var period: int = 2 * (route.size() - 1)
	var k := tick % period
	var idx := k if k < route.size() else period - k
	return route[idx]

func _phase_period() -> int:
	var p := 1
	for route in patrols:
		if route.size() > 1:
			var period: int = 2 * (route.size() - 1)
			p = p * period / _gcd(p, period)
	return mini(p, 120)

func _gcd(a: int, b: int) -> int:
	while b != 0:
		var t := a % b
		a = b
		b = t
	return maxi(a, 1)

func _solve() -> Array:
	# BFS over (cell, delivered-mask, patrol phase); returns a shortest
	# patrol-safe route from the depot through every door, or [].
	var door_bit: Dictionary = {}
	for i in range(doors.size()):
		door_bit[doors[i]] = 1 << i
	var full := (1 << doors.size()) - 1
	var period: int = _phase_period()
	var start_key := "%d,%d,%d,%d" % [depot.x, depot.y, 0, 0]
	var parent: Dictionary = {start_key: ""}
	var cell_of: Dictionary = {start_key: depot}
	var queue: Array = [[depot, 0, 0]]  # cell, mask, tick
	var head := 0
	while head < queue.size():
		var item: Array = queue[head]
		head += 1
		var cell: Vector2i = item[0]
		var mask: int = item[1]
		var tick: int = item[2]
		var key := "%d,%d,%d,%d" % [cell.x, cell.y, mask, tick % period]
		if mask == full and tick > 0:
			var route: Array = []
			var k := key
			while k != "":
				route.push_front(cell_of[k])
				k = parent[k]
			return route
		if tick >= 64:
			continue
		for dir in DIRS:
			var nb: Vector2i = cell + dir
			if nb.x < 0 or nb.x >= COLS or nb.y < 0 or nb.y >= ROWS:
				continue
			if blocked.has(nb):
				continue
			var ntick := tick + 1
			var caught := false
			for route in patrols:
				if patrol_pos(route, ntick) == nb:
					caught = true
					break
			if caught:
				continue
			var nmask := mask
			if door_bit.has(nb):
				nmask |= int(door_bit[nb])
			var nkey := "%d,%d,%d,%d" % [nb.x, nb.y, nmask, ntick % period]
			if parent.has(nkey):
				continue
			parent[nkey] = key
			cell_of[nkey] = nb
			queue.append([nb, nmask, ntick])
	return []

# ---------- planning ----------

func route_steps() -> int:
	return maxi(path.size() - 1, 0)

func doors_covered() -> int:
	var n := 0
	for d in doors:
		if path.has(d):
			n += 1
	return n

func route_ready() -> bool:
	return doors_covered() == doors.size() and route_steps() <= battery

func _path_step(cell: Vector2i) -> void:
	if path.is_empty() or cell == path[path.size() - 1]:
		return
	if path.size() >= 2 and cell == path[path.size() - 2]:
		path.pop_back()  # backtracking undoes the last step
		ctx.sfx("tap", 0.8)
		return
	if _manhattan(cell, path[path.size() - 1]) != 1:
		return
	if blocked.has(cell):
		return
	path.append(cell)
	ctx.sfx("tap", rng.randf_range(1.0, 1.25))
	if doors.has(cell):
		ctx.sfx("pop", 1.3)

func _extend_to(target: Vector2i) -> void:
	# Forgiving drag: walk cell-by-cell toward the finger, even on fast swipes.
	var guard := 0
	while guard < 16 and not path.is_empty() and path[path.size() - 1] != target:
		guard += 1
		var last: Vector2i = path[path.size() - 1]
		var dx := target.x - last.x
		var dy := target.y - last.y
		var step := Vector2i(_signi(dx), 0) if absi(dx) >= absi(dy) else Vector2i(0, _signi(dy))
		var cand: Vector2i = last + step
		if blocked.has(cand):
			var alt := Vector2i(0, _signi(dy)) if step.x != 0 else Vector2i(_signi(dx), 0)
			if alt == Vector2i.ZERO or blocked.has(last + alt):
				break
			cand = last + alt
		var before := path.size()
		_path_step(cand)
		if path.size() == before:
			break

func _signi(v: int) -> int:
	return 1 if v > 0 else (-1 if v < 0 else 0)

func clear_path() -> void:
	if state != "plan":
		return
	path = [depot]
	msg = "Route cleared."
	msg_t = 1.2
	ctx.sfx("ui")

func undo_step() -> void:
	if state != "plan" or path.size() <= 1:
		return
	path.pop_back()
	ctx.sfx("tap", 0.8)

# ---------- running ----------

func start_run() -> void:
	if state != "plan" or ended:
		return
	if doors_covered() < doors.size():
		msg = "Cover every door first!"
		msg_t = 1.6
		ctx.sfx("bad")
		return
	if route_steps() > battery:
		msg = "Over battery! Shorten it."
		msg_t = 1.6
		ctx.sfx("bad")
		return
	state = "run"
	run_tick = 0
	run_t = 0.0
	delivered = {}
	msg = "Delivering..."
	msg_t = 1.0
	ctx.sfx("power")

func _advance_tick() -> void:
	run_tick += 1
	var cell: Vector2i = path[run_tick]
	for route in patrols:
		if patrol_pos(route, run_tick) == cell:
			_caught()
			return
	if doors.has(cell) and not delivered.has(cell):
		delivered[cell] = true
		ctx.add_score(100)
		ctx.sfx("coin", 1.1)
		_burst(cell_center(cell), Color(0.45, 0.95, 0.65), 12)
	if run_tick >= path.size() - 1:
		_complete_district()

func _caught() -> void:
	lives -= 1
	state = "caught"
	state_t = 1.3
	msg = "Caught by a patrol bot!"
	msg_t = 1.3
	ctx.sfx("hurt")
	_burst(cell_center(path[run_tick]), Color(0.95, 0.40, 0.35), 20)
	_hud()

func _complete_district() -> void:
	var bonus := 100 + district * 40 + (battery - route_steps()) * 15
	ctx.add_score(bonus)
	state = "complete"
	state_t = 1.25
	msg = "District done! +%d" % bonus
	msg_t = 1.25
	ctx.sfx("win")
	_burst(cell_center(path[path.size() - 1]), Color(1.0, 0.85, 0.35), 26)

func _burst(at: Vector2, color: Color, n: int) -> void:
	for k in range(n):
		particles.append({"pos": at, "vel": Vector2(rng.randf_range(-170, 170),
			rng.randf_range(-230, 30)), "life": rng.randf_range(0.4, 0.8),
			"color": color, "r": rng.randf_range(4.0, 8.0)})

func process_game(delta: float) -> void:
	super.process_game(delta)
	msg_t = maxf(0.0, msg_t - delta)
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p.life -= delta
		p.vel.y += 560.0 * delta
		p.pos += p.vel * delta
		if p.life <= 0.0:
			particles.remove_at(i)
	if state == "plan":
		preview_t += delta
	elif state == "run":
		run_t += delta
		while run_t >= STEP and state == "run":
			run_t -= STEP
			_advance_tick()
	elif (state == "caught" or state == "complete") and not ended:
		state_t -= delta
		if state_t <= 0.0:
			if lives <= 0:
				ended = true
				ctx.end_game(false, "COURIER CAPTURED")
			elif state == "complete" and district >= 10:
				ended = true
				ctx.end_game(true, "MASTER COURIER!")
			elif state == "complete":
				district += 1
				_load_district()
			else:
				path = [depot]
				delivered = {}
				state = "plan"
				preview_t = 0.0
				msg = "Re-plan your route!"
				msg_t = 1.8

func handle_input(event: InputEvent) -> void:
	if state != "plan":
		return
	if is_press(event):
		var p := press_pos(event)
		if go_rect().has_point(p):
			start_run()
			return
		if clear_rect().has_point(p):
			clear_path()
			return
		if undo_rect().has_point(p):
			undo_step()
			return
		var cell := _cell_at(p)
		if cell.x >= 0:
			_extend_to(cell)
	elif event is InputEventScreenDrag:
		var cell := _cell_at(press_pos(event))
		if cell.x >= 0:
			_extend_to(cell)

func _cell_at(p: Vector2) -> Vector2i:
	var cs := cell_size()
	var o := origin()
	var c := int(floor((p.x - o.x) / cs))
	var r := int(floor((p.y - o.y) / cs))
	if c < 0 or c >= COLS or r < 0 or r >= ROWS:
		return Vector2i(-1, -1)
	return Vector2i(c, r)

func smoke_exercise() -> Dictionary:
	start_game()
	# the BFS solution is a proven patrol-safe route within battery
	var route_ok := solution.size() > 1 and (solution.size() - 1) <= battery
	path = solution.duplicate()
	start_run()
	var launched := state == "run"
	for i in range(700):
		process_game(0.05)
		if district >= 2 or lives < 3:
			break
	return {"ok": route_ok and launched and district >= 2 and lives == 3,
		"district": district, "lives": lives, "score": ctx.score,
		"route": solution.size() - 1, "battery": battery}

# ---------- drawing ----------

func _draw() -> void:
	grad_bg(Color(0.09, 0.13, 0.24), Color(0.05, 0.07, 0.14))
	_draw_grid()
	_draw_patrol_routes()
	_draw_path()
	_draw_depot()
	for d in doors:
		_draw_house(d)
	_draw_patrols()
	_draw_courier()
	_draw_panel()
	txt("Drag from the depot through every door - backtrack to undo",
		origin().x + COLS * cell_size() * 0.5, H - 30, 27, Color(1, 1, 1, 0.6), 820)
	for p in particles:
		circ(p.pos, p.r, Color(p.color, clampf(p.life * 1.6, 0.0, 1.0)))

func _draw_grid() -> void:
	var cs := cell_size()
	var o := origin()
	for r in range(ROWS):
		for c in range(COLS):
			var cell := Vector2i(c, r)
			var rect := Rect2(o + Vector2(c * cs + 3, r * cs + 3), Vector2(cs - 6, cs - 6))
			if blocked.has(cell):
				rr(rect, Color(0.16, 0.18, 0.28), 12)
				rr(Rect2(rect.position + Vector2(10, 8), Vector2(cs - 26, 16)),
					Color(0.24, 0.27, 0.40), 6)
				for wy in range(2):
					for wx in range(3):
						var lit := (c * 7 + r * 3 + wx + wy * 2) % 3 != 0
						rr(Rect2(rect.position + Vector2(16 + wx * 26, 36 + wy * 28),
							Vector2(16, 18)),
							Color(1.0, 0.85, 0.45, 0.9) if lit else Color(0.25, 0.30, 0.45), 3)
			else:
				rr(rect, Color(0.13, 0.20, 0.33) if (r + c) % 2 == 0
					else Color(0.11, 0.18, 0.30), 12)
				circ(rect.get_center(), 4, Color(1, 1, 1, 0.16))

func _draw_patrol_routes() -> void:
	for route in patrols:
		for i in range(route.size()):
			var c := cell_center(route[i])
			ring(c, 13, Color(0.95, 0.45, 0.40, 0.55), 3.5)
			if i + 1 < route.size():
				var n := cell_center(route[i + 1])
				draw_line(c, n, Color(0.95, 0.45, 0.40, 0.30), 5.0, true)

func _draw_path() -> void:
	if path.size() < 2:
		ring(cell_center(depot), 30.0 + sin(time * 5.0) * 5.0,
			Color(1.0, 0.85, 0.40, 0.8), 5.0)
		return
	var over := route_steps() > battery
	var col := Color(0.95, 0.40, 0.35) if over else Color(1.0, 0.80, 0.30)
	var pts := PackedVector2Array()
	for cell in path:
		pts.append(cell_center(cell))
	draw_polyline(pts, Color(col, 0.35), 26.0, true)
	draw_polyline(pts, col, 11.0, true)
	for cell in path:
		circ(cell_center(cell), 9, col)
	ring(cell_center(path[path.size() - 1]), 20.0 + sin(time * 6.0) * 4.0,
		Color.WHITE, 4.0)

func _draw_depot() -> void:
	var c := cell_center(depot)
	rr(Rect2(c - Vector2(38, 34), Vector2(76, 68)), Color(0.85, 0.60, 0.22), 12)
	ring(c + Vector2(0, -8), 17, Color(0.35, 0.24, 0.10), 8.0)
	for k in range(6):
		var a := time * 0.8 + k * TAU / 6.0
		draw_line(c + Vector2(0, -8), c + Vector2(cos(a), sin(a)) * 22.0 + Vector2(0, -8),
			Color(0.35, 0.24, 0.10), 6.0, true)
	txt("DEPOT", c.x, c.y + 30, 20, Color(0.30, 0.20, 0.06), 84)

func _draw_house(cell: Vector2i) -> void:
	var c := cell_center(cell)
	var done := delivered.has(cell)
	var planned := path.has(cell)
	rr(Rect2(c - Vector2(30, 8), Vector2(60, 44)),
		Color(0.45, 0.85, 0.60) if done else Color(0.92, 0.80, 0.62), 7)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-38, -6), c + Vector2(38, -6),
		c + Vector2(0, -40)]), Color(0.80, 0.35, 0.30))
	rr(Rect2(c + Vector2(-11, 6), Vector2(22, 30)), Color(0.40, 0.26, 0.16), 6)
	circ(c + Vector2(6, 22), 3, Color(1.0, 0.85, 0.40))
	if done:
		draw_line(c + Vector2(-16, -46), c + Vector2(-5, -34), Color(0.45, 0.95, 0.65), 7.0, true)
		draw_line(c + Vector2(-5, -34), c + Vector2(18, -58), Color(0.45, 0.95, 0.65), 7.0, true)
	elif planned:
		ring(c, 42, Color(1.0, 0.85, 0.40, 0.85), 4.0)
	else:
		ring(c, 42.0 + sin(time * 4.0 + cell.x) * 3.0, Color(1, 1, 1, 0.45), 3.5)

func _patrol_draw_pos(route: Array) -> Vector2:
	if state == "run" or state == "caught" or state == "complete":
		var a := cell_center(patrol_pos(route, run_tick))
		if state != "run":
			return a
		var b := cell_center(patrol_pos(route, run_tick + 1))
		return a.lerp(b, clampf(run_t / STEP, 0.0, 1.0))
	var tick_f := preview_t / 0.55
	var t0 := int(floor(tick_f))
	var a := cell_center(patrol_pos(route, t0))
	var b := cell_center(patrol_pos(route, t0 + 1))
	return a.lerp(b, tick_f - float(t0))

func _draw_patrols() -> void:
	for route in patrols:
		var c := _patrol_draw_pos(route)
		circ(c + Vector2(0, 26), 24, Color(0, 0, 0, 0.35))
		rr(Rect2(c - Vector2(27, 24), Vector2(54, 50)), Color(0.78, 0.30, 0.32), 16)
		rr(Rect2(c - Vector2(27, 24), Vector2(54, 16)), Color(0.55, 0.20, 0.24), 8)
		draw_line(c + Vector2(0, -24), c + Vector2(0, -40), Color(0.8, 0.8, 0.85), 4.0, true)
		circ(c + Vector2(0, -44), 6, Color(1.0, 0.35, 0.30) if sin(time * 8.0) > 0.0
			else Color(0.6, 0.25, 0.25))
		# single scanning eye
		circ(c + Vector2(0, -2), 13, Color.WHITE)
		circ(c + Vector2(sin(time * 3.0) * 5.0, -2), 6, Color(0.85, 0.20, 0.20))
		rr(Rect2(c + Vector2(-16, 12), Vector2(32, 8)), Color(0.35, 0.16, 0.18), 4)
		circ(c + Vector2(-18, 30), 9, Color(0.22, 0.22, 0.28))
		circ(c + Vector2(18, 30), 9, Color(0.22, 0.22, 0.28))

func _courier_pos() -> Vector2:
	if state == "plan":
		return cell_center(path[path.size() - 1])
	var a := cell_center(path[mini(run_tick, path.size() - 1)])
	if state != "run" or run_tick + 1 >= path.size():
		return a
	return a.lerp(cell_center(path[run_tick + 1]), clampf(run_t / STEP, 0.0, 1.0))

func _draw_courier() -> void:
	var c := _courier_pos()
	var bob := sin(time * 10.0) * 2.5 if state == "run" else 0.0
	c += Vector2(0, bob)
	circ(c + Vector2(0, 30), 25, Color(0, 0, 0, 0.35))
	rr(Rect2(c - Vector2(26, 22), Vector2(52, 48)), Color(0.30, 0.75, 0.85), 15)
	rr(Rect2(c - Vector2(26, -6), Vector2(52, 14)), Color(1.0, 0.78, 0.30), 6)
	# parcel on its back
	rr(Rect2(c + Vector2(-15, -46), Vector2(30, 26)), Color(0.85, 0.65, 0.40), 5)
	draw_line(c + Vector2(0, -46), c + Vector2(0, -20), Color(0.65, 0.45, 0.25), 4.0, true)
	# eyes + wind-up key
	circ(c + Vector2(-10, -8), 7, Color.WHITE)
	circ(c + Vector2(10, -8), 7, Color.WHITE)
	circ(c + Vector2(-10, -8), 3.5, Color(0.08, 0.10, 0.16))
	circ(c + Vector2(10, -8), 3.5, Color(0.08, 0.10, 0.16))
	var key_a := time * (6.0 if state == "run" else 1.5)
	draw_line(c + Vector2(26, 2), c + Vector2(40, 2), Color(0.85, 0.85, 0.90), 5.0, true)
	circ(c + Vector2(46, 2) + Vector2(cos(key_a), sin(key_a)) * 8.0, 7,
		Color(1.0, 0.85, 0.40))
	circ(c + Vector2(-17, 32), 10, Color(0.22, 0.22, 0.28))
	circ(c + Vector2(17, 32), 10, Color(0.22, 0.22, 0.28))
	if state == "caught":
		draw_line(c + Vector2(-30, -52), c + Vector2(30, 8), Color(0.95, 0.30, 0.30), 10.0, true)
		draw_line(c + Vector2(30, -52), c + Vector2(-30, 8), Color(0.95, 0.30, 0.30), 10.0, true)

func _draw_panel() -> void:
	var panel := Rect2(884, top_pad + 22, 360, 576)
	rr(panel, Color(0.09, 0.12, 0.22, 0.94), 24)
	rr_outline(panel, Color(1.0, 0.78, 0.30, 0.6), 24, 3)
	var px := panel.position.x
	txt("DISTRICT %d/10" % district, panel.get_center().x, panel.position.y + 52, 40,
		Color.WHITE, 340)
	for i in range(3):
		_heart(Vector2(px + 128 + i * 52, panel.position.y + 92), 17,
			Color(1.0, 0.40, 0.55) if i < lives else Color(1, 1, 1, 0.18))
	# battery
	txt_left("BATTERY", px + 28, panel.position.y + 150, 27, Color(1, 1, 1, 0.8))
	var steps := route_steps()
	var frac := clampf(1.0 - float(steps) / float(maxi(battery, 1)), 0.0, 1.0)
	var bar := Rect2(px + 28, panel.position.y + 164, 304, 30)
	rr(bar, Color(1, 1, 1, 0.14), 12)
	var bar_col := Color(0.45, 0.95, 0.60) if steps <= battery else Color(0.95, 0.40, 0.35)
	if frac < 0.25 and steps <= battery:
		bar_col = Color(1.0, 0.75, 0.30)
	rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), bar_col, 12)
	txt("ROUTE %d / %d steps" % [steps, battery], panel.get_center().x,
		panel.position.y + 232, 30, Color.WHITE, 340)
	txt("DOORS %d / %d" % [doors_covered(), doors.size()], panel.get_center().x,
		panel.position.y + 276, 30, Color(0.65, 0.95, 1.0), 340)
	if msg_t > 0.0:
		txt(msg, panel.get_center().x, panel.position.y + 332, 27,
			Color(1.0, 0.92, 0.70), 344)
	# buttons
	var gr := go_rect()
	var ready := state == "plan" and route_ready()
	rr(gr, Color(0.35, 0.85, 0.45) if ready else Color(0.30, 0.33, 0.42), 22)
	txt("GO!" if state == "plan" else "RUNNING...", gr.get_center().x,
		gr.get_center().y + 16, 46, Color(0.06, 0.16, 0.08) if ready else Color(0.75, 0.78, 0.85), 304)
	var cr := clear_rect()
	rr(cr, Color(0.85, 0.42, 0.38) if state == "plan" else Color(0.30, 0.33, 0.42), 18)
	txt("CLEAR", cr.get_center().x, cr.get_center().y + 12, 32, Color.WHITE, 146)
	var ur := undo_rect()
	rr(ur, Color(0.35, 0.50, 0.85) if state == "plan" else Color(0.30, 0.33, 0.42), 18)
	txt("UNDO", ur.get_center().x, ur.get_center().y + 12, 32, Color.WHITE, 146)

func _heart(c: Vector2, r: float, color: Color) -> void:
	circ(c + Vector2(-r * 0.45, -r * 0.25), r * 0.55, color)
	circ(c + Vector2(r * 0.45, -r * 0.25), r * 0.55, color)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.95, -r * 0.05),
		c + Vector2(r * 0.95, -r * 0.05), c + Vector2(0, r * 1.05)]), color)

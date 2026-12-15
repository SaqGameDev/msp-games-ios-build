extends "res://scripts/game_base.gd"
## Crystal Cave Cartographer — portrait 720x1280. Explore a dark maze by
## torchlight: nearby caves are lit, visited ones stay dimly mapped.
## Grab the gems and reach the exit before your torch steps run out. 5 caves.

var cave: int = 1
var phase: String = "play"      # play | done
var phase_t: float = 0.0
var grid_w: int = 11
var grid_h: int = 13
var walls: Dictionary = {}      # "x,y" -> true
var visited: Dictionary = {}    # "x,y" -> true (mapped)
var gems: Array = []            # Vector2i, uncollected
var gem_total: int = 0
var gems_got: int = 0
var player: Vector2i = Vector2i(1, 1)
var player_draw: Vector2 = Vector2.ZERO
var exit_cell: Vector2i = Vector2i(9, 11)
var torch: int = 60
var torch_max: int = 60
var steps_taken: int = 0
var facing: int = 1
var bump_t: float = 0.0
var sparkles: Array = []        # {pos, t}
var embers: Array = []          # {pos, vel, t}
var msg: String = ""
var msg_t: float = 0.0

func meta() -> Dictionary:
	return {"title": "Crystal Cave Cartographer", "tagline": "Map the dark. Mind the torch.",
		"howto": ["Tap a neighbouring tile or use the arrows to move.",
			"Your torch lights nearby tiles; visited ones stay mapped.",
			"Gems give score and +4 torch steps each.",
			"Reach the glowing exit in 5 caves before the torch dies."],
		"bg": Color(0.05, 0.05, 0.14), "accent": Color(0.55, 0.95, 0.90), "accent2": Color(1.0, 0.78, 0.38)}

func start_game() -> void:
	cave = 1
	_load_cave()

func _cave_cells() -> Vector2i:
	# maze cell counts per cave (tile grid is 2n+1)
	var sizes := [Vector2i(5, 6), Vector2i(6, 7), Vector2i(6, 8), Vector2i(7, 8), Vector2i(7, 9)]
	return sizes[cave - 1]

func _key(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]

func _load_cave() -> void:
	phase = "play"
	phase_t = 0.0
	steps_taken = 0
	gems_got = 0
	sparkles = []
	embers = []
	bump_t = 0.0
	var cells := _cave_cells()
	grid_w = cells.x * 2 + 1
	grid_h = cells.y * 2 + 1
	var lrng := RandomNumberGenerator.new()
	lrng.seed = 6100 + cave * 7919
	# --- maze: iterative recursive backtracker on the cell lattice ---
	walls = {}
	for y in range(grid_h):
		for x in range(grid_w):
			walls[_key(Vector2i(x, y))] = true
	var carved: Dictionary = {}
	var stack: Array = [Vector2i(0, 0)]
	carved["0,0"] = true
	walls.erase(_key(Vector2i(1, 1)))
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not stack.is_empty():
		var cur: Vector2i = stack[stack.size() - 1]
		var options: Array = []
		for d in dirs:
			var dd: Vector2i = d
			var nxt := cur + dd
			if nxt.x >= 0 and nxt.x < cells.x and nxt.y >= 0 and nxt.y < cells.y \
					and not carved.has(_key(nxt)):
				options.append(dd)
		if options.is_empty():
			stack.remove_at(stack.size() - 1)
			continue
		var step: Vector2i = options[lrng.randi_range(0, options.size() - 1)]
		var nxt2 := cur + step
		carved[_key(nxt2)] = true
		# carve the wall tile between, and the destination cell tile
		walls.erase(_key(Vector2i(cur.x * 2 + 1 + step.x, cur.y * 2 + 1 + step.y)))
		walls.erase(_key(Vector2i(nxt2.x * 2 + 1, nxt2.y * 2 + 1)))
		stack.append(nxt2)
	# knock out a few extra walls for loops (keeps it solvable, less dead-endy)
	for i in range(cave + 2):
		var wx := lrng.randi_range(1, grid_w - 2)
		var wy := lrng.randi_range(1, grid_h - 2)
		if (wx % 2 == 0) != (wy % 2 == 0):
			walls.erase(_key(Vector2i(wx, wy)))
	player = Vector2i(1, 1)
	exit_cell = Vector2i(grid_w - 2, grid_h - 2)
	# --- gems on carved cell tiles away from start/exit ---
	gems = []
	gem_total = 2 + cave
	var guard := 0
	while gems.size() < gem_total and guard < 400:
		guard += 1
		var gx := lrng.randi_range(0, cells.x - 1) * 2 + 1
		var gy := lrng.randi_range(0, cells.y - 1) * 2 + 1
		var gc := Vector2i(gx, gy)
		if gc == player or gc == exit_cell or gems.has(gc):
			continue
		if absi(gc.x - player.x) + absi(gc.y - player.y) < 6:
			continue
		gems.append(gc)
	gem_total = gems.size()
	# --- torch budget from the true shortest path, plus gem-hunting slack ---
	var dist := _bfs_dist(player, exit_cell)
	torch_max = dist + gem_total * 7 + maxi(26 - cave * 3, 10)
	torch = torch_max
	visited = {}
	_reveal_around(player)
	player_draw = cell_center(player)
	facing = 1
	msg = "Cave %d: find the exit! Torch: %d steps." % [cave, torch]
	msg_t = 3.2
	_update_hud()

func _update_hud() -> void:
	ctx.set_hud("CAVE %d/5   GEMS %d/%d   TORCH %d" % [cave, gems_got, gem_total, torch])

func _bfs_dist(from_c: Vector2i, to_c: Vector2i) -> int:
	var dist: Dictionary = {_key(from_c): 0}
	var frontier: Array = [from_c]
	var head := 0
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while head < frontier.size():
		var cur: Vector2i = frontier[head]
		head += 1
		if cur == to_c:
			return int(dist[_key(cur)])
		for d in dirs:
			var dd: Vector2i = d
			var nxt := cur + dd
			if nxt.x < 0 or nxt.y < 0 or nxt.x >= grid_w or nxt.y >= grid_h:
				continue
			if walls.has(_key(nxt)) or dist.has(_key(nxt)):
				continue
			dist[_key(nxt)] = int(dist[_key(cur)]) + 1
			frontier.append(nxt)
	return 40

func cell_px() -> float:
	return minf(656.0 / float(grid_w), 712.0 / float(grid_h))

func board_origin() -> Vector2:
	var px := cell_px()
	return Vector2(360.0 - grid_w * px * 0.5, 196.0)

func cell_center(c: Vector2i) -> Vector2:
	var px := cell_px()
	return board_origin() + Vector2((float(c.x) + 0.5) * px, (float(c.y) + 0.5) * px)

func _reveal_around(c: Vector2i) -> void:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if dx * dx + dy * dy > 5:
				continue
			var n := c + Vector2i(dx, dy)
			if n.x >= 0 and n.y >= 0 and n.x < grid_w and n.y < grid_h:
				visited[_key(n)] = true

func _is_wall(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= grid_w or c.y >= grid_h:
		return true
	return walls.has(_key(c))

func try_move(d: Vector2i) -> bool:
	if phase != "play":
		return false
	if d.x != 0:
		facing = d.x
	var target := player + d
	if _is_wall(target):
		bump_t = 0.3
		ctx.sfx("hit", 0.75)
		msg = "Solid rock that way."
		msg_t = 1.1
		return false
	player = target
	steps_taken += 1
	torch -= 1
	ctx.sfx("tap", 0.95)
	_reveal_around(player)
	# gem pickup
	if gems.has(player):
		gems.erase(player)
		gems_got += 1
		torch += 4
		ctx.add_score(150)
		ctx.sfx("coin")
		var p := cell_center(player)
		for i in range(8):
			sparkles.append({"pos": p + Vector2(rng.randf_range(-26, 26), rng.randf_range(-30, 6)), "t": 0.0})
		msg = "Gem! +150 and +4 torch steps."
		msg_t = 2.0
	_update_hud()
	if player == exit_cell:
		_cave_done()
	elif torch <= 0:
		ctx.set_hud("CAVE %d/5   GEMS %d/%d   TORCH 0" % [cave, gems_got, gem_total])
		ctx.end_game(false, "THE TORCH WENT OUT!")
	elif torch == 10:
		msg = "Torch is sputtering - hurry!"
		msg_t = 2.0
		ctx.sfx("bad")
	return true

func _cave_done() -> void:
	var bonus := 200 + torch * 8 + cave * 50
	ctx.add_score(bonus)
	ctx.sfx("win")
	phase = "done"
	phase_t = 1.9
	msg = "Cave %d mapped! Bonus +%d" % [cave, bonus]
	msg_t = 1.9
	# reveal the whole cave for the celebration
	for y in range(grid_h):
		for x in range(grid_w):
			visited[_key(Vector2i(x, y))] = true
	var p := cell_center(player)
	for i in range(14):
		sparkles.append({"pos": p + Vector2(rng.randf_range(-70, 70), rng.randf_range(-70, 20)), "t": 0.0})

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if bump_t > 0.0:
		bump_t -= delta
	player_draw = player_draw.lerp(cell_center(player), clampf(delta * 11.0, 0.0, 1.0))
	# torch embers
	if rng.randf() < 0.35:
		embers.append({"pos": player_draw + Vector2(facing * 20.0, -26),
			"vel": Vector2(rng.randf_range(-14, 14), rng.randf_range(-64, -34)), "t": 0.0})
	var kept_e: Array = []
	for e in embers:
		var d: Dictionary = e
		d["t"] = float(d.t) + delta
		var p: Vector2 = d.pos
		var v: Vector2 = d.vel
		d["pos"] = p + v * delta
		if float(d.t) < 0.8:
			kept_e.append(d)
	embers = kept_e
	var kept_s: Array = []
	for sp in sparkles:
		var d: Dictionary = sp
		d["t"] = float(d.t) + delta
		if float(d.t) < 0.9:
			kept_s.append(d)
	sparkles = kept_s
	if phase == "done":
		phase_t -= delta
		if phase_t <= 0.0:
			cave += 1
			if cave > 5:
				ctx.end_game(true, "MASTER CARTOGRAPHER!")
			else:
				_load_cave()

# --- input: tap adjacent tile, or the arrow pad ---
func pad_rect(i: int) -> Rect2:
	# LEFT UP DOWN RIGHT
	return Rect2(36 + i * 168, 1018, 152, 118)

func handle_input(event: InputEvent) -> void:
	if not is_press(event) or phase != "play":
		return
	var p := press_pos(event)
	var dirs := [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]
	for i in range(4):
		if pad_rect(i).has_point(p):
			try_move(dirs[i])
			return
	# tap a tile next to the explorer
	var px := cell_px()
	var origin := board_origin()
	var tx := int(floor((p.x - origin.x) / px))
	var ty := int(floor((p.y - origin.y) / px))
	var tapped := Vector2i(tx, ty)
	var delta := tapped - player
	if absi(delta.x) + absi(delta.y) == 1:
		try_move(delta)
	elif tapped == player:
		msg = "Tap a tile beside you to step there."
		msg_t = 1.6
		ctx.sfx("ui")

func smoke_exercise() -> Dictionary:
	# step into any open neighbouring tile and verify the move + torch cost
	var dirs := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
	var before := player
	var torch_before := torch
	for d in dirs:
		var dd: Vector2i = d
		if not _is_wall(player + dd):
			var moved := try_move(dd)
			var ok: bool = moved and player != before and torch < torch_before
			return {"ok": ok, "cave": cave, "torch": torch, "score": ctx.score}
	return {"ok": false}

# --- drawing ---
func _tile_hash(x: int, y: int) -> int:
	return absi(x * 73 + y * 149 + x * y * 31) % 5

func _draw_gem(p: Vector2, s: float, idx: int) -> void:
	var cols := [Color(0.45, 0.95, 0.90), Color(0.98, 0.55, 0.85), Color(0.65, 0.80, 1.0),
		Color(1.0, 0.85, 0.40), Color(0.70, 0.98, 0.60), Color(0.95, 0.60, 0.45)]
	var col: Color = cols[idx % cols.size()]
	var bob := sin(time * 2.6 + float(idx) * 1.9) * 3.0
	var c := p + Vector2(0, bob)
	circ(c, 24.0 * s, Color(col, 0.22))
	var pts := PackedVector2Array([c + Vector2(0, -22) * s, c + Vector2(15, -4) * s,
		c + Vector2(7, 18) * s, c + Vector2(-7, 18) * s, c + Vector2(-15, -4) * s])
	draw_colored_polygon(pts, col)
	draw_line(c + Vector2(-15, -4) * s, c + Vector2(15, -4) * s, Color(1, 1, 1, 0.8), 2.5, true)
	star(c + Vector2(-8, -14) * s, 7.0 * s, Color(1, 1, 1, 0.95))

func _draw_explorer() -> void:
	var p := player_draw
	if bump_t > 0.0:
		p.x += sin(time * 52.0) * 4.0 * bump_t
	var s := clampf(cell_px() / 56.0, 0.72, 1.05)
	# shadow, boots, coat
	draw_arc(p + Vector2(0, 26 * s), 20.0 * s, 0, PI, 18, Color(0, 0, 0, 0.4), 9.0 * s, true)
	rr(Rect2(p + Vector2(-15, 16) * s, Vector2(12, 12) * s), Color(0.32, 0.22, 0.14), 4)
	rr(Rect2(p + Vector2(3, 16) * s, Vector2(12, 12) * s), Color(0.32, 0.22, 0.14), 4)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-17, 20) * s, p + Vector2(-13, -12) * s,
		p + Vector2(13, -12) * s, p + Vector2(17, 20) * s]), Color(0.30, 0.62, 0.55))
	rr(Rect2(p + Vector2(-14, 4) * s, Vector2(28, 7) * s), Color(0.45, 0.32, 0.18), 3)
	# map scroll in the back hand
	draw_line(p + Vector2(-facing * 14, -6) * s, p + Vector2(-facing * 26, 8) * s,
		Color(0.30, 0.62, 0.55), 10.0 * s, true)
	rr(Rect2(p + Vector2(-facing * 34 - 7, 2) * s, Vector2(14, 20) * s), Color(0.96, 0.90, 0.74), 5)
	# head + hat
	circ(p + Vector2(0, -24) * s, 15.0 * s, Color(0.98, 0.80, 0.62))
	draw_arc(p + Vector2(0, -28) * s, 16.0 * s, PI, TAU, 20, Color(0.55, 0.38, 0.20), 12.0 * s, true)
	rr(Rect2(p + Vector2(-21, -31) * s, Vector2(42, 6) * s), Color(0.48, 0.33, 0.17), 3)
	circ(p + Vector2(facing * 6, -23) * s, 2.8 * s, Color(0.16, 0.12, 0.10))
	circ(p + Vector2(facing * 13, -18) * s, 4.5 * s, Color(1.0, 0.62, 0.58, 0.7))
	# torch arm + flame
	var hand := p + Vector2(facing * 24, -8) * s
	draw_line(p + Vector2(facing * 12, -8) * s, hand, Color(0.30, 0.62, 0.55), 10.0 * s, true)
	draw_line(hand, hand + Vector2(facing * 4, -20) * s, Color(0.45, 0.30, 0.16), 7.0 * s, true)
	var flame := hand + Vector2(facing * 4, -30) * s
	var flick := 1.0 + sin(time * 11.0) * 0.16 + sin(time * 23.0) * 0.08
	var low := clampf(float(torch) / 14.0, 0.45, 1.0)
	draw_colored_polygon(PackedVector2Array([flame + Vector2(0, -24) * s * flick * low,
		flame + Vector2(11, 4) * s, flame + Vector2(-11, 4) * s]), Color(1.0, 0.58, 0.22))
	draw_colored_polygon(PackedVector2Array([flame + Vector2(0, -14) * s * flick * low,
		flame + Vector2(6, 3) * s, flame + Vector2(-6, 3) * s]), Color(1.0, 0.85, 0.40))

func _draw() -> void:
	grad_bg(Color(0.07, 0.07, 0.18), Color(0.03, 0.03, 0.09))
	# faint background crystals
	for i in range(16):
		var cx := fmod(float(i * 197 + 43), 680.0) + 20.0
		var cy := top_pad + 30.0 + fmod(float(i * 113), 60.0)
		var cols := [Color(0.45, 0.95, 0.90, 0.5), Color(0.85, 0.60, 0.98, 0.5), Color(0.60, 0.80, 1.0, 0.5)]
		draw_colored_polygon(PackedVector2Array([Vector2(cx, cy - 18), Vector2(cx + 9, cy + 10),
			Vector2(cx - 9, cy + 10)]), cols[i % 3])
	txt("CAVE %d/5    GEMS %d/%d" % [cave, gems_got, gem_total], 360, 168, 31,
		Color(0.80, 0.95, 0.98), 620)
	var px := cell_px()
	var origin := board_origin()
	# board backdrop
	rr(Rect2(origin - Vector2(10, 10), Vector2(grid_w * px + 20, grid_h * px + 20)),
		Color(0.10, 0.10, 0.22), 18)
	for y in range(grid_h):
		for x in range(grid_w):
			var c := Vector2i(x, y)
			var r := Rect2(origin + Vector2(x * px, y * px), Vector2(px, px))
			var seen := visited.has(_key(c))
			var dist := Vector2(c - player).length()
			var lit := clampf(1.15 - dist * 0.34, 0.0, 1.0)
			if not seen:
				draw_rect(r, Color(0.035, 0.035, 0.085))
				continue
			var h := _tile_hash(x, y)
			if _is_wall(c):
				var base := Color(0.23, 0.24, 0.38).lerp(Color(0.42, 0.42, 0.58), lit)
				if h == 0:
					base = base.lightened(0.08)
				draw_rect(r.grow(-1.5), base)
				# rock facet + occasional crystal fleck
				draw_colored_polygon(PackedVector2Array([r.position + Vector2(4, px - 5),
					r.position + Vector2(px * 0.45, 6), r.position + Vector2(px - 5, px - 5)]),
					Color(1, 1, 1, 0.07 + lit * 0.08))
				if h == 2 and lit > 0.25:
					var cp := r.get_center() + Vector2(px * 0.18, px * 0.1)
					draw_colored_polygon(PackedVector2Array([cp + Vector2(0, -px * 0.22),
						cp + Vector2(px * 0.11, px * 0.12), cp + Vector2(-px * 0.11, px * 0.12)]),
						Color(0.55, 0.95, 0.92, 0.35 + lit * 0.6))
			else:
				var floor_col := Color(0.30, 0.26, 0.24).lerp(Color(0.62, 0.52, 0.40), lit)
				if h == 1:
					floor_col = floor_col.darkened(0.10)
				draw_rect(r.grow(-1.0), floor_col)
				if h == 3:
					circ(r.get_center() + Vector2(px * 0.2, px * 0.22), px * 0.07,
						Color(0, 0, 0, 0.18))
	# exit arch (only once mapped)
	if visited.has(_key(exit_cell)):
		var ep := cell_center(exit_cell)
		var glow := 0.6 + 0.4 * sin(time * 3.2)
		circ(ep, px * 0.62, Color(0.45, 0.98, 0.80, 0.20 * glow))
		draw_arc(ep + Vector2(0, px * 0.30), px * 0.34, PI, TAU, 24,
			Color(0.45, 0.98, 0.80), px * 0.16, true)
		rr(Rect2(ep + Vector2(-px * 0.30, -px * 0.05), Vector2(px * 0.60, px * 0.42)),
			Color(0.16, 0.55, 0.45), 6)
		star(ep + Vector2(0, -px * 0.42), px * 0.17, Color(0.75, 1.0, 0.88))
		txt("EXIT", ep.x, ep.y + px * 0.30, int(px * 0.34), Color.WHITE, px * 1.4)
	# start marker
	if visited.has(_key(Vector2i(1, 1))):
		var sp := cell_center(Vector2i(1, 1))
		ring(sp, px * 0.30, Color(1.0, 0.85, 0.45, 0.65), 3.0)
	# gems (only once mapped; brighter when lit)
	for i in range(gems.size()):
		var gc: Vector2i = gems[i]
		if visited.has(_key(gc)):
			_draw_gem(cell_center(gc), clampf(px / 52.0, 0.7, 1.05), i + cave)
	# torch light halo over the explorer
	var flick := 1.0 + sin(time * 9.0) * 0.05
	circ(player_draw, px * 2.55 * flick, Color(1.0, 0.72, 0.35, 0.10))
	circ(player_draw, px * 1.65 * flick, Color(1.0, 0.78, 0.42, 0.12))
	circ(player_draw, px * 0.95 * flick, Color(1.0, 0.85, 0.50, 0.13))
	_draw_explorer()
	# embers + sparkles
	for e in embers:
		var d: Dictionary = e
		var p: Vector2 = d.pos
		circ(p, 3.2, Color(1.0, 0.72, 0.35, clampf(1.0 - float(d.t) / 0.8, 0.0, 1.0)))
	for sp2 in sparkles:
		var d: Dictionary = sp2
		var p: Vector2 = d.pos
		var a: float = clampf(1.0 - float(d.t) / 0.9, 0.0, 1.0)
		star(p + Vector2(0, -float(d.t) * 38.0), 12.0 * a + 3.0, Color(0.65, 1.0, 0.95, a))
	# torch meter
	var board_bottom := origin.y + grid_h * px
	var meter_y := maxf(board_bottom + 26.0, 936.0)
	txt("TORCH", 92, meter_y + 26, 27, Color(1.0, 0.85, 0.55), 130)
	rr(Rect2(162, meter_y, 420, 30), Color(1, 1, 1, 0.16), 15)
	var frac := clampf(float(torch) / float(maxi(torch_max, 1)), 0.0, 1.0)
	if frac > 0.02:
		rr(Rect2(166, meter_y + 4, 412.0 * frac, 22),
			Color(1.0, 0.72, 0.30) if torch > 12 else Color(0.95, 0.38, 0.28), 11)
	txt(str(torch), 632, meter_y + 27, 32, Color.WHITE, 90)
	# message pill
	if msg_t > 0.0 and msg != "":
		rr(Rect2(50, 1152, 620, 54), Color(0.08, 0.10, 0.26, 0.94), 18)
		txt(msg, 360, 1189, 27, Color.WHITE, 610)
	# arrow pad
	var labels := ["LEFT", "UP", "DOWN", "RIGHT"]
	var adirs := [Vector2(-1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 0)]
	for i in range(4):
		var r := pad_rect(i)
		rr(r, Color(0.20, 0.24, 0.46, 0.95), 24)
		rr_outline(r, Color(0.55, 0.95, 0.90, 0.65), 24, 3)
		var c := r.get_center() + Vector2(0, -14)
		var d: Vector2 = adirs[i]
		var side := Vector2(-d.y, d.x)
		draw_line(c - d * 22.0, c + d * 14.0, Color(0.75, 1.0, 0.95), 11.0, true)
		draw_colored_polygon(PackedVector2Array([c + d * 34.0, c + d * 8.0 + side * 17.0,
			c + d * 8.0 - side * 17.0]), Color(0.75, 1.0, 0.95))
		txt(labels[i], r.get_center().x, r.position.y + 100, 25, Color(0.85, 0.95, 1.0), 146)
	if phase == "done":
		txt("CAVE MAPPED!", 360, 300, 52, Color(0.55, 1.0, 0.88), 640)

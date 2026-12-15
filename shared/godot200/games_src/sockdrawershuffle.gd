extends "res://scripts/game_base.gd"
## Sock Drawer Shuffle — portrait 720x1280. Tap two matching socks to pair
## them before the drawer overflows. New socks keep arriving, faster each level.

var level: int = 1
var pairs_done: int = 0
var pairs_target: int = 10
var slots: Array = []          # {kind:int (-1 empty), pop:float, shake:float}
var selected: int = -1
var spawn_t: float = 0.0
var pending_kind: int = -1     # next spawn is the mate of the last new sock
var combo: int = 0
var last_match_t: float = -99.0
var overflow_t: float = -1.0   # grace countdown while drawer is full
var banner_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []      # {pos, vel, t, col}
var lrng := RandomNumberGenerator.new()

const COLS := 4
const ROWS := 5
const CELL_W := 158.0
const CELL_H := 168.0
const ORIGIN := Vector2(44, 252)
const COLORS: Array = [Color(0.92, 0.30, 0.32), Color(0.25, 0.55, 0.95),
	Color(0.30, 0.78, 0.42), Color(0.98, 0.72, 0.20), Color(0.62, 0.40, 0.92),
	Color(0.95, 0.50, 0.75), Color(0.20, 0.80, 0.80), Color(0.98, 0.52, 0.25)]
const PATTERN_NAMES := ["stripes", "dots", "stars", "zigzag"]

func meta() -> Dictionary:
	return {"title": "Sock Drawer Shuffle", "tagline": "Pair them before the drawer bursts!",
		"howto": ["Tap two socks with the same colour AND pattern.",
			"New socks keep dropping into the drawer.",
			"If the drawer stays full, it overflows and you lose.",
			"Clear the pair target on 5 levels. Quick pairs combo!"],
		"bg": Color(0.35, 0.22, 0.45), "accent": Color(0.98, 0.72, 0.20),
		"accent2": Color(0.95, 0.50, 0.75)}

func start_game() -> void:
	level = 1
	_load_level()

func _kind_pool() -> int:
	return mini(8 + level * 2, 20)  # kinds = colour x pattern combos in play

func _spawn_interval() -> float:
	return maxf(1.35, 3.1 - float(level) * 0.35)

func _load_level() -> void:
	pairs_done = 0
	pairs_target = 8 + level * 2
	selected = -1
	combo = 0
	last_match_t = -99.0
	overflow_t = -1.0
	banner_t = -1.0
	particles = []
	pending_kind = -1
	spawn_t = _spawn_interval()
	slots = []
	for i in range(COLS * ROWS):
		slots.append({"kind": -1, "pop": 0.0, "shake": 0.0})
	lrng.seed = 4100 + level * 977
	# seed the drawer with 4 shuffled pairs so a match always exists
	var kinds: Array = []
	for i in range(4):
		var k: int = lrng.randi_range(0, _kind_pool() - 1)
		kinds.append(k)
		kinds.append(k)
	for i in range(kinds.size() - 1, 0, -1):
		var j: int = lrng.randi_range(0, i)
		var tmp: int = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = tmp
	var cells: Array = []
	for i in range(COLS * ROWS):
		cells.append(i)
	for i in range(cells.size() - 1, 0, -1):
		var j: int = lrng.randi_range(0, i)
		var tmp: int = cells[i]
		cells[i] = cells[j]
		cells[j] = tmp
	for i in range(kinds.size()):
		var cell: int = cells[i]
		var kind: int = kinds[i]
		var s: Dictionary = slots[cell]
		s["kind"] = kind
		s["pop"] = 1.0
		slots[cell] = s
	msg = "Level %d: pair %d sets of socks!" % [level, pairs_target]
	msg_t = 3.0
	_update_hud()

func _update_hud() -> void:
	ctx.set_hud("LEVEL %d/5   PAIRS %d/%d" % [level, pairs_done, pairs_target])

func slot_rect(i: int) -> Rect2:
	var col: int = i % COLS
	var row: int = i / COLS
	return Rect2(ORIGIN + Vector2(col * CELL_W, row * CELL_H), Vector2(CELL_W - 10, CELL_H - 10))

func _filled() -> int:
	var n: int = 0
	for s in slots:
		var d: Dictionary = s
		if int(d["kind"]) >= 0:
			n += 1
	return n

func _empty_cells() -> Array:
	var out: Array = []
	for i in range(slots.size()):
		var d: Dictionary = slots[i]
		if int(d["kind"]) < 0:
			out.append(i)
	return out

func _spawn_sock() -> void:
	var empty: Array = _empty_cells()
	if empty.is_empty():
		return
	var kind: int
	if pending_kind >= 0:
		kind = pending_kind
		pending_kind = -1
	else:
		kind = lrng.randi_range(0, _kind_pool() - 1)
		pending_kind = kind  # its mate arrives next, so pairs stay possible
	var cell: int = empty[lrng.randi_range(0, empty.size() - 1)]
	var s: Dictionary = slots[cell]
	s["kind"] = kind
	s["pop"] = 0.0
	slots[cell] = s
	ctx.sfx("pop", rng.randf_range(0.9, 1.1))

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-150, 150),
			rng.randf_range(-220, -40)), "t": 0.0, "col": col})

func tap_slot(i: int) -> bool:
	if banner_t >= 0.0 or i < 0 or i >= slots.size():
		return false
	var s: Dictionary = slots[i]
	var kind: int = s["kind"]
	if kind < 0:
		return false
	if selected == i:
		selected = -1
		ctx.sfx("ui")
		return false
	if selected < 0:
		selected = i
		ctx.sfx("tap")
		return false
	var other: Dictionary = slots[selected]
	var other_kind: int = other["kind"]
	if other_kind == kind:
		# a match!
		var quick: bool = time - last_match_t < 4.0
		combo = combo + 1 if quick else 1
		last_match_t = time
		var gained: int = 100 + (combo - 1) * 40
		ctx.add_score(gained)
		ctx.sfx("good", 1.0 + float(combo) * 0.06)
		var col: Color = COLORS[kind % COLORS.size()]
		_burst(slot_rect(i).get_center(), col, 8)
		_burst(slot_rect(selected).get_center(), col, 8)
		s["kind"] = -1
		slots[i] = s
		other["kind"] = -1
		slots[selected] = other
		selected = -1
		pairs_done += 1
		overflow_t = -1.0
		msg = "Pair! +%d%s" % [gained, "  COMBO x%d" % combo if combo > 1 else ""]
		msg_t = 1.6
		_update_hud()
		if pairs_done >= pairs_target:
			_level_done()
		return true
	# mismatch: shake both, lose the combo
	s["shake"] = 0.4
	slots[i] = s
	other["shake"] = 0.4
	slots[selected] = other
	selected = -1
	combo = 0
	ctx.sfx("bad")
	msg = "No match - same colour AND pattern!"
	msg_t = 1.8
	return false

func _level_done() -> void:
	var bonus: int = 250 + level * 150
	ctx.add_score(bonus)
	ctx.sfx("coin")
	banner_t = 1.8
	msg = "Drawer tidy! Bonus +%d" % bonus
	msg_t = 1.8

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	for i in range(slots.size()):
		var s: Dictionary = slots[i]
		if float(s["pop"]) < 1.0:
			s["pop"] = minf(1.0, float(s["pop"]) + delta * 3.5)
		if float(s["shake"]) > 0.0:
			s["shake"] = maxf(0.0, float(s["shake"]) - delta)
		slots[i] = s
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 520.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.8:
			kept.append(d)
	particles = kept
	if banner_t >= 0.0:
		banner_t -= delta
		if banner_t < 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "DRAWER MASTER!")
			else:
				_load_level()
		return
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = _spawn_interval()
		if _empty_cells().is_empty():
			if overflow_t < 0.0:
				overflow_t = 5.0
		else:
			_spawn_sock()
			if _empty_cells().is_empty() and overflow_t < 0.0:
				overflow_t = 5.0
				msg = "DRAWER FULL! Match a pair, quick!"
				msg_t = 2.4
				ctx.sfx("hurt")
	if overflow_t >= 0.0:
		if not _empty_cells().is_empty():
			overflow_t = -1.0
		else:
			overflow_t -= delta
			if overflow_t <= 0.0:
				ctx.end_game(false, "THE DRAWER OVERFLOWED!")

func handle_input(event: InputEvent) -> void:
	if not is_press(event):
		return
	var p: Vector2 = press_pos(event)
	for i in range(slots.size()):
		if slot_rect(i).has_point(p):
			tap_slot(i)
			return

func smoke_exercise() -> Dictionary:
	# find a guaranteed pair, tap both, verify the match registered
	var first: int = -1
	var second: int = -1
	for i in range(slots.size()):
		var a: Dictionary = slots[i]
		var ka: int = a["kind"]
		if ka < 0:
			continue
		for j in range(i + 1, slots.size()):
			var b: Dictionary = slots[j]
			if int(b["kind"]) == ka:
				first = i
				second = j
				break
		if first >= 0:
			break
	if first < 0:
		return {"ok": false}
	var before_pairs: int = pairs_done
	var before_score: int = ctx.score
	tap_slot(first)
	var matched: bool = tap_slot(second)
	var ok: bool = matched and pairs_done == before_pairs + 1 and ctx.score > before_score
	return {"ok": ok, "pairs": pairs_done, "level": level, "score": ctx.score}

# --- drawing ---
func _sock_points(c: Vector2, s: float) -> PackedVector2Array:
	# L-shaped sock: leg down the left, foot to the right, rounded toe
	var raw: Array = [Vector2(-30, -64), Vector2(26, -64), Vector2(26, 6),
		Vector2(44, 14), Vector2(58, 26), Vector2(58, 44), Vector2(46, 56),
		Vector2(-6, 56), Vector2(-30, 40)]
	var pts := PackedVector2Array()
	for v in raw:
		var p: Vector2 = v
		pts.append(c + p * s)
	return pts

func _draw_sock(i: int) -> void:
	var s: Dictionary = slots[i]
	var kind: int = s["kind"]
	var rect: Rect2 = slot_rect(i)
	if kind < 0:
		rr(rect, Color(0, 0, 0, 0.16), 18)
		rr_outline(rect, Color(1, 1, 1, 0.10), 18, 3)
		return
	var col: Color = COLORS[kind % COLORS.size()]
	var pattern: int = (kind / COLORS.size()) % 4
	var pop: float = s["pop"]
	var scale: float = 0.6 + 0.4 * pop
	var c: Vector2 = rect.get_center() + Vector2(0, -4)
	if selected == i:
		c.y += sin(time * 7.0) * 5.0 - 6.0
		rr(rect.grow(2), Color(1.0, 0.9, 0.4, 0.35), 20)
		rr_outline(rect.grow(2), Color(1.0, 0.85, 0.25), 20, 5)
	else:
		rr(rect, Color(1, 1, 1, 0.10), 18)
	var shake: float = s["shake"]
	if shake > 0.0:
		c.x += sin(time * 60.0) * 7.0 * shake
	# soft shadow, then the sock body
	draw_colored_polygon(_sock_points(c + Vector2(4, 7), scale), Color(0, 0, 0, 0.25))
	draw_colored_polygon(_sock_points(c, scale), col)
	# heel patch + toe cap
	circ(c + Vector2(-24, 34) * scale, 15.0 * scale, col.darkened(0.22))
	circ(c + Vector2(48, 38) * scale, 15.0 * scale, col.lightened(0.30))
	# cuff
	rr(Rect2(c + Vector2(-30, -64) * scale, Vector2(56, 20) * scale), col.darkened(0.28), 6)
	rr(Rect2(c + Vector2(-30, -50) * scale, Vector2(56, 6) * scale), Color.WHITE, 3)
	# pattern, kept inside the leg/foot area
	var ink: Color = Color(1, 1, 1, 0.92)
	if pattern == 0:  # stripes
		for k in range(3):
			var y: float = -28.0 + float(k) * 20.0
			draw_line(c + Vector2(-27, y) * scale, c + Vector2(23, y) * scale, ink, 8.0 * scale, true)
		draw_line(c + Vector2(6, 34) * scale, c + Vector2(40, 34) * scale, ink, 8.0 * scale, true)
	elif pattern == 1:  # dots
		var dots: Array = [Vector2(-14, -30), Vector2(10, -18), Vector2(-12, -2),
			Vector2(12, 22), Vector2(30, 42), Vector2(-16, 24)]
		for v in dots:
			var p: Vector2 = v
			circ(c + p * scale, 7.0 * scale, ink)
	elif pattern == 2:  # stars
		star(c + Vector2(-2, -26) * scale, 15.0 * scale, ink)
		star(c + Vector2(0, 8) * scale, 12.0 * scale, ink, 0.5)
		star(c + Vector2(30, 36) * scale, 11.0 * scale, ink, 1.0)
	else:  # zigzag
		var zig := PackedVector2Array()
		for k in range(5):
			zig.append(c + Vector2(-26 + k * 13, -30 + (10 if k % 2 == 1 else -4)) * scale)
		draw_polyline(zig, ink, 6.0 * scale, true)
		var zig2 := PackedVector2Array()
		for k in range(5):
			zig2.append(c + Vector2(-26 + k * 13, 2 + (10 if k % 2 == 0 else -4)) * scale)
		draw_polyline(zig2, ink, 6.0 * scale, true)
	# outline
	var outline: PackedVector2Array = _sock_points(c, scale)
	outline.append(outline[0])
	draw_polyline(outline, col.darkened(0.45), 4.0, true)

func _draw() -> void:
	grad_bg(Color(0.42, 0.30, 0.62), Color(0.24, 0.15, 0.40))
	# wallpaper dots
	for gx in range(8):
		for gy in range(14):
			circ(Vector2(45 + gx * 90, 60 + gy * 92), 5, Color(1, 1, 1, 0.07))
	# header strip under the HUD
	txt("PAIRS %d/%d" % [pairs_done, pairs_target], 150, top_pad + 44, 34, Color.WHITE, 280)
	if combo > 1:
		txt("COMBO x%d" % combo, 360, top_pad + 44, 34, Color(1.0, 0.85, 0.30), 260)
	# drawer fullness meter
	var fill: float = float(_filled()) / float(COLS * ROWS)
	rr(Rect2(478, top_pad + 16, 208, 30), Color(0, 0, 0, 0.35), 15)
	var meter_col: Color = Color(0.40, 0.85, 0.45) if fill < 0.65 else (
		Color(0.98, 0.72, 0.20) if fill < 0.85 else Color(0.95, 0.32, 0.28))
	if fill > 0.02:
		rr(Rect2(482, top_pad + 20, 200.0 * fill, 22), meter_col, 11)
	txt("DRAWER", 582, top_pad + 76, 22, Color(1, 1, 1, 0.8), 200)
	# wooden drawer frame
	var drawer := Rect2(28, ORIGIN.y - 18, W - 56, ROWS * CELL_H + 22)
	rr(drawer.grow(6), Color(0.36, 0.22, 0.12), 26)
	rr(drawer, Color(0.55, 0.36, 0.20), 22)
	rr(drawer.grow(-10), Color(0.48, 0.30, 0.17), 18)
	for i in range(slots.size()):
		_draw_sock(i)
	# drawer handle below the grid
	var hy: float = ORIGIN.y + ROWS * CELL_H + 34
	rr(Rect2(310, hy, 100, 16), Color(0.85, 0.65, 0.30), 8)
	circ(Vector2(310, hy + 8), 11, Color(0.70, 0.50, 0.20))
	circ(Vector2(410, hy + 8), 11, Color(0.70, 0.50, 0.20))
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.8
		star(pos, 11.0 * a + 3.0, Color(col.r, col.g, col.b, a))
	# overflow warning
	if overflow_t >= 0.0:
		var pulse: float = 0.75 + sin(time * 10.0) * 0.25
		txt("OVERFLOW IN %d!" % int(ceil(overflow_t)), 360, 226, 40,
			Color(1.0, 0.35, 0.30, pulse), 560)
	# message pill / instruction
	var pill := Rect2(50, H - 108, W - 100, 62)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.16, 0.10, 0.30, 0.92), 20)
		txt(msg, 360, H - 66, 28, Color.WHITE, 610)
	else:
		rr(pill, Color(1, 1, 1, 0.16), 20)
		txt("Tap two socks: same colour + same pattern", 360, H - 66, 27,
			Color(1, 1, 1, 0.92), 610)
	if banner_t >= 0.0:
		txt("LEVEL CLEAR!", 360, 640, 66, Color(1.0, 0.85, 0.30), 640)

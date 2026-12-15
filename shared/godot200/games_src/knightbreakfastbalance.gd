extends "res://scripts/game_base.gd"
## Knight Breakfast Balance — portrait 720x1280. Breakfast slides overhead;
## tap to drop it onto the knight's shield tray. Off-centre drops tilt the
## stack, bumps shake it, and too much tilt topples the lot. 5 levels.

var level: int = 1
var lives: int = 3
var target_items: int = 7
var stack: Array = []          # {type, off:float, w, h}
var current_type: int = 0
var current_x: float = 360.0
var slide_dir: float = 1.0
var falling: bool = false
var fall_y: float = 0.0
var fall_vy: float = 0.0
var tilt: float = 0.0          # radians, + leans right
var tilt_vel: float = 0.0
var bump_t: float = 6.0
var hop_t: float = 0.0
var topple_t: float = -1.0
var splat_t: float = -1.0
var splat_pos: Vector2 = Vector2.ZERO
var banner_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []      # {pos, vel, t, col}
var lrng := RandomNumberGenerator.new()

const CENTER_X := 360.0
const TRAY_Y := 1012.0
const DROP_Y := 228.0
const ITEM_W: Array = [118.0, 104.0, 128.0, 122.0, 76.0, 110.0]
const ITEM_H: Array = [40.0, 34.0, 38.0, 34.0, 62.0, 36.0]
const ITEM_NAMES := ["toast", "fried egg", "pancakes", "sausage", "mug of tea", "cheese"]
const TOPPLE_TILT := 0.40

func meta() -> Dictionary:
	return {"title": "Knight Breakfast Balance", "tagline": "A noble stack. A wobbly shield.",
		"howto": ["Breakfast slides across the top of the screen.", "Tap to drop it onto the knight's shield tray.",
			"Off-centre food tilts the stack. Bumps shake it!", "Stack the target on 5 levels. Topple = lose a life."],
		"bg": Color(0.20, 0.32, 0.55), "accent": Color(0.98, 0.78, 0.30),
		"accent2": Color(0.92, 0.40, 0.38)}

func start_game() -> void:
	level = 1
	lives = 3
	_load_level()

func _slide_speed() -> float:
	return 215.0 + float(level) * 42.0 + float(stack.size()) * 7.0

func _load_level() -> void:
	target_items = 5 + level * 2
	stack = []
	tilt = 0.0
	tilt_vel = 0.0
	banner_t = -1.0
	topple_t = -1.0
	splat_t = -1.0
	particles = []
	bump_t = maxf(3.4, 7.0 - float(level) * 0.7)
	lrng.seed = 6600 + level * 449
	_next_item()
	msg = "Level %d: stack %d breakfast items!" % [level, target_items]
	msg_t = 3.0
	_update_hud()

func _update_hud() -> void:
	ctx.set_hud("LEVEL %d/5   STACK %d/%d   LIVES %d" % [level, stack.size(), target_items, lives])

func _next_item() -> void:
	current_type = lrng.randi_range(0, ITEM_NAMES.size() - 1)
	# alternate entry sides, then slide back and forth
	slide_dir = 1.0 if stack.size() % 2 == 0 else -1.0
	current_x = 110.0 if slide_dir > 0.0 else W - 110.0
	falling = false
	fall_y = DROP_Y
	fall_vy = 0.0

func stack_height() -> float:
	var h: float = 0.0
	for it in stack:
		var d: Dictionary = it
		h += float(d["h"])
	return h

func stack_top_y() -> float:
	return TRAY_Y - 14.0 - stack_height()

func _com_offset() -> float:
	# centre of mass of the stack, weighted by item width
	if stack.is_empty():
		return 0.0
	var total: float = 0.0
	var weighted: float = 0.0
	for it in stack:
		var d: Dictionary = it
		var w: float = d["w"]
		weighted += float(d["off"]) * w
		total += w
	return weighted / total

func drop_item() -> bool:
	if falling or banner_t >= 0.0 or topple_t >= 0.0:
		return false
	falling = true
	fall_y = DROP_Y
	fall_vy = 60.0
	ctx.sfx("jump", 0.8)
	return true

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "t": 0.0, "col": col,
			"vel": Vector2(rng.randf_range(-170, 170), rng.randf_range(-260, -40))})

func _land() -> void:
	var off: float = current_x - CENTER_X
	var w: float = ITEM_W[current_type]
	var h: float = ITEM_H[current_type]
	var support: float = 118.0
	if not stack.is_empty():
		var top: Dictionary = stack[stack.size() - 1]
		support = float(top["w"]) * 0.5 + w * 0.32
		off = clampf(off, float(top["off"]) - 150.0, float(top["off"]) + 150.0)
	if absf(off - _com_offset()) > support + 58.0:
		# missed the stack entirely: splat on the floor
		splat_t = 0.9
		splat_pos = Vector2(current_x, 1146)
		ctx.sfx("hurt")
		_burst(splat_pos, Color(0.98, 0.78, 0.30), 10)
		_lose_life("It missed the shield! Splat!")
		return
	stack.append({"type": current_type, "off": off, "w": w, "h": h})
	var centred: float = 1.0 - clampf(absf(off - _com_offset()) / 130.0, 0.0, 1.0)
	var gained: int = 80 + int(centred * 70.0)
	ctx.add_score(gained)
	ctx.sfx("pop", 0.9 + centred * 0.35)
	tilt_vel += off * 0.0016
	_burst(Vector2(current_x, stack_top_y()), Color(1.0, 0.88, 0.40), 6)
	msg = "%s stacked! +%d (%d/%d)" % [ITEM_NAMES[current_type], gained, stack.size(), target_items]
	msg_t = 1.7
	_update_hud()
	if stack.size() >= target_items:
		_level_done()
	else:
		_next_item()

func _lose_life(reason: String) -> void:
	lives -= 1
	_update_hud()
	if lives <= 0:
		ctx.end_game(false, "BREAKFAST RUINED!")
	else:
		msg = "%s %d lives left." % [reason, lives]
		msg_t = 2.6
		_next_item()

func _topple() -> void:
	topple_t = 1.15
	ctx.sfx("lose")
	_burst(Vector2(CENTER_X, stack_top_y() + 60.0), Color(0.98, 0.60, 0.30), 16)
	msg = "TIMBER! The breakfast toppled!"
	msg_t = 2.4

func _level_done() -> void:
	var bonus: int = 300 + level * 150 + int((TOPPLE_TILT - absf(tilt)) * 600.0)
	ctx.add_score(bonus)
	ctx.sfx("coin")
	ctx.sfx("win")
	banner_t = 1.9
	msg = "A feast fit for a knight! Bonus +%d" % bonus
	msg_t = 1.9

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if hop_t > 0.0:
		hop_t -= delta
	if splat_t > 0.0:
		splat_t -= delta
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 560.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.85:
			kept.append(d)
	particles = kept
	if banner_t >= 0.0:
		banner_t -= delta
		if banner_t < 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "BREAKFAST CHAMPION!")
			else:
				_load_level()
		return
	if topple_t >= 0.0:
		topple_t -= delta
		if topple_t < 0.0:
			stack = []
			tilt = 0.0
			tilt_vel = 0.0
			_lose_life("Stack cleared. Start again!")
		return
	# sliding / falling current item
	if falling:
		fall_vy += 1750.0 * delta
		fall_y += fall_vy * delta
		var h: float = ITEM_H[current_type]
		if fall_y + h * 0.5 >= stack_top_y():
			fall_y = stack_top_y() - h * 0.5
			_land()
	else:
		current_x += slide_dir * _slide_speed() * delta
		if current_x > W - 86.0:
			current_x = W - 86.0
			slide_dir = -1.0
		elif current_x < 86.0:
			current_x = 86.0
			slide_dir = 1.0
	# tilt physics: spring toward the centre-of-mass lean, plus wobble
	var target_tilt: float = clampf(_com_offset() * 0.0038, -0.34, 0.34)
	var height_factor: float = 1.0 + float(stack.size()) * 0.10
	tilt_vel += ((target_tilt - tilt) * 14.0 - tilt_vel * 2.6) * delta * height_factor
	tilt += tilt_vel * delta
	# periodic bumps from the castle floor
	bump_t -= delta
	if bump_t <= 0.0:
		bump_t = maxf(3.2, 7.0 - float(level) * 0.7) * rng.randf_range(0.8, 1.25)
		hop_t = 0.42
		var kick: float = rng.randf_range(0.10, 0.20) * (1.0 if rng.randf() < 0.5 else -1.0)
		tilt_vel += kick * (0.5 + float(stack.size()) * 0.09)
		ctx.sfx("hit", 0.7)
		msg = "BUMP! Hold steady, Sir Knight!"
		msg_t = 1.6
	if absf(tilt) > TOPPLE_TILT and stack.size() >= 2:
		_topple()

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		drop_item()

func smoke_exercise() -> Dictionary:
	# drop one item dead centre and let it land, verify the stack grew
	current_x = CENTER_X + _com_offset()
	var before: int = stack.size()
	var before_score: int = ctx.score
	if not drop_item():
		return {"ok": false}
	var h: float = ITEM_H[current_type]
	fall_y = stack_top_y() - h * 0.5
	_land()
	var ok: bool = stack.size() == before + 1 and ctx.score > before_score
	return {"ok": ok, "stack": stack.size(), "level": level, "score": ctx.score}

# --- drawing ---
func _rot(p: Vector2, pivot: Vector2, ang: float) -> Vector2:
	return pivot + (p - pivot).rotated(ang)

func _quad(c: Vector2, w: float, h: float, pivot: Vector2, ang: float, col: Color) -> void:
	var pts := PackedVector2Array([
		_rot(c + Vector2(-w / 2, -h / 2), pivot, ang),
		_rot(c + Vector2(w / 2, -h / 2), pivot, ang),
		_rot(c + Vector2(w / 2, h / 2), pivot, ang),
		_rot(c + Vector2(-w / 2, h / 2), pivot, ang)])
	draw_colored_polygon(pts, col)

func _draw_item(type: int, c: Vector2, w: float, h: float, pivot: Vector2, ang: float) -> void:
	match type:
		0:  # toast
			_quad(c, w, h, pivot, ang, Color(0.72, 0.46, 0.22))
			_quad(c + Vector2(0, -3), w - 18, h - 12, pivot, ang, Color(0.98, 0.82, 0.52))
			circ(_rot(c + Vector2(-w * 0.22, -4), pivot, ang), 8, Color(0.92, 0.70, 0.38))
			circ(_rot(c + Vector2(w * 0.20, 2), pivot, ang), 7, Color(0.92, 0.70, 0.38))
		1:  # fried egg
			_quad(c, w, h, pivot, ang, Color(1, 1, 1))
			circ(_rot(c + Vector2(-w * 0.28, 0), pivot, ang), h * 0.42, Color(1, 1, 1))
			circ(_rot(c + Vector2(w * 0.30, 2), pivot, ang), h * 0.40, Color(1, 1, 1))
			circ(_rot(c, pivot, ang), 15, Color(0.99, 0.72, 0.16))
			circ(_rot(c + Vector2(-5, -5), pivot, ang), 5, Color(1.0, 0.88, 0.45))
		2:  # pancakes
			for k in range(3):
				var yy: float = c.y + h * 0.28 - float(k) * h * 0.30
				_quad(Vector2(c.x, yy), w - float(k) * 8.0, h * 0.34, pivot, ang,
					Color(0.94, 0.72, 0.42).darkened(float(k) * 0.05))
			_quad(c + Vector2(0, -h * 0.42), 30, 14, pivot, ang, Color(1.0, 0.90, 0.45))
		3:  # sausage links
			for k in range(3):
				var xx: float = c.x - w * 0.30 + float(k) * w * 0.30
				circ(_rot(Vector2(xx, c.y), pivot, ang), h * 0.48, Color(0.62, 0.30, 0.20))
				circ(_rot(Vector2(xx - 6, c.y - 6), pivot, ang), 6, Color(0.85, 0.52, 0.38))
		4:  # mug of tea
			_quad(c, w, h, pivot, ang, Color(0.30, 0.55, 0.95))
			_quad(c + Vector2(0, -h * 0.38), w - 10, 12, pivot, ang, Color(0.55, 0.34, 0.16))
			var handle_c: Vector2 = _rot(c + Vector2(w * 0.62, 0), pivot, ang)
			draw_arc(handle_c, 17.0, -PI * 0.5 + ang, PI * 0.5 + ang, 18,
				Color(0.30, 0.55, 0.95), 9.0, true)
			star(_rot(c + Vector2(0, 6), pivot, ang), 13, Color(1, 1, 1, 0.9))
		_:  # cheese wedge
			var pts := PackedVector2Array([
				_rot(c + Vector2(-w / 2, h / 2), pivot, ang),
				_rot(c + Vector2(w / 2, h / 2), pivot, ang),
				_rot(c + Vector2(w / 2, -h / 2), pivot, ang)])
			draw_colored_polygon(pts, Color(0.99, 0.78, 0.22))
			circ(_rot(c + Vector2(w * 0.22, h * 0.16), pivot, ang), 9, Color(0.90, 0.64, 0.14))
			circ(_rot(c + Vector2(-w * 0.10, h * 0.28), pivot, ang), 7, Color(0.90, 0.64, 0.14))

func _draw_knight() -> void:
	var hop: float = sin(clampf(hop_t / 0.42, 0.0, 1.0) * PI) * 16.0 if hop_t > 0.0 else 0.0
	var base_y: float = 1168.0 - hop
	var lean: float = tilt * 90.0
	var cx: float = 178.0  # knight stands left of the stack, face visible
	# legs + boots
	draw_line(Vector2(cx - 38, base_y - 96), Vector2(cx - 48, base_y - 12), Color(0.45, 0.48, 0.55), 30.0, true)
	draw_line(Vector2(cx + 38, base_y - 96), Vector2(cx + 48, base_y - 12), Color(0.45, 0.48, 0.55), 30.0, true)
	rr(Rect2(cx - 82, base_y - 22, 66, 24), Color(0.35, 0.24, 0.16), 9)
	rr(Rect2(cx + 16, base_y - 22, 66, 24), Color(0.35, 0.24, 0.16), 9)
	# tunic + armour
	rr(Rect2(cx - 68 + lean * 0.4, base_y - 232, 136, 150), Color(0.68, 0.72, 0.80), 26)
	rr(Rect2(cx - 68 + lean * 0.4, base_y - 150, 136, 26), Color(0.55, 0.36, 0.18), 8)
	circ(Vector2(cx + lean * 0.4, base_y - 137), 13, Color(0.98, 0.80, 0.30))
	rr(Rect2(cx - 24 + lean * 0.4, base_y - 226, 48, 74), Color(0.85, 0.30, 0.32), 12)
	star(Vector2(cx + lean * 0.4, base_y - 190), 17, Color(1.0, 0.88, 0.40))
	# arms raised to the tray
	draw_line(Vector2(cx - 60 + lean * 0.4, base_y - 214), Vector2(238, TRAY_Y + 16 - hop), Color(0.68, 0.72, 0.80), 26.0, true)
	draw_line(Vector2(cx + 60 + lean * 0.4, base_y - 214), Vector2(482, TRAY_Y + 16 - hop), Color(0.68, 0.72, 0.80), 26.0, true)
	circ(Vector2(238, TRAY_Y + 14 - hop), 17, Color(0.55, 0.58, 0.66))
	circ(Vector2(482, TRAY_Y + 14 - hop), 17, Color(0.55, 0.58, 0.66))
	# helmet with plume, face peeking out, eyes watching the stack
	var head: Vector2 = Vector2(cx + lean, base_y - 286)
	for k in range(5):
		var px: float = head.x - 34.0 + float(k) * 17.0
		draw_line(Vector2(px, head.y - 52), Vector2(px - lean * 0.5, head.y - 96 - sin(time * 6.0 + float(k)) * 5.0),
			Color(0.90, 0.30, 0.34), 13.0, true)
	circ(head, 58, Color(0.72, 0.76, 0.84))
	rr(Rect2(head + Vector2(-58, -8), Vector2(116, 30)), Color(0.60, 0.64, 0.72), 12)
	circ(head + Vector2(0, 26), 34, Color(0.98, 0.80, 0.62))
	var look: float = clampf(tilt * 60.0, -12.0, 12.0)
	circ(head + Vector2(-15 + look, 16), 6, Color(0.16, 0.14, 0.12))
	circ(head + Vector2(15 + look, 16), 6, Color(0.16, 0.14, 0.12))
	if absf(tilt) > 0.26:
		draw_arc(head + Vector2(0, 52), 12.0, PI * 1.15, PI * 1.85, 14, Color(0.5, 0.25, 0.2), 5.0, true)
	else:
		draw_arc(head + Vector2(0, 34), 14.0, PI * 0.15, PI * 0.85, 14, Color(0.5, 0.25, 0.2), 5.0, true)
	circ(head + Vector2(-30, 34), 9, Color(1.0, 0.62, 0.58, 0.7))
	circ(head + Vector2(30, 34), 9, Color(1.0, 0.62, 0.58, 0.7))

func _draw() -> void:
	grad_bg(Color(0.55, 0.72, 0.95), Color(0.30, 0.45, 0.75))
	# castle backdrop
	for i in range(4):
		var tx: float = 30.0 + float(i) * 185.0
		rr(Rect2(tx, 560, 110, 620), Color(0.62, 0.64, 0.72, 0.55), 10)
		for k in range(3):
			rr(Rect2(tx + 4 + k * 38, 528, 28, 40), Color(0.62, 0.64, 0.72, 0.55), 6)
		rr(Rect2(tx + 34, 640, 42, 66), Color(0.25, 0.32, 0.50, 0.8), 18)
	# bunting
	for i in range(9):
		var bx: float = 40.0 + float(i) * 80.0
		var by: float = top_pad + 66.0 + sin(float(i) * 0.9) * 10.0
		var cols: Array = [Color(0.92, 0.35, 0.35), Color(0.98, 0.78, 0.30), Color(0.35, 0.75, 0.45)]
		var col: Color = cols[i % 3]
		draw_colored_polygon(PackedVector2Array([Vector2(bx, by), Vector2(bx + 44, by),
			Vector2(bx + 22, by + 46)]), col)
	# floor
	rr(Rect2(0, 1152, W, 128), Color(0.42, 0.55, 0.38), 0)
	rr(Rect2(0, 1152, W, 16), Color(0.52, 0.68, 0.46), 0)
	# tilt meter
	txt("TILT", 78, top_pad + 128, 26, Color.WHITE, 120)
	rr(Rect2(150, top_pad + 102, 420, 28), Color(0, 0, 0, 0.35), 14)
	rr(Rect2(356, top_pad + 102, 8, 28), Color(1, 1, 1, 0.8), 4)
	var needle_x: float = 360.0 + clampf(tilt / TOPPLE_TILT, -1.0, 1.0) * 200.0
	var needle_col: Color = Color(0.40, 0.90, 0.45) if absf(tilt) < 0.20 else (
		Color(0.98, 0.78, 0.25) if absf(tilt) < 0.32 else Color(0.95, 0.32, 0.28))
	circ(Vector2(needle_x, top_pad + 116), 15, needle_col)
	ring(Vector2(needle_x, top_pad + 116), 15, Color.WHITE, 4.0)
	# lives as little shields
	for i in range(3):
		var c: Vector2 = Vector2(616 + i * 40, top_pad + 116)
		var col: Color = Color(0.92, 0.40, 0.38) if i < lives else Color(0.6, 0.62, 0.68, 0.5)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-15, -16), c + Vector2(15, -16),
			c + Vector2(15, 4), c + Vector2(0, 20), c + Vector2(-15, 4)]), col)
	_draw_knight()
	# shield tray, tilting with the stack
	var pivot := Vector2(CENTER_X, TRAY_Y)
	var tray_ang: float = tilt
	_quad(Vector2(CENTER_X, TRAY_Y), 330, 26, pivot, tray_ang, Color(0.78, 0.82, 0.90))
	_quad(Vector2(CENTER_X, TRAY_Y - 8), 330, 10, pivot, tray_ang, Color(0.98, 0.80, 0.30))
	circ(_rot(Vector2(CENTER_X - 158, TRAY_Y - 12), pivot, tray_ang), 13, Color(0.92, 0.40, 0.38))
	circ(_rot(Vector2(CENTER_X + 158, TRAY_Y - 12), pivot, tray_ang), 13, Color(0.92, 0.40, 0.38))
	# the stack itself
	var y_cursor: float = TRAY_Y - 14.0
	var topple_k: float = 0.0
	if topple_t >= 0.0:
		topple_k = clampf(1.0 - topple_t / 1.15, 0.0, 1.0)
	for idx in range(stack.size()):
		var d: Dictionary = stack[idx]
		var h: float = d["h"]
		var w: float = d["w"]
		var c: Vector2 = Vector2(CENTER_X + float(d["off"]), y_cursor - h * 0.5)
		var ang: float = tilt
		if topple_k > 0.0:
			var dir: float = 1.0 if tilt >= 0.0 else -1.0
			c += Vector2(dir * topple_k * topple_k * (120.0 + float(idx) * 46.0),
				topple_k * topple_k * float(idx) * 30.0)
			ang += dir * topple_k * 1.5
		_draw_item(int(d["type"]), c, w, h, pivot, ang)
		y_cursor -= h
	# current item + drop guide
	if banner_t < 0.0 and topple_t < 0.0:
		var w: float = ITEM_W[current_type]
		var h: float = ITEM_H[current_type]
		var cy: float = fall_y if falling else DROP_Y + sin(time * 3.0) * 5.0
		if not falling:
			var gy: float = DROP_Y + 52.0
			while gy < stack_top_y() - 16.0:
				circ(Vector2(current_x, gy), 5, Color(1, 1, 1, 0.45))
				gy += 34.0
			txt("TAP TO DROP", current_x, DROP_Y - 58, 28, Color.WHITE, 260)
		_draw_item(current_type, Vector2(current_x, cy), w, h, Vector2(current_x, cy), 0.0)
	# splat
	if splat_t > 0.0:
		circ(splat_pos, 34, Color(0.98, 0.78, 0.30, 0.85))
		circ(splat_pos + Vector2(-38, 6), 16, Color(0.98, 0.78, 0.30, 0.85))
		circ(splat_pos + Vector2(40, 4), 14, Color(0.98, 0.78, 0.30, 0.85))
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.85
		star(pos, 11.0 * a + 3.0, Color(col.r, col.g, col.b, a))
	# message pill / instruction
	var pill := Rect2(50, H - 100, W - 100, 60)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.14, 0.22, 0.42, 0.92), 20)
		txt(msg, 360, H - 60, 27, Color.WHITE, 610)
	else:
		rr(pill, Color(0, 0, 0, 0.30), 20)
		txt("Tap to drop - land it near the middle!", 360, H - 60, 27, Color(1, 1, 1, 0.95), 610)
	if banner_t >= 0.0:
		txt("LEVEL CLEAR!", 360, 560, 64, Color(1.0, 0.88, 0.40), 640)

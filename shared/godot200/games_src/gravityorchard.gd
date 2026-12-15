extends "res://scripts/game_base.gd"
## Gravity Orchard — drag-aim slingshot, land fruit in baskets, 10 orchards.

var level: int = 1
var fruit_left: int = 5
var baskets: Array = []    # {pos, w, moving, phase, filled}
var obstacles: Array = []  # Rect2 fences / hay
var fruit_pos := Vector2.ZERO
var fruit_vel := Vector2.ZERO
var flying: bool = false
var aiming: bool = false
var aim_start := Vector2.ZERO
var aim_now := Vector2.ZERO
var settle_t: float = 0.0
var launcher := Vector2(150, 560)
var ground_y: float = 640.0

func meta() -> Dictionary:
	return {"title": "Gravity Orchard", "tagline": "Aim. Launch. Land it in the basket.",
		"howto": ["Drag back from the fruit to aim - watch the dotted path.",
			"Release to launch. Land fruit in every basket.",
			"Fences and hay bales block low shots.",
			"Finish with fruit to spare for bonus points."],
		"bg": Color(0.09, 0.27, 0.17), "accent": Color(1.0, 0.36, 0.28), "accent2": Color(1.0, 0.82, 0.31)}

func start_game() -> void:
	level = 1
	_load_level()

func _load_level() -> void:
	launcher = Vector2(150, H - 160.0)
	ground_y = H - 80.0
	flying = false
	aiming = false
	fruit_pos = launcher
	baskets.clear()
	obstacles.clear()
	var rng_l := RandomNumberGenerator.new()
	rng_l.seed = 1000 + level * 77
	var nb := 1 + (1 if level >= 3 else 0) + (1 if level >= 7 else 0)
	fruit_left = nb + 3
	for i in range(nb):
		var bx := W * (0.55 + 0.16 * i) + rng_l.randf_range(-30, 30)
		baskets.append({"pos": Vector2(minf(bx, W - 110.0), ground_y - 26.0),
			"w": 104.0, "moving": level >= 5 and i == nb - 1,
			"phase": rng_l.randf_range(0, TAU), "filled": false, "base_x": minf(bx, W - 110.0)})
	var no := mini(level - 1, 3)
	for i in range(no):
		var ox := W * (0.34 + 0.17 * i)
		var oh := 120.0 + rng_l.randf_range(0, 130)
		obstacles.append(Rect2(ox, ground_y - oh, 34, oh))
	ctx.set_hud("ORCHARD %d/10   FRUIT %d" % [level, fruit_left])

func launch(vel: Vector2) -> void:
	if flying or fruit_left <= 0:
		return
	fruit_vel = vel
	flying = true
	settle_t = 0.0
	ctx.sfx("jump")

func process_game(delta: float) -> void:
	super.process_game(delta)
	for b in baskets:
		if b.moving and not b.filled:
			b.pos.x = b.base_x + sin(time * 1.1 + b.phase) * 90.0
	if not flying:
		return
	fruit_vel.y += 1150.0 * delta
	fruit_pos += fruit_vel * delta
	# basket catch: crossing basket mouth moving down
	for b in baskets:
		if b.filled:
			continue
		var bp: Vector2 = b.pos
		if fruit_vel.y > 0 and absf(fruit_pos.x - bp.x) < b.w * 0.42 and \
				fruit_pos.y > bp.y - 44.0 and fruit_pos.y < bp.y + 6.0:
			b.filled = true
			ctx.add_score(250)
			ctx.sfx("coin")
			_fruit_done()
			return
	# obstacle bounce
	for ob_v in obstacles:
		var ob: Rect2 = ob_v
		if ob.grow(20).has_point(fruit_pos):
			fruit_vel.x = -fruit_vel.x * 0.45
			fruit_pos.x += signf(fruit_vel.x) * 8.0
			ctx.sfx("hit")
	# ground bounce / settle
	if fruit_pos.y > ground_y - 24.0:
		fruit_pos.y = ground_y - 24.0
		if absf(fruit_vel.y) > 190.0:
			fruit_vel.y = -fruit_vel.y * 0.42
			fruit_vel.x *= 0.72
			ctx.sfx("tap")
		else:
			fruit_vel = Vector2.ZERO
			settle_t += delta
			if settle_t > 0.45:
				_fruit_done()
	if fruit_pos.x > W + 60 or fruit_pos.x < -60:
		_fruit_done()

func _fruit_done() -> void:
	flying = false
	fruit_left -= 1
	fruit_pos = launcher
	var all_filled := true
	for b in baskets:
		if not b.filled:
			all_filled = false
	ctx.set_hud("ORCHARD %d/10   FRUIT %d" % [level, fruit_left])
	if all_filled:
		ctx.add_score(100 + fruit_left * 60)
		ctx.sfx("win")
		level += 1
		if level > 10:
			ctx.end_game(true, "HARVEST COMPLETE!")
		else:
			_load_level()
	elif fruit_left <= 0:
		ctx.end_game(false, "OUT OF FRUIT")

func handle_input(event: InputEvent) -> void:
	if flying:
		return
	if is_press(event):
		aiming = true
		aim_start = press_pos(event)
		aim_now = aim_start
	elif event is InputEventScreenDrag and aiming:
		aim_now = press_pos(event)
	elif is_release(event) and aiming:
		aiming = false
		var pull: Vector2 = aim_start - aim_now
		if pull.length() > 24.0:
			launch(pull * 4.6)

func smoke_exercise() -> Dictionary:
	launch(Vector2(640, -560))
	var steps := 0
	while flying and steps < 240:
		process_game(1.0 / 60.0)
		steps += 1
	return {"ok": steps > 10, "steps": steps, "score": ctx.score, "fruit_left": fruit_left}

func _draw_fruit(p: Vector2, r: float) -> void:
	circ(p, r, Color(0.92, 0.24, 0.22))
	circ(p + Vector2(-r * 0.34, -r * 0.34), r * 0.36, Color(1.0, 0.55, 0.45))
	draw_line(p + Vector2(0, -r * 0.9), p + Vector2(r * 0.2, -r * 1.45), Color(0.42, 0.27, 0.14), 5.0, true)
	draw_colored_polygon(PackedVector2Array([p + Vector2(r * 0.15, -r * 1.35),
		p + Vector2(r * 1.05, -r * 1.55), p + Vector2(r * 0.8, -r * 0.85)]), Color(0.30, 0.78, 0.36))

func _draw() -> void:
	grad_bg(Color(0.36, 0.72, 0.92), Color(0.72, 0.90, 0.96))
	# sun + clouds
	circ(Vector2(W - 130, 130), 54, Color(1.0, 0.88, 0.40))
	for i in range(5):
		var cx := fmod(i * 340.0 + time * 14.0, W + 260.0) - 130.0
		var cy := 110.0 + (i % 3) * 56.0
		circ(Vector2(cx, cy), 38, Color(1, 1, 1, 0.9))
		circ(Vector2(cx + 44, cy + 8), 30, Color(1, 1, 1, 0.9))
		circ(Vector2(cx - 44, cy + 10), 28, Color(1, 1, 1, 0.9))
	# distant hills + trees
	for i in range(7):
		var tx := 90.0 + i * (W - 120.0) / 6.0
		rr(Rect2(tx - 9, ground_y - 120, 18, 120), Color(0.40, 0.26, 0.15), 6)
		circ(Vector2(tx, ground_y - 158), 62, Color(0.20, 0.62, 0.30))
		circ(Vector2(tx - 40, ground_y - 118), 42, Color(0.24, 0.68, 0.34))
		circ(Vector2(tx + 40, ground_y - 118), 42, Color(0.17, 0.56, 0.27))
		for k in range(5):
			circ(Vector2(tx + sin(i * 7.0 + k * 2.4) * 44.0, ground_y - 158 + cos(k * 3.1 + i) * 36.0),
				8, Color(0.92, 0.24, 0.22))
	# ground
	draw_rect(Rect2(0, ground_y, W, H - ground_y), Color(0.30, 0.66, 0.32))
	draw_rect(Rect2(0, ground_y, W, 12), Color(0.38, 0.76, 0.38))
	# obstacles: fences
	for ob_v in obstacles:
		var ob: Rect2 = ob_v
		rr(ob, Color(0.55, 0.38, 0.22), 6)
		var yy := ob.position.y + 16.0
		while yy < ground_y - 8:
			draw_line(Vector2(ob.position.x - 8, yy), Vector2(ob.position.x + ob.size.x + 8, yy),
				Color(0.66, 0.46, 0.27), 10.0, true)
			yy += 44.0
	# baskets
	for b in baskets:
		var bp: Vector2 = b.pos
		var bw: float = b.w
		draw_colored_polygon(PackedVector2Array([bp + Vector2(-bw * 0.5, -26), bp + Vector2(bw * 0.5, -26),
			bp + Vector2(bw * 0.36, 54), bp + Vector2(-bw * 0.36, 54)]),
			Color(0.72, 0.50, 0.26) if not b.filled else Color(0.55, 0.72, 0.30))
		rr(Rect2(bp.x - bw * 0.56, bp.y - 38, bw * 1.12, 20), Color(0.58, 0.39, 0.19), 8)
		for k in range(-2, 3):
			draw_line(bp + Vector2(k * bw * 0.18, -22), bp + Vector2(k * bw * 0.13, 50),
				Color(0.58, 0.39, 0.19), 5.0, true)
		if b.filled:
			_draw_fruit(bp + Vector2(0, -34), 24)
			star(bp + Vector2(0, -92 + sin(time * 4.0) * 5.0), 20, Color(1.0, 0.85, 0.3))
		else:
			txt("250", bp.x, bp.y - 62, 30, Color(0.16, 0.30, 0.14))
	# launcher: crate + fruit + aim
	rr(Rect2(launcher.x - 52, launcher.y + 22, 104, 58), Color(0.62, 0.42, 0.24), 8)
	draw_line(launcher + Vector2(-52, 40), launcher + Vector2(52, 40), Color(0.48, 0.32, 0.17), 6.0, true)
	if aiming and not flying:
		var pull: Vector2 = aim_start - aim_now
		var vel := pull * 4.6
		var p := launcher
		var v := vel
		for i in range(26):
			v.y += 1150.0 * 0.055
			p += v * 0.055
			if p.y > ground_y:
				break
			circ(p, 7.0 - i * 0.16, Color(1, 1, 1, 0.85 - i * 0.028))
		draw_line(launcher, launcher - pull * 0.55, Color(0.35, 0.22, 0.12), 7.0, true)
	if not flying:
		_draw_fruit(launcher + Vector2(0, sin(time * 3.0) * 3.0), 27)
	else:
		_draw_fruit(fruit_pos, 27)
	# remaining fruit icons
	for i in range(fruit_left):
		_draw_fruit(Vector2(56 + i * 52, top_pad + 44), 19)

extends "res://scripts/game_base.gd"
## Cartway Dash — swipe between 3 mine-cart lanes, dodge barriers, grab crystals.

var lane: int = 1
var cart_x: float = 360.0
var speed: float = 430.0
var lives: int = 3
var invuln: float = 0.0
var spawn_t: float = 0.0
var items: Array = []  # {lane, y, kind} kind: barrier|crystal|beam
var ties_offset: float = 0.0
var swipe_start := Vector2.ZERO
var dist: float = 0.0

func meta() -> Dictionary:
	return {"title": "Cartway Dash", "tagline": "Three tracks. No brakes.",
		"howto": ["Swipe left or right to switch tracks.",
			"Tap the left or right side of the screen too.",
			"Dodge barriers - collect crystals for points.",
			"Near misses earn bonus points. 3 lives."],
		"bg": Color(0.17, 0.12, 0.08), "accent": Color(1.0, 0.71, 0.24), "accent2": Color(0.47, 0.90, 1.0)}

func lane_x(l: int) -> float:
	return W * (0.24 + 0.26 * l)

func cart_y() -> float:
	return H * 0.80

func start_game() -> void:
	lane = 1
	cart_x = lane_x(1)
	speed = 430.0
	lives = 3
	invuln = 0.0
	spawn_t = 0.7
	dist = 0.0
	items.clear()
	ctx.set_hud("LIVES 3")

func switch_lane(dir: int) -> void:
	var nl := clampi(lane + dir, 0, 2)
	if nl != lane:
		lane = nl
		ctx.sfx("tap", 1.1)

func process_game(delta: float) -> void:
	super.process_game(delta)
	speed = 430.0 + minf(dist * 0.16, 420.0)
	dist += speed * delta * 0.05
	ties_offset = fmod(ties_offset + speed * delta, 92.0)
	invuln = maxf(0.0, invuln - delta)
	cart_x = lerpf(cart_x, lane_x(lane), minf(1.0, delta * 11.0))
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = rng.randf_range(0.62, 1.0) * clampf(460.0 / speed, 0.6, 1.0)
		var roll := rng.randf()
		if roll < 0.52:
			# barrier in 1 lane (sometimes 2 at speed, never all 3)
			var bl := rng.randi_range(0, 2)
			items.append({"lane": bl, "y": -80.0, "kind": "barrier", "passed": false})
			if speed > 640.0 and rng.randf() < 0.4:
				var bl2 := (bl + rng.randi_range(1, 2)) % 3
				items.append({"lane": bl2, "y": -80.0, "kind": "barrier", "passed": false})
		else:
			var cl := rng.randi_range(0, 2)
			for k in range(rng.randi_range(2, 4)):
				items.append({"lane": cl, "y": -80.0 - k * 104.0, "kind": "crystal", "passed": false})
	for i in range(items.size() - 1, -1, -1):
		var it: Dictionary = items[i]
		it.y += speed * delta
		if it.y > H + 90.0:
			items.remove_at(i)
			continue
		var same_lane: bool = it.lane == lane and absf(cart_x - lane_x(lane)) < 70.0
		if it.kind == "crystal":
			if same_lane and absf(it.y - cart_y()) < 78.0:
				items.remove_at(i)
				ctx.add_score(15)
				ctx.sfx("coin", rng.randf_range(1.0, 1.25))
		else:
			if not it.passed and it.y > cart_y() + 60.0:
				it.passed = true
				ctx.add_score(5)
				if abs(it.lane - lane) == 1:
					ctx.add_score(10)  # near miss
					ctx.sfx("pop", 1.3)
			if same_lane and absf(it.y - cart_y()) < 72.0 and invuln <= 0.0:
				items.remove_at(i)
				lives -= 1
				invuln = 1.5
				ctx.sfx("hurt")
				ctx.set_hud("LIVES %d" % lives)
				if lives <= 0:
					ctx.end_game(ctx.score >= 400, "CART WRECKED")
					return

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		swipe_start = press_pos(event)
	elif event is InputEventScreenDrag:
		var d: Vector2 = press_pos(event) - swipe_start
		if absf(d.x) > 46.0:
			switch_lane(1 if d.x > 0 else -1)
			swipe_start = press_pos(event)
	elif is_release(event):
		var p := press_pos(event)
		if p.distance_to(swipe_start) < 30.0:
			switch_lane(-1 if p.x < W * 0.5 else 1)

func smoke_exercise() -> Dictionary:
	items.append({"lane": lane, "y": cart_y(), "kind": "crystal", "passed": false})
	var before: int = ctx.score
	process_game(0.016)
	switch_lane(1)
	return {"ok": ctx.score > before and lane == 2, "score": ctx.score}

func _draw() -> void:
	grad_bg(Color(0.16, 0.11, 0.07), Color(0.09, 0.06, 0.05))
	# tunnel walls
	for side in range(2):
		var bx := 0.0 if side == 0 else W - 44.0
		draw_rect(Rect2(bx, 0, 44, H), Color(0.23, 0.16, 0.11))
		for i in range(10):
			var y := fmod(i * 211.0 + ties_offset * 2.0, H + 90.0) - 45.0
			circ(Vector2(bx + 22, y), 20, Color(0.29, 0.20, 0.13))
	# tracks
	for l in range(3):
		var x := lane_x(l)
		draw_rect(Rect2(x - 62, 0, 124, H), Color(0.20, 0.15, 0.10))
		var y := -92.0 + ties_offset
		while y < H + 60:
			rr(Rect2(x - 56, y, 112, 20), Color(0.38, 0.26, 0.15), 5)
			y += 92.0
		draw_line(Vector2(x - 40, 0), Vector2(x - 40, H), Color(0.72, 0.74, 0.78), 7.0, true)
		draw_line(Vector2(x + 40, 0), Vector2(x + 40, H), Color(0.72, 0.74, 0.78), 7.0, true)
	# items
	for it in items:
		var p := Vector2(lane_x(it.lane), it.y)
		if it.kind == "crystal":
			var bob := sin(time * 5.0 + it.y * 0.02) * 4.0
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -40 + bob), p + Vector2(24, 6 + bob),
				p + Vector2(0, 40 + bob), p + Vector2(-24, 6 + bob)]), Color(0.47, 0.90, 1.0))
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -40 + bob), p + Vector2(24, 6 + bob),
				p + Vector2(0, 6 + bob)]), Color(0.80, 0.97, 1.0))
		else:
			rr(Rect2(p.x - 62, p.y - 34, 124, 68), Color(0.85, 0.30, 0.22), 10)
			for k in range(3):
				draw_colored_polygon(PackedVector2Array([
					p + Vector2(-62 + k * 46, 34), p + Vector2(-40 + k * 46, -34),
					p + Vector2(-18 + k * 46, -34), p + Vector2(-40 + k * 46, 34)]), Color(0.98, 0.92, 0.85))
			rr(Rect2(p.x - 62, p.y - 40, 124, 12), Color(0.45, 0.30, 0.17), 5)
	# cart
	var cp := Vector2(cart_x, cart_y() + sin(time * 16.0) * 2.0)
	var blink := invuln > 0.0 and int(time * 12.0) % 2 == 0
	if not blink:
		circ(cp + Vector2(0, -128), 66, Color(1.0, 0.78, 0.35, 0.14))  # headlamp glow
		draw_colored_polygon(PackedVector2Array([cp + Vector2(-64, -52), cp + Vector2(64, -52),
			cp + Vector2(48, 52), cp + Vector2(-48, 52)]), Color(0.59, 0.38, 0.20))
		rr(Rect2(cp.x - 70, cp.y - 66, 140, 24), Color(0.43, 0.27, 0.14), 8)
		for k in range(-1, 2):
			draw_colored_polygon(PackedVector2Array([cp + Vector2(k * 38, -104),
				cp + Vector2(k * 38 + 19, -58), cp + Vector2(k * 38 - 19, -58)]),
				Color(0.47, 0.90, 1.0) if k != 0 else Color(1.0, 0.71, 0.24))
		circ(cp + Vector2(0, -52), 13, Color(1.0, 0.90, 0.55))
		for dx in [-42.0, 42.0]:
			circ(cp + Vector2(dx, 66), 19, Color(0.24, 0.24, 0.28))
			circ(cp + Vector2(dx, 66), 8, Color(0.75, 0.77, 0.82))
	txt("DISTANCE %dm" % int(dist), W * 0.5, H - 28, 30, Color(1, 1, 1, 0.75))

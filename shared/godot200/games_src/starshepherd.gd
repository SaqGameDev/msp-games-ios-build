extends "res://scripts/game_base.gd"
## Star Shepherd — drag a gravity well, herd stars into the pen, avoid black holes.

var level: int = 1
var stars: Array = []       # {pos, vel, saved, lost}
var holes: Array = []       # {pos, r}
var pen := Vector2.ZERO
var pen_r: float = 96.0
var well_pos := Vector2.ZERO
var well_active: bool = false
var time_left: float = 75.0
var saved_count: int = 0
var need: int = 4

func meta() -> Dictionary:
	return {"title": "Star Shepherd", "tagline": "Herd the stars home.",
		"howto": ["Press and drag to place a gravity well.",
			"Stars curve toward your well - sling them into the golden pen.",
			"Black holes swallow stars. Keep them clear!",
			"Save enough stars before time runs out."],
		"bg": Color(0.03, 0.04, 0.16), "accent": Color(1.0, 0.89, 0.47), "accent2": Color(0.67, 0.59, 1.0)}

func start_game() -> void:
	level = 1
	_load_level()

func _load_level() -> void:
	var lrng := RandomNumberGenerator.new()
	lrng.seed = 9000 + level * 57
	pen = Vector2(W - 150.0, H * 0.5)
	pen_r = 96.0
	need = 3 + mini(level, 5)
	time_left = 75.0
	saved_count = 0
	well_active = false
	stars.clear()
	holes.clear()
	var total := need + 3
	for i in range(total):
		stars.append({"pos": Vector2(lrng.randf_range(90, W * 0.55), lrng.randf_range(top_pad + 70, H - 90)),
			"vel": Vector2(lrng.randf_range(-46, 46), lrng.randf_range(-46, 46)),
			"saved": false, "lost": false})
	var nh := mini(1 + level / 2, 4)
	for i in range(nh):
		holes.append({"pos": Vector2(lrng.randf_range(W * 0.38, W * 0.78), lrng.randf_range(top_pad + 90, H - 110)),
			"r": 40.0})
	ctx.set_hud("SKY %d/10  SAVED 0/%d" % [level, need])

func process_game(delta: float) -> void:
	super.process_game(delta)
	time_left -= delta
	if time_left <= 0.0:
		ctx.end_game(saved_count >= need, "DAWN BROKE")
		return
	for s in stars:
		if s.saved or s.lost:
			continue
		if well_active:
			var to_well: Vector2 = well_pos - s.pos
			var d := maxf(to_well.length(), 40.0)
			var pull := clampf(260000.0 / (d * d), 0.0, 900.0)
			s.vel += to_well.normalized() * pull * delta
		for h in holes:
			var to_hole: Vector2 = h.pos - s.pos
			var d := maxf(to_hole.length(), 30.0)
			s.vel += to_hole.normalized() * clampf(90000.0 / (d * d), 0.0, 620.0) * delta
			if d < h.r + 8.0:
				s.lost = true
				ctx.add_score(-40)
				ctx.sfx("hurt")
		s.vel *= pow(0.55, delta)  # gentle damping
		if s.vel.length() > 430.0:
			s.vel = s.vel.normalized() * 430.0
		s.pos += s.vel * delta
		# bounce off edges
		if s.pos.x < 36.0 or s.pos.x > W - 36.0:
			s.vel.x = -s.vel.x * 0.8
			s.pos.x = clampf(s.pos.x, 36.0, W - 36.0)
		if s.pos.y < top_pad + 34.0 or s.pos.y > H - 36.0:
			s.vel.y = -s.vel.y * 0.8
			s.pos.y = clampf(s.pos.y, top_pad + 34.0, H - 36.0)
		if s.pos.distance_to(pen) < pen_r - 12.0:
			s.saved = true
			saved_count += 1
			ctx.add_score(150)
			ctx.sfx("coin", 0.95 + saved_count * 0.06)
			ctx.set_hud("SKY %d/10  SAVED %d/%d" % [level, saved_count, need])
			if saved_count >= need:
				ctx.add_score(int(time_left) * 4)
				ctx.sfx("win")
				level += 1
				if level > 10:
					ctx.end_game(true, "ALL STARS HOME!")
				else:
					_load_level()
				return
	var remaining := 0
	for s in stars:
		if not s.saved and not s.lost:
			remaining += 1
	if saved_count + remaining < need:
		ctx.end_game(false, "TOO MANY STARS LOST")

func handle_input(event: InputEvent) -> void:
	if is_press(event) or event is InputEventScreenDrag:
		well_pos = press_pos(event)
		well_active = true
	elif is_release(event):
		well_active = false

func smoke_exercise() -> Dictionary:
	stars[0].pos = pen
	stars[0].vel = Vector2.ZERO
	var before := saved_count
	process_game(0.016)
	return {"ok": saved_count > before, "saved": saved_count, "score": ctx.score}

func _draw() -> void:
	grad_bg(Color(0.03, 0.04, 0.17), Color(0.10, 0.06, 0.27))
	for i in range(90):
		var sx := fmod(i * 173.0, W)
		var sy := fmod(i * 269.0, H)
		circ(Vector2(sx, sy), 1.8 + (i % 3), Color(1, 1, 1, 0.30 + 0.12 * sin(time * 2.0 + i)))
	# pen
	circ(pen, pen_r, Color(1.0, 0.89, 0.47, 0.12))
	ring(pen, pen_r, Color(1.0, 0.89, 0.47), 5.0)
	ring(pen, pen_r - 14.0, Color(1.0, 0.89, 0.47, 0.45), 3.0)
	txt("PEN", pen.x, pen.y + pen_r + 38, 30, Color(1.0, 0.89, 0.47))
	for i in range(saved_count):
		star(pen + Vector2(cos(i * 2.4) * 44.0, sin(i * 2.4) * 44.0), 17, Color(1.0, 0.89, 0.47))
	# black holes
	for h in holes:
		for k in range(3):
			draw_arc(h.pos, h.r + 16.0 + k * 15.0, time * (1.6 - k * 0.35) + k, time * (1.6 - k * 0.35) + k + 4.2,
				36, Color(0.67, 0.59, 1.0, 0.65 - k * 0.18), 6.0, true)
		circ(h.pos, h.r, Color(0.01, 0.01, 0.04))
		ring(h.pos, h.r, Color(0.85, 0.75, 1.0), 3.5)
	# gravity well
	if well_active:
		for k in range(3):
			var rr2 := 34.0 + k * 34.0 + sin(time * 7.0 - k) * 6.0
			ring(well_pos, rr2, Color(0.55, 0.90, 1.0, 0.75 - k * 0.22), 4.0)
		circ(well_pos, 11, Color(0.85, 0.97, 1.0))
	# stars
	for s in stars:
		if s.saved or s.lost:
			continue
		circ(s.pos, 34, Color(1.0, 0.89, 0.47, 0.16))
		star(s.pos, 25.0 + sin(time * 4.0 + s.pos.x * 0.02) * 2.5, Color(1.0, 0.89, 0.47), time * 0.7)
		circ(s.pos + Vector2(-6, -4), 3.2, Color(0.35, 0.26, 0.06))
		circ(s.pos + Vector2(6, -4), 3.2, Color(0.35, 0.26, 0.06))
	# time bar
	var mw := W - 320.0
	rr(Rect2(160, H - 46, mw, 17), Color(0, 0, 0, 0.45), 8)
	rr(Rect2(160, H - 46, mw * clampf(time_left / 75.0, 0.0, 1.0), 17),
		Color(0.67, 0.59, 1.0) if time_left > 15.0 else Color(1.0, 0.4, 0.35), 8)

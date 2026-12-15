extends "res://scripts/game_base.gd"
## Lantern Drift — drag to steer a lantern up a night river.

var lantern_x: float = 360.0
var target_x: float = 360.0
var speed: float = 260.0
var dist: float = 0.0
var lives: int = 3
var flame: float = 100.0
var invuln: float = 0.0
var spawn_t: float = 0.0
var level: int = 1
var rocks: Array = []      # {pos, r, rot, log}
var flies: Array = []      # {pos, golden, phase}
var streaks: Array = []    # {pos, len}
var dragging: bool = false

func meta() -> Dictionary:
	return {"title": "Lantern Drift", "tagline": "Guide the light. Dodge the dark.",
		"howto": ["Drag anywhere to steer your lantern.", "Collect fireflies to keep the flame alive.",
			"Golden fireflies are worth triple.", "Avoid rocks and logs - you have 3 lives."],
		"bg": Color(0.04, 0.16, 0.24), "accent": Color(1.0, 0.77, 0.25), "accent2": Color(0.47, 1.0, 0.75)}

func start_game() -> void:
	lantern_x = W * 0.5
	target_x = lantern_x
	speed = 260.0
	dist = 0.0
	lives = 3
	flame = 100.0
	invuln = 0.0
	spawn_t = 0.4
	level = 1
	rocks.clear()
	flies.clear()
	streaks.clear()
	for i in range(26):
		streaks.append({"pos": Vector2(rng.randf_range(70, W - 70), rng.randf_range(0, H)),
			"len": rng.randf_range(30, 90)})

func lantern_pos() -> Vector2:
	return Vector2(lantern_x, H * 0.74)

func process_game(delta: float) -> void:
	super.process_game(delta)
	level = 1 + int(dist / 900.0)
	speed = 260.0 + level * 34.0
	dist += speed * delta * 0.06
	flame -= delta * (2.6 + level * 0.35)
	invuln = maxf(0.0, invuln - delta)
	lantern_x = lerpf(lantern_x, target_x, minf(1.0, delta * 10.0))
	lantern_x = clampf(lantern_x, 84.0, W - 84.0)
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = rng.randf_range(0.55, 1.05) * clampf(300.0 / speed, 0.55, 1.0)
		if rng.randf() < 0.62:
			rocks.append({"pos": Vector2(rng.randf_range(100, W - 100), -70.0),
				"r": rng.randf_range(34, 58), "rot": rng.randf_range(0, TAU), "log": rng.randf() < 0.3})
		else:
			var gx := rng.randf_range(110, W - 110)
			for k in range(rng.randi_range(2, 4)):
				flies.append({"pos": Vector2(gx + rng.randf_range(-46, 46), -50.0 - k * 74.0),
					"golden": rng.randf() < 0.16, "phase": rng.randf_range(0, TAU)})
	var lp := lantern_pos()
	for s in streaks:
		s.pos.y += speed * delta * 1.15
		if s.pos.y > H + 40:
			s.pos = Vector2(rng.randf_range(70, W - 70), -40.0)
	for i in range(rocks.size() - 1, -1, -1):
		var r: Dictionary = rocks[i]
		r.pos.y += speed * delta
		r.rot += delta * 0.25
		if r.pos.y > H + 90:
			rocks.remove_at(i)
			ctx.add_score(2)
			continue
		if invuln <= 0.0 and lp.distance_to(r.pos) < r.r + 34.0:
			rocks.remove_at(i)
			lives -= 1
			invuln = 1.4
			flame = maxf(flame - 18.0, 1.0)
			ctx.sfx("hurt")
			if lives <= 0:
				ctx.end_game(false, "THE LIGHT WENT OUT")
				return
	for i in range(flies.size() - 1, -1, -1):
		var f: Dictionary = flies[i]
		f.pos.y += speed * delta * 0.92
		f.pos.x += sin(time * 3.0 + f.phase) * 26.0 * delta
		if f.pos.y > H + 50:
			flies.remove_at(i)
			continue
		if lp.distance_to(f.pos) < 62.0:
			flies.remove_at(i)
			flame = minf(100.0, flame + (16.0 if f.golden else 8.0))
			ctx.add_score(30 if f.golden else 10)
			ctx.sfx("coin" if f.golden else "pop", rng.randf_range(0.95, 1.15))
	ctx.set_hud("LIVES %d   LV %d" % [lives, level])
	if flame <= 0.0:
		ctx.end_game(false, "THE FLAME FADED")

func handle_input(event: InputEvent) -> void:
	if is_press(event) or event is InputEventScreenDrag:
		target_x = press_pos(event).x
		dragging = true
	elif is_release(event):
		dragging = false

func smoke_exercise() -> Dictionary:
	flies.append({"pos": lantern_pos(), "golden": true, "phase": 0.0})
	var before: int = ctx.score
	process_game(0.016)
	return {"ok": ctx.score > before, "score_before": before, "score_after": ctx.score}

func _draw() -> void:
	grad_bg(Color(0.04, 0.10, 0.21), Color(0.02, 0.24, 0.29))
	# banks
	for side in range(2):
		var bx := 0.0 if side == 0 else W - 56.0
		draw_rect(Rect2(bx, 0, 56, H), Color(0.05, 0.16, 0.10))
		for i in range(14):
			var y := fmod(i * 173.0 + dist * 22.0, H + 80.0) - 40.0
			circ(Vector2(bx + 28.0 + sin(i * 2.7) * 12.0, y), 30.0, Color(0.07, 0.22, 0.13))
	# water streaks
	for s in streaks:
		draw_line(s.pos, s.pos + Vector2(0, s.len), Color(0.55, 0.85, 0.95, 0.20), 4.0, true)
	# fireflies
	for f in flies:
		var p: Vector2 = f.pos
		var pulse := 0.75 + 0.25 * sin(time * 6.0 + f.phase)
		var col := Color(1.0, 0.85, 0.25) if f.golden else Color(0.62, 1.0, 0.72)
		circ(p, 26.0 * pulse, Color(col, 0.16))
		circ(p, 13.0 * pulse, Color(col, 0.35))
		circ(p, 6.5, col)
	# rocks and logs
	for r in rocks:
		var p: Vector2 = r.pos
		if r.log:
			var dir := Vector2(cos(r.rot), sin(r.rot))
			draw_line(p - dir * r.r * 1.5, p + dir * r.r * 1.5, Color(0.36, 0.23, 0.13), r.r * 0.72, true)
			circ(p - dir * r.r * 1.5, r.r * 0.36, Color(0.55, 0.38, 0.22))
			circ(p + dir * r.r * 1.5, r.r * 0.36, Color(0.55, 0.38, 0.22))
		else:
			var pts := PackedVector2Array()
			for k in range(8):
				var a: float = r.rot + k * TAU / 8.0
				var rad: float = r.r * (0.78 + 0.3 * absf(sin(k * 2.3)))
				pts.append(p + Vector2(cos(a), sin(a)) * rad)
			draw_colored_polygon(pts, Color(0.30, 0.34, 0.42))
			circ(p + Vector2(-r.r * 0.25, -r.r * 0.3), r.r * 0.34, Color(0.42, 0.47, 0.56))
	# lantern
	var lp := lantern_pos() + Vector2(0, sin(time * 2.2) * 6.0)
	var blink := invuln > 0.0 and int(time * 12.0) % 2 == 0
	if not blink:
		var glow_r := 120.0 + flame * 0.9 + sin(time * 7.0) * 8.0
		circ(lp, glow_r, Color(1.0, 0.75, 0.3, 0.10))
		circ(lp, glow_r * 0.62, Color(1.0, 0.8, 0.35, 0.14))
		rr(Rect2(lp.x - 40, lp.y - 56, 80, 112), Color(1.0, 0.67, 0.24), 34)
		rr(Rect2(lp.x - 29, lp.y - 44, 58, 88), Color(1.0, 0.84, 0.43), 26)
		var fh := 26.0 + flame * 0.34 + sin(time * 11.0) * 4.0
		draw_colored_polygon(PackedVector2Array([lp + Vector2(-13, 26), lp + Vector2(13, 26),
			lp + Vector2(0, 26 - fh)]), Color(1.0, 0.96, 0.78))
		rr(Rect2(lp.x - 24, lp.y - 72, 48, 18), Color(0.35, 0.20, 0.12), 6)
		rr(Rect2(lp.x - 24, lp.y + 54, 48, 18), Color(0.35, 0.20, 0.12), 6)
	# flame meter
	var mw := W - 240.0
	rr(Rect2(120, top_pad + 8, mw, 20), Color(0, 0, 0, 0.45), 10)
	var fc := Color(1.0, 0.77, 0.25) if flame > 30.0 else Color(1.0, 0.35, 0.25)
	rr(Rect2(120, top_pad + 8, mw * clampf(flame, 0, 100) / 100.0, 20), fc, 10)
	txt("FLAME", W * 0.5, top_pad + 52, 24, Color(1, 1, 1, 0.7))

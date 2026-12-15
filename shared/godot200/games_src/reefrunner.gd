extends "res://scripts/game_base.gd"
## Reef Runner — one-button swimmer through coral gates.

var fish_y: float = 360.0
var vy: float = 0.0
var gates: Array = []   # {x, gap_y, gap_h, scored}
var pearls: Array = []  # {pos, taken}
var bubbles: Array = []
var speed: float = 300.0
var started: bool = false
var dead: bool = false

func meta() -> Dictionary:
	return {"title": "Reef Runner", "tagline": "One tap. One reef. How far?",
		"howto": ["Tap anywhere to swim upward.",
			"Thread the gaps in the coral gates.",
			"Pearls on the risky line are worth 25.",
			"One brush with coral ends the run."],
		"bg": Color(0.03, 0.31, 0.43), "accent": Color(1.0, 0.59, 0.27), "accent2": Color(0.43, 1.0, 0.86)}

func fish_x() -> float:
	return W * 0.30

func start_game() -> void:
	fish_y = H * 0.5
	vy = 0.0
	speed = 300.0
	started = false
	dead = false
	gates.clear()
	pearls.clear()
	bubbles.clear()
	for i in range(4):
		_add_gate(W * 0.85 + i * 430.0)
	for i in range(30):
		bubbles.append({"pos": Vector2(rng.randf_range(0, W), rng.randf_range(0, H)),
			"r": rng.randf_range(3, 9), "sp": rng.randf_range(24, 70)})
	ctx.set_hud("TAP TO SWIM")

func _add_gate(x: float) -> void:
	var gap_h := clampf(300.0 - ctx.score * 0.12, 215.0, 300.0)
	var gap_y := rng.randf_range(top_pad + gap_h * 0.62, H - 110.0 - gap_h * 0.5)
	gates.append({"x": x, "gap_y": gap_y, "gap_h": gap_h, "scored": false})
	if rng.randf() < 0.75:
		pearls.append({"pos": Vector2(x + 40.0, gap_y), "taken": false})

func flap() -> void:
	if dead:
		return
	started = true
	vy = -460.0
	ctx.sfx("jump", rng.randf_range(0.95, 1.1))

func process_game(delta: float) -> void:
	super.process_game(delta)
	for b in bubbles:
		b.pos.y -= b.sp * delta
		b.pos.x -= speed * 0.25 * delta
		if b.pos.y < -16:
			b.pos = Vector2(rng.randf_range(0, W), H + 16.0)
	if not started:
		fish_y = H * 0.5 + sin(time * 2.4) * 22.0
		return
	speed = 300.0 + minf(ctx.score * 0.55, 190.0)
	vy += 1350.0 * delta
	vy = minf(vy, 720.0)
	fish_y += vy * delta
	var fx := fish_x()
	if fish_y < top_pad + 30.0:
		fish_y = top_pad + 30.0
		vy = maxf(vy, 0.0)
	if fish_y > H - 64.0:
		_die()
		return
	for i in range(gates.size() - 1, -1, -1):
		var g: Dictionary = gates[i]
		g.x -= speed * delta
		if not g.scored and g.x + 46.0 < fx:
			g.scored = true
			ctx.add_score(10)
			ctx.sfx("coin", 1.15)
			ctx.set_hud("GATES %d" % (ctx.score / 10))
		if g.x < -140.0:
			gates.remove_at(i)
			_add_gate(gates[gates.size() - 1].x + 430.0 if gates.size() > 0 else W + 200.0)
			continue
		# collision with coral columns (fish radius 30, gate width 92)
		if absf(fx - (g.x + 46.0)) < 46.0 + 26.0:
			var top_edge: float = g.gap_y - g.gap_h * 0.5
			var bot_edge: float = g.gap_y + g.gap_h * 0.5
			if fish_y - 26.0 < top_edge or fish_y + 26.0 > bot_edge:
				_die()
				return
	for p in pearls:
		if p.taken:
			continue
		p.pos.x -= speed * delta
		if Vector2(fx, fish_y).distance_to(p.pos) < 52.0:
			p.taken = true
			ctx.add_score(25)
			ctx.sfx("coin")

func _die() -> void:
	if dead:
		return
	dead = true
	ctx.sfx("hurt")
	ctx.end_game(ctx.score >= 200, "WIPED OUT ON THE REEF")

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		flap()

func smoke_exercise() -> Dictionary:
	flap()
	var y0 := fish_y
	for i in range(30):
		process_game(1.0 / 60.0)
	return {"ok": started and absf(fish_y - y0) > 4.0, "score": ctx.score}

func _coral(x: float, y0: float, y1: float, flip: bool) -> void:
	if y1 - y0 < 8.0:
		return
	var cols := [Color(1.0, 0.45, 0.55), Color(1.0, 0.59, 0.27), Color(0.85, 0.40, 0.75)]
	rr(Rect2(x, y0, 92, y1 - y0), Color(0.72, 0.32, 0.42), 22)
	var yy := y0 + 34.0
	var k := 0
	while yy < y1 - 16.0:
		circ(Vector2(x + 24.0 + (k % 3) * 22.0, yy), 17.0, cols[k % 3])
		circ(Vector2(x + 66.0 - (k % 2) * 20.0, yy + 20.0), 13.0, cols[(k + 1) % 3])
		yy += 58.0
		k += 1
	var edge_y := y1 if flip else y0
	for i in range(4):
		circ(Vector2(x + 14.0 + i * 22.0, edge_y), 15.0, Color(1.0, 0.62, 0.66))

func _draw() -> void:
	grad_bg(Color(0.05, 0.45, 0.62), Color(0.02, 0.20, 0.40))
	# light rays
	for i in range(5):
		var rx := fmod(i * 330.0 - time * 26.0, W + 300.0) - 150.0
		draw_colored_polygon(PackedVector2Array([Vector2(rx, 0), Vector2(rx + 90, 0),
			Vector2(rx + 230, H), Vector2(rx + 60, H)]), Color(1, 1, 1, 0.055))
	for b in bubbles:
		ring(b.pos, b.r, Color(0.85, 0.97, 1.0, 0.55), 2.0)
	# seabed
	draw_rect(Rect2(0, H - 46, W, 46), Color(0.85, 0.74, 0.48))
	for i in range(16):
		var sx := fmod(i * 173.0 - time * speed * 0.9, W + 80.0) - 40.0
		circ(Vector2(sx, H - 40), 22, Color(0.78, 0.66, 0.40))
	# gates
	for g in gates:
		var top_edge: float = g.gap_y - g.gap_h * 0.5
		var bot_edge: float = g.gap_y + g.gap_h * 0.5
		_coral(g.x, top_pad - 30.0, top_edge, true)
		_coral(g.x, bot_edge, H - 30.0, false)
	# pearls
	for p in pearls:
		if p.taken:
			continue
		circ(p.pos, 21.0 + sin(time * 5.0) * 2.5, Color(1, 1, 1, 0.22))
		circ(p.pos, 13.0, Color(0.98, 0.96, 0.92))
		circ(p.pos + Vector2(-4, -4), 4.5, Color.WHITE)
	# fish
	var fp := Vector2(fish_x(), fish_y)
	var tilt := clampf(vy / 900.0, -0.5, 0.75) if started else sin(time * 2.4) * 0.08
	var dir := Vector2(cos(tilt), sin(tilt))
	var side := Vector2(-dir.y, dir.x)
	var tail_wave := sin(time * 14.0) * 12.0
	draw_colored_polygon(PackedVector2Array([fp - dir * 34.0,
		fp - dir * 74.0 + side * (30.0 + tail_wave), fp - dir * 74.0 - side * (30.0 - tail_wave)]),
		Color(0.92, 0.46, 0.18))
	var body := PackedVector2Array()
	for k in range(20):
		var a := k * TAU / 20.0
		body.append(fp + dir * cos(a) * 48.0 + side * sin(a) * 31.0)
	draw_colored_polygon(body, Color(1.0, 0.59, 0.27))
	draw_colored_polygon(PackedVector2Array([fp + dir * 6.0 - side * 26.0,
		fp - dir * 22.0 - side * 48.0, fp - dir * 30.0 - side * 20.0]), Color(0.92, 0.46, 0.18))
	circ(fp + dir * 24.0 - side * 9.0, 10.0, Color.WHITE)
	circ(fp + dir * 27.0 - side * 9.0, 5.5, Color(0.05, 0.12, 0.20))
	draw_arc(fp + dir * 8.0, 26.0, tilt - 0.9, tilt + 0.9, 20, Color(0.43, 1.0, 0.86), 6.0, true)
	if not started:
		txt("TAP TO SWIM", W * 0.5, H * 0.72, 46, Color.WHITE)

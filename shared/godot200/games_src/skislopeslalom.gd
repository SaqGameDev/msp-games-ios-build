extends "res://scripts/game_base.gd"
## Ski Slope Slalom — portrait 720x1280. You carve downhill automatically;
## drag to steer through alternating red and blue gates. Clean gates score,
## missed gates cost time, trees and rocks cost crashes. Beat the clock on
## 5 courses that get faster, tighter and more crowded.

var level: int = 1
var distance: float = 0.0
var course_len: float = 14000.0
var speed: float = 475.0
var skier_x: float = 360.0
var target_x: float = 360.0
var skier_vx: float = 0.0
var gates: Array = []      # {dist, cx, col, state} state 0 pending 1 clean 2 missed 3 pole
var obstacles: Array = []  # {dist, x, kind, done} kind 0 tree 1 rock
var gates_clean: int = 0
var gates_missed: int = 0
var crashes: int = 0
var time_left: float = 40.0
var slow_t: float = 0.0
var shake_t: float = 0.0
var state: String = "run"  # run | banner
var state_t: float = 0.0
var dragging: bool = false
var track: Array = []  # Vector2 snow-track points, scrolling down
var track_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []  # {pos, vel, t, col}

const SKIER_Y_OFF: float = 360.0

func meta() -> Dictionary:
	return {"title": "Ski Slope Slalom", "tagline": "Carve the gates. Dodge the pines.",
		"howto": ["Drag left and right to steer your skier.",
			"Thread every red and blue gate for points.",
			"Missed gates cost 3 seconds. 3 crashes ends the run.",
			"Finish 5 courses before the clock runs out!"],
		"bg": Color(0.72, 0.84, 0.98), "accent": Color(0.92, 0.32, 0.28),
		"accent2": Color(0.25, 0.52, 0.92)}

func skier_y() -> float:
	return H - SKIER_Y_OFF

func gate_half() -> float:
	return 108.0 - float(level) * 6.0

func start_game() -> void:
	level = 1
	_load_course()

func _load_course() -> void:
	distance = 0.0
	skier_x = W * 0.5
	target_x = W * 0.5
	skier_vx = 0.0
	gates_clean = 0
	gates_missed = 0
	crashes = 0
	slow_t = 0.0
	shake_t = 0.0
	state = "run"
	track = []
	particles = []
	var crng := RandomNumberGenerator.new()
	crng.seed = 4200 + level * 977
	gates = []
	var gate_count: int = 14 + level * 2
	var cx: float = W * 0.5
	for i in range(gate_count):
		cx = clampf(cx + crng.randf_range(-235.0, 235.0), 168.0, W - 168.0)
		gates.append({"dist": 950.0 + float(i) * 760.0, "cx": cx,
			"col": i % 2, "state": 0})
	course_len = 950.0 + float(gate_count) * 760.0 + 650.0
	obstacles = []
	var obs_count: int = 10 + level * 3
	for i in range(obs_count):
		var od: float = crng.randf_range(700.0, course_len - 500.0)
		var near_gate: bool = false
		for g_v in gates:
			var g: Dictionary = g_v
			if absf(float(g["dist"]) - od) < 210.0:
				near_gate = true
		if near_gate:
			continue
		obstacles.append({"dist": od, "x": crng.randf_range(95.0, W - 95.0),
			"kind": crng.randi_range(0, 1), "done": false})
	speed = 430.0 + float(level) * 45.0
	time_left = course_len / speed * 1.15 + 4.0
	msg = "Course %d: %d gates. Drag to steer!" % [level, gate_count]
	if level == 3:
		msg = "Course 3: tighter gates, more trees!"
	elif level == 5:
		msg = "Final course: full speed. Hold your nerve!"
	msg_t = 3.2
	_update_hud()

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("COURSE %d/5   GATES %d   TIME %d" % [level, gates_clean,
		maxi(0, int(ceil(time_left)))])

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220),
			rng.randf_range(-240, 60)), "t": 0.0, "col": col})

func _crash(reason: String) -> void:
	crashes += 1
	slow_t = 1.15
	shake_t = 0.55
	ctx.sfx("hurt")
	ctx.sfx("hit", 0.8)
	_burst(Vector2(skier_x, skier_y()), Color(1, 1, 1), 16)
	msg = "%s Crash %d of 3!" % [reason, crashes]
	msg_t = 1.9
	if crashes >= 3:
		ctx.end_game(false, "WRECKED ON COURSE %d" % level)
	_update_hud()

func _finish() -> void:
	var bonus: int = 250 + level * 120 + int(time_left) * 15
	ctx.add_score(bonus)
	ctx.sfx("win")
	msg = "Finish! %d clean gates. Bonus +%d" % [gates_clean, bonus]
	msg_t = 2.0
	state = "banner"
	state_t = 2.1
	_burst(Vector2(skier_x, skier_y() - 60), Color(0.92, 0.35, 0.32), 14)
	_burst(Vector2(skier_x, skier_y() - 60), Color(0.30, 0.58, 0.98), 14)
	_burst(Vector2(skier_x, skier_y() - 60), Color(1.0, 0.85, 0.30), 12)

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if shake_t > 0.0:
		shake_t -= delta
	var kept_p: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 540.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.85:
			kept_p.append(d)
	particles = kept_p
	if state == "banner":
		# glide to a stop under the finish arch
		distance += speed * 0.35 * delta
		state_t -= delta
		if state_t <= 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "SLALOM CHAMPION!")
			else:
				_load_course()
		return
	# speed builds down the course; crashes scrub it off
	var base_speed: float = 430.0 + float(level) * 45.0 \
		+ clampf(distance / course_len, 0.0, 1.0) * 95.0
	if slow_t > 0.0:
		slow_t -= delta
		speed = base_speed * 0.42
	else:
		speed = base_speed
	var prev_dist: float = distance
	distance += speed * delta
	time_left -= delta
	if time_left <= 0.0:
		ctx.end_game(false, "OUT OF TIME ON COURSE %d" % level)
		return
	# steering toward the finger
	skier_vx = clampf((target_x - skier_x) * 7.0, -690.0, 690.0)
	skier_x = clampf(skier_x + skier_vx * delta, 58.0, W - 58.0)
	if absf(skier_vx) > 210.0 and rng.randf() < 0.65:
		var spray_dir: float = -1.0 if skier_vx > 0.0 else 1.0
		particles.append({"pos": Vector2(skier_x + spray_dir * 16.0, skier_y() + 34.0),
			"vel": Vector2(spray_dir * rng.randf_range(90.0, 240.0),
				rng.randf_range(60.0, 190.0)), "t": 0.0, "col": Color(1, 1, 1)})
	# snow tracks scroll away behind the skier
	track_t -= delta
	if track_t <= 0.0:
		track_t = 0.035
		track.append(Vector2(skier_x, skier_y() + 40.0))
	var kept_track: Array = []
	for tp_v in track:
		var tp: Vector2 = tp_v
		tp.y += speed * delta
		if tp.y < H + 30.0:
			kept_track.append(tp)
	track = kept_track
	# gates
	for i in range(gates.size()):
		var g: Dictionary = gates[i]
		if int(g["state"]) != 0:
			continue
		var gd: float = g["dist"]
		if prev_dist < gd and distance >= gd:
			var cx: float = g["cx"]
			var off: float = absf(skier_x - cx)
			if off <= gate_half() - 14.0:
				g["state"] = 1
				gates_clean += 1
				var gained: int = 100
				if off < 34.0:
					gained += 50
					msg = "Perfect line! +%d" % gained
					ctx.sfx("coin")
				else:
					msg = "Clean gate! +%d" % gained
					ctx.sfx("good", rng.randf_range(0.95, 1.15))
				ctx.add_score(gained)
				msg_t = 1.2
				_burst(Vector2(cx, skier_y() - 30), Color(0.55, 0.95, 0.65), 7)
			elif off <= gate_half() + 24.0:
				g["state"] = 3
				gates[i] = g
				_crash("Clipped the pole!")
				continue
			else:
				g["state"] = 2
				gates_missed += 1
				time_left -= 3.0
				msg = "Gate missed! -3 seconds (%d missed)" % gates_missed
				msg_t = 1.7
				ctx.sfx("bad")
				if gates_missed >= 4:
					ctx.end_game(false, "TOO MANY MISSED GATES")
			gates[i] = g
			_update_hud()
	# obstacles
	for i in range(obstacles.size()):
		var o: Dictionary = obstacles[i]
		if bool(o["done"]):
			continue
		var od: float = o["dist"]
		if prev_dist < od and distance >= od:
			o["done"] = true
			obstacles[i] = o
			var ox: float = o["x"]
			var off2: float = absf(skier_x - ox)
			if off2 < 44.0:
				var reason: String = "Into a pine!" if int(o["kind"]) == 0 else "Rock strike!"
				_crash(reason)
			elif off2 < 84.0:
				ctx.add_score(25)
				msg = "Near miss! +25"
				msg_t = 1.1
				ctx.sfx("power", 1.25)
	if distance >= course_len:
		_finish()
	_update_hud()

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		dragging = true
		target_x = clampf(press_pos(event).x, 58.0, W - 58.0)
	elif event is InputEventScreenDrag and dragging:
		target_x = clampf(press_pos(event).x, 58.0, W - 58.0)
	elif is_release(event):
		dragging = false

func smoke_exercise() -> Dictionary:
	# Line the skier up on the next gate, clear nearby obstacles, then step
	# the run until the gate is threaded and verify it registered clean.
	var gate_idx: int = -1
	for i in range(gates.size()):
		var g: Dictionary = gates[i]
		if int(g["state"]) == 0:
			gate_idx = i
			break
	if gate_idx < 0:
		return {"ok": false}
	var gate: Dictionary = gates[gate_idx]
	var gate_dist: float = gate["dist"]
	var gate_cx: float = gate["cx"]
	distance = gate_dist - 280.0
	skier_x = gate_cx
	target_x = gate_cx
	for i in range(obstacles.size()):
		var o: Dictionary = obstacles[i]
		if absf(float(o["dist"]) - gate_dist) < 560.0:
			o["done"] = true
			obstacles[i] = o
	var before_clean: int = gates_clean
	var before_score: int = ctx.score
	for i in range(140):
		process_game(1.0 / 60.0)
		if gates_clean > before_clean:
			break
	var ok: bool = gates_clean > before_clean and ctx.score > before_score
	return {"ok": ok, "gates_clean": gates_clean, "distance": int(distance),
		"level": level, "score": ctx.score}

# --- drawing ---
func _draw_pine(p: Vector2, s: float) -> void:
	circ(p + Vector2(6, 34) * s, 30.0 * s, Color(0.55, 0.68, 0.88, 0.45))
	rr(Rect2(p + Vector2(-6, 8) * s, Vector2(12, 34) * s), Color(0.42, 0.29, 0.17), 5)
	for i in range(3):
		var wdt: float = (52.0 - float(i) * 13.0) * s
		var top_y: float = p.y - (18.0 + float(i) * 34.0) * s
		var bot_y: float = top_y + 52.0 * s
		draw_colored_polygon(PackedVector2Array([Vector2(p.x, top_y),
			Vector2(p.x - wdt, bot_y), Vector2(p.x + wdt, bot_y)]),
			Color(0.16, 0.44, 0.30).lightened(float(i) * 0.07))
		draw_colored_polygon(PackedVector2Array([Vector2(p.x, top_y),
			Vector2(p.x - wdt * 0.45, top_y + 30.0 * s),
			Vector2(p.x + wdt * 0.45, top_y + 30.0 * s)]), Color(0.96, 0.98, 1.0, 0.85))

func _draw_rock(p: Vector2, s: float) -> void:
	circ(p + Vector2(6, 22) * s, 34.0 * s, Color(0.55, 0.68, 0.88, 0.45))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-42, 26) * s,
		p + Vector2(-30, -14) * s, p + Vector2(-4, -34) * s,
		p + Vector2(30, -20) * s, p + Vector2(44, 26) * s]), Color(0.52, 0.56, 0.64))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-30, -14) * s,
		p + Vector2(-4, -34) * s, p + Vector2(16, -8) * s,
		p + Vector2(-8, 4) * s]), Color(0.68, 0.72, 0.80))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-16, -26) * s,
		p + Vector2(-4, -34) * s, p + Vector2(12, -24) * s,
		p + Vector2(0, -14) * s]), Color(0.96, 0.98, 1.0))

func _draw_gate(g: Dictionary, sy: float) -> void:
	var cx: float = g["cx"]
	var col: Color = Color(0.92, 0.30, 0.27) if int(g["col"]) == 0 else Color(0.24, 0.50, 0.94)
	var gstate: int = g["state"]
	if gstate == 2:
		col = Color(0.62, 0.66, 0.74, 0.65)
	elif gstate == 1:
		col = Color(0.38, 0.85, 0.48)
	var half: float = gate_half()
	# faint racing line through the gap
	if gstate == 0:
		draw_line(Vector2(cx - half, sy), Vector2(cx + half, sy),
			Color(col.r, col.g, col.b, 0.30), 7.0, true)
	for side in [-1.0, 1.0]:
		var px: float = cx + side * half
		circ(Vector2(px + 5, sy + 30), 17, Color(0.55, 0.68, 0.88, 0.45))
		draw_line(Vector2(px, sy - 58), Vector2(px, sy + 30), col, 9.0, true)
		draw_line(Vector2(px, sy - 58), Vector2(px, sy - 30), Color.WHITE, 9.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(px, sy - 58),
			Vector2(px - side * 40.0, sy - 44), Vector2(px, sy - 30)]), col)
		circ(Vector2(px, sy - 60), 7, col)

func _draw_skier(shake: Vector2) -> void:
	var p: Vector2 = Vector2(skier_x, skier_y()) + shake
	var lean: float = clampf(skier_vx / 690.0, -1.0, 1.0)
	circ(p + Vector2(8, 44), 46, Color(0.55, 0.68, 0.88, 0.50))
	# skis angled into the carve
	for side in [-1.0, 1.0]:
		var ski_top: Vector2 = p + Vector2(side * 17.0 + lean * 26.0, -58)
		var ski_bot: Vector2 = p + Vector2(side * 17.0 - lean * 10.0, 58)
		draw_line(ski_bot, ski_top, Color(0.92, 0.35, 0.28), 9.0, true)
		draw_line(ski_top, ski_top + Vector2(lean * 10.0, -13), Color(0.92, 0.35, 0.28), 9.0, true)
	# legs + boots
	draw_line(p + Vector2(-13, 6), p + Vector2(-17 + lean * 8.0, 34),
		Color(0.16, 0.20, 0.38), 15.0, true)
	draw_line(p + Vector2(13, 6), p + Vector2(17 + lean * 8.0, 34),
		Color(0.16, 0.20, 0.38), 15.0, true)
	# torso leaning into the turn
	var chest: Vector2 = p + Vector2(lean * 20.0, -34)
	draw_line(p + Vector2(0, 12), chest, Color(0.94, 0.48, 0.16), 40.0, true)
	draw_line(p + Vector2(0, 2), chest + Vector2(0, 8), Color(0.98, 0.78, 0.22), 40.0, true)
	txt("7", chest.x, chest.y + 14, 30, Color(0.30, 0.18, 0.08), 56)
	# arms + poles
	var hand_l: Vector2 = chest + Vector2(-46, 20)
	var hand_r: Vector2 = chest + Vector2(46, 20)
	draw_line(chest, hand_l, Color(0.94, 0.48, 0.16), 13.0, true)
	draw_line(chest, hand_r, Color(0.94, 0.48, 0.16), 13.0, true)
	draw_line(hand_l, hand_l + Vector2(-16 - lean * 22.0, 52), Color(0.35, 0.38, 0.46), 5.0, true)
	draw_line(hand_r, hand_r + Vector2(16 - lean * 22.0, 52), Color(0.35, 0.38, 0.46), 5.0, true)
	circ(hand_l, 10, Color(0.20, 0.24, 0.40))
	circ(hand_r, 10, Color(0.20, 0.24, 0.40))
	# helmet + goggles
	var head: Vector2 = chest + Vector2(lean * 8.0, -40)
	circ(head, 25, Color(0.92, 0.30, 0.27))
	draw_arc(head + Vector2(0, 4), 25, PI * 0.08, PI * 0.92, 22, Color.WHITE, 9.0, true)
	rr(Rect2(head + Vector2(-21, -8), Vector2(42, 15)), Color(0.16, 0.30, 0.52), 7)
	rr(Rect2(head + Vector2(-17, -5), Vector2(16, 8)), Color(0.55, 0.85, 1.0), 4)

func _draw() -> void:
	if ctx == null:
		return
	grad_bg(Color(0.78, 0.88, 0.99), Color(0.94, 0.97, 1.0))
	var shake := Vector2.ZERO
	if shake_t > 0.0:
		shake = Vector2(sin(time * 56.0) * 9.0 * shake_t, cos(time * 47.0) * 6.0 * shake_t)
	# piste with scrolling edge lines and corduroy stripes
	draw_rect(Rect2(56, 0, W - 112, H), Color(0.97, 0.99, 1.0))
	var stripe_off: float = fposmod(distance, 150.0)
	var sy2: float = -150.0 + stripe_off
	while sy2 < H + 60.0:
		draw_rect(Rect2(56, sy2, W - 112, 62), Color(0.90, 0.94, 1.0, 0.65))
		sy2 += 150.0
	for edge_x in [56.0, W - 56.0]:
		draw_line(Vector2(edge_x, 0), Vector2(edge_x, H), Color(0.55, 0.72, 0.95), 6.0)
		var dash_y: float = -90.0 + fposmod(distance, 120.0)
		while dash_y < H + 40.0:
			rr(Rect2(edge_x - 5, dash_y, 10, 52), Color(0.92, 0.38, 0.32), 5)
			dash_y += 120.0
	# background pines rushing past the piste edges
	for i in range(16):
		var py: float = fposmod(float(i) * 211.0 - distance * 0.96, H + 240.0) - 120.0
		var left_side: bool = i % 2 == 0
		var px: float = 26.0 + fposmod(float(i) * 37.0, 22.0) if left_side \
			else W - 26.0 - fposmod(float(i) * 41.0, 22.0)
		_draw_pine(Vector2(px, py) + shake, 0.72 + float(i % 3) * 0.16)
	# snow sparkles
	for i in range(42):
		var spx: float = 76.0 + fposmod(float(i) * 89.7, W - 152.0)
		var spy: float = fposmod(float(i) * 157.3 - distance, H + 40.0) - 20.0
		var tw: float = 0.35 + 0.35 * sin(time * 3.0 + float(i) * 1.7)
		circ(Vector2(spx, spy), 3.2, Color(0.72, 0.84, 1.0, tw))
	# tracks
	for i in range(track.size() - 1):
		var a: Vector2 = track[i]
		var b: Vector2 = track[i + 1]
		draw_line(a + Vector2(-15, 0), b + Vector2(-15, 0), Color(0.78, 0.86, 0.98), 5.0)
		draw_line(a + Vector2(15, 0), b + Vector2(15, 0), Color(0.78, 0.86, 0.98), 5.0)
	# finish arch
	var finish_y: float = skier_y() - (course_len - distance)
	if finish_y > -180.0 and finish_y < H + 120.0:
		for side_x in [86.0, W - 86.0]:
			draw_line(Vector2(side_x, finish_y - 150), Vector2(side_x, finish_y + 40),
				Color(0.25, 0.52, 0.92), 16.0, true)
		rr(Rect2(78, finish_y - 178, W - 156, 58), Color(0.14, 0.20, 0.42), 14)
		txt("FINISH", W * 0.5, finish_y - 136, 42, Color.WHITE, 420)
		for i in range(12):
			var check_col: Color = Color(0.12, 0.12, 0.16) if i % 2 == 0 else Color.WHITE
			draw_rect(Rect2(86.0 + float(i) * (W - 172.0) / 12.0, finish_y - 112,
				(W - 172.0) / 12.0, 20), check_col)
	# gates + obstacles, far to near
	for g_v in gates:
		var g: Dictionary = g_v
		var gy: float = skier_y() - (float(g["dist"]) - distance)
		if gy > -140.0 and gy < H + 140.0:
			_draw_gate(g, gy)
	for o_v in obstacles:
		var o: Dictionary = o_v
		var oy: float = skier_y() - (float(o["dist"]) - distance)
		if oy > -160.0 and oy < H + 160.0:
			if int(o["kind"]) == 0:
				_draw_pine(Vector2(float(o["x"]), oy) + shake, 1.12)
			else:
				_draw_rock(Vector2(float(o["x"]), oy) + shake, 1.05)
	# next-gate guide arrow
	for g_v in gates:
		var g2: Dictionary = g_v
		if int(g2["state"]) == 0:
			var gy2: float = skier_y() - (float(g2["dist"]) - distance)
			if gy2 < top_pad + 40.0:
				var ax: float = clampf(float(g2["cx"]), 90.0, W - 90.0)
				var acol: Color = Color(0.92, 0.30, 0.27) if int(g2["col"]) == 0 \
					else Color(0.24, 0.50, 0.94)
				var bob2: float = sin(time * 5.0) * 5.0
				draw_colored_polygon(PackedVector2Array([
					Vector2(ax, top_pad + 58 + bob2), Vector2(ax - 20, top_pad + 26 + bob2),
					Vector2(ax + 20, top_pad + 26 + bob2)]), acol)
			break
	_draw_skier(shake)
	# speed lines at pace
	if speed > 560.0 and state == "run":
		for i in range(7):
			var lx: float = 90.0 + fposmod(float(i) * 113.0, W - 180.0)
			var ly: float = fposmod(float(i) * 263.0 - distance * 1.7, H + 200.0) - 100.0
			draw_line(Vector2(lx, ly), Vector2(lx, ly + 74),
				Color(0.62, 0.76, 0.98, 0.5), 5.0, true)
	# progress bar + crash markers
	var pbar := Rect2(60, top_pad + 16, W - 120, 20)
	rr(pbar, Color(0.14, 0.24, 0.46, 0.55), 10)
	var frac: float = clampf(distance / course_len, 0.0, 1.0)
	rr(Rect2(pbar.position + Vector2(3, 3), Vector2((pbar.size.x - 6) * frac, 14)),
		Color(0.30, 0.62, 0.98), 7)
	circ(Vector2(pbar.position.x + pbar.size.x * frac, pbar.get_center().y), 13,
		Color(0.92, 0.35, 0.30))
	ring(Vector2(pbar.position.x + pbar.size.x * frac, pbar.get_center().y), 13,
		Color.WHITE, 3.0)
	txt("FINISH", W - 118, top_pad + 62, 22, Color(0.20, 0.34, 0.60), 110)
	txt("%d km/h" % int(speed * 0.115), 140, top_pad + 62, 26,
		Color(0.20, 0.34, 0.60), 160)
	for i in range(3):
		var cpos: Vector2 = Vector2(W * 0.5 - 52.0 + float(i) * 52.0, top_pad + 62)
		var ccol: Color = Color(0.92, 0.32, 0.28) if i < crashes else Color(0.55, 0.68, 0.88, 0.6)
		circ(cpos, 17, Color(1, 1, 1, 0.75))
		draw_line(cpos + Vector2(-8, -8), cpos + Vector2(8, 8), ccol, 6.0, true)
		draw_line(cpos + Vector2(8, -8), cpos + Vector2(-8, 8), ccol, 6.0, true)
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.85
		circ(pos, 8.0 * a + 2.5, Color(col.r, col.g, col.b, a))
	# message / hint pill
	var pill := Rect2(80, H - 72, W - 160, 54)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.12, 0.24, 0.46, 0.94), 18)
		txt(msg, W * 0.5, H - 37, 27, Color.WHITE, W - 180)
	elif state == "run":
		rr(pill, Color(0.12, 0.24, 0.46, 0.55), 18)
		txt("Drag to carve through the gates!", W * 0.5, H - 37, 27,
			Color.WHITE, W - 180)
	if state == "banner":
		txt("COURSE CLEAR!", W * 0.5, H * 0.44, 62, Color(0.20, 0.62, 0.34), 640)

extends "res://scripts/game_base.gd"
## Tiny Lighthouse Keeper — sweep the beam to guide ships past the rocks.

const ROCKS := [Vector2(470, 300), Vector2(650, 470), Vector2(820, 250),
	Vector2(950, 430), Vector2(560, 580), Vector2(1020, 590)]
const LANES := [205.0, 315.0, 425.0, 535.0]
const SAILS := [Color(0.96, 0.92, 0.84), Color(0.95, 0.55, 0.45),
	Color(0.50, 0.80, 0.95), Color(0.98, 0.80, 0.40)]

var night: int = 1
var lives: int = 3
var guided: int = 0
var total_guided: int = 0
var beam_angle: float = -0.15
var target_angle: float = -0.15
var ships: Array = []  # {pos, lane_y, drift, dir, speed, variant, phase, lit}
var fogs: Array = []  # {pos, r, speed}
var particles: Array = []  # {pos, vel, t, col}
var floaters: Array = []  # {pos, text, col, t}
var spawn_t: float = 0.0
var banner: String = ""
var banner_t: float = 0.0

func meta() -> Dictionary:
	return {"title": "Tiny Lighthouse Keeper", "tagline": "Keep them in the light.",
		"howto": ["Drag to sweep the lighthouse beam.",
			"Ships in the light steer safely to harbor.",
			"Ships left in the dark drift onto the rocks.",
			"Guide 10 ships a night. Endless nights - 0 lives ends it."],
		"bg": Color(0.04, 0.08, 0.20), "accent": Color(1.0, 0.85, 0.40), "accent2": Color(0.45, 0.85, 0.95)}

func lamp_pos() -> Vector2:
	return Vector2(238.0, 392.0)

func start_game() -> void:
	night = 1
	lives = 3
	guided = 0
	total_guided = 0
	beam_angle = -0.15
	target_angle = -0.15
	ships.clear()
	fogs.clear()
	particles.clear()
	floaters.clear()
	spawn_t = 2.2
	banner = "NIGHT 1"
	banner_t = 2.0
	_spawn_ship(360.0)
	_spawn_ship(90.0)
	ctx.set_hud("NIGHT 1   SHIPS 0/10   LIVES 3")

func _spawn_ship(x: float = -70.0) -> void:
	var lane_y: float = LANES[rng.randi_range(0, LANES.size() - 1)]
	var dir := 1.0
	var best := 1.0e9
	for rock in ROCKS:
		if rock.x > x and rock.x - x < best:
			best = rock.x - x
			dir = 1.0 if rock.y >= lane_y else -1.0
	ships.append({"pos": Vector2(x, lane_y), "lane_y": lane_y, "drift": 0.0,
		"dir": dir, "speed": 50.0 + float(night) * 6.0 + rng.randf_range(0.0, 18.0),
		"variant": rng.randi_range(0, 3), "phase": rng.randf_range(0.0, TAU), "lit": false})

func _spawn_fog() -> void:
	fogs.append({"pos": Vector2(rng.randf_range(520.0, 1120.0), rng.randf_range(190.0, 560.0)),
		"r": rng.randf_range(85.0, 140.0), "speed": rng.randf_range(7.0, 15.0)})

func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return p.distance_to(a + ab * t)

func _is_lit(pos: Vector2) -> bool:
	var lamp := lamp_pos()
	if lamp.distance_to(pos) > 1140.0:
		return false
	var diff := absf(angle_difference(beam_angle, lamp.angle_to_point(pos)))
	if diff > 0.17:
		return false
	for f in fogs:
		if _seg_dist(f.pos, lamp, pos) < float(f.r) * 0.72:
			return false
	return true

func _add_floater(pos: Vector2, text: String, col: Color) -> void:
	floaters.append({"pos": pos, "text": text, "col": col, "t": 1.2})

func _burst(pos: Vector2) -> void:
	for i in range(22):
		var a := rng.randf_range(0.0, TAU)
		particles.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * rng.randf_range(45.0, 165.0),
			"t": rng.randf_range(0.5, 1.0),
			"col": Color(1.0, 0.62, 0.30) if i % 2 == 0 else Color(0.85, 0.90, 0.95)})

func _wreck(idx: int) -> void:
	var s: Dictionary = ships[idx]
	_burst(s.pos)
	_add_floater(s.pos + Vector2(0, -64), "WRECKED!", Color(1.0, 0.45, 0.38))
	ships.remove_at(idx)
	lives -= 1
	ctx.sfx("hurt")
	if lives <= 0:
		ctx.end_game(false, "THE LIGHT FAILED")

func _arrive(idx: int) -> void:
	var s: Dictionary = ships[idx]
	var points := 100 + night * 20
	_add_floater(Vector2(1130.0, s.pos.y - 56.0), "+%d" % points, Color(0.62, 1.0, 0.72))
	ships.remove_at(idx)
	guided += 1
	total_guided += 1
	ctx.add_score(points)
	ctx.sfx("coin", rng.randf_range(0.98, 1.1))
	if guided >= 10:
		night += 1
		guided = 0
		lives = mini(3, lives + 1)
		banner = "NIGHT %d" % night
		banner_t = 2.2
		ctx.sfx("power")

func process_game(delta: float) -> void:
	super.process_game(delta)
	banner_t = maxf(0.0, banner_t - delta)
	# beam sweeps toward the drag target at a keeper's pace
	var diff := angle_difference(beam_angle, target_angle)
	var step := clampf(diff, -2.4 * delta, 2.4 * delta)
	beam_angle = clampf(beam_angle + step, -1.05, 1.05)
	# spawning
	var cap := mini(3 + night, 6)
	spawn_t -= delta
	if spawn_t <= 0.0 and ships.size() < cap:
		spawn_t = maxf(1.7, 3.4 - float(night) * 0.28)
		_spawn_ship()
	# fog from night 2, thickening each night
	var fog_cap := clampi(night - 1, 0, 3)
	if fogs.size() < fog_cap:
		_spawn_fog()
	for i in range(fogs.size() - 1, -1, -1):
		var f: Dictionary = fogs[i]
		f.pos.x -= float(f.speed) * delta
		if f.pos.x < 330.0:
			f.pos = Vector2(1180.0, rng.randf_range(190.0, 560.0))
		fogs[i] = f
	# ships
	for i in range(ships.size() - 1, -1, -1):
		var s: Dictionary = ships[i]
		s.pos.x += float(s.speed) * delta
		s.lit = _is_lit(s.pos)
		if s.lit:
			s.drift = maxf(0.0, float(s.drift) - 0.30 * delta)
			s.pos.y = lerpf(s.pos.y, float(s.lane_y), minf(1.0, delta * 1.6))
		else:
			s.drift = float(s.drift) + delta * (0.062 + float(night) * 0.007)
			s.pos.y += float(s.dir) * float(s.drift) * 30.0 * delta
			s.pos.y = clampf(s.pos.y, 165.0, 640.0)
		ships[i] = s
		if float(s.drift) >= 1.0:
			_wreck(i)
			if lives <= 0:
				return
			continue
		if s.pos.x >= 1145.0:
			_arrive(i)
	# particles + floaters
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p.t = float(p.t) - delta
		p.vel.y += 130.0 * delta
		p.pos += p.vel * delta
		particles[i] = p
		if float(p.t) <= 0.0:
			particles.remove_at(i)
	for i in range(floaters.size() - 1, -1, -1):
		var f: Dictionary = floaters[i]
		f.t = float(f.t) - delta
		f.pos.y -= 40.0 * delta
		floaters[i] = f
		if float(f.t) <= 0.0:
			floaters.remove_at(i)
	ctx.set_hud("NIGHT %d   SHIPS %d/10   LIVES %d" % [night, guided, lives])

func handle_input(event: InputEvent) -> void:
	if is_press(event) or event is InputEventScreenDrag:
		var p := press_pos(event)
		var lamp := lamp_pos()
		if p.distance_to(lamp) > 30.0:
			target_angle = clampf(lamp.angle_to_point(p), -1.05, 1.05)

func smoke_exercise() -> Dictionary:
	night = 1
	fogs.clear()
	ships.clear()
	beam_angle = -0.15
	target_angle = -0.15
	var lamp := lamp_pos()
	var pos := lamp + Vector2(cos(beam_angle), sin(beam_angle)) * 430.0
	ships.append({"pos": pos, "lane_y": pos.y, "drift": 0.6, "dir": 1.0,
		"speed": 60.0, "variant": 0, "phase": 0.0, "lit": false})
	for k in range(5):
		process_game(0.1)
	var drift_after := float(ships[0].drift) if not ships.is_empty() else 1.0
	var before_guided := total_guided
	var before_score: int = ctx.score
	if not ships.is_empty():
		var s: Dictionary = ships[0]
		s.pos.x = 1140.0
		ships[0] = s
		process_game(0.2)
	return {"ok": drift_after < 0.6 and total_guided > before_guided and ctx.score > before_score,
		"drift_after": drift_after, "guided": total_guided, "score": ctx.score}

func _draw_beam() -> void:
	var lamp := lamp_pos()
	for layer in range(2):
		var half := 0.17 if layer == 0 else 0.09
		var alpha := 0.15 if layer == 0 else 0.20
		var pts := PackedVector2Array([lamp,
			lamp + Vector2(cos(beam_angle - half), sin(beam_angle - half)) * 1140.0,
			lamp + Vector2(cos(beam_angle + half), sin(beam_angle + half)) * 1140.0])
		draw_colored_polygon(pts, Color(1.0, 0.88, 0.45, alpha))
	circ(lamp, 64.0, Color(1.0, 0.85, 0.40, 0.16))
	circ(lamp, 34.0, Color(1.0, 0.88, 0.48, 0.28))

func _draw_rocks() -> void:
	for ri in range(ROCKS.size()):
		var rock: Vector2 = ROCKS[ri]
		var pts := PackedVector2Array()
		for k in range(8):
			var a := float(k) * TAU / 8.0
			var rad := 34.0 * (0.72 + 0.34 * absf(sin(float(k) * 2.1 + float(ri))))
			pts.append(rock + Vector2(cos(a) * rad * 1.25, sin(a) * rad * 0.72))
		draw_colored_polygon(pts, Color(0.23, 0.27, 0.34))
		circ(rock + Vector2(-10, -12), 13.0, Color(0.34, 0.39, 0.47))
		draw_arc(rock + Vector2(0, 16), 46.0, 0.15, PI - 0.15, 24,
			Color(0.75, 0.90, 0.98, 0.35 + 0.18 * sin(time * 2.2 + float(ri))), 4.0, true)

func _draw_ship(s: Dictionary) -> void:
	var p: Vector2 = s.pos
	var bob := sin(time * 2.0 + float(s.phase)) * 3.0
	p.y += bob
	# wake
	for k in range(3):
		var wx := p.x - 52.0 - float(k) * 30.0
		draw_line(Vector2(wx, p.y + 24.0), Vector2(wx - 20.0, p.y + 24.0),
			Color(0.75, 0.90, 0.98, 0.35 - float(k) * 0.09), 4.0, true)
	# hull
	draw_colored_polygon(PackedVector2Array([p + Vector2(-52, 6), p + Vector2(56, 6),
		p + Vector2(38, 30), p + Vector2(-36, 30)]), Color(0.42, 0.26, 0.16))
	rr(Rect2(p.x - 52, p.y, 108, 9), Color(0.58, 0.38, 0.22), 4)
	# mast + sails
	draw_line(p + Vector2(0, 4), p + Vector2(0, -66), Color(0.35, 0.24, 0.16), 6.0, true)
	var sail: Color = SAILS[int(s.variant)]
	draw_colored_polygon(PackedVector2Array([p + Vector2(4, -64), p + Vector2(4, -8),
		p + Vector2(44, -8)]), sail)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-4, -56), p + Vector2(-4, -8),
		p + Vector2(-34, -8)]), Color(sail, 0.82))
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -66), p + Vector2(22, -60),
		p + Vector2(0, -54)]), Color(0.90, 0.30, 0.28))
	# stern lantern: bright in the beam, dim in the dark
	if s.lit:
		circ(p + Vector2(-46, -6), 17.0, Color(1.0, 0.85, 0.40, 0.35))
		circ(p + Vector2(-46, -6), 6.0, Color(1.0, 0.90, 0.55))
	else:
		circ(p + Vector2(-46, -6), 5.0, Color(0.55, 0.48, 0.35))
	# drift meter
	var drift := float(s.drift)
	if drift > 0.02:
		var bar := Rect2(p.x - 40.0, p.y - 92.0, 80.0, 11.0)
		rr(bar, Color(0, 0, 0, 0.5), 5)
		var col := Color(0.55, 0.90, 0.55) if drift < 0.45 else (Color(1.0, 0.72, 0.28) if drift < 0.72 else Color(0.95, 0.35, 0.30))
		rr(Rect2(bar.position, Vector2(bar.size.x * clampf(drift, 0.0, 1.0), bar.size.y)), col, 5)
		if drift > 0.65 and int(time * 3.0) % 2 == 0:
			txt("!", p.x, p.y - 100.0, 34, Color(1.0, 0.45, 0.38))

func _draw_lighthouse() -> void:
	# rocky island
	draw_colored_polygon(PackedVector2Array([Vector2(96, H), Vector2(150, 596), Vector2(238, 566),
		Vector2(330, 600), Vector2(392, H)]), Color(0.16, 0.19, 0.26))
	draw_colored_polygon(PackedVector2Array([Vector2(150, 596), Vector2(238, 566),
		Vector2(330, 600), Vector2(300, 640), Vector2(180, 640)]), Color(0.22, 0.26, 0.34))
	# tower stripes, narrowing upward
	var bands := [Color(0.90, 0.32, 0.28), Color(0.96, 0.93, 0.86),
		Color(0.90, 0.32, 0.28), Color(0.96, 0.93, 0.86)]
	for i in range(4):
		var y0 := 580.0 - float(i) * 42.0
		var w0 := 54.0 - float(i) * 5.0
		var w1 := 49.0 - float(i) * 5.0
		draw_colored_polygon(PackedVector2Array([Vector2(238 - w0, y0), Vector2(238 + w0, y0),
			Vector2(238 + w1, y0 - 42), Vector2(238 - w1, y0 - 42)]), bands[i])
	# door + window
	rr(Rect2(224, 536, 28, 44), Color(0.25, 0.16, 0.12), 12)
	circ(Vector2(238, 478), 9.0, Color(1.0, 0.85, 0.45))
	# gallery + lamp room + keeper
	rr(Rect2(196, 408, 84, 14), Color(0.20, 0.22, 0.30), 5)
	rr(Rect2(206, 362, 64, 48), Color(1.0, 0.84, 0.42), 6)
	circ(Vector2(238, 386), 11.0, Color(0.22, 0.16, 0.14))
	rr(Rect2(228, 394, 20, 16), Color(0.22, 0.16, 0.14), 6)
	rr_outline(Rect2(206, 362, 64, 48), Color(0.20, 0.22, 0.30), 6, 5)
	draw_colored_polygon(PackedVector2Array([Vector2(198, 364), Vector2(278, 364),
		Vector2(238, 326)]), Color(0.72, 0.24, 0.22))

func _draw_harbor() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(1152, H), Vector2(1168, 566),
		Vector2(W, 540), Vector2(W, H)]), Color(0.14, 0.20, 0.18))
	for i in range(3):
		var hx := 1178.0 + float(i) * 36.0
		var hy := 520.0 - float(i % 2) * 26.0
		rr(Rect2(hx, hy, 32, 44), Color(0.30, 0.24, 0.30), 4)
		draw_colored_polygon(PackedVector2Array([Vector2(hx - 3, hy), Vector2(hx + 35, hy),
			Vector2(hx + 16, hy - 18)]), Color(0.55, 0.26, 0.24))
		rr(Rect2(hx + 10, hy + 14, 12, 14), Color(1.0, 0.82, 0.42), 3)
	# dock + safe beacon
	rr(Rect2(1086, 622, 96, 14), Color(0.42, 0.29, 0.18), 4)
	for i in range(4):
		rr(Rect2(1094.0 + float(i) * 24.0, 622, 8, 42), Color(0.34, 0.23, 0.15), 3)
	var pulse := 0.6 + 0.4 * sin(time * 3.2)
	circ(Vector2(1158, 596), 26.0 * pulse, Color(0.45, 1.0, 0.62, 0.22))
	circ(Vector2(1158, 596), 9.0, Color(0.55, 1.0, 0.68))
	txt("HARBOR", 1216.0, 470.0, 26, Color(0.80, 0.95, 0.85, 0.9))

func _draw() -> void:
	grad_bg(Color(0.05, 0.09, 0.24), Color(0.03, 0.16, 0.28))
	# stars + moon
	for i in range(70):
		var sx := fmod(float(i) * 173.3, W)
		var sy := top_pad + 12.0 + fmod(float(i) * 97.7, 120.0)
		var tw := 0.45 + 0.4 * sin(time * 2.0 + float(i) * 1.7)
		circ(Vector2(sx, sy), 2.2, Color(1, 1, 1, tw))
	circ(Vector2(1096, 138), 30.0, Color(0.96, 0.94, 0.84))
	circ(Vector2(1082, 128), 26.0, Color(0.06, 0.10, 0.25))
	# sea
	draw_rect(Rect2(0, 168, W, H - 168.0), Color(0.04, 0.20, 0.32, 0.72))
	for lane_y in LANES:
		var x := fmod(-time * 26.0, 72.0)
		while x < W:
			draw_line(Vector2(x, lane_y + 34.0), Vector2(x + 38.0, lane_y + 34.0),
				Color(0.70, 0.88, 0.97, 0.16), 3.0, true)
			x += 72.0
	for i in range(26):
		var wx := fmod(float(i) * 211.0 - time * 34.0, W + 80.0) - 40.0
		var wy := 196.0 + fmod(float(i) * 83.0, 470.0)
		draw_line(Vector2(wx, wy), Vector2(wx + 34.0, wy), Color(0.70, 0.90, 0.98, 0.20), 3.0, true)
	_draw_beam()
	_draw_rocks()
	_draw_harbor()
	for s in ships:
		_draw_ship(s)
	_draw_lighthouse()
	# fog over beam and ships
	for f in fogs:
		for k in range(5):
			var off := Vector2(sin(float(k) * 2.4) * float(f.r) * 0.55,
				cos(float(k) * 1.9) * float(f.r) * 0.28)
			circ(f.pos + off, float(f.r) * 0.52, Color(0.82, 0.88, 0.94, 0.16))
		circ(f.pos, float(f.r) * 0.62, Color(0.85, 0.90, 0.95, 0.15))
	for p in particles:
		var col: Color = p.col
		col.a = clampf(float(p.t), 0.0, 1.0)
		circ(p.pos, 5.0, col)
	for f in floaters:
		var col: Color = f.col
		col.a = clampf(float(f.t) / 1.2, 0.0, 1.0)
		txt(f.text, f.pos.x, f.pos.y, 38, col)
	if banner_t > 0.0:
		var a := clampf(banner_t / 0.6, 0.0, 1.0)
		txt(banner, W * 0.5, top_pad + 74.0, 56, Color(1.0, 0.90, 0.60, a))
	txt("Drag to sweep the beam", W * 0.5, H - 22.0, 25, Color(1, 1, 1, 0.55))

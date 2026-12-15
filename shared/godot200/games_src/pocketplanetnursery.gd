extends "res://scripts/game_base.gd"
## Pocket Planet Nursery — plant atmosphere seeds with starlight, tap drifting
## rain clouds to grow them seed -> sprout -> tree -> house/flower. Plants
## drip starlight back; fill the planet to 100% lush to win.

var starlight: int = 30
var elapsed: float = 0.0
var income_t: float = 0.0
var passive_t: float = 0.0
var won_t: float = -1.0
var milestone: int = 0
var spots: Array = []     # {off, stage 0..4, water, wiggle, phase}
var clouds: Array = []    # {pos, speed, ready_t, scale}
var drops: Array = []     # {pos, vel, life}
var floats: Array = []    # {pos, text, t, color}
var sparkles: Array = []  # {pos, vel, life, color}
var stars_bg: Array = []  # {pos, r, phase}

const PLANT_COST := 10
const NEEDS := [0, 1, 2, 2]        # rains to leave stage 1 / 2 / 3
const INCOME := [0, 0, 1, 2, 4]   # starlight per tick by stage
const STAGE_NAMES := ["soil", "seed", "sprout", "tree", "home"]

func meta() -> Dictionary:
	return {"title": "Pocket Planet Nursery", "tagline": "Grow a whole little world.",
		"howto": ["Tap glowing soil to plant a seed (10 starlight).",
			"Tap a rain cloud when it drifts over your plants.",
			"Rain grows seed to sprout to tree to house or flower.",
			"Plants drip starlight. Reach 100% lush to win!"],
		"bg": Color(0.07, 0.09, 0.26), "accent": Color(0.45, 0.95, 0.55), "accent2": Color(1.0, 0.85, 0.40)}

func planet_center() -> Vector2:
	return Vector2(W * 0.5, top_pad + 522.0)

func planet_r() -> float:
	return 322.0

func lush_pct() -> float:
	var pts := 0
	for s in spots:
		pts += int(s.stage)
	return 100.0 * float(pts) / float(maxi(spots.size() * 4, 1))

func start_game() -> void:
	starlight = 30
	elapsed = 0.0
	income_t = 0.0
	passive_t = 0.0
	won_t = -1.0
	milestone = 0
	drops.clear()
	floats.clear()
	sparkles.clear()
	stars_bg.clear()
	for i in range(90):
		stars_bg.append({"pos": Vector2(rng.randf_range(6, W - 6), rng.randf_range(top_pad, H - 10)),
			"r": rng.randf_range(1.2, 3.2), "phase": rng.randf_range(0, TAU)})
	# 12 soil spots: inner ring of 4, outer ring of 8
	spots.clear()
	var pr := planet_r()
	for i in range(4):
		var a := PI * 0.25 + float(i) * PI * 0.5
		spots.append({"off": Vector2(cos(a), sin(a)) * pr * 0.36, "stage": 0, "water": 0,
			"wiggle": 0.0, "phase": rng.randf_range(0, TAU)})
	for i in range(8):
		var a := PI * 0.125 + float(i) * PI * 0.25
		spots.append({"off": Vector2(cos(a), sin(a)) * pr * 0.70, "stage": 0, "water": 0,
			"wiggle": 0.0, "phase": rng.randf_range(0, TAU)})
	clouds.clear()
	for i in range(3):
		clouds.append({"pos": Vector2(120.0 + float(i) * 240.0, top_pad + 118.0 + float(i % 2) * 44.0),
			"speed": 58.0 + float(i) * 17.0, "ready_t": 0.0, "scale": 1.0})
	ctx.set_hud("STARLIGHT %d   LUSH 0%%   DAY 1" % starlight)

func spot_pos(s: Dictionary) -> Vector2:
	return planet_center() + s.off

func plant_at(idx: int) -> bool:
	if idx < 0 or idx >= spots.size():
		return false
	var s: Dictionary = spots[idx]
	if int(s.stage) != 0 or starlight < PLANT_COST:
		return false
	starlight -= PLANT_COST
	s.stage = 1
	s.water = 0
	s.wiggle = 0.45
	ctx.add_score(10)
	ctx.sfx("pop", rng.randf_range(0.95, 1.15))
	_add_float(spot_pos(s) + Vector2(0, -58), "planted!", Color(0.65, 1.0, 0.70))
	_burst(spot_pos(s), Color(0.55, 0.95, 0.55), 8)
	_check_milestone()
	return true

func rain_cloud(idx: int) -> int:
	if idx < 0 or idx >= clouds.size():
		return 0
	var c: Dictionary = clouds[idx]
	if float(c.ready_t) > 0.0:
		return 0
	c.ready_t = 2.6
	var hits := 0
	for s in spots:
		var p := spot_pos(s)
		if int(s.stage) >= 1 and int(s.stage) < 4 and absf(p.x - c.pos.x) < 128.0:
			hits += 1
			_water(s)
	# rain streaks under the cloud
	for i in range(46):
		drops.append({"pos": Vector2(c.pos.x + rng.randf_range(-105, 105), c.pos.y + rng.randf_range(26, 70)),
			"vel": Vector2(rng.randf_range(-14, 14), rng.randf_range(430, 560)), "life": rng.randf_range(0.55, 0.95)})
	if hits > 0:
		starlight += hits
		ctx.add_score(hits * 5)
		ctx.sfx("good", rng.randf_range(0.95, 1.1))
	else:
		ctx.sfx("tap", 0.8)
		_add_float(Vector2(c.pos.x, c.pos.y + 86.0), "no plants below", Color(0.75, 0.85, 1.0))
	return hits

func _water(s: Dictionary) -> void:
	s.water = int(s.water) + 1
	s.wiggle = 0.5
	var p := spot_pos(s)
	if int(s.water) >= NEEDS[int(s.stage)]:
		s.stage = int(s.stage) + 1
		s.water = 0
		var pts := 60 if int(s.stage) >= 4 else 25
		ctx.add_score(pts)
		ctx.sfx("power" if int(s.stage) >= 4 else "coin", rng.randf_range(0.95, 1.15))
		var label: String = STAGE_NAMES[int(s.stage)]
		if int(s.stage) >= 4:
			label = "house!" if spots.find(s) % 2 == 0 else "flower!"
		_add_float(p + Vector2(0, -96), label, Color(1.0, 0.90, 0.50))
		_burst(p + Vector2(0, -40), Color(1.0, 0.85, 0.40), 14)
		_check_milestone()
	else:
		_add_float(p + Vector2(0, -72), "growing...", Color(0.70, 0.90, 1.0))
		_burst(p + Vector2(0, -26), Color(0.55, 0.80, 1.0), 6)

func _check_milestone() -> void:
	var lush := lush_pct()
	var marks := [25, 50, 75, 100]
	var names := ["GRASS SPREADS!", "TREES RISE!", "RIVERS & HOMES!", "100% LUSH!"]
	for i in range(marks.size()):
		if lush >= float(marks[i]) and milestone < i + 1:
			milestone = i + 1
			_add_float(planet_center() + Vector2(0, -planet_r() - 6.0), names[i], Color(0.65, 1.0, 0.70))
			ctx.sfx("power")
			ctx.add_score(100)
	if lush >= 100.0 and won_t < 0.0:
		won_t = 1.6
		ctx.sfx("win")
		for i in range(40):
			_burst(planet_center() + Vector2(rng.randf_range(-260, 260), rng.randf_range(-260, 160)),
				Color(1.0, 0.85, 0.40), 3)

func _add_float(p: Vector2, text: String, color: Color) -> void:
	floats.append({"pos": p, "text": text, "t": 1.25, "color": color})

func _burst(p: Vector2, color: Color, n: int) -> void:
	for i in range(n):
		var a := rng.randf_range(0, TAU)
		sparkles.append({"pos": p, "vel": Vector2(cos(a), sin(a) - 0.7) * rng.randf_range(40, 130),
			"life": rng.randf_range(0.45, 0.9), "color": color})

func process_game(delta: float) -> void:
	super.process_game(delta)
	elapsed += delta
	if won_t >= 0.0:
		won_t -= delta
		if won_t < 0.0:
			ctx.end_game(true, "A LUSH LITTLE WORLD!")
			return
	# clouds drift and recharge
	for c in clouds:
		c.pos.x += float(c.speed) * delta
		if c.pos.x > W + 130.0:
			c.pos.x = -130.0
		c.ready_t = maxf(0.0, float(c.ready_t) - delta)
		var target_scale := 1.0 if float(c.ready_t) <= 0.0 else 0.72
		c.scale = lerpf(float(c.scale), target_scale, minf(1.0, delta * 3.0))
	# plants drip starlight
	income_t += delta
	if income_t >= 4.0:
		income_t -= 4.0
		var gain := 0
		for s in spots:
			gain += INCOME[int(s.stage)]
		if gain > 0:
			starlight += gain
			_add_float(planet_center() + Vector2(0, planet_r() + 44.0),
				"+%d starlight" % gain, Color(1.0, 0.88, 0.50))
	# gentle starfall so you can never get stuck
	passive_t += delta
	if passive_t >= 5.0:
		passive_t -= 5.0
		starlight += 1
	# particles + floats + wiggles
	for i in range(drops.size() - 1, -1, -1):
		var d: Dictionary = drops[i]
		d.pos += d.vel * delta
		d.life = float(d.life) - delta
		if float(d.life) <= 0.0:
			drops.remove_at(i)
	for i in range(sparkles.size() - 1, -1, -1):
		var sp: Dictionary = sparkles[i]
		sp.pos += sp.vel * delta
		sp.vel.y += 130.0 * delta
		sp.life = float(sp.life) - delta
		if float(sp.life) <= 0.0:
			sparkles.remove_at(i)
	for i in range(floats.size() - 1, -1, -1):
		var f: Dictionary = floats[i]
		f.pos.y -= 42.0 * delta
		f.t = float(f.t) - delta
		if float(f.t) <= 0.0:
			floats.remove_at(i)
	for s in spots:
		s.wiggle = maxf(0.0, float(s.wiggle) - delta)
	var day := 1 + int(elapsed / 45.0)
	ctx.set_hud("STARLIGHT %d   LUSH %d%%   DAY %d" % [starlight, int(lush_pct()), day])

func handle_input(event: InputEvent) -> void:
	if not is_press(event) or won_t >= 0.0:
		return
	var p := press_pos(event)
	# clouds first (they float above the planet)
	for i in range(clouds.size()):
		var c: Dictionary = clouds[i]
		if p.distance_to(c.pos) < 104.0:
			if float(c.ready_t) > 0.0:
				ctx.sfx("tap", 0.7)
				_add_float(Vector2(c.pos.x, c.pos.y + 80.0), "refilling...", Color(0.80, 0.88, 1.0))
			else:
				rain_cloud(i)
			return
	# then soil spots
	var best := -1
	var best_d := 76.0
	for i in range(spots.size()):
		var d := p.distance_to(spot_pos(spots[i]))
		if d < best_d:
			best_d = d
			best = i
	if best >= 0:
		var s: Dictionary = spots[best]
		if int(s.stage) == 0:
			if not plant_at(best):
				ctx.sfx("bad")
				_add_float(spot_pos(s) + Vector2(0, -62),
					"need %d starlight" % PLANT_COST, Color(1.0, 0.65, 0.55))
		else:
			s.wiggle = 0.4
			ctx.sfx("tap", rng.randf_range(1.0, 1.2))
			var hint := "rain on me!"
			if int(s.stage) >= 4:
				hint = "all grown!"
			_add_float(spot_pos(s) + Vector2(0, -92),
				"%s - %s" % [STAGE_NAMES[int(s.stage)], hint], Color(0.85, 0.95, 1.0))

func smoke_exercise() -> Dictionary:
	if spots.is_empty():
		start_game()
	starlight = maxi(starlight, 60)
	var before: int = ctx.score
	var planted := plant_at(0)
	var stage_after_plant := int(spots[0].stage)
	# park a charged cloud right over the seed and rain on it
	clouds[0].pos.x = spot_pos(spots[0]).x
	clouds[0].ready_t = 0.0
	var hits := rain_cloud(0)
	var stage_after_rain := int(spots[0].stage)
	process_game(0.016)
	var ok: bool = planted and stage_after_plant == 1 and hits >= 1 \
		and stage_after_rain == 2 and ctx.score > before
	return {"ok": ok, "score_before": before, "score_after": ctx.score,
		"stage": stage_after_rain, "lush": lush_pct(), "starlight": starlight}

func _draw() -> void:
	grad_bg(Color(0.10, 0.10, 0.34), Color(0.16, 0.08, 0.30))
	for st in stars_bg:
		var tw := 0.45 + 0.55 * absf(sin(time * 1.6 + st.phase))
		circ(st.pos, st.r, Color(1, 1, 1, 0.75 * tw))
	# little moon
	var moon := Vector2(W - 84.0, top_pad + 66.0)
	circ(moon, 34.0, Color(0.92, 0.92, 0.85))
	circ(moon + Vector2(-13, -6), 28.0, Color(0.11, 0.11, 0.35))
	_draw_planet()
	# rain drops
	for d in drops:
		draw_line(d.pos, d.pos + Vector2(-3, 22), Color(0.55, 0.80, 1.0, 0.75), 4.0, true)
	for i in range(clouds.size()):
		_draw_cloud(clouds[i])
	for sp in sparkles:
		star(sp.pos, 7.0, Color(sp.color, clampf(float(sp.life), 0.0, 1.0)), time * 3.0)
	# lush bar
	var lush := lush_pct()
	var bw := W - 120.0
	rr(Rect2(60, top_pad + 14.0, bw, 30.0), Color(0, 0, 0, 0.45), 15)
	if lush > 0.5:
		rr(Rect2(60, top_pad + 14.0, bw * lush / 100.0, 30.0), Color(0.40, 0.90, 0.48), 15)
	rr_outline(Rect2(60, top_pad + 14.0, bw, 30.0), Color(1, 1, 1, 0.5), 15, 3)
	txt("LUSH %d%%" % int(lush), W * 0.5, top_pad + 38.0, 27, Color.WHITE)
	_draw_panel()
	for f in floats:
		var a := clampf(float(f.t) / 1.25, 0.0, 1.0)
		txt(f.text, f.pos.x, f.pos.y, 31, Color(f.color, a), 420)

func _draw_planet() -> void:
	var c := planet_center()
	var pr := planet_r()
	var lush := lush_pct() / 100.0
	# atmosphere glow grows with lushness
	circ(c, pr + 26.0 + lush * 22.0, Color(0.45, 0.85, 1.0, 0.10 + lush * 0.12))
	circ(c, pr + 10.0, Color(0.55, 0.90, 1.0, 0.14 + lush * 0.10))
	# ground: barren tan -> living green
	var ground := Color(0.62, 0.50, 0.38).lerp(Color(0.30, 0.68, 0.34), clampf(lush * 1.5, 0.0, 1.0))
	circ(c, pr, ground)
	# craters fade as grass spreads
	var crater_a := clampf(0.5 - lush * 1.4, 0.0, 0.5)
	if crater_a > 0.01:
		var crater_offs := [Vector2(-150, -90), Vector2(120, -160), Vector2(190, 60),
			Vector2(-190, 110), Vector2(30, 190), Vector2(-60, -210)]
		for off in crater_offs:
			circ(c + off, 34.0, Color(0.45, 0.36, 0.27, crater_a))
			ring(c + off, 34.0, Color(0.40, 0.31, 0.23, crater_a), 5.0)
	# grass patches from 10% lush
	if lush > 0.08:
		var patch_offs := [Vector2(-210, -40), Vector2(150, -110), Vector2(60, 150),
			Vector2(-110, 190), Vector2(230, 130), Vector2(-40, -250), Vector2(0, 0), Vector2(-250, 90)]
		var shown := int(ceil(lush * float(patch_offs.size())))
		for i in range(mini(shown, patch_offs.size())):
			circ(c + patch_offs[i], 62.0, Color(0.36, 0.78, 0.38, 0.55))
	# rivers from 60% lush
	if lush > 0.58:
		var river_a := clampf((lush - 0.58) * 2.6, 0.0, 0.9)
		draw_arc(c + Vector2(-40, 30), pr * 0.78, PI * 0.15, PI * 0.95, 40,
			Color(0.35, 0.70, 1.0, river_a), 17.0, true)
		draw_arc(c + Vector2(70, -60), pr * 0.55, PI * 1.05, PI * 1.75, 32,
			Color(0.40, 0.76, 1.0, river_a), 13.0, true)
	# soft top-light + rim
	circ(c + Vector2(-pr * 0.34, -pr * 0.38), pr * 0.52, Color(1, 1, 1, 0.10))
	ring(c, pr, Color(0.75, 0.95, 1.0, 0.35 + lush * 0.3), 4.0)
	# soil spots + plants, back row first
	var order: Array = []
	for i in range(spots.size()):
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return spots[a].off.y < spots[b].off.y)
	for i in order:
		_draw_spot(spots[i], i)

func _draw_spot(s: Dictionary, idx: int) -> void:
	var p := spot_pos(s)
	var stage := int(s.stage)
	var wig := sin(time * 16.0 + s.phase) * 5.0 * clampf(float(s.wiggle) * 2.2, 0.0, 1.0)
	var sway := sin(time * 1.8 + s.phase) * 3.0
	# soil mound
	circ(p + Vector2(0, 12), 40.0, Color(0, 0, 0, 0.18))
	circ(p + Vector2(0, 6), 38.0, Color(0.42, 0.30, 0.20))
	circ(p + Vector2(0, 0), 32.0, Color(0.52, 0.38, 0.26))
	if stage == 0:
		var afford := starlight >= PLANT_COST
		var pulse := 0.5 + 0.5 * sin(time * 3.4 + s.phase)
		ring(p, 44.0 + pulse * 5.0, Color(1.0, 0.88, 0.45, 0.95 if afford else 0.35), 4.0)
		star(p + Vector2(0, -4), 15.0, Color(1.0, 0.88, 0.45, 0.95 if afford else 0.4), time * 1.5)
		txt("10", p.x, p.y + 42.0, 24, Color(1, 1, 1, 0.85 if afford else 0.45), 70)
		return
	var base := p + Vector2(wig, 2)
	if stage == 1:
		# seed with a first green tip
		circ(base + Vector2(0, -6), 12.0, Color(0.78, 0.62, 0.36))
		draw_line(base + Vector2(0, -14), base + Vector2(sway, -30), Color(0.40, 0.85, 0.45), 6.0, true)
		circ(base + Vector2(sway + 8, -32), 8.0, Color(0.50, 0.95, 0.52))
	elif stage == 2:
		# sprout: stem + two leaves
		draw_line(base, base + Vector2(sway, -44), Color(0.32, 0.72, 0.36), 8.0, true)
		circ(base + Vector2(sway - 17, -40), 15.0, Color(0.42, 0.88, 0.45))
		circ(base + Vector2(sway + 17, -48), 17.0, Color(0.50, 0.95, 0.52))
		circ(base + Vector2(sway, -58), 11.0, Color(0.62, 1.0, 0.62))
	elif stage == 3:
		# young tree
		draw_line(base, base + Vector2(sway * 0.6, -52), Color(0.45, 0.32, 0.20), 13.0, true)
		var top := base + Vector2(sway, -78)
		circ(top + Vector2(-26, 12), 27.0, Color(0.28, 0.68, 0.34))
		circ(top + Vector2(26, 12), 27.0, Color(0.32, 0.74, 0.38))
		circ(top, 34.0, Color(0.38, 0.82, 0.42))
		circ(top + Vector2(-10, -12), 15.0, Color(0.55, 0.95, 0.55, 0.8))
	else:
		if idx % 2 == 0:
			# cozy house under its tree
			draw_line(base + Vector2(30, 0), base + Vector2(30 + sway * 0.6, -46), Color(0.45, 0.32, 0.20), 11.0, true)
			circ(base + Vector2(30 + sway, -66), 30.0, Color(0.38, 0.82, 0.42))
			rr(Rect2(base.x - 34, base.y - 52, 58, 52), Color(0.98, 0.90, 0.76), 7)
			draw_colored_polygon(PackedVector2Array([base + Vector2(-42, -50), base + Vector2(32, -50),
				base + Vector2(-5, -84)]), Color(0.85, 0.38, 0.32))
			rr(Rect2(base.x - 16, base.y - 32, 20, 32), Color(0.50, 0.34, 0.20), 5)
			circ(base + Vector2(0, -18), 3.5, Color(1.0, 0.85, 0.40))
			rr(Rect2(base.x - 30, base.y - 44, 13, 13), Color(1.0, 0.88, 0.45), 3)
			rr(Rect2(base.x + 8, base.y - 44, 13, 13), Color(1.0, 0.88, 0.45), 3)
		else:
			# giant happy flower
			draw_line(base, base + Vector2(sway, -58), Color(0.32, 0.72, 0.36), 9.0, true)
			circ(base + Vector2(-16, -26), 13.0, Color(0.42, 0.88, 0.45))
			var head := base + Vector2(sway, -76)
			for k in range(6):
				var a := float(k) * TAU / 6.0 + sin(time * 1.8 + s.phase) * 0.08
				circ(head + Vector2(cos(a), sin(a)) * 24.0, 17.0, Color(0.98, 0.55, 0.75))
			circ(head, 17.0, Color(1.0, 0.85, 0.35))
			circ(head + Vector2(-6, -3), 3.2, Color(0.35, 0.25, 0.10))
			circ(head + Vector2(6, -3), 3.2, Color(0.35, 0.25, 0.10))
			draw_arc(head + Vector2(0, 2), 8.0, PI * 0.15, PI * 0.85, 12, Color(0.35, 0.25, 0.10), 3.0, true)
	# growth pips toward next stage
	if stage >= 1 and stage < 4:
		var need: int = NEEDS[stage]
		for k in range(need):
			var pip := p + Vector2((float(k) - float(need - 1) * 0.5) * 20.0, 34.0)
			circ(pip, 6.5, Color(0.45, 0.80, 1.0) if k < int(s.water) else Color(1, 1, 1, 0.35))

func _draw_cloud(c: Dictionary) -> void:
	var p: Vector2 = c.pos
	var sc := float(c.scale)
	var ready := float(c.ready_t) <= 0.0
	var body := Color(0.97, 0.98, 1.0) if ready else Color(0.72, 0.76, 0.86)
	if ready:
		var pulse := 0.5 + 0.5 * sin(time * 4.0)
		ring(p, 82.0 * sc + pulse * 7.0, Color(0.55, 0.85, 1.0, 0.55), 4.0)
	circ(p + Vector2(-46, 8) * sc, 34.0 * sc, body)
	circ(p + Vector2(46, 8) * sc, 36.0 * sc, body)
	circ(p + Vector2(0, -14) * sc, 46.0 * sc, body)
	rr(Rect2(p.x - 72.0 * sc, p.y - 6.0 * sc, 144.0 * sc, 38.0 * sc), body, int(19.0 * sc))
	# sleepy-cute face
	circ(p + Vector2(-16, 2) * sc, 4.5 * sc, Color(0.25, 0.30, 0.45))
	circ(p + Vector2(16, 2) * sc, 4.5 * sc, Color(0.25, 0.30, 0.45))
	draw_arc(p + Vector2(0, 6) * sc, 10.0 * sc, PI * 0.15, PI * 0.85, 12, Color(0.25, 0.30, 0.45), 3.5, true)
	circ(p + Vector2(-34, 12) * sc, 8.0 * sc, Color(1.0, 0.70, 0.75, 0.7))
	circ(p + Vector2(34, 12) * sc, 8.0 * sc, Color(1.0, 0.70, 0.75, 0.7))
	if ready:
		for k in range(3):
			var dx := (float(k) - 1.0) * 34.0
			var dy := 52.0 + fmod(time * 90.0 + float(k) * 22.0, 34.0)
			circ(p + Vector2(dx, dy), 5.5, Color(0.50, 0.80, 1.0, 0.85))
		txt("TAP!", p.x, p.y - 66.0 * sc, 26, Color(0.70, 0.92, 1.0), 110)

func _draw_panel() -> void:
	var py := planet_center().y + planet_r() + 66.0
	rr(Rect2(36, py, W - 72.0, H - py - 30.0), Color(0.08, 0.10, 0.28, 0.88), 26)
	rr_outline(Rect2(36, py, W - 72.0, H - py - 30.0), Color(0.55, 0.85, 1.0, 0.45), 26, 3)
	star(Vector2(112, py + 52.0), 24.0, Color(1.0, 0.85, 0.40), time * 1.2)
	txt_left("STARLIGHT  %d" % starlight, 150.0, py + 66.0, 42, Color(1.0, 0.90, 0.55))
	var day := 1 + int(elapsed / 45.0)
	var mins := int(elapsed) / 60
	var secs := int(elapsed) % 60
	txt_left("DAY %d    %d:%02d" % [day, mins, secs], 150.0, py + 116.0, 34, Color(0.85, 0.92, 1.0))
	var planted := 0
	var grown := 0
	for s in spots:
		if int(s.stage) >= 1:
			planted += 1
		if int(s.stage) >= 4:
			grown += 1
	txt("Planted %d/12    Fully grown %d/12" % [planted, grown], W * 0.5, py + 168.0, 32, Color.WHITE)
	var tip := "Tap glowing soil to plant a seed"
	if planted > 0 and grown < 12:
		tip = "Tap a cloud over your plants to rain"
	if starlight < PLANT_COST and planted < 12:
		tip = "Plants drip starlight - rain to grow them"
	if won_t >= 0.0:
		tip = "Your planet is blooming!"
	txt(tip, W * 0.5, py + 216.0, 30, Color(0.70, 0.95, 0.75), W - 110.0)

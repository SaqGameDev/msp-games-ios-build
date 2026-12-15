extends "res://scripts/game_base.gd"
## Lagoon Cleanup Crew — landscape 1280x720. Drag floating trash into the
## cleanup boat (top left) and guide trapped sea animals through the reef
## gate to open water (right). Jellyfish sting: don't drag through them.
## 5 levels of bigger quotas, faster currents and more jellies.

var level: int = 1
var trash_done: int = 0
var trash_quota: int = 5
var animals_done: int = 0
var animals_quota: int = 2
var time_left: float = 80.0
var items: Array = []        # {kind:0 trash 1 animal, sub, pos, vel, phase, done}
var jellies: Array = []      # {pos, phase}
var drag_i: int = -1
var drag_off := Vector2.ZERO
var sting_cd: float = 0.0
var banner_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var lrng := RandomNumberGenerator.new()

const BOAT := Rect2(28, 108, 262, 168)
const GATE := Rect2(1086, 252, 168, 380)
const TRASH_NAMES: Array = ["bottle", "can", "bag", "tire", "crate"]
const ANIMAL_NAMES: Array = ["turtle", "fish", "seahorse", "crab"]

func meta() -> Dictionary:
	return {"title": "Lagoon Cleanup Crew", "tagline": "Clean the lagoon, free the animals!",
		"howto": ["Drag TRASH into the cleanup boat, top left.",
			"Drag ANIMALS through the glowing reef gate, right.",
			"Jellyfish sting! Never drag anything through one.",
			"Hit both quotas before time runs out. 5 levels!"],
		"bg": Color(0.06, 0.38, 0.52), "accent": Color(0.98, 0.80, 0.25),
		"accent2": Color(0.30, 0.90, 0.75)}

func start_game() -> void:
	level = 1
	_load_level()

func _load_level() -> void:
	trash_quota = 4 + level
	animals_quota = 1 + level
	time_left = float([85.0, 85.0, 82.0, 80.0, 78.0][level - 1])
	trash_done = 0
	animals_done = 0
	items = []
	jellies = []
	particles = []
	drag_i = -1
	sting_cd = 0.0
	banner_t = -1.0
	lrng.seed = 5200 + level * 613
	for i in range(trash_quota):
		_spawn_item(0)
	for i in range(animals_quota):
		_spawn_item(1)
	var jelly_n: int = level + 1
	for i in range(jelly_n):
		jellies.append({"pos": Vector2(lrng.randf_range(430, 980),
			lrng.randf_range(200, 560)), "phase": lrng.randf_range(0.0, TAU)})
	msg = "Level %d: %d trash to the boat, %d animals to open water!" % [level, trash_quota, animals_quota]
	msg_t = 3.4
	_update_hud()

func _update_hud() -> void:
	ctx.set_hud("LEVEL %d/5  TRASH %d/%d  ANIMALS %d/%d  %ds" % [level, trash_done,
		trash_quota, animals_done, animals_quota, int(ceil(time_left))])

func _spawn_item(kind: int) -> void:
	var pos := Vector2(lrng.randf_range(360, 1000), lrng.randf_range(170, 600))
	# keep spawns clear of the boat, the gate and each other
	for tries in range(12):
		var ok: bool = true
		for it in items:
			var d: Dictionary = it
			var p: Vector2 = d["pos"]
			if p.distance_to(pos) < 95.0:
				ok = false
		if ok:
			break
		pos = Vector2(lrng.randf_range(360, 1000), lrng.randf_range(170, 600))
	var drift: float = 14.0 + float(level) * 7.0
	items.append({"kind": kind,
		"sub": lrng.randi_range(0, (TRASH_NAMES.size() if kind == 0 else ANIMAL_NAMES.size()) - 1),
		"pos": pos,
		"vel": Vector2(lrng.randf_range(-drift, drift), lrng.randf_range(-drift, drift) * 0.6),
		"phase": lrng.randf_range(0.0, TAU), "done": false})

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170, 170),
			rng.randf_range(-240, -30)), "t": 0.0, "col": col})

func collect_item(i: int) -> bool:
	# called when a dragged item is released over its correct target
	if i < 0 or i >= items.size() or banner_t >= 0.0:
		return false
	var d: Dictionary = items[i]
	if bool(d["done"]):
		return false
	var kind: int = d["kind"]
	var pos: Vector2 = d["pos"]
	d["done"] = true
	items[i] = d
	if drag_i == i:
		drag_i = -1
	if kind == 0:
		trash_done += 1
		ctx.add_score(100)
		ctx.sfx("pop")
		ctx.sfx("coin", 1.1)
		_burst(pos, Color(0.55, 0.95, 0.60), 12)
		msg = "Trash aboard! %d of %d." % [trash_done, trash_quota]
	else:
		animals_done += 1
		ctx.add_score(150)
		ctx.sfx("good")
		_burst(pos, Color(0.45, 0.90, 1.0), 16)
		msg = "Free at last! %d of %d animals out." % [animals_done, animals_quota]
	msg_t = 1.8
	_update_hud()
	if trash_done >= trash_quota and animals_done >= animals_quota:
		var bonus: int = 300 + level * 100 + int(time_left) * 3
		ctx.add_score(bonus)
		ctx.sfx("win")
		banner_t = 1.9
		msg = "Lagoon sparkling! Bonus +%d" % bonus
		msg_t = 1.9
	return true

func _sting(i: int) -> void:
	var d: Dictionary = items[i]
	var pos: Vector2 = d["pos"]
	drag_i = -1
	sting_cd = 1.2
	time_left = maxf(0.0, time_left - 3.0)
	ctx.sfx("hurt")
	ctx.sfx("bad", 0.8)
	_burst(pos, Color(0.95, 0.45, 0.85), 14)
	msg = "OUCH! Jellyfish sting - dropped it, -3 seconds!"
	msg_t = 2.2
	_update_hud()

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	if sting_cd > 0.0:
		sting_cd -= delta
	var kept_p: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 380.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.9:
			kept_p.append(d)
	particles = kept_p
	if banner_t >= 0.0:
		banner_t -= delta
		if banner_t < 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "LAGOON LEGEND!")
			else:
				_load_level()
		return
	time_left -= delta
	if int(ceil(time_left)) != int(ceil(time_left + delta)):
		_update_hud()
	if time_left <= 0.0:
		time_left = 0.0
		ctx.end_game(false, "THE TIDE CAME IN...")
		return
	# drift everything that is not being dragged
	for i in range(items.size()):
		var d: Dictionary = items[i]
		if bool(d["done"]) or i == drag_i:
			continue
		var pos: Vector2 = d["pos"]
		var vel: Vector2 = d["vel"]
		pos += vel * delta
		# gentle current pushes right, bounce inside the lagoon bowl
		if pos.x < 330.0 or pos.x > 1040.0:
			vel.x = -vel.x
			pos.x = clampf(pos.x, 330.0, 1040.0)
		if pos.y < 150.0 or pos.y > 630.0:
			vel.y = -vel.y
			pos.y = clampf(pos.y, 150.0, 630.0)
		d["pos"] = pos
		d["vel"] = vel
		items[i] = d
	# jellies pulse and wander slowly
	for i in range(jellies.size()):
		var j: Dictionary = jellies[i]
		var pos: Vector2 = j["pos"]
		var phase: float = j["phase"]
		pos += Vector2(sin(time * 0.5 + phase), cos(time * 0.37 + phase) * 0.7) * 16.0 * delta
		pos.x = clampf(pos.x, 380.0, 1020.0)
		pos.y = clampf(pos.y, 170.0, 600.0)
		j["pos"] = pos
		jellies[i] = j
	# sting check on the dragged item
	if drag_i >= 0 and sting_cd <= 0.0:
		var d: Dictionary = items[drag_i]
		var pos: Vector2 = d["pos"]
		for j in jellies:
			var jd: Dictionary = j
			var jp: Vector2 = jd["pos"]
			if pos.distance_to(jp) < 52.0:
				_sting(drag_i)
				break

func handle_input(event: InputEvent) -> void:
	if banner_t >= 0.0:
		return
	if is_press(event):
		var p: Vector2 = press_pos(event)
		var best: int = -1
		var best_d: float = 72.0
		for i in range(items.size()):
			var d: Dictionary = items[i]
			if bool(d["done"]):
				continue
			var pos: Vector2 = d["pos"]
			var dist: float = p.distance_to(pos)
			if dist < best_d:
				best_d = dist
				best = i
		if best >= 0:
			drag_i = best
			var bd: Dictionary = items[best]
			var bpos: Vector2 = bd["pos"]
			drag_off = bpos - p
			ctx.sfx("tap", 1.15)
		else:
			msg = "Grab trash for the boat, animals for the gate!"
			msg_t = 1.4
			ctx.sfx("ui")
	elif event is InputEventScreenDrag and drag_i >= 0:
		var d: Dictionary = items[drag_i]
		var p: Vector2 = press_pos(event) + drag_off
		p.x = clampf(p.x, 40.0, W - 40.0)
		p.y = clampf(p.y, top_pad + 26.0, H - 40.0)
		d["pos"] = p
		items[drag_i] = d
	elif is_release(event) and drag_i >= 0:
		var i: int = drag_i
		var d: Dictionary = items[i]
		var kind: int = d["kind"]
		var pos: Vector2 = d["pos"]
		drag_i = -1
		if kind == 0 and BOAT.has_point(pos):
			collect_item(i)
		elif kind == 1 and GATE.has_point(pos):
			collect_item(i)
		elif kind == 0 and GATE.has_point(pos):
			msg = "Trash does not belong in open water! Boat, top left."
			msg_t = 1.8
			ctx.sfx("bad", 0.9)
		elif kind == 1 and BOAT.has_point(pos):
			msg = "Animals need open water, not the boat! Gate, right."
			msg_t = 1.8
			ctx.sfx("bad", 0.9)
		else:
			ctx.sfx("tap", 0.85)

func smoke_exercise() -> Dictionary:
	# drag the first trash item into the boat and collect it for real
	var idx: int = -1
	for i in range(items.size()):
		var d: Dictionary = items[i]
		if int(d["kind"]) == 0 and not bool(d["done"]):
			idx = i
			break
	if idx < 0:
		return {"ok": false}
	var before_score: int = ctx.score
	var before_trash: int = trash_done
	var d: Dictionary = items[idx]
	d["pos"] = BOAT.get_center()
	items[idx] = d
	var collected: bool = collect_item(idx)
	var ok: bool = collected and trash_done == before_trash + 1 and ctx.score > before_score
	return {"ok": ok, "trash": trash_done, "animals": animals_done,
		"level": level, "score": ctx.score}

# --- drawing ---
func _draw_trash(sub: int, p: Vector2, s: float) -> void:
	match sub:
		0: # bottle
			rr(Rect2(p + Vector2(-13, -8) * s, Vector2(26, 40) * s), Color(0.45, 0.85, 0.55), 9)
			rr(Rect2(p + Vector2(-6, -26) * s, Vector2(12, 20) * s), Color(0.45, 0.85, 0.55), 5)
			rr(Rect2(p + Vector2(-7, -32) * s, Vector2(14, 9) * s), Color(0.92, 0.35, 0.30), 3)
			rr(Rect2(p + Vector2(-13, 4) * s, Vector2(26, 14) * s), Color(0.98, 0.95, 0.85), 4)
		1: # can
			rr(Rect2(p + Vector2(-16, -24) * s, Vector2(32, 48) * s), Color(0.80, 0.83, 0.88), 7)
			rr(Rect2(p + Vector2(-16, -10) * s, Vector2(32, 20) * s), Color(0.92, 0.35, 0.30), 4)
			rr(Rect2(p + Vector2(-16, -24) * s, Vector2(32, 8) * s), Color(0.62, 0.66, 0.72), 4)
		2: # plastic bag
			draw_colored_polygon(PackedVector2Array([
				p + Vector2(-24, 24) * s, p + Vector2(-28, -6) * s,
				p + Vector2(-10, -26) * s, p + Vector2(14, -20) * s,
				p + Vector2(28, 4) * s, p + Vector2(22, 24) * s]),
				Color(0.92, 0.94, 0.97, 0.92))
			draw_arc(p + Vector2(0, -22) * s, 13.0 * s, PI, TAU, 16,
				Color(0.75, 0.80, 0.86), 5.0 * s, true)
		3: # tire
			circ(p, 27.0 * s, Color(0.20, 0.20, 0.24))
			circ(p, 15.0 * s, Color(0.55, 0.58, 0.64))
			circ(p, 8.0 * s, Color(0.10, 0.42, 0.56))
		4: # crate
			rr(Rect2(p + Vector2(-26, -22) * s, Vector2(52, 44) * s), Color(0.72, 0.50, 0.30), 6)
			draw_line(p + Vector2(-26, -22) * s, p + Vector2(26, 22) * s,
				Color(0.52, 0.36, 0.20), 6.0 * s, true)
			draw_line(p + Vector2(26, -22) * s, p + Vector2(-26, 22) * s,
				Color(0.52, 0.36, 0.20), 6.0 * s, true)
			rr_outline(Rect2(p + Vector2(-26, -22) * s, Vector2(52, 44) * s),
				Color(0.52, 0.36, 0.20), 6, 5)

func _draw_animal(sub: int, p: Vector2, s: float, phase: float) -> void:
	var wag: float = sin(time * 5.0 + phase) * 0.18
	match sub:
		0: # turtle
			for a in [Vector2(-26, -18), Vector2(26, -18), Vector2(-26, 18), Vector2(26, 18)]:
				var off: Vector2 = a
				circ(p + off * s, 11.0 * s, Color(0.45, 0.78, 0.45))
			circ(p + Vector2(38, 0) * s, 13.0 * s, Color(0.55, 0.85, 0.52))
			circ(p + Vector2(42, -4) * s, 3.0 * s, Color(0.12, 0.16, 0.14))
			circ(p, 30.0 * s, Color(0.30, 0.66, 0.36))
			circ(p, 21.0 * s, Color(0.42, 0.78, 0.44))
			ring(p, 13.0 * s, Color(0.26, 0.55, 0.30), 4.0 * s)
		1: # fish
			var tail := PackedVector2Array([
				p + Vector2(-24, 0) * s,
				p + Vector2(-46, -20 + wag * 30.0) * s,
				p + Vector2(-46, 20 + wag * 30.0) * s])
			draw_colored_polygon(tail, Color(0.98, 0.55, 0.22))
			var body := PackedVector2Array()
			for i in range(18):
				var ang: float = float(i) * TAU / 18.0
				body.append(p + Vector2(cos(ang) * 34.0, sin(ang) * 20.0) * s)
			draw_colored_polygon(body, Color(0.98, 0.68, 0.28))
			draw_arc(p + Vector2(2, 0) * s, 16.0 * s, -1.1, 1.1, 14,
				Color(0.92, 0.45, 0.18), 5.0 * s, true)
			circ(p + Vector2(18, -5) * s, 5.0 * s, Color(0.12, 0.14, 0.18))
			circ(p + Vector2(20, -7) * s, 2.0 * s, Color.WHITE)
		2: # seahorse
			draw_arc(p + Vector2(0, 8) * s, 20.0 * s, -0.4, 3.6, 24,
				Color(0.98, 0.80, 0.30), 13.0 * s, true)
			circ(p + Vector2(6, -24) * s, 13.0 * s, Color(0.98, 0.80, 0.30))
			rr(Rect2(p + Vector2(14, -30) * s, Vector2(22, 10) * s), Color(0.98, 0.80, 0.30), 5)
			for i in range(3):
				star(p + Vector2(-8 + i * 8, -38 - (i % 2) * 4) * s, 7.0 * s,
					Color(0.95, 0.55, 0.25))
			circ(p + Vector2(9, -27) * s, 3.5 * s, Color(0.14, 0.14, 0.18))
			draw_arc(p + Vector2(-16, -2) * s, 12.0 * s, 2.2, 4.4, 14,
				Color(0.95, 0.62, 0.28), 6.0 * s, true)
		3: # crab
			for side in [-1.0, 1.0]:
				var sd: float = side
				for i in range(3):
					var ly: float = -8.0 + float(i) * 12.0
					draw_line(p + Vector2(sd * 24, ly) * s,
						p + Vector2(sd * 46, ly + 16.0 + wag * 12.0 * sd) * s,
						Color(0.90, 0.38, 0.28), 6.0 * s, true)
				circ(p + Vector2(sd * 36, -26) * s, 14.0 * s, Color(0.94, 0.44, 0.30))
				draw_colored_polygon(PackedVector2Array([
					p + Vector2(sd * 36, -38) * s, p + Vector2(sd * 52, -48) * s,
					p + Vector2(sd * 44, -28) * s]), Color(0.94, 0.44, 0.30))
			var shell := PackedVector2Array()
			for i in range(18):
				var ang: float = float(i) * TAU / 18.0
				shell.append(p + Vector2(cos(ang) * 30.0, sin(ang) * 21.0) * s)
			draw_colored_polygon(shell, Color(0.92, 0.42, 0.30))
			circ(p + Vector2(-10, -22) * s, 6.0 * s, Color.WHITE)
			circ(p + Vector2(10, -22) * s, 6.0 * s, Color.WHITE)
			circ(p + Vector2(-10, -23) * s, 3.0 * s, Color(0.12, 0.14, 0.18))
			circ(p + Vector2(10, -23) * s, 3.0 * s, Color(0.12, 0.14, 0.18))

func _draw_jelly(p: Vector2, phase: float) -> void:
	var pulse: float = 1.0 + sin(time * 3.2 + phase) * 0.10
	var col := Color(0.96, 0.55, 0.88, 0.90)
	for i in range(5):
		var tx: float = -24.0 + float(i) * 12.0
		var sway: float = sin(time * 4.0 + phase + float(i)) * 7.0
		draw_line(p + Vector2(tx, 8), p + Vector2(tx + sway, 34),
			Color(0.96, 0.55, 0.88, 0.75), 5.0, true)
		draw_line(p + Vector2(tx + sway, 34), p + Vector2(tx - sway, 56),
			Color(0.96, 0.55, 0.88, 0.55), 4.0, true)
	var dome := PackedVector2Array()
	for i in range(17):
		var ang: float = PI + float(i) * PI / 16.0
		dome.append(p + Vector2(cos(ang) * 34.0 * pulse, sin(ang) * 30.0))
	dome.append(p + Vector2(34, 10))
	dome.append(p + Vector2(-34, 10))
	draw_colored_polygon(dome, col)
	circ(p + Vector2(-12, -14), 6, Color(1, 1, 1, 0.55))
	circ(p + Vector2(10, -6), 4, Color(1, 1, 1, 0.45))
	circ(p + Vector2(-9, -2), 3.5, Color(0.35, 0.16, 0.38))
	circ(p + Vector2(9, -2), 3.5, Color(0.35, 0.16, 0.38))

func _draw() -> void:
	grad_bg(Color(0.16, 0.62, 0.74), Color(0.05, 0.34, 0.52))
	# light rays + bubbles
	for i in range(5):
		var rx: float = 180.0 + float(i) * 240.0 + sin(time * 0.4 + float(i)) * 18.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(rx, top_pad), Vector2(rx + 70, top_pad),
			Vector2(rx + 190, H), Vector2(rx + 60, H)]), Color(1, 1, 1, 0.05))
	for i in range(22):
		var bx: float = fmod(float(i * 211 + 60), W)
		var by: float = H - fmod(time * (22.0 + float(i % 5) * 7.0) + float(i * 83), H - top_pad)
		ring(Vector2(bx, by), 5.0 + float(i % 3) * 3.0, Color(1, 1, 1, 0.35), 2.0)
	# sandy floor + seaweed + coral
	draw_rect(Rect2(0, H - 52, W, 52), Color(0.92, 0.82, 0.58))
	draw_rect(Rect2(0, H - 52, W, 10), Color(0.98, 0.90, 0.68))
	for i in range(9):
		var wx: float = 340.0 + float(i) * 82.0
		var sway: float = sin(time * 1.6 + float(i) * 1.3) * 10.0
		draw_line(Vector2(wx, H - 44), Vector2(wx + sway, H - 118),
			Color(0.22, 0.66, 0.38), 9.0, true)
		draw_line(Vector2(wx + 16, H - 44), Vector2(wx + 16 - sway, H - 96),
			Color(0.30, 0.76, 0.44), 7.0, true)
	for i in range(4):
		var cxp: float = 420.0 + float(i) * 190.0
		circ(Vector2(cxp, H - 58), 20, Color(0.98, 0.52, 0.48))
		circ(Vector2(cxp + 24, H - 50), 14, Color(0.98, 0.66, 0.42))
		circ(Vector2(cxp - 24, H - 50), 13, Color(0.92, 0.45, 0.62))
	# reef wall with gate gap
	var reef := Color(0.55, 0.42, 0.62)
	for i in range(7):
		var ry: float = top_pad + 30.0 + float(i) * 92.0
		if ry > GATE.position.y - 30.0 and ry < GATE.position.y + GATE.size.y:
			continue
		circ(Vector2(1062, ry), 42, reef.darkened(0.08 * float(i % 3)))
		circ(Vector2(1044, ry + 26), 26, reef.lightened(0.10))
	# open water gate
	var glow: float = 0.55 + 0.30 * sin(time * 3.0)
	rr(GATE, Color(0.35, 0.95, 0.85, 0.20 + glow * 0.15), 26)
	rr_outline(GATE, Color(0.45, 1.0, 0.88, glow), 26, 6)
	for i in range(3):
		var ax: float = GATE.position.x + 34.0 + float(i) * 48.0
		var ay: float = GATE.get_center().y + sin(time * 3.0 + float(i)) * 8.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(ax + 18, ay), Vector2(ax - 12, ay - 16), Vector2(ax - 12, ay + 16)]),
			Color(0.55, 1.0, 0.90, 0.85))
	txt("OPEN", GATE.get_center().x, GATE.position.y - 44, 30, Color(0.65, 1.0, 0.92), 180)
	txt("WATER", GATE.get_center().x, GATE.position.y - 12, 30, Color(0.65, 1.0, 0.92), 180)
	# cleanup boat
	var bob: float = sin(time * 1.8) * 5.0
	var boat: Rect2 = Rect2(BOAT.position + Vector2(0, bob), BOAT.size)
	rr(boat.grow(4), Color(0, 0, 0, 0.22), 22)
	rr(boat, Color(0.98, 0.80, 0.28, 0.28), 20)
	rr_outline(boat, Color(0.98, 0.80, 0.28), 20, 5)
	# hull
	draw_colored_polygon(PackedVector2Array([
		boat.position + Vector2(18, 108), boat.position + Vector2(244, 108),
		boat.position + Vector2(214, 158), boat.position + Vector2(52, 158)]),
		Color(0.88, 0.36, 0.28))
	rr(Rect2(boat.position + Vector2(18, 96), Vector2(226, 16)), Color(0.98, 0.92, 0.80), 7)
	# cabin + mast + flag
	rr(Rect2(boat.position + Vector2(96, 40), Vector2(84, 58)), Color(0.97, 0.97, 0.99), 10)
	rr(Rect2(boat.position + Vector2(110, 52), Vector2(24, 24)), Color(0.45, 0.78, 0.95), 6)
	rr(Rect2(boat.position + Vector2(144, 52), Vector2(24, 24)), Color(0.45, 0.78, 0.95), 6)
	draw_line(boat.position + Vector2(52, 100), boat.position + Vector2(52, 8),
		Color(0.45, 0.32, 0.20), 7.0, true)
	draw_colored_polygon(PackedVector2Array([
		boat.position + Vector2(52, 8), boat.position + Vector2(96, 20),
		boat.position + Vector2(52, 34)]), Color(0.30, 0.85, 0.55))
	# collected trash pile on deck
	for i in range(mini(trash_done, 6)):
		_draw_trash(i % TRASH_NAMES.size(),
			boat.position + Vector2(196 + (i % 3) * 26, 78 - (i / 3) * 30), 0.55)
	txt("CLEANUP BOAT", boat.get_center().x, boat.position.y - 14, 28,
		Color(1.0, 0.92, 0.55), 300)
	# jellies under items
	for j in jellies:
		var jd: Dictionary = j
		var jp: Vector2 = jd["pos"]
		_draw_jelly(jp, float(jd["phase"]))
	# items (dragged one last, bigger, with ring + target hint)
	for pass_i in range(2):
		for i in range(items.size()):
			var d: Dictionary = items[i]
			if bool(d["done"]):
				continue
			var is_drag: bool = i == drag_i
			if (pass_i == 1) != is_drag:
				continue
			var pos: Vector2 = d["pos"]
			var kind: int = d["kind"]
			var sub: int = d["sub"]
			var phase: float = d["phase"]
			var bob_i: float = sin(time * 2.4 + phase) * 5.0
			var draw_p: Vector2 = pos + Vector2(0, bob_i)
			circ(draw_p + Vector2(0, 30), 30, Color(0, 0, 0, 0.16))
			if is_drag:
				ring(draw_p, 52.0 + sin(time * 6.0) * 4.0, Color(1, 1, 1, 0.9), 5.0)
				var target: Vector2 = BOAT.get_center() if kind == 0 else GATE.get_center()
				draw_dashed_line(draw_p, target, Color(1, 1, 1, 0.45), 4.0, 16.0)
			if kind == 0:
				_draw_trash(sub, draw_p, 1.15 if is_drag else 1.0)
				txt("TRASH", draw_p.x, draw_p.y + 58, 20, Color(1, 1, 1, 0.85), 110)
			else:
				_draw_animal(sub, draw_p, 1.15 if is_drag else 1.0, phase)
				txt("HELP!", draw_p.x, draw_p.y + 58, 20, Color(0.70, 1.0, 0.92), 110)
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.9
		circ(pos, 8.0 * a + 2.0, Color(col.r, col.g, col.b, a))
	# timer bar
	var tfrac: float = clampf(time_left / 85.0, 0.0, 1.0)
	rr(Rect2(360, top_pad + 8, 560, 15), Color(0, 0, 0, 0.40), 8)
	var tcol: Color = Color(0.95, 0.38, 0.32) if time_left < 15.0 else Color(0.50, 0.95, 0.70)
	rr(Rect2(360, top_pad + 8, 560.0 * tfrac, 15), tcol, 8)
	# message pill
	var pill := Rect2(320, H - 100, 640, 58)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.05, 0.26, 0.38, 0.94), 20)
		txt(msg, 640, H - 62, 27, Color.WHITE, 620)
	else:
		rr(pill, Color(0, 0, 0, 0.36), 20)
		txt("Trash -> boat (left). Animals -> gate (right). Dodge jellies!", 640, H - 62, 26,
			Color(1, 1, 1, 0.95), 620)
	if banner_t >= 0.0:
		txt("LEVEL CLEAR!", 640, 360, 66, Color(0.60, 1.0, 0.75), 700)

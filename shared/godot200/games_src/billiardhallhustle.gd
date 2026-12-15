extends "res://scripts/game_base.gd"
## Billiard Hall Hustle — landscape 1280x720. Pull back from the cue ball
## to aim and set power, release to shoot. Pocket the numbered balls IN
## ORDER (lowest first): wrong ball or a scratch is a foul. Pick side spin
## (english) with the buttons under the table. 5 rounds, growing racks.

var round_n: int = 1
var balls: Array = []        # {num, pos, vel, pocketed} num 0 = cue
var shots_left: int = 9
var fouls: int = 0
var pocketed_count: int = 0
var rack_size: int = 3
var rolling: bool = false
var banner_t: float = -1.0
var aiming: bool = false
var aim_start := Vector2.ZERO
var aim_now := Vector2.ZERO
var spin_x: float = 0.0      # -1 left english, 0 none, 1 right english
var shot_hit_target: bool = false
var shot_target: int = -1
var shot_pocketed: Array = []   # nums pocketed during current shot
var shot_scratch: bool = false
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var lrng := RandomNumberGenerator.new()

const TABLE := Rect2(96, 128, 1088, 484)
const BALL_R := 17.0
const POCKET_R := 30.0
const FRICTION := 150.0
const MAX_POWER := 1150.0
const BALL_COLORS: Array = [Color(0.98, 0.80, 0.18), Color(0.24, 0.44, 0.95),
	Color(0.92, 0.28, 0.26), Color(0.58, 0.32, 0.88), Color(0.97, 0.55, 0.20),
	Color(0.22, 0.70, 0.38), Color(0.62, 0.30, 0.22), Color(0.16, 0.16, 0.20)]
const SPIN_BTNS: Array = [Rect2(430, 656, 130, 48), Rect2(575, 656, 130, 48),
	Rect2(720, 656, 130, 48)]

func meta() -> Dictionary:
	return {"title": "Billiard Hall Hustle", "tagline": "Lowest ball first. No fouls.",
		"howto": ["Pull back from the cue ball to aim, release to shoot.",
			"Pocket balls in order: 1, then 2, then 3...",
			"Wrong ball or scratching the cue is a foul (-1 shot).",
			"Tap LEFT / CENTRE / RIGHT for spin. Clear 5 racks!"],
		"bg": Color(0.10, 0.30, 0.22), "accent": Color(0.98, 0.80, 0.30),
		"accent2": Color(0.92, 0.40, 0.34)}

func start_game() -> void:
	round_n = 1
	_load_round()

func _pockets() -> Array:
	var x0: float = TABLE.position.x
	var y0: float = TABLE.position.y
	var x1: float = TABLE.position.x + TABLE.size.x
	var y1: float = TABLE.position.y + TABLE.size.y
	return [Vector2(x0, y0), Vector2(640, y0 - 4), Vector2(x1, y0),
		Vector2(x0, y1), Vector2(640, y1 + 4), Vector2(x1, y1)]

func _load_round() -> void:
	rack_size = 2 + round_n            # 3..7 balls
	shots_left = rack_size * 3
	fouls = 0
	pocketed_count = 0
	rolling = false
	banner_t = -1.0
	aiming = false
	spin_x = 0.0
	particles = []
	lrng.seed = 7300 + round_n * 449
	balls = [{"num": 0, "pos": Vector2(300, 384), "vel": Vector2.ZERO, "pocketed": false}]
	# scatter the rack on the right two-thirds, clear of pockets and each other
	for n in range(1, rack_size + 1):
		var pos := Vector2(lrng.randf_range(560, 1060), lrng.randf_range(200, 570))
		for tries in range(24):
			var ok: bool = true
			for b in balls:
				var d: Dictionary = b
				var p: Vector2 = d["pos"]
				if p.distance_to(pos) < 78.0:
					ok = false
			for pk in _pockets():
				var pp: Vector2 = pk
				if pp.distance_to(pos) < 86.0:
					ok = false
			if ok:
				break
			pos = Vector2(lrng.randf_range(560, 1060), lrng.randf_range(200, 570))
		balls.append({"num": n, "pos": pos, "vel": Vector2.ZERO, "pocketed": false})
	msg = "Round %d: pocket %d balls in order. %d shots!" % [round_n, rack_size, shots_left]
	msg_t = 3.2
	_update_hud()

func _target_num() -> int:
	for n in range(1, rack_size + 1):
		for b in balls:
			var d: Dictionary = b
			if int(d["num"]) == n and not bool(d["pocketed"]):
				return n
	return -1

func _cue() -> Dictionary:
	var d: Dictionary = balls[0]
	return d

func _update_hud() -> void:
	var t: int = _target_num()
	var t_s: String = "-" if t < 0 else str(t)
	ctx.set_hud("ROUND %d/5  TARGET %s  SHOTS %d  FOULS %d" % [round_n, t_s, shots_left, fouls])

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-190, 190),
			rng.randf_range(-260, -30)), "t": 0.0, "col": col})

func shoot(v: Vector2) -> bool:
	if rolling or banner_t >= 0.0 or v.length() < 70.0:
		return false
	var cue: Dictionary = _cue()
	cue["vel"] = v.limit_length(MAX_POWER)
	balls[0] = cue
	rolling = true
	shots_left -= 1
	shot_target = _target_num()
	shot_hit_target = false
	shot_pocketed = []
	shot_scratch = false
	ctx.sfx("hit", 1.2)
	_update_hud()
	return true

func _respot(num: int) -> void:
	# put a ball back on the centre spot (or cue in the kitchen)
	for i in range(balls.size()):
		var d: Dictionary = balls[i]
		if int(d["num"]) != num:
			continue
		var spot := Vector2(300, 384) if num == 0 else Vector2(880, 384)
		for tries in range(16):
			var clear: bool = true
			for b in balls:
				var o: Dictionary = b
				if int(o["num"]) == num or bool(o["pocketed"]):
					continue
				var p: Vector2 = o["pos"]
				if p.distance_to(spot) < BALL_R * 2.4:
					clear = false
			if clear:
				break
			spot += Vector2(0, 44)
			if spot.y > TABLE.position.y + TABLE.size.y - 50.0:
				spot.y = TABLE.position.y + 60.0
				spot.x += 52.0
		d["pos"] = spot
		d["vel"] = Vector2.ZERO
		d["pocketed"] = false
		balls[i] = d
		return

func _resolve_shot() -> void:
	rolling = false
	var target_before: int = shot_target
	var good: bool = false
	var foul: bool = false
	var notes: Array = []
	for v in shot_pocketed:
		var n: int = v
		if n == target_before and not shot_scratch:
			good = true
			pocketed_count += 1
			var pts: int = 150 + n * 25
			ctx.add_score(pts)
			notes.append("Ball %d down! +%d" % [n, pts])
		else:
			foul = true
			_respot(n)
			notes.append("Ball %d was not next - respotted!" % n)
	if shot_scratch:
		foul = true
		_respot(0)
		notes.append("SCRATCH! Cue ball respotted.")
	if not shot_hit_target and shot_pocketed.is_empty() and not shot_scratch:
		foul = true
		notes.append("No contact with the target ball!")
	if foul:
		fouls += 1
		shots_left = maxi(0, shots_left - 1)
		ctx.sfx("bad")
	elif good:
		shots_left += 1
		ctx.sfx("coin")
		notes.append("Bonus shot earned.")
	else:
		ctx.sfx("tap", 0.9)
		notes.append("No pocket. Next shot.")
	msg = " ".join(notes)
	msg_t = 2.6
	_update_hud()
	if pocketed_count >= rack_size:
		var bonus: int = 300 + round_n * 120 + shots_left * 40
		ctx.add_score(bonus)
		ctx.sfx("win")
		banner_t = 2.0
		msg = "Rack cleared! Bonus +%d" % bonus
		msg_t = 2.0
	elif shots_left <= 0:
		ctx.end_game(false, "OUT OF SHOTS IN ROUND %d" % round_n)

func _step_balls(delta: float) -> void:
	if not rolling:
		return
	var target: int = _target_num()
	var max_speed: float = 0.0
	for b in balls:
		var d: Dictionary = b
		if not bool(d["pocketed"]):
			var v: Vector2 = d["vel"]
			max_speed = maxf(max_speed, v.length())
	var steps: int = maxi(1, int(max_speed * delta / 7.0) + 1)
	var dt: float = delta / float(steps)
	for s in range(steps):
		# move + friction + english curve on the cue
		for i in range(balls.size()):
			var d: Dictionary = balls[i]
			if bool(d["pocketed"]):
				continue
			var pos: Vector2 = d["pos"]
			var v: Vector2 = d["vel"]
			if int(d["num"]) == 0 and spin_x != 0.0 and v.length() > 60.0:
				var side := Vector2(-v.y, v.x).normalized()
				v += side * spin_x * 130.0 * dt
			var speed: float = v.length()
			if speed > 0.0:
				v = v.normalized() * maxf(0.0, speed - FRICTION * dt)
			pos += v * dt
			# cushions
			var min_x: float = TABLE.position.x + BALL_R
			var max_x: float = TABLE.position.x + TABLE.size.x - BALL_R
			var min_y: float = TABLE.position.y + BALL_R
			var max_y: float = TABLE.position.y + TABLE.size.y - BALL_R
			if pos.x < min_x:
				pos.x = min_x
				v.x = absf(v.x) * 0.82
				ctx.sfx("tap", 0.75)
			elif pos.x > max_x:
				pos.x = max_x
				v.x = -absf(v.x) * 0.82
				ctx.sfx("tap", 0.75)
			if pos.y < min_y:
				pos.y = min_y
				v.y = absf(v.y) * 0.82
				ctx.sfx("tap", 0.75)
			elif pos.y > max_y:
				pos.y = max_y
				v.y = -absf(v.y) * 0.82
				ctx.sfx("tap", 0.75)
			d["pos"] = pos
			d["vel"] = v
			balls[i] = d
		# ball-ball elastic collisions (equal mass)
		for i in range(balls.size()):
			for j in range(i + 1, balls.size()):
				var a: Dictionary = balls[i]
				var b: Dictionary = balls[j]
				if bool(a["pocketed"]) or bool(b["pocketed"]):
					continue
				var pa: Vector2 = a["pos"]
				var pb: Vector2 = b["pos"]
				var delta_p: Vector2 = pb - pa
				var dist: float = delta_p.length()
				if dist < BALL_R * 2.0 and dist > 0.01:
					var n: Vector2 = delta_p / dist
					var va: Vector2 = a["vel"]
					var vb: Vector2 = b["vel"]
					var rel: float = (va - vb).dot(n)
					if rel > 0.0:
						va -= n * rel * 0.96
						vb += n * rel * 0.96
						a["vel"] = va
						b["vel"] = vb
						ctx.sfx("hit", rng.randf_range(1.0, 1.3))
						# first contact tracking for the foul rule
						var na: int = a["num"]
						var nb: int = b["num"]
						if (na == 0 and nb == target) or (nb == 0 and na == target):
							shot_hit_target = true
					# separate overlap
					var push: float = (BALL_R * 2.0 - dist) * 0.5
					a["pos"] = pa - n * push
					b["pos"] = pb + n * push
					balls[i] = a
					balls[j] = b
		# pockets
		for i in range(balls.size()):
			var d: Dictionary = balls[i]
			if bool(d["pocketed"]):
				continue
			var pos: Vector2 = d["pos"]
			for pk in _pockets():
				var pp: Vector2 = pk
				if pos.distance_to(pp) < POCKET_R:
					var num: int = d["num"]
					d["pocketed"] = true
					d["vel"] = Vector2.ZERO
					balls[i] = d
					if num == 0:
						shot_scratch = true
						ctx.sfx("bad", 0.85)
					else:
						shot_pocketed.append(num)
						ctx.sfx("pop", 1.1)
						var col: Color = BALL_COLORS[(num - 1) % BALL_COLORS.size()]
						_burst(pp, col, 14)
					break
	# settled?
	var moving: bool = false
	for b in balls:
		var d: Dictionary = b
		if not bool(d["pocketed"]):
			var v: Vector2 = d["vel"]
			if v.length() > 12.0:
				moving = true
	if not moving:
		for i in range(balls.size()):
			var d: Dictionary = balls[i]
			d["vel"] = Vector2.ZERO
			balls[i] = d
		spin_x = 0.0
		_resolve_shot()

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var v: Vector2 = d["vel"]
		v.y += 500.0 * delta
		d["vel"] = v
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + v * delta
		if float(d["t"]) < 0.9:
			kept.append(d)
	particles = kept
	if banner_t >= 0.0:
		banner_t -= delta
		if banner_t < 0.0:
			round_n += 1
			if round_n > 5:
				ctx.end_game(true, "BILLIARD HALL HUSTLER!")
			else:
				_load_round()
		return
	_step_balls(delta)

func _aim_vector() -> Vector2:
	return (aim_start - aim_now) * 3.4

func handle_input(event: InputEvent) -> void:
	if rolling or banner_t >= 0.0:
		return
	if is_press(event):
		var p: Vector2 = press_pos(event)
		for i in range(3):
			var rect: Rect2 = SPIN_BTNS[i]
			if rect.has_point(p):
				spin_x = float(i - 1)
				ctx.sfx("ui")
				var names: Array = ["Left english", "Centre ball", "Right english"]
				var nm: String = names[i]
				msg = nm + " - now pull back and shoot."
				msg_t = 1.5
				return
		aiming = true
		aim_start = p
		aim_now = p
	elif event is InputEventScreenDrag and aiming:
		aim_now = press_pos(event)
	elif is_release(event) and aiming:
		aim_now = press_pos(event)
		aiming = false
		var v: Vector2 = _aim_vector()
		if v.length() >= 80.0:
			shoot(v)
		else:
			msg = "Pull back further for more power!"
			msg_t = 1.3
			ctx.sfx("ui")

func smoke_exercise() -> Dictionary:
	# line the cue up behind the target ball, aimed at its nearest pocket,
	# and take the real shot; the target must drop (or at least be struck)
	var target: int = _target_num()
	var tpos := Vector2.ZERO
	var tidx: int = -1
	for i in range(balls.size()):
		var d: Dictionary = balls[i]
		if int(d["num"]) == target:
			tpos = d["pos"]
			tidx = i
	if tidx < 0:
		return {"ok": false}
	var best_pocket := Vector2.ZERO
	var best_d: float = 1e9
	for pk in _pockets():
		var pp: Vector2 = pk
		var dist: float = tpos.distance_to(pp)
		if dist < best_d:
			best_d = dist
			best_pocket = pp
	var dir: Vector2 = (best_pocket - tpos).normalized()
	# clear the lane: park other object balls along the far cushion
	for i in range(balls.size()):
		var d: Dictionary = balls[i]
		var num: int = d["num"]
		if num != 0 and num != target:
			d["pos"] = Vector2(180 + num * 60, TABLE.position.y + 44)
			d["vel"] = Vector2.ZERO
			balls[i] = d
	var cue: Dictionary = _cue()
	cue["pos"] = tpos - dir * 150.0
	cue["vel"] = Vector2.ZERO
	balls[0] = cue
	var before_shots: int = shots_left
	var before_pocketed: int = pocketed_count
	var shot: bool = shoot(dir * 720.0)
	var guard: int = 0
	while rolling and guard < 600:
		_step_balls(1.0 / 60.0)
		guard += 1
	var ok: bool = shot and shots_left < before_shots + 1 \
		and (pocketed_count > before_pocketed or shot_hit_target)
	return {"ok": ok, "target": target, "pocketed": pocketed_count,
		"hit_target": shot_hit_target, "round": round_n, "score": ctx.score}

# --- drawing ---
func _draw_ball(d: Dictionary) -> void:
	var pos: Vector2 = d["pos"]
	var num: int = d["num"]
	circ(pos + Vector2(3, 5), BALL_R, Color(0, 0, 0, 0.28))
	if num == 0:
		circ(pos, BALL_R, Color(0.99, 0.99, 1.0))
		circ(pos + Vector2(-5, -6), 6, Color(1, 1, 1, 0.95))
		if spin_x != 0.0:
			circ(pos + Vector2(spin_x * 9.0, 0), 4.5, Color(0.92, 0.34, 0.30))
		return
	var col: Color = BALL_COLORS[(num - 1) % BALL_COLORS.size()]
	circ(pos, BALL_R, col)
	# stripe for balls 5+ (9-ball style flavour)
	if num >= 5:
		rr(Rect2(pos + Vector2(-BALL_R, -7), Vector2(BALL_R * 2, 14)), Color(0.98, 0.98, 1.0), 6)
	circ(pos, 10.5, Color(0.98, 0.98, 1.0))
	txt("%d" % num, pos.x, pos.y + 7, 20, Color(0.14, 0.14, 0.20), 40)
	circ(pos + Vector2(-6, -8), 4.5, Color(1, 1, 1, 0.75))
	if num == _target_num() and not rolling:
		ring(pos, BALL_R + 9.0 + sin(time * 5.0) * 3.0, Color(1.0, 0.88, 0.35), 4.5)

func _draw() -> void:
	grad_bg(Color(0.16, 0.20, 0.34), Color(0.08, 0.11, 0.22))
	# hanging lamps
	for i in range(3):
		var lx: float = 340.0 + float(i) * 300.0
		draw_line(Vector2(lx, top_pad - 10), Vector2(lx, top_pad + 22),
			Color(0, 0, 0, 0.6), 5.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(lx - 52, top_pad + 52), Vector2(lx + 52, top_pad + 52),
			Vector2(lx + 22, top_pad + 20), Vector2(lx - 22, top_pad + 20)]),
			Color(0.16, 0.52, 0.36))
		circ(Vector2(lx, top_pad + 58), 15, Color(1.0, 0.92, 0.60, 0.9))
		circ(Vector2(lx, top_pad + 58), 44, Color(1.0, 0.92, 0.60, 0.10))
	# table: wood rail, cushions, cloth
	rr(TABLE.grow(34), Color(0.36, 0.22, 0.13), 36)
	rr(TABLE.grow(34), Color(0, 0, 0, 0.0), 36)
	rr_outline(TABLE.grow(34), Color(0.52, 0.34, 0.20), 36, 5)
	rr(TABLE.grow(14), Color(0.12, 0.44, 0.30), 24)
	rr(TABLE, Color(0.16, 0.58, 0.38), 16)
	for i in range(8):
		if i % 2 == 0:
			continue
		var sx: float = TABLE.position.x + float(i) * TABLE.size.x / 8.0
		draw_rect(Rect2(sx, TABLE.position.y, TABLE.size.x / 8.0, TABLE.size.y),
			Color(1, 1, 1, 0.04))
	# head string + spots
	draw_line(Vector2(372, TABLE.position.y), Vector2(372, TABLE.position.y + TABLE.size.y),
		Color(1, 1, 1, 0.28), 3.0)
	circ(Vector2(880, 384), 5, Color(1, 1, 1, 0.5))
	circ(Vector2(300, 384), 5, Color(1, 1, 1, 0.5))
	# rail diamonds
	for i in range(7):
		var dx: float = TABLE.position.x + float(i + 1) * TABLE.size.x / 8.0
		star(Vector2(dx, TABLE.position.y - 24), 8, Color(0.95, 0.90, 0.78))
		star(Vector2(dx, TABLE.position.y + TABLE.size.y + 24), 8, Color(0.95, 0.90, 0.78))
	# pockets
	for pk in _pockets():
		var pp: Vector2 = pk
		circ(pp, POCKET_R + 7.0, Color(0.55, 0.40, 0.22))
		circ(pp, POCKET_R, Color(0.05, 0.05, 0.08))
		ring(pp, POCKET_R, Color(0.75, 0.60, 0.34), 4.0)
	# aim guide: line to first contact + ghost ball + power
	if aiming and not rolling:
		var cue: Dictionary = _cue()
		var cpos: Vector2 = cue["pos"]
		var v: Vector2 = _aim_vector()
		var power: float = clampf(v.length() / MAX_POWER, 0.0, 1.0)
		if v.length() > 40.0:
			var dir: Vector2 = v.normalized()
			# find first ball along the ray for the ghost-ball preview
			var hit_dist: float = 560.0
			var hit_pos := Vector2.ZERO
			var has_hit: bool = false
			for b in balls:
				var d: Dictionary = b
				if int(d["num"]) == 0 or bool(d["pocketed"]):
					continue
				var p: Vector2 = d["pos"]
				var rel: Vector2 = p - cpos
				var along: float = rel.dot(dir)
				if along <= 0.0:
					continue
				var perp: float = absf(rel.cross(dir))
				if perp < BALL_R * 2.0:
					var contact: float = along - sqrt(maxf(0.0,
						BALL_R * BALL_R * 4.0 - perp * perp))
					if contact < hit_dist:
						hit_dist = contact
						hit_pos = p
						has_hit = true
			var end_p: Vector2 = cpos + dir * hit_dist
			for i in range(1, 16):
				var p: Vector2 = cpos + dir * (hit_dist * float(i) / 15.0)
				circ(p, 4.5, Color(1, 1, 1, 0.75))
			ring(end_p, BALL_R, Color(1, 1, 1, 0.85), 3.5)
			if has_hit:
				var deflect: Vector2 = (hit_pos - end_p).normalized()
				draw_line(hit_pos, hit_pos + deflect * 90.0,
					Color(1.0, 0.88, 0.35, 0.85), 5.0, true)
				circ(hit_pos + deflect * 90.0, 6, Color(1.0, 0.88, 0.35, 0.85))
			draw_line(cpos, aim_now, Color(1, 1, 1, 0.35), 4.0, true)
		var meter := Rect2(490, 656, 300, 20)
		rr(Rect2(meter.position - Vector2(0, 30), meter.size), Color(0, 0, 0, 0.45), 10)
		var pcol: Color = Color(0.45, 0.90, 0.50).lerp(Color(0.95, 0.35, 0.28), power)
		rr(Rect2(meter.position - Vector2(0, 30),
			Vector2(meter.size.x * power, meter.size.y)), pcol, 10)
	# balls
	for b in balls:
		var d: Dictionary = b
		if not bool(d["pocketed"]):
			_draw_ball(d)
	# pocketed tray (top right of table)
	var tray_x: float = 1010.0
	for n in range(1, rack_size + 1):
		var cx: float = tray_x + float(n - 1) * 42.0
		var is_down: bool = false
		for b in balls:
			var d: Dictionary = b
			if int(d["num"]) == n and bool(d["pocketed"]):
				is_down = true
		var col: Color = BALL_COLORS[(n - 1) % BALL_COLORS.size()]
		circ(Vector2(cx, top_pad + 30), 17, col if is_down else Color(0, 0, 0, 0.35))
		if is_down:
			circ(Vector2(cx, top_pad + 30), 10, Color(0.98, 0.98, 1.0))
			txt("%d" % n, cx, top_pad + 37, 19, Color(0.14, 0.14, 0.20), 36)
		elif n == _target_num():
			ring(Vector2(cx, top_pad + 30), 20, Color(1.0, 0.88, 0.35), 3.5)
			txt("%d" % n, cx, top_pad + 37, 19, Color.WHITE, 36)
		else:
			txt("%d" % n, cx, top_pad + 37, 19, Color(1, 1, 1, 0.55), 36)
	txt("ORDER", tray_x - 62, top_pad + 37, 22, Color(1, 1, 1, 0.85), 90)
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.9
		star(pos, 10.0 * a + 3.0, Color(col.r, col.g, col.b, a))
	# spin buttons
	var spin_labels: Array = ["< LEFT", "CENTRE", "RIGHT >"]
	for i in range(3):
		var rect: Rect2 = SPIN_BTNS[i]
		var active: bool = int(spin_x) == i - 1
		rr(rect.grow(3), Color(0, 0, 0, 0.30), 16)
		rr(rect, Color(0.98, 0.80, 0.30) if active else Color(1, 1, 1, 0.16), 14)
		var label: String = spin_labels[i]
		txt(label, rect.get_center().x, rect.get_center().y + 9, 25,
			Color(0.22, 0.16, 0.04) if active else Color.WHITE, 126)
	txt("SPIN", 640, 650, 20, Color(1, 1, 1, 0.75), 120)
	# message pill
	var pill := Rect2(36, 656, 380, 48)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.08, 0.26, 0.20, 0.94), 18)
		txt(msg, pill.get_center().x, pill.get_center().y + 9, 23, Color.WHITE, 368)
	else:
		rr(pill, Color(0, 0, 0, 0.36), 18)
		txt("Pull back from the cue ball, release to shoot.", pill.get_center().x,
			pill.get_center().y + 9, 22, Color(1, 1, 1, 0.95), 368)
	if banner_t >= 0.0:
		txt("RACK CLEARED!", 640, 370, 64, Color(1.0, 0.92, 0.45), 700)

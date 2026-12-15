extends "res://scripts/game_base.gd"
## Bowling Alley Stars — portrait 720x1280. Drag the ball sideways to line
## up, tap ROLL, then flick up the lane; curve your flick to add spin and
## hook into the pocket. Pin chain physics, strikes and spares, 10 frames
## with the lane oil pattern changing every two frames. 650+ to win.

var frame: int = 1
var roll_in_frame: int = 1
var pins: Array = []         # {pos, standing, fall_t, fall_dir, knock_at}
var ball := Vector2(360, 1060)
var vel := Vector2.ZERO
var spin: float = 0.0
var phase: String = "position"   # position | swipe | rolling | settle
var settle_t: float = 0.0
var frame_first: int = -1        # pins on first roll of the frame
var total_pins: int = 0
var strikes: int = 0
var spares: int = 0
var gutter_ball: bool = false
var drag_start := Vector2.ZERO
var drag_now := Vector2.ZERO
var dragging: bool = false
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var lrng := RandomNumberGenerator.new()

const LANE := Rect2(150, 150, 420, 1010)
const BALL_R := 34.0
const PIN_R := 21.0
const HEAD_PIN := Vector2(360, 372)
const ROLL_BTN := Rect2(210, 1146, 300, 88)
const TARGET_SCORE := 650

func meta() -> Dictionary:
	return {"title": "Bowling Alley Stars", "tagline": "Hook it into the pocket!",
		"howto": ["Drag the ball left or right to line up your shot.",
			"Tap ROLL, then flick UP the lane to throw.",
			"Curve your flick sideways to add spin and hook.",
			"10 frames. Strikes and spares pay big. Score 650+!"],
		"bg": Color(0.12, 0.10, 0.30), "accent": Color(0.98, 0.55, 0.30),
		"accent2": Color(0.35, 0.85, 0.95)}

func start_game() -> void:
	frame = 1
	total_pins = 0
	strikes = 0
	spares = 0
	lrng.seed = 4100
	_start_frame()

func _oil() -> float:
	# hook multiplier; the pattern changes every two frames
	var patterns: Array = [1.0, 1.35, 0.65, 1.5, 0.8]
	var v: float = patterns[(frame - 1) / 2]
	return v

func _oil_name() -> String:
	var names: Array = ["House oil", "Dry lanes - big hook!", "Heavy oil - slides straight",
		"Desert dry - huge hook!", "Flooded - barely hooks"]
	var s: String = names[(frame - 1) / 2]
	return s

func _rack_pins() -> void:
	pins = []
	for row in range(4):
		for i in range(row + 1):
			var px: float = HEAD_PIN.x + (float(i) - float(row) * 0.5) * 56.0
			var py: float = HEAD_PIN.y - float(row) * 50.0
			pins.append({"pos": Vector2(px, py), "standing": true,
				"fall_t": 0.0, "fall_dir": Vector2(0, -1), "knock_at": -1.0})

func _start_frame() -> void:
	roll_in_frame = 1
	frame_first = -1
	_rack_pins()
	_reset_ball()
	msg = "Frame %d of 10 - %s. Drag to line up!" % [frame, _oil_name()]
	msg_t = 3.0
	_update_hud()

func _reset_ball() -> void:
	ball = Vector2(360, 1060)
	vel = Vector2.ZERO
	spin = 0.0
	gutter_ball = false
	phase = "position"
	dragging = false

func _standing() -> int:
	var n: int = 0
	for p in pins:
		var d: Dictionary = p
		if bool(d["standing"]):
			n += 1
	return n

func _update_hud() -> void:
	ctx.set_hud("FRAME %d/10  ROLL %d  PINS %d  X %d  / %d" % [frame, roll_in_frame,
		_standing(), strikes, spares])

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-230, 230),
			rng.randf_range(-300, 20)), "t": 0.0, "col": col})

func launch(v: Vector2, spin_in: float) -> bool:
	if phase == "rolling" or phase == "settle":
		return false
	vel = v
	# guarantee a playable throw speed up the lane
	vel.y = clampf(vel.y, -1250.0, -620.0)
	vel.x = clampf(vel.x, -420.0, 420.0)
	spin = clampf(spin_in, -1.0, 1.0)
	gutter_ball = false
	phase = "rolling"
	ctx.sfx("power", 0.9)
	return true

func _knock_pin(i: int, dir: Vector2, delay: float) -> void:
	var d: Dictionary = pins[i]
	if not bool(d["standing"]):
		return
	d["standing"] = false
	d["fall_t"] = 0.0
	d["fall_dir"] = dir
	d["knock_at"] = delay
	pins[i] = d
	# chain: neighbours get clipped by the flying pin
	var pos: Vector2 = d["pos"]
	for j in range(pins.size()):
		if j == i:
			continue
		var o: Dictionary = pins[j]
		if not bool(o["standing"]):
			continue
		var opos: Vector2 = o["pos"]
		var dist: float = pos.distance_to(opos)
		if dist < 82.0:
			var chance: float = clampf(1.02 - dist / 82.0, 0.12, 0.82)
			# pins behind the hit fall far more reliably than pins in front
			if opos.y < pos.y - 8.0:
				chance = minf(0.90, chance + 0.16)
			if lrng.randf() < chance:
				var ndir: Vector2 = (opos - pos).normalized()
				_knock_pin(j, ndir, delay + 0.07 + dist * 0.0009)

func _resolve_roll() -> void:
	var down: int = 10 - _standing()
	if roll_in_frame == 1:
		frame_first = down
		var gained: int = down
		if down == 10:
			strikes += 1
			gained += 10
			msg = "STRIKE!!! Frame %d cleared in one!" % frame
			ctx.sfx("win")
			_burst(Vector2(360, 300), Color(1.0, 0.85, 0.30), 26)
		elif gutter_ball:
			msg = "Gutter ball! Keep it on the lane."
			ctx.sfx("bad")
		else:
			msg = "%d pins down. %d left for the spare." % [down, 10 - down]
			ctx.sfx("good")
		total_pins += down
		ctx.add_score(gained * 10)
		msg_t = 2.4
		phase = "settle"
		settle_t = 1.5
	else:
		var second: int = down - frame_first
		var gained: int = second
		if down == 10 and frame_first < 10:
			spares += 1
			gained += 5
			msg = "SPARE! Picked them all up!"
			ctx.sfx("win")
			_burst(Vector2(360, 300), Color(0.45, 0.90, 1.0), 20)
		elif gutter_ball:
			msg = "Gutter again. Frame over."
			ctx.sfx("bad")
		else:
			msg = "%d more down. Frame total %d." % [second, down]
			ctx.sfx("good")
		total_pins += second
		ctx.add_score(gained * 10)
		msg_t = 2.4
		phase = "settle"
		settle_t = 1.5
	_update_hud()

func _advance_after_settle() -> void:
	var down: int = 10 - _standing()
	if roll_in_frame == 1 and down < 10:
		roll_in_frame = 2
		_reset_ball()
		msg = "Second roll: %d pins standing. Line up!" % _standing()
		msg_t = 2.2
		_update_hud()
		return
	frame += 1
	if frame > 10:
		if ctx.score >= TARGET_SCORE:
			ctx.end_game(true, "BOWLING ALLEY STAR!")
		else:
			ctx.end_game(false, "SHORT OF %d - RUN IT BACK" % TARGET_SCORE)
	else:
		_start_frame()

func _step_ball(delta: float) -> void:
	if phase != "rolling":
		return
	var steps: int = maxi(1, int(vel.length() * delta / 10.0) + 1)
	var dt: float = delta / float(steps)
	for s in range(steps):
		# hook: spin bites harder as the ball slows near the pins
		var grip: float = clampf((1060.0 - ball.y) / 700.0, 0.15, 1.0)
		vel.x += spin * 300.0 * _oil() * grip * dt
		vel.y = move_toward(vel.y, 0.0, 55.0 * dt)
		ball += vel * dt
		# gutters swallow the ball
		if not gutter_ball and (ball.x < LANE.position.x + 18.0 \
				or ball.x > LANE.position.x + LANE.size.x - 18.0):
			gutter_ball = true
			ball.x = LANE.position.x - 6.0 if ball.x < 360.0 \
				else LANE.position.x + LANE.size.x + 6.0
			vel.x = 0.0
			spin = 0.0
			ctx.sfx("bad", 0.8)
			msg = "Into the gutter..."
			msg_t = 1.6
		if gutter_ball:
			ball.x = LANE.position.x - 6.0 if ball.x < 360.0 \
				else LANE.position.x + LANE.size.x + 6.0
		# pin collisions (only on the lane)
		if not gutter_ball:
			for i in range(pins.size()):
				var d: Dictionary = pins[i]
				if not bool(d["standing"]):
					continue
				var pos: Vector2 = d["pos"]
				if ball.distance_to(pos) < BALL_R + PIN_R - 6.0:
					var dir: Vector2 = (pos - ball).normalized()
					_knock_pin(i, dir, 0.0)
					ctx.sfx("hit", rng.randf_range(0.95, 1.2))
					_burst(pos, Color(1, 1, 1), 5)
					# ball deflects a little, keeps most of its drive
					vel.x += dir.x * 90.0
					vel.y *= 0.94
		if ball.y < 168.0 or vel.y > -60.0:
			_resolve_roll()
			return

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var v: Vector2 = d["vel"]
		v.y += 540.0 * delta
		d["vel"] = v
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + v * delta
		if float(d["t"]) < 0.9:
			kept.append(d)
	particles = kept
	# pin fall animation timers
	for i in range(pins.size()):
		var d: Dictionary = pins[i]
		if not bool(d["standing"]):
			if float(d["knock_at"]) > 0.0:
				d["knock_at"] = float(d["knock_at"]) - delta
			else:
				d["fall_t"] = minf(1.0, float(d["fall_t"]) + delta * 3.2)
			pins[i] = d
	if phase == "settle":
		settle_t -= delta
		if settle_t <= 0.0:
			_advance_after_settle()
		return
	_step_ball(delta)

func handle_input(event: InputEvent) -> void:
	if phase == "rolling" or phase == "settle":
		return
	if phase == "position":
		if is_press(event):
			var p: Vector2 = press_pos(event)
			if ROLL_BTN.has_point(p):
				phase = "swipe"
				ctx.sfx("ui")
				msg = "Flick UP the lane! Curve it for spin."
				msg_t = 2.0
			elif p.distance_to(ball) < 110.0 or p.y > 880.0:
				dragging = true
				drag_start = p
				drag_now = p
		elif event is InputEventScreenDrag and dragging:
			drag_now = press_pos(event)
			ball.x = clampf(drag_now.x, LANE.position.x + 30.0,
				LANE.position.x + LANE.size.x - 30.0)
		elif is_release(event):
			dragging = false
			ctx.sfx("tap", 0.9)
	elif phase == "swipe":
		if is_press(event):
			var p: Vector2 = press_pos(event)
			if p.distance_to(ball) < 80.0:
				phase = "position"
				msg = "Re-line it up, then tap ROLL."
				msg_t = 1.6
				ctx.sfx("ui")
				return
			dragging = true
			drag_start = p
			drag_now = p
		elif event is InputEventScreenDrag and dragging:
			drag_now = press_pos(event)
		elif is_release(event) and dragging:
			dragging = false
			var flick: Vector2 = press_pos(event) - drag_start
			if flick.y < -110.0:
				# flick length = power, sideways drift = spin + launch angle
				var v := Vector2(flick.x * 1.15, flick.y * 2.6)
				launch(v, clampf(flick.x / 260.0, -1.0, 1.0))
			else:
				msg = "Flick UP, further and faster!"
				msg_t = 1.4
				ctx.sfx("bad", 0.9)

func smoke_exercise() -> Dictionary:
	# line up dead centre and roll a real ball through the rack
	_reset_ball()
	_rack_pins()
	roll_in_frame = 1
	frame_first = -1
	ball = Vector2(360, 1060)
	var before_score: int = ctx.score
	var thrown: bool = launch(Vector2(0, -980), 0.0)
	var guard: int = 0
	while phase == "rolling" and guard < 400:
		_step_ball(1.0 / 60.0)
		guard += 1
	var down: int = 10 - _standing()
	var ok: bool = thrown and down > 0 and ctx.score > before_score
	return {"ok": ok, "pins_down": down, "phase": phase, "frame": frame,
		"score": ctx.score}

# --- drawing ---
func _draw_pin(p: Vector2, fall_t: float, fall_dir: Vector2) -> void:
	var slide: Vector2 = fall_dir * fall_t * 46.0
	var c: Vector2 = p + slide
	var squish: float = 1.0 - fall_t * 0.55
	var alpha: float = 1.0 - fall_t * 0.35
	circ(c + Vector2(3, 5), PIN_R * squish, Color(0, 0, 0, 0.22 * alpha))
	# body: stacked circles make the classic pin silhouette
	circ(c + Vector2(0, 12 * squish), 19.0 * squish, Color(0.98, 0.98, 1.0, alpha))
	circ(c + Vector2(0, -4 * squish), 14.5 * squish, Color(0.98, 0.98, 1.0, alpha))
	circ(c + Vector2(0, -18 * squish), 10.5 * squish, Color(0.98, 0.98, 1.0, alpha))
	# red neck stripes
	rr(Rect2(c + Vector2(-13, -12 * squish), Vector2(26, 6)),
		Color(0.92, 0.28, 0.28, alpha), 3)
	rr(Rect2(c + Vector2(-14, -3 * squish), Vector2(28, 6)),
		Color(0.92, 0.28, 0.28, alpha), 3)
	circ(c + Vector2(-5, -20 * squish), 4.0 * squish, Color(1, 1, 1, 0.9 * alpha))

func _draw() -> void:
	grad_bg(Color(0.18, 0.14, 0.42), Color(0.09, 0.07, 0.24))
	# neon wall signs
	for i in range(6):
		var nx: float = 60.0 + float(i) * 122.0
		star(Vector2(nx, top_pad + 34), 13, Color(0.98, 0.60, 0.30, 0.75),
			sin(time * 2.0 + float(i)) * 0.3)
	# approach + gutters + lane boards
	rr(Rect2(LANE.position - Vector2(58, 6), LANE.size + Vector2(116, 60)),
		Color(0.16, 0.15, 0.22), 24)
	rr(Rect2(LANE.position - Vector2(46, 0), Vector2(40, LANE.size.y)),
		Color(0.30, 0.32, 0.40), 16)
	rr(Rect2(LANE.position + Vector2(LANE.size.x + 6, 0), Vector2(40, LANE.size.y)),
		Color(0.30, 0.32, 0.40), 16)
	rr(LANE, Color(0.93, 0.78, 0.52), 10)
	for i in range(10):
		var bx: float = LANE.position.x + float(i) * LANE.size.x / 10.0
		draw_rect(Rect2(bx, LANE.position.y, LANE.size.x / 10.0, LANE.size.y),
			Color(0.85, 0.68, 0.42, 0.35) if i % 2 == 0 else Color(1, 1, 1, 0.06))
	# lane arrows + dots
	for i in range(5):
		var ax: float = 216.0 + float(i) * 72.0
		var ay: float = 700.0 - absf(float(i) - 2.0) * 46.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(ax, ay - 34), Vector2(ax - 13, ay + 22), Vector2(ax + 13, ay + 22)]),
			Color(0.55, 0.38, 0.22, 0.75))
	for i in range(5):
		circ(Vector2(216 + i * 72, 880), 7, Color(0.55, 0.38, 0.22, 0.7))
	# pin deck + back cushion
	rr(Rect2(LANE.position + Vector2(0, 0), Vector2(LANE.size.x, 128)),
		Color(0.88, 0.72, 0.46), 10)
	rr(Rect2(LANE.position - Vector2(10, 14), Vector2(LANE.size.x + 20, 34)),
		Color(0.16, 0.16, 0.26), 12)
	txt("STARS", 360, LANE.position.y + 10, 26, Color(0.98, 0.80, 0.35), 240)
	for i in range(10):
		var d: Dictionary = pins[i]
		var pos: Vector2 = d["pos"]
		circ(pos + Vector2(0, 16), 12, Color(0.60, 0.44, 0.26, 0.55))
	# aim guide while positioning / swiping
	if phase == "position" or phase == "swipe":
		for i in range(1, 9):
			var gy: float = ball.y - float(i) * 86.0
			if gy < LANE.position.y + 60.0:
				break
			circ(Vector2(ball.x, gy), 6, Color(1, 1, 1, 0.42 - float(i) * 0.035))
		if phase == "swipe" and dragging:
			draw_line(drag_start, drag_now, Color(0.45, 0.95, 1.0, 0.8), 7.0, true)
			circ(drag_now, 14, Color(0.45, 0.95, 1.0, 0.8))
	# pins back-to-front
	var order: Array = [9, 8, 7, 6, 5, 4, 3, 2, 1, 0]
	for oi in order:
		var i: int = oi
		var d: Dictionary = pins[i]
		var pos: Vector2 = d["pos"]
		var fall_dir: Vector2 = d["fall_dir"]
		var ft: float = 0.0
		if not bool(d["standing"]) and float(d["knock_at"]) <= 0.0:
			ft = float(d["fall_t"])
		_draw_pin(pos, ft, fall_dir)
	# ball with finger holes + spin swirl
	circ(ball + Vector2(4, 7), BALL_R, Color(0, 0, 0, 0.28))
	circ(ball, BALL_R, Color(0.42, 0.24, 0.85))
	circ(ball + Vector2(-9, -11), 15, Color(0.58, 0.40, 0.98))
	var rot: float = time * (2.0 + absf(spin) * 9.0) if phase == "rolling" else 0.6
	for i in range(3):
		var ang: float = rot + float(i) * TAU / 3.0
		circ(ball + Vector2(cos(ang), sin(ang)) * 13.0, 5.5, Color(0.20, 0.12, 0.42))
	star(ball + Vector2(10, 12), 9, Color(1.0, 0.86, 0.35), rot * 0.5)
	if phase == "position":
		ring(ball, BALL_R + 12.0 + sin(time * 4.0) * 4.0, Color(1, 1, 1, 0.8), 4.5)
		txt("< drag >", ball.x, ball.y + 66, 26, Color.WHITE, 180)
	elif phase == "swipe":
		ring(ball, BALL_R + 12.0 + sin(time * 6.0) * 4.0, Color(0.45, 0.95, 1.0, 0.9), 4.5)
		txt("FLICK UP!", ball.x, ball.y + 66, 30, Color(0.65, 0.97, 1.0), 220)
	# frame score strip
	for i in range(10):
		var cx: float = 66.0 + float(i) * 65.0
		var bg: Color = Color(0.98, 0.55, 0.30) if i + 1 == frame else Color(0, 0, 0, 0.40)
		if i + 1 < frame:
			bg = Color(0.35, 0.85, 0.55, 0.75)
		rr(Rect2(cx - 28, top_pad + 52, 56, 38), bg, 10)
		txt("%d" % (i + 1), cx, top_pad + 79, 26, Color.WHITE, 56)
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.9
		star(pos, 11.0 * a + 3.0, Color(col.r, col.g, col.b, a))
	# ROLL button / status pill
	if phase == "position":
		var pulse: float = sin(time * 4.0) * 3.0
		rr(ROLL_BTN.grow(4 + pulse * 0.4), Color(0, 0, 0, 0.35), 26)
		rr(ROLL_BTN, Color(0.98, 0.55, 0.30), 24)
		txt("ROLL!", ROLL_BTN.get_center().x, ROLL_BTN.get_center().y + 16, 44,
			Color(0.22, 0.10, 0.03), 280)
	else:
		var pill := Rect2(70, 1158, 580, 64)
		if msg_t > 0.0 and msg != "":
			rr(pill, Color(0.14, 0.10, 0.34, 0.94), 20)
			txt(msg, 360, 1199, 27, Color.WHITE, 560)
		else:
			rr(pill, Color(0, 0, 0, 0.38), 20)
			var hint: String = "Flick up the lane - curve for spin!" if phase == "swipe" \
				else "Rolling..."
			txt(hint, 360, 1199, 27, Color(1, 1, 1, 0.95), 560)
	if phase == "position" and msg_t > 0.0 and msg != "":
		var pill2 := Rect2(70, 1086, 580, 52)
		rr(pill2, Color(0.14, 0.10, 0.34, 0.88), 18)
		txt(msg, 360, 1120, 25, Color.WHITE, 560)

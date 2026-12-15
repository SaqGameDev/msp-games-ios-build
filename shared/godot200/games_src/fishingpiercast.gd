extends "res://scripts/game_base.gd"
## Fishing Pier Cast — portrait 720x1280. Drag to aim your cast at a fish
## shadow, release to cast, tap the instant it bites to hook, then hold and
## release to reel while watching the tension: reel through a surge and the
## line snaps. Fill each day's catch quota across 5 days; rarer fish lurk
## farther from the pier.

var level: int = 1  # day
var state: String = "aim"  # aim | cast | wait | bite | reel | banner | caught
var state_t: float = 0.0
var quota: int = 3
var caught_today: int = 0
var bait: int = 7
var total_caught: int = 0
var fishes: Array = []  # {pos, vx, kind, value, strength, wob}
var aim_pos: Vector2 = Vector2(360, 560)
var aiming: bool = false
var bobber: Vector2 = Vector2(360, 1010)
var cast_from: Vector2 = Vector2.ZERO
var cast_to: Vector2 = Vector2.ZERO
var cast_t: float = 0.0
var target_fish: int = -1  # index into fishes, -1 none
var bite_t: float = 0.0  # countdown to the bite while waiting
var wait_t: float = 0.0  # total waiting before giving up / reeling in
var reel_dist: float = 100.0  # 100 far .. 0 landed
var tension: float = 0.0
var holding: bool = false
var surge: bool = false
var surge_t: float = 0.0
var hooked_kind: int = 0
var hooked_value: int = 0
var hooked_strength: float = 1.0
var last_catch_name: String = ""
var ripples: Array = []  # {pos, t}
var particles: Array = []  # {pos, vel, t, col}
var msg: String = ""
var msg_t: float = 0.0

const WATER_TOP: float = 190.0
const WATER_BOT: float = 1005.0
const PIER_Y: float = 1005.0
const ROD_TIP: Vector2 = Vector2(430, 905)
const FISH_NAMES: Array = ["Minnow", "Perch", "Trout", "Bass", "Golden Koi"]
const FISH_VALUES: Array = [40, 80, 140, 230, 450]

func meta() -> Dictionary:
	return {"title": "Fishing Pier Cast", "tagline": "Aim, hook, and mind the tension.",
		"howto": ["Drag to aim at a fish shadow, release to cast.",
			"Tap the instant the bobber dips to hook it.",
			"Hold to reel, release when it surges or line snaps!",
			"Fill the catch quota each day. 5 days to win."],
		"bg": Color(0.05, 0.30, 0.45), "accent": Color(1.0, 0.70, 0.25),
		"accent2": Color(0.40, 0.90, 0.95)}

func start_game() -> void:
	level = 1
	total_caught = 0
	_load_day()

func _load_day() -> void:
	quota = 2 + level
	caught_today = 0
	bait = quota + 4
	state = "aim"
	aiming = false
	holding = false
	target_fish = -1
	aim_pos = Vector2(W * 0.5, 560.0)
	bobber = ROD_TIP
	_spawn_fish()
	msg = "Day %d: catch %d fish. Drag to aim, release to cast!" % [level, quota]
	if level == 3:
		msg = "Day 3: stronger fish, watch the surges!"
	elif level == 5:
		msg = "Final day: the Golden Koi are out deep!"
	msg_t = 3.2
	_update_hud()

func _update_hud() -> void:
	if ctx == null:
		return
	ctx.set_hud("DAY %d/5   FISH %d/%d   BAIT %d" % [level, caught_today,
		quota, bait])

func _kind_for_y(y: float) -> int:
	# Farther from the pier (higher on screen) = rarer, stronger fish.
	var depth: float = clampf((WATER_BOT - y) / (WATER_BOT - WATER_TOP), 0.0, 1.0)
	var roll: float = rng.randf()
	if depth > 0.78 and roll < 0.30 + float(level) * 0.05:
		return 4
	if depth > 0.60 and roll < 0.55:
		return 3
	if depth > 0.42 and roll < 0.60:
		return 2
	if depth > 0.22 and roll < 0.65:
		return 1
	return 0

func _spawn_fish() -> void:
	fishes = []
	var n: int = 7 + level
	for i in range(n):
		var y: float = rng.randf_range(WATER_TOP + 60.0, WATER_BOT - 70.0)
		var kind: int = _kind_for_y(y)
		var dir: float = 1.0 if rng.randf() < 0.5 else -1.0
		fishes.append({"pos": Vector2(rng.randf_range(70.0, W - 70.0), y),
			"vx": dir * rng.randf_range(22.0, 48.0 + float(kind) * 9.0),
			"kind": kind, "wob": rng.randf_range(0.0, TAU)})

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170, 170),
			rng.randf_range(-300, -60)), "t": 0.0, "col": col})

func _cast() -> void:
	if bait <= 0:
		return
	bait -= 1
	cast_from = ROD_TIP
	cast_to = aim_pos
	cast_t = 0.0
	state = "cast"
	ctx.sfx("jump", 1.2)
	_update_hud()

func _land_bobber() -> void:
	bobber = cast_to
	ripples.append({"pos": bobber, "t": 0.0})
	_burst(bobber, Color(0.85, 0.97, 1.0), 10)
	ctx.sfx("pop", 0.8)
	# nearest fish within smelling range takes an interest
	target_fish = -1
	var best_d: float = 150.0
	for i in range(fishes.size()):
		var d: Dictionary = fishes[i]
		var fp: Vector2 = d["pos"]
		var dist: float = fp.distance_to(bobber)
		if dist < best_d:
			best_d = dist
			target_fish = i
	state = "wait"
	wait_t = 4.2
	bite_t = rng.randf_range(0.9, 2.2) if target_fish >= 0 else 999.0
	msg = "Waiting... watch the bobber." if target_fish >= 0 \
		else "No fish near there. Tap to reel in."
	msg_t = 1.8

func _start_bite() -> void:
	state = "bite"
	state_t = 0.75
	ctx.sfx("pop", 1.5)
	msg = "IT BITES - TAP NOW!"
	msg_t = 0.8

func _hook() -> void:
	if target_fish < 0 or target_fish >= fishes.size():
		_reel_in_empty("Nothing there!")
		return
	var d: Dictionary = fishes[target_fish]
	hooked_kind = int(d["kind"])
	hooked_value = int(FISH_VALUES[hooked_kind])
	hooked_strength = 0.75 + float(hooked_kind) * 0.38 + float(level) * 0.07
	var fp: Vector2 = d["pos"]
	reel_dist = clampf(fp.distance_to(ROD_TIP) / 8.5, 45.0, 100.0)
	fishes.remove_at(target_fish)
	target_fish = -1
	tension = 18.0
	holding = false
	surge = false
	surge_t = rng.randf_range(1.4, 2.4)
	state = "reel"
	ctx.sfx("hit", 1.1)
	_burst(bobber, Color(1, 1, 1), 14)
	msg = "Hooked a %s! Hold to reel, ease off on surges!" \
		% str(FISH_NAMES[hooked_kind])
	msg_t = 2.2

func _reel_in_empty(reason: String) -> void:
	state = "aim"
	target_fish = -1
	holding = false
	bobber = ROD_TIP
	ctx.sfx("bad", 0.9)
	msg = reason
	msg_t = 1.8
	_after_cast()

func _line_snap() -> void:
	ctx.sfx("hurt")
	_burst(bobber, Color(1.0, 0.55, 0.40), 16)
	_reel_in_empty("LINE SNAPPED! The %s got away." % str(FISH_NAMES[hooked_kind]))

func _land_fish() -> void:
	caught_today += 1
	total_caught += 1
	last_catch_name = str(FISH_NAMES[hooked_kind])
	var pts: int = hooked_value + level * 20
	ctx.add_score(pts)
	ctx.sfx("coin", 1.1)
	ctx.sfx("good")
	_burst(Vector2(300, 1010), Color(1.0, 0.85, 0.40), 18)
	msg = "Caught a %s! +%d" % [last_catch_name, pts]
	msg_t = 2.0
	state = "caught"
	state_t = 1.5
	holding = false
	_update_hud()

func _after_cast() -> void:
	# Called whenever a cast resolves without ending the day outright.
	if caught_today >= quota:
		return  # handled by the caught banner
	if bait <= 0:
		ctx.end_game(false, "OUT OF BAIT ON DAY %d" % level)

func _day_done() -> void:
	var bonus: int = 250 + level * 150
	ctx.add_score(bonus)
	ctx.sfx("win")
	state = "banner"
	state_t = 2.0
	msg = "Day %d quota filled! Bonus +%d" % [level, bonus]
	msg_t = 2.0

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 760.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.8:
			kept.append(d)
	particles = kept
	var kept_r: Array = []
	for r in ripples:
		var rd: Dictionary = r
		rd["t"] = float(rd["t"]) + delta
		if float(rd["t"]) < 1.4:
			kept_r.append(rd)
	ripples = kept_r
	# fish always swim
	for i in range(fishes.size()):
		var fd: Dictionary = fishes[i]
		var fp: Vector2 = fd["pos"]
		var vx: float = float(fd["vx"])
		fp.x += vx * delta
		fp.y += sin(time * 1.6 + float(fd["wob"])) * 9.0 * delta
		if fp.x < 55.0:
			fp.x = 55.0
			fd["vx"] = absf(vx)
		if fp.x > W - 55.0:
			fp.x = W - 55.0
			fd["vx"] = -absf(vx)
		fp.y = clampf(fp.y, WATER_TOP + 40.0, WATER_BOT - 45.0)
		fd["pos"] = fp
		fishes[i] = fd
	if state == "banner":
		state_t -= delta
		if state_t <= 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "PIER FISHING LEGEND!")
			else:
				_load_day()
		return
	if state == "caught":
		state_t -= delta
		if state_t <= 0.0:
			if caught_today >= quota:
				_day_done()
			elif bait <= 0:
				ctx.end_game(false, "OUT OF BAIT ON DAY %d" % level)
			else:
				state = "aim"
				bobber = ROD_TIP
				# a fresh fish wanders in to replace the caught one
				var y: float = rng.randf_range(WATER_TOP + 60.0, WATER_BOT - 90.0)
				fishes.append({"pos": Vector2(rng.randf_range(80.0, W - 80.0), y),
					"vx": rng.randf_range(24.0, 55.0), "kind": _kind_for_y(y),
					"wob": rng.randf_range(0.0, TAU)})
		return
	if state == "cast":
		cast_t += delta / 0.72
		var t: float = clampf(cast_t, 0.0, 1.0)
		bobber = cast_from.lerp(cast_to, t)
		bobber.y -= sin(t * PI) * 190.0
		if cast_t >= 1.0:
			_land_bobber()
		return
	if state == "wait":
		wait_t -= delta
		if rng.randf() < delta * 1.6:
			ripples.append({"pos": bobber, "t": 0.0})
		# an interested fish drifts toward the bobber
		if target_fish >= 0 and target_fish < fishes.size():
			var td: Dictionary = fishes[target_fish]
			var tp: Vector2 = td["pos"]
			tp = tp.move_toward(bobber, 46.0 * delta)
			td["pos"] = tp
			fishes[target_fish] = td
			bite_t -= delta
			if bite_t <= 0.0:
				_start_bite()
				return
		else:
			# maybe a passer-by notices the bait
			for i in range(fishes.size()):
				var fd2: Dictionary = fishes[i]
				var fp2: Vector2 = fd2["pos"]
				if fp2.distance_to(bobber) < 85.0:
					target_fish = i
					bite_t = rng.randf_range(0.7, 1.4)
					msg = "Something is circling..."
					msg_t = 1.2
					break
		if wait_t <= 0.0:
			_reel_in_empty("No bite. Cast closer to a shadow!")
		return
	if state == "bite":
		state_t -= delta
		bobber.y += sin(time * 40.0) * 1.6
		if state_t <= 0.0:
			if target_fish >= 0 and target_fish < fishes.size():
				var fd3: Dictionary = fishes[target_fish]
				fd3["vx"] = -float(fd3["vx"]) * 2.2
				fishes[target_fish] = fd3
			_reel_in_empty("Too slow - it stole the bait!")
		return
	if state == "reel":
		surge_t -= delta
		if surge_t <= 0.0:
			surge = not surge
			surge_t = rng.randf_range(0.8, 1.3) if surge \
				else rng.randf_range(1.3, 2.2) / hooked_strength
			if surge:
				msg = "SURGE! Ease off!"
				msg_t = 0.9
				ctx.sfx("bad", 1.25)
				_burst(bobber, Color(1, 1, 1), 8)
		var pull: float = hooked_strength * (2.1 if surge else 1.0)
		if holding:
			reel_dist -= 17.0 * delta
			tension += (13.0 + pull * 17.0) * delta
			if rng.randf() < delta * 8.0:
				ripples.append({"pos": bobber, "t": 0.0})
		else:
			reel_dist += pull * 5.5 * delta
			tension -= 34.0 * delta
		reel_dist = clampf(reel_dist, 0.0, 112.0)
		tension = clampf(tension, 0.0, 112.0)
		# bobber/fish position follows reel distance toward the pier
		var frac: float = clampf(reel_dist / 100.0, 0.0, 1.0)
		bobber = Vector2(lerpf(ROD_TIP.x, cast_to.x, frac),
			lerpf(WATER_BOT - 26.0, cast_to.y, frac))
		bobber.x += sin(time * (7.0 if surge else 3.0)) * (16.0 if surge else 7.0)
		if tension >= 100.0:
			_line_snap()
			return
		if reel_dist >= 110.0:
			_reel_in_empty("It ran too far and shook the hook!")
			return
		if reel_dist <= 0.0:
			_land_fish()
		return

func handle_input(event: InputEvent) -> void:
	if is_press(event):
		var p: Vector2 = press_pos(event)
		if state == "aim":
			aiming = true
			aim_pos = Vector2(clampf(p.x, 46.0, W - 46.0),
				clampf(p.y, WATER_TOP + 34.0, WATER_BOT - 40.0))
		elif state == "bite":
			_hook()
		elif state == "wait":
			if target_fish >= 0:
				_reel_in_empty("Too early - you scared it off!")
			else:
				_reel_in_empty("Reeled in. Aim at a shadow!")
		elif state == "reel":
			holding = true
	elif event is InputEventScreenDrag and aiming and state == "aim":
		var p2: Vector2 = press_pos(event)
		aim_pos = Vector2(clampf(p2.x, 46.0, W - 46.0),
			clampf(p2.y, WATER_TOP + 34.0, WATER_BOT - 40.0))
	elif is_release(event):
		if state == "aim" and aiming:
			aiming = false
			_cast()
		elif state == "reel":
			holding = false

func smoke_exercise() -> Dictionary:
	# Place a fish on the aim point, cast, force the bite, hook it, then reel
	# with tension-aware hold/release until it is landed.
	quota = 99
	bait = 9
	caught_today = 0
	fishes = [{"pos": Vector2(360, 520), "vx": 0.0, "kind": 1, "wob": 0.0}]
	aim_pos = Vector2(360, 520)
	state = "aim"
	_cast()
	for i in range(90):
		process_game(1.0 / 60.0)
		if state == "wait":
			break
	bite_t = 0.01
	for i in range(30):
		process_game(1.0 / 60.0)
		if state == "bite":
			break
	var press: InputEventScreenTouch = InputEventScreenTouch.new()
	press.pressed = true
	press.position = Vector2(360, 700)
	handle_input(press)
	var hooked: bool = state == "reel"
	for i in range(3600):
		holding = tension < 62.0
		process_game(1.0 / 60.0)
		if state == "caught":
			break
	var ok: bool = hooked and caught_today >= 1
	var got: int = caught_today
	start_game()
	return {"ok": ok, "caught": got, "level": level, "score": ctx.score}

# --- drawing ---
func _draw_fish_shadow(p: Vector2, kind: int, vx: float) -> void:
	var dir: float = 1.0 if vx >= 0.0 else -1.0
	var size: float = 30.0 + float(kind) * 9.0
	var col: Color = Color(0.03, 0.16, 0.28, 0.62)
	if kind == 4:
		col = Color(0.85, 0.62, 0.12, 0.80)
	elif kind == 3:
		col = Color(0.05, 0.22, 0.30, 0.78)
	var body: PackedVector2Array = PackedVector2Array()
	for i in range(13):
		var ang: float = float(i) / 12.0 * TAU
		body.append(p + Vector2(cos(ang) * size, sin(ang) * size * 0.36))
	draw_colored_polygon(body, col)
	var tail: PackedVector2Array = PackedVector2Array([
		p + Vector2(-dir * size * 0.9, 0),
		p + Vector2(-dir * size * 1.45, -size * 0.42),
		p + Vector2(-dir * size * 1.45, size * 0.42)])
	draw_colored_polygon(tail, col)
	circ(p + Vector2(dir * size * 0.62, -size * 0.10), 3.5,
		Color(1, 1, 1, 0.75))

func _draw() -> void:
	if ctx == null:
		return
	# sky strip above the water
	grad_bg(Color(0.98, 0.72, 0.42), Color(0.55, 0.80, 0.92))
	circ(Vector2(110, top_pad + 44), 36, Color(1.0, 0.88, 0.45))
	for i in range(4):
		var cx: float = 130.0 + float(i) * 180.0 + sin(time * 0.3 + float(i)) * 8.0
		circ(Vector2(cx, top_pad + 38.0 + float(i % 2) * 22.0), 24,
			Color(1, 1, 1, 0.85))
		circ(Vector2(cx + 30, top_pad + 46.0 + float(i % 2) * 22.0), 18,
			Color(1, 1, 1, 0.85))
	# water
	var water: Rect2 = Rect2(0, WATER_TOP, W, WATER_BOT - WATER_TOP)
	draw_rect(water, Color(0.07, 0.42, 0.62))
	for band in range(6):
		var by: float = WATER_TOP + float(band) * 138.0
		draw_rect(Rect2(0, by, W, 66), Color(0.10, 0.50, 0.70, 0.55))
	for i in range(26):
		var wx: float = fmod(float(i) * 97.0 + time * 26.0, W + 80.0) - 40.0
		var wy: float = WATER_TOP + 36.0 + float(i % 9) * 92.0
		draw_arc(Vector2(wx, wy), 22.0, PI * 1.08, PI * 1.92, 14,
			Color(0.65, 0.90, 0.98, 0.55), 4.0, true)
	txt("farther = rarer fish", W * 0.5, WATER_TOP + 34, 25,
		Color(1, 1, 1, 0.75), 420)
	# ripples
	for r in ripples:
		var rd: Dictionary = r
		var rp: Vector2 = rd["pos"]
		var rt: float = float(rd["t"])
		ring(rp, 14.0 + rt * 52.0, Color(1, 1, 1, 0.55 * (1.0 - rt / 1.4)), 3.5)
	# fish shadows
	for i in range(fishes.size()):
		var fd: Dictionary = fishes[i]
		var fp: Vector2 = fd["pos"]
		_draw_fish_shadow(fp, int(fd["kind"]), float(fd["vx"]))
		if i == target_fish and (state == "wait" or state == "bite"):
			ring(fp, 52.0 + sin(time * 6.0) * 5.0, Color(1.0, 0.85, 0.35, 0.8), 4.0)
	# aim reticle + cast guide
	if state == "aim":
		var pulse: float = 30.0 + sin(time * 5.0) * 4.0
		ring(aim_pos, pulse, Color(1.0, 0.80, 0.30), 5.0)
		ring(aim_pos, 9.0, Color(1.0, 0.80, 0.30), 4.0)
		draw_line(aim_pos + Vector2(-pulse - 14, 0), aim_pos + Vector2(-14, 0),
			Color(1.0, 0.80, 0.30), 4.0, true)
		draw_line(aim_pos + Vector2(14, 0), aim_pos + Vector2(pulse + 14, 0),
			Color(1.0, 0.80, 0.30), 4.0, true)
		for i in range(9):
			var t: float = float(i) / 8.0
			var gp: Vector2 = ROD_TIP.lerp(aim_pos, t)
			gp.y -= sin(t * PI) * 190.0
			circ(gp, 4.5, Color(1, 1, 1, 0.65))
	# line + bobber / hooked fish
	if state == "cast" or state == "wait" or state == "bite" or state == "reel":
		var sag: float = 26.0 if state != "reel" else 4.0
		var mid: Vector2 = ROD_TIP.lerp(bobber, 0.5) + Vector2(0, sag)
		draw_line(ROD_TIP, mid, Color(1, 1, 1, 0.85), 3.0, true)
		draw_line(mid, bobber, Color(1, 1, 1, 0.85), 3.0, true)
		if state == "reel":
			_draw_fish_shadow(bobber, hooked_kind, 1.0 if surge else -1.0)
		circ(bobber, 13.0, Color(0.92, 0.28, 0.24))
		draw_arc(bobber, 13.0, 0.0, PI, 16, Color.WHITE, 9.0, true)
		if state == "bite":
			txt("!", bobber.x, bobber.y - 42, 64, Color(1.0, 0.85, 0.25), 80)
	# pier deck + posts
	draw_rect(Rect2(0, PIER_Y, W, H - PIER_Y), Color(0.48, 0.34, 0.20))
	for i in range(9):
		var px: float = float(i) * 84.0
		draw_line(Vector2(px, PIER_Y), Vector2(px, H), Color(0.36, 0.24, 0.14), 5.0)
	draw_rect(Rect2(0, PIER_Y, W, 16), Color(0.62, 0.45, 0.28))
	for i in range(4):
		var post_x: float = 60.0 + float(i) * 200.0
		draw_rect(Rect2(post_x, PIER_Y - 66, 22, 82), Color(0.40, 0.28, 0.17))
		circ(Vector2(post_x + 11, PIER_Y - 70), 13, Color(0.52, 0.38, 0.24))
	# bucket with today's catch
	rr(Rect2(96, 1078, 104, 92), Color(0.25, 0.55, 0.85), 12)
	rr(Rect2(88, 1064, 120, 26), Color(0.35, 0.68, 0.95), 10)
	txt("%d/%d" % [caught_today, quota], 148, 1138, 40, Color.WHITE, 110)
	txt("CATCH", 148, 1196, 23, Color(1, 1, 1, 0.9), 110)
	for i in range(mini(caught_today, 6)):
		_draw_fish_shadow(Vector2(118.0 + float(i % 3) * 32.0,
			1052.0 - float(i / 3) * 16.0), 1, 1.0)
	# angler + rod
	var base: Vector2 = Vector2(330, 1150)
	draw_line(base + Vector2(0, -70), base + Vector2(-34, 34),
		Color(0.20, 0.26, 0.42), 17.0, true)
	draw_line(base + Vector2(0, -70), base + Vector2(38, 34),
		Color(0.20, 0.26, 0.42), 17.0, true)
	draw_line(base + Vector2(0, -66), base + Vector2(8, -152),
		Color(0.95, 0.62, 0.20), 34.0, true)
	circ(base + Vector2(12, -182), 25, Color(0.96, 0.76, 0.58))
	rr(Rect2(base + Vector2(-18, -212), Vector2(62, 18)), Color(0.85, 0.30, 0.25), 8)
	draw_line(base + Vector2(6, -140), Vector2(392, 1006),
		Color(0.96, 0.76, 0.58), 13.0, true)
	var rod_bend: float = tension * 0.35 if state == "reel" else 0.0
	draw_line(Vector2(392, 1006), ROD_TIP + Vector2(rod_bend, rod_bend * 0.4),
		Color(0.30, 0.20, 0.12), 7.0, true)
	circ(Vector2(392, 1006), 13, Color(0.75, 0.78, 0.82))
	# bait worms
	txt("BAIT", 600, 1106, 24, Color(1, 1, 1, 0.9), 140)
	for i in range(bait):
		var bx: float = 548.0 + float(i % 6) * 24.0
		var by2: float = 1128.0 + float(i / 6) * 26.0
		draw_arc(Vector2(bx, by2), 9.0, PI * 0.1, PI * 1.15, 10,
			Color(0.98, 0.62, 0.55), 6.0, true)
	# tension + distance bars while reeling
	if state == "reel":
		var panel: Rect2 = Rect2(60, WATER_BOT - 132, W - 120, 112)
		rr(panel, Color(0.04, 0.16, 0.28, 0.92), 18)
		txt("TENSION", 150, panel.position.y + 38, 25, Color.WHITE, 170)
		var tbar: Rect2 = Rect2(238, panel.position.y + 16, 380, 26)
		rr(tbar, Color(0, 0, 0, 0.55), 12)
		var tcol: Color = Color(0.40, 0.95, 0.55) if tension < 55.0 \
			else (Color(1.0, 0.80, 0.25) if tension < 80.0 else Color(1.0, 0.35, 0.28))
		rr(Rect2(tbar.position, Vector2(tbar.size.x
			* clampf(tension / 100.0, 0.0, 1.0), tbar.size.y)), tcol, 12)
		txt("REEL IN", 150, panel.position.y + 86, 25, Color.WHITE, 170)
		var dbar: Rect2 = Rect2(238, panel.position.y + 64, 380, 26)
		rr(dbar, Color(0, 0, 0, 0.55), 12)
		rr(Rect2(dbar.position, Vector2(dbar.size.x
			* clampf(1.0 - reel_dist / 100.0, 0.0, 1.0), dbar.size.y)),
			Color(0.40, 0.85, 0.98), 12)
		if surge:
			txt("SURGE!", W * 0.5, panel.position.y - 18, 38,
				Color(1.0, 0.45, 0.35), 300)
		elif holding:
			txt("REELING...", W * 0.5, panel.position.y - 18, 32,
				Color(0.55, 1.0, 0.65), 300)
	# particles
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.8
		circ(pos, 6.0 * a + 2.0, Color(col.r, col.g, col.b, a))
	# message / hint pill
	var pill: Rect2 = Rect2(30, H - 62, W - 60, 50)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.04, 0.24, 0.40, 0.96), 17)
		txt(msg, W * 0.5, H - 29, 26, Color.WHITE, W - 84)
	else:
		rr(pill, Color(0, 0, 0, 0.42), 17)
		var hint: String = "Drag to aim at a shadow, release to cast!"
		if state == "reel":
			hint = "Hold to reel - release on a surge!"
		elif state == "wait":
			hint = "Wait for the dip... then tap fast!"
		txt(hint, W * 0.5, H - 29, 26, Color(1, 1, 1, 0.95), W - 84)
	if state == "banner":
		txt("DAY DONE!", W * 0.5, H * 0.42, 62, Color(0.50, 1.0, 0.60), 560)
	if state == "caught":
		txt(last_catch_name.to_upper() + "!", W * 0.5, H * 0.40, 54,
			Color(1.0, 0.88, 0.40), 600)

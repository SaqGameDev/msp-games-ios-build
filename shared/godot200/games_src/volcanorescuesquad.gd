extends "res://scripts/game_base.gd"
## Volcano Rescue Squad — landscape 1280x720. Drag the helicopter, drop the
## rope hook to grab survivors off rock ledges, swing them to the pad while
## the lava rises. Rescue the quota on 5 levels.

var level: int = 1
var quota: int = 4
var rescued: int = 0
var lost: int = 0
var survivors: Array = []      # {pos, state 0 wait/1 carried/2 saved/3 lost, col, phase}
var heli_x: float = 300.0
var heli_target_x: float = 300.0
var heli_vx: float = 0.0
var rope_len: float = 80.0
var rope_target: float = 80.0
var swing: float = 0.0         # pendulum angle of the rope
var swing_vel: float = 0.0
var carrying: int = -1
var lava_y: float = 695.0
var dragging: bool = false
var banner_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []      # {pos, vel, t, col}
var smoke_puffs: Array = []    # {pos, t}
var puff_t: float = 0.0
var lrng := RandomNumberGenerator.new()

const HELI_Y := 185.0
const ROPE_SHORT := 80.0
const ROPE_LONG := 400.0
const PAD := Rect2(1064, 452, 196, 26)
const LEDGES: Array = [Vector2(150, 560), Vector2(330, 612), Vector2(510, 545), Vector2(680, 620),
	Vector2(845, 560), Vector2(985, 622), Vector2(420, 470), Vector2(760, 465)]
const SKIN: Array = [Color(0.98, 0.80, 0.62), Color(0.85, 0.62, 0.42), Color(0.62, 0.42, 0.28), Color(0.45, 0.30, 0.20)]
const SHIRTS: Array = [Color(0.95, 0.35, 0.35), Color(0.30, 0.65, 0.95),
	Color(0.40, 0.85, 0.45), Color(0.98, 0.80, 0.25), Color(0.85, 0.45, 0.90),
	Color(0.25, 0.85, 0.85)]

func meta() -> Dictionary:
	return {"title": "Volcano Rescue Squad", "tagline": "Beat the lava. Save them all.",
		"howto": ["Drag to fly the helicopter left and right.", "Tap DROP HOOK over a survivor to grab them.",
			"Carry them swinging to the green pad, tap RELEASE.", "Rescue the quota on 5 levels before the lava rises!"],
		"bg": Color(0.30, 0.12, 0.14), "accent": Color(1.0, 0.55, 0.20),
		"accent2": Color(0.40, 0.90, 0.50)}

func start_game() -> void:
	level = 1
	_load_level()

func _lava_rate() -> float:
	return 1.9 + float(level) * 0.45

func _load_level() -> void:
	quota = 3 + level
	rescued = 0
	lost = 0
	carrying = -1
	heli_x = 300.0
	heli_target_x = 300.0
	heli_vx = 0.0
	rope_len = ROPE_SHORT
	rope_target = ROPE_SHORT
	swing = 0.0
	swing_vel = 0.0
	lava_y = 695.0
	banner_t = -1.0
	particles = []
	smoke_puffs = []
	survivors = []
	lrng.seed = 9200 + level * 613
	var total: int = quota + 2
	var order: Array = []
	for i in range(LEDGES.size()):
		order.append(i)
	for i in range(order.size() - 1, 0, -1):
		var j: int = lrng.randi_range(0, i)
		var tmp: int = order[i]
		order[i] = order[j]
		order[j] = tmp
	for i in range(total):
		var ledge: int = order[i % order.size()]
		var base: Vector2 = LEDGES[ledge]
		var jitter: float = lrng.randf_range(-26.0, 26.0)
		survivors.append({"pos": base + Vector2(jitter, 0), "state": 0, "phase": lrng.randf_range(0.0, TAU),
			"col": lrng.randi_range(0, SHIRTS.size() - 1), "skin": lrng.randi_range(0, SKIN.size() - 1)})
	msg = "Level %d: rescue %d people before the lava!" % [level, quota]
	msg_t = 3.2
	_update_hud()

func _update_hud() -> void:
	ctx.set_hud("LEVEL %d/5   RESCUED %d/%d" % [level, rescued, quota])

func heli_pos() -> Vector2:
	return Vector2(heli_x, HELI_Y + sin(time * 2.6) * 5.0)

func hook_pos() -> Vector2:
	return heli_pos() + Vector2(sin(swing), cos(swing)) * rope_len + Vector2(0, 26)

func button_rect() -> Rect2:
	return Rect2(1018, 596, 238, 96)

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		particles.append({"pos": p, "t": 0.0, "col": col,
			"vel": Vector2(rng.randf_range(-160, 160), rng.randf_range(-240, -30))})

func toggle_rope() -> bool:
	if banner_t >= 0.0:
		return false
	if carrying >= 0:
		return _release()
	rope_target = ROPE_LONG if rope_target < ROPE_LONG - 1.0 else ROPE_SHORT
	ctx.sfx("ui")
	msg = "Hook dropping..." if rope_target > ROPE_SHORT else "Hook coming up."
	msg_t = 1.4
	return true

func _release() -> bool:
	var hp: Vector2 = hook_pos()
	var s: Dictionary = survivors[carrying]
	if hp.x > PAD.position.x - 30.0 and hp.y < PAD.position.y + 175.0:
		s["state"] = 2
		s["pos"] = Vector2(PAD.position.x + 34.0 + float(rescued) * 30.0, PAD.position.y)
		survivors[carrying] = s
		carrying = -1
		rescued += 1
		var speed_bonus: int = int(maxf(0.0, lava_y - 470.0)) / 2
		ctx.add_score(300 + speed_bonus)
		ctx.sfx("coin")
		ctx.sfx("good")
		_burst(hp, Color(0.45, 0.95, 0.55), 12)
		msg = "Rescued! %d of %d safe." % [rescued, quota]
		msg_t = 2.0
		_update_hud()
		if rescued >= quota:
			_level_done()
		return true
	if hp.y > lava_y - 24.0:
		s["state"] = 3
		survivors[carrying] = s
		carrying = -1
		lost += 1
		ctx.sfx("hurt")
		msg = "Dropped in the lava! Careful!"
		msg_t = 2.4
		_check_doomed()
		return true
	# set them down on the nearest ledge below the hook
	var best: Vector2 = Vector2(hp.x, 600)
	var best_d: float = 1e9
	for v in LEDGES:
		var ledge: Vector2 = v
		var d: float = absf(ledge.x - hp.x)
		if d < best_d:
			best_d = d
			best = ledge
	s["state"] = 0
	s["pos"] = best
	survivors[carrying] = s
	carrying = -1
	ctx.sfx("tap")
	msg = "Set down on a ledge. The pad is on the right!"
	msg_t = 2.0
	return true

func _try_pickup() -> bool:
	if carrying >= 0 or rope_len < 200.0:
		return false
	var hp: Vector2 = hook_pos()
	for i in range(survivors.size()):
		var s: Dictionary = survivors[i]
		if int(s["state"]) != 0:
			continue
		var pos: Vector2 = s["pos"]
		if hp.distance_to(pos + Vector2(0, -34)) < 58.0:
			s["state"] = 1
			survivors[i] = s
			carrying = i
			ctx.sfx("power")
			msg = "Got them! Fly to the green pad, then RELEASE."
			msg_t = 2.6
			return true
	return false

func _check_doomed() -> void:
	var alive: int = 0
	for s in survivors:
		var d: Dictionary = s
		var st: int = d["state"]
		if st == 0 or st == 1:
			alive += 1
	if rescued + alive < quota and banner_t < 0.0:
		ctx.end_game(false, "THE LAVA WON THIS TIME")

func _level_done() -> void:
	var bonus: int = 300 + level * 150 + int(maxf(0.0, lava_y - 470.0))
	ctx.add_score(bonus)
	ctx.sfx("win")
	banner_t = 1.8
	msg = "Quota rescued! Bonus +%d" % bonus
	msg_t = 1.8

func process_game(delta: float) -> void:
	super.process_game(delta)
	if msg_t > 0.0:
		msg_t -= delta
	var prev_x: float = heli_x
	heli_x = lerpf(heli_x, heli_target_x, minf(1.0, delta * 3.2))
	heli_vx = (heli_x - prev_x) / maxf(delta, 0.001)
	var gravity_pull: float = -9.0 * sin(swing)
	var heli_push: float = clampf(-heli_vx * 0.004, -2.2, 2.2)
	swing_vel += (gravity_pull + heli_push) * delta
	swing_vel *= pow(0.55, delta)  # gentle damping
	swing = clampf(swing + swing_vel * delta, -0.85, 0.85)
	rope_len = lerpf(rope_len, rope_target, minf(1.0, delta * 2.4))
	puff_t -= delta
	if puff_t <= 0.0:
		puff_t = 0.35
		smoke_puffs.append({"pos": Vector2(640 + rng.randf_range(-40, 40), 300), "t": 0.0})
	var kept_puffs: Array = []
	for p in smoke_puffs:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + Vector2(sin(time + float(d["t"]) * 2.0) * 14.0, -46.0) * delta
		if float(d["t"]) < 3.2:
			kept_puffs.append(d)
	smoke_puffs = kept_puffs
	var kept: Array = []
	for p in particles:
		var d: Dictionary = p
		d["t"] = float(d["t"]) + delta
		var vel: Vector2 = d["vel"]
		vel.y += 520.0 * delta
		d["vel"] = vel
		var pos: Vector2 = d["pos"]
		d["pos"] = pos + vel * delta
		if float(d["t"]) < 0.9:
			kept.append(d)
	particles = kept
	if banner_t >= 0.0:
		banner_t -= delta
		if banner_t < 0.0:
			level += 1
			if level > 5:
				ctx.end_game(true, "RESCUE SQUAD LEGEND!")
			else:
				_load_level()
		return
	if carrying >= 0:
		var s: Dictionary = survivors[carrying]
		s["pos"] = hook_pos() + Vector2(0, 34)
		survivors[carrying] = s
		if hook_pos().y > lava_y - 10.0:
			_release()
	else:
		_try_pickup()
	lava_y -= _lava_rate() * delta
	for i in range(survivors.size()):
		var s: Dictionary = survivors[i]
		if int(s["state"]) == 0:
			var pos: Vector2 = s["pos"]
			if lava_y < pos.y + 6.0:
				s["state"] = 3
				survivors[i] = s
				lost += 1
				ctx.sfx("hurt")
				_burst(pos, Color(1.0, 0.55, 0.20), 10)
				msg = "The lava took someone! Hurry!"
				msg_t = 2.4
				_check_doomed()

func handle_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		if dragging:
			heli_target_x = clampf(drag.position.x, 90.0, 1190.0)
		return
	if is_press(event):
		var p: Vector2 = press_pos(event)
		if button_rect().has_point(p):
			toggle_rope()
			return
		dragging = true
		heli_target_x = clampf(p.x, 90.0, 1190.0)
	elif is_release(event):
		dragging = false

func smoke_exercise() -> Dictionary:
	# park the helicopter over the first waiting survivor, drop the hook
	# right onto them and verify the pickup registered
	for i in range(survivors.size()):
		var s: Dictionary = survivors[i]
		if int(s["state"]) == 0:
			var pos: Vector2 = s["pos"]
			heli_x = pos.x
			heli_target_x = pos.x
			swing = 0.0
			swing_vel = 0.0
			rope_len = clampf(pos.y - 34.0 - HELI_Y - 26.0, 210.0, ROPE_LONG)
			rope_target = rope_len
			var grabbed: bool = _try_pickup()
			var ok: bool = grabbed and carrying == i
			return {"ok": ok, "carrying": carrying, "level": level, "score": ctx.score}
	return {"ok": false}

# --- drawing ---
func _draw_person(pos: Vector2, shirt: Color, skin: Color, wave: bool, phase: float) -> void:
	# pos is at the feet; person is ~64px tall
	var bob: float = sin(time * 5.0 + phase) * 2.0 if wave else 0.0
	var hip: Vector2 = pos + Vector2(0, -26 + bob)
	draw_line(hip, pos + Vector2(-9, 0), Color(0.22, 0.22, 0.30), 8.0, true)
	draw_line(hip, pos + Vector2(9, 0), Color(0.22, 0.22, 0.30), 8.0, true)
	draw_line(hip, pos + Vector2(0, -48 + bob), shirt, 15.0, true)
	var shoulder: Vector2 = pos + Vector2(0, -44 + bob)
	if wave:
		var w1: float = sin(time * 9.0 + phase) * 12.0
		draw_line(shoulder, shoulder + Vector2(-18, -22 + w1), skin, 7.0, true)
		draw_line(shoulder, shoulder + Vector2(18, -22 - w1), skin, 7.0, true)
	else:
		draw_line(shoulder, shoulder + Vector2(-14, 16), skin, 7.0, true)
		draw_line(shoulder, shoulder + Vector2(14, 16), skin, 7.0, true)
	circ(pos + Vector2(0, -60 + bob), 12, skin)
	draw_arc(pos + Vector2(0, -62 + bob), 12.0, PI, TAU, 16, Color(0.25, 0.16, 0.10), 7.0, true)

func _draw_heli() -> void:
	var c: Vector2 = heli_pos()
	var tilt: float = clampf(heli_vx * 0.00035, -0.16, 0.16)
	draw_line(c + Vector2(-52, -6), c + Vector2(-128, -26), Color(0.85, 0.30, 0.25), 16.0, true)
	draw_line(c + Vector2(-128, -26), c + Vector2(-128, -52), Color(0.65, 0.20, 0.18), 10.0, true)
	var tail_spin: float = sin(time * 60.0) * 22.0
	draw_line(c + Vector2(-128, -26 - tail_spin), c + Vector2(-128, -26 + tail_spin), Color(0.30, 0.30, 0.35, 0.8), 5.0, true)
	var body := PackedVector2Array()
	for i in range(28):
		var a: float = TAU * float(i) / 28.0
		var p: Vector2 = Vector2(cos(a) * 72.0, sin(a) * 40.0)
		body.append(c + p.rotated(tilt))
	draw_colored_polygon(body, Color(0.92, 0.35, 0.28))
	var belly := PackedVector2Array()
	for i in range(28):
		var a: float = TAU * float(i) / 28.0
		var p: Vector2 = Vector2(cos(a) * 72.0, sin(a) * 40.0 + 14.0)
		belly.append(c + p.rotated(tilt))
	draw_colored_polygon(belly, Color(0.98, 0.80, 0.25))
	circ(c + Vector2(34, -12).rotated(tilt), 27, Color(0.55, 0.85, 0.98))
	circ(c + Vector2(34, -8).rotated(tilt), 13, Color(0.98, 0.80, 0.62))
	draw_arc(c + Vector2(34, -12).rotated(tilt), 27.0, PI * 0.9, PI * 1.9, 20, Color(1, 1, 1, 0.75), 6.0, true)
	txt("RESCUE", c.x - 28, c.y + 14, 24, Color.WHITE, 130)
	draw_line(c + Vector2(-46, 34), c + Vector2(-40, 52), Color(0.30, 0.30, 0.35), 7.0, true)
	draw_line(c + Vector2(44, 34), c + Vector2(38, 52), Color(0.30, 0.30, 0.35), 7.0, true)
	draw_line(c + Vector2(-58, 54), c + Vector2(56, 54), Color(0.30, 0.30, 0.35), 8.0, true)
	draw_line(c + Vector2(0, -38), c + Vector2(0, -54), Color(0.30, 0.30, 0.35), 9.0, true)
	var rotor: float = 118.0 * absf(sin(time * 34.0)) + 30.0
	draw_line(c + Vector2(-rotor, -56), c + Vector2(rotor, -56), Color(0.25, 0.25, 0.30, 0.85), 7.0, true)
	draw_line(c + Vector2(-rotor * 0.7, -50), c + Vector2(rotor * 0.7, -50), Color(0.25, 0.25, 0.30, 0.4), 5.0, true)

func _draw() -> void:
	grad_bg(Color(0.98, 0.62, 0.38), Color(0.45, 0.18, 0.22))
	circ(Vector2(1150, 150), 52, Color(1.0, 0.88, 0.55, 0.9))
	circ(Vector2(1150, 150), 70, Color(1.0, 0.75, 0.40, 0.35))
	draw_colored_polygon(PackedVector2Array([Vector2(-40, 720), Vector2(180, 380), Vector2(420, 720)]), Color(0.42, 0.26, 0.30, 0.8))
	draw_colored_polygon(PackedVector2Array([Vector2(880, 720), Vector2(1120, 400), Vector2(1340, 720)]), Color(0.42, 0.26, 0.30, 0.8))
	draw_colored_polygon(PackedVector2Array([Vector2(300, 720), Vector2(560, 330), Vector2(720, 330), Vector2(980, 720)]), Color(0.38, 0.24, 0.24))
	draw_colored_polygon(PackedVector2Array([Vector2(560, 330), Vector2(720, 330), Vector2(690, 386), Vector2(590, 386)]), Color(0.28, 0.17, 0.18))
	for i in range(5):
		var sx: float = 585.0 + float(i) * 28.0
		var wob: float = sin(time * 2.0 + float(i) * 1.8) * 10.0
		draw_line(Vector2(sx, 350), Vector2(sx + wob + float(i - 2) * 46.0, 640), Color(1.0, 0.48, 0.14, 0.75), 9.0, true)
	for p in smoke_puffs:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var t: float = d["t"]
		circ(pos, 22.0 + t * 20.0, Color(0.32, 0.28, 0.30, 0.40 * (1.0 - t / 3.2)))
	for v in LEDGES:
		var ledge: Vector2 = v
		draw_colored_polygon(PackedVector2Array([ledge + Vector2(-72, 0), ledge + Vector2(72, 0),
			ledge + Vector2(40, 54), ledge + Vector2(-38, 60)]), Color(0.30, 0.22, 0.22))
		rr(Rect2(ledge + Vector2(-72, -8), Vector2(144, 14)), Color(0.45, 0.34, 0.30), 7)
	draw_colored_polygon(PackedVector2Array([Vector2(1040, 720), Vector2(1064, 478), Vector2(1260, 478), Vector2(1280, 720)]), Color(0.34, 0.26, 0.26))
	rr(PAD, Color(0.25, 0.75, 0.38), 8)
	rr_outline(PAD, Color(1, 1, 1, 0.85), 8, 4)
	txt("H", PAD.get_center().x - 62, PAD.position.y + 21, 30, Color.WHITE, 60)
	txt("PAD", PAD.get_center().x + 34, PAD.position.y + 20, 24, Color.WHITE, 90)
	for s in survivors:
		var d: Dictionary = s
		var st: int = d["state"]
		if st == 3:
			continue
		var pos: Vector2 = d["pos"]
		var shirt: Color = SHIRTS[int(d["col"])]
		var skin: Color = SKIN[int(d["skin"])]
		_draw_person(pos, shirt, skin, st == 0, float(d["phase"]))
		if st == 0:
			txt("HELP!", pos.x, pos.y - 88 + sin(time * 4.0 + float(d["phase"])) * 4.0, 24, Color.WHITE, 110)
	var hp: Vector2 = hook_pos()
	draw_line(heli_pos() + Vector2(0, 26), hp, Color(0.20, 0.16, 0.12), 5.0, true)
	draw_arc(hp + Vector2(0, 8), 13.0, PI * 0.75, PI * 2.3, 18, Color(0.85, 0.85, 0.90), 6.0, true)
	circ(hp, 7, Color(0.85, 0.85, 0.90))
	if carrying < 0 and rope_len > 200.0:
		ring(hp, 30.0 + sin(time * 6.0) * 5.0, Color(1, 1, 1, 0.55), 4.0)
	_draw_heli()
	var lava := PackedVector2Array()
	lava.append(Vector2(0, 720))
	for i in range(33):
		var x: float = float(i) * 40.0
		lava.append(Vector2(x, lava_y + sin(time * 3.0 + float(i) * 0.9) * 6.0))
	lava.append(Vector2(1280, 720))
	draw_colored_polygon(lava, Color(0.95, 0.38, 0.10))
	var lava_top := PackedVector2Array()
	for i in range(33):
		var x: float = float(i) * 40.0
		lava_top.append(Vector2(x, lava_y + sin(time * 3.0 + float(i) * 0.9) * 6.0))
	draw_polyline(lava_top, Color(1.0, 0.75, 0.25), 8.0, true)
	for i in range(14):
		var bx: float = fmod(float(i) * 173.0 + time * 26.0, 1280.0)
		var by: float = lava_y + 16.0 + fmod(float(i) * 57.0, 60.0)
		if by < 714.0:
			circ(Vector2(bx, by), 7.0 + sin(time * 5.0 + float(i)) * 2.5, Color(1.0, 0.62, 0.18, 0.85))
	for p in particles:
		var d: Dictionary = p
		var pos: Vector2 = d["pos"]
		var col: Color = d["col"]
		var a: float = 1.0 - float(d["t"]) / 0.9
		star(pos, 12.0 * a + 3.0, Color(col.r, col.g, col.b, a))
	txt("LAVA", 70, top_pad + 34, 26, Color.WHITE, 110)
	rr(Rect2(130, top_pad + 10, 240, 26), Color(0, 0, 0, 0.4), 13)
	var danger: float = clampf((695.0 - lava_y) / 230.0, 0.0, 1.0)
	if danger > 0.02:
		rr(Rect2(134, top_pad + 14, 232.0 * danger, 18),
			Color(0.98, 0.72, 0.20) if danger < 0.7 else Color(0.95, 0.30, 0.22), 9)
	# big action button
	var btn: Rect2 = button_rect()
	var label: String = "RELEASE!" if carrying >= 0 else ("RAISE HOOK" if rope_target > ROPE_SHORT else "DROP HOOK")
	rr(btn, Color(0.25, 0.75, 0.38) if carrying >= 0 else Color(0.98, 0.62, 0.18), 24)
	rr_outline(btn, Color(1, 1, 1, 0.8), 24, 4)
	txt(label, btn.get_center().x, btn.get_center().y + 14, 36, Color.WHITE, 230)
	# message pill / instruction
	var pill := Rect2(30, H - 104, 940, 62)
	if msg_t > 0.0 and msg != "":
		rr(pill, Color(0.20, 0.08, 0.10, 0.92), 20)
		txt(msg, 500, H - 62, 28, Color.WHITE, 920)
	else:
		rr(pill, Color(0, 0, 0, 0.35), 20)
		txt("Drag to fly - drop the hook on a survivor - carry them to the pad", 500, H - 62, 27, Color(1, 1, 1, 0.95), 920)
	if banner_t >= 0.0:
		txt("LEVEL CLEAR!", 640, 330, 64, Color(0.55, 1.0, 0.60), 700)

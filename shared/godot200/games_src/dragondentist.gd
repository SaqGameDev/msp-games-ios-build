extends "res://scripts/game_base.gd"
## Dragon Dentist — portrait 720x1280. Match the right tool to each dirty
## spot: plaque=BRUSH, tartar=PICK, stain=RINSE. Wrong tool or poking the
## gums raises the grump meter; a full meter costs a life. Clean 5 patients.

var patient: int = 1
var lives: int = 3
var tool: int = 0            # 0 brush, 1 pick, 2 rinse
var spots: Array = []        # {tooth, type, off:Vector2, cleaned}
var grump: float = 0.0       # 0-100
var happy_t: float = -1.0
var shake_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var sparkles: Array = []     # {pos, t}
var puffs: Array = []        # {pos, vel, t}

const TOOL_NAMES := ["BRUSH", "PICK", "RINSE"]
const SPOT_NAMES := ["plaque", "tartar", "stain"]
const SPOT_LETTERS := ["P", "T", "S"]
const SLOT_OFFS := [Vector2(-27, -40), Vector2(27, -22), Vector2(-24, 28), Vector2(28, 42)]

func meta() -> Dictionary:
	return {"title": "Dragon Dentist", "tagline": "Clean the teeth. Mind the temper.",
		"howto": ["Pick a tool, then tap a dirty spot on a tooth.",
			"BRUSH cleans plaque (P), PICK tartar (T), RINSE stain (S).",
			"Wrong tool or poking gums makes the dragon grumpy.",
			"Clean 5 patients. A full grump meter costs a life."],
		"bg": Color(0.16, 0.45, 0.42), "accent": Color(0.35, 0.85, 0.45), "accent2": Color(1.0, 0.80, 0.35)}

func start_game() -> void:
	patient = 1
	lives = 3
	tool = 0
	_load_patient()

func _load_patient() -> void:
	grump = 0.0
	happy_t = -1.0
	shake_t = 0.0
	sparkles = []
	puffs = []
	spots = []
	var lrng := RandomNumberGenerator.new()
	lrng.seed = 7000 + patient * 331
	var slots: Array = []
	for tooth in range(8):
		for s in range(SLOT_OFFS.size()):
			slots.append([tooth, s])
	for i in range(slots.size() - 1, 0, -1):
		var j := lrng.randi_range(0, i)
		var tmp = slots[i]
		slots[i] = slots[j]
		slots[j] = tmp
	var count := mini(4 + patient * 2, 20)
	var type_off := lrng.randi_range(0, 2)
	for i in range(count):
		var slot: Array = slots[i]
		spots.append({"tooth": slot[0], "type": (i + type_off) % 3,
			"off": SLOT_OFFS[slot[1]], "cleaned": false})
	msg = "Patient %d: %d dirty spots. Be gentle!" % [patient, count]
	msg_t = 3.0
	ctx.set_hud("PATIENT %d/5   LIVES %d" % [patient, lives])

func tooth_rect(tooth: int) -> Rect2:
	var col := tooth % 4
	var x := 131.0 + col * 118.0
	if tooth < 4:
		return Rect2(x, 480, 104, 140)
	return Rect2(x, 695, 104, 140)

func spot_pos(i: int) -> Vector2:
	var s: Dictionary = spots[i]
	return tooth_rect(s.tooth).get_center() + s.off

func spots_left() -> int:
	var n := 0
	for s in spots:
		if not s.cleaned:
			n += 1
	return n

func _body_color() -> Color:
	var cols := [Color(0.35, 0.78, 0.42), Color(0.40, 0.65, 0.95), Color(0.92, 0.55, 0.75),
		Color(0.98, 0.68, 0.30), Color(0.62, 0.50, 0.95)]
	return cols[(patient - 1) % cols.size()]

func _add_sparkles(p: Vector2, n: int) -> void:
	for i in range(n):
		sparkles.append({"pos": p + Vector2(rng.randf_range(-34, 34), rng.randf_range(-34, 34)),
			"t": rng.randf_range(0.0, 0.25)})

func _add_puffs(p: Vector2, n: int) -> void:
	for i in range(n):
		puffs.append({"pos": p + Vector2(rng.randf_range(-16, 16), rng.randf_range(-10, 10)),
			"vel": Vector2(rng.randf_range(-36, 36), rng.randf_range(-95, -55)), "t": 0.0})

func apply_at(p: Vector2) -> bool:
	if happy_t >= 0.0 or spots.is_empty():
		return false
	var best := -1
	var best_d := 56.0
	for i in range(spots.size()):
		if spots[i].cleaned:
			continue
		var d := p.distance_to(spot_pos(i))
		if d < best_d:
			best_d = d
			best = i
	if best >= 0:
		var s: Dictionary = spots[best]
		if tool == s.type:
			s["cleaned"] = true
			spots[best] = s
			ctx.add_score(100)
			ctx.sfx("good", rng.randf_range(0.95, 1.15))
			_add_sparkles(spot_pos(best), 5)
			grump = maxf(0.0, grump - 5.0)
			msg = "Sparkly! %d spots left." % spots_left()
			msg_t = 1.6
			if spots_left() <= 0:
				_patient_done()
			return true
		_grump_up(18.0, spot_pos(best),
			"Wrong tool! %s needs the %s." % [SPOT_NAMES[s.type], TOOL_NAMES[s.type]])
		return false
	# tapping a clean part of a tooth is harmless - just a hint
	for tooth in range(8):
		if tooth_rect(tooth).has_point(p):
			msg = "Clean there! Tap a P, T or S spot."
			msg_t = 1.6
			ctx.sfx("ui")
			return false
	# no spot hit: poking the gums/mouth annoys the dragon
	var mouth := Vector2(360, 650)
	var rel := Vector2((p.x - mouth.x) / 260.0, (p.y - mouth.y) / 195.0)
	if rel.length() < 1.0:
		_grump_up(10.0, p, "Ouch! Mind the gums!")
	return false

func _grump_up(amount: float, p: Vector2, text: String) -> void:
	grump += amount
	shake_t = 0.45
	msg = text
	msg_t = 2.2
	ctx.sfx("hurt")
	_add_puffs(Vector2(360, 445), 4)
	_add_puffs(p, 2)
	if grump >= 100.0:
		lives -= 1
		ctx.sfx("lose")
		_add_puffs(Vector2(360, 445), 12)
		if lives <= 0:
			ctx.set_hud("PATIENT %d/5   LIVES 0" % patient)
			ctx.end_game(false, "TOO GRUMPY!")
		else:
			grump = 35.0
			msg = "Dragon huffed! Life lost - %d left." % lives
			msg_t = 2.6
			ctx.set_hud("PATIENT %d/5   LIVES %d" % [patient, lives])

func _patient_done() -> void:
	var bonus := 300 + patient * 100 + int(100.0 - grump) * 2
	ctx.add_score(bonus)
	ctx.sfx("coin")
	ctx.sfx("win")
	happy_t = 1.7
	msg = "Patient %d happy! Gold bonus +%d" % [patient, bonus]
	msg_t = 1.7
	for i in range(10):
		_add_sparkles(Vector2(rng.randf_range(150, 570), rng.randf_range(480, 820)), 2)

func process_game(delta: float) -> void:
	super.process_game(delta)
	if shake_t > 0.0:
		shake_t -= delta
	if msg_t > 0.0:
		msg_t -= delta
	var kept_s: Array = []
	for sp in sparkles:
		var d: Dictionary = sp
		d["t"] = d.t + delta
		if d.t < 0.7:
			kept_s.append(d)
	sparkles = kept_s
	var kept_p: Array = []
	for pf in puffs:
		var d: Dictionary = pf
		d["t"] = d.t + delta
		d["pos"] = d.pos + d.vel * delta
		if d.t < 1.1:
			kept_p.append(d)
	puffs = kept_p
	if happy_t >= 0.0:
		happy_t -= delta
		if happy_t < 0.0:
			patient += 1
			if patient > 5:
				ctx.end_game(true, "BEST DENTIST IN THE KINGDOM!")
			else:
				_load_patient()

func tool_rect(t: int) -> Rect2:
	return Rect2(24 + t * 232, 1064, 216, 152)

func handle_input(event: InputEvent) -> void:
	if not is_press(event):
		return
	var p := press_pos(event)
	for t in range(3):
		if tool_rect(t).has_point(p):
			tool = t
			ctx.sfx("ui")
			msg = "%s cleans %s (%s)." % [TOOL_NAMES[t], SPOT_NAMES[t], SPOT_LETTERS[t]]
			msg_t = 1.8
			return
	apply_at(p)

func smoke_exercise() -> Dictionary:
	# clean one spot with its correct tool and verify it registered
	if spots.is_empty():
		return {"ok": false}
	var before_left := spots_left()
	var before_score: int = ctx.score
	tool = spots[0].type
	var hit := apply_at(spot_pos(0))
	var ok: bool = hit and spots_left() == before_left - 1 and ctx.score > before_score
	return {"ok": ok, "spots_left": spots_left(), "patient": patient, "score": ctx.score}

# --- drawing ---
func _ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(44):
		var a := TAU * i / 44.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)

func _heart(center: Vector2, s: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(28):
		var a := TAU * i / 28.0
		var x := 16.0 * pow(sin(a), 3.0)
		var y := 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)
		pts.append(center + Vector2(x, -y) * s / 16.0)
	draw_colored_polygon(pts, color)

func _draw_spot(i: int, off: Vector2) -> void:
	var s: Dictionary = spots[i]
	if s.cleaned:
		return
	var p := spot_pos(i) + off
	var cols := [Color(0.95, 0.80, 0.20), Color(0.55, 0.38, 0.20), Color(0.62, 0.35, 0.85)]
	var col: Color = cols[s.type]
	var pulse := 1.0 + sin(time * 4.0 + i * 1.7) * 0.08
	circ(p + Vector2(-9, 4), 15.0 * pulse, col)
	circ(p + Vector2(10, 5), 13.0 * pulse, col)
	circ(p + Vector2(0, -8), 14.0 * pulse, col)
	circ(p, 13.0 * pulse, col.lightened(0.18))
	draw_arc(p, 24.0 * pulse, 0, TAU, 28, Color(0.30, 0.20, 0.10, 0.55), 3.0, true)
	txt(SPOT_LETTERS[s.type], p.x, p.y + 10, 28, Color(0.22, 0.14, 0.06), 40)

func _draw_tool_icon(t: int, c: Vector2) -> void:
	if t == 0:  # brush
		draw_line(c + Vector2(-26, 30), c + Vector2(10, -14), Color(0.25, 0.55, 0.95), 15.0, true)
		rr(Rect2(c + Vector2(2, -40), Vector2(30, 34)), Color(1, 1, 1), 7)
		for k in range(4):
			draw_line(c + Vector2(7 + k * 7, -40), c + Vector2(7 + k * 7, -52),
				Color(0.85, 0.95, 1.0), 4.0, true)
		circ(c + Vector2(17, -34), 8, Color(0.45, 0.90, 0.55))
	elif t == 1:  # pick
		draw_line(c + Vector2(-24, 34), c + Vector2(6, -8), Color(0.75, 0.78, 0.85), 13.0, true)
		draw_arc(c + Vector2(16, -20), 17.0, PI * 0.9, PI * 2.15, 20, Color(0.90, 0.93, 0.98), 7.0, true)
		circ(c + Vector2(30, -30), 5, Color(0.90, 0.93, 0.98))
	else:  # rinse cup + drop
		draw_colored_polygon(PackedVector2Array([c + Vector2(-26, -6), c + Vector2(26, -6),
			c + Vector2(18, 36), c + Vector2(-18, 36)]), Color(0.35, 0.75, 1.0))
		rr(Rect2(c + Vector2(-29, -14), Vector2(58, 12)), Color(0.20, 0.55, 0.90), 6)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -52), c + Vector2(13, -28),
			c + Vector2(-13, -28)]), Color(0.45, 0.85, 1.0))
		circ(c + Vector2(0, -27), 13, Color(0.45, 0.85, 1.0))

func _draw() -> void:
	grad_bg(Color(0.62, 0.90, 0.88), Color(0.35, 0.72, 0.70))
	var body := _body_color()
	var shake := Vector2.ZERO
	if shake_t > 0.0:
		shake = Vector2(sin(time * 55.0) * 7.0 * shake_t, cos(time * 47.0) * 4.0 * shake_t)
	# clinic backdrop: window + poster
	rr(Rect2(36, 150, 130, 150), Color(1, 1, 1, 0.55), 16)
	draw_line(Vector2(101, 150), Vector2(101, 300), Color(1, 1, 1, 0.7), 6.0, true)
	draw_line(Vector2(36, 225), Vector2(166, 225), Color(1, 1, 1, 0.7), 6.0, true)
	rr(Rect2(556, 150, 130, 150), Color(1, 1, 1, 0.55), 16)
	_heart(Vector2(621, 208), 30, Color(0.95, 0.40, 0.45, 0.85))
	txt("SMILE!", 621, 278, 28, Color(0.16, 0.45, 0.42), 120)
	# wings + body
	draw_colored_polygon(PackedVector2Array([Vector2(120, 760), Vector2(18, 640),
		Vector2(44, 830), Vector2(96, 770), Vector2(70, 940), Vector2(150, 880)]), body.darkened(0.22))
	draw_colored_polygon(PackedVector2Array([Vector2(600, 760), Vector2(702, 640),
		Vector2(676, 830), Vector2(624, 770), Vector2(650, 940), Vector2(570, 880)]), body.darkened(0.22))
	_ellipse(Vector2(360, 1020), 235, 155, body)
	_ellipse(Vector2(360, 1040), 145, 110, body.lightened(0.35))
	# horns + ear fins
	draw_colored_polygon(PackedVector2Array([Vector2(170, 300) + shake, Vector2(120, 190) + shake,
		Vector2(230, 255) + shake]), Color(0.98, 0.90, 0.70))
	draw_colored_polygon(PackedVector2Array([Vector2(550, 300) + shake, Vector2(600, 190) + shake,
		Vector2(490, 255) + shake]), Color(0.98, 0.90, 0.70))
	draw_colored_polygon(PackedVector2Array([Vector2(96, 470) + shake, Vector2(26, 420) + shake,
		Vector2(60, 560) + shake]), body.darkened(0.15))
	draw_colored_polygon(PackedVector2Array([Vector2(624, 470) + shake, Vector2(694, 420) + shake,
		Vector2(660, 560) + shake]), body.darkened(0.15))
	# head
	_ellipse(Vector2(360, 560) + shake, 295, 340, body)
	_ellipse(Vector2(360, 600) + shake, 255, 285, body.lightened(0.10))
	# cheeks
	circ(Vector2(150, 520) + shake, 34, Color(1.0, 0.60, 0.60, 0.55))
	circ(Vector2(570, 520) + shake, 34, Color(1.0, 0.60, 0.60, 0.55))
	# eyes
	var blink := fmod(time, 3.7) < 0.12
	for ex in [252.0, 468.0]:
		var eye := Vector2(ex, 362) + shake
		if happy_t >= 0.0:
			draw_arc(eye + Vector2(0, 8), 30.0, PI * 1.08, PI * 1.92, 24, Color(0.14, 0.20, 0.16), 8.0, true)
		elif blink:
			draw_line(eye + Vector2(-28, 0), eye + Vector2(28, 0), Color(0.14, 0.20, 0.16), 7.0, true)
		else:
			circ(eye, 36, Color.WHITE)
			var look := Vector2(sin(time * 0.9) * 7.0, 5.0 + grump * 0.05)
			circ(eye + look, 19, Color(0.14, 0.20, 0.16))
			circ(eye + look + Vector2(-6, -7), 6, Color.WHITE)
	# brows angle down as grump rises
	var brow := grump * 0.22
	draw_line(Vector2(212, 308 - brow * 0.3) + shake, Vector2(292, 308 + brow) + shake,
		Color(0.14, 0.30, 0.18), 10.0, true)
	draw_line(Vector2(508, 308 - brow * 0.3) + shake, Vector2(428, 308 + brow) + shake,
		Color(0.14, 0.30, 0.18), 10.0, true)
	# snout + nostrils
	_ellipse(Vector2(360, 445) + shake, 98, 42, body.lightened(0.28))
	circ(Vector2(326, 445) + shake, 11, body.darkened(0.35))
	circ(Vector2(394, 445) + shake, 11, body.darkened(0.35))
	# mouth
	_ellipse(Vector2(360, 650) + shake, 262, 196, Color(0.42, 0.12, 0.18))
	_ellipse(Vector2(360, 735) + shake, 150, 62, Color(0.95, 0.45, 0.55))
	_ellipse(Vector2(360, 720) + shake, 105, 40, Color(1.0, 0.58, 0.66))
	# gums
	rr(Rect2(118 + shake.x, 462 + shake.y, 484, 46), Color(0.96, 0.55, 0.62), 20)
	rr(Rect2(118 + shake.x, 812 + shake.y, 484, 46), Color(0.96, 0.55, 0.62), 20)
	# teeth
	for tooth in range(8):
		var rect := tooth_rect(tooth)
		rect.position += shake
		rr(rect, Color(1.0, 0.99, 0.94), 26)
		rr(Rect2(rect.position + Vector2(10, 8), Vector2(26, rect.size.y - 26)),
			Color(1, 1, 1, 0.85), 12)
		draw_rect(rect.grow(-3), Color(0.82, 0.78, 0.68, 0.6), false, 3.0)
	# dirty spots
	for i in range(spots.size()):
		_draw_spot(i, shake)
	# sparkles + smoke puffs
	for sp in sparkles:
		var a: float = 1.0 - float(sp.t) / 0.7
		star(sp.pos, 15.0 * a + 5.0, Color(1.0, 0.88, 0.35, a))
	for pf in puffs:
		var a: float = 0.55 * (1.0 - float(pf.t) / 1.1)
		circ(pf.pos, 16.0 + pf.t * 34.0, Color(0.45, 0.45, 0.48, a))
	# grump meter + lives (below HUD)
	txt("GRUMP", 84, 172, 30, Color(0.12, 0.35, 0.32), 130)
	rr(Rect2(150, 146, 360, 34), Color(1, 1, 1, 0.75), 17)
	var gw := 352.0 * clampf(grump, 0.0, 100.0) / 100.0
	if gw > 8.0:
		rr(Rect2(154, 150, gw, 26),
			Color(0.45, 0.85, 0.40) if grump < 45.0 else (Color(0.98, 0.72, 0.25) if grump < 75.0 else Color(0.92, 0.30, 0.25)), 13)
	for i in range(3):
		_heart(Vector2(556 + i * 56, 164), 24,
			Color(0.95, 0.32, 0.38) if i < lives else Color(0.65, 0.70, 0.70, 0.6))
	txt("PATIENT %d/5    SPOTS LEFT %d" % [patient, spots_left()], 360, 216, 32,
		Color(0.12, 0.35, 0.32), 640)
	# message pill
	if msg_t > 0.0 and msg != "":
		rr(Rect2(60, 952, 600, 56), Color(0.12, 0.35, 0.32, 0.88), 18)
		txt(msg, 360, 990, 27, Color.WHITE, 590)
	else:
		rr(Rect2(60, 952, 600, 56), Color(1, 1, 1, 0.65), 18)
		txt("%s cleans %s (%s)" % [TOOL_NAMES[tool], SPOT_NAMES[tool], SPOT_LETTERS[tool]],
			360, 990, 27, Color(0.12, 0.35, 0.32), 590)
	if happy_t >= 0.0:
		txt("ALL CLEAN!", 360, 300, 54, Color(0.16, 0.60, 0.28), 600)
	# tool buttons
	for t in range(3):
		var rect := tool_rect(t)
		var is_sel := tool == t
		rr(rect, Color(1.0, 0.95, 0.78) if is_sel else Color(1, 1, 1, 0.88), 24)
		if is_sel:
			draw_rect(rect.grow(-4), Color(0.20, 0.70, 0.40), false, 6.0)
		_draw_tool_icon(t, rect.get_center() + Vector2(0, -34))
		txt(TOOL_NAMES[t], rect.get_center().x, rect.position.y + 112, 36,
			Color(0.12, 0.35, 0.32), 210)
		txt("%s (%s)" % [SPOT_NAMES[t], SPOT_LETTERS[t]], rect.get_center().x,
			rect.position.y + 140, 24, Color(0.35, 0.45, 0.45), 210)
